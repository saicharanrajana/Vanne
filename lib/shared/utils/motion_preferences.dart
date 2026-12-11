import 'package:flutter/widgets.dart';

/// Whether to reduce motion. Either platform flag means animate instantly,
/// so animated widgets check here instead of reading only one flag.
bool prefersReducedMotion(BuildContext context) {
  final data = MediaQuery.maybeOf(context);
  return (data?.reduceMotion ?? false) || (data?.disableAnimations ?? false);
}
