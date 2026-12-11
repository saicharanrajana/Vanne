import 'package:auto_route/auto_route.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../../../../app/dependencies.dart';
import '../../../../app/router/app_route.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/services/wallpaper_applier.dart';
import '../../../../features/settings/application/settings_controller.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../application/wallpaper_detail_controller.dart';
import '../wallpaper_theme.dart';

/// Opens the Set dialog on the root navigator, re-derived in the
/// wallpaper theme. Caller should prepare the file first.
Future<void> showSetWallpaperPopup(
  BuildContext context, {
  required WallpaperDetailController controller,
}) {
  return context.router.root.push<void>(
    SetWallpaperDialogRoute(controller: controller),
  );
}

/// Rebuilds the wallpaper theme when the palette changes, cross-fading.
final class SetWallpaperTheme extends StatefulWidget {
  final WallpaperDetailController controller;
  final Widget child;

  const SetWallpaperTheme({
    required this.controller,
    required this.child,
    super.key,
  });

  @override
  State<SetWallpaperTheme> createState() => _SetWallpaperThemeState();
}

final class _SetWallpaperThemeState extends State<SetWallpaperTheme> {
  ColorScheme? _cachedScheme;
  Object? _schemeKey;

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final brightness = baseTheme.brightness;

    return SignalBuilder(
      builder: (context) {
        final wallpaper = widget.controller.wallpaper.value;
        final settings = locator.isRegistered<SettingsController>()
            ? locator<SettingsController>()
            : null;
        final pitchBlack =
            (settings?.pitchBlack.value ?? false) &&
            brightness == Brightness.dark;
        final key = Object.hash(
          wallpaper.id,
          brightness,
          wallpaper.colors,
          pitchBlack,
        );
        if (key != _schemeKey || _cachedScheme == null) {
          _cachedScheme = wallpaperScheme(
            wallpaper,
            brightness,
            baseTheme.colorScheme,
            pitchBlack,
          );
          _schemeKey = key;
        }
        final theme = wallpaperThemeData(_cachedScheme!, baseTheme);
        return AnimatedTheme(
          data: theme,
          duration: AppMotion.transition,
          curve: AppMotion.arrivalCurve,
          child: Theme(data: theme, child: widget.child),
        );
      },
    );
  }
}

final class SetWallpaperDialog extends StatefulWidget {
  final WallpaperDetailController controller;

  const SetWallpaperDialog({required this.controller, super.key});

  @override
  State<SetWallpaperDialog> createState() => _SetWallpaperDialogState();
}

final class _SetWallpaperDialogState extends State<SetWallpaperDialog> {
  Future<void> _apply(ApplyTarget target) async {
    M3EHaptics.trigger(M3EHapticFeedback.light);
    await widget.controller.applyAsWallpaper(target);
    final state = widget.controller.apply.peek();
    if (!mounted) return;
    if (state.succeeded) {
      AppToast.show(switch (target) {
        ApplyTarget.home => 'Wallpaper set for your home screen',
        ApplyTarget.lock => 'Wallpaper set for your lock screen',
        ApplyTarget.both => 'Wallpaper set for home and lock screens',
      });
      context.router.root.pop();
    }
    // On failure the error shows inline; dialog stays open.
  }

  Future<void> _setWith() async {
    M3EHaptics.trigger(M3EHapticFeedback.light);
    await widget.controller.setWithSystemPicker();
    final state = widget.controller.apply.peek();
    if (!mounted) return;
    if (state.succeeded) {
      AppToast.show('Opened system wallpaper picker');
      context.router.root.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final state = widget.controller.apply.value;
        final busy = state.isBusy;

        // Only the applying row shows the wavy indicator.
        final busyTarget = state.target;
        final busyPicker = state.isSystemPicker;
        bool isRowBusy(int index) {
          if (!busy) return false;
          return switch (index) {
            0 => busyTarget == ApplyTarget.home,
            1 => busyTarget == ApplyTarget.lock,
            2 => busyTarget == ApplyTarget.both,
            3 => busyPicker,
            _ => false,
          };
        }

        return M3EDialog(
          // Invisible icon keeps the centred-title header layout.
          icon: const SizedBox.shrink(),
          title: 'Set wallpaper',
          // Restore bottom padding below the last button.
          contentPadding: const EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: 24,
          ),
          content: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ChoiceButton(
                  icon: PhosphorIconsBold.house,
                  label: 'Home Screen',
                  enabled: !busy,
                  busy: isRowBusy(0),
                  onTap: () => _apply(ApplyTarget.home),
                ),
                const SizedBox(height: AppSpacing.md),
                _ChoiceButton(
                  icon: PhosphorIconsBold.lock,
                  label: 'Lock Screen',
                  enabled: !busy,
                  busy: isRowBusy(1),
                  onTap: () => _apply(ApplyTarget.lock),
                ),
                const SizedBox(height: AppSpacing.md),
                _ChoiceButton(
                  icon: PhosphorIconsBold.copy,
                  label: 'Home & Lock Screen',
                  enabled: !busy,
                  busy: isRowBusy(2),
                  onTap: () => _apply(ApplyTarget.both),
                ),
                const SizedBox(height: AppSpacing.md),
                _ChoiceButton(
                  icon: PhosphorIconsBold.crop,
                  label: 'Crop and set',
                  enabled: !busy,
                  busy: isRowBusy(3),
                  onTap: _setWith,
                ),
                if (state.error != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    state.error!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Destination button; while applying, its content is the wavy indicator.
final class _ChoiceButton extends StatelessWidget {
  /// Row height.
  static const double height = 58;

  /// Busy loader size (fixed, not derived from [height]).
  static const double loaderDiameter = 32;

  final IconData icon;
  final String label;
  final bool enabled;
  final bool busy;
  final VoidCallback onTap;

  const _ChoiceButton({
    required this.icon,
    required this.label,
    required this.enabled,
    this.busy = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return M3EButton.tonal(
      size: M3EButtonSize.custom(height: height),
      decoration: M3EButtonDecoration(
        backgroundColor: WidgetStatePropertyAll(scheme.primary),
      ),
      // Button carries the name while busy (label is replaced).
      semanticLabel: busy ? '$label in progress' : null,
      onPressed: enabled ? onTap : null,
      child: busy
          ? Center(
              child: ExcludeSemantics(
                // Indeterminate: no false progress announcement.
                child: M3EProgressIndicator.circularWavy(
                  size: loaderDiameter,
                  color: scheme.onPrimary,
                ),
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: scheme.onPrimary),
                const SizedBox(width: AppSpacing.md),
                // Flex so the longest label cannot overflow.
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
