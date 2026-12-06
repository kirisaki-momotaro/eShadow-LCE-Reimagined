import 'package:eshadow/features/creation/assembly_canvas.dart';
import 'package:eshadow/features/creation/rig_atlas.dart';
import 'package:eshadow/features/creation/rig_draft.dart';
import 'package:eshadow/features/library/catalog.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

RigDraft twoPieces() {
  final draft = RigDraft(100, 100);
  for (final (name, x) in [('Body', 10.0), ('Arm', 65.0)]) {
    draft.addPiece(name, [
      Offset(x, 30),
      Offset(x + 25, 30),
      Offset(x + 25, 60),
      Offset(x, 60),
    ]);
  }
  return draft;
}

void main() {
  testWidgets(
    'Drag masked parts together, hold to join, tap to remove and reconnect',
    (tester) async {
      final draft = twoPieces();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.square(
              dimension: 400,
              child: AssemblyCanvas(
                draft: draft,
                image: null,
                semanticLabel: 'Assembly',
                onChanged: () {},
              ),
            ),
          ),
        ),
      );
      final origin =
          tester.getTopLeft(find.byType(AssemblyCanvas)) + const Offset(20, 20);
      Offset point(double x, double y) => origin + Offset(x, y) * 3.6;
      await tester.dragFrom(point(75, 45), const Offset(-45 * 3.6, 0));
      expect(draft.pieces.last.translation.dx, closeTo(-45, .001));
      expect(draft.joints, isEmpty);
      final hold = await tester.startGesture(point(25, 45));
      await tester.pump(const Duration(milliseconds: 510));
      expect(draft.joints, hasLength(1));
      await hold.up();
      expect(draft.connected, isTrue);
      await tester.tapAt(point(25, 45));
      expect(draft.joints, isEmpty);
      await tester.tapAt(point(29, 48));
      expect(draft.connected, isTrue);
      final before = draft.jointPosition(draft.joints.single);
      await tester.dragFrom(point(15, 35), const Offset(36, 36));
      expect(
        (draft.jointPosition(draft.joints.single) -
                before -
                const Offset(10, 10))
            .distance,
        lessThan(.001),
      );
    },
  );

  testWidgets(
    'Drag raises one joined piece; mouse and touch send it behind without changing the hinge',
    (tester) async {
      final draft = twoPieces();
      draft.movePiece(1, const Offset(-45, 0));
      expect(draft.joinAt(const Offset(28, 48)), isTrue);
      final joint = draft.joints.single;
      final anchors = (joint.parentAnchor, joint.childAnchor);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.square(
              dimension: 400,
              child: AssemblyCanvas(
                draft: draft,
                image: null,
                semanticLabel: 'Assembly',
                onChanged: () {},
              ),
            ),
          ),
        ),
      );
      final origin =
          tester.getTopLeft(find.byType(AssemblyCanvas)) + const Offset(20, 20);
      Offset point(double x, double y) => origin + Offset(x, y) * 3.6;
      Future<void> raise() async {
        await tester.dragFrom(point(14, 32), const Offset(7, 0));
        expect(draft.backToFront.toList(), [1, 0]);
        expect(draft.piecesAt(const Offset(29, 40)).first, 0);
      }

      await raise();
      final mouse = await tester.startGesture(
        point(29, 40),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send to back'));
      await tester.pumpAndSettle();
      expect(draft.backToFront.toList(), [0, 1]);
      await raise();
      await tester.longPressAt(point(17, 35));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send to back'));
      await tester.pumpAndSettle();
      expect(draft.backToFront.toList(), [0, 1]);
      expect(draft.joints.single, same(joint));
      expect((joint.parentAnchor, joint.childAnchor), anchors);
      draft.bringToFront(0);
      final (_, json) = buildRigAtlas(
        img.encodePng(img.Image(width: 100, height: 100)),
        draft,
      );
      final item = CatalogItem.fromLocalDefinition(
        id: 'test',
        imagePath: 'test.png',
        definition: {...json, 'figureName': 'Test'},
      );
      expect(item.parts.map((p) => p.name), ['Arm', 'Body']);
      expect(item.parts.singleWhere((p) => p.isControlled).name, 'Body');
      final j = item.joints.single;
      final parent = item.parts.singleWhere((p) => p.name == j.part1);
      final child = item.parts.singleWhere((p) => p.name == j.part2);
      expect(parent.position + j.anchor1, child.position + j.anchor2);
      draft.removePiece(0);
      expect(draft.backToFront.toList(), [0]);
      expect(draft.pieces.single.name, 'Arm');
    },
  );

  test(
    'Reconnected fractional assembly survives saving and catalog reload',
    () {
      final draft = twoPieces();
      draft.movePiece(1, const Offset(-44.55, 11.38));
      expect(
        draft.joinAt(
          const Offset(27.29, 45.76),
          isOpaque: (source) => source.dx < 50,
        ),
        isFalse,
      );
      expect(draft.joinAt(const Offset(27.29, 45.76)), isTrue);
      draft.removeJoint(0);
      draft.movePiece(0, const Offset(3.75, -1.62));
      const pivot = Offset(28.18, 49.57);
      expect(draft.joinAt(pivot), isTrue);
      draft.movePiece(1, const Offset(5.8, 4.6));
      final (_, json) = buildRigAtlas(
        img.encodePng(img.Image(width: 100, height: 100)),
        draft,
      );
      final item = CatalogItem.fromLocalDefinition(
        id: 'test',
        imagePath: 'test.png',
        definition: {...json, 'figureName': 'Test'},
      );
      final j = item.joints.single;
      expect(item.parts.first.position + j.anchor1, const Offset(34, 54));
      expect(item.parts.last.position + j.anchor2, const Offset(34, 54));
      for (var i = 0; i < draft.pieces.length; i++) {
        final piece = draft.pieces[i];
        expect(
          (item.parts[i].position - (piece.bounds.topLeft + piece.translation))
              .distance,
          lessThan(.72),
        );
      }
    },
  );
}
