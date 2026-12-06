import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:eshadow/features/creation/created_library.dart';
import 'package:eshadow/features/stage/stage_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test(
    'Items with the same display name survive reopening the library',
    () async {
      final library = await Directory.systemTemp.createTemp('eshadow-library-');
      addTearDown(() => library.delete(recursive: true));
      for (final figure in [true, false]) {
        await saveCreatedItem(
          name: 'Σκιά',
          width: 40,
          height: 50,
          png: Uint8List(4),
          isFigure: figure,
          directory: library,
        );
      }
      await Directory('${library.path}/unfinished').create();
      final items = await loadCreatedItems(directory: library);
      expect(items.map((item) => item.nameEl), ['Σκιά', 'Σκιά']);
      expect(items.map((item) => item.id).toSet().length, 2);
      expect(items.where((item) => item.isFigure), hasLength(1));
      expect(items.where((item) => item.fullScreenScenery), hasLength(1));
    },
  );

  test(
    'Reopens authored atlas pieces and their hinge in the same pose',
    () async {
      final library = await Directory.systemTemp.createTemp('eshadow-library-');
      addTearDown(() => library.delete(recursive: true));
      final atlas = img.Image(width: 60, height: 30, numChannels: 4);
      img.fill(atlas, color: img.ColorRgba8(255, 0, 0, 255));
      final saved = await saveRiggedFigure(
        name: 'Bird',
        png: img.encodePng(atlas),
        definition: {
          'width': 60,
          'height': 30,
          'pixelsPerUnit': 30,
          'figurePartList': [
            {
              'partName': 'Body',
              'partStartPoint': {'x': 0, 'y': 0},
              'partSize': {'x': 30, 'y': 30},
              'partPosition': {'x': -5, 'y': 6},
              'isControlled': true,
            },
            {
              'partName': 'Wing',
              'partStartPoint': {'x': 40, 'y': 0},
              'partSize': {'x': 20, 'y': 14},
              'partPosition': {'x': 19, 'y': 10},
              'isControlled': true,
            },
          ],
          'jointList': [
            {
              'figurePart1': 'Body',
              'figurePart2': 'Wing',
              'figurePart1Anchor': {'x': 25, 'y': 8},
              'figurePart2Anchor': {'x': 41, 'y': 4},
            },
          ],
        },
        directory: library,
      );
      final reopened = (await loadCreatedItems(directory: library)).single;
      expect(reopened.id, saved.id);
      expect(reopened.bounds, const Rect.fromLTWH(-5, 6, 44, 30));
      final wing = reopened.parts.last;
      final joint = reopened.joints.single;
      expect(wing.source, const Rect.fromLTWH(40, 0, 20, 14));
      expect(wing.position, const Offset(19, 10));
      expect(wing.isControlled, isTrue);
      expect(joint.part2, wing.name);
      expect(joint.anchor2, const Offset(1, 4));
      expect(
        reopened.parts.first.position + joint.anchor1,
        wing.position + joint.anchor2,
      );
      final stage = StageController()..addFigure(reopened);
      addTearDown(stage.dispose);
      final [bodyPart, wingPart] = stage.objects.single.parts;
      final scale = wingPart.size.width / wing.source.width;
      expect(
        wingPart.body.position.x - bodyPart.body.position.x,
        closeTo(19 * scale, 0.00001),
      );
      final definition = await loadCreatedDefinition(reopened);
      expect(definition['figureSpriteSheet'], 'item.png');
      final preview = img.decodePng(
        File(reopened.thumbnailAsset).readAsBytesSync(),
      )!;
      expect((preview.width, preview.height), (44, 30));
    },
  );
}
