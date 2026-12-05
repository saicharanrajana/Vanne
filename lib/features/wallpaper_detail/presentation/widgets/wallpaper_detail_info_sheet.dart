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

/// Draggable info sheet. The compact header and expanded details share the
/// supplied scroll view; actions remain fixed in the dock footer.
///
/// The outer [DraggableScrollableSheet] in the screen owns the sheet height;
/// this widget provides the wallpaper-derived surface, drag handle, and
/// scrollable content using the sheet's [scrollController] so drag and
/// scroll are unified (native iOS/Android physics).
///
/// Loaded scroll content is keyed by [contentKey] so the screen can cap the
/// expanded sheet to its real height.
final class WallpaperDetailInfoSheet extends StatelessWidget {
  final WallpaperDetailController controller;
  final FavoritesController favorites;
  final ScrollController scrollController;
  final GlobalKey contentKey;
  final GlobalKey restingContentKey;
  final GlobalKey footerKey;

  /// Called whenever loaded content is about to lay out.
  ///
  /// [SizeChangedLayoutNotifier] deliberately skips the *first* layout, and
  /// the outer screen does not rebuild when only this subtree swaps from the
  /// loading indicator to loaded content — e.g. when `/w/{id}` resolves after
  /// the route opened. Without this hook that first real content is never
  /// measured and the expanded sheet stays at its 80 % ceiling.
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
    // The ancestor AnimatedTheme already carries the wallpaper-derived
    // scheme — no local re-derivation needed; scheme changes cross-fade.
    final scheme = Theme.of(context).colorScheme;
    return SignalBuilder(
      builder: (context) {
        final wallpaper = controller.wallpaper.value;
        final isLoading =
            !wallpaper.hasDetails &&
            controller.details.value == null &&
            controller.detailsError.value == null;
        // Chain into the screen's debounced post-frame measure: this rebuild
        // is triggered by a signal, not by the screen's own build.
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
                                      bottom: AppSpacing.md,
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

/// Rounded drag affordance at the top of the info sheet.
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

    return SignalBuilder(
      builder: (context) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _SummaryFact(
                          icon: PhosphorIconsBold.frameCorners,
                          value: wallpaper.resolution.isNotEmpty
                              ? wallpaper.resolution
                              : '-',
                        ),
                        _SummaryFact(
                          icon: PhosphorIconsBold.file,
                          value: size ?? '-',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FavoriteToggleButton(
                  selected: favorites.favoriteIds.value.contains(wallpaper.id),
                  onPressed: () => favorites.toggle(wallpaper),
                  size: M3EIconButtonSize.sm,
                  visualSize: const Size.square(40),
                  iconSize: 22,
                  surface: FavoriteToggleSurface.subtle,
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final uploader = Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'by '),
                        TextSpan(
                          text: wallpaper.uploader?.username ?? '-',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.tertiary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    key: const ValueKey('wallpaper-uploader'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  );
                  if (uploadedAge == null) return uploader;

                  final uploadLabel = 'Uploaded $uploadedAge';
                  final uploadAge = Semantics(
                    label: uploadLabel,
                    child: ExcludeSemantics(
                      child: Text(
                        uploadLabel,
                        key: const ValueKey('wallpaper-upload-age'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                  if (constraints.maxWidth < 240) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        uploader,
                        const SizedBox(height: AppSpacing.xs),
                        uploadAge,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: uploader),
                      const SizedBox(width: AppSpacing.sm),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.55,
                        ),
                        child: uploadAge,
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

final class _SummaryFact extends StatelessWidget {
  final IconData icon;
  final String value;
  const _SummaryFact({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: scheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          fit: FlexFit.loose,
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
