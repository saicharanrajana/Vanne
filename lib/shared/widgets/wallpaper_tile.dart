import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_shapes.dart';
import '../../app/theme/app_spacing.dart';

import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import 'pressable_scale.dart';
import 'favorite_toggle_button.dart';
import 'wallpaper_hero_return.dart';
import 'smart_network_image.dart';
import '../utils/hex_color.dart';

/// A wallpaper card for staggered grids. Shows the uncropped original
/// thumbnail at its metadata aspect ratio, decoded at [memCacheWidth]
/// (cell size); the full-res image is for the detail screen.
final class WallpaperTile extends StatelessWidget {
  final Wallpaper wallpaper;

  /// Reactive favorite IDs; watched narrowly so only the heart rebuilds.
  final ReadonlySignal<Set<String>>? favoriteIds;

  final VoidCallback? onToggleFavorite;
  final VoidCallback? onOpen;

  /// Decode width in pixels (cell size), so tiles cost cell-sized RAM.
  final int? memCacheWidth;

  /// Namespace for the tile's Hero tag so two lists showing the same
  /// wallpaper never collide (e.g. `discover`, `favorites`).
  final String heroScope;

  const WallpaperTile({
    super.key,
    required this.wallpaper,
    this.favoriteIds,
    this.memCacheWidth,
    this.heroScope = '',
    this.onToggleFavorite,
    this.onOpen,
  });

  String get heroTag => 'wallpaper-$heroScope${wallpaper.id}';

  double get _aspectRatio {
    if (wallpaper.width <= 0 || wallpaper.height <= 0) return 9 / 16;
    return wallpaper.width / wallpaper.height;
  }

  /// Uncropped original-aspect thumbnail; the full-res path is for
  /// detail. Thumbnails always win over [Wallpaper.path]: favorites
  /// snapshots carry only a thumbnail URL, and decoding the full file
  /// in a grid cell wastes RAM and can render unrotated (EXIF) pixels.
  String get _imageUrl =>
      wallpaper.thumbnails.original ??
      wallpaper.thumbnails.large ??
      wallpaper.thumbnails.small ??
      (wallpaper.path.isNotEmpty ? wallpaper.path : '');

  Color? get _placeholderColor {
    if (wallpaper.colors.isEmpty) return null;
    return parseHexColor(wallpaper.colors.first);
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (tileContext) {
        final scheme = Theme.of(tileContext).colorScheme;

        final image = Hero(
          tag: heroTag,
          // Transparent flight: the default white Material would flash.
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
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppShapes.largeIncreased),
            child: AspectRatio(
              aspectRatio: _aspectRatio,
              child: SmartNetworkImage(
                _imageUrl,
                fit: BoxFit.cover,
                memCacheWidth: memCacheWidth,
                placeholderColor: _placeholderColor,
              ),
            ),
          ),
        );

        return Semantics(
          button: true,
          label: 'Wallpaper ${wallpaper.resolution}, open details',
          child: Stack(
            children: [
              // Spring press feedback; ripples are disabled app-wide.
              PressableScale(
                child: Material(
                  color: scheme.surfaceContainerHigh,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppShapes.largeIncreased,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  elevation: 0,
                  child: InkWell(
                    onTap: onOpen == null
                        ? null
                        : () {
                            WallpaperHeroReturn.register(heroTag, tileContext);
                            onOpen!();
                          },
                    child: image,
                  ),
                ),
              ),
              // Favorite button, bottom-right.
              PositionedDirectional(
                bottom: AppSpacing.sm,
                end: AppSpacing.sm,
                child: _FavoriteButton(
                  wallpaperId: wallpaper.id,
                  favoriteIds: favoriteIds,
                  onPressed: onToggleFavorite,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _FavoriteButton extends StatelessWidget {
  final String wallpaperId;
  final ReadonlySignal<Set<String>>? favoriteIds;
  final VoidCallback? onPressed;

  const _FavoriteButton({
    required this.wallpaperId,
    this.favoriteIds,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final favoriteIdSignal = favoriteIds;
    if (favoriteIdSignal == null) {
      return FavoriteToggleButton(selected: false, onPressed: onPressed);
    }
    return SignalBuilder(
      builder: (context) => FavoriteToggleButton(
        selected: favoriteIdSignal.value.contains(wallpaperId),
        onPressed: onPressed,
      ),
    );
  }
}
