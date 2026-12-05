import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../../../app/dependencies.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_shapes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../favorites/application/favorites_controller.dart';

import '../application/wallpaper_detail_controller.dart';
import 'wallpaper_theme.dart';
import 'widgets/wallpaper_detail_image.dart';
import 'widgets/wallpaper_detail_info_sheet.dart';

/// Wallpaper detail: a full-bleed hero image that extends under the status
/// bar, with the rounded info panel floating ON TOP of it near the bottom.
///
/// Layout is a [Stack]:
/// * background → the wallpaper itself (cover, edge-to-edge),
/// * top        → back control over the image,
/// * bottom     → an inset, rounded information dock.
final class WallpaperDetailScreen extends StatefulWidget {
  final WallpaperDetailController controller;
  final VoidCallback onBack;

  /// Hero-tag namespace matching the originating list, so two lists
  /// showing the same wallpaper never produce duplicate tags.
  final String heroScope;
  final ValueChanged<String>? onColorTap;
  final ValueChanged<String>? onTagTap;

  const WallpaperDetailScreen({
    super.key,
    required this.controller,
    required this.onBack,
    this.heroScope = '',
    this.onColorTap,
    this.onTagTap,
  });

  @override
  State<WallpaperDetailScreen> createState() => _WallpaperDetailScreenState();
}

/// Fallback anchor before natural content and footer have completed layout.
const double _initialRestExtent = 0.3;

/// Upper bound for the expanded sheet, leaving the wallpaper visible.
const double _sheetCeilingExtent = 0.8;

/// Absorbs sub-pixel rounding so capping to the content never clips the
/// last row.
const double _sheetRoundSlackPx = 1;

/// Tolerance, in pixels, for treating the sheet as resting on a snap anchor.
const double _sheetAnchorTolerancePx = 1;

final class _WallpaperDetailScreenState extends State<WallpaperDetailScreen> {
  /// Memoized wallpaper-derived scheme; scheme generation is too
  /// expensive to re-run on every signal tick.
  ColorScheme? _cachedScheme;
  Object? _schemeKey;

  final _sheetController = DraggableScrollableController();

  /// These render boxes measure natural scroll content, the resting details,
  /// and the laid-out footer.
  final _sheetContentKey = GlobalKey();
  final _restingContentKey = GlobalKey();
  final _footerKey = GlobalKey();
  final _backButtonHitTestKey = GlobalKey();
  final _dockHitTestKey = GlobalKey();
  double _sheetAvailableHeight = 0;
  double? _measuredContentHeight;
  double? _measuredRestingContentHeight;
  double? _measuredFooterHeight;
  double _restExtent = _initialRestExtent;
  double _previousRestExtent = _initialRestExtent;
  bool _measureScheduled = false;
  bool _sheetStateSyncScheduled = false;
  bool _immersivePreview = false;
  int? _previewPointer;
  Offset? _previewPointerOrigin;
  Timer? _previewHoldTimer;

  /// Expanded anchor the sheet was last built with, so a content-driven cap
  /// change can re-anchor a sheet left behind at the old one.
  double? _lastExpandedExtent;
  bool _reanchorScheduled = false;
  bool _showExpandedDetails = false;

  void _handleSheetChanged() {
    if (!_sheetController.isAttached || _sheetStateSyncScheduled) return;
    _sheetStateSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sheetStateSyncScheduled = false;
      if (!mounted || !_sheetController.isAttached) return;
      final size = _sheetController.size;
      final expanded = size > _restExtent + 0.01;
      if (expanded != _showExpandedDetails) {
        setState(() => _showExpandedDetails = expanded);
      }
    });
  }

  void _setImmersivePreview(bool enabled) {
    if (_immersivePreview == enabled || !mounted) return;
    setState(() => _immersivePreview = enabled);
  }

  void _handlePreviewPointerDown(PointerDownEvent event) {
    if (_previewPointer != null ||
        _containsGlobalPoint(_backButtonHitTestKey, event.position) ||
        _containsGlobalPoint(_dockHitTestKey, event.position)) {
      return;
    }
    _previewPointer = event.pointer;
    _previewPointerOrigin = event.position;
    _previewHoldTimer?.cancel();
    _previewHoldTimer = Timer(const Duration(milliseconds: 500), () {
      _setImmersivePreview(true);
    });
  }

  bool _containsGlobalPoint(GlobalKey key, Offset point) {
    final renderObject = key.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;
    final origin = renderObject.localToGlobal(Offset.zero);
    return (origin & renderObject.size).contains(point);
  }

  void _handlePreviewPointerMove(PointerMoveEvent event) {
    if (event.pointer != _previewPointer || _previewPointerOrigin == null) {
      return;
    }
    if ((event.position - _previewPointerOrigin!).distance > 18) {
      _previewHoldTimer?.cancel();
      _previewPointer = null;
      _previewPointerOrigin = null;
      _setImmersivePreview(false);
    }
  }

  void _handlePreviewPointerEnd(PointerEvent event) {
    if (event.pointer != _previewPointer) return;
    _previewHoldTimer?.cancel();
    _previewPointer = null;
    _previewPointerOrigin = null;
    _setImmersivePreview(false);
  }

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_handleSheetChanged);
    widget.controller.loadDetails();
  }

  @override
  void dispose() {
    _previewHoldTimer?.cancel();
    _sheetController.removeListener(_handleSheetChanged);
    _sheetController.dispose();
    super.dispose();
  }

  /// Reads the sheet content's laid-out height after the current frame.
  ///
  /// The content is measured implicitly: vertical space is unbounded inside
  /// the sheet's scroll view, so its height does not depend on the sheet
  /// height and measuring cannot feed back into the layout that triggered it.
  void _scheduleContentMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      double? measure(GlobalKey key) {
        final object = key.currentContext?.findRenderObject();
        return object is RenderBox && object.hasSize
            ? object.size.height
            : null;
      }

      final content = measure(_sheetContentKey);
      final restingContent = measure(_restingContentKey);
      final footer = measure(_footerKey);
      final restHeight = restingContent == null || footer == null
          ? null
          : restingContent + footer;
      final newRest = restHeight == null || _sheetAvailableHeight <= 0
          ? _restExtent
          : (restHeight / _sheetAvailableHeight).clamp(
              0.05,
              _sheetCeilingExtent,
            );
      final changed =
          (content != null &&
              (_measuredContentHeight == null ||
                  (content - _measuredContentHeight!).abs() >= 0.5)) ||
          (restingContent != null &&
              (_measuredRestingContentHeight == null ||
                  (restingContent - _measuredRestingContentHeight!).abs() >=
                      0.5)) ||
          (footer != null &&
              (_measuredFooterHeight == null ||
                  (footer - _measuredFooterHeight!).abs() >= 0.5)) ||
          (newRest - _restExtent).abs() >= 0.0005;
      if (!changed) return;
      setState(() {
        if (content != null) _measuredContentHeight = content;
        if (restingContent != null) {
          _measuredRestingContentHeight = restingContent;
        }
        if (footer != null) _measuredFooterHeight = footer;
        if ((newRest - _restExtent).abs() >= 0.0005) {
          _previousRestExtent = _restExtent;
          _restExtent = newRest;
        }
      });
      _handleSheetChanged();
      _scheduleSheetReanchor();
    });
  }

  /// Expanded anchor: the content's own height, capped by the ceiling.
  ///
  /// Never below the measured resting anchor.
  double _expandedExtent() {
    final content = _measuredContentHeight;
    final footer = _measuredFooterHeight;
    if (content == null || footer == null || _sheetAvailableHeight <= 0) {
      return _sheetCeilingExtent;
    }
    final fitted =
        (content + footer + _sheetRoundSlackPx) / _sheetAvailableHeight;
    return fitted.clamp(_restExtent, _sheetCeilingExtent);
  }

  /// Re-anchors the sheet after a content-driven cap change.
  ///
  /// A sheet parked at the old cap would otherwise rest *between* snap anchors
  /// once the cap moves. `DraggableScrollableSheet` starts its snap without
  /// beginning a new scroll activity, which leaves the scrollable's pointer
  /// hold undisposed; the next tap inside the sheet then trips Flutter's
  /// `ScrollableState._handleDragCancel` assertion (`_hold == null`). Following
  /// the cap keeps the sheet on one of its two anchors.
  void _scheduleSheetReanchor() {
    if (_reanchorScheduled) return;
    _reanchorScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reanchorScheduled = false;
      if (!mounted || !_sheetController.isAttached) return;
      final expanded = _expandedExtent();
      final tolerance = _sheetAvailableHeight > 0
          ? _sheetAnchorTolerancePx / _sheetAvailableHeight
          : 0.001;
      final size = _sheetController.size;
      final onAnchor =
          (size - _restExtent).abs() <= tolerance ||
          (size - expanded).abs() <= tolerance;
      if ((size - _previousRestExtent).abs() <= tolerance) {
        _sheetController.jumpTo(_restExtent);
      } else if (!onAnchor) {
        _sheetController.jumpTo(expanded);
      }
      _previousRestExtent = _restExtent;
    });
  }

  Future<void> _expandSheet() async {
    if (!_sheetController.isAttached) return;
    await _sheetController.animateTo(
      _expandedExtent(),
      duration: AppMotion.transition,
      curve: AppMotion.arrivalCurve,
    );
  }

  Future<void> _hideForSetPopup() async {
    _setImmersivePreview(true);
    await Future<void>.delayed(AppMotion.transition);
  }

  Future<void> _showAfterSetPopup() {
    _setImmersivePreview(false);
    return Future<void>.value();
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final brightness = baseTheme.brightness;
    final favorites = locator<FavoritesController>();

    // Re-anchor after layout-dependent changes (rotation, text scale) that do
    // not resize the content itself.
    _scheduleContentMeasure();

    // Wallpaper-derived theme — every descendant that uses Theme.of will
    // automatically get wallpaper colors. This makes the screen robust:
    // any future widget added under this Theme without explicit colors
    // will still be wallpaper-tinted without per-widget plumbing.
    //
    // AnimatedTheme cross-fades the whole scheme (colors, scaffold
    // background) when it changes — e.g. a deep-linked wallpaper whose
    // palette only arrives once /w/{id} resolves — instead of snapping.
    return SignalBuilder(
      builder: (context) {
        final wallpaper = widget.controller.wallpaper.value;
        // isRegistered (not a bare get): the detail screen must render
        // even in hosts that never registered Settings (e.g. focused
        // widget tests).
        // Infosheet background must stay wallpaper-derived — collapsing to the
        // true-black ladder (pitch-black) was erasing the palette from the
        // draggable card. The screen-level scaffold is behind the full-bleed
        // hero anyway, so the wallpaper scheme is intentionally kept
        // non-pitch-black.
        const pitchBlack = false;
        final key = Object.hash(wallpaper.id, brightness, wallpaper.colors);
        if (key != _schemeKey || _cachedScheme == null) {
          _cachedScheme = wallpaperScheme(
            wallpaper,
            brightness,
            baseTheme.colorScheme,
            pitchBlack,
          );
          _schemeKey = key;
        }
        final scheme = _cachedScheme!;
        final wallpaperTheme = wallpaperThemeData(scheme, baseTheme);
        return AnimatedTheme(
          data: wallpaperTheme,
          duration: AppMotion.transition,
          curve: AppMotion.arrivalCurve,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _handlePreviewPointerDown,
            onPointerMove: _handlePreviewPointerMove,
            onPointerUp: _handlePreviewPointerEnd,
            onPointerCancel: _handlePreviewPointerEnd,
            child: Scaffold(
              backgroundColor: wallpaperTheme.colorScheme.surface,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  // Full-bleed wallpaper behind every other layer.
                  Positioned.fill(
                    child: WallpaperDetailImage(
                      controller: widget.controller,
                      heroScope: widget.heroScope,
                    ),
                  ),
                  // Top controls — explicitly positioned at top, not relying on
                  // Stack's default non-positioned layout which can center.
                  Positioned(
                    top: 0,
                    left: 4,
                    right: 4,
                    child: IgnorePointer(
                      ignoring: _immersivePreview,
                      child: AnimatedOpacity(
                        opacity: _immersivePreview ? 0 : 1,
                        duration: AppMotion.transition,
                        curve: AppMotion.arrivalCurve,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                AppBackButton(
                                  key: _backButtonHitTestKey,
                                  onPressed: widget.onBack,
                                  backgroundColor: wallpaperTheme
                                      .colorScheme
                                      .primaryContainer,
                                  foregroundColor: wallpaperTheme
                                      .colorScheme
                                      .onPrimaryContainer,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Draggable info sheet — snaps between its measured resting
                  // anchor and an expanded anchor capped at 0.8. Content scrolls
                  // once it exceeds the sheet.
                  Positioned(
                    left: AppSpacing.lg + AppSpacing.xs,
                    right: AppSpacing.lg + AppSpacing.xs,
                    top: 0,
                    bottom:
                        MediaQuery.viewPaddingOf(context).bottom +
                        AppSpacing.sm,
                    child: IgnorePointer(
                      ignoring: _immersivePreview,
                      child: AnimatedOpacity(
                        opacity: _immersivePreview ? 0 : 1,
                        duration: AppMotion.transition,
                        curve: AppMotion.arrivalCurve,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: wallpaperDetailMaxWidth,
                            ),
                            child:
                                NotificationListener<
                                  SizeChangedLayoutNotification
                                >(
                                  onNotification: (_) {
                                    _scheduleContentMeasure();
                                    return true;
                                  },
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      _sheetAvailableHeight =
                                          constraints.maxHeight;
                                      final expanded = _expandedExtent();
                                      if (_lastExpandedExtent != null &&
                                          expanded != _lastExpandedExtent) {
                                        _scheduleSheetReanchor();
                                      }
                                      _lastExpandedExtent = expanded;
                                      return DraggableScrollableSheet(
                                        controller: _sheetController,
                                        initialChildSize: _restExtent,
                                        minChildSize: _restExtent,
                                        maxChildSize: expanded,
                                        snap: true,
                                        builder: (context, scrollController) {
                                          return ClipRRect(
                                            key: _dockHitTestKey,
                                            borderRadius: BorderRadius.circular(
                                              AppShapes.extraLarge,
                                            ),
                                            child: WallpaperDetailInfoSheet(
                                              controller: widget.controller,
                                              favorites: favorites,
                                              scrollController:
                                                  scrollController,
                                              contentKey: _sheetContentKey,
                                              restingContentKey:
                                                  _restingContentKey,
                                              footerKey: _footerKey,
                                              onContentLaidOut:
                                                  _scheduleContentMeasure,
                                              onBeforeSetPopup:
                                                  _hideForSetPopup,
                                              onAfterSetPopup:
                                                  _showAfterSetPopup,
                                              onExpand: _expandSheet,
                                              onColorTap: widget.onColorTap,
                                              onTagTap: widget.onTagTap,
                                              showExpandedDetails:
                                                  _showExpandedDetails,
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
