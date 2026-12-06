import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:forge2d/forge2d.dart' as physics;

import '../library/catalog.dart';

const stageSize = Size(16, 9);
const stageTimeStep = 0.02;
const _gravity = 14.7;
const _substeps = 2;

physics.Vector2 _vector(Offset p) => physics.Vector2(p.dx, p.dy);

class StagePart {
  StagePart(this.source, this.baseSize, this.body);
  final Rect source;
  final Size baseSize;
  double scale = 1;
  Size get size => baseSize * scale;
  final physics.Body body;

  bool mirrored = false;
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
        sum += mirrored ? Offset(-local.dx, local.dy) : local;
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
    final x = (mirrored ? -local.x : local.x) / size.width + 0.5;
    final y = local.y / size.height + 0.5;
    if (x < 0 || x >= 1 || y < 0 || y >= 1) return null;
    return source.topLeft + Offset(source.width * x, source.height * y);
  }
}

class StageObject {
  StageObject(this.item, this.parts);
  final CatalogItem item;
  final List<StagePart> parts;
  double get scale => parts.first.scale;
  bool pinned = false;
  _Grip? _support;
}

class StageController extends ChangeNotifier {
  StageController() {
    // Unity's Physics2DSettings uses 20/10 solver iterations and 360 degrees/s.
    physics.velocityIterations = 20;
    physics.positionIterations = 10;
    physics.maxRotation = 2 * math.pi * stageTimeStep / _substeps;
    physics.maxRotationSquared = physics.maxRotation * physics.maxRotation;
  }

  final _world = physics.World(physics.Vector2(0, _gravity));
  final _grabs = <int, _Grip>{};
  final objects = <StageObject>[];
  CatalogItem? backdrop;

  StageObject? selectedObject;
  bool backdropSelected = false;
  double backdropScale = 1;
  double backdropAngle = 0;
  bool backdropMirrored = false;
  CatalogItem? get selectedItem =>
      backdropSelected ? backdrop : selectedObject?.item;
  StageObject? get selectedProp =>
      selectedObject?.item.isFigure == false ? selectedObject : null;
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

  void clearSelection() {
    if (selectedItem == null) return;
    selectedObject = null;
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

  void selectObject(StageObject object) {
    if (selectedObject == object) return;
    selectedObject = object;
    backdropSelected = false;
    notifyListeners();
  }

  void selectBackdrop() {
    final select = backdrop != null;
    if (selectedObject == null && backdropSelected == select) return;
    selectedObject = null;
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

  bool flipAt(
    Offset point, {
    bool Function(CatalogItem, Offset)? opaqueAt,
    int? pointer,
  }) {
    final held = _grabs[pointer];
    final object = held?.object ?? hitTest(point, opaqueAt: opaqueAt)?.$1;
    if (object != null) return _flipObject(object);
    return backdropContains(point) && _flipBackdrop();
  }

  bool flipSelected() {
    final object = selectedObject;
    if (object != null) return _flipObject(object);
    return backdropSelected && _flipBackdrop();
  }

  bool _flipBackdrop() {
    if (backdrop == null || _backdropPinned) return false;
    backdropMirrored = !backdropMirrored;
    backdropAngle = -backdropAngle;
    notifyListeners();
    return true;
  }

  Offset _transformPivot(StageObject object) {
    final support =
        object._support ??
        _grabs.values
            .where((g) => g.object == object && g.joint is _PuppetHinge)
            .firstOrNull;
    if (support != null) return support.target;
    Rect? bounds;
    for (final part in object.parts) {
      final angle = part.body.angle;
      final cos = math.cos(angle).abs(), sin = math.sin(angle).abs();
      final size = part.size, pos = part.body.position;
      final rect = Rect.fromCenter(
        center: Offset(pos.x, pos.y),
        width: cos * size.width + sin * size.height,
        height: sin * size.width + cos * size.height,
      );
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return bounds!.center;
  }

  void scaleFigure(StageObject figure, double factor) {
    if (!figure.item.isFigure ||
        !objects.contains(figure) ||
        figure.pinned ||
        !factor.isFinite ||
        factor <= 0)
      return;
    final next = (figure.scale * factor).clamp(0.15, 5.0);
    final ratio = next / figure.scale;
    if (ratio == 1) return;
    final pivot = _vector(_transformPivot(figure));
    final bodies = figure.parts.map((p) => p.body).toSet();
    final asleep = bodies.where((b) => !b.isAwake).toList();
    for (final part in figure.parts) {
      final b = part.body;
      final velocity = b.linearVelocity.clone(), spin = b.angularVelocity;
      final position = pivot + (b.position - pivot) * ratio;
      final mass = physics.MassData()
        ..mass = b.mass
        ..I = b.getInertia() * ratio * ratio;
      mass.center.setFrom(b.sweep.localCenter * ratio);
      part.scale = next;
      // Replace the broad-phase fixture as well as the visible and mass geometry.
      b.destroyFixture(b.fixtures.single);
      _attachBox(b, part.size);
      b.setMassData(mass);
      b.setTransform(position, b.angle);
      b.linearVelocity.setFrom(velocity * ratio);
      b.angularVelocity = spin;
      b.gravityOverride?.scale(ratio);
    }
    for (final joint in bodies.expand((b) => b.joints).toSet()) {
      if (bodies.contains(joint.bodyA)) joint.localAnchorA.scale(ratio);
      if (bodies.contains(joint.bodyB)) joint.localAnchorB.scale(ratio);
      if (joint is _PuppetHinge) {
        if (joint.motorEnabled)
          joint.setMaxMotorTorque(joint.maxMotorTorque * ratio * ratio);
        joint.resetVelocitySolver();
      }
    }
    for (final b in asleep) {
      b.setAwake(false);
    }
    notifyListeners();
  }

  bool _flipObject(StageObject object) {
    if (object.pinned) return false;
    final bodies = object.parts.map((p) => p.body).toSet();
    final joints = bodies.expand((b) => b.joints).toSet();
    final axis = _transformPivot(object).dx;
    for (final part in object.parts) {
      final b = part.body;
      final velocity = b.linearVelocity.clone();
      final spin = b.angularVelocity;
      final awake = b.isAwake;
      part.mirrored = !part.mirrored;
      final local = b.sweep.localCenter;
      if (local.x != 0) {
        final mass = physics.MassData()
          ..mass = b.mass
          ..I = b.getInertia();
        mass.center.setValues(-local.x, local.y);
        b.setMassData(mass);
      }
      b.setTransform(
        physics.Vector2(2 * axis - b.position.x, b.position.y),
        -b.angle,
      );
      b.linearVelocity.setValues(-velocity.x, velocity.y);
      b.angularVelocity = -spin;
      if (!awake) b.setAwake(false);
    }
    for (final joint in joints) {
      if (bodies.contains(joint.bodyA)) joint.localAnchorA.x *= -1;
      if (bodies.contains(joint.bodyB)) joint.localAnchorB.x *= -1;
      if (joint is _PuppetHinge) joint.resetVelocitySolver();
    }
    notifyListeners();
    return true;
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
      if (selectedObject == object) selectedObject = null;
      _removeSupport(object);
      if (objects.indexOf(object) < _backdropLayer) _backdropLayer--;
      objects.remove(object);
      for (final body in bodies) {
        _world.destroyBody(body);
      }
    }
    notifyListeners();
  }

  int _backdropLayer = 0;

  // A null layer is the full-screen backdrop. All other layers are physics objects.
  Iterable<StageObject?> get layers sync* {
    for (var i = 0; i <= objects.length; i++) {
      if (backdrop != null && i == _backdropLayer) yield null;
      if (i < objects.length) yield objects[i];
    }
  }

  Iterable<CatalogItem> get items =>
      layers.map((object) => object?.item ?? backdrop!);

  void reorderLayer(int from, int to) {
    final ordered = layers.toList();
    final moved = ordered.removeAt(from);
    ordered.insert(to, moved);
    if (backdrop != null) _backdropLayer = ordered.indexOf(null);
    objects
      ..clear()
      ..addAll(ordered.whereType<StageObject>());
    notifyListeners();
  }

  bool get moving => objects.any((o) => o.parts.any((p) => p.body.isAwake));

  void setBackdrop(CatalogItem? item) {
    if (backdrop == null || item == null) _backdropLayer = 0;
    backdrop = item;
    _backdropPinned = false;
    backdropMirrored = false;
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
    double gravity = _gravity,
  }) {
    final size = source.size * scale;
    final body = _world.createBody(
      physics.BodyDef(
        type: physics.BodyType.dynamic,
        isAwake: false,
        position: _vector(center),
        linearDamping: 1.8,
        angularDamping: 2.0,
        gravityOverride: physics.Vector2(0, scenery ? 0 : gravity),
        fixedRotation: scenery,
      ),
    );
    _attachBox(body, size);
    return StagePart(source, size, body);
  }

  void _attachBox(physics.Body body, Size size) {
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
        gravity: _gravity * item.pixelsPerUnit * scale,
      );
    }
    for (final j in item.joints) {
      final a = parts[j.part1]!;
      final b = parts[j.part2]!;
      final def = physics.RevoluteJointDef()
        ..bodyA = a.body
        ..bodyB = b.body
        // Friction at a puppet rivet resists relative spin while allowing it to bend.
        ..enableMotor = true
        ..motorSpeed = 0
        ..maxMotorTorque =
            0.4 *
            (a.body.mass + b.body.mass) *
            math.min(a.size.longestSide, b.size.longestSide);
      def.localAnchorA.setFrom(
        _vector(j.anchor1 * scale - a.size.center(Offset.zero)),
      );
      def.localAnchorB.setFrom(
        _vector(j.anchor2 * scale - b.size.center(Offset.zero)),
      );
      _world.createJoint(_PuppetHinge(def));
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
    if (_backdropLayer > 0) _backdropLayer++;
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
    _removeSupport(object);
    final anchor = _world.createBody(physics.BodyDef(position: _vector(point)));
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
      joint = _PuppetHinge(grip);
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
    for (var layer = objects.length; layer >= 0; layer--) {
      if (layer == _backdropLayer && backdropContains(point)) return null;
      if (layer == 0) break;
      final object = objects[layer - 1];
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
    final target = Offset(
      point.dx.clamp(0, stageSize.width),
      point.dy.clamp(0, stageSize.height),
    );
    final wasAsleep = !grip.joint.bodyB.isAwake;
    final joint = grip.joint;
    if (joint is physics.MouseJoint) {
      joint.bodyA.setTransform(_vector(target), 0);
      joint.setTarget(_vector(target));
    } else {
      _moveHardGrip(grip, target);
    }
    grip.target = target;
    joint.bodyB.setAwake(true);
    if (wasAsleep) notifyListeners();
  }

  void _moveHardGrip(_Grip grip, Offset target) {
    final joint = grip.joint;
    // Move the entire rig into the hand's reference frame immediately. Its
    // inertia from changes in hand velocity is applied on the physics tick.
    _alignGrip(grip, target, wake: true);
    joint.bodyA.setTransform(_vector(target), 0);
    grip.travel += target - grip.target;
  }

  void _alignGrip(_Grip grip, Offset target, {bool wake = false}) {
    final delta = _vector(target) - grip.joint.anchorB;
    if (!wake && delta.length2 <= 1e-12) return;
    // Translate the solved pose as a unit. Angles, velocities and hinge offsets stay intact.
    for (final part in grip.object.parts) {
      final body = part.body;
      body.setTransform(body.position + delta, body.angle);
      if (wake) body.setAwake(true);
    }
  }

  void _removeSupport(StageObject object) {
    final support = object._support;
    if (support != null) {
      _world.destroyBody(support.joint.bodyA);
      object._support = null;
    }
  }

  void _makeHardGrip(_Grip grip, {bool followHand = false}) {
    final old = grip.joint;
    if (old is! physics.MouseJoint) return;
    final attached = old.anchorB;
    final anchor = old.bodyA;
    _world.destroyJoint(old);
    anchor.setTransform(attached, 0);
    final finger = grip.target;
    grip.target = Offset(attached.x, attached.y);
    final def = physics.RevoluteJointDef()
      ..initialize(anchor, old.bodyB, attached);
    grip.joint = _PuppetHinge(def);
    _world.createJoint(grip.joint);
    if (followHand) {
      _moveHardGrip(grip, finger);
      grip.target = finger;
    }
  }

  void release(int pointer) {
    final grip = _grabs.remove(pointer);
    if (grip == null) return;
    final object = grip.object;
    final wasAsleep = !grip.joint.bodyB.isAwake;
    if (grip.travel != Offset.zero) _updateInertia(grip);
    final remaining = _grabs.values.where((other) => other.object == object);
    if (object.item.isFigure && remaining.isEmpty) {
      // Leave one support at the released pin. All connected limbs keep their momentum.
      _makeHardGrip(grip);
      object._support = grip;
    } else {
      _world.destroyBody(grip.joint.bodyA);
      if (remaining.isNotEmpty &&
          !remaining.any((g) => g.joint is _PuppetHinge)) {
        _makeHardGrip(remaining.first, followHand: true);
      }
      if (remaining.isEmpty) {
        for (final part in object.parts) {
          part.body.setAwake(false);
        }
      }
    }
    if (wasAsleep && moving) notifyListeners();
  }

  void releaseAll() {
    for (final pointer in _grabs.keys.toList()) {
      release(pointer);
    }
  }

  void clear() {
    releaseAll();
    for (final object in objects) {
      _removeSupport(object);
      for (final part in object.parts) {
        _world.destroyBody(part.body);
      }
    }
    objects.clear();
    selectedObject = null;
    setBackdrop(null);
  }

  void _updateInertia(_Grip grip) {
    if (grip.joint is! _PuppetHinge || !grip.object.item.isFigure) return;
    final velocity = grip.travel == Offset.zero
        ? grip.handVelocity * 0.96
        : _vector(grip.travel) / stageTimeStep;
    if (velocity.length2 < 0.0001) velocity.setZero();
    const limit = 12.0;
    if (velocity.length > limit) velocity.scale(limit / velocity.length);
    // Hand acceleration makes the articulated pieces lag in the grip's frame.
    final impulse = (grip.handVelocity - velocity) * 0.85;
    if (impulse.length2 > 0) {
      for (final part in grip.object.parts) {
        part.body.linearVelocity += impulse;
      }
    }
    grip.handVelocity = velocity;
    grip.travel = Offset.zero;
  }

  void step() {
    for (final grip in _grabs.values) {
      _updateInertia(grip);
    }
    for (var i = 0; i < _substeps; i++) {
      _world.stepDt(stageTimeStep / _substeps);
    }
    for (final grip in _grabs.values) {
      if (grip.joint is _PuppetHinge) _alignGrip(grip, grip.target);
    }
  }
}

class _Grip {
  _Grip(this.object, this.joint, this.target);
  final StageObject object;
  physics.Joint joint;
  Offset target;
  Offset travel = Offset.zero;
  physics.Vector2 handVelocity = physics.Vector2.zero();
}

// Forge2D 0.14's revolute velocity solver uses an affine Matrix3.solve2, which
// adds an impulse even at rest. Its friction joint solves the same two anchor
// velocities with a symmetric Matrix2. Keep the revolute position correction.
class _PuppetHinge extends physics.RevoluteJoint {
  _PuppetHinge(physics.RevoluteJointDef def) : super(def) {
    resetVelocitySolver();
  }

  late physics.FrictionJoint velocity;

  // Clear the old Jacobian's cached impulse when local hinge anchors are reflected.
  void resetVelocitySolver() {
    velocity = physics.FrictionJoint(
      physics.FrictionJointDef()
        ..bodyA = bodyA
        ..bodyB = bodyB
        ..localAnchorA.setFrom(localAnchorA)
        ..localAnchorB.setFrom(localAnchorB)
        ..maxForce = double.infinity
        ..maxTorque = maxMotorTorque,
    );
  }

  @override
  void initVelocityConstraints(physics.SolverData data) {
    super.initVelocityConstraints(data);
    velocity.initVelocityConstraints(data);
  }

  @override
  void solveVelocityConstraints(physics.SolverData data) =>
      velocity.solveVelocityConstraints(data);
}
