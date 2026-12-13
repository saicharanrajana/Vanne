import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:flutter_blurhash/flutter_blurhash.dart';
// Prefer material_ui over package:flutter/material.dart: the app runs on the
// material_ui widget tree — flutter-material Theme.of lookups here would
// silently fall back to the default light theme.
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_motion.dart';
import '../utils/motion_preferences.dart';

/// Disk-cached network image with a fade-in. Shows a thumbnail, blurhash,
/// or solid color while loading. No fade when reduced motion is requested.
class SmartNetworkImage extends StatelessWidget {
  const SmartNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.memCacheWidth,
    this.blurHash,
    this.placeholderColor,
    this.placeholderImageUrl,
  });

  /// Test seam: tests inject a fake cache manager so the real cache
  /// store (and its cleanup timer) is never created. Null in production.
  @visibleForTesting
  static BaseCacheManager? debugCacheManager;

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Where the fitted image sits in the box; with [BoxFit.cover] this
  /// selects which part of an overflowing image is visible.
  final Alignment alignment;
  final int? memCacheWidth;
  final String? blurHash;
  final Color? placeholderColor;

  /// Lower-resolution image shown while [url] loads, reused from cache.
  final String? placeholderImageUrl;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      final scheme = Theme.of(context).colorScheme;
      return Container(
        width: width,
        height: height,
        color: placeholderColor ?? scheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          PhosphorIconsFill.image,
          size: 20,
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final fallback = placeholderColor ?? scheme.surfaceContainerHighest;
    // Reduced motion: snap straight to the image, no cross-fade.
    final reduceMotion = prefersReducedMotion(context);
    final thumbnailUrl = placeholderImageUrl;
    final hasThumbnail =
        thumbnailUrl != null && thumbnailUrl.isNotEmpty && thumbnailUrl != url;

    final image = CachedNetworkImage(
      imageUrl: url,
      width: width,
      height: height,
      fit: fit,
      cacheManager: debugCacheManager,
      alignment: alignment,
      // memCacheWidth keeps decode at cell size, for RAM.
      memCacheWidth: memCacheWidth,
      fadeInDuration: reduceMotion ? Duration.zero : AppMotion.transition,
      fadeInCurve: AppMotion.arrivalCurve,
      fadeOutDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 140),
      // Transparent placeholder: the thumbnail underneath shows through.
      placeholder: hasThumbnail
          ? (context, _) => const SizedBox.expand()
          : (context, _) => _BlurPlaceholder(
              blurHash: blurHash,
              fallbackColor: fallback,
              fit: fit,
            ),
      errorWidget: (context, _, _) => Container(
        color: fallback,
        alignment: Alignment.center,
        child: Icon(
          PhosphorIconsFill.image,
          size: 20,
          color: scheme.onSurfaceVariant,
        ),
      ),
      // The builder receives the raw provider: resize here, or
      // memCacheWidth is silently ignored and tiles decode full-size.
      imageBuilder: (context, provider) => Image(
        image: ResizeImage.resizeIfNeeded(memCacheWidth, null, provider),
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
        gaplessPlayback: true,
      ),
    );
    if (!hasThumbnail) return image;

    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: thumbnailUrl,
          width: width,
          height: height,
          fit: fit,
          cacheManager: debugCacheManager,
          alignment: alignment,
          memCacheWidth: memCacheWidth,
          fadeInDuration: reduceMotion ? Duration.zero : AppMotion.transition,
          fadeInCurve: AppMotion.arrivalCurve,
          fadeOutDuration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 140),
          placeholder: (context, _) => _BlurPlaceholder(
            blurHash: blurHash,
            fallbackColor: fallback,
            fit: fit,
          ),
          errorWidget: (_, _, _) => _BlurPlaceholder(
            blurHash: blurHash,
            fallbackColor: fallback,
            fit: fit,
          ),
        ),
        image,
      ],
    );
  }
}

class _BlurPlaceholder extends StatelessWidget {
  const _BlurPlaceholder({
    required this.blurHash,
    required this.fallbackColor,
    this.fit = BoxFit.cover,
  });

  final String? blurHash;
  final Color fallbackColor;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (blurHash != null && blurHash!.length >= 6) {
      try {
        return SizedBox.expand(
          child: BlurHash(hash: blurHash!, imageFit: fit, color: fallbackColor),
        );
      } catch (_) {
        // Malformed hash — fall through to solid color.
      }
    }
    return Container(color: fallbackColor);
  }
}
