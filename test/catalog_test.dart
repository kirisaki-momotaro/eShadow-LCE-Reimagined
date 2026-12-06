import 'package:eshadow/features/library/catalog.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bundles original artwork, localized names and assembled joints',
    () async {
      final catalog = await Catalog.load();
      expect(catalog.figures, hasLength(49));
      expect(catalog.sceneries, hasLength(12));
      expect(
        catalog.sceneries.where((item) => item.fullScreenScenery),
        hasLength(3),
      );
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();
      for (final item in [...catalog.figures, ...catalog.sceneries]) {
        expect(assets, contains(item.imageAsset));
        expect(assets, contains(item.thumbnailAsset));
      }

      final puppet = catalog.byId('Karagkiozis')!;
      expect(catalog.figures.first, same(puppet));
      expect(puppet.nameFor(const Locale('el')), 'Καραγκιόζης');
      expect(puppet.nameFor(const Locale('en')), 'Karagiozis');
      expect(puppet.parts, hasLength(7));
      final parts = {for (final part in puppet.parts) part.name: part};
      expect(parts['Down']!.position, const Offset(105, 311));
      for (final joint in puppet.joints) {
        expect(
          parts[joint.part1]!.position + joint.anchor1,
          parts[joint.part2]!.position + joint.anchor2,
        );
      }
      expect(catalog.byId('Fraoula')!.joints, isEmpty);
    },
  );

  test('created figures use a movable part and local artwork', () {
    final puppet = CatalogItem.created(
      id: 'my-figure',
      name: 'My figure',
      imagePath: '/my-figure.png',
      width: 400,
      height: 600,
      isFigure: true,
    );
    expect(puppet.parts.single.isControlled, isTrue);
    expect(puppet.parts.single.source, const Rect.fromLTWH(0, 0, 400, 600));
    expect(puppet.imageProvider, isA<FileImage>());
    expect(puppet.fullScreenScenery, isFalse);
  });
}
