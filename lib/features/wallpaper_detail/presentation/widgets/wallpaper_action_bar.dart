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

const double _actionSpacing = 8;
const double _minimumActionHeight = 56;
const double _regularActionHeight = 64;

/// The detail sheet's action dock: rounded-square secondary actions flank the
/// independent filled "Set wallpaper" action.
///
/// "Set" now follows: tap → wavy indicator while tmp file resolves →
/// then 4-option sheet (Home/Lock/Both/Crop and set via ATTACH_DATA).
final class WallpaperActionBar extends StatelessWidget {
  final WallpaperDetailController controller;
  final Future<void> Function()? onBeforeSetPopup;
  final Future<void> Function()? onAfterSetPopup;

  const WallpaperActionBar({
    super.key,
    required this.controller,
    this.onBeforeSetPopup,
    this.onAfterSetPopup,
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
            final height = constraints.maxWidth < 300
                ? _minimumActionHeight
                : _regularActionHeight;
            final size = M3EButtonSize.custom(height: height);
            final narrow = constraints.maxWidth < 300;
            final sideDecoration = M3EIconButtonDecoration(
              backgroundColor: WidgetStatePropertyAll(
                scheme.secondaryContainer,
              ),
              foregroundColor: WidgetStatePropertyAll(
                scheme.onSecondaryContainer,
              ),
            );
            return Row(
              children: [
                SizedBox(
                  width: height,
                  height: height,
                  child: M3EIconButton(
                    onPressed: isBusy
                        ? null
                        : () => _download(context, controller),
                    tooltip: 'Download wallpaper',
                    semanticLabel: isBusy
                        ? 'Downloading wallpaper'
                        : 'Download wallpaper',
                    variant: M3EIconButtonVariant.tonal,
                    size: M3EIconButtonSize.md,
                    shape: M3EIconButtonShapeVariant.square,
                    visualSize: Size.square(height),
                    decoration: sideDecoration,
                    icon: isBusy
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
                const SizedBox(width: _actionSpacing),
                Expanded(
                  child: SizedBox(
                    height: height,
                    child: M3EButton(
                      onPressed: isPreparing
                          ? null
                          : () => _prepareAndShowSheet(
                              context,
                              controller,
                              onBeforeSetPopup: onBeforeSetPopup,
                              onAfterSetPopup: onAfterSetPopup,
                            ),
                      enabled: !isPreparing,
                      semanticLabel: isPreparing
                          ? 'Preparing wallpaper'
                          : 'Set wallpaper',
                      style: M3EButtonStyle.filled,
                      size: size,
                      shape: M3EButtonShape.round,
                      decoration: M3EButtonDecoration.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        disabledBackgroundColor: scheme.primary,
                        disabledForegroundColor: scheme.onPrimary,
                        padding: EdgeInsets.symmetric(
                          horizontal: narrow ? 8 : 16,
                        ),
                        // Keep the resting pill radius through the pressed
                        // state and into preparation's disabled state.
                        pressedRadius: height / 2,
                      ),
                      child: isPreparing
                          ? ExcludeSemantics(
                              child: M3EProgressIndicator.circularWavy(
                                size: 28,
                                color: scheme.onPrimary,
                              ),
                            )
                          : Text(
                              'Set wallpaper',
                              maxLines: 1,
                              softWrap: false,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontSize: narrow ? 16 : 18,
                                fontWeight: FontWeight.w600,
                                color: scheme.onPrimary,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: _actionSpacing),
                SizedBox(
                  width: height,
                  height: height,
                  child: M3EIconButton(
                    onPressed: () => _openSource(context, controller),
                    tooltip: 'Open on Wallhaven',
                    semanticLabel: 'Open on Wallhaven',
                    variant: M3EIconButtonVariant.tonal,
                    size: M3EIconButtonSize.md,
                    shape: M3EIconButtonShapeVariant.square,
                    visualSize: Size.square(height),
                    decoration: sideDecoration,
                    icon: const Icon(PhosphorIconsBold.linkSimple, size: 24),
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
    Future<void> Function()? onAfterSetPopup,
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
    try {
      await showSetWallpaperPopup(context, controller: controller);
    } finally {
      if (context.mounted && onAfterSetPopup != null) {
        await onAfterSetPopup();
      }
    }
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
