import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Which display(s) the wallpaper should be applied to.
enum WallpaperTarget { home, lock, both }

/// Structured error codes from native side.
enum WallpaperErrorCode {
  unsupported,
  fileNotFound,
  security,
  io,
  invalidArgs,
  unknown,
}

sealed class WallpaperResult {
  const WallpaperResult();
}

class WallpaperSuccess extends WallpaperResult {
  const WallpaperSuccess();
}

class WallpaperFailure extends WallpaperResult {
  final WallpaperErrorCode code;
  final String message;

  const WallpaperFailure(this.code, this.message);
}

class SystemWallpaperPlatform {
  static const MethodChannel _channel = MethodChannel('system_wallpaper');

  @visibleForTesting
  static MethodChannel get channel => _channel;

  /// [focalX]/[focalY] (0..1, 0.5 = centre) select which part of a
  /// cover-cropped image stays visible; the native side turns them
  /// into the visible-crop hint for this device's wallpaper aspect.
  Future<WallpaperResult> setWallpaper({
    required String filePath,
    required WallpaperTarget target,
    double focalX = 0.5,
    double focalY = 0.5,
  }) async {
    if (filePath.isEmpty) {
      return const WallpaperFailure(
        WallpaperErrorCode.invalidArgs,
        'File path is empty.',
      );
    }
    try {
      await _channel.invokeMethod('setWallpaper', {
        'path': filePath,
        'target': target.name,
        'focalX': focalX.clamp(0.0, 1.0),
        'focalY': focalY.clamp(0.0, 1.0),
      });
      return const WallpaperSuccess();
    } on PlatformException catch (error) {
      return WallpaperFailure(
        _wallpaperErrorCodeFromString(error.code),
        error.message ?? 'Could not set wallpaper.',
      );
    }
  }

  /// Opens the system crop/set UI for [filePath], launched from the
  /// attached activity so it returns here. Success means it launched.
  Future<WallpaperResult> setWithSystemPicker({
    required String filePath,
  }) async {
    if (filePath.isEmpty) {
      return const WallpaperFailure(
        WallpaperErrorCode.invalidArgs,
        'File path is empty.',
      );
    }
    try {
      await _channel.invokeMethod('setWithSystemPicker', {'path': filePath});
      return const WallpaperSuccess();
    } on PlatformException catch (error) {
      return WallpaperFailure(
        _wallpaperErrorCodeFromString(error.code),
        error.message ?? 'Could not open system picker.',
      );
    }
  }

  static WallpaperErrorCode _wallpaperErrorCodeFromString(String code) {
    return switch (code) {
      'unsupported' => WallpaperErrorCode.unsupported,
      'fileNotFound' => WallpaperErrorCode.fileNotFound,
      'security' => WallpaperErrorCode.security,
      'io' => WallpaperErrorCode.io,
      'invalidArgs' => WallpaperErrorCode.invalidArgs,
      _ => WallpaperErrorCode.unknown,
    };
  }
}
