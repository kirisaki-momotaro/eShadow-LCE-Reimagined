import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class CutoutPreview extends StatelessWidget {
  const CutoutPreview({
    required this.title,
    required this.bytes,
    required this.height,
    required this.hint,
    this.transparent = false,
  });

  final String title;
  final Uint8List? bytes;
  final double height;
  final String hint;
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final image = bytes;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xffc6c6c6)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
              child: Text(
                title,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                height: height,
                child: ColoredBox(
                  color: bytes == null
                      ? const Color(0xffececec)
                      : const Color(0xff272727),
                  child: image != null
                      ? CustomPaint(
                          painter: transparent ? const _Checkerboard() : null,
                          child: Image.memory(
                            image,
                            fit: BoxFit.contain,
                            semanticLabel: title,
                          ),
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  hint,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Checkerboard extends CustomPainter {
  const _Checkerboard();

  @override
  void paint(Canvas canvas, Size size) {
    const square = 16.0;
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xfff6f6f6), BlendMode.src);
    final paint = Paint()..color = const Color(0xffdcdcdc);
    for (var y = 0; y * square < size.height; y++) {
      for (var x = y % 2; x * square < size.width; x += 2) {
        canvas.drawRect(
          Rect.fromLTWH(x * square, y * square, square, square),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Checkerboard oldDelegate) => false;
}
