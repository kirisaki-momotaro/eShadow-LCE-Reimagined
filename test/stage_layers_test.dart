import 'package:eshadow/app.dart';
import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_toolbar.dart';
import 'package:eshadow/features/stage/stage_view.dart';
import 'package:eshadow/l10n/studio_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Stage layers drag the backdrop in front, then remove each kind of layer',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const EShadowApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aretousa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play'));
      await tester.pumpAndSettle();
      final stage = tester.widget<StageView>(find.byType(StageView)).controller;
      final catalog = await Catalog.load();
      final prop = catalog.sceneries.firstWhere((s) => !s.fullScreenScenery);
      final backdrop = catalog.sceneries.firstWhere((s) => s.fullScreenScenery);
      stage.addProp(prop);
      stage.setBackdrop(backdrop);
      final puppet = stage.objects.singleWhere((o) => o.item.isFigure);
      final b = puppet.parts.last.body;
      final point = Offset(b.position.x, b.position.y);
      expect(stage.hitTest(point)?.$1, same(puppet));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stage layers'));
      await tester.pumpAndSettle();
      final list = find.byType(ReorderableListView);
      final handles = find.descendant(
        of: list,
        matching: find.byType(ReorderableDragStartListener),
      );
      final from = tester.getCenter(handles.last),
          to = tester.getCenter(handles.first);
      final drag = await tester.startGesture(from);
      for (var step = 1; step <= 12; step++) {
        await drag.moveTo(
          Offset.lerp(from, to - const Offset(0, 27), step / 12)!,
        );
        await tester.pump(const Duration(milliseconds: 60));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(stage.items.map((item) => item.nameEn), [
        prop.nameEn,
        puppet.item.nameEn,
        backdrop.nameEn,
      ]);
      expect(stage.hitTest(point), isNull);
      expect(
        tester.getCenter(find.text(backdrop.nameEn)).dy,
        lessThan(tester.getCenter(find.text(puppet.item.nameEn)).dy),
      );
      for (final item in [backdrop, puppet.item, prop]) {
        await tester.tap(find.byTooltip('Remove ${item.nameEn} from stage'));
        await tester.pumpAndSettle();
        expect(stage.items, isNot(contains(item)));
        if (item == backdrop) expect(stage.hitTest(point)?.$1, same(puppet));
      }
      expect(list, findsNothing);
      expect(stage.items, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Saved-take notice stays above usable stage controls on a compact screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final labels = StudioStrings(const Locale('en'));
      final stage = StageController();
      var recording = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: StatefulBuilder(
              builder: (context, refresh) => StageToolbar(
                controller: stage,
                onClear: () {},
                onExpand: () {},
                onEdit: () {},
                recordingControl: IconButton(
                  tooltip: recording
                      ? labels.stopRecording
                      : labels.startRecording,
                  icon: Icon(
                    recording ? Icons.stop : Icons.fiber_manual_record,
                  ),
                  onPressed: () => refresh(() => recording = !recording),
                ),
                recordingStatus: recording ? null : labels.recordingSaved,
              ),
            ),
          ),
        ),
      );
      final saved = find.text(labels.recordingSaved);
      final record = find.byTooltip(labels.startRecording);
      expect(
        tester.getBottomLeft(saved).dy,
        lessThan(tester.getTopLeft(record).dy),
      );
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Stage help').hitTestable(), findsOneWidget);
      expect(saved, findsOneWidget);
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(find.byTooltip(labels.stopRecording), findsOneWidget);
      expect(saved, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
