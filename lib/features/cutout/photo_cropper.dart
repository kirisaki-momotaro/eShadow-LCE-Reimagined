import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/cutout_strings.dart';

class PhotoCropper extends StatefulWidget {
  const PhotoCropper({
    super.key,
    required this.photo,
    required this.size,
    required this.initial,
  });
  final Uint8List photo;
  final Size size;
  final Rect initial;

  @override
  State<PhotoCropper> createState() => _PhotoCropperState();
}

class _PhotoCropperState extends State<PhotoCropper> {
  late Rect _crop = widget.initial;
  Rect _before = Rect.zero;
  Offset _anchor = Offset.zero;
  int _handle = -1;
  Rect get _full => Offset.zero & widget.size;
  List<Offset> get _corners => [
    _crop.topLeft,
    _crop.topRight,
    _crop.bottomRight,
    _crop.bottomLeft,
  ];

  @override
  Widget build(BuildContext context) {
    final labels = CutoutStrings(Localizations.localeOf(context));
    return Scaffold(
      appBar: AppBar(
        title: Text(labels.crop),
        actions: [
          TextButton(
            onPressed: _crop == _full
                ? null
                : () => setState(() => _crop = _full),
            child: Text(labels.reset),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(labels.cropHint),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: LayoutBuilder(
                builder: (context, box) {
                  final scale = math.min(
                    box.maxWidth / widget.size.width,
                    box.maxHeight / widget.size.height,
                  );
                  final size = widget.size * scale;
                  final selection = Rect.fromPoints(
                    _crop.topLeft * scale,
                    _crop.bottomRight * scale,
                  );
                  return Center(
                    child: SizedBox.fromSize(
                      size: size,
                      child: GestureDetector(
                        key: const ValueKey('crop-surface'),
                        onPanDown: (event) {
                          _before = _crop;
                          _anchor = event.localPosition / scale;
                          final corners = _corners;
                          _handle = corners.indexWhere(
                            (p) => ((p - _anchor) * scale).distance <= 24,
                          );
                          if (_handle < 0 &&
                              (_crop == _full || !_crop.contains(_anchor)))
                            _handle = 4;
                        },
                        onPanUpdate: (event) {
                          final cursor = event.localPosition / scale;
                          final p = Offset(
                            cursor.dx.clamp(0, widget.size.width),
                            cursor.dy.clamp(0, widget.size.height),
                          );
                          if (_handle < 0) {
                            final delta = p - _anchor;
                            setState(
                              () => _crop = _before.shift(
                                Offset(
                                  delta.dx.clamp(
                                    -_before.left,
                                    _full.right - _before.right,
                                  ),
                                  delta.dy.clamp(
                                    -_before.top,
                                    _full.bottom - _before.bottom,
                                  ),
                                ),
                              ),
                            );
                          } else {
                            final fixed = _handle == 4
                                ? _anchor
                                : [
                                    _before.bottomRight,
                                    _before.bottomLeft,
                                    _before.topLeft,
                                    _before.topRight,
                                  ][_handle];
                            final rect = Rect.fromPoints(
                              p,
                              fixed,
                            ).intersect(_full);
                            if (rect.width >= 1 && rect.height >= 1)
                              setState(() => _crop = rect);
                          }
                        },
                        onPanCancel: () => setState(() => _crop = _before),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(widget.photo, fit: BoxFit.fill),
                            CustomPaint(painter: _CropOverlay(selection)),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  Rect.fromLTRB(
                    _crop.left.floorToDouble(),
                    _crop.top.floorToDouble(),
                    _crop.right.ceilToDouble(),
                    _crop.bottom.ceilToDouble(),
                  ).intersect(_full),
                ),
                icon: const Icon(Icons.check),
                label: Text(labels.applyCrop),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CropOverlay extends CustomPainter {
  const _CropOverlay(this.selection);
  final Rect selection;
  @override
  void paint(Canvas canvas, Size size) {
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(selection);
    canvas.drawPath(mask, Paint()..color = const Color(0x88000000));
    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(selection, border);
    for (final ratio in [1 / 3, 2 / 3]) {
      final x = selection.left + selection.width * ratio,
          y = selection.top + selection.height * ratio;
      final line = Paint()..color = const Color(0x88ffffff);
      canvas.drawLine(
        Offset(x, selection.top),
        Offset(x, selection.bottom),
        line,
      );
      canvas.drawLine(
        Offset(selection.left, y),
        Offset(selection.right, y),
        line,
      );
    }
    for (final corner in [
      selection.topLeft,
      selection.topRight,
      selection.bottomLeft,
      selection.bottomRight,
    ]) {
      canvas.drawCircle(corner, 6, Paint()..color = Colors.black);
      canvas.drawCircle(corner, 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_CropOverlay oldDelegate) =>
      selection != oldDelegate.selection;
}

Future<Uint8List> cropPhoto(Uint8List png, Rect area) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    final source = (await codec.getNextFrame()).image;
    try {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(
        source,
        area,
        Offset.zero & area.size,
        Paint()..filterQuality = FilterQuality.none,
      );
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(
          area.width.toInt(),
          area.height.toInt(),
        );
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          if (bytes == null) throw StateError('Could not encode cropped image');
          return bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
    }
  } finally {
    codec.dispose();
  }
}
