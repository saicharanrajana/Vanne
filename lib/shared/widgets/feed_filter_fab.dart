import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Floating trigger for the sort & filter sheet.
final class FeedFilterFab extends StatelessWidget {
  const FeedFilterFab({required this.onPressed, this.triggerKey, super.key});

  /// Side of the regular (56dp) FAB.
  static const double extent = 56;

  /// Extra scroll-end padding a list needs so its last row can rest clear of
  /// the FAB instead of sliding underneath it.
  static const double scrollClearance = extent + 32;

  final VoidCallback onPressed;

  /// Key for the button itself, used by journeys and semantics.
  final Key? triggerKey;

  @override
  Widget build(BuildContext context) {
    // Return the button itself so Scaffold knows its bounds for placement.
    return M3EFab(
      key: triggerKey,
      icon: const Icon(PhosphorIconsBold.slidersHorizontal, size: 24),
      size: M3EFabSize.regular,
      color: M3EFabColor.secondary,
      tooltip: 'Filters',
      onPressed: () {
        M3EHaptics.trigger(M3EHapticFeedback.light);
        onPressed();
      },
    );
  }
}
