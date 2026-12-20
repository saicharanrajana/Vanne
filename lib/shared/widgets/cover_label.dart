import 'package:material_ui/material_ui.dart';

/// Opaque tint keeps the label readable independently of the image crop.
ColorScheme coverLabelScheme(BuildContext context, Color? seed) {
  final base = Theme.of(context).colorScheme;
  if (seed == null) return base;
  return ColorScheme.fromSeed(seedColor: seed, brightness: base.brightness);
}

const coverFade = IgnorePointer(
  child: DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Color(0x8F000000), Color(0x38000000), Colors.transparent],
        stops: [0, .28, .58],
      ),
    ),
  ),
);

final class CoverLabel extends StatelessWidget {
  final String label;
  final ColorScheme scheme;
  const CoverLabel(this.label, {super.key, required this.scheme});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(11),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontSize: 13,
        height: 1.15,
        fontWeight: FontWeight.w600,
        color: scheme.onSecondaryContainer,
      ),
    ),
  );
}
