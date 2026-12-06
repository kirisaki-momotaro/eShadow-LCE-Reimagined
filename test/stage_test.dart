import 'dart:math' as math;

import 'package:eshadow/features/stage/stage_controller.dart' show StagePart;
import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' as physics;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async {
    catalog = await Catalog.load();
  });

  test(
    'authored scale, silhouette inertia and turn speed survive a fast grab',
    () {
      final figure = catalog.byId('Karagkiozis')!;
      final stage = StageController()..addFigure(figure);
      addTearDown(stage.dispose);
      final part = stage.objects.single.parts.first;
      final scale = part.size.width / part.source.width;
      expect(
        part.body.gravityOverride!.y / scale / figure.pixelsPerUnit,
        closeTo(14.7, 0.001),
      );
      expect(part.body.mass, closeTo(1, 0.001));
      part.applySilhouette((p) => p.dx > part.source.center.dx);
      expect(
        part.body.sweep.localCenter.x,
        closeTo(part.size.width / 4, 0.015),
      );
      final position = part.body.position;
      expect(stage.grab(1, Offset(position.x, position.y)), isTrue);
      stage.drag(1, const Offset(15, 1));
      for (var i = 0; i < 80; i++) {
        stage.step();
        for (final limb in stage.objects.single.parts) {
          expect(
            limb.body.angularVelocity.abs(),
            lessThanOrEqualTo(2 * math.pi + 0.001),
          );
        }
      }
    },
  );

  test(
    'an inverted puppet hangs below an off-center grip and swings when moved',
    () {
      final figure = catalog.figures.firstWhere(
        (item) => item.parts.length == 1,
      );
      final stage = StageController()
        ..addFigure(figure)
        ..addFigure(figure);
      addTearDown(stage.dispose);
      final part = stage.objects.first.parts.single;
      final other = stage.objects.last.parts.single.body;
      final parked = other.position.clone();
      final body = part.body;
      body.setTransform(body.position.clone(), math.pi);
      final grip = body.worldPoint(
        physics.Vector2(part.size.width * 0.15, -part.size.height * 0.38),
      );
      expect(body.position.y, lessThan(grip.y));
      expect(stage.grab(1, Offset(grip.x, grip.y)), isTrue);
      for (int i = 0; i < 360; i++) {
        stage.step();
      }
      expect(body.position.y, greaterThan(grip.y + part.size.height * 0.25));
      expect(other.position.distanceTo(parked), 0);
      final hangingAngle = body.angle;
      stage.drag(1, Offset(grip.x + 2.5, grip.y));
      for (int i = 0; i < 18; i++) {
        stage.step();
      }
      expect((body.angle - hangingAngle).abs(), inInclusiveRange(0.09, 0.23));
      final swingAngle = body.angle;
      for (int i = 0; i < 40; i++) {
        stage.step();
      }
      expect((body.angle - swingAngle).abs(), greaterThan(0.08));
      stage.release(1);
      final released = body.position.clone();
      final localGrip = physics.Vector2(
        part.size.width * 0.15,
        -part.size.height * 0.38,
      );
      final support = body.worldPoint(localGrip);
      for (int i = 0; i < 600; i++) {
        stage.step();
      }
      expect(body.position.distanceTo(released), greaterThan(0.01));
      expect(body.worldPoint(localGrip).distanceTo(support), lessThan(0.005));
      expect(stage.moving, isFalse);
    },
  );
  testWidgets('stage canvas tracks two touches independently', (tester) async {
    final figure = catalog.byId('AretousaID')!;
    final stage = StageController()
      ..addFigure(figure)
      ..addFigure(figure);
    addTearDown(stage.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StageView(controller: stage),
      ),
    );
    final canvas = find.byKey(const ValueKey('stage-canvas'));
    await tester.runAsync(
      () => precacheImage(figure.imageProvider, tester.element(canvas)),
    );
    await tester.pump();
    final size = tester.getSize(canvas);
    final origin = tester.getTopLeft(canvas);
    final scale = size.width / 16;
    final bodies = [for (final object in stage.objects) object.parts.last.body];
    final before = [
      for (final body in bodies) Offset(body.position.x, body.position.y),
    ];
    final left = await tester.startGesture(
      origin + before.first * scale,
      pointer: 20,
    );
    final right = await tester.startGesture(
      origin + before.last * scale,
      pointer: 21,
    );
    await left.moveBy(Offset(scale, -scale));
    await right.moveBy(Offset(-scale, scale));
    for (int i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 17));
    }
    expect(bodies.first.position.x, greaterThan(before.first.dx + 0.75));
    expect(bodies.last.position.x, lessThan(before.last.dx - 0.75));
    await left.up();
    await right.cancel();
    await tester.pumpAndSettle(const Duration(milliseconds: 20));
    expect(stage.moving, isFalse);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'two players can grab separate figures and articulate a shared hinge',
    () async {
      final item = catalog.byId('AretousaID')!;
      final stage = StageController()
        ..addFigure(item)
        ..addFigure(item);
      addTearDown(stage.dispose);
      Offset center(StagePart p) =>
          Offset(p.body.position.x, p.body.position.y);
      final first = stage.objects.first.parts;
      final second = stage.objects.last.parts.last;
      final leg = center(first.first);
      final torso = center(first.last);
      final other = center(second);
      expect(stage.grab(1, leg), isTrue);
      expect(stage.grab(2, torso), isTrue);
      expect(stage.grab(3, other), isTrue);
      stage.drag(1, leg + const Offset(2, -0.5));
      stage.drag(3, other - const Offset(2, 1));
      for (int i = 0; i < 120; i++) {
        stage.step();
      }
      expect(first.first.body.angle.abs(), greaterThan(0.1));
      expect((center(first.last) - torso).distance, lessThan(0.5));
      expect(center(second).dx, lessThan(other.dx - 1.5));

      final hinge = item.joints.single;
      Offset anchor(StagePart part, Offset point) {
        final scale = part.size.width / part.source.width;
        final local = point * scale - part.size.center(Offset.zero);
        final world = part.body.worldPoint(physics.Vector2(local.dx, local.dy));
        return Offset(world.x, world.y);
      }

      expect(
        (anchor(first.last, hinge.anchor1) - anchor(first.first, hinge.anchor2))
            .distance,
        lessThan(0.03),
      );
      stage.releaseAll();
      for (int i = 0; i < 1000 && stage.moving; i++) {
        stage.step();
      }
      expect(stage.moving, isFalse);

      stage.setBackdrop(
        catalog.sceneries.firstWhere((s) => s.fullScreenScenery),
      );
      stage.addProp(catalog.sceneries.firstWhere((s) => !s.fullScreenScenery));
      expect(stage.objects.first.item.isFigure, isFalse);
      expect(stage.objects.length, 3);
      expect(stage.backdrop, isNotNull);
      stage.grab(4, center(first.last));
      stage.clear();
      expect(stage.objects, isEmpty);
      expect(stage.backdrop, isNull);
      stage.addFigure(item);
      expect(stage.grab(4, center(stage.objects.single.parts.last)), isTrue);
    },
  );
}
