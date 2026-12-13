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

/// Wallpaper detail: full-bleed image, back control on top, info dock below.
final class WallpaperDetailScreen extends StatefulWidget {
  final WallpaperDetailController controller;
  final VoidCallback onBack;

  /// Hero-tag namespace of the originating list (avoids duplicate tags).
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

/// Rest anchor before content/footer layout completes.
const double _initialRestExtent = 0.3;

/// Expanded-sheet ceiling, leaving the wallpaper visible.
const double _sheetCeilingExtent = 0.8;

/// Rounding slack so capping never clips the last row.
const double _sheetRoundSlackPx = 1;

/// Tolerance for treating the sheet as on a snap anchor.
const double _sheetAnchorTolerancePx = 1;

final class _WallpaperDetailScreenState extends State<WallpaperDetailScreen> {
  /// Memoized scheme; generation is too costly per signal tick.
  ColorScheme? _cachedScheme;
  Object? _schemeKey;

  final _sheetController = DraggableScrollableController();

  /// Measurement keys: content, resting content, footer.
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
  Offset? _previewPointerLast;
  Timer? _previewHoldTimer;

  /// True while a drag is reframing the crop; chrome stays hidden for
  /// the drag and returns on release, like tap-and-hold preview.
  bool _panningCrop = false;

  /// Last expanded anchor, to detect a cap change.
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
    _previewPointerLast = event.position;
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
    final last = _previewPointerLast;
    _previewPointerLast = event.position;
    final viewport = MediaQuery.sizeOf(context);
    if (_panningCrop) {
      if (last != null) {
        widget.controller.panCrop(event.position - last, viewport);
      }
      return;
    }
    if ((event.position - _previewPointerOrigin!).distance > 18) {
      _previewHoldTimer?.cancel();
      if (widget.controller.cropOverflows(viewport)) {
        // Dragging the wallpaper reframes its crop: hide the sheet and
        // back button while dragging, restore them on release.
        _panningCrop = true;
        _setImmersivePreview(true);
        if (last != null) {
          widget.controller.panCrop(event.position - last, viewport);
        }
      } else {
        _previewPointer = null;
        _previewPointerOrigin = null;
        _previewPointerLast = null;
        _setImmersivePreview(false);
      }
    }
  }

  void _handlePreviewPointerEnd(PointerEvent event) {
    if (event.pointer != _previewPointer) return;
    _previewHoldTimer?.cancel();
    _previewPointer = null;
    _previewPointerOrigin = null;
    _previewPointerLast = null;
    _panningCrop = false;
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

  /// Measures laid-out heights after the frame. Safe: content height does
  /// not depend on sheet height (unbounded inside its scroll view).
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

  /// Expanded anchor: content height, capped, never below rest.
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

  /// Re-anchors after a cap change, or the sheet rests between anchors
  /// (and its next tap trips a Flutter scroll assertion).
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

    // Re-anchor after layout changes that do not resize content.
    _scheduleContentMeasure();

    // Wallpaper theme for all descendants; AnimatedTheme cross-fades
    // scheme changes (e.g. palette arriving after a deep link).
    return SignalBuilder(
      builder: (context) {
        final wallpaper = widget.controller.wallpaper.value;
        // Keep the scheme wallpaper-derived, never pitch-black: the
        // true-black ladder would erase the palette from the sheet card.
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
                  // Full-bleed wallpaper behind all layers. Double-tap
                  // recentres the crop; dragging is handled by the
                  // preview Listener above.
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onDoubleTap: widget.controller.resetCrop,
                      child: WallpaperDetailImage(
                        controller: widget.controller,
                        heroScope: widget.heroScope,
                      ),
                    ),
                  ),
                  // First-visit hint, only when the crop can move.
                  Align(
                    alignment: const Alignment(0, -0.62),
                    child: _CropHint(
                      controller: widget.controller,
                      immersive: _immersivePreview,
                    ),
                  ),
                  // Top controls, explicitly positioned.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      ignoring: _immersivePreview,
                      child: AnimatedOpacity(
                        opacity: _immersivePreview ? 0 : 1,
                        duration: AppMotion.transition,
                        curve: AppMotion.arrivalCurve,
                        child: SafeArea(
                          bottom: false,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              LeadingBackButton(
                                key: _backButtonHitTestKey,
                                onPressed: widget.onBack,
                                backgroundColor:
                                    wallpaperTheme.colorScheme.primaryContainer,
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
                  // Info sheet: snaps rest↔expanded (capped 0.8).
                  Positioned(
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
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
                                          // Shadow lives on this wrapper:
                                          // the ClipRRect inside would clip
                                          // a shadow painted by the sheet.
                                          return Container(
                                            key: _dockHitTestKey,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    AppShapes.extraLarge,
                                                  ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: scheme.shadow
                                                      .withValues(alpha: 0.18),
                                                  blurRadius: 18,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(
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

/// Transient "Drag to reframe" pill: shown only while the cover crop
/// can actually move, until the first pan this visit — and it fades
/// out on its own after a few seconds either way.
final class _CropHint extends StatefulWidget {
  final WallpaperDetailController controller;
  final bool immersive;

  const _CropHint({required this.controller, required this.immersive});

  @override
  State<_CropHint> createState() => _CropHintState();
}

final class _CropHintState extends State<_CropHint> {
  Timer? _fadeTimer;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _fadeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _expired = true);
    });
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return SignalBuilder(
      builder: (context) {
        final panned = controller.cropPanned.value;
        // Subscribe so refreshed metadata re-evaluates overflow.
        controller.wallpaper.value;
        final visible =
            !widget.immersive &&
            !panned &&
            !_expired &&
            controller.cropOverflows(MediaQuery.sizeOf(context));
        final scheme = Theme.of(context).colorScheme;
        return IgnorePointer(
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: AppMotion.transition,
            curve: AppMotion.arrivalCurve,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.inverseSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Text(
                  'Drag to reframe',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: scheme.onInverseSurface),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
