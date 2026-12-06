import 'dart:ui' show Rect;

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' as physics;

Offset offset(physics.Vector2 p) => Offset(p.x, p.y);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async => catalog = await Catalog.load());

  test('held and parked resized figures retain the grabbed texel, hinge geometry and silhouette mass', () {
    final stage = StageController()..addFigure(catalog.byId('AretousaID')!);
    addTearDown(stage.dispose);
    final figure = stage.objects.single, part = figure.parts.last;
    part.applySilhouette((p) => p.dx > part.source.center.dx);
    final pin = physics.Vector2(part.size.width * .18, -part.size.height * .25);
    final target = offset(part.body.worldPoint(pin));
    final pixel = part.sourcePoint(target)!;
    final inertia = part.body.inertia,
        localCenter = part.body.sweep.localCenter.clone();
    expect(stage.grab(1, target), isTrue);
    expect(stage.flipAt(target, pointer: 1), isTrue);
    for (final factor in [1.5, .5, 2.0]) {
      final before = figure.scale;
      final positions = [for (final p in figure.parts) offset(p.body.position)];
      stage.scaleFigure(figure, factor);
      expect(figure.scale, before * factor);
      for (var i = 0; i < positions.length; i++) {
        final p = figure.parts[i];
        expect(
          (offset(p.body.position) -
                  (target + (positions[i] - target) * factor))
              .distance,
          lessThan(.001),
        );
        final fixture = p.body.fixtures.single;
        expect(
          fixture.testPoint(
            p.body.worldPoint(physics.Vector2(p.size.width * .49, 0)),
          ),
          isTrue,
        );
        expect(
          fixture.testPoint(
            p.body.worldPoint(physics.Vector2(p.size.width * .55, 0)),
          ),
          isFalse,
        );
      }
      expect((part.sourcePoint(target)! - pixel).distance, lessThan(.001));
      expect(
        part.body.inertia,
        closeTo(inertia * figure.scale * figure.scale, .001),
      );
      expect(
        part.body.sweep.localCenter.x,
        closeTo(-localCenter.x * figure.scale, .001),
      );
      for (var i = 0; i < 5; i++) {
        stage.step();
      }
      for (final p in figure.parts) {
        for (final j in p.body.joints) {
          expect(j.anchorA.distanceTo(j.anchorB), lessThan(.04));
        }
      }
    }
    stage.release(1);
    stage.scaleFigure(figure, 1.1);
    for (var i = 0; i < 600; i++) {
      stage.step();
    }
    expect((part.sourcePoint(target)! - pixel).distance, lessThan(.1));
    expect(stage.moving, isFalse);
  });

  test('unheld resizing clamps around the artwork center and preserves the parked state', () {
    final stage = StageController()..addFigure(catalog.byId('AretousaID')!);
    addTearDown(stage.dispose);
    final figure = stage.objects.single;
    Rect bounds() => figure.parts
        .map(
          (p) => Rect.fromCenter(
            center: offset(p.body.position),
            width: p.size.width,
            height: p.size.height,
          ),
        )
        .reduce((a, b) => a.expandToInclude(b));
    final initial = bounds();
    stage.scaleFigure(figure, 100);
    expect(figure.scale, 5);
    expect(stage.moving, isFalse);
    expect((bounds().center - initial.center).distance, lessThan(.001));
    stage.scaleFigure(figure, .0001);
    expect(figure.scale, .15);
    stage.scaleFigure(figure, double.nan);
    expect(figure.scale, .15);
    stage.scaleFigure(figure, 1 / .15);
    expect((bounds().topLeft - initial.topLeft).distance, lessThan(.001));
    expect(
      (bounds().bottomRight - initial.bottomRight).distance,
      lessThan(.001),
    );
    figure.pinned = true;
    stage.scaleFigure(figure, 2);
    expect(figure.scale, 1);
  });
}
