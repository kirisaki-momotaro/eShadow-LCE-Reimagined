import 'package:material_ui/material_ui.dart';

import '../cutout/cutout_screen.dart';
import '../library/catalog.dart';
export 'created_library.dart' show loadCreatedItems;

Future<CatalogItem?> createLibraryItem(
  BuildContext context, {
  required bool isFigure,
}) => Navigator.of(context).push<CatalogItem>(
  MaterialPageRoute(builder: (_) => CutoutScreen(isFigure: isFigure)),
);
