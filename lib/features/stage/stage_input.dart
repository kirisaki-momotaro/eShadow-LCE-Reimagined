import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../library/catalog.dart';
import 'stage_controller.dart';

/// Keeps each pointer attached to the scenery or puppet it first touched.
class StageInput {
  static const _clickSlop = 3.0;
  static const _tapSlop = 8.0;
  static const _tapTimeout = Duration(milliseconds: 260);

  final _contacts = <int, _Contact>{};
  int _mouseButtons = 0;
  int? _mouseGrip;

  bool _rightChord(
    StageController stage,
    PointerEvent event,
    Offset point,
    bool Function(CatalogItem, Offset) opaqueAt,
  ) {
    if (event.kind != PointerDeviceKind.mouse) return false;
    final previous = _mouseButtons;
    _mouseButtons = event.buttons;
    if (previous & kPrimaryMouseButton != 0 &&
        previous & kSecondaryMouseButton == 0 &&
        event.buttons & kPrimaryMouseButton != 0 &&
        event.buttons & kSecondaryMouseButton != 0) {
      stage.flipAt(
        point,
        pointer: _mouseGrip ?? event.pointer,
        opaqueAt: opaqueAt,
      );
      return true;
    }
    return false;
  }

  void down(
    StageController stage,
    PointerDownEvent event,
    double scale,
    bool Function(CatalogItem, Offset) opaqueAt, {
    bool contextMenu = false,
    void Function(bool)? onFocus,
    void Function(Offset)? onMenu,
  }) {
    final point = event.localPosition / scale;
    if (_rightChord(stage, event, point, opaqueAt)) return;
    if (_contacts.containsKey(event.pointer)) return;

    final object = stage.hitTest(point, opaqueAt: opaqueAt)?.$1;
    final figure = object?.item.isFigure == true;
    final scenery =
        !figure && (object != null || stage.backdropContains(point));
    final secondary = event.buttons == kSecondaryMouseButton;
    if (scenery) {
      object == null ? stage.selectBackdrop() : stage.selectProp(object);
    } else {
      stage.deselectScenery();
    }
    onFocus?.call(scenery);
    if (!figure && !scenery) return;

    final touch = event.kind == PointerDeviceKind.touch;
    final contact = _Contact(
      object: object,
      point: point,
      touch: touch,
      mouse: event.kind == PointerDeviceKind.mouse,
      secondary: secondary,
      since: event.timeStamp,
      flip: (point) =>
          stage.flipAt(point, opaqueAt: opaqueAt, pointer: event.pointer),
      openMenu: scenery && onMenu != null
          ? () {
              object == null
                  ? stage.selectBackdrop()
                  : stage.selectProp(object);
              onMenu(event.position);
            }
          : null,
      contextMenu: contextMenu,
    );
    _contacts[event.pointer] = contact;

    if (contact.mouse && !secondary) _mouseGrip = event.pointer;

    final partner = _partner(event.pointer, contact);
    if (partner != null) {
      final other = partner.value;
      other.hold?.cancel();
      if (other.tap case final existing?) {
        existing.moved = true;
        contact.tap = existing;
      } else {
        contact.tap = other.tap = _TouchTap(
          other.since,
          moved: other.menuOpened || other.travel > _tapSlop,
        );
      }
      if (scenery) stage.release(partner.key);
    }
    if (!secondary && object != null && (!scenery || partner == null)) {
      stage.grab(event.pointer, point, opaqueAt: opaqueAt);
    }
    if (touch && partner == null && contact.openMenu != null) {
      contact.hold = Timer(kLongPressTimeout, () {
        contact.menuOpened = true;
        stage.release(event.pointer);
        contact.openMenu!.call();
      });
    }
  }

  MapEntry<int, _Contact>? _partner(int pointer, _Contact contact) {
    if (!contact.touch) return null;
    for (final other in _contacts.entries) {
      if (other.key != pointer &&
          other.value.touch &&
          other.value.object == contact.object) {
        return other;
      }
    }
    return null;
  }

  void move(
    StageController stage,
    PointerMoveEvent event,
    double scale,
    bool Function(CatalogItem, Offset) opaqueAt,
  ) {
    final point = event.localPosition / scale;
    _rightChord(stage, event, point, opaqueAt);
    final contact = _contacts[event.pointer];
    if (contact == null) return;

    contact.travel += (point - contact.point).distance * scale;
    if (contact.travel > _clickSlop) contact.hold?.cancel();
    final pair = contact.tap;
    if (pair != null && contact.travel > _tapSlop) pair.moved = true;

    final partner = _partner(event.pointer, contact)?.value;
    if (partner != null && contact.object?.item.isFigure != true) {
      if (pair?.moved == true) {
        final before = contact.point - partner.point;
        final after = point - partner.point;
        if (before.distance > 0.02 && after.distance > 0.02) {
          stage.transformScenery(
            contact.object,
            after.distance / before.distance,
            after.direction - before.direction,
          );
        }
      }
    } else if (contact.secondary) {
      if (contact.travel >= _clickSlop &&
          contact.object?.item.isFigure != true) {
        stage.transformScenery(
          contact.object,
          1,
          (point.dx - contact.point.dx) * scale * 0.012,
        );
      }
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
    final point = event.localPosition / scale;
    final object = stage.hitTest(point, opaqueAt: opaqueAt)?.$1;
    if (object?.item.isFigure == true ||
        (object == null && !stage.backdropContains(point)))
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
    _mouseButtons = 0;
    _mouseGrip = null;
  }

  void up(
    StageController stage,
    int pointer, {
    Duration timeStamp = Duration.zero,
    bool cancelled = false,
  }) {
    final contact = _contacts.remove(pointer);
    contact?.hold?.cancel();
    if (pointer == _mouseGrip || contact?.mouse == true) {
      _mouseButtons = 0;
      _mouseGrip = null;
    }
    if (contact != null) {
      if (contact.tap case final pair?) {
        if (cancelled || timeStamp - pair.since > _tapTimeout)
          pair.moved = true;
        pair.released++;
        if (pair.released == 2 && !pair.moved) contact.flip(contact.point);
      } else if (!cancelled &&
          contact.secondary &&
          contact.travel < _clickSlop) {
        if (contact.contextMenu && contact.openMenu != null) {
          contact.openMenu!.call();
        } else {
          contact.flip(contact.point);
        }
      }
    }
    stage.release(pointer);
  }
}

class _Contact {
  _Contact({
    required this.object,
    required this.point,
    required this.touch,
    required this.mouse,
    required this.secondary,
    required this.since,
    required this.flip,
    required this.openMenu,
    required this.contextMenu,
  });

  final StageObject? object;
  Offset point;
  final bool touch, mouse, secondary, contextMenu;
  final Duration since;
  final bool Function(Offset) flip;
  final void Function()? openMenu;
  double travel = 0;
  Timer? hold;
  _TouchTap? tap;
  bool menuOpened = false;
}

class _TouchTap {
  _TouchTap(this.since, {required this.moved});

  final Duration since;
  bool moved;
  int released = 0;
}
