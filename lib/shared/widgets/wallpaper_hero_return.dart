import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Geometry hooks for the shell overlays that can cover a grid tile.
///
/// These are measurement keys only; they do not add repaint boundaries.
final wallpaperReturnToolbarKey = GlobalKey(
  debugLabel: 'wallpaper-return-toolbar',
);
final wallpaperReturnFabKey = GlobalKey(debugLabel: 'wallpaper-return-fab');

/// Keeps a tapped Hero's source tile visible before its detail route is popped.
///
/// Each grid tile registers its own scroll adjustment under the Hero tag. The
/// detail route consumes that callback immediately before starting the reverse
/// Hero flight, so every grid using [WallpaperTile] gets the same behavior.
abstract final class WallpaperHeroReturn {
  static final Map<String, Future<void> Function()> _prepareByTag = {};

  static void register(String tag, BuildContext tileContext) {
    _prepareByTag[tag] = () => _scrollTileIntoView(tileContext);
  }

  static void forget(String tag) => _prepareByTag.remove(tag);

  static Future<void> prepare(String tag) async {
    final prepare = _prepareByTag.remove(tag);
    await prepare?.call();
  }

  static Future<void> _scrollTileIntoView(BuildContext context) async {
    if (!context.mounted) return;

    final tileObject = context.findRenderObject();
    if (tileObject is! RenderBox || !tileObject.hasSize) return;
    final viewportObject = RenderAbstractViewport.maybeOf(tileObject);
    if (viewportObject == null || viewportObject is! RenderBox) return;
    final viewport = viewportObject as RenderBox;
    if (!viewport.hasSize) return;
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasPixels) return;

    final tileRect = _globalRect(tileObject);
    final viewportRect = _globalRect(viewport);
    var safeTop = viewportRect.top;
    var safeBottom = viewportRect.bottom;

    for (final key in [wallpaperReturnToolbarKey, wallpaperReturnFabKey]) {
      final overlayObject = key.currentContext?.findRenderObject();
      if (overlayObject is! RenderBox || !overlayObject.hasSize) continue;
      final overlayRect = _globalRect(overlayObject);
      final overlapsHorizontally =
          tileRect.left < overlayRect.right &&
          tileRect.right > overlayRect.left;
      if (overlapsHorizontally && overlayRect.top < safeBottom) {
        safeBottom = math.min(safeBottom, overlayRect.top);
      }
    }

    var delta = 0.0;
    if (tileRect.top < safeTop) delta = tileRect.top - safeTop;
    if (tileRect.bottom > safeBottom) {
      delta = math.max(delta, tileRect.bottom - safeBottom);
    }
    if (delta.abs() < 1) return;

    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1) return;

    position.jumpTo(target);
    await WidgetsBinding.instance.endOfFrame;
  }

  static Rect _globalRect(RenderBox box) =>
      box.localToGlobal(Offset.zero) & box.size;
}
