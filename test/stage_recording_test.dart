import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:eshadow/features/library/catalog.dart';
import 'package:eshadow/features/recording/stage_recorder.dart';
import 'package:eshadow/features/stage/stage_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  testWidgets('recorded AVI contains the moving stage without surrounding UI', (
    tester,
  ) async {
    final catalog = await Catalog.load();
    final stage = StageController();
    final recorder = StageRecorder();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const Color(0xffff00ff),
          child: Padding(
            padding: const EdgeInsets.all(64),
            child: StageView(controller: stage, recorder: recorder),
          ),
        ),
      ),
    );
    final figure = catalog.byId('AretousaID')!;
    await tester.runAsync(() async {
      await precacheImage(
        figure.imageProvider,
        tester.element(find.byType(StageView)),
      );
      await recorder.start();
    });
    expect(recorder.isRecording, isTrue);
    stage.addFigure(figure);
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      final file = await recorder.stop();
      expect(file, isNotNull);
      final dir = await Directory.systemTemp.createTemp('stage-export-test-');
      try {
        final invalid = '${dir.path}/missing/recording.avi';
        await expectLater(
          recorder.saveTo(invalid),
          throwsA(isA<FileSystemException>()),
        );
        expect(recorder.hasUnsavedRecording, isTrue);
        final exported = File('${dir.path}/performance.avi');
        await recorder.saveTo(exported.path);
        expect(await file!.exists(), isFalse);
        expect(recorder.hasUnsavedRecording, isFalse);
        final bytes = await exported.readAsBytes();
        final data = ByteData.sublistView(bytes);
        int word(int p) => data.getUint32(p, Endian.little);
        String tag(int p) => ascii.decode(bytes.sublist(p, p + 4));
        expect(tag(0), 'RIFF');
        expect(word(4), bytes.length - 8);
        expect(tag(8), 'AVI ');
        final frames = <img.Image>[];
        int p = 224; // First media chunk after the AVI/stream headers.
        while (tag(p) == '00dc') {
          final length = word(p + 4);
          if (frames.isEmpty || tag(p + 8 + length + (length & 1)) == 'idx1') {
            frames.add(
              img.decodeJpg(
                Uint8List.sublistView(bytes, p + 8, p + 8 + length),
              )!,
            );
          }
          p += 8 + length + (length & 1);
        }
        expect(tag(p), 'idx1');
        expect(frames.length, 2);
        for (final frame in frames) {
          expect(frame.width, StageRecorder.width);
          expect(frame.height, StageRecorder.height);
          for (final pixel in [
            frame.getPixel(0, 0),
            frame.getPixel(frame.width - 1, frame.height - 1),
          ]) {
            expect(
              pixel.g,
              greaterThan(150),
            ); // Stage paper, not the magenta app surround.
          }
        }
        final initial = frames.first.getPixel(480, 210);
        final performed = frames.last.getPixel(480, 210);
        expect((performed.g - initial.g).abs(), greaterThan(25));
      } finally {
        await dir.delete(recursive: true);
      }
    });
    await tester.pumpWidget(const SizedBox());
    recorder.dispose();
    stage.dispose();
  });
}
