import 'package:eshadow/features/creation/rig_draft.dart';
import 'package:eshadow/features/creation/rig_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Freehand lasso clears and saves a piece without a name field', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(620, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final draft = RigDraft(100, 100);
    final image = img.encodePng(img.Image(width: 100, height: 100));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RigEditor(
            draft: draft,
            image: image,
            joints: false,
            onChanged: () {},
          ),
        ),
      ),
    );
    expect(find.byType(TextField), findsNothing);
    final canvas = tester.getRect(find.byKey(const ValueKey('rig-canvas')));
    final finish = find.widgetWithText(FilledButton, 'Finish piece');

    Offset point(double x, double y) =>
        canvas.topLeft + Offset(canvas.width * x, canvas.height * y);
    Future<void> trace() async {
      final stroke = await tester.startGesture(point(.2, .2));
      for (final corner in [point(.6, .2), point(.6, .7), point(.2, .7)]) {
        await stroke.moveTo(corner);
        await tester.pump();
      }
      await stroke.up();
      await tester.pump();
    }

    await trace();
    expect(tester.widget<FilledButton>(finish).onPressed, isNotNull);
    await tester.tap(find.text('Clear outline'));
    await tester.pump();
    expect(draft.pieces, isEmpty);
    expect(tester.widget<FilledButton>(finish).onPressed, isNull);
    await trace();
    await tester.tap(finish);
    await tester.pump();
    final piece = draft.pieces.single;
    expect(piece.name, 'Piece 1');
    expect(piece.bounds.width, closeTo(40, 2));
    expect(piece.bounds.height, closeTo(50, 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Traces disconnected pieces, joins pivots, and previews assembly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1240, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final draft = RigDraft(100, 100);
      final image = img.encodePng(
        img.Image(width: 100, height: 100, numChannels: 4),
      );
      var changes = 0;
      Widget screen({required bool joints}) => MaterialApp(
        home: Scaffold(
          body: RigEditor(
            draft: draft,
            image: image,
            joints: joints,
            onChanged: () => changes++,
          ),
        ),
      );
      final canvas = find.byKey(const ValueKey('rig-canvas'));

      Future<void> tapCanvas(double x, double y) async {
        final area = tester.getRect(canvas);
        await tester.tapAt(
          area.topLeft + Offset(area.width * x, area.height * y),
        );
        await tester.pump();
      }

      Future<void> drawPiece(double left, double right) async {
        await tapCanvas(left, .2);
        await tapCanvas(right, .2);
        await tapCanvas(right, .8);
        await tapCanvas(left, .8);
        await tester.tap(find.text('Finish piece'));
        await tester.pump();
      }

      await tester.pumpWidget(screen(joints: false));
      await drawPiece(.1, .4);
      await drawPiece(.6, .9);
      expect(draft.pieces.map((piece) => piece.name), ['Piece 1', 'Piece 2']);

      await tester.pumpWidget(screen(joints: true));
      await tester.tap(find.byType(DropdownButton<RigPiece>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Piece 1').last);
      await tester.pumpAndSettle();
      await tapCanvas(.35, .50);
      await tester.tap(find.byType(DropdownButton<RigPiece>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Piece 2').last);
      await tester.pumpAndSettle();
      await tapCanvas(.65, .50);
      await tester.tap(find.text('Add joint'));
      await tester.pumpAndSettle();

      expect(draft.connected, isTrue);
      expect(draft.pieces.last.translation.dx, closeTo(-30, .1));
      expect(changes, 3);
      await tester.tap(find.text('Preview assembly'));
      await tester.pumpAndSettle();
      expect(find.text('Back to joints'), findsOneWidget);
      expect(find.text('Add joint'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
