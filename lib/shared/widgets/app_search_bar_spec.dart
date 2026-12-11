import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// Shared geometry for both search bars, so they stay optically identical.
/// Both screens build through [buildBar]; only glyph and page padding differ.
abstract final class AppSearchBarSpec {
  /// Glyph size inside the leading slot.
  static const double leadingIconSize = 20;

  /// Bar horizontal padding, restated so both bars pass the same value.
  static const double barPadding = 8;

  /// Padding applied to both bars.
  static const WidgetStateProperty<EdgeInsetsDirectional> padding =
      WidgetStatePropertyAll(
        EdgeInsetsDirectional.symmetric(horizontal: barPadding),
      );

  /// Resting expand inset, kept at 0 so the idle bar is not wider.
  static const double restingExpandPadding = 0;

  /// Leading action as a plain icon button, so both bars share offset
  /// and the same 48dp target.
  static Widget leading({
    required Widget icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) => M3EIconButton(
    variant: M3EIconButtonVariant.standard,
    icon: icon,
    tooltip: tooltip,
    semanticLabel: tooltip,
    onPressed: onPressed,
  );

  /// Builds the shared search bar. Glyph, labels and callbacks are
  /// call-site specific; geometry is fixed here.
  static Widget buildBar({
    required String hintText,
    required IconData glyph,
    required String tooltip,
    required VoidCallback onLeadingPressed,
    bool readOnly = false,
    VoidCallback? onTap,
    TextEditingController? controller,
    FocusNode? focusNode,
    ValueChanged<String>? onSubmitted,
    WidgetStateProperty<Color?>? backgroundColor,
    BoxConstraints? constraints,
  }) => M3ESearchBar(
    controller: controller,
    focusNode: focusNode,
    constraints: constraints,
    backgroundColor: backgroundColor,
    hintText: hintText,
    expandRestPadding: restingExpandPadding,
    padding: padding,
    readOnly: readOnly,
    onTap: onTap,
    textInputAction: readOnly ? null : TextInputAction.search,
    onSubmitted: onSubmitted,
    leading: leading(
      icon: Icon(glyph, size: leadingIconSize),
      tooltip: tooltip,
      onPressed: onLeadingPressed,
    ),
  );
}
