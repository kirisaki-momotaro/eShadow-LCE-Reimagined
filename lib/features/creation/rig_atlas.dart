import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:image/image.dart' as img;

import 'rig_draft.dart';

Future<(Uint8List, Map<String, dynamic>)> renderRigAtlas(
  Uint8List original,
  RigDraft draft,
) => Isolate.run(() => buildRigAtlas(original, draft));

/// Packs individually masked pieces and converts their local pivots to the
/// original eShadow format, which measures both anchors in atlas pixels.
(Uint8List, Map<String, dynamic>) buildRigAtlas(
  Uint8List original,
  RigDraft draft,
) {
  if (!draft.connected) throw StateError('Connect every piece before saving.');
  final image = img.bakeOrientation(img.decodeImage(original)!);
  final rects = <Rect>[];
  final rowWidth = math.max(
    draft.width,
    math
        .sqrt(
          draft.pieces.fold<double>(
            0,
            (area, p) => area + p.bounds.width * p.bounds.height,
          ),
        )
        .ceil(),
  );
  var x = 0, y = 0, rowHeight = 0, atlasWidth = 0;
  for (final part in draft.pieces) {
    final size = part.bounds.size;
    if (x != 0 && x + size.width > rowWidth) {
      x = 0;
      y += rowHeight;
      rowHeight = 0;
    }
    rects.add(Offset(x.toDouble(), y.toDouble()) & size);
    x += size.width.toInt();
    atlasWidth = math.max(atlasWidth, x);
    rowHeight = math.max(rowHeight, size.height.toInt());
  }
  final atlas = img.Image(
    width: atlasWidth,
    height: y + rowHeight,
    numChannels: 4,
  );
  final parts = <Map<String, dynamic>>[];
  Map<String, int> point(Offset p) => {'x': p.dx.round(), 'y': p.dy.round()};
  Offset rounded(Offset p) =>
      Offset(p.dx.roundToDouble(), p.dy.roundToDouble());
  Offset savedAnchor(RigJoint joint, int part) {
    final piece = draft.pieces[part];
    // Round one world pivot for both pieces so subpixel drags survive integer export.
    return rects[part].topLeft +
        rounded(draft.jointPosition(joint)) -
        rounded(piece.bounds.topLeft + piece.translation);
  }

  for (var i = 0; i < draft.pieces.length; i++) {
    final part = draft.pieces[i], rect = rects[i];
    final mask = img.Image(
      width: rect.width.toInt(),
      height: rect.height.toInt(),
      numChannels: 1,
    );
    img.fillPolygon(
      mask,
      vertices: part.outline
          .map(
            (p) => img.Point(
              (p.dx - part.bounds.left).round(),
              (p.dy - part.bounds.top).round(),
            ),
          )
          .toList(),
      color: img.ColorRgb8(255, 255, 255),
    );
    for (final pixel in mask) {
      if (pixel.r == 0) continue;
      atlas.setPixel(
        rect.left.toInt() + pixel.x,
        rect.top.toInt() + pixel.y,
        image.getPixel(
          part.bounds.left.toInt() + pixel.x,
          part.bounds.top.toInt() + pixel.y,
        ),
      );
    }
    parts.add({
      'partName': part.name,
      'partStartPoint': point(rect.topLeft),
      'partSize': point(Offset(rect.width, rect.height)),
      'partPosition': point(part.bounds.topLeft + part.translation),
      'isControlled': i == 0,
    });
  }
  return (
    img.encodePng(atlas),
    {
      'width': atlas.width,
      'height': atlas.height,
      'pixelsPerUnit': math.max(draft.width, draft.height) / 2,
      'figurePartList': parts,
      'jointList': [
        for (final j in draft.joints)
          {
            'figurePart1': draft.pieces[j.parent].name,
            'figurePart2': draft.pieces[j.child].name,
            'figurePart1Anchor': point(savedAnchor(j, j.parent)),
            'figurePart2Anchor': point(savedAnchor(j, j.child)),
          },
      ],
    },
  );
}
