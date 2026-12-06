import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/rig_strings.dart';
import 'assembly_canvas.dart';
import 'lasso_edges.dart';
import 'rig_draft.dart';
import 'rig_piece_strip.dart';

class RigEditor extends StatefulWidget {
  const RigEditor({
    super.key,
    required this.draft,
    required this.image,
    required this.joints,
    required this.onChanged,
  });

  final RigDraft draft;
  final Uint8List image;
  final bool joints;
  final VoidCallback onChanged;

  @override
  State<RigEditor> createState() => _RigEditorState();
}

class _RigEditorState extends State<RigEditor> {
  final _outline = <Offset>[];
  ui.Image? _photo;
  LassoEdges? _edges;
  RigPiece? _selectedPiece;
  Offset? _lastStrokePoint;
  bool _imageFailed = false;
  bool _invalid = false;

  RigDraft get _draft => widget.draft;
  Size get _sourceSize =>
      Size(_draft.width.toDouble(), _draft.height.toDouble());

  @override
  void initState() {
    super.initState();
    _decode(widget.image);
  }

  @override
  void didUpdateWidget(RigEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _photo?.dispose();
      _photo = null;
      _edges = null;
      _imageFailed = false;
      _decode(widget.image);
    }
    if (oldWidget.draft != widget.draft || oldWidget.joints != widget.joints) {
      _clearOutline();
      _selectedPiece = null;
    }
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _decode(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        ByteData? rgba;
        if (!widget.joints) {
          try {
            rgba = await image.toByteData(
              format: ui.ImageByteFormat.rawStraightRgba,
            );
          } catch (error) {
            debugPrint('Could not inspect figure edges: $error');
          }
        }
        if (!mounted || widget.image != bytes) {
          image.dispose();
          return;
        }
        setState(() {
          _photo?.dispose();
          _photo = image;
          _edges = rgba == null
              ? null
              : LassoEdges(
                  image.width,
                  image.height,
                  rgba.buffer.asUint8List(
                    rgba.offsetInBytes,
                    rgba.lengthInBytes,
                  ),
                );
        });
      } finally {
        codec.dispose();
      }
    } catch (error) {
      debugPrint('Could not decode figure image: $error');
      if (mounted && widget.image == bytes) {
        setState(() => _imageFailed = true);
      }
    }
  }

  void _changed(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  String _nextPieceName(RigStrings labels) {
    final names = _draft.pieces.map((piece) => piece.name).toSet();
    var number = _draft.pieces.length + 1;
    while (names.contains(labels.piece(number))) {
      number++;
    }
    return labels.piece(number);
  }

  void _clearOutline() {
    _outline.clear();
    _lastStrokePoint = null;
    _invalid = false;
  }

  void _removePiece(int index) => _changed(() {
    if (_draft.pieces[index] == _selectedPiece) _selectedPiece = null;
    _draft.removePiece(index);
  });

  void _startStroke(Offset point, double scale) {
    setState(() {
      _clearOutline();
      _lastStrokePoint = point;
      _outline.add(_snap(point, scale));
    });
  }

  void _extendStroke(Offset point, double scale) {
    final start = _lastStrokePoint;
    if (start == null) return;
    final distance = (point - start).distance * scale;
    if (distance < 3) return;
    final steps = (distance / 5).ceil().clamp(1, 24);
    setState(() {
      for (var i = 1; i <= steps; i++) {
        final snapped = _snap(Offset.lerp(start, point, i / steps)!, scale);
        if ((snapped - _outline.last).distance * scale >= 2) {
          _outline.add(snapped);
        }
      }
      _lastStrokePoint = point;
    });
  }

  Offset _snap(Offset point, double scale) {
    final edges = _edges;
    if (edges == null) return point;
    // Keep assistance close to the pointer at different display scales.
    final radius = (8 / scale).round().clamp(2, 20);
    final imageScale = Offset(
      edges.width / _draft.width,
      edges.height / _draft.height,
    );
    final snapped = edges.snap(
      Offset(point.dx * imageScale.dx, point.dy * imageScale.dy),
      radius,
    );
    return Offset(snapped.dx / imageScale.dx, snapped.dy / imageScale.dy);
  }

  void _endStroke(RigStrings labels) {
    if (_lastStrokePoint == null) return;
    final added = _draft.addPiece(_nextPieceName(labels), _outline);
    setState(() {
      _clearOutline();
      _invalid = !added;
    });
    if (added) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final labels = RigStrings(Localizations.localeOf(context));
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= 820 && constraints.maxHeight >= 440;
        final shortCut =
            !wide &&
            !widget.joints &&
            constraints.maxWidth >= 520 &&
            constraints.maxHeight < 600;
        final inset = wide ? 28.0 : 16.0;
        const topInset = 12.0;
        const trayGap = 8.0;
        final workspaceHeight = wide
            ? math.min(540.0, constraints.maxHeight - inset - 138)
            : math.min(390.0, constraints.maxWidth * .66);
        // A wrapping wizard header can leave less height on a short window.
        final height = shortCut
            ? math.min(
                workspaceHeight,
                math.max(
                  160.0,
                  constraints.maxHeight - topInset - inset - trayGap - 48,
                ),
              )
            : workspaceHeight;
        final tray = _draft.pieces.isEmpty
            ? null
            : RigPieceStrip(
                pieces: _draft.pieces,
                image: _photo,
                sourceSize: _sourceSize,
                labels: labels,
                selectedPiece: _selectedPiece,
                onSelect: widget.joints
                    ? null
                    : (piece) => setState(() => _selectedPiece = piece),
                onRemove: widget.joints ? null : _removePiece,
              );
        final undoBesideTray = shortCut && tray != null;
        final workspace = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _workSurface(labels, colors, height),
            if (tray != null) ...[
              const SizedBox(height: trayGap),
              if (undoBesideTray)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: tray),
                    const SizedBox(width: 12),
                    _cutAction(labels),
                  ],
                )
              else
                tray,
            ],
          ],
        );
        final panel = DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: widget.joints
                ? _jointTools(labels)
                : _cutTools(labels, showAction: !undoBesideTray),
          ),
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(inset, topInset, inset, inset),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: workspace),
                    const SizedBox(width: 20),
                    SizedBox(
                      width: 292,
                      child: SingleChildScrollView(child: panel),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [workspace, const SizedBox(height: 12), panel],
                  ),
                ),
        );
      },
    );
  }

  Widget _workSurface(RigStrings labels, ColorScheme colors, double height) {
    final size = _sourceSize;
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: _imageFailed
              ? Center(
                  child: Text(
                    labels.imageError,
                    style: TextStyle(color: colors.onInverseSurface),
                  ),
                )
              : widget.joints
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: ColoredBox(
                    color: colors.surfaceContainerHighest,
                    child: AssemblyCanvas(
                      draft: _draft,
                      image: _photo,
                      semanticLabel: labels.assembled,
                      onChanged: () => _changed(() {}),
                    ),
                  ),
                )
              : Center(
                  child: AspectRatio(
                    aspectRatio: size.aspectRatio,
                    child: ColoredBox(
                      color: colors.surfaceContainerHighest,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final scale = constraints.maxWidth / size.width;
                          Offset sourcePoint(Offset point) => Offset(
                            (point.dx / scale).clamp(0, size.width),
                            (point.dy / scale).clamp(0, size.height),
                          );
                          return Semantics(
                            image: true,
                            label: labels.source,
                            child: MouseRegion(
                              cursor: SystemMouseCursors.precise,
                              child: GestureDetector(
                                key: const ValueKey('rig-canvas'),
                                behavior: HitTestBehavior.opaque,
                                dragStartBehavior: DragStartBehavior.down,
                                onPanStart: (event) => _startStroke(
                                  sourcePoint(event.localPosition),
                                  scale,
                                ),
                                onPanUpdate: (event) => _extendStroke(
                                  sourcePoint(event.localPosition),
                                  scale,
                                ),
                                onPanEnd: (_) => _endStroke(labels),
                                onPanCancel: () => setState(_clearOutline),
                                child: CustomPaint(
                                  painter: _CutPainter(
                                    _photo,
                                    size,
                                    _draft.pieces,
                                    _outline,
                                    _selectedPiece,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _cutTools(RigStrings labels, {required bool showAction}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _instruction(labels.cutHint),
      if (_invalid || showAction) const SizedBox(height: 8),
      if (_invalid) _error(labels.outlineError),
      if (showAction) _cutAction(labels),
    ],
  );

  Widget _cutAction(RigStrings labels) => _draft.pieces.isEmpty
      ? OutlinedButton(
          onPressed: () => _changed(() {
            _draft.useWholeImage(_nextPieceName(labels));
            _clearOutline();
          }),
          child: Text(labels.wholeImage),
        )
      : OutlinedButton.icon(
          onPressed: () => _removePiece(_draft.pieces.length - 1),
          icon: const Icon(Icons.undo),
          label: Text(labels.undoCut),
        );

  Widget _jointTools(RigStrings labels) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _instruction(
        _draft.pieces.length == 1
            ? labels.singlePieceReady
            : labels.assemblyHint,
      ),
      if (!_draft.connected) ...[
        const SizedBox(height: 8),
        Text(labels.connectAll),
      ],
      if (_draft.joints.isNotEmpty) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () =>
              _changed(() => _draft.removeJoint(_draft.joints.length - 1)),
          icon: const Icon(Icons.undo),
          label: Text(labels.undoJoint),
        ),
      ],
    ],
  );

  Widget _instruction(String message) => Semantics(
    liveRegion: true,
    child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
  );

  Widget _error(String message) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

class _CutPainter extends CustomPainter {
  const _CutPainter(
    this.photo,
    this.sourceSize,
    this.pieces,
    this.outline,
    this.selectedPiece,
  );

  final ui.Image? photo;
  final Size sourceSize;
  final List<RigPiece> pieces;
  final List<Offset> outline;
  final RigPiece? selectedPiece;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / sourceSize.width;
    if (scale <= 0) return;
    canvas.scale(scale);
    if (photo case final image?) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Offset.zero & sourceSize,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    void line(Path path, double width, Color color) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = (width + 2) / scale
        ..color = Colors.white;
      canvas.drawPath(path, stroke);
      stroke
        ..strokeWidth = width / scale
        ..color = color;
      canvas.drawPath(path, stroke);
    }

    for (final piece in pieces) {
      if (piece != selectedPiece) {
        line(
          Path()..addPolygon(piece.outline, true),
          1,
          const Color(0xff444444),
        );
      }
    }
    if (selectedPiece case final piece?) {
      line(Path()..addPolygon(piece.outline, true), 3, Colors.black);
    }
    if (outline.isNotEmpty) {
      line(Path()..addPolygon(outline, false), 2, Colors.black);
      canvas.drawCircle(
        outline.first,
        4 / scale,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        outline.first,
        2 / scale,
        Paint()..color = Colors.black,
      );
    }
  }

  @override
  bool shouldRepaint(_CutPainter oldDelegate) => true;
}
