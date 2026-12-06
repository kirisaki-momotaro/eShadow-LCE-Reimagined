import 'dart:math' as math;

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' as physics;
import 'package:image/image.dart' as img;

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
  test(
    'curved drags bend the limbs without forcing a full-body roll',
    () async {
      final catalog = await Catalog.load();
      final item = catalog.byId('Karagkiozis')!;
      final artwork = img.decodePng(
        Uint8List.sublistView(await rootBundle.load(item.imageAsset)),
      )!;

      for (final circular in [true, false]) {
        final stage = StageController()..addFigure(item);
        addTearDown(stage.dispose);
        final parts = stage.objects.single.parts;
        final up = parts.first.body;
        bool isOpaque(Offset point) =>
            artwork.getPixel(point.dx.floor(), point.dy.floor()).a > 16;
        for (final part in parts) {
          part.applySilhouette(isOpaque);
        }

        final pin = physics.Vector2(-.2, -.3);
        final contact = up.worldPoint(pin);
        final origin = Offset(contact.x, contact.y);
        expect(
          stage.grab(1, origin, opaqueAt: (_, point) => isOpaque(point)),
          isTrue,
        );
        for (int i = 0; i < 500; i++) {
          stage.step();
        }

        final resting = [for (final part in parts) part.body.angle];
        final minFlex = List<double>.filled(parts.length, 0);
        final maxFlex = List<double>.filled(parts.length, 0);
        var torsoSweep = 0.0;
        for (int i = 0; i <= 150; i++) {
          final a = 2 * math.pi * i / 150;
          final target =
              origin +
              (circular
                  ? Offset(1.2 * (math.cos(a) - 1), 1.2 * math.sin(a))
                  : Offset(1.8 * math.sin(a * 2), 0.6 * math.sin(a * 4)));
          stage.drag(1, target);
          stage.step();
          expect(
            up
                .worldPoint(pin)
                .distanceTo(physics.Vector2(target.dx, target.dy)),
            lessThan(.015),
          );
          final torso = up.angle - resting.first;
          torsoSweep = math.max(torsoSweep, torso.abs());
          for (int part = 1; part < parts.length; part++) {
            final relative = parts[part].body.angle - resting[part] - torso;
            minFlex[part] = math.min(minFlex[part], relative);
            maxFlex[part] = math.max(maxFlex[part], relative);
          }
        }
        final excursions = [
          for (int part = 1; part < parts.length; part++)
            maxFlex[part] - minFlex[part],
        ];
        if (circular) {
          expect(torsoSweep, lessThan(math.pi / 2));
        } else {
          expect(excursions.reduce(math.max), inExclusiveRange(0.7, math.pi));
        }
      }
    },
  );
}
