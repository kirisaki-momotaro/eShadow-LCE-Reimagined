import 'dart:math' as math;

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' as physics;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'off-center primary grip follows every cursor move and every solved pose',
    () async {
      final catalog = await Catalog.load();
      final stage = StageController()..addFigure(catalog.byId('AretousaID')!);
      addTearDown(stage.dispose);
      final part = stage.objects.single.parts.first;
      for (final p in stage.objects.single.parts) {
        p.applySilhouette(
          (pixel) =>
              pixel.dx < p.source.left + p.source.width * .3 &&
              pixel.dy > p.source.top + p.source.height * .6,
        );
      }
      final pin = physics.Vector2(
        part.size.width * .27,
        -part.size.height * .32,
      );
      final start = part.body.worldPoint(pin);
      var cursor = Offset(start.x, start.y);
      expect(
        stage.hitTest(cursor, opaqueAt: (_, p) => part.source.contains(p))?.$2,
        same(part),
      );
      expect(
        stage.grab(1, cursor, opaqueAt: (_, p) => part.source.contains(p)),
        isTrue,
      );
      double error() {
        final grip = part.body.worldPoint(pin);
        return (cursor - Offset(grip.x, grip.y)).distance;
      }

      var onMove = 0.0, afterStep = 0.0;
      final other = stage.objects.single.parts.last.body.position;
      for (var i = 0; i < 240; i++) {
        if (i == 15) {
          final pos = Offset(other.x, other.y);
          expect(stage.grab(2, pos), isTrue);
        }
        if (i > 15 && i < 120) stage.drag(2, const Offset(1, 8));
        if (i == 120) stage.release(2);
        if (i < 180) {
          cursor = Offset(
            8 + 5.25 * math.sin(i * .17),
            4 + 2.6 * math.cos(i * .21),
          );
          stage.drag(1, cursor);
          onMove = math.max(onMove, error());
        }
        stage.step();
        afterStep = math.max(afterStep, error());
      }
      expect(onMove, lessThan(0.000005));
      expect(afterStep, lessThan(0.000005));
      stage.release(1);
    },
  );
}
