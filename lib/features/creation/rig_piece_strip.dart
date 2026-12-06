import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

import '../../l10n/rig_strings.dart';
import 'rig_draft.dart';

class RigPieceStrip extends StatelessWidget {
  const RigPieceStrip({
    super.key,
    required this.pieces,
    required this.image,
    required this.sourceSize,
    required this.labels,
    this.selectedPiece,
    this.onSelect,
    this.onRemove,
  });

  final List<RigPiece> pieces;
  final ui.Image? image;
  final Size sourceSize;
  final RigStrings labels;
  final RigPiece? selectedPiece;
  final ValueChanged<RigPiece>? onSelect;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scroll = ScrollConfiguration.of(context);
    return SizedBox(
      height: 110,
      child: ScrollConfiguration(
        behavior: scroll.copyWith(
          dragDevices: {...scroll.dragDevices, PointerDeviceKind.mouse},
        ),
        child: ListView.separated(
          key: const ValueKey('rig-piece-strip'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 6),
          itemCount: pieces.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final piece = pieces[index];
            final select = onSelect;
            final selected = piece == selectedPiece;
            final preview = Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: _PiecePreview(image, sourceSize, piece),
              ),
            );
            return SizedBox(
              key: ObjectKey(piece),
              width: 108,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Material(
                    color: colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: selected
                          ? BorderSide(color: colors.onSurface, width: 3)
                          : BorderSide(color: colors.outlineVariant),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Semantics(
                      label: piece.name,
                      image: select == null,
                      button: select != null,
                      selected: select == null ? null : selected,
                      child: select == null
                          ? preview
                          : InkWell(onTap: () => select(piece), child: preview),
                    ),
                  ),
                  if (onRemove case final remove?)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: IconButton(
                        tooltip: labels.removePiece(piece.name),
                        style: IconButton.styleFrom(
                          backgroundColor: colors.surface,
                          foregroundColor: colors.onSurface,
                        ),
                        iconSize: 17,
                        onPressed: () => remove(index),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PiecePreview extends CustomPainter {
  const _PiecePreview(this.image, this.sourceSize, this.piece);

  final ui.Image? image;
  final Size sourceSize;
  final RigPiece piece;

  @override
  void paint(Canvas canvas, Size size) {
    final photo = image;
    if (photo == null) return;
    final bounds = piece.bounds;
    final scale = math.min(
      size.width / bounds.width,
      size.height / bounds.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - bounds.width * scale) / 2,
        (size.height - bounds.height * scale) / 2,
      )
      ..scale(scale)
      ..translate(-bounds.left, -bounds.top)
      ..clipPath(Path()..addPolygon(piece.outline, true))
      ..drawImageRect(
        photo,
        Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
        Offset.zero & sourceSize,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PiecePreview oldDelegate) =>
      oldDelegate.image != image || oldDelegate.piece != piece;
}
