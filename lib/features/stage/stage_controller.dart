import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:forge2d/forge2d.dart' as physics;

import '../library/catalog.dart';

const stageSize = Size(16, 9);
const stageTimeStep = 0.02;

physics.Vector2 _vector(Offset p) => physics.Vector2(p.dx, p.dy);

class StagePart {
  StagePart(this.source, this.baseSize, this.body);
  final Rect source;
  final Size baseSize;
  double scale = 1;
  Size get size => baseSize * scale;
  final physics.Body body;

  bool _massFromArtwork = false;

  /// Use the cutout silhouette for the balance point and rotational inertia.
  void applySilhouette(bool Function(Offset) opaqueAt) {
    if (_massFromArtwork) return;
    _massFromArtwork = true;
    const cells = 36;
    var count = 0;
    var sum = Offset.zero;
    double squaredDistance = 0;
    for (var y = 0; y < cells; y++) {
      for (var x = 0; x < cells; x++) {
        final u = (x + 0.5) / cells, v = (y + 0.5) / cells;
        if (!opaqueAt(
          source.topLeft + Offset(source.width * u, source.height * v),
        ))
          continue;
        final local = Offset((u - 0.5) * size.width, (v - 0.5) * size.height);
        sum += local;
        squaredDistance += local.distanceSquared;
        count++;
      }
    }
    if (count < 2) return;
    final data = physics.MassData()
      ..mass = 1
      ..I = squaredDistance / count;
    data.center.setFrom(_vector(sum / count.toDouble()));
    body.setMassData(data);
  }

  Offset? sourcePoint(Offset worldPoint) {
    final local = body.localPoint(_vector(worldPoint));
    final x = local.x / size.width + 0.5;
    final y = local.y / size.height + 0.5;
    if (x < 0 || x >= 1 || y < 0 || y >= 1) return null;
    return source.topLeft + Offset(source.width * x, source.height * y);
  }
}

class StageObject {
  StageObject(this.item, this.parts);
  final CatalogItem item;
  final List<StagePart> parts;
  bool pinned = false;
}

class StageController extends ChangeNotifier {
  StageController() {
    // Unity's Physics2DSettings uses 20/10 solver iterations and 360 degrees/s.
    physics.velocityIterations = 20;
    physics.positionIterations = 10;
    physics.maxRotation = 2 * math.pi * stageTimeStep;
    physics.maxRotationSquared = physics.maxRotation * physics.maxRotation;
  }

  final _world = physics.World(physics.Vector2(0, 9.81));
  final _grabs = <int, _Grip>{};
  final objects = <StageObject>[];
  CatalogItem? backdrop;

  StageObject? selectedProp;
  bool backdropSelected = false;
  double backdropScale = 1;
  double backdropAngle = 0;
  bool get hasSelectedScenery => selectedProp != null || backdropSelected;

  bool _backdropPinned = false;
  bool get selectedSceneryPinned =>
      selectedProp?.pinned ?? (backdropSelected && _backdropPinned);

  void toggleSelectedSceneryPin() {
    final prop = selectedProp;
    if (prop != null) {
      prop.pinned = !prop.pinned;
      if (prop.pinned) {
        for (final id
            in _grabs.keys.where((id) => _grabs[id]!.object == prop).toList()) {
          release(id);
        }
      }
    } else if (backdropSelected) {
      _backdropPinned = !_backdropPinned;
    } else {
      return;
    }
    notifyListeners();
  }

  void deselectScenery() {
    if (!hasSelectedScenery) return;
    selectedProp = null;
    backdropSelected = false;
    notifyListeners();
  }

  bool backdropContains(Offset point) {
    if (backdrop == null) return false;
    final center = stageSize.center(Offset.zero);
    final delta = (point - center) / backdropScale;
    final cos = math.cos(backdropAngle), sin = math.sin(backdropAngle);
    final local =
        center +
        Offset(
          delta.dx * cos + delta.dy * sin,
          -delta.dx * sin + delta.dy * cos,
        );
    return (Offset.zero & stageSize).contains(local);
  }

  void selectProp(StageObject prop) {
    if (prop.item.isFigure || selectedProp == prop) return;
    selectedProp = prop;
    backdropSelected = false;
    notifyListeners();
  }

  void selectBackdrop() {
    final select = backdrop != null;
    if (selectedProp == null && backdropSelected == select) return;
    selectedProp = null;
    backdropSelected = select;
    notifyListeners();
  }

  void scaleSelectedScenery(double factor) {
    if (hasSelectedScenery) transformScenery(selectedProp, factor, 0);
  }

  void rotateSelectedScenery(double radians) {
    if (hasSelectedScenery) transformScenery(selectedProp, 1, radians);
  }

  void transformScenery(StageObject? prop, double factor, double radians) {
    if (prop?.pinned ?? _backdropPinned) return;
    if (prop == null) {
      if (backdrop == null) return;
      backdropScale = (backdropScale * factor).clamp(0.15, 5);
      backdropAngle = (backdropAngle + radians) % (2 * math.pi);
    } else {
      final part = prop.parts.single;
      part.scale = (part.scale * factor).clamp(0.15, 5);
      part.body.setTransform(part.body.position, part.body.angle + radians);
    }
    notifyListeners();
  }

  void removeItem(CatalogItem item) {
    if (backdrop == item) {
      setBackdrop(null);
      return;
    }
    for (final object
        in objects.where((entry) => entry.item == item).toList()) {
      final bodies = object.parts.map((p) => p.body).toSet();
      for (final pointer
          in _grabs.keys
              .where((id) => bodies.contains(_grabs[id]!.joint.bodyB))
              .toList()) {
        release(pointer);
      }
      if (selectedProp == object) selectedProp = null;
      objects.remove(object);
      for (final body in bodies) {
        _world.destroyBody(body);
      }
    }
    notifyListeners();
  }

  Iterable<CatalogItem> get items => [
    if (backdrop != null) backdrop!,
    for (final o in objects) o.item,
  ];
  bool get moving => objects.any((o) => o.parts.any((p) => p.body.isAwake));

  void setBackdrop(CatalogItem? item) {
    backdrop = item;
    _backdropPinned = false;
    backdropScale = 1;
    backdropAngle = 0;
    backdropSelected = false;
    notifyListeners();
  }

  StagePart _part(
    Rect source,
    double scale,
    Offset center, {
    bool scenery = false,
    double gravity = 9.81,
  }) {
    final size = source.size * scale;
    final body = _world.createBody(
      physics.BodyDef(
        type: physics.BodyType.dynamic,
        isAwake: false,
        position: _vector(center),
        linearDamping: 0.6,
        angularDamping: 0.8,
        gravityOverride: physics.Vector2(0, scenery ? 0 : gravity),
        fixedRotation: scenery,
      ),
    );
    final shape = physics.PolygonShape()
      ..setAsBoxXY(size.width / 2, size.height / 2);
    // Puppets pass in front of one another like separate layers of a shadow screen.
    body.createFixture(
      physics.FixtureDef(
        shape,
        density: 1 / (size.width * size.height),
        filter: physics.Filter()..maskBits = 0,
      ),
    );
    return StagePart(source, size, body);
  }

  void addFigure(CatalogItem item) {
    final bounds = item.bounds!;
    final scale = math.min(7 / bounds.width, 6 / bounds.height);
    final number = objects.where((o) => o.item.isFigure).length;
    final x = [8.0, 4.5, 11.5, 6.0, 10.0][number % 5];
    final origin =
        Offset(x, 8.2) - Offset(bounds.center.dx, bounds.bottom) * scale;
    final parts = <String, StagePart>{};
    for (final p in item.parts) {
      final center = p.position + p.source.size.center(Offset.zero);
      // Match acceleration relative to the authored puppet even when fitted to our stage.
      parts[p.name] = _part(
        p.source,
        scale,
        origin + center * scale,
        gravity: 9.81 * item.pixelsPerUnit * scale,
      );
    }
    for (final j in item.joints) {
      final a = parts[j.part1]!;
      final b = parts[j.part2]!;
      final def = physics.RevoluteJointDef()
        ..bodyA = a.body
        ..bodyB = b.body;
      def.localAnchorA.setFrom(
        _vector(j.anchor1 * scale - a.size.center(Offset.zero)),
      );
      def.localAnchorB.setFrom(
        _vector(j.anchor2 * scale - b.size.center(Offset.zero)),
      );
      _world.createJoint(physics.RevoluteJoint(def));
    }
    objects.add(StageObject(item, parts.values.toList()));
    notifyListeners();
  }

  void addProp(CatalogItem item) {
    final size = item.imageSize;
    final source = Offset.zero & size;
    final scale = math.min(
      1 / item.pixelsPerUnit,
      math.min(12 / size.width, 7.5 / size.height),
    );
    final left = objects.where((o) => !o.item.isFigure).length.isEven;
    final center = Offset(left ? 4 : 12, 8.4 - size.height * scale / 2);
    objects.insert(
      0,
      StageObject(item, [_part(source, scale, center, scenery: true)]),
    );
    notifyListeners();
  }

  bool grab(
    int pointer,
    Offset point, {
    bool Function(CatalogItem, Offset)? opaqueAt,
  }) {
    final hit = hitTest(point, opaqueAt: opaqueAt);
    if (hit == null) return false;
    final (object, part) = hit;
    if (object.pinned) return false;
    final anchor = _world.createBody(
      physics.BodyDef(
        type: physics.BodyType.kinematic,
        position: _vector(point),
      ),
    );
    late physics.Joint joint;
    final alreadyHeld = _grabs.values.any((grip) => grip.object == object);
    if (alreadyHeld) {
      // A second hand can pull beyond the limb's reach. Let its grip yield before the puppet hinge does.
      final grip = physics.MouseJointDef()
        ..bodyA = anchor
        ..bodyB = part.body
        ..frequencyHz = 6
        ..dampingRatio = 1
        ..maxForce = 450.0 * object.parts.length;
      grip.target.setFrom(_vector(point));
      joint = physics.MouseJoint(grip);
    } else {
      final grip = physics.RevoluteJointDef()
        ..initialize(anchor, part.body, _vector(point));
      joint = physics.RevoluteJoint(grip);
    }
    _world.createJoint(joint);
    _grabs[pointer] = _Grip(object, joint, point);
    part.body.setAwake(true);
    notifyListeners();
    return true;
  }

  (StageObject, StagePart)? hitTest(
    Offset point, {
    bool Function(CatalogItem, Offset)? opaqueAt,
  }) {
    for (final object in objects.reversed) {
      for (final part in object.parts.reversed) {
        final pixel = part.sourcePoint(point);
        if (pixel != null && (opaqueAt == null || opaqueAt(object.item, pixel)))
          return (object, part);
      }
    }
    return null;
  }

  void drag(int pointer, Offset point) {
    final grip = _grabs[pointer];
    if (grip == null) return;
    final wasAsleep = !grip.joint.bodyB.isAwake;
    grip.target = Offset(
      point.dx.clamp(0, stageSize.width),
      point.dy.clamp(0, stageSize.height),
    );
    grip.joint.bodyB.setAwake(true);
    if (wasAsleep) notifyListeners();
  }

  void release(int pointer) {
    final grip = _grabs.remove(pointer);
    if (grip == null) return;
    final joint = grip.joint;
    _world.destroyJoint(joint);
    _world.destroyBody(joint.bodyA);
    // Put down the puppet in its last pose when the last hand lets go.
    final object = grip.object;
    final stillHeld = _grabs.values.any((other) => other.object == object);
    if (!stillHeld) {
      for (final part in object.parts) {
        part.body.setAwake(false);
      }
    }
  }

  void releaseAll() {
    for (final pointer in _grabs.keys.toList()) {
      release(pointer);
    }
  }

  void clear() {
    releaseAll();
    for (final object in objects) {
      for (final part in object.parts) {
        _world.destroyBody(part.body);
      }
    }
    objects.clear();
    selectedProp = null;
    setBackdrop(null);
  }

  void step() {
    for (final grip in _grabs.values) {
      final anchor = grip.joint.bodyA;
      final velocity = (_vector(grip.target) - anchor.position) / stageTimeStep;
      // Coalesced mouse/touch events may jump across the canvas in one tick.
      final limit = stageSize.width * 1.5;
      if (velocity.length > limit) velocity.scale(limit / velocity.length);
      anchor.linearVelocity = velocity;
      final joint = grip.joint;
      if (joint is physics.MouseJoint) {
        joint.setTarget(anchor.position + velocity * stageTimeStep);
      }
    }
    _world.stepDt(stageTimeStep);
  }
}

class _Grip {
  _Grip(this.object, this.joint, this.target);
  final StageObject object;
  final physics.Joint joint;
  Offset target;
}
