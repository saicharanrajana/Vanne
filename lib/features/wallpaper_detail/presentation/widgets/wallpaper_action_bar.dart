// Prefer material_ui over package:flutter widgets/material imports: the app
// runs on the material_ui widget tree.
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../../../../app/dependencies.dart';
import '../../../../core/downloads/download_service.dart';
import '../../../../core/services/url_launcher_service.dart';
import '../../../../shared/widgets/app_snack.dart';
import '../../application/wallpaper_detail_controller.dart';
import 'set_wallpaper_sheet.dart';

const double _setButtonTextSize = 20;
const double _actionSpacing = 4;
const int _primaryActionFlex = 3;
const int _totalActionFlex = _primaryActionFlex + 2;
const double _minimumActionHeight = 48;
const double _maximumActionHeight = 80;
const double _outerActionOpticalInsetFraction = 0.06;

/// The detail sheet's cohesive action group:
/// `[ ↓ ] [   Set   ] [ ↗ ]` — tonal squares flanking a filled primary action.
///
/// "Set" now follows: tap → wavy indicator while tmp file resolves →
/// then 4-option sheet (Home/Lock/Both/Crop and set via ATTACH_DATA).
final class WallpaperActionBar extends StatelessWidget {
  final WallpaperDetailController controller;
  final Future<void> Function()? onBeforeSetPopup;

  const WallpaperActionBar({
    super.key,
    required this.controller,
    this.onBeforeSetPopup,
  });

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final rawDownloadProgress = controller.download.value.progress;
        final double? downloadProgress =
            rawDownloadProgress != null && rawDownloadProgress.isFinite
            ? rawDownloadProgress.clamp(0.0, 1.0).toDouble()
            : null;
        final isBusy = controller.download.value.isBusy;
        // Watch prepare so the primary button shows resolving state.
        final isPreparing = controller.prepare.value.isResolving;

        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        return LayoutBuilder(
          builder: (context, constraints) {
            final sideWidth =
                (constraints.maxWidth - 2 * _actionSpacing) / _totalActionFlex;
            final height = sideWidth
                .clamp(_minimumActionHeight, _maximumActionHeight)
                .toDouble();
            final size = M3EButtonSize.custom(height: height);
            final innerRadius = M3ETheme.of(context).buttonGroupTheme
                .connectedInnerRadiusFor(size);
            // The D-shaped end segments have more visual weight toward their
            // flat edge; inset their contents slightly for optical centering.
            final opticalInset = sideWidth * _outerActionOpticalInsetFraction;
            final direction = Directionality.of(context) == TextDirection.ltr
                ? 1.0
                : -1.0;
            return M3EButtonGroup(
              type: M3EButtonGroupType.connected,
              shape: M3EButtonShape.round,
              size: size,
              spacing: _actionSpacing,
              style: M3EButtonStyle.tonal,
              overflowStrategy: const _WallpaperActionLayout(),
              // These are commands, not mutually exclusive selections. Keep the
              // controlled selection empty so repeated taps invoke the same action.
              selectedIndex: null,
              onSelectedIndexChanged: (index) {
                switch (index) {
                  case 0:
                    _download(context, controller);
                  case 1:
                    _prepareAndShowSheet(
                      context,
                      controller,
                      onBeforeSetPopup: onBeforeSetPopup,
                    );
                  case 2:
                    _openSource(context, controller);
                }
              },
              actions: [
                M3EButtonGroupAction(
                  tooltip: 'Download wallpaper',
                  semanticLabel: isBusy
                      ? 'Downloading wallpaper'
                      : 'Download wallpaper',
                  enabled: !isBusy,
                  icon: Transform.translate(
                    offset: Offset(opticalInset * direction, 0),
                    child: isBusy
                        ? ExcludeSemantics(
                            child: M3EProgressIndicator.circularWavy(
                              value: downloadProgress,
                              size: 30,
                            ),
                          )
                        : const Icon(
                            PhosphorIconsBold.cloudArrowDown,
                            size: 24,
                          ),
                  ),
                ),
                M3EButtonGroupAction(
                  semanticLabel: isPreparing
                      ? 'Preparing wallpaper'
                      : 'Set wallpaper',
                  enabled: !isPreparing,
                  decoration: M3EButtonDecoration.styleFrom(
                    // A tap immediately disables Set for preparation. Keep its
                    // corners stable instead of starting then reversing a morph.
                    pressedRadius: innerRadius,
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    // Preparation disables repeat taps but is not an
                    // unavailable action; retain the primary loading surface.
                    disabledBackgroundColor: scheme.primary,
                    disabledForegroundColor: scheme.onPrimary,
                  ),
                  // All three actions use the content/icon slot deliberately.
                  // A label makes the package remeasure on enabled changes and
                  // briefly replace our proportional layout with equal widths.
                  // The explicit semanticLabel still names this text action.
                  icon: isPreparing
                      ? ExcludeSemantics(
                          child: M3EProgressIndicator.circularWavy(
                            size: 28,
                            color: scheme.onPrimary,
                          ),
                        )
                      : Text(
                          'Set',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: _setButtonTextSize,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimary,
                          ),
                        ),
                ),
                M3EButtonGroupAction(
                  tooltip: 'Open on Wallhaven',
                  semanticLabel: 'Open on Wallhaven',
                  icon: Transform.translate(
                    offset: Offset(-opticalInset * direction, 0),
                    child: const Icon(PhosphorIconsBold.linkSimple, size: 24),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static Future<void> _prepareAndShowSheet(
    BuildContext context,
    WallpaperDetailController controller, {
    Future<void> Function()? onBeforeSetPopup,
  }) async {
    try {
      await controller.prepareForSet();
    } on DownloadException catch (e) {
      if (!context.mounted) return;
      AppSnack.show(context, e.message, type: AppSnackType.error);
      return;
    } catch (_) {
      if (!context.mounted) return;
      AppSnack.show(
        context,
        'Could not prepare the wallpaper file.',
        type: AppSnackType.error,
      );
      return;
    }
    final prepError = controller.prepare.peek().error;
    if (prepError != null) {
      if (!context.mounted) return;
      AppSnack.show(context, prepError, type: AppSnackType.error);
      return;
    }
    if (onBeforeSetPopup != null) {
      try {
        await onBeforeSetPopup();
      } catch (_) {}
    }
    if (!context.mounted) return;
    await showSetWallpaperPopup(context, controller: controller);
  }

  /// Runs the download and reports the terminal outcome. All
  /// failures are caught: anything escaping here would surface as an
  /// unhandled zone error instead of user feedback.
  static Future<void> _download(
    BuildContext context,
    WallpaperDetailController controller,
  ) async {
    try {
      await controller.saveDownload();
    } catch (_) {
      // saveDownload already maps known failures; this guards against
      // unexpected errors becoming unhandled zone exceptions.
      if (!context.mounted) return;
      AppSnack.show(
        context,
        'Download failed. Please try again.',
        type: AppSnackType.error,
      );
      return;
    }
    // The route may have been popped while the transfer was finishing; the
    // controller's signals are disposed with it, so read them only while the
    // screen is still mounted.
    if (!context.mounted) return;
    final state = controller.download.peek();
    if (state.done) {
      // Report the folder that actually received the file, not whatever is
      // selected now (the user may have changed it mid-transfer).
      AppSnack.show(
        context,
        'Saved to ${state.folderPath ?? controller.downloadFolderPath}',
        type: AppSnackType.success,
      );
    } else if (state.error != null) {
      AppSnack.show(context, state.error!, type: AppSnackType.error);
    }
  }

  static Future<void> _openSource(
    BuildContext context,
    WallpaperDetailController controller,
  ) async {
    final url = Uri.parse(controller.wallpaper.peek().url);
    final ok = await locator<UrlLauncherService>().openInApp(url);
    if (!ok && context.mounted) {
      AppSnack.show(context, 'No browser available.', type: AppSnackType.error);
    }
  }
}

// The built-in connected layout expands every segment equally. Constrain the
// actual button surfaces here instead of action.width, which the package's
// generated minimum-size decoration overrides.
final class _WallpaperActionLayout extends M3ENoOverflowStrategy {
  const _WallpaperActionLayout();

  @override
  String get id => 'wallpaper-actions';

  @override
  Widget buildLayout({
    required BuildContext context,
    required List<M3EButtonGroupAction> actions,
    required int visibleCount,
    required double spacing,
    required Axis direction,
    required M3EButtonStyle style,
    required M3EButtonSize size,
    required M3EButtonDecoration? decoration,
    required bool connected,
    required bool isRtl,
    required Widget Function(
      int index, {
      required bool isFirst,
      required bool isLast,
    })
    buildButton,
  }) {
    return Row(
      children: [
        Expanded(
          child: buildButton(0, isFirst: !isRtl, isLast: isRtl),
        ),
        SizedBox(width: spacing),
        Expanded(
          flex: _primaryActionFlex,
          child: buildButton(1, isFirst: false, isLast: false),
        ),
        SizedBox(width: spacing),
        Expanded(
          child: buildButton(2, isFirst: isRtl, isLast: !isRtl),
        ),
      ],
    );
  }
}
