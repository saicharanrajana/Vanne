import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';

/// Image cache control (memory + disk).
abstract final class ImageCacheService {
  const ImageCacheService._();

  static const _legacyCacheFolderName = 'cacheImageFolderName';

  /// Total disk bytes of current + legacy caches. Web: 0.
  static Future<int> getCachedSizeBytes() async {
    if (kIsWeb) return 0;
    try {
      final temporaryDirectory = await getTemporaryDirectory();
      var total = 0;
      final currentCacheDirectory = Directory(
        '${temporaryDirectory.path}/libCachedImageData',
      );
      if (await currentCacheDirectory.exists()) {
        await for (final entry in currentCacheDirectory.list(recursive: true)) {
          if (entry is File) {
            try {
              total += await entry.length();
            } catch (_) {}
          }
        }
      }
      // Include the legacy folder so its bytes are not hidden.
      final legacyCacheDirectory = Directory(
        '${temporaryDirectory.path}/$_legacyCacheFolderName',
      );
      if (await legacyCacheDirectory.exists()) {
        await for (final entry in legacyCacheDirectory.list(recursive: true)) {
          if (entry is File) {
            try {
              total += await entry.length();
            } catch (_) {}
          }
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  static Future<bool> clearCache() async {
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      await DefaultCacheManager().emptyCache();
      await clearLegacyCache();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearLegacyCache() async {
    if (kIsWeb) return;
    try {
      final temporaryDirectory = await getTemporaryDirectory();
      final legacyCacheDirectory = Directory(
        '${temporaryDirectory.path}/$_legacyCacheFolderName',
      );
      if (await legacyCacheDirectory.exists()) {
        await legacyCacheDirectory.delete(recursive: true);
      }
    } catch (_) {}
  }
}
