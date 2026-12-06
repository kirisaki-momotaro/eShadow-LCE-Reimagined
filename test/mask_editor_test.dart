import 'dart:typed_data';

import 'package:eshadow/features/cutout/mask_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Erases a stroke, restores source alpha, and can undo a brush edit',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(700, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final original = img.Image(width: 100, height: 100, numChannels: 4);
      final cutout = img.Image(width: 100, height: 100, numChannels: 4);
      img.fill(original, color: img.ColorRgba8(30, 60, 120, 128));
      img.fillRect(
        cutout,
        x1: 0,
        y1: 0,
        x2: 49,
        y2: 99,
        color: img.ColorRgba8(30, 60, 120, 255),
      );
      Uint8List? edited;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () async {
                  edited = await Navigator.push<Uint8List>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MaskEditor(
                        original: img.encodePng(original),
                        cutout: img.encodePng(cutout),
                      ),
                    ),
                  );
                },
                child: const Text('Open mask'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open mask'));
      await tester.pump();
      final canvas = find.byKey(const ValueKey('mask-canvas'));
      Future<void> waitUntil(bool Function() finished) async {
        for (var attempt = 0; attempt < 40 && !finished(); attempt++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(finished(), isTrue);
      }

      await waitUntil(() => canvas.evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      final rect = tester.getRect(canvas);
      Offset point(double x, double y) =>
          rect.topLeft + Offset(rect.width * x, rect.height * y);

      final start = point(.25, .25);
      await tester.dragFrom(start, point(.25, .55) - start);
      await tester.pump();
      await tester.tap(find.text('Restore'));
      await tester.pump();
      await tester.tapAt(point(.65, .35));
      await tester.pump();
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.tapAt(point(.75, .60));
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pump();
      await waitUntil(() => edited != null);
      final result = img.decodePng(edited!)!;
      expect(result.getPixel(25, 40).a, 0);
      expect(result.getPixel(25, 75).a, 255);
      expect(result.getPixel(65, 35).a, 0);
      expect(result.getPixel(75, 60).a, 128);
      expect(result.getPixel(75, 60).b, closeTo(120, 2));
      expect(tester.takeException(), isNull);
    },
  );
}
