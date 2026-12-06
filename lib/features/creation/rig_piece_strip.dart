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
    this.onRemove,
  });

  final List<RigPiece> pieces;
  final ui.Image? image;
  final Size sourceSize;
  final RigStrings labels;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            return SizedBox(
              width: 108,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: CustomPaint(
                              painter: _PiecePreview(image, sourceSize, piece),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(5, 0, 5, 5),
                          child: Text(
                            piece.name,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (onRemove case final remove?)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: labels.removePiece(piece.name),
                          style: IconButton.styleFrom(
                            backgroundColor: theme.colorScheme.surface,
                            foregroundColor: theme.colorScheme.onSurface,
                          ),
                          iconSize: 17,
                          onPressed: () => remove(index),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                  ],
                ),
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
