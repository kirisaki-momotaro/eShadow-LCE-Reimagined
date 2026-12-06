import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../library/catalog.dart';
import 'stage_controller.dart';

/// Keeps each pointer attached to the scenery or puppet it first touched.
class StageInput {
  final _contacts = <int, _SceneryContact>{};

  void down(
    StageController stage,
    PointerDownEvent event,
    double scale,
    bool Function(CatalogItem, Offset) opaqueAt, {
    void Function(bool)? onFocus,
    void Function(Offset)? onMenu,
  }) {
    final point = event.localPosition / scale;
    final object = stage.hitTest(point, opaqueAt: opaqueAt)?.$1;
    final secondary = event.buttons == kSecondaryMouseButton;
    if (object?.item.isFigure == true ||
        (object == null && !stage.backdropContains(point))) {
      stage.deselectScenery();
      onFocus?.call(false);
      if (!secondary) stage.grab(event.pointer, point, opaqueAt: opaqueAt);
      return;
    }
    if (object == null && stage.backdrop == null) return;
    if (object == null) {
      stage.selectBackdrop();
    } else {
      stage.selectProp(object);
    }
    onFocus?.call(true);
    final touch = event.kind == PointerDeviceKind.touch;
    final contact = _SceneryContact(object, point, touch, secondary);
    _contacts[event.pointer] = contact;
    contact.openMenu = () {
      object == null ? stage.selectBackdrop() : stage.selectProp(object);
      onMenu?.call(event.position);
    };
    final partner = _partner(event.pointer);
    if (partner != null) {
      partner.value.hold?.cancel();
      stage.release(partner.key);
    } else if (!secondary && object != null) {
      stage.grab(event.pointer, point, opaqueAt: opaqueAt);
    }
    if (touch && partner == null && onMenu != null) {
      contact.hold = Timer(kLongPressTimeout, () {
        stage.release(event.pointer);
        contact.openMenu?.call();
      });
    }
  }

  MapEntry<int, _SceneryContact>? _partner(int pointer) {
    final contact = _contacts[pointer]!;
    if (!contact.touch) return null;
    for (final other in _contacts.entries) {
      if (other.key != pointer &&
          other.value.touch &&
          other.value.prop == contact.prop)
        return other;
    }
    return null;
  }

  void move(StageController stage, PointerMoveEvent event, double scale) {
    final point = event.localPosition / scale;
    final contact = _contacts[event.pointer];
    if (contact == null) {
      stage.drag(event.pointer, point);
      return;
    }
    contact.dragDistance += event.localDelta.distance;
    if (contact.dragDistance > 3) contact.hold?.cancel();
    final partner = _partner(event.pointer)?.value;
    if (partner != null) {
      final before = contact.point - partner.point;
      final after = point - partner.point;
      if (before.distance > 0.02 && after.distance > 0.02) {
        stage.transformScenery(
          contact.prop,
          after.distance / before.distance,
          after.direction - before.direction,
        );
      }
    } else if (contact.secondary) {
      if (contact.dragDistance < 3) return;
      stage.transformScenery(contact.prop, 1, event.localDelta.dx * 0.012);
    } else {
      stage.drag(event.pointer, point);
    }
    contact.point = point;
  }

  void scroll(
    StageController stage,
    PointerSignalEvent event,
    double scale,
    bool Function(CatalogItem, Offset) opaqueAt,
  ) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    final object = stage
        .hitTest(event.localPosition / scale, opaqueAt: opaqueAt)
        ?.$1;
    if (object?.item.isFigure == true ||
        (object == null &&
            !stage.backdropContains(event.localPosition / scale)))
      return;
    object == null ? stage.selectBackdrop() : stage.selectProp(object);
    stage.scaleSelectedScenery(
      math.exp((-event.scrollDelta.dy * 0.002).clamp(-1, 1)),
    );
  }

  void dispose() {
    for (final contact in _contacts.values) {
      contact.hold?.cancel();
    }
    _contacts.clear();
  }

  void up(StageController stage, int pointer, {bool cancelled = false}) {
    final contact = _contacts.remove(pointer);
    contact?.hold?.cancel();
    if (!cancelled &&
        contact != null &&
        contact.secondary &&
        contact.dragDistance < 3) {
      contact.openMenu?.call();
    }
    stage.release(pointer);
  }
}

class _SceneryContact {
  _SceneryContact(this.prop, this.point, this.touch, this.secondary);
  final StageObject? prop;
  Offset point;
  final bool touch;
  final bool secondary;
  double dragDistance = 0;
  Timer? hold;
  void Function()? openMenu;
}
