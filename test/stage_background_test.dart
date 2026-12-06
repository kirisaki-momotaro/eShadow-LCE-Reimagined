import 'dart:io';
import 'dart:ui' as ui;

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/stage/stage_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  testWidgets(
    'Stage pixels follow backdrop transforms, layer order, replacement and removal',
    (tester) async {
      final folder = Directory.systemTemp.createTempSync('stage-paint-test-');
      addTearDown(() => folder.delete(recursive: true));
      Future<CatalogItem> art(
        String name,
        img.Color left,
        img.Color right, {
        bool figure = false,
      }) async {
        final image = img.Image(width: 160, height: 90, numChannels: 4);
        img.fill(image, color: left);
        img.fillRect(image, x1: 80, y1: 0, x2: 159, y2: 89, color: right);
        final file = File('${folder.path}/$name.png');
        await file.writeAsBytes(img.encodePng(image));
        return CatalogItem.created(
          id: name,
          name: name,
          imagePath: file.path,
          width: 160,
          height: 90,
          isFigure: figure,
        );
      }

      final red = img.ColorRgb8(240, 10, 10),
          blue = img.ColorRgb8(10, 10, 240),
          green = img.ColorRgb8(10, 240, 10);
      final items = await tester.runAsync(
        () async => [
          await art('back', red, blue),
          await art('other', blue, blue),
          await art('figure', green, green, figure: true),
        ],
      );
      final stage = StageController()
        ..setBackdrop(items![0])
        ..addFigure(items[2]);
      final canvas = find.byKey(const ValueKey('stage-canvas'));
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(),
        ),
      );
      await tester.runAsync(() async {
        for (final item in items) {
          await precacheImage(
            item.imageProvider,
            tester.element(find.byType(SizedBox)),
          );
        }
      });
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageView(controller: stage),
        ),
      );
      await tester.pump();
      Future<(int, int, int)> pixel(double x, double y) async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find
              .descendant(of: canvas, matching: find.byType(RepaintBoundary))
              .first,
        );
        final rgb = await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final rgba = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            final i =
                ((image.height * y).floor() * image.width +
                    (image.width * x).floor()) *
                4;
            return (
              rgba!.getUint8(i),
              rgba.getUint8(i + 1),
              rgba.getUint8(i + 2),
            );
          } finally {
            image.dispose();
          }
        });
        return rgb!;
      }

      expect(await pixel(.2, .25), (240, 10, 10));
      expect(await pixel(.8, .25), (10, 10, 240));
      expect(await pixel(.5, .7), (10, 240, 10));
      stage.selectBackdrop();
      stage.flipSelected();
      await tester.pump();
      expect(await pixel(.2, .25), (10, 10, 240));
      stage.transformScenery(null, 1, 3.141592653589793);
      await tester.pump();
      expect(await pixel(.2, .25), (240, 10, 10));
      stage.reorderLayer(0, 1);
      await tester.pump();
      expect(await pixel(.48, .7), (240, 10, 10));
      stage.setBackdrop(items[1]);
      await tester.pumpAndSettle();
      expect(await pixel(.48, .7), (10, 10, 240));
      stage.setBackdrop(null);
      await tester.pump();
      expect(await pixel(.48, .7), (10, 240, 10));
      final (r, g, b) = await pixel(.2, .25);
      expect(r, greaterThan(g));
      expect(g, greaterThan(b));
      await tester.pumpWidget(const SizedBox());
      stage.dispose();
    },
  );
}
