import 'dart:io';

import 'package:eshadow/app.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Undo is visible after cutting at 800 × 600', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const channel = MethodChannel('plugins.flutter.io/file_selector');
    final messenger = tester.binding.defaultBinaryMessenger;
    final photo = File(
      'assets/catalog/Figures/ShadowTheater/Karagkiozis_Thumb.png',
    ).absolute;
    messenger.setMockMethodCallHandler(channel, (_) async => [photo.path]);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const EShadowApp());
    await tester.tap(find.text('Create a figure'));
    await tester.pumpAndSettle();
    final next = find.text('Next');
    await tester.runAsync(() async {
      await tester.tap(find.text('Open photo'));
      for (
        var attempt = 0;
        next.evaluate().isEmpty && attempt < 30;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();

    final canvas = find.byKey(const ValueKey('rig-canvas'));
    final rect = tester.getRect(canvas);
    expect(rect.height, greaterThanOrEqualTo(270));
    final undo = find.text('Undo last cut');
    final tray = find.byKey(const ValueKey('rig-piece-strip'));
    for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
      Offset point(double x, double y) =>
          rect.topLeft + Offset(rect.width * x, rect.height * y);
      final stroke = await tester.startGesture(point(.2, .2), kind: kind);
      for (final corner in [point(.6, .2), point(.6, .7), point(.2, .7)]) {
        await stroke.moveTo(corner);
        await tester.pump();
      }
      await stroke.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(canvas), rect);
      expect(tray, findsOneWidget, reason: 'cut was created with $kind');
      expect(undo, findsOneWidget);
      final undoCenter = tester.getCenter(undo);
      expect(undoCenter.dy, lessThan(tester.getTopLeft(next).dy));
      await tester.tapAt(undoCenter, kind: kind);
      await tester.pumpAndSettle();
      expect(undo, findsNothing);
      expect(tray, findsNothing);
    }
  });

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
