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
        onMenu: (point) => menu = point,
      );
      input.up(stage, 1);
      expect(menu, center);
      expect(part.body.angle, 0);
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
        const PointerDownEvent(pointer: 2, position: Offset(10, 1)),
        1,
        opaque,
      );
      input.down(
        stage,
        const PointerDownEvent(pointer: 3, position: Offset(11, 1)),
        1,
        opaque,
      );
      input.move(
        stage,
        const PointerMoveEvent(pointer: 3, position: Offset(10, 3)),
        1,
      );
      expect(stage.backdropScale, closeTo(2, 0.001));
      expect(stage.backdropAngle, closeTo(math.pi / 2, 0.001));
      input.up(stage, 2);
      input.up(stage, 3);
      stage.removeItem(stage.objects.single.item);
      expect(stage.objects, isEmpty);
      expect(stage.backdrop, isNotNull);
    },
  );
}
