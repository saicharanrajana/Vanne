// Prefer material_ui over package:flutter widgets/material imports: the app
// runs on the material_ui widget tree.
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// Container behind controls that float above wallpaper imagery.
const Color _overlayScrim = Color(0x80000000);

/// Glyph colour for controls that float above wallpaper imagery.
///
/// Fully opaque: only the container is translucent, never the icon.
const Color _overlayGlyph = Color(0xFFFFFFFF);

/// Pressed/hovered/focused state layer painted over [_overlayScrim].
const Color _overlayStateLayer = Color(0x1FFFFFFF);

/// Styling for a control floating above a wallpaper: translucent dark
/// scrim with an opaque white glyph, legible on dark and bright photos.
final M3EIconButtonDecoration imageOverlayIconButtonDecoration =
    M3EIconButtonDecoration(
      backgroundColor: const WidgetStatePropertyAll<Color?>(_overlayScrim),
      foregroundColor: const WidgetStatePropertyAll<Color?>(_overlayGlyph),
      overlayColor: WidgetStateProperty.resolveWith<Color?>(
        (states) =>
            states.contains(WidgetState.pressed) ||
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)
            ? _overlayStateLayer
            : null,
      ),
    );
