import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:signals/signals_flutter.dart';

import '../../../../shared/utils/hex_color.dart';
import '../../../../shared/widgets/smart_network_image.dart';
import '../../application/wallpaper_detail_controller.dart';

/// Edge-to-edge wallpaper surface. Shows listing data instantly when the
/// route carried an `initial`; deep-linked placeholders fall back to the
/// best available thumbnail until `/w/{id}` resolves. When the full-resolution
/// URL differs from that thumbnail, the thumbnail remains visible while it
/// loads.
final class WallpaperDetailImage extends StatelessWidget {
  final WallpaperDetailController controller;
  final String heroScope;

  const WallpaperDetailImage({
    super.key,
    required this.controller,
    required this.heroScope,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Decode the original at native screen resolution, NOT its full
    // sensor size: a 4K+ wallpaper decoded uncropped costs ~30 MB of RAM
    // and a couple of those evict every grid tile from the image cache
    // (mass placeholder reloads on back). Clamped to the device's physical
    // pixels it stays visually lossless on this screen.
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = (size.shortestSide * dpr).round().clamp(720, 2160);

    return SignalBuilder(
      builder: (context) {
        final wallpaper = controller.wallpaper.value;
        final fullResolutionUrl = wallpaper.path;
        final url = fullResolutionUrl.isNotEmpty
            ? fullResolutionUrl
            : (wallpaper.thumbnails.original ??
                  wallpaper.thumbnails.bestForGrid ??
                  '');
        final placeholderUrl = fullResolutionUrl.isNotEmpty
            ? (wallpaper.thumbnails.original ??
                  wallpaper.thumbnails.bestForGrid)
            : null;
        final imageFallbackColor = wallpaper.colors.isNotEmpty
            ? parseHexColor(wallpaper.colors.first)
            : null;

        return Hero(
          tag: 'wallpaper-$heroScope${wallpaper.id}',
          flightShuttleBuilder:
              (
                flightContext,
                animation,
                direction,
                fromHeroContext,
                toHeroContext,
              ) {
                final hero = direction == HeroFlightDirection.push
                    ? toHeroContext.widget as Hero
                    : fromHeroContext.widget as Hero;
                return Material(color: Colors.transparent, child: hero.child);
              },
          placeholderBuilder: (context, size, child) =>
              SizedBox.fromSize(size: size, child: child),
          child: ColoredBox(
            color: imageFallbackColor ?? theme.colorScheme.surfaceContainerHigh,
            child: url.isEmpty
                ? Center(
                    child: Icon(
                      PhosphorIconsFill.image,
                      size: 32,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                : SmartNetworkImage(
                    url,
                    fit: BoxFit.cover,
                    memCacheWidth: decodeWidth,
                    placeholderImageUrl: placeholderUrl,
                    placeholderColor: imageFallbackColor,
                  ),
          ),
        );
      },
    );
  }
}
