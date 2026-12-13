import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:dio/dio.dart' show CancelToken;
import 'package:path_provider/path_provider.dart';
import 'package:signals/signals.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import '../../../core/downloads/download_service.dart';
import '../../../core/services/wallpaper_applier.dart';
import '../../../core/wallpaper/wallpaper_repository.dart';

/// Owns one wallpaper-detail screen: detail fetch, download, and applying.
final class WallpaperDetailController {
  final WallpaperRepository _repository;
  final DownloadService _downloader;
  final WallpaperApplier _applier;

  /// Wallpaper shown; starts from grid data, enriched by the detail fetch.
  final Signal<Wallpaper> _wallpaper;

  late final ReadonlySignal<Wallpaper> wallpaper = _wallpaper.readonly();

  /// Full metadata when the listing entry lacked it.
  final _details = signal<Wallpaper?>(null);

  late final ReadonlySignal<Wallpaper?> details = _details.readonly();

  /// Detail-fetch failure; listing data still renders.
  final _detailsError = signal<String?>(null);

  late final ReadonlySignal<String?> detailsError = _detailsError.readonly();

  /// Download state for the action row.
  final _download = signal(const DownloadState.idle());

  late final ReadonlySignal<DownloadState> download = _download.readonly();

  /// "Set" preparation state (local file resolved before the sheet).
  final _prepare = signal(const PrepareState.idle());

  late final ReadonlySignal<PrepareState> prepare = _prepare.readonly();

  /// Apply state for the Set sheet.
  final _apply = signal(const ApplyState.idle());

  late final ReadonlySignal<ApplyState> apply = _apply.readonly();

  /// Visible-window position within the cover crop, per axis (0..1;
  /// 0.5 = centred, today's default). Session-only: a fresh controller
  /// per detail visit starts centred again.
  final _cropFocal = signal(const Offset(0.5, 0.5));

  late final ReadonlySignal<Offset> cropFocal = _cropFocal.readonly();

  /// Whether the user has reframed the crop this visit (hides the hint).
  final _cropPanned = signal(false);

  late final ReadonlySignal<bool> cropPanned = _cropPanned.readonly();

  /// Local file from a previous "Set" attempt, reused when valid.
  String? _cachedTempPath;

  /// Cancels in-flight transfers when the screen is popped.
  final CancelToken _lifecycle = CancelToken();

  /// Set by [dispose]; guards writes from in-flight operations.
  bool _disposed = false;

  WallpaperDetailController({
    required Wallpaper initial,
    required this._repository,
    required this._downloader,
    required this._applier,
  }) : _wallpaper = signal(initial);

  /// Fetches uploader/tags when missing; failures only set [detailsError].
  Future<void> loadDetails() async {
    if (wallpaper.value.hasDetails || detailsError.value != null) return;
    try {
      final fullWallpaper = await _repository.wallpaperDetails(
        wallpaper.value.id,
      );
      if (_disposed) return;
      _details.set(fullWallpaper);
      _wallpaper.set(fullWallpaper);
    } on WallhavenUserException catch (error) {
      if (_disposed) return;
      _detailsError.set(error.message);
    } catch (_) {
      // Untyped failure: report it instead of letting it escape.
      if (_disposed) return;
      _detailsError.set('Could not load wallpaper details.');
    }
  }

  /// Folder downloads are written to, for display.
  String get downloadFolderPath => _downloader.destinationFolderPath;

  /// Downloads the full-resolution file to the user's folder.
  Future<void> saveDownload() async {
    if (download.value.isBusy) return;
    _download.set(const DownloadState.downloading());
    try {
      final savedPath = await _downloader.saveDownload(
        wallpaper.value,
        onProgress: (progress) {
          if (!_disposed) _download.set(DownloadState.downloading(progress));
        },
        cancelToken: _lifecycle,
      );
      if (_disposed) return;
      _download.set(DownloadState.done(folderPath: savedPath));
    } on DownloadException catch (error) {
      if (_disposed) return; // screen gone
      _download.set(DownloadState.failed(error.message));
    }
  }

  /// Resolves the local file for "Set". Call before opening the sheet;
  /// returns the path, sets [prepare] ready, or throws on failure.
  Future<String> prepareForSet() async {
    if (prepare.value.isResolving) {
      final cached = _cachedTempPath;
      if (cached != null && File(cached).existsSync()) return cached;
      // Already resolving: do not start a second download.
      if (_cachedTempPath != null) return _cachedTempPath!;
      throw const DownloadException('Wallpaper is already being prepared.');
    }
    _prepare.set(const PrepareState.resolving());
    try {
      final path = await _ensureLocalFile();
      if (_disposed) return path;
      _prepare.set(PrepareState.ready(path));
      return path;
    } on DownloadException catch (error) {
      if (_disposed) rethrow;
      _prepare.set(PrepareState.failed(error.message));
      rethrow;
    } on FileSystemException {
      if (_disposed) rethrow;
      // Cached file unusable: drop it so the next attempt re-downloads.
      _cachedTempPath = null;
      const message = 'Could not prepare the wallpaper file.';
      _prepare.set(const PrepareState.failed(message));
      throw const DownloadException(message);
    }
  }

  /// Cover overflow per axis in [viewport] logical pixels: how far the
  /// scaled image extends past the viewport on each axis. The axis
  /// with no overflow has its crop locked centred.
  ({double x, double y}) _cropOverflow(Size viewport) {
    final wallpaper = _wallpaper.peek();
    if (wallpaper.width <= 0 ||
        wallpaper.height <= 0 ||
        viewport.width <= 0 ||
        viewport.height <= 0) {
      return (x: 0, y: 0);
    }
    final scale = math.max(
      viewport.width / wallpaper.width,
      viewport.height / wallpaper.height,
    );
    return (
      x: math.max(0.0, wallpaper.width * scale - viewport.width),
      y: math.max(0.0, wallpaper.height * scale - viewport.height),
    );
  }

  /// Whether reframing can move anything in [viewport] (any overflow).
  bool cropOverflows(Size viewport) {
    final overflow = _cropOverflow(viewport);
    return overflow.x > 0.5 || overflow.y > 0.5;
  }

  /// Moves the visible crop window by a drag [delta], grab-style: the
  /// image follows the finger, so dragging right reveals the left of
  /// the image. Clamped to the overflow; axes without overflow stay.
  void panCrop(Offset delta, Size viewport) {
    if (_disposed) return;
    final overflow = _cropOverflow(viewport);
    final current = _cropFocal.peek();
    final next = Offset(
      overflow.x > 0
          ? (current.dx - delta.dx / overflow.x).clamp(0.0, 1.0)
          : current.dx,
      overflow.y > 0
          ? (current.dy - delta.dy / overflow.y).clamp(0.0, 1.0)
          : current.dy,
    );
    if (next == current) return;
    _cropFocal.set(next);
    if (!_cropPanned.peek()) _cropPanned.set(true);
  }

  /// Recentres the crop (double-tap).
  void resetCrop() {
    if (_disposed) return;
    _cropFocal.set(const Offset(0.5, 0.5));
  }

  /// Applies to home/lock/both; reuses the prepared file.
  Future<void> applyAsWallpaper(ApplyTarget target) async {
    if (apply.value.isBusy) return;
    _apply.set(ApplyState.applying(target));
    try {
      final file = File(await _ensureLocalFile());
      final focal = _cropFocal.peek();
      final outcome = await _applier.apply(
        file: file,
        target: target,
        focalX: focal.dx,
        focalY: focal.dy,
      );
      if (_disposed) return;
      _apply.set(ApplyState.fromOutcome(outcome));
    } on DownloadException catch (error) {
      if (_disposed) return;
      _apply.set(ApplyState.failed(error.message));
    } on FileSystemException {
      if (_disposed) return;
      _cachedTempPath = null;
      _apply.set(ApplyState.failed('Could not prepare the wallpaper file.'));
    }
  }

  /// Opens the system picker via ACTION_ATTACH_DATA.
  Future<void> setWithSystemPicker() async {
    if (apply.value.isBusy) return;
    _apply.set(const ApplyState.applyingSystemPicker());
    try {
      final file = File(await _ensureLocalFile());
      final outcome = await _applier.setWithSystemPicker(file: file);
      if (_disposed) return;
      _apply.set(ApplyState.fromOutcome(outcome));
    } on DownloadException catch (error) {
      if (_disposed) return;
      _apply.set(ApplyState.failed(error.message));
    } on FileSystemException {
      if (_disposed) return;
      _cachedTempPath = null;
      _apply.set(ApplyState.failed('Could not prepare the wallpaper file.'));
    }
  }

  /// "Set" cache folder. Versioned (v2) so truncated files from a killed
  /// transfer in the old folder are ignored, not inspected. Files here are
  /// renamed into place only when complete.
  static Directory wallpaperApplyDir(Directory base) =>
      Directory('${base.path}/wallpaper_apply/v2');

  Future<String> _ensureLocalFile() async {
    final cached = _cachedTempPath;
    if (cached != null && File(cached).existsSync()) return cached;

    // Use app cache dir (covered by FileProvider), not systemTemp
    // (Android code_cache is not covered). Fall back for tests.
    Directory base;
    try {
      base = await getTemporaryDirectory();
    } on Exception {
      base = Directory.systemTemp;
    } on Error {
      base = Directory.systemTemp;
    }
    final dir = await wallpaperApplyDir(base).create(recursive: true);
    final target = File(
      '${dir.path}/${DownloadService.fileNameFor(wallpaper.value)}',
    );
    // Reuse a file prepared earlier in the sheet.
    if (await target.exists() && await target.length() > 0) {
      _cachedTempPath = target.path;
      return target.path;
    }

    await _downloader.downloadToFile(
      wallpaper.value,
      target,
      cancelToken: _lifecycle,
    );
    _cachedTempPath = target.path;
    return target.path;
  }

  /// Cancels transfers and releases signals on leaving the screen.
  void dispose() {
    _disposed = true;
    _lifecycle.cancel();
    _download.dispose();
    _prepare.dispose();
    _apply.dispose();
    _details.dispose();
    _detailsError.dispose();
    _wallpaper.dispose();
    _cropFocal.dispose();
    _cropPanned.dispose();
  }
}

/// Download button state machine.
final class DownloadState {
  final bool isBusy;
  final double? progress;
  final String? error;
  final bool done;

  /// Folder actually written to (snapshotted at write start); may differ
  /// from the live Settings destination by the time it finishes.
  final String? folderPath;

  const DownloadState({
    required this.isBusy,
    this.progress,
    this.error,
    this.done = false,
    this.folderPath,
  });

  const DownloadState.idle() : this(isBusy: false);

  const DownloadState.downloading([this.progress])
    : isBusy = true,
      error = null,
      done = false,
      folderPath = null;

  const DownloadState.done({this.folderPath})
    : isBusy = false,
      progress = null,
      error = null,
      done = true;

  factory DownloadState.failed(String message) =>
      DownloadState(isBusy: false, error: message);
}

/// "Set" preparation state.
final class PrepareState {
  final bool isResolving;
  final String? path;
  final String? error;

  const PrepareState({required this.isResolving, this.path, this.error});

  const PrepareState.idle() : this(isResolving: false);

  const PrepareState.resolving()
    : isResolving = true,
      path = null,
      error = null;

  const PrepareState.ready(this.path) : isResolving = false, error = null;

  const PrepareState.failed(this.error) : isResolving = false, path = null;
}

/// Apply-sheet state machine.
final class ApplyState {
  final bool isBusy;
  final ApplyTarget? target;
  final bool isSystemPicker;
  final String? error;
  final bool succeeded;

  const ApplyState({
    required this.isBusy,
    this.target,
    this.isSystemPicker = false,
    this.error,
    this.succeeded = false,
  });

  const ApplyState.idle() : this(isBusy: false);

  const ApplyState.applying(this.target)
    : isBusy = true,
      error = null,
      succeeded = false,
      isSystemPicker = false;

  const ApplyState.applyingSystemPicker()
    : isBusy = true,
      target = null,
      error = null,
      succeeded = false,
      isSystemPicker = true;

  const ApplyState.success()
    : isBusy = false,
      target = null,
      error = null,
      succeeded = true,
      isSystemPicker = false;

  factory ApplyState.failed(String message) =>
      ApplyState(isBusy: false, error: message);

  factory ApplyState.fromOutcome(ApplyOutcome outcome) => switch (outcome) {
    ApplyOutcome(status: ApplyStatus.applied) => const ApplyState.success(),
    ApplyOutcome(:final message) => ApplyState.failed(message),
  };
}
