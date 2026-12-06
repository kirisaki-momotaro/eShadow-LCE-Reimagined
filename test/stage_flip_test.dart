import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' as physics;

Offset offset(physics.Vector2 p) => Offset(p.x, p.y);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async => catalog = await Catalog.load());

  test('repeated flips preserve the grabbed texel, momentum, hinges and silhouette inertia', () {
    final stage = StageController()..addFigure(catalog.byId('AretousaID')!);
    addTearDown(stage.dispose);
    final object = stage.objects.single;
    final part = object.parts.last;
    part.applySilhouette((p) => p.dx > part.source.center.dx);
    final inertia = part.body.inertia, balance = part.body.sweep.localCenter.x;
    expect(balance, greaterThan(0));
    final pin = physics.Vector2(part.size.width * .18, -part.size.height * .25);
    final pixel = part.sourcePoint(offset(part.body.worldPoint(pin)))!;
    expect(stage.grab(12, offset(part.body.worldPoint(pin))), isTrue);
    for (var turn = 0; turn < 8; turn++) {
      final target = Offset(4.0 + turn * .7, 3.0 + turn * .12);
      stage.drag(12, target);
      final previous = [
        for (final p in object.parts)
          (
            p.body.position.clone(),
            p.body.angle,
            p.body.linearVelocity.clone(),
            p.body.angularVelocity,
          ),
      ];
      // Resolve the held pointer even when another event supplies no hit.
      expect(
        stage.flipAt(Offset.zero, pointer: 12, opaqueAt: (_, _) => false),
        isTrue,
      );
      for (var i = 0; i < previous.length; i++) {
        final body = object.parts[i].body;
        final (pos, angle, v, spin) = previous[i];
        expect(body.position.x, closeTo(2 * target.dx - pos.x, 1e-6));
        expect(body.position.y, closeTo(pos.y, 1e-6));
        expect(body.angle, closeTo(-angle, 1e-6));
        expect(body.linearVelocity.x, closeTo(-v.x, 1e-6));
        expect(body.angularVelocity, closeTo(-spin, 1e-6));
      }
      expect((part.sourcePoint(target)! - pixel).distance, lessThan(.001));
      expect(part.body.inertia, closeTo(inertia, 1e-6));
      expect(
        part.body.sweep.localCenter.x,
        closeTo(turn.isEven ? -balance : balance, 1e-6),
      );
      for (var i = 0; i < 8; i++) {
        stage.step();
      }
      final grip = physics.Vector2(part.mirrored ? -pin.x : pin.x, pin.y);
      expect(
        (offset(part.body.worldPoint(grip)) - target).distance,
        lessThan(.02),
      );
      for (final p in object.parts) {
        for (final j in p.body.joints) {
          expect(j.anchorA.distanceTo(j.anchorB), lessThan(.035));
        }
      }
    }
    stage.release(12);
    for (var i = 0; i < 600; i++) {
      stage.step();
    }
    expect(stage.moving, isFalse);
  });

  test(
    'props and backgrounds mirror, honor pins, and reset on replacement',
    () {
      final prop = catalog.sceneries.firstWhere((s) => !s.fullScreenScenery);
      final bg = catalog.sceneries.firstWhere((s) => s.fullScreenScenery);
      final stage = StageController()
        ..setBackdrop(bg)
        ..addProp(prop);
      addTearDown(stage.dispose);
      final object = stage.objects.single;
      final part = object.parts.single;
      final center = offset(part.body.position);
      final right = center + Offset(part.size.width * .25, 0);
      final left = center - Offset(part.size.width * .25, 0);
      bool rightHalf(CatalogItem _, Offset point) =>
          point.dx > part.source.center.dx;
      expect(stage.hitTest(right, opaqueAt: rightHalf)?.$1, object);
      stage.selectProp(object);
      expect(stage.flipSelectedScenery(), isTrue);
      expect(stage.hitTest(left, opaqueAt: rightHalf)?.$1, object);
      expect(stage.hitTest(right, opaqueAt: rightHalf), isNull);
      stage.toggleSelectedSceneryPin();
      expect(stage.flipSelectedScenery(), isFalse);
      expect(stage.flipAt(const Offset(15, 1)), isTrue);
      expect(stage.backdropMirrored, isTrue);
      stage.selectBackdrop();
      stage.rotateSelectedScenery(.5);
      expect(stage.flipSelectedScenery(), isTrue);
      expect(stage.backdropAngle, -.5);
      stage.toggleSelectedSceneryPin();
      expect(stage.flipSelectedScenery(), isFalse);
      stage.setBackdrop(bg);
      expect(stage.backdropMirrored, isFalse);
    },
  );
}
