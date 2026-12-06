import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/video_editor_strings.dart';
import '../recording/video_project.dart';
import 'video_trim_handle.dart';

String videoTime(int frames) {
  final centiseconds = frames * 100 ~/ VideoProject.fps;
  final minutes = centiseconds ~/ 6000;
  final seconds = (centiseconds ~/ 100 % 60).toString().padLeft(2, '0');
  final fraction = (centiseconds % 100).toString().padLeft(2, '0');
  return '$minutes:$seconds.$fraction';
}

class VideoTimeline extends StatefulWidget {
  const VideoTimeline({
    super.key,
    required this.clips,
    required this.frame,
    required this.selected,
    required this.enabled,
    required this.onSeek,
    required this.onSelect,
    required this.onMove,
    required this.onEdgePreview,
    required this.onEdgeDone,
    required this.onCancelPreview,
    required this.thumbnailAt,
    required this.headerAction,
  });

  final List<VideoClip> clips;
  final int frame;
  final int? selected;
  final bool enabled;
  final ValueChanged<int> onSeek;
  final void Function(int clipIndex, int frame) onSelect;
  final void Function(int clipIndex, int targetFrame) onMove;
  final void Function(int clipIndex, int sourceFrame) onEdgePreview;
  final void Function(int clipIndex, int start, int end) onEdgeDone;
  final VoidCallback onCancelPreview;
  final Future<Uint8List> Function(int frame) thumbnailAt;
  final Widget headerAction;

  @override
  State<VideoTimeline> createState() => _VideoTimelineState();
}

class _VideoTimelineState extends State<VideoTimeline> {
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  _EdgeDrag? _drag;
  _ClipMove? _move;
  Timer? _edgeScroll;
  double _pixelsPerFrame = 12;
  static const _minPixelsPerFrame = .75;
  static const _maxPixelsPerFrame = 48.0;
  static const _trailingFrames = VideoProject.fps * 2;
  static const _rulerHeight = 32.0;
  static const _trackHeight = 76.0;
  static const _inset = 14.0;
  static const _paper = Color(0xfff4f4f4);

  @override
  void didUpdateWidget(VideoTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.clips, oldWidget.clips)) {
      _drag = null;
      _move = null;
      _edgeScroll?.cancel();
      _edgeScroll = null;
    }
  }

  @override
  void dispose() {
    _edgeScroll?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _updateEdge(double pointerX) {
    final drag = _drag;
    if (drag == null) return;
    final delta = ((pointerX - drag.pointerX) / _pixelsPerFrame).round();
    if (!drag.move(delta)) return;
    setState(() {});
    widget.onEdgePreview(
      drag.slot.index,
      drag.leading ? drag.start : drag.end - 1,
    );
  }

  void _finishEdge({bool canceled = false}) {
    final drag = _drag;
    if (drag == null) return;
    setState(() => _drag = null);
    if (!canceled && drag.changed) {
      widget.onEdgeDone(drag.slot.index, drag.start, drag.end);
    } else {
      widget.onCancelPreview();
    }
  }

  void _stepEdge(_ClipSlot slot, bool leading, int delta) {
    final drag = _EdgeDrag(slot, leading, 0);
    if (drag.move(delta)) widget.onEdgeDone(slot.index, drag.start, drag.end);
  }

  void _zoom(double factor) {
    final pixelsPerFrame = (_pixelsPerFrame * factor).clamp(
      _minPixelsPerFrame,
      _maxPixelsPerFrame,
    );
    if (pixelsPerFrame == _pixelsPerFrame || !_scroll.hasClients) return;
    final position = _scroll.position;
    final playheadX = _xAtFrame(widget.frame) - position.pixels;
    final anchorX = playheadX >= 0 && playheadX <= position.viewportDimension
        ? playheadX
        : position.viewportDimension / 2;
    final frame = (position.pixels + anchorX - _inset) / _pixelsPerFrame;
    final offset = _inset + frame * pixelsPerFrame - anchorX;
    setState(() => _pixelsPerFrame = pixelsPerFrame);
    // Clamp against the scroll extent after laying out the scaled track.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    });
  }

  double _xAtFrame(int frame) => _inset + frame * _pixelsPerFrame;

  int _frameAtX(double x) =>
      math.max(0, ((x - _inset) / _pixelsPerFrame).round());

  double? _moveX(double globalX) {
    final viewport = _viewport.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null) return null;
    return viewport.globalToLocal(Offset(globalX, 0)).dx;
  }

  void _updateMove(double globalX) {
    final move = _move;
    if (move == null || !_scroll.hasClients) return;
    final x = _moveX(globalX);
    if (x == null) return;
    final position = _scroll.position;
    final pointerFrame = _frameAtX(
      x.clamp(0, position.viewportDimension) + position.pixels,
    );
    setState(() {
      move.globalX = globalX;
      move.frame = math.max(
        0,
        move.slot.clip.timelineStart + pointerFrame - move.anchorFrame,
      );
    });
    final direction = x < 28
        ? -1
        : x > position.viewportDimension - 28
        ? 1
        : 0;
    if (direction == 0) {
      _edgeScroll?.cancel();
      _edgeScroll = null;
    } else {
      _edgeScroll ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
        final active = _move;
        if (active == null || !_scroll.hasClients) return;
        final local = _moveX(active.globalX);
        if (local == null) return;
        final position = _scroll.position;
        final delta = local < 28
            ? -10
            : local > position.viewportDimension - 28
            ? 10
            : 0;
        final next = (position.pixels + delta).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
        if (next != position.pixels) _scroll.jumpTo(next);
        _updateMove(active.globalX);
      });
    }
  }

  void _finishMove({bool canceled = false}) {
    final move = _move;
    _edgeScroll?.cancel();
    _edgeScroll = null;
    if (move == null) return;
    setState(() => _move = null);
    if (!canceled && move.frame != move.slot.clip.timelineStart) {
      widget.onMove(move.slot.index, move.frame);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = VideoEditorStrings(Localizations.localeOf(context));
    final canZoom = _drag == null && _move == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              labels.takes,
              style: const TextStyle(
                fontFamily: 'DejaVu Serif',
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: labels.zoomOut,
                  onPressed: canZoom && _pixelsPerFrame > _minPixelsPerFrame
                      ? () => _zoom(.5)
                      : null,
                  icon: const Icon(Icons.zoom_out),
                ),
                IconButton(
                  tooltip: labels.zoomIn,
                  onPressed: canZoom && _pixelsPerFrame < _maxPixelsPerFrame
                      ? () => _zoom(2)
                      : null,
                  icon: const Icon(Icons.zoom_in),
                ),
                widget.headerAction,
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        _track(labels),
      ],
    );
  }

  Widget _track(VideoEditorStrings labels) {
    final colors = Theme.of(context).colorScheme;
    final clips = widget.clips;
    final frameCount = clips.isEmpty ? 0 : clips.last.timelineEnd;
    return LayoutBuilder(
      builder: (context, constraints) {
        final slots = [
          for (final (index, clip) in clips.indexed)
            _ClipSlot(
              index,
              clip,
              math.max(
                clip.minStart,
                clip.start +
                    (index == 0 ? 0 : clips[index - 1].timelineEnd) -
                    clip.timelineStart,
              ),
              index == clips.length - 1
                  ? clip.maxEnd
                  : math.min(
                      clip.maxEnd,
                      clip.end +
                          clips[index + 1].timelineStart -
                          clip.timelineEnd,
                    ),
            ),
        ];
        final contentWidth = math.max(
          constraints.maxWidth,
          _xAtFrame(frameCount + _trailingFrames) + _inset,
        );
        final drag = _drag;
        final playhead = drag == null
            ? _xAtFrame(widget.frame)
            : _xAtFrame(drag.leading ? drag.timelineStart : drag.timelineEnd);
        int seekAt(double x) =>
            _frameAtX(x).clamp(0, math.max(0, frameCount - 1));

        final visibleFrames = _frameAtX(contentWidth - _inset);
        final tickSeconds = const [1, 2, 5].firstWhere(
          (seconds) => seconds * VideoProject.fps * _pixelsPerFrame >= 60,
        );
        final tickStep = VideoProject.fps * tickSeconds;
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            dragDevices: {
              ...ScrollConfiguration.of(context).dragDevices,
              PointerDeviceKind.mouse,
            },
          ),
          child: Scrollbar(
            key: _viewport,
            controller: _scroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: contentWidth,
                height: _rulerHeight + _trackHeight,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xff292929),
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: _rulerHeight,
                      child: GestureDetector(
                        key: const ValueKey('timeline-ruler'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: widget.enabled
                            ? (d) => widget.onSeek(seekAt(d.localPosition.dx))
                            : null,
                        onHorizontalDragStart: widget.enabled
                            ? (d) => widget.onSeek(seekAt(d.localPosition.dx))
                            : null,
                        onHorizontalDragUpdate: widget.enabled
                            ? (d) => widget.onSeek(seekAt(d.localPosition.dx))
                            : null,
                        child: Stack(
                          children: [
                            for (
                              var frame = 0;
                              frame <= visibleFrames;
                              frame += tickStep
                            )
                              Positioned(
                                left: _xAtFrame(frame),
                                top: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      videoTime(frame).split('.').first,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(color: _paper),
                                    ),
                                    const SizedBox(height: 3),
                                    const SizedBox(
                                      width: 1,
                                      height: 7,
                                      child: ColoredBox(
                                        color: Color(0xffb7b7b7),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(
                      top: _rulerHeight,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: widget.enabled
                            ? (event) =>
                                  widget.onSeek(seekAt(event.localPosition.dx))
                            : null,
                      ),
                    ),
                    for (final slot in slots)
                      if (drag?.slot.index != slot.index)
                        _clip(slot, labels, colors),
                    if (drag != null)
                      _clip(drag.slot, labels, colors, drag: drag),
                    if (_move case final move?)
                      Positioned(
                        left: _xAtFrame(move.frame).clamp(0, contentWidth - 3),
                        top: _rulerHeight,
                        bottom: 0,
                        width: 3,
                        child: const IgnorePointer(
                          child: ColoredBox(color: _paper),
                        ),
                      ),
                    Positioned(
                      left: (playhead - 7).clamp(0, contentWidth - 14),
                      top: 16,
                      bottom: 0,
                      width: 14,
                      child: const IgnorePointer(
                        child: Column(
                          children: [
                            SizedBox(
                              height: 9,
                              width: 10,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _paper,
                                  border: Border.fromBorderSide(
                                    BorderSide(color: Color(0xff191919)),
                                  ),
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: SizedBox(
                                width: 4,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: _paper,
                                    border: Border.symmetric(
                                      vertical: BorderSide(
                                        color: Color(0xff191919),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _clip(
    _ClipSlot slot,
    VideoEditorStrings labels,
    ColorScheme colors, {
    _EdgeDrag? drag,
  }) {
    final selected = widget.selected == slot.index;
    final duration = drag == null
        ? slot.clip.frameCount
        : drag.end - drag.start;
    final left = _xAtFrame(drag?.timelineStart ?? slot.clip.timelineStart);
    final width = duration * _pixelsPerFrame;
    return Positioned(
      key: ValueKey(slot.index),
      left: left,
      top: _rulerHeight,
      height: _trackHeight,
      width: width,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragStart: widget.enabled
                  ? (event) {
                      final x = _moveX(event.globalPosition.dx);
                      if (x == null || !_scroll.hasClients) return;
                      _move = _ClipMove(
                        slot,
                        event.globalPosition.dx,
                        _frameAtX(x + _scroll.offset),
                      );
                      _updateMove(event.globalPosition.dx);
                    }
                  : null,
              onHorizontalDragUpdate: widget.enabled
                  ? (event) => _updateMove(event.globalPosition.dx)
                  : null,
              onHorizontalDragEnd: widget.enabled ? (_) => _finishMove() : null,
              onHorizontalDragCancel: widget.enabled
                  ? () => _finishMove(canceled: true)
                  : null,
              child: Opacity(
                opacity: _move?.slot.index == slot.index ? .35 : 1,
                child: Semantics(
                  selected: selected,
                  child: Material(
                    color: colors.surfaceContainerHighest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: BorderSide(
                        color: selected ? _paper : const Color(0xff858585),
                        width: selected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: ValueKey('timeline-clip-${slot.index}'),
                      mouseCursor: SystemMouseCursors.grab,
                      onTap: widget.enabled
                          ? () => widget.onSelect(
                              slot.index,
                              slot.clip.timelineStart +
                                  slot.clip.frameCount ~/ 2,
                            )
                          : null,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final samples = (constraints.maxWidth / 96)
                              .ceil()
                              .clamp(1, 4);
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < samples; i++)
                                    Expanded(
                                      child: _Thumbnail(
                                        bytes: widget.thumbnailAt(
                                          slot.clip.timelineStart +
                                              (slot.clip.frameCount - 1) *
                                                  i ~/
                                                  samples,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: ColoredBox(
                                  color: const Color(0xd9191919),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: selected ? 24 : 6,
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        '${labels.take(slot.clip.takeNumber)} · ${videoTime(duration)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (selected)
            for (final leading in [true, false])
              Positioned(
                left: leading ? 0 : null,
                right: leading ? null : 0,
                top: 0,
                bottom: 0,
                width: math.min(36, width / 3),
                child: VideoTrimHandle(
                  key: ValueKey(leading ? 'trim-start' : 'trim-end'),
                  label: leading ? labels.trimStart : labels.trimEnd,
                  leading: leading,
                  enabled: widget.enabled,
                  onStart: (x) {
                    setState(() => _drag = _EdgeDrag(slot, leading, x));
                    widget.onEdgePreview(
                      slot.index,
                      leading ? slot.clip.start : slot.clip.end - 1,
                    );
                  },
                  onUpdate: _updateEdge,
                  onEnd: _finishEdge,
                  onCancel: () => _finishEdge(canceled: true),
                  onStep: (delta) => _stepEdge(slot, leading, delta),
                ),
              ),
        ],
      ),
    );
  }
}

class _ClipSlot {
  const _ClipSlot(this.index, this.clip, this.minStart, this.maxEnd);

  final int index;
  final VideoClip clip;
  final int minStart, maxEnd;
}

class _ClipMove {
  _ClipMove(this.slot, this.globalX, this.anchorFrame)
    : frame = slot.clip.timelineStart;

  final _ClipSlot slot;
  final int anchorFrame;
  double globalX;
  int frame;
}

class _EdgeDrag {
  _EdgeDrag(this.slot, this.leading, this.pointerX)
    : start = slot.clip.start,
      end = slot.clip.end;
  final _ClipSlot slot;
  final bool leading;
  final double pointerX;
  int start, end;
  int get timelineStart => slot.clip.timelineStart + start - slot.clip.start;
  int get timelineEnd => timelineStart + end - start;
  bool get changed => start != slot.clip.start || end != slot.clip.end;

  bool move(int delta) {
    final clip = slot.clip;
    final previous = leading ? start : end;
    if (leading) {
      start = (clip.start + delta).clamp(slot.minStart, end - 1);
    } else {
      end = (clip.end + delta).clamp(start + 1, slot.maxEnd);
    }
    return previous != (leading ? start : end);
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.bytes});
  final Future<Uint8List> bytes;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: bytes,
    builder: (context, snapshot) {
      final image = snapshot.data;
      return image == null
          ? const Center(child: Icon(Icons.movie_outlined))
          : Image.memory(
              image,
              cacheWidth: 168,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            );
    },
  );
}
