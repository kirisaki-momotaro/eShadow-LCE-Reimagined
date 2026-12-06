import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../../desktop_assets.dart';

const _assetRoot = 'assets/catalog';

class Catalog {
  Catalog._(this.figures, this.sceneries)
    : _byId = {
        for (final item in [...figures, ...sceneries]) item.id: item,
      };

  final List<CatalogItem> figures;
  final List<CatalogItem> sceneries;
  final Map<String, CatalogItem> _byId;

  CatalogItem? byId(String id) => _byId[id];

  static Future<Catalog> load() async {
    final catalog = await _loadJson('$_assetRoot/catalog.json');

    Future<List<CatalogItem>> loadItems(String key, bool isFigure) async {
      final entries = (catalog[key] as List).cast<Map<String, dynamic>>();
      return List.unmodifiable(
        await Future.wait(entries.map((entry) => _loadItem(entry, isFigure))),
      );
    }

    final groups = await Future.wait([
      loadItems('figures', true),
      loadItems('sceneries', false),
    ]);
    return Catalog._(groups[0], groups[1]);
  }
}

class CatalogItem {
  const CatalogItem._({
    required this.id,
    required this.nameEn,
    required this.nameEl,
    required this.imageAsset,
    required this.thumbnailAsset,
    required this.imagePath,
    required this.imageSize,
    required this.pixelsPerUnit,
    required this.isFigure,
    required this.fullScreenScenery,
    required this.parts,
    required this.joints,
    required this.bounds,
  });

  factory CatalogItem.created({
    required String id,
    required String name,
    required String imagePath,
    required int width,
    required int height,
    required bool isFigure,
    bool fullScreenScenery = true,
  }) {
    final size = Size(width.toDouble(), height.toDouble());
    final bounds = Offset.zero & size;
    return CatalogItem._(
      id: id,
      nameEn: name,
      nameEl: name,
      imageAsset: imagePath,
      thumbnailAsset: imagePath,
      imagePath: imagePath,
      imageSize: size,
      pixelsPerUnit: size.longestSide / 2,
      isFigure: isFigure,
      fullScreenScenery: !isFigure && fullScreenScenery,
      parts: isFigure
          ? List.unmodifiable([FigurePart('Body', bounds, Offset.zero, true)])
          : const [],
      joints: const [],
      bounds: isFigure ? bounds : null,
    );
  }

  factory CatalogItem.fromLocalDefinition({
    required String id,
    required String imagePath,
    required Map<String, dynamic> definition,
    String? thumbnailPath,
  }) {
    final isFigure = definition.containsKey('figureName');
    final name = definition[isFigure ? 'figureName' : 'sceneryName'] as String;
    return _itemFromDefinition(
      id: id,
      nameEn: name,
      nameEl: name,
      image: imagePath,
      thumbnail: thumbnailPath ?? imagePath,
      imagePath: imagePath,
      size: _imageSize(definition),
      isFigure: isFigure,
      definition: definition,
    );
  }

  final String id;
  final String nameEn;
  final String nameEl;
  final String imageAsset;
  final String thumbnailAsset;
  final String? imagePath;
  final Size imageSize;
  final double pixelsPerUnit;
  final bool isFigure;
  final bool fullScreenScenery;
  final List<FigurePart> parts;
  final List<FigureJoint> joints;
  final Rect? bounds;

  String nameFor(Locale locale) =>
      locale.languageCode == 'el' ? nameEl : nameEn;

  ImageProvider get imageProvider => _provider(imageAsset);

  ImageProvider get thumbnailProvider => _provider(thumbnailAsset);

  ImageProvider _provider(String asset) {
    return imagePath == null
        ? ExactAssetImage(asset, bundle: desktopAssets)
        : FileImage(File(asset));
  }
}

class FigurePart {
  const FigurePart(this.name, this.source, this.position, this.isControlled);

  final String name;
  final Rect source;
  final Offset position;
  final bool isControlled;
}

class FigureJoint {
  const FigureJoint(this.part1, this.part2, this.anchor1, this.anchor2);

  final String part1;
  final String part2;
  final Offset anchor1;
  final Offset anchor2;
}

Future<Map<String, dynamic>> _loadJson(String path) async {
  return jsonDecode((await desktopAssets.loadString(path)).trimLeft())
      as Map<String, dynamic>;
}

Future<CatalogItem> _loadItem(Map<String, dynamic> entry, bool isFigure) async {
  final definitionPath = '$_assetRoot/${entry['definition']}';
  final definition = await _loadJson(definitionPath);
  final directory = definitionPath.substring(
    0,
    definitionPath.lastIndexOf('/'),
  );
  final sheetKey = isFigure ? 'figureSpriteSheet' : 'scenerySpriteSheet';
  return _itemFromDefinition(
    id: entry['id'] as String,
    nameEn: entry['nameEn'] as String,
    nameEl: entry['nameEl'] as String,
    image: '$directory/${definition[sheetKey]}',
    thumbnail: '$_assetRoot/${entry['thumbnail']}',
    size: _imageSize(entry),
    isFigure: isFigure,
    definition: definition,
  );
}

CatalogItem _itemFromDefinition({
  required String id,
  required String nameEn,
  required String nameEl,
  required String image,
  required String thumbnail,
  String? imagePath,
  required Size size,
  required bool isFigure,
  required Map<String, dynamic> definition,
}) {
  final rawParts = (definition['figurePartList'] as List? ?? const [])
      .cast<Map<String, dynamic>>();
  final sources = <String, Rect>{};
  final positions = <String, Offset>{};
  for (final part in rawParts) {
    final name = part['partName'] as String;
    final source = _point(part['partStartPoint']) & _size(part['partSize']);
    if (name.isEmpty ||
        sources.containsKey(name) ||
        source.isEmpty ||
        source.left < 0 ||
        source.top < 0 ||
        source.right > size.width ||
        source.bottom > size.height) {
      throw FormatException('Invalid rectangle or duplicate part: $name');
    }
    sources[name] = source;
    if (part.containsKey('partPosition')) {
      positions[name] = _point(part['partPosition']);
    }
  }
  if (isFigure && sources.isEmpty) {
    throw const FormatException('The figure has no parts.');
  }

  final joints = <FigureJoint>[];
  for (final joint in definition['jointList'] as List? ?? const []) {
    // The original one-piece figures store an empty object as their joint list.
    if ((joint as Map).isEmpty) continue;
    final part1 = joint['figurePart1'] as String;
    final part2 = joint['figurePart2'] as String;
    final source1 = sources[part1];
    final source2 = sources[part2];
    if (source1 == null || source2 == null || part1 == part2) {
      throw const FormatException('A joint must connect two different parts.');
    }
    final anchor1 = _point(joint['figurePart1Anchor']) - source1.topLeft;
    final anchor2 = _point(joint['figurePart2Anchor']) - source2.topLeft;
    joints.add(FigureJoint(part1, part2, anchor1, anchor2));

    // Match the original importer's joint order and top-left sprite pivots.
    if (positions[part2] case final position?) {
      positions.putIfAbsent(part1, () => position + anchor2 - anchor1);
    } else {
      final position = positions.putIfAbsent(part1, () => Offset.zero);
      positions[part2] = position + anchor1 - anchor2;
    }
  }

  Rect? bounds;
  final parts = <FigurePart>[];
  for (final part in rawParts) {
    final name = part['partName'] as String;
    final source = sources[name]!;
    final position = positions[name] ?? Offset.zero;
    final rect = position & source.size;
    bounds = bounds?.expandToInclude(rect) ?? rect;
    parts.add(FigurePart(name, source, position, part['isControlled'] == true));
  }

  final pixelsPerUnit = _number(definition['pixelsPerUnit']);
  if (pixelsPerUnit <= 0) {
    throw const FormatException('Pixels per unit must be positive.');
  }
  return CatalogItem._(
    id: id,
    nameEn: nameEn,
    nameEl: nameEl,
    imageAsset: image,
    thumbnailAsset: thumbnail,
    imagePath: imagePath,
    imageSize: size,
    pixelsPerUnit: pixelsPerUnit,
    isFigure: isFigure,
    fullScreenScenery: definition['fullScreenScenery'] == true,
    parts: List.unmodifiable(parts),
    joints: List.unmodifiable(joints),
    bounds: bounds,
  );
}

Size _imageSize(Map<String, dynamic> definition) {
  final size = Size(
    _number(definition['width']),
    _number(definition['height']),
  );
  if (size.isEmpty) {
    throw const FormatException('Image dimensions must be positive.');
  }
  return size;
}

double _number(Object? value) {
  if (value is! num || !value.isFinite) {
    throw const FormatException('Geometry values must be finite numbers.');
  }
  return value.toDouble();
}

Offset _point(Map<String, dynamic> point) =>
    Offset(_number(point['x']), _number(point['y']));

Size _size(Map<String, dynamic> point) =>
    Size(_number(point['x']), _number(point['y']));
