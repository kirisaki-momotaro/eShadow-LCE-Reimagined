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

enum _VideoFormat { mp4, avi }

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
      if (_project.clips.isEmpty) {
        _preview?.dispose();
        _preview = null;
      }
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
      final clip = _project.clips[index];
      _seek(
        clip.timelineStart +
            (viewFrame - clip.start).clamp(0, clip.frameCount - 1),
      );
    }, labels);
    if (mounted && _sourcePreview != null) _seek(_frame);
  }

  Future<void> _moveClip(
    int index,
    int targetFrame,
    VideoEditorStrings labels,
  ) => _edit(() async {
    final moved = await _project.moveClip(index, targetFrame);
    if (!mounted) return;
    _selected = moved;
    _seek(_project.clips[moved].timelineStart);
  }, labels);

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

  Future<_VideoFormat?> _chooseFormat(VideoEditorStrings labels) {
    var selected = _VideoFormat.mp4;
    return showDialog<_VideoFormat>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(labels.export),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.fileFormat),
              const SizedBox(height: 8),
              SegmentedButton<_VideoFormat>(
                segments: [
                  for (final format in _VideoFormat.values)
                    ButtonSegment(
                      value: format,
                      label: Text(format.name.toUpperCase()),
                    ),
                ],
                selected: {selected},
                onSelectionChanged: (choices) =>
                    update(() => selected = choices.single),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(labels.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: Text(labels.chooseFile),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(VideoEditorStrings labels) async {
    setState(() {
      _pause();
      _busy = true;
    });
    try {
      final format = await _chooseFormat(labels);
      if (!mounted || format == null) return;
      final extension = format.name;
      final location = await getSaveLocation(
        suggestedName: 'eShadow.$extension',
        acceptedTypeGroups: [
          XTypeGroup(label: extension.toUpperCase(), extensions: [extension]),
        ],
      );
      if (!mounted || location == null) return;
      final basename = location.path.replaceFirst(
        RegExp(r'\.(?:mp4|avi)$', caseSensitive: false),
        '',
      );
      final destination = '$basename.$extension';
      final type = await FileSystemEntity.type(destination, followLinks: false);
      if (!mounted) return;
      if (type != FileSystemEntityType.notFound) {
        _message(labels.exportExists);
        return;
      }
      setState(() => _exporting = true);
      await _project.exportTo(destination);
      if (mounted) _message(labels.exported);
    } catch (error) {
      debugPrint('Could not export video: $error');
      if (mounted) {
        _message(
          error is ProcessException && error.errorCode == 2
              ? labels.ffmpegMissing
              : labels.exportError,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _exporting = false;
        });
      }
    }
  }

  Future<bool> _confirmRemoval(
    String question,
    String action,
    VideoEditorStrings labels, {
    String? detail,
  }) async {
    setState(_pause);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        content: detail == null ? null : Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(labels.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> _remove(int index, VideoEditorStrings labels) async {
    if (await _confirmRemoval(labels.removeQuestion, labels.remove, labels)) {
      await _edit(() async {
        await _project.remove(index);
        if (mounted) setState(() => _selected = null);
      }, labels);
    }
  }

  Future<void> _clearTimeline(VideoEditorStrings labels) async {
    final clips = _project.clips;
    if (await _confirmRemoval(
      labels.clearTimelineQuestion,
      labels.clearTimeline,
      labels,
      detail: labels.clearTimelineDetail,
    )) {
      if (!identical(_project.clips, clips)) {
        _message(labels.editError);
        return;
      }
      await _edit(_project.clear, labels);
    }
  }

  static const _stagePaper = Color(0xfff4f4f4);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = VideoEditorStrings(Localizations.localeOf(context));
    final clips = _project.clips;
    final frames = _project.frameCount;
    final hasFilm = frames > 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;
        final margin = compact ? 16.0 : 24.0;
        final previewHeight = (constraints.maxHeight - (compact ? 340 : 410))
            .clamp(160.0, 390.0);
        final previewWidth = previewHeight * 16 / 9;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(margin, 14, margin, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 12,
                spacing: 16,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      labels.title,
                      style: TextStyle(
                        fontFamily: 'DejaVu Serif',
                        fontSize: compact ? 31 : 36,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.2,
                      ),
                    ),
                  ),
                  if (hasFilm)
                    FilledButton.icon(
                      onPressed: _busy ? null : () => _export(labels),
                      icon: _exporting
                          ? const SizedBox.square(
                              dimension: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.file_download_outlined),
                      label: Text(
                        _exporting ? labels.exporting : labels.export,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: hasFilm
                      ? Column(
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: previewWidth,
                              ),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: ColoredBox(
                                    color: Colors.black,
                                    child: _previewFailed
                                        ? Center(
                                            child: Text(
                                              labels.previewError,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: Colors.white,
                                              ),
                                            ),
                                          )
                                        : RawImage(
                                            image: _preview,
                                            fit: BoxFit.contain,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: previewWidth,
                              ),
                              child: _playbackBar(labels, frames),
                            ),
                          ],
                        )
                      : _emptyPreview(labels),
                ),
              ),
              if (hasFilm) ...[
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xffececec),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        VideoTimeline(
                          clips: clips,
                          frame: _frame,
                          selected: _selected,
                          enabled: !_busy,
                          headerAction: TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _clearTimeline(labels),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(labels.clearTimeline),
                          ),
                          onSeek: _seek,
                          onSelect: (index, frame) {
                            _selected = index;
                            _seek(frame);
                          },
                          onMove: (index, target) =>
                              _moveClip(index, target, labels),
                          onEdgePreview: _previewEdge,
                          onEdgeDone: (index, start, end) =>
                              _setClipRange(index, start, end, labels),
                          onCancelPreview: () => _seek(_frame),
                          thumbnailAt: (frame) => _thumbnails.putIfAbsent(
                            frame,
                            () => _project.frameAt(frame),
                          ),
                        ),
                        const SizedBox(height: 4),
                        _timelineActions(clips, labels),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _emptyPreview(VideoEditorStrings labels) {
    return Container(
      constraints: const BoxConstraints(minHeight: 250),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xff666666)),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.movie_outlined, color: _stagePaper, size: 33),
          const SizedBox(height: 9),
          Text(
            labels.empty,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _stagePaper,
              fontFamily: 'DejaVu Serif',
              fontSize: 25,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            labels.emptyHint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xffdedede)),
          ),
          const SizedBox(height: 15),
          FilledButton.icon(
            onPressed: _busy ? null : _back,
            style: FilledButton.styleFrom(
              backgroundColor: _stagePaper,
              foregroundColor: Theme.of(context).colorScheme.primary,
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: Text(labels.back),
          ),
        ],
      ),
    );
  }

  Widget _playbackBar(VideoEditorStrings labels, int frames) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: labels.start,
              color: _stagePaper,
              onPressed: _busy ? null : () => _seek(0),
              icon: const Icon(Icons.first_page),
            ),
          ),
        ),
        IconButton.filled(
          tooltip: _playing ? labels.pause : labels.play,
          style: IconButton.styleFrom(
            backgroundColor: _stagePaper,
            foregroundColor: colors.primary,
          ),
          onPressed: _busy || _sourcePreview != null ? null : _togglePlayback,
          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              '${videoTime(_frame)} / ${videoTime(frames)}',
              style: const TextStyle(
                color: _stagePaper,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _timelineActions(List<VideoClip> clips, VideoEditorStrings labels) {
    final index = clips.indexWhere(
      (clip) => clip.timelineStart <= _frame && _frame < clip.timelineEnd,
    );
    final localFrame = index < 0 ? 0 : _frame - clips[index].timelineStart;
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
