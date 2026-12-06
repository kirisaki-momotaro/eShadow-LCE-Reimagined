import 'package:eshadow/desktop_assets.dart';
import 'package:eshadow/features/cutout/background_removal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Bundled model removes a white background and preserves subject detail',
    (tester) async {
      final source = img.Image(width: 128, height: 96, numChannels: 4);
      img.fill(source, color: img.ColorRgba8(255, 255, 255, 255));
      img.fillCircle(
        source,
        x: 64,
        y: 48,
        radius: 32,
        color: img.ColorRgba8(200, 30, 30, 255),
      );
      source.getPixel(64, 48).a = 180;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final photo = img.encodePng(source);
      final bundled = await removeBackground(photo);
      // Simulate Flutter retaining a stale asset directory after the desktop bundle was rebuilt.
      messenger.setMockMessageHandler(
        'flutter/assets',
        (ByteData? _) async => null,
      );
      late final Uint8List recovered;
      try {
        recovered = await removeBackground(photo);
        final greek = await desktopAssets.loadString(
          'assets/catalog/Figures/MaxiKritis/Αξιωματικός Έρημος.json',
        );
        expect(greek, contains('figureName'));
      } finally {
        messenger.setMockMessageHandler('flutter/assets', null);
      }
      expect(recovered, bundled);
      final cutout = img.decodePng(recovered)!;
      expect((cutout.width, cutout.height), (128, 96));
      expect(cutout.getPixel(0, 0).a, lessThan(20));
      expect(cutout.getPixel(64, 48).a, inInclusiveRange(155, 180));
      expect(cutout.getPixel(64, 48).r, 200);
    },
  );
}
