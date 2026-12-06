import 'package:eshadow/features/creation/rig_atlas.dart';
import 'package:eshadow/features/creation/rig_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('polygon alpha and paired atlas pivots survive packing', () async {
    final photo = img.Image(width: 20, height: 10, numChannels: 4);
    img.fill(photo, color: img.ColorRgba8(80, 90, 100, 153));
    final draft = RigDraft(20, 10);
    draft.addPiece('Head', [
      Offset.zero,
      const Offset(10, 0),
      const Offset(0, 10),
    ]);
    draft.addPiece('Body', [
      const Offset(11, 0),
      const Offset(20, 0),
      const Offset(11, 9),
    ]);
    expect(
      draft.addJoint(0, 1, const Offset(2, 3), childPivot: const Offset(12, 2)),
      isTrue,
    );
    final (png, json) = await renderRigAtlas(img.encodePng(photo), draft);
    final atlas = img.decodePng(png)!;
    expect(atlas.getPixel(1, 1).a, 153);
    expect(atlas.getPixel(8, 8).a, 0);
    expect(json['jointList'].single['figurePart1Anchor'], {'x': 2, 'y': 3});
    expect(json['jointList'].single['figurePart2Anchor'], {'x': 11, 'y': 2});
    expect(
      draft.pieces.last.bounds.topLeft +
          draft.pieces.last.translation +
          const Offset(1, 2),
      const Offset(2, 3),
    );
    expect(draft.addJoint(1, 0, const Offset(2, 3)), isFalse);
  });
}
