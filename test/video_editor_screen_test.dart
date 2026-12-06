import 'dart:async';
import 'dart:io';

import 'package:eshadow/features/recording/mjpeg_avi.dart';
import 'package:eshadow/features/recording/stage_recorder.dart';
import 'package:eshadow/features/recording/video_project.dart';
import 'package:eshadow/features/video_editor/video_editor_screen.dart';
import 'package:eshadow/features/video_editor/video_timeline.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Empty video editor offers a route back to the stage in Greek', (
    tester,
  ) async {
    final project = await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp(
        'eshadow-video-test',
      );
      addTearDown(() => directory.delete(recursive: true));
      return VideoProject.open(directory: directory);
    });
    addTearDown(project!.dispose);
    var returned = false;
    await tester.binding.setSurfaceSize(const Size(620, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('el'),
        supportedLocales: const [Locale('en'), Locale('el')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: VideoEditorScreen(
            project: project,
            onBackToStage: () => returned = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Δεν υπάρχουν λήψεις'), findsOneWidget);
    expect(find.text('Εξαγωγή βίντεο'), findsNothing);
    expect(find.text('Καθαρισμός χρονογραμμής'), findsNothing);
    await tester.tap(find.text('Πίσω στη σκηνή'));
    expect(returned, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Timeline zooms around the playhead and supports trimming, splitting, and moving takes',
    (tester) async {
      final (project, _, _) = await _recordedProject(tester);
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const SizedBox(height: 74),
                Expanded(
                  child: VideoEditorScreen(
                    project: project,
                    onBackToStage: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.text('Split here')).dy, lessThan(720));
      final external = await tester.runAsync(() async {
        final directory = await Directory.systemTemp.createTemp(
          'eshadow-export-ui',
        );
        addTearDown(() => directory.delete(recursive: true));
        return File('${directory.path}/protected.mp4')
            .writeAsString('Existing file');
      });
      const fileSelector = MethodChannel('plugins.flutter.io/file_selector');
      final messenger = tester.binding.defaultBinaryMessenger;
      final suggestedNames = <String>[];
      messenger.setMockMethodCallHandler(fileSelector, (call) async {
        final name = (call.arguments as Map)['suggestedName'] as String;
        suggestedNames.add(name);
        return name.endsWith('.mp4')
            ? external!.path.replaceFirst('.mp4', '.AVI')
            : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(fileSelector, null));

      await tester.tap(find.text('Export video'));
      await tester.pumpAndSettle();
      expect(find.text('MP4'), findsOneWidget);
      await tester.tap(find.text('Choose file'));
      await tester.pumpAndSettle();
      final existing = find.text(
        'A file already has that name. Choose a new name.',
      );
      for (
        var attempt = 0;
        existing.evaluate().isEmpty && attempt < 30;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(existing, findsOneWidget);
      expect(await tester.runAsync(external!.readAsString), 'Existing file');
      expect(suggestedNames, ['eShadow.mp4']);
      await tester.pumpAndSettle();
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(existing, findsNothing);

      await tester.tap(find.text('Export video'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AVI'));
      await tester.pump();
      await tester.tap(find.text('Choose file'));
      await tester.pumpAndSettle();
      expect(suggestedNames, ['eShadow.mp4', 'eShadow.avi']);

      final first = find.byKey(const ValueKey('timeline-clip-0'));
      final second = find.byKey(const ValueKey('timeline-clip-1'));
      final handle = find.byKey(const ValueKey('trim-start'));
      expect(handle, findsNothing);
      expect(
        tester.getTopLeft(first).dx,
        lessThan(tester.getTopLeft(second).dx),
      );

      Future<void> edit(Future<void> Function() action) async {
        await tester.runAsync(() async {
          final changed = Completer<void>();
          void onChange() => changed.complete();
          project.addListener(onChange);
          try {
            await action();
            await changed.future.timeout(const Duration(seconds: 5));
          } finally {
            project.removeListener(onChange);
          }
        });
        await tester.pump();
        final timeline = find.byType(VideoTimeline);
        for (
          var attempt = 0;
          !tester.widget<VideoTimeline>(timeline).enabled && attempt < 30;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(tester.widget<VideoTimeline>(timeline).enabled, isTrue);
      }

      final firstBeforeTrim = tester.getTopLeft(first).dx;
      final secondBeforeTrim = tester.getTopLeft(second).dx;
      final zoomIn = find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == 'Zoom in timeline',
      );
      final zoomOut = find.byWidgetPredicate(
        (widget) =>
            widget is IconButton && widget.tooltip == 'Zoom out timeline',
      );
      final timelineRuler = find.byKey(const ValueKey('timeline-ruler'));
      final defaultWidth = tester.getSize(first).width;
      await tester.tap(zoomOut);
      await tester.pumpAndSettle();
      expect(tester.getSize(first).width, defaultWidth / 2);
      for (var step = 0; step < 3; step++) {
        await tester.tap(zoomOut);
        await tester.pumpAndSettle();
      }
      expect(tester.getSize(first).width, defaultWidth / 16);
      expect(tester.widget<IconButton>(zoomOut).onPressed, isNull);
      for (var step = 0; step < 4; step++) {
        await tester.tap(zoomIn);
        await tester.pumpAndSettle();
      }
      expect(tester.getSize(first).width, defaultWidth);

      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(handle, findsOneWidget);
      final playheadX = tester.getCenter(first).dx;
      await tester.tap(zoomIn);
      await tester.pumpAndSettle();
      expect(tester.getCenter(first).dx, playheadX);
      await tester.tap(zoomIn);
      await tester.pumpAndSettle();
      expect(tester.getCenter(first).dx, playheadX);
      expect(tester.widget<IconButton>(zoomIn).onPressed, isNull);
      await tester.tap(zoomOut);
      await tester.pumpAndSettle();
      await tester.tap(zoomOut);
      await tester.pumpAndSettle();

      final firstRuler = tester.getRect(timelineRuler);
      await tester.tapAt(Offset(firstBeforeTrim, firstRuler.center.dy));
      await tester.pumpAndSettle();
      await tester.tap(zoomIn);
      await tester.pumpAndSettle();
      expect(tester.getSize(first).width, defaultWidth * 2);
      await edit(() => tester.drag(handle, const Offset(96, 0)));
      expect(project.clips.first.start, 4);
      expect(project.clips.first.timelineStart, 4);
      final zoomedRuler = tester.getRect(timelineRuler);
      await tester.tapAt(Offset(firstBeforeTrim + 48, zoomedRuler.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('${videoTime(2)} / ${videoTime(40)}'), findsOneWidget);

      await tester.tap(zoomOut);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(first).dx, firstBeforeTrim + 48);
      expect(tester.getTopLeft(second).dx, secondBeforeTrim);
      final gapRuler = tester.getRect(
        find.byKey(const ValueKey('timeline-ruler')),
      );
      await tester.tapAt(Offset(firstBeforeTrim + 24, gapRuler.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('${videoTime(2)} / ${videoTime(40)}'), findsOneWidget);
      final splitAction = find.widgetWithText(OutlinedButton, 'Split here');
      expect(tester.widget<OutlinedButton>(splitAction).onPressed, isNull);
      await edit(() => tester.drag(handle, const Offset(-48, 0)));
      expect(project.clips.first.start, 0);

      await tester.tap(handle);
      await tester.pump();
      await edit(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      });
      expect(project.clips.first.start, 1);
      await edit(() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      });
      expect(project.clips.first.start, 0);

      final ruler = tester.getRect(
        find.byKey(const ValueKey('timeline-ruler')),
      );
      await tester.tapAt(Offset(tester.getCenter(first).dx, ruler.center.dy));
      await tester.pumpAndSettle();
      await edit(() => tester.tap(find.text('Split here')));
      expect(project.clips.map((clip) => clip.takeNumber), [1, 1, 2]);
      expect(project.frameCount, 40);

      final third = find.byKey(const ValueKey('timeline-clip-2'));
      final takeCenter = tester.getCenter(third);
      final grabOffset = takeCenter.dx - tester.getTopLeft(third).dx;
      final blankFrame52 = firstBeforeTrim + 52 * 12 + grabOffset;
      await edit(
        () => tester.dragFrom(
          takeCenter,
          Offset(blankFrame52 - takeCenter.dx, 0),
        ),
      );
      expect(project.clips.last.timelineStart, 52);
      expect(project.frameCount, 72);
      final movedCenter = tester.getCenter(third);
      await edit(
        () => tester.dragFrom(
          movedCenter,
          Offset(firstBeforeTrim + grabOffset - movedCenter.dx, 0),
        ),
      );
      expect(project.clips.map((clip) => clip.takeNumber), [2, 1, 1]);
      expect(project.clips.first.timelineStart, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Clearing confirmed takes persists and preserves exported video',
    (tester) async {
      final (project, storage, source) = await _recordedProject(tester);
      final destination = File('${source.parent.path}/export.avi');
      final exported = await tester.runAsync(() async {
        await project.split(0, 10);
        await project.exportTo(destination.path);
        return destination.readAsBytes();
      });
      await tester.binding.setSurfaceSize(const Size(620, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('el'),
          supportedLocales: const [Locale('en'), Locale('el')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: VideoEditorScreen(project: project, onBackToStage: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      const clearLabel = 'Καθαρισμός χρονογραμμής';
      final clear = find.text(clearLabel);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.text('Να καθαριστεί η χρονογραμμή;'), findsOneWidget);
      await tester.tap(find.text('Ακύρωση'));
      await tester.pumpAndSettle();
      expect(project.clips, hasLength(3));

      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, clearLabel));
      await tester.pumpAndSettle();
      final back = find.widgetWithText(FilledButton, 'Πίσω στη σκηνή');
      final cleanup = Stopwatch()..start();
      while (cleanup.elapsed < const Duration(seconds: 5) &&
          (back.evaluate().isEmpty ||
              tester.widget<FilledButton>(back).onPressed == null)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(back, findsOneWidget);
      expect(tester.widget<FilledButton>(back).onPressed, isNotNull);
      await tester.runAsync(() async {
        final reopened = await VideoProject.open(directory: storage);
        addTearDown(reopened.dispose);
        expect(reopened.clips, isEmpty);
        expect(
          await storage.list().where((entry) => entry is Directory).toList(),
          isEmpty,
        );
        expect(await source.exists(), isTrue);
        expect(await destination.readAsBytes(), exported);
      });
      await tester.pumpAndSettle();
      expect(find.text('Δεν υπάρχουν λήψεις'), findsOneWidget);
      expect(clear, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<(VideoProject, Directory, File)> _recordedProject(
  WidgetTester tester,
) async {
  final fixture = await tester.runAsync(() async {
    final directory = await Directory.systemTemp.createTemp(
      'eshadow-video-test',
    );
    addTearDown(() => directory.delete(recursive: true));
    final storage = Directory('${directory.path}/project');
    final project = await VideoProject.open(directory: storage);
    addTearDown(project.dispose);
    final source = File('${directory.path}/recording.avi');
    final writer = await MjpegAvi.open(
      source,
      StageRecorder.width,
      StageRecorder.height,
      StageRecorder.fps,
    );
    try {
      final image = img.Image(
        width: StageRecorder.width,
        height: StageRecorder.height,
      );
      await writer.frame(img.encodeJpg(image), 0);
      await writer.holdUntil(20);
      await writer.finish();
    } finally {
      await writer.close();
    }
    await project.append(source);
    await project.append(source);
    return (project, storage, source);
  });
  return fixture!;
}
