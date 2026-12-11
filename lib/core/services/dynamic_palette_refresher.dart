import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals.dart';

import '../../app/theme/dynamic_dark_surfaces.dart';

/// Keeps dynamic schemes in sync with the system palette.
/// Last valid palette stays visible during reads/failures.
final class DynamicPaletteController {
  static const _paletteChangeChannel = MethodChannel(
    'com.saicharanrajana.vanne/dynamic_palette',
  );

  // CorePalette is the type returned by dynamic_color's current public API.
  // ignore: deprecated_member_use
  final _palette = signal<CorePalette?>(null);
  bool _isListening = false;
  Future<void>? _activeRefresh;
  bool _needsRefresh = false;
  bool _hasStarted = false;
  bool _isDisposed = false;

  /// The light scheme from the last valid system palette.
  late final lightScheme = computed<ColorScheme?>(
    () => _palette.value?.toColorScheme(),
  );

  /// Dark scheme as the plugin converts it (used for pitch-black).
  late final darkScheme = computed<ColorScheme?>(
    () => _palette.value?.toColorScheme(brightness: Brightness.dark),
  );

  /// Normal dark, surfaces resolved from system palettes.
  late final darkSurfaceScheme = computed<ColorScheme?>(() {
    final palette = _palette.value;
    final legacy = darkScheme.value;
    if (palette == null || legacy == null) return null;
    return dynamicDarkSurfaceScheme(palette, legacy: legacy);
  });

  /// Subscribes to platform changes and reads the initial palette.
  void start() {
    if (_hasStarted || _isDisposed) return;
    _hasStarted = true;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _paletteChangeChannel.setMethodCallHandler((call) async {
        if (call.method != 'changed') throw MissingPluginException();
        await refresh();
      });
      _isListening = true;
    }
    // Install the handler before reading so a concurrent change is not lost.
    unawaited(refresh());
  }

  /// Shares one read loop; a notification mid-read requests another read.
  /// Only the latest completed snapshot is published.
  Future<void> refresh() {
    if (_isDisposed) return Future<void>.value();
    _needsRefresh = true;
    return _activeRefresh ??= _readUntilCurrent().whenComplete(
      () => _activeRefresh = null,
    );
  }

  Future<void> _readUntilCurrent() async {
    while (_needsRefresh && !_isDisposed) {
      _needsRefresh = false;
      try {
        final nextPalette = await DynamicColorPlugin.getCorePalette();
        if (!_isDisposed &&
            !_needsRefresh &&
            nextPalette != null &&
            nextPalette != _palette.peek()) {
          _palette.value = nextPalette;
        }
      } catch (error) {
        // Keep the last valid palette.
        debugPrint('Could not refresh the dynamic palette: $error');
      }
    }
  }

  /// Stops notifications and prevents pending reads from publishing changes.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    if (_isListening) _paletteChangeChannel.setMethodCallHandler(null);
    lightScheme.dispose();
    darkScheme.dispose();
    darkSurfaceScheme.dispose();
    _palette.dispose();
  }
}
