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
    required this.onEdgePreview,
    required this.onEdgeDone,
    required this.onCancelPreview,
    required this.thumbnailAt,
  });

  final List<VideoClip> clips;
  final int frame;
  final int? selected;
  final bool enabled;
  final ValueChanged<int> onSeek;
  final void Function(int clipIndex, int frame) onSelect;
  final void Function(int clipIndex, int sourceFrame) onEdgePreview;
  final void Function(int clipIndex, int start, int end) onEdgeDone;
  final VoidCallback onCancelPreview;
  final Future<Uint8List> Function(int frame) thumbnailAt;

  @override
  State<VideoTimeline> createState() => _VideoTimelineState();
}

class _VideoTimelineState extends State<VideoTimeline> {
  final _scroll = ScrollController();
  _EdgeDrag? _drag;
  static const _rulerHeight = 32.0;
  static const _trackHeight = 76.0;
  static const _inset = 14.0;

  @override
  void didUpdateWidget(VideoTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.clips, oldWidget.clips)) _drag = null;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _updateEdge(double pointerX) {
    final drag = _drag;
    if (drag == null) return;
    final delta = ((pointerX - drag.pointerX) / drag.slot.pixelsPerFrame)
        .round();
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

  @override
  Widget build(BuildContext context) {
    final labels = VideoEditorStrings(Localizations.localeOf(context));
    final colors = Theme.of(context).colorScheme;
    final frameCount = widget.clips.fold(
      0,
      (total, clip) => total + clip.frameCount,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final pixelsPerFrame =
            ((constraints.maxWidth - 2 * _inset) / frameCount).clamp(2.0, 12.0);
        var left = _inset;
        var startFrame = 0;
        final slots = <_ClipSlot>[];
        for (final (index, clip) in widget.clips.indexed) {
          final width = math.max(76.0, clip.frameCount * pixelsPerFrame);
          slots.add(_ClipSlot(index, clip, startFrame, left, width));
          left += width + 4;
          startFrame += clip.frameCount;
        }
        final contentWidth = math.max(constraints.maxWidth, left + _inset);
        final current = slots.lastWhere(
          (slot) => slot.firstFrame <= widget.frame,
          orElse: () => slots.first,
        );
        final drag = _drag;
        final playhead = drag == null
            ? current.xAt(widget.frame)
            : drag.leading
            ? drag.slot.left +
                  (drag.start - drag.slot.clip.start) * drag.slot.pixelsPerFrame
            : drag.slot.right +
                  (drag.end - drag.slot.clip.end) * drag.slot.pixelsPerFrame;
        int seekAt(double x) {
          final slot = slots.lastWhere(
            (slot) => slot.left <= x,
            orElse: () => slots.first,
          );
          return slot.frameAt(x - slot.left);
        }

        final secondsPerTick = (65 / pixelsPerFrame / VideoProject.fps)
            .ceil()
            .clamp(1, 60);
        final tickStep = (VideoProject.fps * secondsPerTick).toInt();
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            dragDevices: {
              ...ScrollConfiguration.of(context).dragDevices,
              PointerDeviceKind.mouse,
            },
          ),
          child: Scrollbar(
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
                              frame < frameCount;
                              frame += tickStep
                            )
                              Positioned(
                                left: slots
                                    .lastWhere(
                                      (slot) => slot.firstFrame <= frame,
                                    )
                                    .xAt(frame),
                                top: 3,
                                child: Text(
                                  videoTime(frame).split('.').first,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    for (final slot in slots)
                      if (drag?.slot.index != slot.index)
                        _clip(slot, labels, colors),
                    if (drag != null)
                      _clip(drag.slot, labels, colors, drag: drag),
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
                                  color: Color(0xffbe4435),
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: SizedBox(
                                width: 2,
                                child: ColoredBox(color: Color(0xffbe4435)),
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
    final left =
        slot.left +
        (drag == null
            ? 0.0
            : (drag.start - slot.clip.start) * slot.pixelsPerFrame);
    final right =
        slot.right +
        (drag == null ? 0.0 : (drag.end - slot.clip.end) * slot.pixelsPerFrame);
    final width = math.max(41.0, right - left);
    return Positioned(
      key: ValueKey(slot.index),
      left: left,
      top: _rulerHeight,
      height: _trackHeight,
      width: width,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              selected: selected,
              child: Material(
                color: colors.surfaceContainerHighest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                  side: BorderSide(
                    color: selected ? colors.primary : colors.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('timeline-clip-${slot.index}'),
                  onTap: widget.enabled
                      ? () => widget.onSelect(
                          slot.index,
                          slot.firstFrame + slot.clip.frameCount ~/ 2,
                        )
                      : null,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final samples = (constraints.maxWidth / 96).ceil().clamp(
                        1,
                        4,
                      );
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
                                      slot.firstFrame +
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
                              color: const Color(0xd91e1d1b),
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
          if (selected)
            for (final leading in [true, false])
              Positioned(
                left: leading ? 0 : null,
                right: leading ? null : 0,
                top: 0,
                bottom: 0,
                width: math.min(36, width / 2),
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
  const _ClipSlot(
    this.index,
    this.clip,
    this.firstFrame,
    this.left,
    this.width,
  );
  final int index;
  final VideoClip clip;
  final int firstFrame;
  final double left, width;
  double get pixelsPerFrame => width / clip.frameCount;
  double get right => left + width;
  double xAt(int frame) => left + (frame - firstFrame) * pixelsPerFrame;
  int frameAt(double localX) =>
      firstFrame +
      (localX / pixelsPerFrame).round().clamp(0, clip.frameCount - 1);
}

class _EdgeDrag {
  _EdgeDrag(this.slot, this.leading, this.pointerX)
    : start = slot.clip.start,
      end = slot.clip.end;
  final _ClipSlot slot;
  final bool leading;
  final double pointerX;
  int start, end;
  bool get changed => start != slot.clip.start || end != slot.clip.end;

  bool move(int delta) {
    final clip = slot.clip;
    final previous = leading ? start : end;
    if (leading) {
      start = (clip.start + delta).clamp(clip.minStart, end - 1);
    } else {
      end = (clip.end + delta).clamp(start + 1, clip.maxEnd);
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
