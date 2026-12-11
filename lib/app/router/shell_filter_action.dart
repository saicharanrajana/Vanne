import 'package:material_ui/material_ui.dart';

/// Lets the toolbar run the active page's filter action, published while mounted.
final class ShellFilterAction
    extends InheritedNotifier<ValueNotifier<VoidCallback?>> {
  const ShellFilterAction({
    required this.binding,
    required super.child,
    super.key,
  }) : super(notifier: binding);

  /// The published action, or null while no page offers one.
  final ValueNotifier<VoidCallback?> binding;

  /// Nearest shell binding, without subscribing (callers only write to it).
  static ValueNotifier<VoidCallback?>? maybeBindingOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellFilterAction>()?.binding;

  @override
  bool updateShouldNotify(ShellFilterAction oldWidget) =>
      binding != oldWidget.binding;
}
