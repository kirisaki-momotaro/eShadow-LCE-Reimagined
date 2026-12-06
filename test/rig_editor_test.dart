import 'dart:math' as math;

import 'package:eshadow/features/creation/assembly_canvas.dart';
import 'package:eshadow/features/creation/rig_draft.dart';
import 'package:eshadow/features/creation/rig_editor.dart';
import 'package:eshadow/features/creation/rig_piece_strip.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Cut thumbnails select the corresponding piece without naming it',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(620, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final draft = RigDraft(100, 100);
      final image = img.encodePng(img.Image(width: 100, height: 100));
      await tester.pumpWidget(_editor(draft, image, joints: false));
      await _trace(tester, .1, .4);
      await _trace(tester, .6, .9);
      final first = draft.pieces.first;
      final second = draft.pieces.last;
      final tray = find.byType(RigPieceStrip);
      RigPiece? selected() => tester.widget<RigPieceStrip>(tray).selectedPiece;

      expect(find.text('Piece 1'), findsNothing);
      expect(selected(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected(), same(first));

      await tester.tap(
        find.byKey(ObjectKey(second)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(selected(), same(second));
      await tester.tap(find.byKey(ObjectKey(first)));
      await tester.pump();
      expect(selected(), same(first));
      await tester.tap(find.byTooltip('Remove Piece 2'));
      await tester.pump();
      expect(selected(), same(first));

      await _trace(tester, .6, .9);
      await tester.tap(find.byKey(ObjectKey(draft.pieces.last)));
      await tester.pump();
      await tester.tap(find.text('Undo last cut'));
      await tester.pump();
      expect(draft.pieces, [first]);
      expect(selected(), isNull);
    },
  );

  testWidgets(
    'Lifting saves a cut in the tray, where it can be removed or undone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(620, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final draft = RigDraft(100, 100);
      final image = img.encodePng(img.Image(width: 100, height: 100));
      await tester.pumpWidget(_editor(draft, image, joints: false));

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(RigPieceStrip), findsNothing);
      await _trace(tester, .2, .6);
      final piece = draft.pieces.single;
      expect(piece.name, 'Piece 1');
      expect(piece.bounds.width, closeTo(40, 2));
      expect(piece.bounds.height, closeTo(60, 2));
      final canvas = find.byKey(const ValueKey('rig-canvas'));
      final tray = find.byType(RigPieceStrip);
      expect(
        tester.getTopLeft(tray).dy,
        greaterThan(tester.getBottomLeft(canvas).dy),
      );
      expect(find.byType(AlertDialog), findsNothing);

      await tester.tap(find.byTooltip('Remove Piece 1'));
      await tester.pump();
      expect(draft.pieces, isEmpty);
      await _trace(tester, .2, .6);
      await tester.tap(find.text('Undo last cut'));
      await tester.pump();
      expect(draft.pieces, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cuts two pieces and joins them by dragging and tapping their overlap',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1240, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final draft = RigDraft(100, 100);
      final image = img.encodePng(img.Image(width: 100, height: 100));

      await tester.pumpWidget(_editor(draft, image, joints: false));
      await _trace(tester, .1, .4);
      await _trace(tester, .6, .9);
      expect(draft.pieces.map((piece) => piece.name), ['Piece 1', 'Piece 2']);

      await tester.pumpWidget(_editor(draft, image, joints: true));
      final canvas = tester.getRect(find.byType(AssemblyCanvas));
      final scale = math.min(canvas.width, canvas.height) / 100 * .9;
      Offset project(double x, double y) =>
          canvas.center + Offset(x - 50, y - 50) * scale;
      await tester.dragFrom(project(75, 50), Offset(-30 * scale, 0));
      await tester.pumpAndSettle();
      expect(draft.pieces.last.translation.dx, closeTo(-30, 1));
      await tester.tapAt(project(35, 50));
      await tester.pumpAndSettle();
      expect(draft.connected, isTrue);
      expect(draft.joints, hasLength(1));

      await tester.tap(find.text('Undo last joint'));
      await tester.pumpAndSettle();
      expect(draft.joints, isEmpty);
      expect(draft.pieces, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _editor(RigDraft draft, List<int> image, {required bool joints}) =>
    MaterialApp(
      home: Scaffold(
        body: RigEditor(
          draft: draft,
          image: Uint8List.fromList(image),
          joints: joints,
          onChanged: () {},
        ),
      ),
    );

Future<void> _trace(WidgetTester tester, double left, double right) async {
  final canvas = tester.getRect(find.byKey(const ValueKey('rig-canvas')));
  Offset point(double x, double y) =>
      canvas.topLeft + Offset(canvas.width * x, canvas.height * y);
  final stroke = await tester.startGesture(point(left, .2));
  for (final corner in [point(right, .2), point(right, .8), point(left, .8)]) {
    await stroke.moveTo(corner);
    await tester.pump();
  }
  await stroke.up();
  await tester.pump();
}
