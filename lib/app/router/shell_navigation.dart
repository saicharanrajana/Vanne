// Use material_ui, not flutter/material: the app runs on the material_ui tree.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../theme/app_spacing.dart';
import '../../shared/utils/motion_preferences.dart';
import '../../shared/widgets/wallpaper_hero_return.dart';
import '../theme/app_motion.dart';

/// Side padding inside the selection pill; also fixes icon-only slot inset.
const double _pillPadding = 12;

const double _iconExtent = 24;

const double _labelGap = 8;

/// Measured width of [label] under [context]'s text scaler.
double _labelWidthOf(BuildContext context, String label, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

const double _filterFabDiameter = 64;
const M3EToolbarColorStyle _toolbarColorStyle = M3EToolbarColorStyle.standard;

/// Interior padding each side of the floating bar's pill.
const double _pillInnerPadding =
    M3EToolbarTokens.floatingContentPadding +
    M3EToolbarTokens.floatingContentPadding;

/// The four primary destinations, in tab-router order.
enum ShellDestination {
  discover('Discover', PhosphorIconsBold.compass, PhosphorIconsFill.compass),
  collections('Collections', PhosphorIconsBold.stack, PhosphorIconsFill.stack),
  favorites('Favorites', PhosphorIconsBold.heart, PhosphorIconsFill.heart),
  settings('Settings', PhosphorIconsBold.gear, PhosphorIconsFill.gear);

  const ShellDestination(this.label, this.icon, this.selectedIcon);

  final String label;

  /// Outlined glyph, shown while the destination is not selected.
  final IconData icon;

  /// Filled glyph, shown while the destination is selected.
  final IconData selectedIcon;
}

/// Primary navigation: a floating toolbar with one travelling selection pill.
final class ShellNavigationToolbar extends StatelessWidget {
  const ShellNavigationToolbar({
    required this.activeIndex,
    required this.onDestinationSelected,
    this.filterAction,
    super.key,
  });

  /// Width of one inactive destination's hit target.
  static const double destinationExtent = 48;

  static const double contentExtent = 48;

  /// Gap below the bar, on top of the system inset (counted once).
  static const double screenOffset = 4;

  /// Extra bar height when it has an adjacent FAB.
  static const double fabDrop = 8;

  static const double barExtent = contentExtent + 16;

  /// Permanent FAB slot width, so bar geometry does not change per tab.
  static const double fabSlotExtent =
      M3EToolbarTokens.fabBaseline + M3EToolbarTokens.toolbarToFabGap;

  /// End-of-list space needed to clear the floating bar.
  static const double scrollClearance = barExtent + fabDrop + screenOffset + 16;

  final int activeIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Active page's filter action, published after the toolbar first builds.
  final ValueListenable<VoidCallback?>? filterAction;

  @override
  Widget build(BuildContext context) {
    final listenable = filterAction;
    if (listenable == null) return _buildBar(context, null);
    return ValueListenableBuilder<VoidCallback?>(
      valueListenable: listenable,
      builder: (context, action, _) => _buildBar(context, action),
    );
  }

  Widget _buildBar(BuildContext context, VoidCallback? filterAction) {
    // Only Discover hosts the filter action, as the bar's FAB (not a destination).
    final showFilter =
        filterAction != null && activeIndex == ShellDestination.discover.index;

    return _ToolbarHorizontalCentering(
      filterVisible: showFilter,
      // Raw viewPadding inset: M3E zeroes its safe-area inset under the IME,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInsetOf(context)),
        child: M3EToolbar(
          key: wallpaperReturnToolbarKey,
          safeArea: false,
          screenOffset: screenOffset,
          alignment: Alignment.bottomCenter,
          colorStyle: _toolbarColorStyle,
          elevation: AppSpacing.md,
          expanded: true,
          semanticLabel: 'Main navigation',
          onFabPressed: showFilter ? filterAction : null,
          fabExpandIcon: const _SearchFabGlyph(),
          fabCollapseIcon: const _SearchFabGlyph(),
          fabExpandsToolbar: false,
          // Slot never moves; only its surface animates.
          floatingActionButton: KeyedSubtree(
            key: wallpaperReturnFabKey,
            child: _FilterFabSurface(
              key: const ValueKey('shell-filter-fab'),
              colorStyle: _toolbarColorStyle,
              onPressed: showFilter ? filterAction : null,
            ),
          ),
          actions: [
            M3EToolbarWidget(
              child: _DestinationBar(
                activeIndex: activeIndex,
                onDestinationSelected: onDestinationSelected,
                maxWidth: _rowBudget(context),
                colorStyle: _toolbarColorStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Dock-edge inset from the raw viewPadding, independent of the IME.
  static double bottomInsetOf(BuildContext context) {
    MediaQuery.viewPaddingOf(context); // rebuild if the inset changes
    return MediaQueryData.fromView(View.of(context)).viewPadding.bottom;
  }

  /// Width of pill + FAB at rest (Discover selected); Search sizes to this.
  static double groupWidthOf(BuildContext context) {
    final budget = _rowBudget(context);
    final maxSelected = math.max(
      destinationExtent,
      budget - destinationExtent * (ShellDestination.values.length - 1),
    );
    final discover = ShellDestination.discover;
    final selected =
        (_labelWidthOf(
                  context,
                  discover.label,
                  Theme.of(context).textTheme.labelLarge,
                ) +
                _iconExtent +
                _labelGap +
                _pillPadding * 2)
            .clamp(destinationExtent, maxSelected)
            .toDouble();
    final rowWidth =
        selected + destinationExtent * (ShellDestination.values.length - 1);
    final fabOverflow = (_filterFabDiameter - M3EToolbarTokens.fabBaseline) / 2;
    return rowWidth +
        _pillInnerPadding * 2 +
        M3EToolbarTokens.toolbarToFabGap +
        M3EToolbarTokens.fabBaseline +
        fabOverflow;
  }

  /// Widest the destination row may be without escaping the bar.
  static double _rowBudget(BuildContext context) =>
      MediaQuery.sizeOf(context).width -
      2 * (screenOffset + _pillInnerPadding) -
      fabSlotExtent;
}

/// Centers the visible pill/FAB group as the FAB fades in or out.
final class _ToolbarHorizontalCentering extends StatelessWidget {
  const _ToolbarHorizontalCentering({
    required this.filterVisible,
    required this.child,
  });

  final bool filterVisible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isRightToLeft = Directionality.of(context) == TextDirection.rtl;
    final reduceMotion = prefersReducedMotion(context);
    final halfSlot = ShellNavigationToolbar.fabSlotExtent / 2;
    // Compensate the reserved slot only while the FAB is hidden.
    final logicalOffset = filterVisible ? 0.0 : halfSlot;
    final width = MediaQuery.sizeOf(context).width;

    return AnimatedSlide(
      offset: Offset((isRightToLeft ? -1 : 1) * logicalOffset / width, 0),
      duration: reduceMotion ? Duration.zero : AppMotion.tabSelectionFade,
      curve: AppMotion.tabTransitionCurve,
      child: child,
    );
  }
}

/// Search glyph for the FAB; carries the tooltip and semantic name.
final class _SearchFabGlyph extends StatelessWidget {
  const _SearchFabGlyph();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Search',
      excludeFromSemantics: true,
      child: Semantics(
        key: const ValueKey('search-trigger-discover'),
        container: true,
        button: true,
        label: 'Search',
        child: const Hero(
          tag: 'search-bar-hero',
          child: Icon(PhosphorIconsBold.magnifyingGlass, size: 24),
        ),
      ),
    );
  }
}

/// FAB slot surface. Slot is permanent; this fades it in/out.
/// While hidden it has no hits, semantics, or paint.
final class _FilterFabSurface extends StatelessWidget {
  const _FilterFabSurface({
    required this.colorStyle,
    required this.onPressed,
    super.key,
  });

  final M3EToolbarColorStyle colorStyle;

  /// The filter action, or null while the active destination has none.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final shown = onPressed != null;
    final reduceMotion = prefersReducedMotion(context);
    final duration = reduceMotion ? Duration.zero : AppMotion.tabSelectionFade;

    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: duration,
          curve: AppMotion.tabTransitionCurve,
          child: AnimatedScale(
            scale: shown ? 1 : 0.72,
            duration: duration,
            curve: AppMotion.tabTransitionCurve,
            child: Transform.scale(
              scale: _filterFabDiameter / M3EToolbarTokens.fabBaseline,
              child: ClipOval(
                child: M3EFab(
                  icon: const _SearchFabGlyph(),
                  cornerRadius: M3EToolbarTokens.fabBaseline / 2,
                  color: colorStyle == M3EToolbarColorStyle.vibrant
                      ? M3EFabColor.tertiary
                      : M3EFabColor.secondary,
                  elevation: AppSpacing.md,
                  onPressed: onPressed,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Destinations with one shared indicator, driven by one controller.
final class _DestinationBar extends StatefulWidget {
  const _DestinationBar({
    required this.activeIndex,
    required this.onDestinationSelected,
    required this.maxWidth,
    required this.colorStyle,
  });

  final M3EToolbarColorStyle colorStyle;
  final int activeIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Widest the destination row may become, already reduced by any trailing
  /// action the toolbar hosts.
  final double maxWidth;

  @override
  State<_DestinationBar> createState() => _DestinationBarState();
}

final class _DestinationBarState extends State<_DestinationBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.tabTransition,
    value: 1,
  );

  late int _fromIndex = widget.activeIndex;
  late int _toIndex = widget.activeIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_DestinationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.activeIndex;
    if (next == _toIndex) return;

    final reduceMotion = prefersReducedMotion(context);
    if (reduceMotion) {
      setState(() {
        _fromIndex = next;
        _toIndex = next;
      });
      _controller.value = 1;
      return;
    }

    setState(() {
      // Retarget from the currently dominant destination; never rewind.
      _fromIndex = _controller.isAnimating && _controller.value < 0.5
          ? _fromIndex
          : _toIndex;
      _toIndex = next;
    });
    if (_fromIndex == _toIndex) {
      _controller.value = 1;
      return;
    }
    _controller.forward(from: 0);
  }

  /// Selection amount for [index]: 1 when selected, 0 otherwise.
  double _activation(int index, double progress) {
    if (_fromIndex == _toIndex) return index == _toIndex ? 1 : 0;
    if (index == _toIndex) return progress;
    if (index == _fromIndex) return 1 - progress;
    return 0;
  }

  double _labelWidth(BuildContext context, String label, TextStyle? style) =>
      _labelWidthOf(context, label, style);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.labelLarge;
    final reduceMotion = prefersReducedMotion(context);
    const destinations = ShellDestination.values;

    // Standard and vibrant toolbars pair selection colors inversely.
    final vibrant = widget.colorStyle == M3EToolbarColorStyle.vibrant;
    final pillColor = vibrant
        ? scheme.surfaceContainer
        : scheme.secondaryContainer;
    final idleColor = vibrant
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final selectedColor = vibrant
        ? scheme.onSurface
        : scheme.onSecondaryContainer;

    final budget = widget.maxWidth;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: budget),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth;
          final maxSelected = math.max(
            ShellNavigationToolbar.destinationExtent,
            available -
                ShellNavigationToolbar.destinationExtent *
                    (destinations.length - 1),
          );
          final selectedExtents = [
            for (final destination in destinations)
              (_labelWidth(context, destination.label, textStyle) +
                      _iconExtent +
                      _labelGap +
                      _pillPadding * 2)
                  .clamp(ShellNavigationToolbar.destinationExtent, maxSelected),
          ];
          // Icon-only slot (tooltip/semantics name it) if the label cannot fit.
          final labelFits = [
            for (final destination in destinations)
              _labelWidth(context, destination.label, textStyle) +
                      _iconExtent +
                      _labelGap +
                      _pillPadding * 2 <=
                  maxSelected,
          ];

          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final progress = reduceMotion
                  ? 1.0
                  : AppMotion.tabTransitionCurve.transform(_controller.value);
              final activations = [
                for (var index = 0; index < destinations.length; index++)
                  _activation(index, progress),
              ];
              final widths = [
                for (var index = 0; index < destinations.length; index++)
                  lerpDouble(
                    ShellNavigationToolbar.destinationExtent,
                    selectedExtents[index],
                    activations[index],
                  )!,
              ];
              final starts = <double>[];
              var cursor = 0.0;
              for (final width in widths) {
                starts.add(cursor);
                cursor += width;
              }
              final total = cursor;
              final isRightToLeft =
                  Directionality.of(context) == TextDirection.rtl;

              // Pill uses the same interpolation as slots, so it never drifts.
              final pillStart = starts[_toIndex];
              final pillExtent = widths[_toIndex];

              double leadingEdge(double start, double width) =>
                  isRightToLeft ? total - (start + width) : start;

              return SizedBox(
                key: const ValueKey('shell-navigation-row'),
                width: total,
                height: ShellNavigationToolbar.contentExtent,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: leadingEdge(pillStart, pillExtent),
                      top: 0,
                      width: pillExtent,
                      height: ShellNavigationToolbar.contentExtent,
                      child: DecoratedBox(
                        key: const ValueKey('nav-selection-pill'),
                        decoration: BoxDecoration(
                          color: pillColor,
                          borderRadius: BorderRadius.circular(
                            ShellNavigationToolbar.contentExtent / 2,
                          ),
                        ),
                      ),
                    ),
                    for (var index = 0; index < destinations.length; index++)
                      Positioned(
                        left: leadingEdge(starts[index], widths[index]),
                        top: 0,
                        width: widths[index],
                        height: ShellNavigationToolbar.contentExtent,
                        child: _DestinationSlot(
                          key: ValueKey('nav-${destinations[index].name}'),
                          index: index,
                          destination: destinations[index],
                          selected: activations[index] >= 0.5,
                          activation: activations[index],
                          showLabel: labelFits[index],
                          idleColor: idleColor,
                          selectedColor: selectedColor,
                          textStyle: textStyle,
                          onTap: () => widget.onDestinationSelected(index),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

final class _DestinationSlot extends StatelessWidget {
  const _DestinationSlot({
    required this.index,
    required this.destination,
    required this.selected,
    required this.activation,
    this.showLabel = true,
    required this.idleColor,
    required this.selectedColor,
    required this.textStyle,
    required this.onTap,
    super.key,
  });

  final int index;
  final ShellDestination destination;

  /// Whether the slot paints its filled glyph.
  final bool selected;

  /// How far the slot is towards being the selected one (0…1).
  final double activation;

  /// Whether this slot's label fits inside its selected extent.
  final bool showLabel;

  final Color idleColor;
  final Color selectedColor;
  final TextStyle? textStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Label fades in only at the end, when its slot fully fits it.
    final labelOpacity = showLabel
        ? ((activation - 0.9) / 0.1).clamp(0.0, 1.0)
        : 0.0;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: destination.label,
      onTap: onTap,
      // Slot announces the name once; children are decoration.
      excludeSemantics: true,
      child: Tooltip(
        message: destination.label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          excludeFromSemantics: true,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: _pillPadding,
            ),
            child: Row(
              children: [
                Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: _iconExtent,
                  color: Color.lerp(idleColor, selectedColor, activation),
                ),
                if (labelOpacity > 0) ...[
                  const SizedBox(width: _labelGap),
                  Flexible(
                    child: Opacity(
                      opacity: labelOpacity,
                      child: Text(
                        destination.label,
                        key: ValueKey('nav-selected-label-$index'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: textStyle?.copyWith(color: selectedColor),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Page-view pan between destinations. Only the leaving/entering pair moves;
/// visited destinations stay built (offstage) to keep their state.
final class ShellTabTransition extends StatefulWidget {
  const ShellTabTransition({
    required this.activeIndex,
    required this.children,
    super.key,
  });

  final int activeIndex;

  /// One child per destination, in tab-router order.
  final List<Widget> children;

  @override
  State<ShellTabTransition> createState() => _ShellTabTransitionState();
}

final class _ShellTabTransitionState extends State<ShellTabTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.tabTransition,
    value: 1,
  );

  late int _fromIndex = widget.activeIndex;
  late int _toIndex = widget.activeIndex;

  /// Destinations visited at least once; they stay built.
  late final Set<int> _visited = {widget.activeIndex};

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_handleAnimationStatus);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _fromIndex == _toIndex) return;
    setState(() => _fromIndex = _toIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ShellTabTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.activeIndex;
    if (next == _toIndex) return;
    _visited.add(next);

    // Continue from whichever page dominates the viewport.
    final fromIndex = _controller.value < 0.5 ? _fromIndex : _toIndex;
    final reduceMotion = prefersReducedMotion(context);

    if (reduceMotion || fromIndex == next) {
      setState(() {
        _fromIndex = next;
        _toIndex = next;
      });
      _controller.value = 1;
      return;
    }

    setState(() {
      _fromIndex = fromIndex;
      _toIndex = next;
    });
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = prefersReducedMotion(context);
    final width = MediaQuery.sizeOf(context).width;
    final direction = Directionality.of(context) == TextDirection.rtl
        ? -1.0
        : 1.0;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final travelling = !reduceMotion && _fromIndex != _toIndex;
        final progress = travelling
            ? AppMotion.tabTransitionCurve.transform(_controller.value)
            : 1.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            for (var index = 0; index < widget.children.length; index++)
              _destination(
                index: index,
                progress: progress,
                entering: index == _toIndex,
                leaving: travelling && index == _fromIndex,
                width: width,
                direction: direction,
              ),
          ],
        );
      },
    );
  }

  Widget _destination({
    required int index,
    required double progress,
    required bool entering,
    required bool leaving,
    required double width,
    required double direction,
  }) {
    // Wrapper shape never changes, so transitions never remount a page.
    final child = _visited.contains(index)
        ? widget.children[index]
        : const SizedBox.shrink();

    final horizontalOffset = entering
        ? direction * width * (1 - progress)
        : (leaving ? -direction * width * progress : 0.0);

    return Offstage(
      offstage: !entering && !leaving,
      child: TickerMode(
        enabled: entering || leaving,
        // Leaving page stays visible but takes no taps, focus, or semantics.
        child: ExcludeSemantics(
          excluding: !entering,
          child: ExcludeFocus(
            excluding: !entering,
            child: IgnorePointer(
              ignoring: !entering,
              child: Transform.translate(
                offset: Offset(horizontalOffset, 0),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
