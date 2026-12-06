import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:eshadow/features/recording/mjpeg_avi.dart';
import 'package:eshadow/features/recording/stage_recorder.dart';
import 'package:eshadow/features/recording/video_project.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory root, storage;
  late File first, second;
  late List<Uint8List> frames;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('eshadow-project-test-');
    storage = Directory('${root.path}/project');
    first = File('${root.path}/first.avi');
    second = File('${root.path}/second.avi');
    final image = img.Image(
      width: StageRecorder.width,
      height: StageRecorder.height,
    );
    frames = [
      for (final red in [30, 60, 90, 120, 150])
        img.encodeJpg(img.fill(image, color: img.ColorRgb8(red, 100, 150))),
    ];
    for (final (source, samples) in [
      (first, frames.take(3)),
      (second, frames.skip(3)),
    ]) {
      final writer = await MjpegAvi.open(
        source,
        StageRecorder.width,
        StageRecorder.height,
        StageRecorder.fps,
      );
      var slot = 0;
      try {
        for (final frame in samples) {
          await writer.frame(frame, slot++);
        }
        await writer.finish();
      } finally {
        await writer.close();
      }
    }
  });
  tearDown(() => root.delete(recursive: true));

  test('MP4 preserves the edited timeline and black gaps', () async {
    final project = await VideoProject.open(directory: storage);
    addTearDown(project.dispose);
    await project.append(first);
    await project.append(second);
    await project.trim(0, 1, 3);
    final output = File('${root.path}/performance.mp4');
    await project.exportTo(output.path);
    final probe = await Process.run('ffprobe', [
      '-v',
      'error',
      '-show_streams',
      '-of',
      'json',
      output.path,
    ]);
    expect(probe.exitCode, 0, reason: probe.stderr.toString());
    final stream = jsonDecode(probe.stdout as String)['streams'].single;
    expect(stream['codec_name'], 'h264');
    expect(stream['nb_frames'], '5');
    expect(stream['avg_frame_rate'], '${VideoProject.fps}/1');
    final decoded = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-i',
      output.path,
      '-vf',
      'scale=1:1',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgb24',
      '-',
    ], stdoutEncoding: null);
    expect(decoded.exitCode, 0, reason: decoded.stderr.toString());
    final pixels = decoded.stdout as List<int>;
    expect(pixels.take(3), everyElement(lessThan(6)));
    expect(pixels[3], closeTo(60, 6));
    expect(pixels[12], closeTo(150, 6));
  }, skip: !_hasVideoTools());

  test('takes survive restarts, edits and lossless ordered export', () async {
    final project = await VideoProject.open(directory: storage);
    await Future.wait([project.append(first), project.append(second)]);
    await first.delete();
    await second.delete();
    expect(project.clips.map((c) => c.takeNumber), [1, 2]);
    await project.trim(0, 1, 3);
    await project.split(0, 1);
    expect(project.clips.map((c) => c.frameCount), [1, 1, 2]);
    await project.remove(0);
    expect(project.frameCount, 5);
    project.dispose();
    final reopened = await VideoProject.open(directory: storage);
    addTearDown(reopened.dispose);
    expect(reopened.clips.map((c) => c.takeNumber), [1, 2]);
    final blank = await reopened.frameAt(0);
    expect(img.decodeJpg(blank)!.getPixel(0, 0).r, 0);
    expect(await reopened.frameAt(2), frames[2]);
    expect(await reopened.frameAt(4), frames[4]);
    final export = File('${root.path}/joined.avi');
    await reopened.exportTo(export.path);
    final source = await StageAviSource.inspect(
      export,
      StageRecorder.width,
      StageRecorder.height,
      StageRecorder.fps,
    );
    expect(source.frameCount, 5);
    final input = await export.open();
    try {
      for (int i = 0; i < 5; i++) {
        expect(await source.readFrame(input, i), i < 2 ? blank : frames[i]);
      }
    } finally {
      await input.close();
    }
    await reopened.remove(0);
    expect(await reopened.frameAt(3), frames[3]);
    expect(await storage.list().where((e) => e is Directory).length, 1);
  });

  test(
    'either edge can expand after restart without crossing split boundaries',
    () async {
      final project = await VideoProject.open(directory: storage);
      await project.append(first);
      await project.setClipRange(0, 1, 2);
      expect(await project.sourceFrameAt(0, 0), frames[0]);
      expect(await project.sourceFrameAt(0, 2), frames[2]);
      await project.setClipRange(0, 0, 3);
      expect(await project.frameAt(2), frames[2]);
      await project.setClipRange(0, 0, 2);
      await project.split(0, 1);
      project.dispose();
      final saved = await VideoProject.open(directory: storage);
      addTearDown(saved.dispose);
      expect(saved.clips.map((c) => (c.minStart, c.maxEnd)), [(0, 1), (1, 3)]);
      await expectLater(saved.setClipRange(0, 0, 2), throwsRangeError);
      await expectLater(saved.sourceFrameAt(0, 1), throwsRangeError);
      await expectLater(saved.setClipRange(1, 0, 2), throwsRangeError);
      await saved.setClipRange(1, 1, 3);
      expect(saved.frameCount, 3);
      expect(await saved.frameAt(1), frames[1]);
      await saved.remove(0);
      await expectLater(saved.setClipRange(0, 0, 3), throwsRangeError);
    },
  );

  test(
    'older projects retain their visible ranges and safe expansion limits',
    () async {
      final project = await VideoProject.open(directory: storage);
      await project.append(first);
      await project.append(second);
      await project.split(0, 2);
      await project.trim(0, 0, 1);
      await project.trim(2, 1, 2);
      project.dispose();
      final manifest = File('${storage.path}/project.json');
      final legacy = jsonDecode(await manifest.readAsString());
      legacy['version'] = 1;
      for (final clip in legacy['clips']) {
        clip.remove('minStart');
        clip.remove('maxEnd');
      }
      await manifest.writeAsString(jsonEncode(legacy));
      final migrated = await VideoProject.open(directory: storage);
      addTearDown(migrated.dispose);
      expect(migrated.clips.map((c) => (c.minStart, c.maxEnd)), [
        (0, 1),
        (2, 3),
        (0, 2),
      ]);
      expect(migrated.clips[2].start, 1);
      await expectLater(migrated.setClipRange(2, 0, 2), throwsRangeError);
      await migrated.moveClip(2, 3);
      await migrated.setClipRange(2, 0, 2);
      expect(await migrated.frameAt(2), frames[3]);
      expect(jsonDecode(await manifest.readAsString())['version'], 4);
    },
  );

  test('clips reorder independently and keep gaps across restarts', () async {
    final project = await VideoProject.open(directory: storage);
    await project.append(first);
    await project.append(second);
    expect(await project.moveClip(1, 0), 0);
    expect(project.clips.map((c) => c.takeNumber), [2, 1]);
    expect(await project.moveClip(1, 8), 1);
    await project.setClipRange(0, 0, 1);
    expect(project.clips.last.timelineStart, 8);
    project.dispose();
    final saved = await VideoProject.open(directory: storage);
    addTearDown(saved.dispose);
    expect(saved.frameCount, 11);
    expect(await saved.frameAt(8), frames.first);
    expect(img.decodeJpg(await saved.frameAt(6))!.getPixel(0, 0).r, 0);
  });

  test('20 fps takes retain timing, gaps and split limits in a mixed 30 fps project', () async {
    final oldTake = File('${root.path}/legacy.avi');
    final writer = await MjpegAvi.open(
      oldTake,
      StageRecorder.width,
      StageRecorder.height,
      20,
    );
    try {
      for (var i = 0; i < 20; i++) {
        await writer.frame(frames[i % frames.length], i);
      }
      await writer.finish();
    } finally {
      await writer.close();
    }
    final project = await VideoProject.open(directory: storage);
    await project.append(oldTake);
    expect(project.frameCount, 30);
    final manifest = File('${storage.path}/project.json');
    final old = jsonDecode(await manifest.readAsString());
    final firstEntry = old['clips'][0] as Map;
    old['version'] = 3;
    old['clips'] = [
      {
        ...firstEntry,
        'start': 1,
        'end': 5,
        'minStart': 0,
        'maxEnd': 5,
        'timelineStart': 2,
      },
      {
        ...firstEntry,
        'start': 5,
        'end': 20,
        'minStart': 5,
        'maxEnd': 20,
        'timelineStart': 6,
      },
    ];
    await manifest.writeAsString(jsonEncode(old));
    final legacy = await VideoProject.open(directory: storage);
    expect(legacy.clips.map((c) => (c.start, c.end, c.timelineStart)), [
      (1, 7, 3),
      (7, 30, 9),
    ]);
    expect(await legacy.frameAt(3), frames[1]);
    expect(await legacy.frameAt(9), frames[0]);
    expect(await legacy.frameAt(30), frames[4]);
    await legacy.append(second);
    final mixed = await VideoProject.open(directory: storage);
    expect(mixed.clips.map((c) => c.timelineStart), [3, 9, 32]);
    expect(await mixed.frameAt(32), frames[3]);
    expect(jsonDecode(await manifest.readAsString())['version'], 4);
    final exported = File('${root.path}/mixed.avi');
    await mixed.exportTo(exported.path);
    final avi = await StageAviSource.inspect(
      exported,
      StageRecorder.width,
      StageRecorder.height,
      30,
    );
    expect(avi.frameCount, 34);
    final input = await exported.open();
    try {
      for (var i = 0; i < 34; i++) {
        expect(await avi.readFrame(input, i), await mixed.frameAt(i));
      }
    } finally {
      await input.close();
    }
  });

  test(
    'valid one-frame 20 fps takes migrate together without a rounding overlap',
    () async {
      final writer = await MjpegAvi.open(
        first,
        StageRecorder.width,
        StageRecorder.height,
        20,
      );
      await writer.frame(frames.first, 0);
      await writer.finish();
      await writer.close();
      final project = await VideoProject.open(directory: storage);
      for (var i = 0; i < 6; i++) {
        await project.append(first);
      }
      final manifest = File('${storage.path}/project.json');
      final json = jsonDecode(await manifest.readAsString());
      json['version'] = 3;
      for (var i = 0; i < 6; i++) {
        final clip = json['clips'][i];
        clip['end'] = clip['maxEnd'] = 1;
        clip['timelineStart'] = i;
      }
      await manifest.writeAsString(jsonEncode(json));
      final migrated = await VideoProject.open(directory: storage);
      expect(migrated.clips, hasLength(6));
      expect(migrated.frameCount, 9);
      for (var i = 1; i < 6; i++) {
        expect(
          migrated.clips[i].timelineStart,
          migrated.clips[i - 1].timelineEnd,
        );
      }
      final malformed = jsonDecode(await manifest.readAsString());
      malformed['clips'][3]['timelineStart'] = 2;
      await manifest.writeAsString(jsonEncode(malformed));
      await expectLater(
        VideoProject.open(directory: storage),
        throwsFormatException,
      );
    },
  );

  test('concurrent windows preserve takes and reject stale edits', () async {
    final a = await VideoProject.open(directory: storage);
    final b = await VideoProject.open(directory: storage);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await Future.wait([a.append(first), b.append(second)]);
    await expectLater(a.remove(0), throwsStateError);
    expect(a.clips.length, 2);
    final corrupt = File('${root.path}/malformed.avi');
    await corrupt.writeAsString('not an AVI');
    await expectLater(a.append(corrupt), throwsFormatException);
    expect(a.clips.length, 2);
    final destination = File('${root.path}/existing.avi');
    await destination.writeAsString('original');
    await expectLater(
      a.exportTo(destination.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(await destination.readAsString(), 'original');
    final folders = await storage.list().where((e) => e is Directory).toList();
    final source = File('${folders.first.path}/stage.avi');
    await source.writeAsBytes([0]);
    await expectLater(a.exportTo(destination.path), throwsFormatException);
    expect(await destination.readAsString(), 'original');
  });
}

bool _hasVideoTools() {
  try {
    return [
      'ffmpeg',
      'ffprobe',
    ].every((tool) => Process.runSync(tool, ['-version']).exitCode == 0);
  } on ProcessException {
    return false;
  }
}
