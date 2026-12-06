import 'dart:math' as math;

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:eshadow/features/stage/stage_input.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'context menu and pin protect a prop; wheel and pinch transform scenery',
    () async {
      final catalog = await Catalog.load();
      final stage = StageController()
        ..addProp(catalog.sceneries.firstWhere((s) => !s.fullScreenScenery));
      addTearDown(stage.dispose);
      final input = StageInput();
      final part = stage.objects.single.parts.single;
      final center = Offset(part.body.position.x, part.body.position.y);
      bool opaque(CatalogItem item, Offset pixel) => true;
      Offset? menu;
      input.down(
        stage,
        PointerDownEvent(
          pointer: 1,
          position: center,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        ),
        1,
        opaque,
        contextMenu: true,
        onMenu: (point) => menu = point,
      );
      input.up(stage, 1);
      expect(menu, center);
      expect(part.body.angle, 0);
      expect(part.mirrored, isFalse);
      for (final pointer in [20, 21]) {
        input.down(
          stage,
          PointerDownEvent(
            pointer: pointer,
            position: center,
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          ),
          1,
          opaque,
          onMenu: (_) => fail('A plain right click should not open a menu'),
        );
        input.up(stage, pointer);
        expect(part.mirrored, pointer == 20);
      }
      stage.toggleSelectedSceneryPin();
      expect(stage.grab(2, center), isFalse);
      stage.scaleSelectedScenery(2);
      stage.rotateSelectedScenery(1);
      expect(part.scale, 1);
      expect(part.body.angle, 0);
      stage.toggleSelectedSceneryPin();
      input.scroll(
        stage,
        PointerScrollEvent(
          position: center,
          scrollDelta: const Offset(0, -100),
        ),
        1,
        opaque,
      );
      expect(part.scale, greaterThan(1));
      expect(stage.selectedProp, stage.objects.single);
      stage.setBackdrop(
        catalog.sceneries.firstWhere((s) => s.fullScreenScenery),
      );
      input.down(
        stage,
        const PointerDownEvent(pointer: 2, position: Offset(1000, 100)),
        100,
        opaque,
      );
      input.down(
        stage,
        const PointerDownEvent(pointer: 3, position: Offset(1100, 100)),
        100,
        opaque,
      );
      input.move(
        stage,
        const PointerMoveEvent(pointer: 3, position: Offset(1000, 300)),
        100,
        opaque,
      );
      expect(stage.backdropScale, closeTo(2, 0.001));
      expect(stage.backdropAngle, closeTo(math.pi / 2, 0.001));
      input.up(stage, 2);
      input.up(stage, 3);
      expect(stage.backdropMirrored, isFalse);
      stage.removeItem(stage.objects.single.item);
      expect(stage.objects, isEmpty);
      expect(stage.backdrop, isNotNull);
    },
  );

  test('Right mouse chord mirrors the held figure once per press', () async {
    final catalog = await Catalog.load();
    final stage = StageController()..addFigure(catalog.figures.first);
    addTearDown(stage.dispose);
    final input = StageInput();
    addTearDown(input.dispose);
    final part = stage.objects.single.parts.first;
    final start = Offset(part.body.position.x, part.body.position.y) * 100;
    bool opaque(CatalogItem item, Offset pixel) => true;
    for (final pointer in [10, 11]) {
      input.down(
        stage,
        PointerDownEvent(
          pointer: pointer,
          position: start,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        ),
        100,
        opaque,
      );
      input.up(stage, pointer);
      expect(part.mirrored, pointer == 10);
    }

    input.down(
      stage,
      PointerDownEvent(
        pointer: 1,
        position: start,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      ),
      100,
      opaque,
    );
    void buttons(int buttons) => input.move(
      stage,
      PointerMoveEvent(
        pointer: 1,
        position: const Offset(1500, 100),
        kind: PointerDeviceKind.mouse,
        buttons: buttons,
      ),
      100,
      opaque,
    );
    const chord = kPrimaryMouseButton | kSecondaryMouseButton;
    buttons(chord);
    expect(part.mirrored, isTrue);
    buttons(chord);
    expect(part.mirrored, isTrue);
    buttons(kPrimaryMouseButton);
    buttons(chord);
    expect(part.mirrored, isFalse);
    input.up(stage, 1);
  });

  test('Two short taps mirror scenery without starting a pinch', () async {
    final catalog = await Catalog.load();
    final stage = StageController()
      ..setBackdrop(
        catalog.sceneries.firstWhere((scene) => scene.fullScreenScenery),
      );
    addTearDown(stage.dispose);
    final input = StageInput();
    addTearDown(input.dispose);
    bool opaque(CatalogItem item, Offset pixel) => true;
    for (final (pointer, x) in [(1, 200.0), (2, 220.0)]) {
      input.down(
        stage,
        PointerDownEvent(
          pointer: pointer,
          position: Offset(x, 100),
          timeStamp: Duration(milliseconds: pointer * 20),
        ),
        100,
        opaque,
      );
    }
    input.move(
      stage,
      const PointerMoveEvent(pointer: 2, position: Offset(223, 101)),
      100,
      opaque,
    );
    input.up(stage, 1, timeStamp: const Duration(milliseconds: 100));
    expect(stage.backdropMirrored, isFalse);
    input.up(stage, 2, timeStamp: const Duration(milliseconds: 125));
    expect(stage.backdropMirrored, isTrue);
    expect(stage.backdropScale, 1);
    expect(stage.backdropAngle, 0);
  });

  test('A two-finger figure tap flips only after both contacts end', () async {
    final catalog = await Catalog.load();
    final stage = StageController()..addFigure(catalog.figures.first);
    addTearDown(stage.dispose);
    final input = StageInput();
    addTearDown(input.dispose);
    final part = stage.objects.single.parts.first;
    final start = Offset(part.body.position.x, part.body.position.y) * 100;
    bool opaque(CatalogItem item, Offset pixel) => true;
    for (final pointer in [1, 2]) {
      input.down(
        stage,
        PointerDownEvent(
          pointer: pointer,
          position: start + Offset(pointer * 3, 0),
          timeStamp: Duration(milliseconds: pointer * 20),
        ),
        100,
        opaque,
      );
    }
    input.up(stage, 1, timeStamp: const Duration(milliseconds: 100));
    expect(part.mirrored, isFalse);
    input.up(stage, 2, timeStamp: const Duration(milliseconds: 125));
    expect(part.mirrored, isTrue);
  });
}
