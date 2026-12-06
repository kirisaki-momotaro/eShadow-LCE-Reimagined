import 'package:eshadow/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Presents the workspace at desktop and portrait tablet widths', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const EShadowApp());
    await tester.tap(find.text('Create a figure'));
    await tester.pumpAndSettle();

    expect(find.text('1. Import image'), findsOneWidget);
    expect(find.text('2. Remove background'), findsOneWidget);
    expect(find.text('3. Cut pieces'), findsOneWidget);
    expect(find.text('4. Add joints'), findsOneWidget);
    expect(find.text('Open photo'), findsOneWidget);
    expect(find.text('Start with a picture'), findsOneWidget);
    expect(find.text('Cutout'), findsNothing);
    await tester.binding.setSurfaceSize(const Size(700, 900));
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Changes workspace and Material locale to Greek', (tester) async {
    await tester.pumpWidget(const EShadowApp());

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ελληνικά'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Δημιουργία φιγούρας'));
    await tester.pumpAndSettle();

    final openPhoto = find.text('Άνοιγμα φωτογραφίας');
    expect(find.text('Δημιουργία φιγούρας'), findsOneWidget);
    expect(openPhoto, findsOneWidget);
    expect(
      Localizations.localeOf(tester.element(openPhoto)),
      const Locale('el'),
    );
    expect(tester.takeException(), isNull);
  });
}
