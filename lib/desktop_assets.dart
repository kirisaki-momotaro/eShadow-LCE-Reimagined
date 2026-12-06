import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

final AssetBundle desktopAssets = _DesktopAssets();

class _DesktopAssets extends CachingAssetBundle {
  // Flutter can retain the old asset-directory handle when a desktop build is replaced in place.
  String _installedPath(String key) {
    if (key.contains(r'\') ||
        key
            .split('/')
            .any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw ArgumentError.value(key, 'key', 'Expected a relative asset path');
    }
    final packedKey = Uri(path: Uri.encodeFull(key)).path;
    return '${File(Platform.resolvedExecutable).parent.path}/data/flutter_assets/$packedKey';
  }

  @override
  Future<ByteData> load(String key) async {
    try {
      return await rootBundle.load(key);
    } catch (_) {
      if (!Platform.isLinux && !Platform.isWindows) rethrow;
      return ByteData.sublistView(
        await File(_installedPath(key)).readAsBytes(),
      );
    }
  }

  @override
  Future<ui.ImmutableBuffer> loadBuffer(String key) async {
    try {
      return await rootBundle.loadBuffer(key);
    } catch (_) {
      if (!Platform.isLinux && !Platform.isWindows) rethrow;
      return ui.ImmutableBuffer.fromFilePath(_installedPath(key));
    }
  }
}
