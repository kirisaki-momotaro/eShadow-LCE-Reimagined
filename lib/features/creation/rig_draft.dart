import 'dart:ui';

class RigPiece {
  RigPiece(this.name, this.outline, this.bounds);
  final String name;
  final List<Offset> outline;
  final Rect bounds;
  Offset translation = Offset.zero;

  bool contains(Offset source) =>
      (Path()..addPolygon(outline, true)).contains(source);
}

class RigJoint {
  RigJoint(this.parent, this.child, this.parentAnchor, this.childAnchor);
  int parent, child;
  final Offset parentAnchor, childAnchor;
}

class RigDraft {
  RigDraft(this.width, this.height);
  final int width, height;
  final pieces = <RigPiece>[];
  final joints = <RigJoint>[];
  bool get connected => pieces.isNotEmpty && joints.length == pieces.length - 1;

  bool addPiece(String name, List<Offset> outline) {
    final points = outline
        .map(
          (p) => Offset(
            p.dx.clamp(0, width.toDouble()),
            p.dy.clamp(0, height.toDouble()),
          ),
        )
        .toList();
    if (points.length < 3 ||
        name.trim().isEmpty ||
        pieces.any((p) => p.name == name.trim()))
      return false;
    final shape = Path()..addPolygon(points, true);
    final rect = shape.getBounds();
    double twiceArea = 0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      twiceArea += a.dx * b.dy - b.dx * a.dy;
    }
    if (twiceArea.abs() < 2) return false;
    pieces.add(
      RigPiece(
        name.trim(),
        List.unmodifiable(points),
        Rect.fromLTRB(
          rect.left.floorToDouble(),
          rect.top.floorToDouble(),
          rect.right.ceilToDouble(),
          rect.bottom.ceilToDouble(),
        ),
      ),
    );
    return true;
  }

  Set<int> _component(int index) {
    final found = {index};
    final pending = [index];
    while (pending.isNotEmpty) {
      final part = pending.removeLast();
      for (final joint in joints) {
        final next = joint.parent == part
            ? joint.child
            : joint.child == part
            ? joint.parent
            : null;
        if (next != null && found.add(next)) pending.add(next);
      }
    }
    return found;
  }

  void movePiece(int index, Offset delta) {
    for (final i in _component(index)) {
      pieces[i].translation += delta;
    }
  }

  bool addJoint(int parent, int child, Offset pivot, {Offset? childPivot}) {
    if (_component(parent).contains(child)) return false;
    final a = pieces[parent], b = pieces[child];
    final end = childPivot ?? pivot;
    final sourceA = pivot - a.translation, sourceB = end - b.translation;
    if (!a.contains(sourceA) || !b.contains(sourceB)) return false;
    movePiece(child, pivot - end);
    joints.add(
      RigJoint(
        parent,
        child,
        sourceA - a.bounds.topLeft,
        sourceB - b.bounds.topLeft,
      ),
    );
    return true;
  }

  void removeJoint(int index) => joints.removeAt(index);

  void removePiece(int index) {
    pieces.removeAt(index);
    joints.removeWhere((j) => j.parent == index || j.child == index);
    for (final j in joints) {
      if (j.parent > index) j.parent--;
      if (j.child > index) j.child--;
    }
  }

  void useWholeImage(String name) {
    if (pieces.isNotEmpty) return;
    final w = width.toDouble(), h = height.toDouble();
    addPiece(name, [Offset.zero, Offset(w, 0), Offset(w, h), Offset(0, h)]);
  }
}
