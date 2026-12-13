import 'dart:io';

import 'package:system_wallpaper/system_wallpaper.dart';

/// Applies wallpapers via the `system_wallpaper` plugin.
final class WallpaperApplier {
  final SystemWallpaperPlatform _wallpaperPlatform;

  WallpaperApplier({SystemWallpaperPlatform? platform})
    : _wallpaperPlatform = platform ?? SystemWallpaperPlatform();
  Future<ApplyOutcome> apply({
    required File file,
    required ApplyTarget target,
    double focalX = 0.5,
    double focalY = 0.5,
  }) async {
    final result = await _wallpaperPlatform.setWallpaper(
      filePath: file.path,
      target: switch (target) {
        ApplyTarget.home => WallpaperTarget.home,
        ApplyTarget.lock => WallpaperTarget.lock,
        ApplyTarget.both => WallpaperTarget.both,
      },
      focalX: focalX,
      focalY: focalY,
    );

    return switch (result) {
      WallpaperSuccess() => const ApplyOutcome.success(),
      WallpaperFailure(:final code, :final message) => ApplyOutcome.failure(
        _messageFor(code, message),
      ),
    };
  }

  /// Launches the system picker; failure carries a user-facing message.
  Future<ApplyOutcome> setWithSystemPicker({required File file}) async {
    final result = await _wallpaperPlatform.setWithSystemPicker(
      filePath: file.path,
    );
    return switch (result) {
      WallpaperSuccess() => const ApplyOutcome.success(),
      WallpaperFailure(:final code, :final message) => ApplyOutcome.failure(
        _messageFor(code, message),
      ),
    };
  }

  String _messageFor(WallpaperErrorCode code, String message) {
    return switch (code) {
      WallpaperErrorCode.unsupported =>
        'No app found to handle this wallpaper action.',
      WallpaperErrorCode.fileNotFound => 'Wallpaper file not found.',
      WallpaperErrorCode.security =>
        'System denied access to set the wallpaper.',
      WallpaperErrorCode.io =>
        message.isNotEmpty
            ? message
            : 'Storage error while setting the wallpaper.',
      WallpaperErrorCode.invalidArgs => message,
      _ => message.isNotEmpty ? message : 'Could not set the wallpaper.',
    };
  }
}

/// Display(s) to apply to.
enum ApplyTarget { home, lock, both }

final class ApplyOutcome {
  final ApplyStatus status;

  /// Failure description; empty on success.
  final String message;

  const ApplyOutcome._(this.status, this.message);

  const ApplyOutcome.success() : this._(ApplyStatus.applied, '');

  factory ApplyOutcome.failure(String message) =>
      ApplyOutcome._(ApplyStatus.failed, message);
}

enum ApplyStatus { applied, failed }
