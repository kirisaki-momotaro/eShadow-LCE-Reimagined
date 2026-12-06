import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/video_editor_strings.dart';
import '../recording/video_project.dart';
import 'video_timeline.dart';

class VideoEditorScreen extends StatefulWidget {
  const VideoEditorScreen({
    super.key,
    required this.project,
    required this.onBackToStage,
    this.isActive = true,
  });

  final VideoProject project;
  final VoidCallback onBackToStage;
  final bool isActive;

  @override
  State<VideoEditorScreen> createState() => _VideoEditorScreenState();
}

class _VideoEditorScreenState extends State<VideoEditorScreen> {
  final _thumbnails = <int, Future<Uint8List>>{};
  Timer? _timer;
  ui.Image? _preview;
  var _frame = 0;
  var _revision = 0;
  var _reading = false;
  var _previewFailed = false;
  var _busy = false;
  var _exporting = false;
  int? _selected;
  (int clip, int frame)? _sourcePreview;

  VideoProject get _project => widget.project;
  bool get _playing => _timer != null;

  @override
  void initState() {
    super.initState();
    _project.addListener(_projectChanged);
    unawaited(_readPreview());
  }

  @override
  void didUpdateWidget(VideoEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project != _project) {
      oldWidget.project.removeListener(_projectChanged);
      _project.addListener(_projectChanged);
      _projectChanged();
    } else if (oldWidget.isActive != widget.isActive) {
      _pause();
      if (widget.isActive) unawaited(_readPreview());
    }
  }

  @override
  void dispose() {
    _project.removeListener(_projectChanged);
    _pause();
    _preview?.dispose();
    super.dispose();
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
  }

  void _projectChanged() {
    _pause();
    _thumbnails.clear();
    setState(() {
      _revision++;
      _frame = _frame.clamp(0, math.max(0, _project.frameCount - 1));
      if ((_selected ?? -1) >= _project.clips.length) _selected = null;
      _sourcePreview = null;
      _previewFailed = false;
    });
    unawaited(_readPreview());
  }

  Future<void> _readPreview() async {
    if (_reading) return;
    _reading = true;
    try {
      while (mounted && widget.isActive && _project.frameCount > 0) {
        final index = _frame;
        final revision = _revision;
        try {
          final source = _sourcePreview;
          final bytes = source == null
              ? await _project.frameAt(index)
              : await _project.sourceFrameAt(source.$1, source.$2);
          final image = await decodeImageFromList(bytes);
          if (!mounted || !widget.isActive || revision != _revision) {
            image.dispose();
          } else {
            final old = _preview;
            setState(() {
              _preview = image;
              _previewFailed = false;
            });
            old?.dispose();
          }
        } catch (error) {
          if (!mounted) return;
          if (revision == _revision && index == _frame) {
            debugPrint('Could not decode video frame: $error');
            _pause();
            setState(() => _previewFailed = true);
          }
        }
        if (revision == _revision && index == _frame) return;
      }
    } finally {
      _reading = false;
    }
  }

  void _seek(int frame) {
    setState(() {
      _pause();
      _revision++;
      _sourcePreview = null;
      _frame = frame.clamp(0, _project.frameCount - 1);
    });
    unawaited(_readPreview());
  }

  void _previewEdge(int index, int frame) {
    setState(() {
      _pause();
      _revision++;
      _sourcePreview = (index, frame);
    });
    unawaited(_readPreview());
  }

  Future<void> _setClipRange(
    int index,
    int start,
    int end,
    VideoEditorStrings labels,
  ) async {
    final oldClip = _project.clips[index];
    final viewFrame =
        _sourcePreview?.$2 ?? (start != oldClip.start ? start : end - 1);
    await _edit(() async {
      await _project.setClipRange(index, start, end);
      if (!mounted) return;
      final offset = _project.clips
          .take(index)
          .fold(0, (total, clip) => total + clip.frameCount);
      _seek(offset + (viewFrame - start).clamp(0, end - start - 1));
    }, labels);
    if (mounted && _sourcePreview != null) _seek(_frame);
  }

  void _togglePlayback() {
    if (_playing) {
      setState(_pause);
      return;
    }

    final last = _project.frameCount - 1;
    if (_frame == last) _seek(0);
    final start = _frame;
    final clock = Stopwatch()..start();
    setState(() {
      _timer = Timer.periodic(
        const Duration(milliseconds: 1000 ~/ VideoProject.fps),
        (_) {
          final next =
              start + clock.elapsedMicroseconds * VideoProject.fps ~/ 1000000;
          setState(() {
            _frame = math.min(next, last);
            if (next > last) _pause();
          });
          unawaited(_readPreview());
        },
      );
    });
  }

  void _back() {
    setState(_pause);
    widget.onBackToStage();
  }

  Future<void> _edit(
    Future<void> Function() action,
    VideoEditorStrings labels,
  ) async {
    setState(() {
      _pause();
      _busy = true;
    });
    try {
      await action();
    } catch (error) {
      debugPrint('Could not edit video: $error');
      if (mounted) _message(labels.editError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _export(VideoEditorStrings labels) async {
    setState(() {
      _pause();
      _busy = true;
      _exporting = true;
    });
    try {
      final location = await getSaveLocation(
        suggestedName: 'eShadow.avi',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'AVI', extensions: ['avi']),
        ],
      );
      if (!mounted || location == null) return;
      final type = await FileSystemEntity.type(
        location.path,
        followLinks: false,
      );
      if (type != FileSystemEntityType.notFound) {
        if (mounted) _message(labels.exportExists);
        return;
      }
      if (!mounted) return;
      await _project.exportTo(location.path);
      if (mounted) _message(labels.exported);
    } catch (error) {
      debugPrint('Could not export video: $error');
      if (mounted) _message(labels.exportError);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _exporting = false;
        });
      }
    }
  }

  Future<void> _remove(int index, VideoEditorStrings labels) async {
    setState(_pause);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(labels.removeQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(labels.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(labels.remove),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _edit(() async {
        await _project.remove(index);
        if (mounted) setState(() => _selected = null);
      }, labels);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = VideoEditorStrings(Localizations.localeOf(context));
    final clips = _project.clips;
    final frames = _project.frameCount;
    final hasFilm = frames > 0;
    var start = 0;
    final starts = <int>[];
    for (final clip in clips) {
      starts.add(start);
      start += clip.frameCount;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = constraints.maxWidth < 680 ? 20.0 : 40.0;
        final previewWidth = math.max(
          360.0,
          constraints.maxHeight * 0.39 * 16 / 9,
        );
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(margin, 18, margin, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1184),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 12,
                    spacing: 16,
                    children: [
                      Text(
                        labels.title,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _back,
                            icon: const Icon(Icons.arrow_back),
                            label: Text(labels.back),
                          ),
                          FilledButton.icon(
                            onPressed: _busy || !hasFilm
                                ? null
                                : () => _export(labels),
                            icon: _exporting
                                ? const SizedBox.square(
                                    dimension: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.file_download_outlined),
                            label: Text(
                              _exporting ? labels.exporting : labels.export,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: previewWidth),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: ColoredBox(
                            color: hasFilm
                                ? Colors.black
                                : theme.colorScheme.surfaceContainerHighest,
                            child: hasFilm
                                ? _previewFailed
                                      ? Center(
                                          child: Text(
                                            labels.previewError,
                                            style: const TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        )
                                      : RawImage(
                                          image: _preview,
                                          fit: BoxFit.contain,
                                        )
                                : Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.movie_outlined,
                                            size: 34,
                                          ),
                                          const SizedBox(height: 9),
                                          Text(
                                            labels.empty,
                                            style: theme.textTheme.titleLarge,
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            labels.emptyHint,
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (hasFilm) ...[
                    const SizedBox(height: 8),
                    _playbackBar(labels, frames),
                    const Divider(height: 14),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text(labels.takes, style: theme.textTheme.titleLarge),
                        TextButton.icon(
                          onPressed: _busy ? null : _back,
                          icon: const Icon(Icons.add),
                          label: Text(labels.recordAnother),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    VideoTimeline(
                      clips: clips,
                      frame: _frame,
                      selected: _selected,
                      enabled: !_busy,
                      onSeek: _seek,
                      onSelect: (index, frame) {
                        _selected = index;
                        _seek(frame);
                      },
                      onEdgePreview: _previewEdge,
                      onEdgeDone: (index, start, end) =>
                          _setClipRange(index, start, end, labels),
                      onCancelPreview: () => _seek(_frame),
                      thumbnailAt: (frame) => _thumbnails.putIfAbsent(
                        frame,
                        () => _project.frameAt(frame),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _timelineActions(clips, starts, labels),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _playbackBar(VideoEditorStrings labels, int frames) {
    return Row(
      children: [
        IconButton(
          tooltip: labels.start,
          onPressed: _busy ? null : () => _seek(0),
          icon: const Icon(Icons.first_page),
        ),
        IconButton.filled(
          tooltip: _playing ? labels.pause : labels.play,
          onPressed: _busy || _sourcePreview != null ? null : _togglePlayback,
          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
        ),
        const SizedBox(width: 14),
        Text('${videoTime(_frame)} / ${videoTime(frames)}'),
      ],
    );
  }

  Widget _timelineActions(
    List<VideoClip> clips,
    List<int> starts,
    VideoEditorStrings labels,
  ) {
    final index = starts.lastIndexWhere((start) => start <= _frame);
    final localFrame = _frame - starts[index];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: _busy || _sourcePreview != null || localFrame == 0
              ? null
              : () => _edit(() => _project.split(index, localFrame), labels),
          icon: const Icon(Icons.content_cut),
          label: Text(labels.split),
        ),
        if (_selected case final selected?)
          TextButton(
            onPressed: _busy ? null : () => _remove(selected, labels),
            child: Text(labels.remove),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            _selected == null ? labels.selectTake : labels.trimming,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
