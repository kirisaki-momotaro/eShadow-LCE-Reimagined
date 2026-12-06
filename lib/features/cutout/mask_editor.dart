import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/mask_editor_strings.dart';

enum _Mode { erase, restore }

class MaskEditor extends StatefulWidget {
  const MaskEditor({super.key, required this.original, required this.cutout});

  final Uint8List original;
  final Uint8List cutout;

  @override
  State<MaskEditor> createState() => _MaskEditorState();
}

class _MaskEditorState extends State<MaskEditor> {
  final _focus = FocusNode();
  final _strokes = <_Stroke>[];
  _MaskImages? _images;
  _Mode _mode = _Mode.erase;
  double _diameter = 28;
  Offset? _cursor;
  int? _pointer;
  bool _openFailed = false;
  bool _applying = false;
  bool _applyFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    ui.Image? original;
    ui.Image? cutout;
    try {
      final source = original = await _decode(widget.original);
      final masked = cutout = await _decode(widget.cutout);
      if (source.width != masked.width || source.height != masked.height) {
        throw const FormatException('Different cutout dimensions');
      }
      if (!mounted) return;
      setState(() => _images = _MaskImages(source, masked));
      original = null;
      cutout = null;
    } catch (error) {
      debugPrint('Could not open mask editor: $error');
      if (mounted) setState(() => _openFailed = true);
    } finally {
      original?.dispose();
      cutout?.dispose();
    }
  }

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _images?.dispose();
    super.dispose();
  }

  void _startStroke(Offset point, double scale) {
    _strokes.add(_Stroke(_mode, _diameter / scale, [point]));
    _cursor = point;
    _applyFailed = false;
  }

  Future<void> _apply() async {
    if (_applying || _pointer != null) return;
    if (_strokes.isEmpty) {
      Navigator.pop(context, widget.cutout);
      return;
    }
    final images = _images!;
    setState(() {
      _applying = true;
      _applyFailed = false;
    });
    try {
      final recorder = ui.PictureRecorder();
      images.draw(Canvas(recorder), _strokes);
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(
          images.cutout.width,
          images.cutout.height,
        );
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) throw StateError('Could not encode cutout');
          if (mounted) {
            Navigator.pop(
              context,
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            );
          }
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (error) {
      debugPrint('Could not render mask edits: $error');
      if (mounted) setState(() => _applyFailed = true);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = MaskEditorStrings(Localizations.localeOf(context));
    final colors = Theme.of(context).colorScheme;
    final enabled = _images != null && !_applying && _pointer == null;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      labels.title,
                      style: const TextStyle(
                        fontFamily: 'DejaVu Serif',
                        fontWeight: FontWeight.w700,
                        fontSize: 26,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: _applying
                            ? null
                            : () => Navigator.pop(context),
                        child: Text(labels.cancel),
                      ),
                      FilledButton(
                        onPressed: enabled ? _apply : null,
                        child: Text(_applying ? labels.applying : labels.apply),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: colors.primary,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: _images != null
                        ? _canvas(_images!, labels)
                        : _openFailed
                        ? Text(
                            labels.openFailed,
                            style: TextStyle(color: colors.onPrimary),
                          )
                        : CircularProgressIndicator(color: colors.onPrimary),
                  ),
                ),
              ),
            ),
            if (_applyFailed)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Text(labels.applyFailed),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                runSpacing: 4,
                children: [
                  SegmentedButton<_Mode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: _Mode.erase,
                        label: Text(labels.erase),
                      ),
                      ButtonSegment(
                        value: _Mode.restore,
                        label: Text(labels.restore),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: enabled
                        ? (selected) => setState(() => _mode = selected.single)
                        : null,
                  ),
                  SizedBox(
                    width: 240,
                    child: Row(
                      children: [
                        Text(labels.brushSize),
                        Expanded(
                          child: Slider(
                            min: 4,
                            max: 80,
                            divisions: 38,
                            value: _diameter,
                            label: _diameter.round().toString(),
                            semanticFormatterCallback: (value) =>
                                '${labels.brushSize} ${value.round()}',
                            onChanged: enabled
                                ? (value) => setState(() => _diameter = value)
                                : null,
                          ),
                        ),
                        Text(_diameter.round().toString()),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: enabled && _strokes.isNotEmpty
                        ? () => setState(() {
                            _strokes.removeLast();
                            _applyFailed = false;
                          })
                        : null,
                    icon: const Icon(Icons.undo, size: 18),
                    label: Text(labels.undo),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canvas(_MaskImages images, MaskEditorStrings labels) => AspectRatio(
    aspectRatio: images.size.aspectRatio,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final scale = constraints.maxWidth / images.size.width;
        Offset imagePoint(Offset point) => _inside(point / scale, images.size);
        return Focus(
          focusNode: _focus,
          onKeyEvent: (_, event) {
            if (_applying || _pointer != null || event is KeyUpEvent) {
              return KeyEventResult.ignored;
            }
            final current = _cursor ?? images.size.center(Offset.zero);
            final step = 5 / scale;
            final delta = switch (event.logicalKey) {
              LogicalKeyboardKey.arrowLeft => Offset(-step, 0),
              LogicalKeyboardKey.arrowRight => Offset(step, 0),
              LogicalKeyboardKey.arrowUp => Offset(0, -step),
              LogicalKeyboardKey.arrowDown => Offset(0, step),
              _ => null,
            };
            if (delta != null) {
              setState(() => _cursor = _inside(current + delta, images.size));
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.space) {
              if (event is KeyDownEvent)
                setState(() => _startStroke(current, scale));
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Semantics(
            label: labels.canvas,
            hint: labels.canvasHint,
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              onHover: (event) {
                if (_pointer == null) {
                  setState(() => _cursor = imagePoint(event.localPosition));
                }
              },
              onExit: (_) {
                if (_pointer == null) setState(() => _cursor = null);
              },
              child: Listener(
                key: const ValueKey('mask-canvas'),
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  if (_pointer != null ||
                      _applying ||
                      event.buttons != kPrimaryButton)
                    return;
                  _focus.requestFocus();
                  setState(() {
                    _pointer = event.pointer;
                    _startStroke(imagePoint(event.localPosition), scale);
                  });
                },
                onPointerMove: (event) {
                  if (event.pointer != _pointer) return;
                  setState(() {
                    _cursor = imagePoint(event.localPosition);
                    _strokes.last.points.add(_cursor!);
                  });
                },
                onPointerUp: (event) {
                  if (event.pointer != _pointer) return;
                  setState(() {
                    _pointer = null;
                    if (event.kind != PointerDeviceKind.mouse) _cursor = null;
                  });
                },
                onPointerCancel: (event) {
                  if (event.pointer != _pointer) return;
                  setState(() {
                    _pointer = null;
                    _cursor = null;
                    _strokes.removeLast();
                  });
                },
                child: CustomPaint(
                  painter: _MaskPainter(
                    images,
                    _strokes,
                    _cursor,
                    _diameter,
                    scale,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  static Offset _inside(Offset point, Size size) =>
      Offset(point.dx.clamp(0, size.width), point.dy.clamp(0, size.height));
}

class _Stroke {
  _Stroke(this.mode, this.diameter, this.points);

  final _Mode mode;
  final double diameter;
  final List<Offset> points;
}

class _MaskImages {
  _MaskImages(this.original, this.cutout);

  final ui.Image original;
  final ui.Image cutout;
  late final _restore = ui.ImageShader(
    original,
    TileMode.clamp,
    TileMode.clamp,
    Float64List.fromList(const [
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
    ]),
  );

  Size get size => Size(cutout.width.toDouble(), cutout.height.toDouble());

  void draw(Canvas canvas, List<_Stroke> strokes) {
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawImage(cutout, Offset.zero, Paint());
    for (final stroke in strokes) {
      final paint = Paint()
        ..strokeWidth = stroke.diameter
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (stroke.mode == _Mode.erase) {
        paint.blendMode = BlendMode.dstOut;
      } else {
        paint
          ..blendMode = BlendMode.src
          ..shader = _restore;
      }
      if (stroke.points.length == 1) {
        canvas.drawCircle(stroke.points.single, stroke.diameter / 2, paint);
      } else {
        final path = Path()..addPolygon(stroke.points, false);
        canvas.drawPath(path, paint..style = PaintingStyle.stroke);
      }
    }
    canvas.restore();
  }

  void dispose() {
    _restore.dispose();
    original.dispose();
    cutout.dispose();
  }
}

class _MaskPainter extends CustomPainter {
  _MaskPainter(
    this.images,
    this.strokes,
    this.cursor,
    this.diameter,
    this.scale,
  );

  final _MaskImages images;
  final List<_Stroke> strokes;
  final Offset? cursor;
  final double diameter, scale;

  @override
  void paint(Canvas canvas, Size size) {
    const square = 14.0;
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xfff6f6f6), BlendMode.src);
    final checker = Paint()..color = const Color(0xffdcdcdc);
    for (var y = 0; y * square < size.height; y++) {
      for (var x = y % 2; x * square < size.width; x += 2) {
        canvas.drawRect(
          Rect.fromLTWH(x * square, y * square, square, square),
          checker,
        );
      }
    }
    canvas.save();
    canvas.scale(scale);
    images.draw(canvas, strokes);
    canvas.restore();
    if (cursor case final point?) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white;
      canvas.drawCircle(point * scale, diameter / 2, ring);
      ring
        ..strokeWidth = 1
        ..color = Colors.black;
      canvas.drawCircle(point * scale, diameter / 2, ring);
    }
  }

  @override
  bool shouldRepaint(_MaskPainter oldDelegate) => true;
}
