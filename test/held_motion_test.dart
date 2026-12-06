import 'dart:math' as math;

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' as physics;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'repeated swings remain bounded and a stationary grip dissipates energy',
    () async {
      final catalog = await Catalog.load();
      final stage = StageController()..addFigure(catalog.byId('Karagkiozis')!);
      addTearDown(stage.dispose);
      final parts = stage.objects.single.parts;
      final torso = parts.last;
      final origin = Offset(torso.body.position.x, torso.body.position.y);
      expect(stage.grab(1, origin), isTrue);
      double maxSpin() =>
          parts.map((p) => p.body.angularVelocity.abs()).reduce(math.max);
      var peak = 0.0;
      for (var tick = 0; tick < 600; tick++) {
        final time = tick * stageTimeStep;
        stage.drag(
          1,
          origin + Offset(2 * math.sin(5 * time), 0.6 * math.sin(10 * time)),
        );
        stage.step();
        peak = math.max(peak, maxSpin());
      }
      stage.drag(1, origin);
      var tail = 0.0;
      for (var tick = 0; tick < 500; tick++) {
        stage.step();
        if (tick > 400) tail = math.max(tail, maxSpin());
      }
      expect(peak, lessThanOrEqualTo(2 * math.pi + 0.001));
      expect(tail, lessThan(0.06));
    },
  );
  test('a jumped grip stays under the cursor and the released support transfers on regrab', () async {
    final catalog = await Catalog.load();
    final stage = StageController()..addFigure(catalog.byId('AretousaID')!);
    addTearDown(stage.dispose);
    final parts = stage.objects.single.parts;
    final torso = parts.last, leg = parts.first;
    final pin = physics.Vector2(
      torso.size.width * 0.18,
      -torso.size.height * 0.25,
    );
    final worldPin = torso.body.worldPoint(pin);
    expect(stage.grab(1, Offset(worldPin.x, worldPin.y)), isTrue);
    const cursor = Offset(2.2, 1.8);
    stage.drag(1, cursor);
    final target = physics.Vector2(cursor.dx, cursor.dy);
    expect(torso.body.worldPoint(pin).distanceTo(target), lessThan(0.0001));
    stage.step();
    expect(torso.body.worldPoint(pin).distanceTo(target), lessThan(0.015));
    stage.release(1);
    final angle = leg.body.angle;
    for (int i = 0; i < 600; i++) {
      stage.step();
    }
    expect((leg.body.angle - angle).abs(), greaterThan(0.02));
    expect(torso.body.worldPoint(pin).distanceTo(target), lessThan(0.01));
    expect(stage.moving, isFalse);
    final foot = physics.Vector2(0, leg.size.height * 0.3);
    final oldFoot = leg.body.worldPoint(foot);
    expect(stage.grab(2, Offset(oldFoot.x, oldFoot.y)), isTrue);
    const newPoint = Offset(11, 3);
    stage.drag(2, newPoint);
    stage.step();
    stage.release(2);
    for (int i = 0; i < 600; i++) {
      stage.step();
    }
    expect(
      leg.body.worldPoint(foot).distanceTo(physics.Vector2(11, 3)),
      lessThan(0.01),
    );
    expect(torso.body.worldPoint(pin).distanceTo(target), greaterThan(4));
    expect(stage.moving, isFalse);
  });
  test('a small wobble leaves the puppet steady and a hand circle rolls the whole rig', () async {
    final catalog = await Catalog.load();
    final stage = StageController()..addFigure(catalog.byId('Karagkiozis')!);
    addTearDown(stage.dispose);
    final parts = stage.objects.single.parts;
    final held = parts.last.body;
    final center = Offset(held.position.x, held.position.y);
    expect(stage.grab(1, center), isTrue);
    for (int i = 0; i < 500; i++) {
      stage.step();
    }
    final rest = [for (final p in parts) p.body.angle];
    double wobble = 0;
    for (int i = 0; i < 150; i++) {
      stage.drag(1, center + Offset(0.018 * math.cos(i), 0.018 * math.sin(i)));
      stage.step();
      for (int p = 0; p < parts.length; p++) {
        wobble = math.max(wobble, (parts[p].body.angle - rest[p]).abs());
      }
    }
    final initial = [for (final p in parts) p.body.angle];
    for (int i = 0; i <= 150; i++) {
      final a = 2 * math.pi * i / 150;
      stage.drag(
        1,
        center + Offset(1.2 * (math.cos(a) - 1), 1.2 * math.sin(a)),
      );
      stage.step();
    }
    final turns = [
      for (int p = 0; p < parts.length; p++) parts[p].body.angle - initial[p],
    ];
    expect(wobble, lessThan(0.13));
    expect(turns.every((t) => t > 4.5 && t < 7.3), isTrue);
    for (int i = 0; i < 750; i++) {
      stage.step();
    }
    expect(stage.moving, isFalse);
  });
}
