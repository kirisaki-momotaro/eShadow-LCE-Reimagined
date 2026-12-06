import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/rig_strings.dart';

import 'rig_draft.dart';

class AssemblyCanvas extends StatefulWidget {
  const AssemblyCanvas({
    super.key,
    required this.draft,
    required this.image,
    required this.onChanged,
    required this.semanticLabel,
  });

  final RigDraft draft;
  final ui.Image? image;
  final VoidCallback onChanged;
  final String semanticLabel;

  @override
  State<AssemblyCanvas> createState() => _AssemblyCanvasState();
}

class _AssemblyCanvasState extends State<AssemblyCanvas> {
  late Rect _frame;
  int? _held, _pointer;
  Offset _down = Offset.zero, _last = Offset.zero;
  bool _dragged = false, _longPressed = false;
  Timer? _hold;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  ByteData? _pixels;

  @override
  void initState() {
    super.initState();
    _resetFrame();
    _readPixels();
  }

  void _resetFrame() {
    final d = widget.draft;
    _frame = Rect.fromLTWH(0, 0, d.width.toDouble(), d.height.toDouble());
    for (final p in d.pieces) {
      _frame = _frame.expandToInclude(p.bounds.shift(p.translation));
    }
  }

  @override
  void didUpdateWidget(AssemblyCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.draft != oldWidget.draft) {
      _resetFrame();
      _hold?.cancel();
      _pointer = _held = null;
    }
    if (widget.image != oldWidget.image) _readPixels();
  }

  Future<void> _readPixels() async {
    _pixels = null;
    final image = widget.image;
    if (image == null) return;
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (mounted && image == widget.image) _pixels = bytes;
  }

  Future<void> _layerMenu(int index, Offset global) async {
    final draft = widget.draft;
    final piece = draft.pieces[index];
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final anchor = overlay.globalToLocal(global);
    final sendBack = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromSize(anchor & Size.zero, overlay.size),
      items: [
        PopupMenuItem(
          value: true,
          child: Text(RigStrings(Localizations.localeOf(context)).sendToBack),
        ),
      ],
    );
    if (!mounted || sendBack != true || widget.draft != draft) return;
    final currentIndex = draft.pieces.indexOf(piece);
    if (currentIndex < 0) return;
    setState(() => draft.sendToBack(currentIndex));
    widget.onChanged();
  }

  bool _opaque(Offset source) {
    final image = widget.image;
    if (_pixels == null || image == null) return true;
    final x = source.dx.floor(), y = source.dy.floor();
    return x >= 0 &&
        x < image.width &&
        y >= 0 &&
        y < image.height &&
        _pixels!.getUint8(4 * (y * image.width + x) + 3) > 0;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final scale =
          math.min(size.width / _frame.width, size.height / _frame.height) *
          0.9;
      if (scale <= 0) return const SizedBox.shrink();
      final origin = size.center(Offset.zero) - _frame.center * scale;
      final workArea = (-origin / scale) & (size / scale);
      Offset project(Offset p) => (p - origin) / scale;
      final draft = widget.draft;
      return Semantics(
        label: widget.semanticLabel,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_pointer != null) return;
            final hits = draft.piecesAt(
              project(event.localPosition),
              isOpaque: _opaque,
            );
            if (event.buttons == kSecondaryMouseButton) {
              if (hits.isNotEmpty) _layerMenu(hits.first, event.position);
              return;
            }
            if (event.buttons != kPrimaryButton) return;
            _pointer = event.pointer;
            _down = _last = event.localPosition;
            _dragged = false;
            _longPressed = false;
            _hold = Timer(const Duration(milliseconds: 500), () {
              final point = project(_down);
              if (draft.jointAt(point, 11 / scale) == null &&
                  draft.joinAt(point, isOpaque: _opaque)) {
                _longPressed = true;
                setState(() {});
                widget.onChanged();
              } else if (hits.isNotEmpty &&
                  draft.jointAt(point, 11 / scale) == null) {
                _longPressed = true;
                _pointer = _held = null;
                _layerMenu(hits.first, event.position);
              }
            });
            setState(() => _held = hits.firstOrNull);
          },
          onPointerMove: (event) {
            final held = _held;
            if (event.pointer != _pointer || _longPressed) return;
            if (!_dragged && (event.localPosition - _down).distance < 5) return;
            _hold?.cancel();
            if (!_dragged && held != null) draft.bringToFront(held);
            _dragged = true;
            if (held == null) return;
            final bounds = draft.componentBounds(held);
            final delta = (event.localPosition - _last) / scale;
            _last = event.localPosition;
            double limit(double n, double low, double high) =>
                low <= high ? n.clamp(low, high) : 0;
            final movement = Offset(
              limit(
                delta.dx,
                workArea.left - bounds.left,
                workArea.right - bounds.right,
              ),
              limit(
                delta.dy,
                workArea.top - bounds.top,
                workArea.bottom - bounds.bottom,
              ),
            );
            setState(() => draft.movePiece(held, movement));
          },
          onPointerUp: (event) {
            if (event.pointer != _pointer) return;
            _hold?.cancel();
            var changed = _dragged && _held != null;
            if (!_dragged && !_longPressed) {
              final position = project(event.localPosition);
              final marker = draft.jointAt(position, 11 / scale);
              if (marker != null) {
                draft.removeJoint(marker);
                changed = true;
              } else {
                changed = draft.joinAt(position, isOpaque: _opaque);
              }
            }
            setState(() => _pointer = _held = null);
            if (changed) widget.onChanged();
          },
          onPointerCancel: (event) {
            if (event.pointer != _pointer) return;
            _hold?.cancel();
            setState(() => _pointer = _held = null);
            if (_dragged) widget.onChanged();
          },
          child: CustomPaint(
            size: size,
            painter: _AssemblyPainter(
              draft,
              widget.image,
              origin,
              scale,
              _held,
              Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      );
    },
  );
}

class _AssemblyPainter extends CustomPainter {
  const _AssemblyPainter(
    this.draft,
    this.image,
    this.origin,
    this.scale,
    this.held,
    this.accent,
  );
  final RigDraft draft;
  final ui.Image? image;
  final Offset origin;
  final double scale;
  final int? held;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);
    final photo = image;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (final i in draft.backToFront) {
      final piece = draft.pieces[i];
      canvas.save();
      canvas.translate(piece.translation.dx, piece.translation.dy);
      final path = Path()..addPolygon(piece.outline, true);
      canvas.save();
      canvas.clipPath(path);
      if (photo != null) canvas.drawImage(photo, Offset.zero, paint);
      canvas.restore();
      if (held == i || photo == null) {
        canvas.drawPath(
          path,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 / scale,
        );
      }
      canvas.restore();
    }
    for (final joint in draft.joints) {
      final point = draft.jointPosition(joint);
      canvas.drawCircle(point, 6 / scale, Paint()..color = Colors.white);
      canvas.drawCircle(point, 4 / scale, Paint()..color = accent);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AssemblyPainter oldDelegate) => true;
}
