import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'mjpeg_avi.dart';
import 'stage_recorder.dart';

class VideoClip {
  const VideoClip._(
    this._take,
    this.takeNumber,
    this._source,
    this.start,
    this.end,
    this.minStart,
    this.maxEnd,
    this.timelineStart,
  );
  final String _take;
  final StageAviSource _source;
  final int takeNumber, start, end, minStart, maxEnd;
  final int timelineStart;
  int get frameCount => end - start;
  int get timelineEnd => timelineStart + frameCount;
  String get name => 'Take $takeNumber';

  VideoClip _range(int from, int to, {int? first, int? last, int? position}) {
    RangeError.checkValueInInterval(from, minStart, maxEnd - 1);
    RangeError.checkValueInInterval(to, from + 1, maxEnd);
    return VideoClip._(
      _take,
      takeNumber,
      _source,
      from,
      to,
      first ?? minStart,
      last ?? maxEnd,
      position ?? timelineStart + from - start,
    );
  }

  Future<Uint8List> _frame(int absoluteFrame) async {
    RangeError.checkValueInInterval(absoluteFrame, minStart, maxEnd - 1);
    final input = await _source.file.open();
    try {
      return await _source.readFrame(input, absoluteFrame);
    } finally {
      await input.close();
    }
  }

  Map<String, dynamic> _json() => {
    'take': _take,
    'number': takeNumber,
    'start': start,
    'end': end,
    'minStart': minStart,
    if (_source.phase != 0) 'phase': _source.phase,
    'maxEnd': maxEnd,
    'timelineStart': timelineStart,
  };
}

class VideoProject extends ChangeNotifier {
  VideoProject._(this._directory);
  final Directory _directory;
  static const fps = StageRecorder.fps;
  static final _queues = <String, Future<void>>{};
  List<VideoClip> _clips = const [];
  int _revision = 0, _nextTake = 1;
  bool _disposed = false;

  List<VideoClip> get clips => _clips;
  int get frameCount => _clips.isEmpty ? 0 : _clips.last.timelineEnd;
  static final _blackFrame = img.encodeJpg(
    img.Image(width: StageRecorder.width, height: StageRecorder.height),
  );
  File get _manifest => File('${_directory.path}/project.json');

  static Future<VideoProject> open({Directory? directory}) async {
    final root =
        directory ??
        Directory(
          '${(await getApplicationSupportDirectory()).path}/video-project',
        );
    await root.create(recursive: true);
    final project = VideoProject._(
      Directory(await root.resolveSymbolicLinks()),
    );
    await project._locked(() => project._refresh());
    return project;
  }

  // Dart file locks coordinate different processes. Queue same-process windows as well.
  Future<T> _locked<T>(Future<T> Function() task) {
    final key = _directory.path;
    final previous = _queues[key] ?? Future<void>.value();
    final result = previous.then((_) async {
      final lock = await File('$key/project.lock').open(mode: FileMode.append);
      try {
        await lock.lock(FileLock.blockingExclusive);
        return await task();
      } finally {
        await lock.close();
      }
    });
    final done = result.then<void>((_) {}, onError: (Object _) {});
    _queues[key] = done;
    done.whenComplete(() {
      if (identical(_queues[key], done)) _queues.remove(key);
    });
    return result;
  }

  Future<void> _refresh() async {
    if (!await _manifest.exists()) {
      if (_revision != 0) throw StateError('The video project is missing');
      return;
    }
    final data =
        jsonDecode(await _manifest.readAsString()) as Map<String, dynamic>;
    final revision = data['revision'];
    final version = data['version'];
    if ((version != 1 && version != 2 && version != 3 && version != 4) ||
        revision is! int ||
        revision < 1) {
      throw const FormatException('Invalid video project');
    }
    if (_revision == revision) return;
    final sources = {for (final clip in _clips) clip._take: clip._source};
    final clips = <VideoClip>[];
    final next = data['nextTake'] as int;
    if (next < 1) throw const FormatException('Invalid take number');
    final entries = data['clips'] as List;
    final previousEnd = <String, int>{};
    var legacyTimelineEnd = 0;
    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final take = entry['take'] as String;
      if (!RegExp(r'^take-[a-zA-Z0-9_-]+$').hasMatch(take))
        throw const FormatException('Invalid take path');
      final media = sources[take] ??= await _inspect(
        File('${_directory.path}/$take/stage.avi'),
      );
      final oldPosition = version == 3
          ? entry['timelineStart'] as int
          : legacyTimelineEnd;
      // Preserve the phase of each clip on the old timeline. At 20→30 fps,
      // six consecutive one-frame takes occupy nine presentation ticks, not twelve.
      final source = media.withPhase(
        version < 4
            ? (((entry['start'] as int) - oldPosition) * fps) % media.sourceFps
            : entry['phase'] as int? ?? 0,
      );
      // Versions 1–3 measured edit points in the original AVI's frame units.
      int boundary(String field) {
        final n = entry[field] as int;
        if (n < 0) throw const FormatException('Negative frame');
        return version < 4 ? source.playbackBoundary(n) : n;
      }

      final start = boundary('start'),
          end = boundary('end'),
          number = entry['number'] as int;
      final int first, last;
      if (version != 1) {
        first = boundary('minStart');
        last = boundary('maxEnd');
      } else {
        // Old projects kept only visible ranges. Preserve any gap between surviving splits.
        first = previousEnd.containsKey(take) ? start : 0;
        final hasNextPiece =
            i + 1 < entries.length && entries[i + 1]['take'] == take;
        last = hasNextPiece ? end : source.frameCount;
      }
      if (number < 1 ||
          number >= next ||
          first < 0 ||
          (version < 3 &&
              source.storedFrameAt(first) < (previousEnd[take] ?? 0)) ||
          start < first ||
          start >= end ||
          end > last ||
          last > source.frameCount) {
        throw const FormatException('Invalid clip range');
      }
      previousEnd[take] = source.storedFrameAt(last);
      final previous = clips.isEmpty ? 0 : clips.last.timelineEnd;
      var position = previous;
      if (version < 4) {
        if (oldPosition < legacyTimelineEnd)
          throw const FormatException('Overlapping clips');
        position = media.withPhase(0).playbackBoundary(oldPosition);
        legacyTimelineEnd =
            oldPosition + (entry['end'] as int) - (entry['start'] as int);
      } else {
        position = boundary('timelineStart');
      }
      if (position < previous) throw const FormatException('Overlapping clips');
      clips.add(
        VideoClip._(take, number, source, start, end, first, last, position),
      );
    }
    if (version >= 3) {
      // Split pieces can be reordered on the timeline, but their source ranges stay disjoint.
      final bySource = clips.toList()
        ..sort((a, b) {
          final take = a._take.compareTo(b._take);
          return take == 0 ? a.minStart.compareTo(b.minStart) : take;
        });
      for (var i = 1; i < bySource.length; i++) {
        final previous = bySource[i - 1], current = bySource[i];
        if (previous._take == current._take &&
            (previous._source.phase == current._source.phase
                ? previous.maxEnd > current.minStart
                : previous._source.storedFrameAt(previous.maxEnd) >
                      current._source.storedFrameAt(current.minStart))) {
          throw const FormatException('Overlapping source ranges');
        }
      }
    }
    _set(clips, revision, next);
  }

  static Future<StageAviSource> _inspect(File file) => StageAviSource.inspect(
    file,
    StageRecorder.width,
    StageRecorder.height,
    fps,
    allowLegacy20: true,
  );

  void _set(List<VideoClip> clips, int revision, int next) {
    _clips = List.unmodifiable(clips);
    _revision = revision;
    _nextTake = next;
    if (!_disposed) notifyListeners();
  }

  Future<void> _commit(List<VideoClip> clips, int next) async {
    final revision = _revision + 1;
    final temp = File('${_manifest.path}.pending');
    await temp.writeAsString(
      jsonEncode({
        'version': 4,
        'revision': revision,
        'nextTake': next,
        'clips': [for (final clip in clips) clip._json()],
      }),
      flush: true,
    );
    await temp.rename(_manifest.path);
    _set(clips, revision, next);
  }

  Future<void> append(File recording) => _locked(() async {
    await _refresh();
    final folder = await _directory.createTemp('take-');
    try {
      final source = await _inspect(
        await recording.copy('${folder.path}/stage.avi'),
      );
      final take = folder.uri.pathSegments.where((p) => p.isNotEmpty).last;
      final clip = VideoClip._(
        take,
        _nextTake,
        source,
        0,
        source.frameCount,
        0,
        source.frameCount,
        frameCount,
      );
      await _commit([..._clips, clip], _nextTake + 1);
    } catch (_) {
      await folder.delete(recursive: true);
      rethrow;
    }
  });

  Future<void> _edit(int index, List<VideoClip> Function(VideoClip) replace) {
    final selected = _clips[index];
    return _locked(() async {
      await _refresh();
      if (index >= _clips.length || !identical(_clips[index], selected)) {
        throw StateError('The selected clip has changed');
      }
      final changed = _clips.toList()
        ..replaceRange(index, index + 1, replace(selected));
      var previous = 0;
      for (final clip in changed) {
        if (clip.timelineStart < previous)
          throw RangeError('Clip overlaps a timeline boundary');
        previous = clip.timelineEnd;
      }
      await _commit(changed, _nextTake);
      if (!changed.any((clip) => clip._take == selected._take)) {
        await _deleteTake(selected._source.file.parent);
      }
    });
  }

  Future<void> trim(int index, int start, int end) => _edit(index, (clip) {
    RangeError.checkValidRange(start, end, clip.frameCount);
    if (start == end) throw ArgumentError('A clip needs at least one frame');
    return [clip._range(clip.start + start, clip.start + end)];
  });

  Future<void> setClipRange(int index, int absoluteStart, int absoluteEnd) =>
      _edit(index, (clip) => [clip._range(absoluteStart, absoluteEnd)]);

  Future<void> split(int index, int frame) => _edit(index, (clip) {
    RangeError.checkValueInInterval(frame, 1, clip.frameCount - 1);
    final cut = clip.start + frame;
    return [
      clip._range(clip.start, cut, last: cut),
      clip._range(cut, clip.end, first: cut),
    ];
  });

  Future<void> remove(int index) => _edit(index, (_) => []);

  Future<void> clear() {
    final clips = _clips;
    return _locked(() async {
      await _refresh();
      if (!identical(_clips, clips)) {
        throw StateError('The video project has changed');
      }
      if (clips.isEmpty) return;
      await _commit([], _nextTake);
      final takes = {
        for (final clip in clips) clip._take: clip._source.file.parent,
      };
      for (final take in takes.values) {
        await _deleteTake(take);
      }
    });
  }

  Future<void> _deleteTake(Directory take) async {
    // A player on Windows may still hold the removed take open.
    try {
      await take.delete(recursive: true);
    } on FileSystemException {}
  }

  Future<int> moveClip(int index, int targetFrame) {
    final selected = _clips[index];
    RangeError.checkNotNegative(targetFrame);
    return _locked(() async {
      await _refresh();
      if (index >= _clips.length || !identical(_clips[index], selected))
        throw StateError('The selected clip has changed');
      if (targetFrame == selected.timelineStart) return index;
      final clips = _clips.toList()..removeAt(index);
      var position = targetFrame;
      var insert = 0;
      for (final clip in clips) {
        if (position <= clip.timelineStart) break;
        if (position < clip.timelineEnd) {
          if ((position - clip.timelineStart) * 2 < clip.frameCount) {
            position = clip.timelineStart;
            break;
          }
          position = clip.timelineEnd;
          insert++;
          break;
        }
        insert++;
      }
      clips.insert(
        insert,
        selected._range(selected.start, selected.end, position: position),
      );
      for (var i = insert + 1; i < clips.length; i++) {
        final next = clips[i];
        if (next.timelineStart >= clips[i - 1].timelineEnd) break;
        clips[i] = next._range(
          next.start,
          next.end,
          position: clips[i - 1].timelineEnd,
        );
      }
      await _commit(clips, _nextTake);
      return insert;
    });
  }

  Future<Uint8List> frameAt(int projectFrame) async {
    RangeError.checkValueInInterval(projectFrame, 0, frameCount - 1);
    for (final clip in _clips) {
      if (projectFrame < clip.timelineStart) break;
      if (projectFrame < clip.timelineEnd)
        return clip._frame(clip.start + projectFrame - clip.timelineStart);
    }
    return _blackFrame;
  }

  Future<Uint8List> sourceFrameAt(int clipIndex, int absoluteFrame) =>
      _clips[clipIndex]._frame(absoluteFrame);

  Future<void> exportTo(String path) => _locked(() async {
    await _refresh();
    if (_clips.isEmpty) throw StateError('The project has no clips');
    final output = File(path).absolute;
    final parent = await output.parent.resolveSymbolicLinks();
    if (parent == _directory.path ||
        parent.startsWith('${_directory.path}${Platform.pathSeparator}')) {
      throw ArgumentError(
        'Choose an export location outside the project storage',
      );
    }
    final staging = await output.parent.createTemp('.eshadow-export-');
    try {
      final temporary = File('${staging.path}/performance.avi');
      final writer = await MjpegAvi.open(
        temporary,
        StageRecorder.width,
        StageRecorder.height,
        fps,
      );
      try {
        var slot = 0;
        for (final clip in _clips) {
          while (slot < clip.timelineStart) {
            await writer.frame(_blackFrame, slot++);
          }
          final input = await clip._source.file.open();
          try {
            for (int i = clip.start; i < clip.end; i++) {
              await writer.frame(
                await clip._source.readFrame(input, i),
                slot++,
              );
            }
          } finally {
            await input.close();
          }
        }
        await writer.finish();
      } finally {
        await writer.close();
      }
      var finished = temporary;
      if (output.path.toLowerCase().endsWith('.mp4')) {
        finished = File('${staging.path}/performance.mp4');
        final result = await Process.run('ffmpeg', [
          '-nostdin',
          '-hide_banner',
          '-loglevel',
          'error',
          '-i',
          temporary.path,
          '-an',
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-movflags',
          '+faststart',
          finished.path,
        ]);
        if (result.exitCode != 0) {
          throw FileSystemException('MP4 encoding failed: ${result.stderr}');
        }
      }
      // Claim the name exclusively, including against another exporter finishing at the same time.
      await output.create(exclusive: true);
      try {
        await finished.rename(output.path);
      } catch (_) {
        await output.delete();
        rethrow;
      }
    } finally {
      await staging.delete(recursive: true);
    }
  });

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
