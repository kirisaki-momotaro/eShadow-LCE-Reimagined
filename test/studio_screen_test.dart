import 'package:eshadow/app.dart';
import 'package:eshadow/features/stage/stage_inspector.dart';
import 'package:eshadow/features/stage/stage_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show CheckedPopupMenuItem, IconButton;

void main() {
  testWidgets('Picks a figure and scenery across tabs and opens the stage', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const EShadowApp());
    await tester.pumpAndSettle();
    final navigation = find.byKey(const ValueKey('studio-navigation'));
    expect(tester.getCenter(navigation).dx, 640);

    await tester.tap(find.text('Aretousa'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Create a figure'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(700, 900));
    await tester.pumpAndSettle();
    expect(tester.getCenter(navigation).dx, 350);
    await tester.tap(find.text('Scenery'));
    await tester.pumpAndSettle();
    expect(find.text('Create scenery'), findsOneWidget);

    await tester.tap(find.text('Karagiozis’s Hut'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    final stage = tester.widget<StageView>(find.byType(StageView));
    expect(stage.controller.items.map((item) => item.nameEn), [
      'Karagiozis’s Hut',
      'Aretousa',
    ]);
    final presentationCalls = <bool>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('eshadow/presentation');
    messenger.setMockMethodCallHandler(channel, (call) async {
      presentationCalls.add(call.arguments as bool);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final stageState = tester.state(find.byType(StageView));
    await tester.tap(find.byTooltip('Expand stage'));
    await tester.pumpAndSettle();
    expect(find.text('Figures'), findsNothing);
    expect(find.text('Exit full screen'), findsOneWidget);
    expect(tester.state(find.byType(StageView)), same(stageState));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Figures'), findsOneWidget);
    expect(presentationCalls, [true, false]);

    Future<void> chooseMore(String title) async {
      final more = find.byTooltip('More');
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text(title)).dy,
        closeTo(tester.getCenter(find.byTooltip('Done')).dy, 2),
      );
      await tester.ensureVisible(find.text(title));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
    }

    final inspector = find.byType(StageInspector);
    final row = tester.getRect(inspector);
    expect(row.top, greaterThan(tester.getRect(navigation).bottom));
    expect(row.bottom, lessThan(tester.getRect(find.byType(StageView)).top));
    expect(tester.getCenter(find.byTooltip('Larger')).dy, row.center.dy);
    expect(tester.getCenter(find.byTooltip('Deselect item')).dy, row.center.dy);

    final larger = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Larger',
    );
    expect(tester.widget<IconButton>(larger).onPressed, isNull);
    final canvas = find.byKey(const ValueKey('stage-canvas'));
    final stageRect = tester.getRect(canvas);
    Future<void> select(String name) async {
      await tester.tap(find.byTooltip('Select an item'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.ancestor(
          of: find.text(name),
          matching: find.byWidgetPredicate(
            (widget) => widget is CheckedPopupMenuItem,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(canvas), stageRect);
    }

    await select('Karagiozis’s Hut');
    expect(stage.controller.selectedProp?.item.nameEn, 'Karagiozis’s Hut');
    await tester.tap(larger);
    await tester.tap(find.byTooltip('Turn right'));
    await tester.tap(find.byTooltip('Flip horizontally'));
    await tester.pumpAndSettle();
    expect(stage.controller.selectedProp?.parts.single.mirrored, isTrue);
    await tester.tap(find.byTooltip('Pin'));
    await tester.pumpAndSettle();
    expect(stage.controller.selectedSceneryPinned, isTrue);
    expect(tester.widget<IconButton>(larger).onPressed, isNull);
    await tester.tap(find.byTooltip('Unpin'));
    await tester.pumpAndSettle();
    expect(stage.controller.selectedSceneryPinned, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(stage.controller.selectedItem, isNull);
    expect(tester.getRect(canvas), stageRect);

    final figure = stage.controller.objects.singleWhere(
      (object) => object.item.isFigure,
    );
    await select('Aretousa');
    expect(stage.controller.selectedObject, same(figure));
    expect(find.byTooltip('Turn right'), findsNothing);
    await tester.tap(larger);
    await tester.pumpAndSettle();
    expect(figure.scale, greaterThan(1));
    await tester.tap(find.byTooltip('Flip horizontally'));
    await tester.pumpAndSettle();
    expect(figure.parts.every((part) => part.mirrored), isTrue);
    await tester.tap(find.byTooltip('Deselect item'));
    await tester.pumpAndSettle();
    expect(stage.controller.selectedItem, isNull);
    expect(tester.getRect(canvas), stageRect);

    await tester.tap(find.text('Figures'));
    await tester.pumpAndSettle();
    final selectedFigure = find.ancestor(
      of: find.text('Aretousa'),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected == true,
      ),
    );
    expect(selectedFigure, findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(
      stage.controller.objects.where((object) => object.item.isFigure).single,
      same(figure),
    );

    await chooseMore('Clear stage');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(stage.controller.items, hasLength(2));

    await tester.tap(find.text('Figures'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aretousa'));
    await tester.pumpAndSettle();
    expect(selectedFigure, findsNothing);
    expect(stage.controller.items.map((item) => item.nameEn), [
      'Karagiozis’s Hut',
    ]);
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();

    await chooseMore('Clear stage');
    await tester.tap(find.text('Clear stage'));
    await tester.pumpAndSettle();
    expect(stage.controller.items, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
