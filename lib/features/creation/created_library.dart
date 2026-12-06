import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import '../library/catalog.dart';

Future<Directory> _libraryDirectory() async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}/library').create(recursive: true);
}

Future<List<CatalogItem>> loadCreatedItems({Directory? directory}) async {
  final root = directory ?? await _libraryDirectory();
  final items = <CatalogItem>[];
  await for (final entry in root.list()) {
    if (entry is! Directory) continue;
    final metadata = File('${entry.path}/item.json');
    final png = File('${entry.path}/item.png');
    if (!await metadata.exists() || !await png.exists()) continue;
    final thumbnail = File('${entry.path}/thumbnail.png');
    items.add(
      CatalogItem.fromLocalDefinition(
        id: entry.uri.pathSegments.where((p) => p.isNotEmpty).last,
        imagePath: png.path,
        thumbnailPath: await thumbnail.exists() ? thumbnail.path : null,
        definition: await _readDefinition(metadata),
      ),
    );
  }
  return items;
}

Future<Map<String, dynamic>> loadCreatedDefinition(CatalogItem item) {
  final path = item.imagePath;
  if (path == null) throw ArgumentError('Expected a locally created item.');
  return _readDefinition(File('${File(path).parent.path}/item.json'));
}

Future<Map<String, dynamic>> _readDefinition(File file) async =>
    jsonDecode(await file.readAsString()) as Map<String, dynamic>;

Future<CatalogItem> saveCreatedItem({
  required String name,
  required Uint8List png,
  required int width,
  required int height,
  required bool isFigure,
  bool fullScreenScenery = true,
  Directory? directory,
}) async {
  final metadata = isFigure
      ? {
          'figureName': name,
          'figureSpriteSheet': 'item.png',
          'figurePackPath': '',
          'figurePartList': [
            {
              'partName': 'Body',
              'partStartPoint': {'x': 0, 'y': 0},
              'partSize': {'x': width, 'y': height},
              'isControlled': true,
            },
          ],
          'jointList': [],
        }
      : {
          'sceneryName': name,
          'scenerySpriteSheet': 'item.png',
          'sceneryPackPath': '',
          'fullScreenScenery': fullScreenScenery,
        };
  return _saveDefinition(png, {
    ...metadata,
    'pixelsPerUnit': math.max(width, height) / 2,
    'width': width,
    'height': height,
  }, directory: directory);
}

Future<CatalogItem> saveRiggedFigure({
  required String name,
  required Uint8List png,
  required Map<String, dynamic> definition,
  Directory? directory,
}) => _saveDefinition(
  png,
  {
    ...definition,
    'figureName': name,
    'figureSpriteSheet': 'item.png',
    'figurePackPath': '',
  },
  directory: directory,
  assembleThumbnail: true,
);

Future<CatalogItem> _saveDefinition(
  Uint8List png,
  Map<String, dynamic> definition, {
  Directory? directory,
  bool assembleThumbnail = false,
}) async {
  final root = directory ?? await _libraryDirectory();
  final folder = await root.createTemp('custom-');
  final image = File('${folder.path}/item.png');
  final thumbnail = assembleThumbnail
      ? File('${folder.path}/thumbnail.png')
      : null;
  try {
    final item = CatalogItem.fromLocalDefinition(
      id: folder.uri.pathSegments.where((p) => p.isNotEmpty).last,
      imagePath: image.path,
      thumbnailPath: thumbnail?.path,
      definition: definition,
    );
    if (thumbnail != null) {
      await thumbnail.writeAsBytes(
        await _figurePreview(item, png),
        flush: true,
      );
    }
    await image.writeAsBytes(png, flush: true);
    // Publish the definition last so an interrupted save never exposes a partial item.
    final pending = File('${folder.path}/item.tmp');
    await pending.writeAsString(jsonEncode(definition), flush: true);
    await pending.rename('${folder.path}/item.json');
    return item;
  } catch (_) {
    await folder.delete(recursive: true);
    rethrow;
  }
}

Future<Uint8List> _figurePreview(CatalogItem item, Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    final atlas = (await codec.getNextFrame()).image;
    try {
      if (atlas.width != item.imageSize.width ||
          atlas.height != item.imageSize.height) {
        throw const FormatException(
          'Atlas dimensions differ from its definition.',
        );
      }

      final bounds = item.bounds!;
      final scale = math.min(1.0, 256 / bounds.longestSide);
      final recording = ui.PictureRecorder();
      final canvas = ui.Canvas(recording)
        ..scale(scale)
        ..translate(-bounds.left, -bounds.top);
      final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
      for (final part in item.parts) {
        canvas.drawImageRect(
          atlas,
          part.source,
          part.position & part.source.size,
          paint,
        );
      }
      final drawing = recording.endRecording();
      try {
        final preview = await drawing.toImage(
          (bounds.width * scale).ceil(),
          (bounds.height * scale).ceil(),
        );
        try {
          final bytes = await preview.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (bytes == null)
            throw StateError('Could not encode the figure preview.');
          return bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          );
        } finally {
          preview.dispose();
        }
      } finally {
        drawing.dispose();
      }
    } finally {
      atlas.dispose();
    }
  } finally {
    codec.dispose();
  }
}
