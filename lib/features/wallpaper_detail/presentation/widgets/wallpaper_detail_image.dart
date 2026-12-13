import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:signals/signals_flutter.dart';

import '../../../../shared/utils/hex_color.dart';
import '../../../../shared/widgets/smart_network_image.dart';
import '../../application/wallpaper_detail_controller.dart';

/// Full-bleed wallpaper. Falls back to the best thumbnail until the
/// full-resolution image loads.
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
    // Decode at screen size, not sensor size: a full 4K decode evicts
    // grid tiles from the image cache.
    final size = MediaQuery.sizeOf(context);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = (size.shortestSide * devicePixelRatio).round().clamp(
      720,
      2160,
    );

    return SignalBuilder(
      builder: (context) {
        final wallpaper = controller.wallpaper.value;
        // Focal point selects which part of the cover crop is shown.
        final focal = controller.cropFocal.value;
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
                : Semantics(
                    label:
                        'Wallpaper image. Drag to reframe the crop; '
                        'double-tap to center it.',
                    child: SmartNetworkImage(
                      url,
                      fit: BoxFit.cover,
                      alignment: Alignment(
                        focal.dx * 2 - 1,
                        focal.dy * 2 - 1,
                      ),
                      memCacheWidth: decodeWidth,
                      placeholderImageUrl: placeholderUrl,
                      placeholderColor: imageFallbackColor,
                    ),
                  ),
          ),
        );
      },
    );
  }
}
