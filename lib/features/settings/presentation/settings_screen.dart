import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'cache_tile.dart';
import '../../../app/dependencies.dart';
import '../../../app/router/tab_scroll_coordinator.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/downloads/download_destination.dart';
import '../../../core/downloads/download_destination_controller.dart';
import '../../../shared/widgets/app_snack.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/bottom_padding.dart';
import '../application/settings_controller.dart';
import '../../../core/storage/settings_store.dart';

/// Persists a setting; on failure the toggle snaps back and a snack explains.
Future<void> _persistSetting(
  BuildContext context,
  Future<bool> Function() write,
) async {
  bool saved;
  try {
    saved = await write();
  } catch (_) {
    saved = false;
  }
  if (saved || !context.mounted) return;
  AppSnack.show(
    context,
    'Couldn’t save settings. Try again.',
    type: AppSnackType.error,
  );
}

/// Settings screen. Toggles persist via [SettingsController].
final class SettingsScreen extends StatelessWidget {
  final VoidCallback onOpenApiKey;
  final VoidCallback onOpenBlockedTags;

  const SettingsScreen({
    super.key,
    required this.onOpenApiKey,
    required this.onOpenBlockedTags,
  });

  @override
  Widget build(BuildContext context) {
    final settings = locator<SettingsController>();
    final theme = Theme.of(context);

    final headerSliver = SliverAppBar(
      floating: true,
      snap: true,
      pinned: false,
      automaticallyImplyLeading: false,
      backgroundColor: theme.scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 0,
      collapsedHeight: 0,
      expandedHeight: 80,
      flexibleSpace: FlexibleSpaceBar(
        background: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Text('Settings', style: theme.textTheme.displaySmall),
            ),
          ),
        ),
      ),
    );

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: locator<TabScrollCoordinator>().settings,
        slivers: [
          headerSliver,
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              BottomPadding.of(context, minimum: 24) + AppSpacing.lg,
            ),
            sliver: SliverList.list(
              children: [
                _Section(
                  title: 'Appearance',
                  children: [
                    SignalBuilder(
                      builder: (context) => _SwitchTile(
                        icon: PhosphorIconsFill.palette,
                        title: 'Dynamic colors',
                        subtitle: 'Use wallpaper colors',
                        value: settings.dynamicColor.value,
                        onChanged: (value) => _persistSetting(
                          context,
                          () => settings.setDynamicColor(value),
                        ),
                      ),
                    ),
                    SignalBuilder(
                      builder: (context) => _SwitchTile(
                        icon: PhosphorIconsFill.moonStars,
                        title: 'Pure Black',
                        subtitle: 'True black in dark mode.',
                        value: settings.pitchBlack.value,
                        onChanged: (value) => _persistSetting(
                          context,
                          () => settings.setPitchBlack(value),
                        ),
                      ),
                    ),
                    _ThemeModeSelector(settings: settings),
                  ],
                ),
                const _SectionDivider(),
                _Section(
                  title: 'Content',
                  children: [
                    SignalBuilder(
                      builder: (context) {
                        final hasKey = settings.hasApiKey.value;
                        return _SwitchTile(
                          icon: PhosphorIconsFill.shield,
                          title: 'Show NSFW wallpapers',
                          subtitle: hasKey
                              ? '18+ content, purity-filtered'
                              : 'API key required',
                          value: hasKey && settings.nsfwEnabled.value,
                          onChanged: hasKey
                              ? (value) => _persistSetting(
                                  context,
                                  () => settings.setNsfwEnabled(value),
                                )
                              : null,
                          onTapOverride: hasKey ? null : onOpenApiKey,
                        );
                      },
                    ),
                    SignalBuilder(
                      builder: (context) {
                        final tags = settings.blockedTags.value;
                        final subtitle = tags.isEmpty
                            ? 'Hide wallpapers by tag'
                            : tags.join(', ');
                        return _ActionTile(
                          icon: PhosphorIconsFill.prohibit,
                          title: 'Blocked tags',
                          subtitle: subtitle,
                          onTap: onOpenBlockedTags,
                        );
                      },
                    ),
                    SignalBuilder(
                      builder: (context) => _ActionTile(
                        icon: PhosphorIconsFill.key,
                        title: 'API key',
                        subtitle: settings.hasApiKey.value
                            ? 'Connected'
                            : 'Key needed',
                        onTap: onOpenApiKey,
                      ),
                    ),
                    SignalBuilder(
                      builder: (context) => _SwitchTile(
                        icon: PhosphorIconsFill.funnel,
                        title: 'Remember filters',
                        subtitle: 'Restore your filters after relaunch.',
                        value: settings.rememberFilters.value,
                        onChanged: (value) => _persistSetting(
                          context,
                          () => settings.setRememberFilters(value),
                        ),
                      ),
                    ),
                  ],
                ),
                const _SectionDivider(),
                _Section(
                  title: 'Storage',
                  children: [const _DownloadsTile(), const CacheTile()],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              letterSpacing: 0,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: ColoredBox(
            color: theme.colorScheme.surfaceContainerLow,
            child: M3ETheme(
              data: M3ETheme.of(context).copyWith(
                listTheme: M3ETheme.of(context).listTheme.copyWith(
                  item: M3ETheme.of(context).listTheme.item.copyWith(
                    style: M3EListStyle.segmented,
                    containerColor: theme.colorScheme.surfaceContainerLow,
                  ),
                ),
              ),
              child: Column(
                children: [
                  for (var index = 0; index < children.length; index++) ...[
                    children[index],
                    if (index != children.length - 1)
                      ColoredBox(
                        color: theme.scaffoldBackgroundColor,
                        child: const SizedBox(
                          height: 2,
                          width: double.infinity,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Space between settings groups.
final class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 28);
  }
}

final class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onTapOverride;

  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.onTapOverride,
  });

  @override
  Widget build(BuildContext context) {
    return M3EListItem(
      headline: title,
      supportingText: subtitle,
      variant: M3ECardVariant.filled,
      leading: _ColorfulLeadingIcon(
        icon: icon,
        colorIndex: _iconColorIndex(title),
      ),
      trailing: M3ESwitch(
        value: value,
        semanticLabel: title,
        onChanged: onChanged == null
            ? null
            : (value) {
                M3EHaptics.trigger(M3EHapticFeedback.light);
                onChanged!.call(value);
              },
      ),
      onTap:
          onTapOverride ??
          (onChanged != null
              ? () {
                  M3EHaptics.trigger(M3EHapticFeedback.light);
                  onChanged!(!value);
                }
              : null),
    );
  }
}

/// Theme mode row.
final class _ThemeModeSelector extends StatelessWidget {
  final SettingsController settings;

  const _ThemeModeSelector({required this.settings});

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final mode = settings.themeMode.value;
        final scheme = Theme.of(context).colorScheme;
        return Column(
          children: [
            M3EListItem(
              headline: 'Theme mode',
              variant: M3ECardVariant.filled,
              leading: _ColorfulLeadingIcon(
                icon: PhosphorIconsFill.sun,
                colorIndex: _iconColorIndex('Theme mode'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final stack =
                      bounds.maxWidth <
                      MediaQuery.textScalerOf(context).scale(195);
                  return Flex(
                    direction: stack ? Axis.vertical : Axis.horizontal,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      for (final option in AppThemeMode.values)
                        Builder(
                          builder: (context) {
                            final selected = option == mode;
                            final end = const Radius.circular(28);
                            final shape = RoundedRectangleBorder(
                              borderRadius: selected || stack
                                  ? BorderRadius.circular(28)
                                  : BorderRadiusDirectional.horizontal(
                                      start: option == AppThemeMode.system
                                          ? end
                                          : const Radius.circular(6),
                                      end: option == AppThemeMode.dark
                                          ? end
                                          : const Radius.circular(6),
                                    ),
                            );
                            final segment = Semantics(
                              selected: selected,
                              button: true,
                              inMutuallyExclusiveGroup: true,
                              child: Material(
                                color: selected
                                    ? scheme.primary
                                    : scheme.surfaceContainerHighest,
                                shape: shape,
                                child: InkWell(
                                  customBorder: shape,
                                  onTap: () {
                                    if (selected) return;
                                    M3EHaptics.selection();
                                    _persistSetting(
                                      context,
                                      () => settings.setThemeMode(option),
                                    );
                                  },
                                  child: Container(
                                    alignment: Alignment.center,
                                    constraints: const BoxConstraints(
                                      minHeight: 48,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 3,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (selected) ...[
                                          Icon(
                                            PhosphorIconsBold.check,
                                            size: 16,
                                            color: scheme.onPrimary,
                                          ),
                                          const SizedBox(width: 3),
                                        ],
                                        Flexible(
                                          child: Text(
                                            _themeModeLabel(option),
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge
                                                ?.copyWith(
                                                  color: selected
                                                      ? scheme.onPrimary
                                                      : scheme.onSurface,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                            return stack ? segment : Expanded(child: segment);
                          },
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

String _themeModeLabel(AppThemeMode mode) => switch (mode) {
  AppThemeMode.system => 'System',
  AppThemeMode.light => 'Light',
  AppThemeMode.dark => 'Dark',
};

final class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return M3EListItem(
      headline: title,
      supportingText: subtitle,
      variant: M3ECardVariant.filled,
      leading: _ColorfulLeadingIcon(
        icon: icon,
        colorIndex: _iconColorIndex(title),
      ),
      trailing: const Icon(PhosphorIconsBold.caretRight),
      onTap: onTap,
    );
  }
}

/// Downloads destination row; tap opens the system folder picker
/// directly. A chosen folder also gets a reset button back to default.
final class _DownloadsTile extends StatelessWidget {
  const _DownloadsTile();

  @override
  Widget build(BuildContext context) {
    final controller = locator<DownloadDestinationController>();
    return SignalBuilder(
      builder: (context) {
        final destination = controller.destination.value;
        final lost = controller.access.value == DestinationAccess.lost;
        final picking = controller.picking.value;
        final isChosen = destination is ChosenDownloadDestination;
        return _FolderTile(
          icon: PhosphorIconsFill.downloadSimple,
          title: 'Downloads',
          folderPath: destination.folderPath,
          isError: lost,
          busy: picking,
          onTap: picking ? null : () => _chooseFolder(context, controller),
          onReset: isChosen && !picking
              ? () async {
                  await controller.resetToDefault();
                  if (!context.mounted) return;
                  AppToast.show(
                    'Saving downloads to '
                    '${controller.destination.peek().folderPath}',
                  );
                }
              : null,
        );
      },
    );
  }
}

/// Row showing the folder path, or an access warning. [onReset], when
/// set, is the trailing button that returns to the default folder.
final class _FolderTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String folderPath;
  final bool isError;
  final bool busy;
  final VoidCallback? onTap;
  final VoidCallback? onReset;

  const _FolderTile({
    required this.icon,
    required this.title,
    required this.folderPath,
    required this.isError,
    required this.busy,
    required this.onTap,
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return M3EListItem(
      headline: title,
      supportingText: isError
          ? 'Folder access was lost. Choose it again or use the default.'
          : folderPath,
      variant: M3ECardVariant.filled,
      leading: _ColorfulLeadingIcon(
        icon: icon,
        colorIndex: _iconColorIndex(title),
      ),
      trailing: busy
          ? M3ELoadingIndicator(
              size: 24,
              color: scheme.primary,
              semanticLabel: 'Opening folder picker',
            )
          : onReset == null
          ? const Icon(PhosphorIconsBold.caretRight)
          : IconButton(
              tooltip: 'Use default folder',
              onPressed: onReset,
              icon: const Icon(PhosphorIconsBold.arrowCounterClockwise),
            ),
      onTap: onTap,
    );
  }
}

Future<void> _chooseFolder(
  BuildContext context,
  DownloadDestinationController controller,
) async {
  final outcome = await controller.chooseParent();
  if (!context.mounted) return;
  switch (outcome) {
    case DestinationPickOutcome.picked:
      AppToast.show(
        'Saving downloads to ${controller.destination.peek().folderPath}',
      );
    case DestinationPickOutcome.canceled:
    case DestinationPickOutcome.busy:
      break;
    case DestinationPickOutcome.failed:
      AppSnack.show(
        context,
        controller.error.peek() ?? 'Could not open the folder picker.',
        type: AppSnackType.error,
      );
  }
}

int _iconColorIndex(String title) => switch (title) {
  'Dynamic colors' || 'Theme mode' || 'API key' => 0,
  'Pure Black' || 'Blocked tags' || 'Downloads' => 1,
  _ => 2,
};

/// Tonal circular badge behind a settings icon.
final class _ColorfulLeadingIcon extends StatelessWidget {
  final IconData icon;
  final int colorIndex;

  const _ColorfulLeadingIcon({required this.icon, required this.colorIndex});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (colorIndex % 3) {
      0 => (scheme.primaryContainer, scheme.onPrimaryContainer),
      1 => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      _ => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
    };
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(icon, color: foreground, size: 20),
    );
  }
}
