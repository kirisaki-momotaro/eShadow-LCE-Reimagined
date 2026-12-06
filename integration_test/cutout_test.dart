import 'package:eshadow/features/cutout/background_removal.dart';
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
    img.fillCircle(source,
        x: 64, y: 48, radius: 32, color: img.ColorRgba8(200, 30, 30, 255));
    source.getPixel(64, 48).a = 180;
    final cutout =
        img.decodePng(await removeBackground(img.encodePng(source)))!;
    expect((cutout.width, cutout.height), (128, 96));
    expect(cutout.getPixel(0, 0).a, lessThan(20));
    expect(cutout.getPixel(64, 48).a, inInclusiveRange(155, 180));
    expect(cutout.getPixel(64, 48).r, 200);
  });
}
