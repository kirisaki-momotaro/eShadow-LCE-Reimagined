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
    final export = find.widgetWithText(FilledButton, 'Εξαγωγή βίντεο');
    expect(tester.widget<FilledButton>(export).onPressed, isNull);
    await tester.tap(find.text('Πίσω στη σκηνή'));
    expect(returned, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Timeline edges trim and re-expand footage, then split at the playhead',
    (tester) async {
      final project = await tester.runAsync(() async {
        final directory = await Directory.systemTemp.createTemp(
          'eshadow-video-test',
        );
        addTearDown(() => directory.delete(recursive: true));
        final project = await VideoProject.open(directory: directory);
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
        return project;
      });
      addTearDown(project!.dispose);
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VideoEditorScreen(project: project, onBackToStage: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final first = find.byKey(const ValueKey('timeline-clip-0'));
      final second = find.byKey(const ValueKey('timeline-clip-1'));
      final handle = find.byKey(const ValueKey('trim-start'));
      expect(handle, findsNothing);
      expect(
        tester.getTopLeft(first).dx,
        lessThan(tester.getTopLeft(second).dx),
      );
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(handle, findsOneWidget);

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

      await edit(() => tester.drag(handle, const Offset(48, 0)));
      expect(project.clips.first.start, 4);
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
      expect(tester.takeException(), isNull);
    },
  );
}
