import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../l10n/rig_strings.dart';
import 'rig_draft.dart';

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
  final _name = TextEditingController();
  final _outline = <Offset>[];
  ui.Image? _photo;
  bool _imageFailed = false;
  bool _preview = false;
  bool _invalid = false;
  RigPiece? _first;
  RigPiece? _second;
  Offset? _firstPivot;
  Offset? _secondPivot;

  RigDraft get _draft => widget.draft;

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
      _imageFailed = false;
      _decode(widget.image);
    }
    if (oldWidget.draft != widget.draft || oldWidget.joints != widget.joints) {
      _outline.clear();
      _resetJoint();
      _preview = false;
      _invalid = false;
    }
    if (_first != null && !_draft.pieces.contains(_first)) {
      _first = null;
      _firstPivot = null;
    }
    if (_second != null && !_draft.pieces.contains(_second)) {
      _second = null;
      _secondPivot = null;
    }
    if (_draft.joints.isEmpty) _preview = false;
  }

  @override
  void dispose() {
    _name.dispose();
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _decode(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        if (!mounted || widget.image != bytes) {
          image.dispose();
          return;
        }
        setState(() {
          _photo?.dispose();
          _photo = image;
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

  void _finishPiece(RigStrings labels) {
    var name = _name.text.trim();
    if (name.isEmpty) {
      final names = _draft.pieces.map((piece) => piece.name).toSet();
      var number = _draft.pieces.length + 1;
      while (names.contains(labels.piece(number))) {
        number++;
      }
      name = labels.piece(number);
    }
    if (!_draft.addPiece(name, List.of(_outline))) {
      setState(() => _invalid = true);
      return;
    }
    _changed(() {
      _outline.clear();
      _name.clear();
      _invalid = false;
    });
  }

  void _resetJoint() {
    _first = null;
    _second = null;
    _firstPivot = null;
    _secondPivot = null;
  }

  RigPiece? get _activePiece => _firstPivot == null
      ? _first
      : _secondPivot == null
      ? _second
      : null;

  void _tap(Offset point) {
    if (!widget.joints) {
      setState(() {
        _outline.add(point);
        _invalid = false;
      });
      return;
    }
    if (_activePiece?.contains(point) != true) return;
    setState(() {
      if (_firstPivot == null) {
        _firstPivot = point;
      } else {
        _secondPivot = point;
      }
      _invalid = false;
    });
  }

  void _addJoint() {
    final parent = _draft.pieces.indexOf(_first!);
    final child = _draft.pieces.indexOf(_second!);
    if (!_draft.addJoint(
      parent,
      child,
      _firstPivot! + _draft.pieces[parent].translation,
      childPivot: _secondPivot! + _draft.pieces[child].translation,
    )) {
      setState(() => _invalid = true);
      return;
    }
    _changed(_resetJoint);
  }

  @override
  Widget build(BuildContext context) {
    final labels = RigStrings(Localizations.localeOf(context));
    final colors = Theme.of(context).colorScheme;
    final size = Size(_draft.width.toDouble(), _draft.height.toDouble());
    final tools = widget.joints ? _jointTools(labels) : _cutTools(labels);
    final frame = _preview && _draft.pieces.isNotEmpty
        ? _draft.pieces
              .map((piece) => piece.bounds.shift(piece.translation))
              .reduce((first, second) => first.expandToInclude(second))
        : Offset.zero & size;
    final canvas = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: SizedBox(
        height: 440,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: AspectRatio(
              aspectRatio: frame.size.aspectRatio,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final canvasSize = constraints.biggest;
                  return Semantics(
                    image: true,
                    label: _preview ? labels.assembled : labels.source,
                    child: GestureDetector(
                      key: const ValueKey('rig-canvas'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: _preview || _imageFailed
                          ? null
                          : (event) => _tap(
                              Offset(
                                event.localPosition.dx *
                                    frame.width /
                                    canvasSize.width,
                                event.localPosition.dy *
                                    frame.height /
                                    canvasSize.height,
                              ),
                            ),
                      child: _imageFailed
                          ? Center(child: Text(labels.imageError))
                          : CustomPaint(
                              painter: _RigPainter(
                                photo: _photo,
                                sourceSize: size,
                                frame: frame,
                                draft: _draft,
                                outline: _outline,
                                activePiece: _activePiece,
                                firstPivot: _firstPivot,
                                secondPivot: _secondPivot,
                                preview: _preview,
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
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: canvas),
                    const SizedBox(width: 24),
                    SizedBox(width: 280, child: tools),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [canvas, const SizedBox(height: 16), tools],
                ),
        );
      },
    );
  }

  Widget _cutTools(RigStrings labels) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(labels.cutHint),
      const SizedBox(height: 16),
      TextField(
        controller: _name,
        decoration: InputDecoration(labelText: labels.pieceName),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton(
            onPressed: _outline.length < 3 ? null : () => _finishPiece(labels),
            child: Text(labels.finishPiece),
          ),
          TextButton(
            onPressed: _outline.isEmpty
                ? null
                : () => setState(() {
                    _outline.removeLast();
                    _invalid = false;
                  }),
            child: Text(labels.undoPoint),
          ),
        ],
      ),
      if (_invalid) _error(labels.outlineError),
      if (_draft.pieces.isEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _changed(() {
              final name = _name.text.trim();
              _draft.useWholeImage(name.isEmpty ? labels.piece(1) : name);
              _outline.clear();
              _name.clear();
              _invalid = false;
            }),
            child: Text(labels.wholeImage),
          ),
        ),
      if (_draft.pieces.isNotEmpty) ...[
        const Divider(height: 32),
        Text(
          labels.pieces,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        for (var index = 0; index < _draft.pieces.length; index++)
          _entry(
            _draft.pieces[index].name,
            labels.remove,
            () => _changed(() => _draft.removePiece(index)),
          ),
      ],
    ],
  );

  Widget _jointTools(RigStrings labels) {
    final active = _activePiece;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_preview) ...[
          Text(
            active != null
                ? labels.pivotOn(active.name)
                : _secondPivot != null
                ? labels.jointReady
                : labels.jointHint,
          ),
          const SizedBox(height: 14),
          _pieceSelect(
            labels.parent,
            _first,
            _second,
            (index) => setState(() {
              _first = index;
              _firstPivot = null;
              _invalid = false;
            }),
          ),
          const SizedBox(height: 10),
          _pieceSelect(
            labels.child,
            _second,
            _first,
            (index) => setState(() {
              _second = index;
              _secondPivot = null;
              _invalid = false;
            }),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _firstPivot == null || _secondPivot == null
                    ? null
                    : _addJoint,
                child: Text(labels.addJoint),
              ),
              TextButton(
                onPressed: _firstPivot == null && _secondPivot == null
                    ? null
                    : () => setState(() {
                        if (_secondPivot != null) {
                          _secondPivot = null;
                        } else {
                          _firstPivot = null;
                        }
                        _invalid = false;
                      }),
                child: Text(labels.undoPivot),
              ),
            ],
          ),
          if (_invalid) _error(labels.jointError),
          if (!_draft.connected) ...[
            const SizedBox(height: 8),
            Text(labels.connectAll),
          ],
        ],
        if (_draft.joints.isNotEmpty) ...[
          OutlinedButton(
            onPressed: () => setState(() => _preview = !_preview),
            child: Text(_preview ? labels.edit : labels.preview),
          ),
          const Divider(height: 32),
          Text(
            labels.joints,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          for (var index = 0; index < _draft.joints.length; index++)
            _entry(
              '${_draft.pieces[_draft.joints[index].parent].name} ↔ ${_draft.pieces[_draft.joints[index].child].name}',
              labels.remove,
              () => _changed(() {
                _draft.removeJoint(index);
                if (_draft.joints.isEmpty) _preview = false;
              }),
            ),
        ],
      ],
    );
  }

  Widget _pieceSelect(
    String label,
    RigPiece? selected,
    RigPiece? excluded,
    ValueChanged<RigPiece?> onChanged,
  ) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<RigPiece>(
        value: selected,
        isExpanded: true,
        items: [
          for (final piece in _draft.pieces)
            if (piece != excluded)
              DropdownMenuItem(
                value: piece,
                child: Text(piece.name, overflow: TextOverflow.ellipsis),
              ),
        ],
        onChanged: onChanged,
      ),
    ),
  );

  Widget _error(String message) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );

  Widget _entry(String title, String remove, VoidCallback onRemove) => Row(
    children: [
      Expanded(child: Text(title)),
      TextButton(onPressed: onRemove, child: Text(remove)),
    ],
  );
}

Path _polygon(List<Offset> points) =>
    Path()..addPolygon(points, points.length > 2);

class _RigPainter extends CustomPainter {
  const _RigPainter({
    required this.photo,
    required this.sourceSize,
    required this.frame,
    required this.draft,
    required this.outline,
    required this.activePiece,
    required this.firstPivot,
    required this.secondPivot,
    required this.preview,
  });

  final ui.Image? photo;
  final Size sourceSize;
  final Rect frame;
  final RigDraft draft;
  final List<Offset> outline;
  final RigPiece? activePiece;
  final Offset? firstPivot;
  final Offset? secondPivot;
  final bool preview;

  void _paintPhoto(Canvas canvas) {
    final image = photo;
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & sourceSize,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / frame.width;
    if (scale <= 0) return;
    canvas
      ..scale(scale, scale)
      ..translate(-frame.left, -frame.top);
    if (preview) {
      for (final piece in draft.pieces) {
        canvas
          ..save()
          ..translate(piece.translation.dx, piece.translation.dy)
          ..clipPath(_polygon(piece.outline));
        _paintPhoto(canvas);
        canvas.restore();
      }
      return;
    }

    _paintPhoto(canvas);
    void line(Path path, double width) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = (width + 2) / scale
        ..color = Colors.white;
      canvas.drawPath(path, stroke);
      stroke
        ..strokeWidth = width / scale
        ..color = Colors.black;
      canvas.drawPath(path, stroke);
    }

    void mark(Offset point) {
      canvas.drawCircle(point, 5 / scale, Paint()..color = Colors.white);
      canvas.drawCircle(point, 3 / scale, Paint()..color = Colors.black);
    }

    for (final piece in draft.pieces) {
      final path = _polygon(piece.outline);
      if (piece == activePiece) {
        canvas.drawPath(path, Paint()..color = const Color(0x35000000));
      }
      line(path, piece == activePiece ? 3 : 1);
    }
    if (outline.isNotEmpty) {
      final path = _polygon(outline);
      canvas.drawPath(path, Paint()..color = const Color(0x35000000));
      line(path, 2);
      for (final point in outline) {
        mark(point);
      }
    }
    for (final joint in draft.joints) {
      final a = draft.pieces[joint.parent].bounds.topLeft + joint.parentAnchor;
      final b = draft.pieces[joint.child].bounds.topLeft + joint.childAnchor;
      line(Path()..addPolygon([a, b], false), 2);
      mark(a);
      mark(b);
    }
    if (firstPivot != null) mark(firstPivot!);
    if (secondPivot != null) mark(secondPivot!);
  }

  @override
  bool shouldRepaint(_RigPainter oldDelegate) => true;
}
