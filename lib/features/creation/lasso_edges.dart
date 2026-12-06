import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

class LassoEdges {
  const LassoEdges(this.width, this.height, this.rgba);

  final int width, height;
  final Uint8List rgba;

  Offset snap(Offset point, int radius) {
    final x = point.dx.round();
    final y = point.dy.round();
    var best = point;
    var bestScore = 18.0;
    final startX = math.max(1, x - radius);
    final endX = math.min(width - 2, x + radius);
    final startY = math.max(1, y - radius);
    final endY = math.min(height - 2, y + radius);
    for (var iy = startY; iy <= endY; iy++) {
      for (var ix = startX; ix <= endX; ix++) {
        final dx = ix - x;
        final dy = iy - y;
        final distance = dx * dx + dy * dy;
        if (distance > radius * radius) continue;
        final pixel = (iy * width + ix) * 4;
        final stride = width * 4;
        final contrast = math.max(
          _contrast(pixel - 4, pixel + 4),
          _contrast(pixel - stride, pixel + stride),
        );
        final score = contrast - math.sqrt(distance) * (128 / radius);
        if (score > bestScore) {
          best = Offset(ix.toDouble(), iy.toDouble());
          bestScore = score;
        }
      }
    }
    return best;
  }

  double _contrast(int first, int second) {
    final alphaA = rgba[first + 3];
    final alphaB = rgba[second + 3];
    final opacity = math.min(alphaA, alphaB) / 255;
    final color =
        (rgba[first] - rgba[second]).abs() +
        (rgba[first + 1] - rgba[second + 1]).abs() +
        (rgba[first + 2] - rgba[second + 2]).abs();
    return (alphaA - alphaB).abs() * 2 + color / 3 * opacity;
  }
}
