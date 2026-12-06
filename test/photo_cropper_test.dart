import 'package:eshadow/features/cutout/photo_cropper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Crop moves with the corner and keeps the selected source pixels',
    (tester) async {
      final original = img.Image(width: 80, height: 40, numChannels: 4);
      for (final p in original) {
        p.setRgba(p.x, p.y, 100, 255);
      }
      final photo = img.encodePng(original);
      Rect? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await Navigator.push<Rect>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PhotoCropper(
                      photo: photo,
                      size: const Size(80, 40),
                      initial: const Rect.fromLTWH(0, 0, 80, 40),
                    ),
                  ),
                );
              },
              child: const Text('Open crop'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open crop'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(const ValueKey('crop-surface')));
      await tester.dragFrom(
        rect.topLeft + const Offset(2, 2),
        Offset(rect.width / 4, rect.height / 4),
      );
      await tester.pump();
      await tester.tap(find.text('Apply crop'));
      await tester.pumpAndSettle();
      expect(selected!.left, closeTo(20, 1));
      expect(selected!.top, closeTo(10, 1));
      expect(selected!.bottomRight, const Offset(80, 40));
      await tester.runAsync(() async {
        final image = img.decodePng(await cropPhoto(photo, selected!))!;
        expect(image.width, selected!.width.toInt());
        expect(image.height, selected!.height.toInt());
        final first = image.getPixel(0, 0);
        expect(first.r, selected!.left.toInt());
        expect(first.g, selected!.top.toInt());
      });
    },
  );
}
