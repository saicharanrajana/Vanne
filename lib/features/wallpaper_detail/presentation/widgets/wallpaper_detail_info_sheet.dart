import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_shapes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/extensions/gap_extensions.dart';
import '../../../../shared/widgets/favorite_toggle_button.dart';
import '../../../favorites/application/favorites_controller.dart';
import '../../application/wallpaper_detail_controller.dart';
import '../../application/wallpaper_metadata.dart';
import 'wallpaper_action_bar.dart';
import 'wallpaper_color_palette.dart';
import 'wallpaper_tags_section.dart';

const double wallpaperDetailMaxWidth = 560;

/// Header fact-chip height; all four facts share it.
const double _factChipHeight = 36;

/// Info sheet content. Shares the sheet's scroll view; actions stay fixed
/// in the footer. [contentKey] lets the screen cap the expanded height.
final class WallpaperDetailInfoSheet extends StatelessWidget {
  final WallpaperDetailController controller;
  final FavoritesController favorites;
  final ScrollController scrollController;
  final GlobalKey contentKey;
  final GlobalKey restingContentKey;
  final GlobalKey footerKey;

  /// Called as loaded content lays out. Needed because the notifier skips
  /// the first layout, so first real content would never be measured.
  final VoidCallback onContentLaidOut;
  final VoidCallback onExpand;
  final Future<void> Function() onBeforeSetPopup;
  final Future<void> Function() onAfterSetPopup;

  final ValueChanged<String>? onColorTap;
  final ValueChanged<String>? onTagTap;
  final bool showExpandedDetails;

  const WallpaperDetailInfoSheet({
    super.key,
    required this.controller,
    required this.favorites,
    required this.scrollController,
    required this.contentKey,
    required this.restingContentKey,
    required this.footerKey,
    required this.onContentLaidOut,
    required this.onBeforeSetPopup,
    required this.onAfterSetPopup,
    required this.onExpand,
    this.onColorTap,
    this.onTagTap,
    required this.showExpandedDetails,
  });

  @override
  Widget build(BuildContext context) {
    // Ancestor theme already carries the wallpaper scheme.
    final scheme = Theme.of(context).colorScheme;
    return SignalBuilder(
      builder: (context) {
        final wallpaper = controller.wallpaper.value;
        final isLoading =
            !wallpaper.hasDetails &&
            controller.details.value == null &&
            controller.detailsError.value == null;
        // Signal rebuild: chain into the screen's post-frame measure.
        onContentLaidOut();
        return LayoutBuilder(
          builder: (context, constraints) {
            return Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppShapes.extraLarge),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: CustomScrollView(
                      controller: scrollController,
                      slivers: [
                        SliverToBoxAdapter(
                          child: SizeChangedLayoutNotifier(
                            child: Padding(
                              key: contentKey,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    key: restingContentKey,
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.sm,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _SheetDragHandle(
                                          color: scheme.onSurfaceVariant
                                              .withValues(alpha: 0.4),
                                          onTap: onExpand,
                                        ),
                                        Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            ExcludeSemantics(
                                              excluding: isLoading,
                                              child: IgnorePointer(
                                                ignoring: isLoading,
                                                child: Opacity(
                                                  opacity: isLoading ? 0 : 1,
                                                  child: _DetailHeader(
                                                    key: const ValueKey(
                                                      'wallpaper-detail-header',
                                                    ),
                                                    wallpaper: wallpaper,
                                                    favorites: favorites,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (isLoading)
                                              const M3ELoadingIndicator(
                                                size: 40,
                                                semanticLabel:
                                                    'Loading wallpaper details',
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isLoading)
                                    ExcludeSemantics(
                                      excluding: !showExpandedDetails,
                                      child: IgnorePointer(
                                        ignoring: !showExpandedDetails,
                                        child: AnimatedOpacity(
                                          opacity: showExpandedDetails ? 1 : 0,
                                          duration: AppMotion.transition,
                                          curve: AppMotion.arrivalCurve,
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              top: AppSpacing.xs,
                                            ),
                                            child: Center(
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      maxWidth: 520,
                                                    ),
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    WallpaperColorPalette(
                                                      controller: controller,
                                                      onColorTap: onColorTap,
                                                    ),
                                                    AppSpacing.md.gap,
                                                    WallpaperTagsSection(
                                                      controller: controller,
                                                      onTagTap: onTagTap,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizeChangedLayoutNotifier(
                    child: Container(
                      key: footerKey,
                      color: scheme.surfaceContainerLow,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.xl,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: wallpaperDetailMaxWidth,
                            ),
                            child: WallpaperActionBar(
                              controller: controller,
                              onBeforeSetPopup: onBeforeSetPopup,
                              onAfterSetPopup: onAfterSetPopup,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Drag handle at the top of the sheet.
final class _SheetDragHandle extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;

  const _SheetDragHandle({required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Expand wallpaper details',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: double.infinity,
              height: 40,
              child: Transform.translate(
                offset: const Offset(0, AppSpacing.xs),
                child: Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _DetailHeader extends StatelessWidget {
  final Wallpaper wallpaper;
  final FavoritesController favorites;

  const _DetailHeader({
    super.key,
    required this.wallpaper,
    required this.favorites,
  });

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final size = WallpaperMetadata.fileSize(wallpaper.fileSizeBytes, locale);
    final uploadedAge = WallpaperMetadata.relativeUploadAge(
      wallpaper.createdAt,
    );
    final uploaderName = wallpaper.uploader?.username ?? '-';
    final resolutionText = wallpaper.resolution.isNotEmpty
        ? wallpaper.resolution
        : '-';

    return SignalBuilder(
      builder: (context) {
        // Circle + outline is the favourite's pressable language;
        // the tonal chips are static facts. The shapes must not match.
        final favorite = FavoriteToggleButton(
          selected: favorites.favoriteIds.value.contains(wallpaper.id),
          onPressed: () => favorites.toggle(wallpaper),
          size: M3EIconButtonSize.lg,
          visualSize: const Size.square(56),
          iconSize: 25,
          surface: FavoriteToggleSurface.subtle,
        );
        final resolutionChip = _FactChip(
          icon: PhosphorIconsBold.frameCorners,
          text: resolutionText,
          semanticLabel: wallpaper.resolution.isNotEmpty
              ? 'Resolution ${wallpaper.resolution}'
              : 'Resolution unknown',
        );
        final sizeChip = _FactChip(
          icon: PhosphorIconsBold.file,
          text: size ?? '-',
          semanticLabel: size != null ? 'File size $size' : 'File size unknown',
        );
        final uploaderChip = _FactChip(
          icon: PhosphorIconsBold.user,
          text: uploaderName,
          semanticLabel: 'by $uploaderName',
          textKey: const ValueKey('wallpaper-uploader'),
        );
        // Chip shows a shortened age; semantics keep the full label.
        final ageDisplay = uploadedAge
            ?.replaceAll(' minutes ago', ' min ago')
            .replaceAll(' minute ago', ' min ago');
        final ageChip = _FactChip(
          icon: PhosphorIconsBold.clock,
          text: ageDisplay ?? '-',
          semanticLabel: uploadedAge != null
              ? 'Uploaded $uploadedAge'
              : 'Upload date unknown',
          textKey: const ValueKey('wallpaper-upload-age'),
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            // Below this the grid cells truncate the facts; chips keep
            // natural widths and the favourite sits by the fact chips.
            if (constraints.maxWidth < 340) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [resolutionChip, sizeChip],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      favorite,
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(child: uploaderChip),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: ageChip),
                    ],
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(child: resolutionChip),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: sizeChip),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(child: uploaderChip),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: ageChip),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                // Fixed 64dp column: the grid keeps the width the
                // facts need; the button centres in its column.
                SizedBox(width: 64, child: Center(child: favorite)),
              ],
            );
          },
        );
      },
    );
  }
}

/// One static fact in the header grid: identical size/shape for all
/// four facts, tonal fill, bold-outline leading icon.
final class _FactChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final String semanticLabel;
  final Key? textKey;

  const _FactChip({
    required this.icon,
    required this.text,
    required this.semanticLabel,
    this.textKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: Container(
          height: _factChipHeight,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppShapes.medium),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: scheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  text,
                  key: textKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // 13sp: at bodyMedium the fixed grid cells truncate
                  // ordinary values ("3000x4000") on device.
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
