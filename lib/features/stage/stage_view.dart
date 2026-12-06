import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../library/catalog.dart';
import '../recording/stage_recorder.dart';
import 'stage_controller.dart';
import 'stage_input.dart';

export 'stage_controller.dart' show StageController;

class StageView extends StatefulWidget {
  const StageView({super.key, required this.controller, this.recorder});
  final StageRecorder? recorder;
  final StageController controller;

  @override
  State<StageView> createState() => _StageViewState();
}

class _StageViewState extends State<StageView>
    with SingleTickerProviderStateMixin {
  late final _ticker = createTicker(_tick);
  final _input = StageInput();
  final _paint = ValueNotifier(0);
  final _images = <CatalogItem, _StageImage>{};
  final _base = _StageBackground();
  int? _recordedRevision;
  int _previous = 0;
  double _remaining = 0;

  @override
  void initState() {
    super.initState();
    widget.recorder?.captureStage = _capture;
    widget.controller.addListener(_sync);
    _sync();
  }

  @override
  void didUpdateWidget(StageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recorder != widget.recorder) {
      if (oldWidget.recorder?.captureStage == _capture)
        oldWidget.recorder?.captureStage = null;
      widget.recorder?.captureStage = _capture;
    }
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_sync);
      oldWidget.controller.releaseAll();
      widget.controller.addListener(_sync);
      _sync();
    }
  }

  void _sync() {
    final items = widget.controller.items.toSet();
    for (final item
        in _images.keys.where((key) => !items.contains(key)).toList()) {
      _images.remove(item)!.dispose();
    }
    for (final item in items) {
      _images.putIfAbsent(item, () => _StageImage(item, _redraw, _applyMass));
    }
    _applyMass();
    if (!_ticker.isActive && widget.controller.moving) {
      _previous = 0;
      _remaining = 0;
      _ticker.start();
    }
    _redraw();
  }

  void _applyMass() {
    for (final object in widget.controller.objects) {
      final image = _images[object.item];
      if (!object.item.isFigure || image == null || image.mask == null)
        continue;
      for (final part in object.parts) {
        part.applySilhouette(image.contains);
      }
    }
  }

  Future<Uint8List?> _capture(bool force) async {
    final revision = _paint.value;
    if (!force && _recordedRevision == revision) return null;
    final picture = ui.PictureRecorder();
    const size = Size(StageRecorder.width * 1.0, StageRecorder.height * 1.0);
    // The exported frames use exactly the same artwork painter as the live stage.
    _StagePainter(
      widget.controller,
      _images,
      _paint,
    ).paint(Canvas(picture), size);
    final drawing = picture.endRecording();
    late ui.Image frame;
    try {
      frame = await drawing.toImage(StageRecorder.width, StageRecorder.height);
    } finally {
      drawing.dispose();
    }
    try {
      final bytes = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) throw StateError('Could not read the stage frame');
      _recordedRevision = revision;
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      frame.dispose();
    }
  }

  bool _opaqueAt(CatalogItem item, Offset pixel) =>
      _images[item]?.contains(pixel) ?? false;

  void _redraw() => _paint.value++;

  void _tick(Duration elapsed) {
    final now = elapsed.inMicroseconds;
    // Bound catch-up after a stall without changing the hinge solver's timestep.
    _remaining += math.min((now - _previous) / 1000000, 4 * stageTimeStep);
    _previous = now;
    while (_remaining >= stageTimeStep) {
      widget.controller.step();
      _remaining -= stageTimeStep;
    }
    _redraw();
    if (!widget.controller.moving) _ticker.stop();
  }

  @override
  void dispose() {
    if (widget.recorder?.captureStage == _capture)
      widget.recorder?.captureStage = null;
    widget.controller.removeListener(_sync);
    widget.controller.releaseAll();
    _input.dispose();
    _ticker.dispose();
    for (final image in _images.values) {
      image.dispose();
    }
    _paint.dispose();
    _base.invalidate();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: stageSize.aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / stageSize.width;
          return Listener(
            key: const ValueKey('stage-canvas'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) =>
                _input.down(widget.controller, e, scale, _opaqueAt),
            onPointerMove: (e) {
              if (_input.move(widget.controller, e, scale, _opaqueAt)) {
                _redraw();
              }
            },
            onPointerUp: (e) =>
                _input.up(widget.controller, e.pointer, timeStamp: e.timeStamp),
            onPointerCancel: (e) =>
                _input.up(widget.controller, e.pointer, cancelled: true),
            onPointerSignal: (e) =>
                _input.scroll(widget.controller, e, scale, _opaqueAt),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _StagePainter(
                  widget.controller,
                  _images,
                  _paint,
                  _base,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _StageImage {
  _StageImage(CatalogItem item, this.redraw, VoidCallback maskReady)
    : stream = item.imageProvider.resolve(ImageConfiguration.empty) {
    listener = ImageStreamListener((image, _) async {
      info?.dispose();
      info = image;
      redraw();
      if (item.fullScreenScenery) return;
      // A small alpha mask lets touches pass through transparent sprite margins.
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final width = (image.image.width / 6).ceil();
      final height = (image.image.height / 6).ceil();
      canvas.drawImageRect(
        image.image,
        Rect.fromLTWH(
          0,
          0,
          image.image.width.toDouble(),
          image.image.height.toDouble(),
        ),
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..filterQuality = FilterQuality.low,
      );
      final picture = recorder.endRecording();
      final small = await picture.toImage(width, height);
      picture.dispose();
      final bytes = await small.toByteData();
      small.dispose();
      if (info != image || bytes == null) return;
      maskWidth = width;
      maskHeight = height;
      mask = Uint8List(width * height);
      for (int i = 0; i < mask!.length; i++) {
        mask![i] = bytes.getUint8(4 * i + 3);
      }
      maskReady();
    });
    stream.addListener(listener);
  }

  final VoidCallback redraw;
  final ImageStream stream;
  late final ImageStreamListener listener;
  ImageInfo? info;
  Uint8List? mask;
  int maskWidth = 0, maskHeight = 0;

  bool contains(Offset pixel) {
    final image = info?.image;
    if (image == null) return false;
    if (mask == null) return true;
    final x = (pixel.dx * maskWidth / image.width).floor().clamp(
      0,
      maskWidth - 1,
    );
    final y = (pixel.dy * maskHeight / image.height).floor().clamp(
      0,
      maskHeight - 1,
    );
    return mask![y * maskWidth + x] > 16;
  }

  void dispose() {
    stream.removeListener(listener);
    info?.dispose();
    info = null;
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.stage, this.images, Listenable repaint, [this.cache])
    : super(repaint: repaint);
  final StageController stage;
  final Map<CatalogItem, _StageImage> images;
  final _StageBackground? cache;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / stageSize.width);
    final area = Offset.zero & stageSize;
    final paint = Paint()..filterQuality = FilterQuality.low;
    final base = cache;
    final bottomBackdrop = stage.backdrop != null && stage.layers.first == null;
    final backdrop = bottomBackdrop
        ? images[stage.backdrop]?.info?.image
        : null;
    void paintBackground(Canvas canvas) {
      _gradient(canvas, area);
      if (backdrop != null) _backdrop(canvas, area);
    }

    if (base == null) {
      // Record directly from the artwork, independently of preview resolution.
      paintBackground(canvas);
    } else {
      final image = base.resolve(
        backdrop,
        backdrop == null ? 1 : stage.backdropScale,
        backdrop == null ? 0 : stage.backdropAngle,
        backdrop != null && stage.backdropMirrored,
        paintBackground,
      );
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        area,
        paint,
      );
    }
    for (final object in stage.layers) {
      if (object == null) {
        if (!bottomBackdrop) _backdrop(canvas, area);
        continue;
      }
      final image = images[object.item]?.info?.image;
      if (image == null) continue;
      for (final part in object.parts) {
        final pos = part.body.position;
        canvas.save();
        canvas.translate(pos.x, pos.y);
        canvas.rotate(part.body.angle);
        if (part.mirrored) canvas.scale(-1.0, 1.0);
        canvas.drawImageRect(
          image,
          part.source,
          Rect.fromCenter(
            center: Offset.zero,
            width: part.size.width,
            height: part.size.height,
          ),
          paint,
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  void _gradient(Canvas canvas, Rect area) {
    canvas.drawRect(
      area,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.9,
          colors: [Color(0xfffff8dd), Color(0xffe6d5aa)],
        ).createShader(area),
    );
  }

  void _backdrop(Canvas canvas, Rect area) {
    final backdrop = images[stage.backdrop]?.info?.image;
    if (backdrop == null) return;
    final center = area.center;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(stage.backdropAngle);
    canvas.scale(
      stage.backdropMirrored ? -stage.backdropScale : stage.backdropScale,
      stage.backdropScale,
    );
    canvas.translate(-center.dx, -center.dy);
    paintImage(
      canvas: canvas,
      rect: area,
      image: backdrop,
      alignment: Alignment.topCenter,
      fit: BoxFit.cover,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StagePainter oldDelegate) =>
      oldDelegate.stage != stage || oldDelegate.images != images;
}

// Keep the stationary light and bottom backdrop out of the per-frame puppet draw.
class _StageBackground {
  ui.Image? _image;
  (ui.Image?, double, double, bool)? _key;

  ui.Image resolve(
    ui.Image? backdrop,
    double scale,
    double angle,
    bool mirrored,
    void Function(Canvas) draw,
  ) {
    final key = (backdrop, scale, angle, mirrored);
    if (_key != key || _image == null) {
      invalidate();
      final recorder = ui.PictureRecorder();
      // The paper light varies slowly. A small texture fits in cache even on software renderers.
      final width = backdrop == null
          ? 160
          : (backdrop.width > 960 ? 1920 : 960);
      final canvas = Canvas(recorder)..scale(width / stageSize.width);
      draw(canvas);
      final picture = recorder.endRecording();
      try {
        _image = picture.toImageSync(width, width * 9 ~/ 16);
        _key = key;
      } finally {
        picture.dispose();
      }
    }
    return _image!;
  }

  void invalidate() {
    _image?.dispose();
    _image = null;
    _key = null;
  }
}
