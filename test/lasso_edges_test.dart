import 'dart:typed_data';

import 'package:eshadow/features/creation/lasso_edges.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Lasso favors nearby alpha and color boundaries', () {
    for (final alphaEdge in [true, false]) {
      final rgba = Uint8List(24 * 24 * 4);
      for (var y = 0; y < 24; y++) {
        for (var x = 0; x < 24; x++) {
          final index = (y * 24 + x) * 4;
          final color = x >= 12 ? 255 : 0;
          rgba[index] = color;
          rgba[index + 1] = color;
          rgba[index + 2] = color;
          rgba[index + 3] = alphaEdge ? color : 255;
        }
      }
      final edges = LassoEdges(24, 24, rgba);
      expect(edges.snap(const Offset(8, 10), 6), const Offset(11, 10));
      expect(edges.snap(const Offset(3, 10), 4), const Offset(3, 10));
    }
  });
}
