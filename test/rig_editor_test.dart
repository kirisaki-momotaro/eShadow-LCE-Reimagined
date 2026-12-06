import 'package:eshadow/features/creation/rig_draft.dart';
import 'package:eshadow/features/creation/rig_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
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
