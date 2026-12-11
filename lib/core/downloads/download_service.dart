import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:system_wallpaper/system_wallpaper.dart';
import 'package:wallhaven_client/wallhaven_client.dart';

import 'app_identity.dart';
import 'download_destination.dart';
import 'download_destination_controller.dart';

/// Full-resolution downloads to a cache file ([downloadToFile]) or the
/// user's download folder ([saveDownload]).
final class DownloadService {
  final Dio _httpClient;
  final DownloadDestinationController? _downloadDestinationController;
  final DownloadStoragePlatform _storagePlatform;

  DownloadService({
    Dio? dio,
    DownloadDestinationController? destinationController,
    DownloadStoragePlatform? platform,
  }) : _httpClient = dio ?? _createHttpClient(),
       _downloadDestinationController = destinationController,
       _storagePlatform = platform ?? const DownloadStoragePlatform();

  // Timeouts are mandatory; receiveTimeout is per-chunk, not a total cap.
  static Dio _createHttpClient() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  static String fileNameFor(Wallpaper wallpaper) {
    final mimeType = wallpaper.fileType.toLowerCase();
    final extension = switch (mimeType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    return 'wallhaven_${wallpaper.id}.$extension';
  }

  String get destinationFolderPath =>
      _downloadDestinationController?.destination.peek().folderPath ??
      const DefaultDownloadDestination().folderPath;

  /// Downloads into [destination] via a scratch file, renamed into place,
  /// so [destination] never appears half-written. Throws [DownloadException].
  Future<void> downloadToFile(
    Wallpaper wallpaper,
    File destination, {
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final imageUrl = wallpaper.path;
    if (imageUrl.isEmpty) {
      throw const DownloadException(
        'No downloadable file is available for this wallpaper.',
      );
    }
    // Unique per transfer, so concurrent downloads never share a scratch file.
    final scratchFile = File(
      '${destination.path}.'
      '${DateTime.now().microsecondsSinceEpoch}_${_scratchCounter++}.part',
    );
    try {
      await _httpClient.download(
        imageUrl,
        scratchFile.path,
        onReceiveProgress: (received, total) =>
            total > 0 ? onProgress?.call(received / total) : null,
        cancelToken: cancelToken,
      );
      if (await scratchFile.length() == 0) {
        throw const DownloadException('Download failed. Please try again.');
      }
      await scratchFile.rename(destination.path);
    } on DioException catch (error) {
      if (error.type == DioExceptionType.cancel) {
        throw const DownloadException('Download cancelled.');
      }
      throw DownloadException(switch (error.type) {
        DioExceptionType.connectionError ||
        DioExceptionType.connectionTimeout =>
          'Network unavailable. Check your connection.',
        DioExceptionType.receiveTimeout || DioExceptionType.sendTimeout =>
          'The download stalled. Please try again.',
        _ => 'Download failed. Please try again.',
      });
    } on FileSystemException {
      throw const DownloadException('Download failed. Please try again.');
    } finally {
      try {
        if (await scratchFile.exists()) await scratchFile.delete();
      } on FileSystemException {
        // Non-fatal.
      }
    }
  }

  /// Saves to the download folder, resolved once up front (never silently
  /// falls back). Returns the folder written to.
  Future<String> saveDownload(
    Wallpaper wallpaper, {
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final destination =
        _downloadDestinationController?.destination.peek() ??
        const DefaultDownloadDestination();
    Directory? scratchDirectory;
    _downloadDestinationController?.beginSave();
    try {
      // One scratch directory per save, so concurrent saves cannot clash.
      try {
        scratchDirectory = await _createScratchDirectory();
      } on FileSystemException {
        throw const DownloadException('Download failed. Please try again.');
      }
      final scratchFile = File(
        '${scratchDirectory.path}/${fileNameFor(wallpaper)}',
      );
      await downloadToFile(
        wallpaper,
        scratchFile,
        onProgress: onProgress,
        cancelToken: cancelToken,
      );

      final result = await _storagePlatform.saveDownload(
        sourcePath: scratchFile.path,
        folderName: AppIdentity.storageFolderName,
        mimeType: _mimeTypeFor(wallpaper),
        treeUri: destination.treeUri,
      );

      switch (result) {
        case DownloadSaveSuccess():
          return destination.folderPath;
        case DownloadSaveFailure(:final code, :final message):
          if (code == DownloadSaveErrorCode.noPermission ||
              code == DownloadSaveErrorCode.destinationUnavailable) {
            _downloadDestinationController?.markAccessLost(destination.treeUri);
            throw DownloadException(
              'That download folder is no longer available. '
              'Choose it again in Settings, or use the default folder.',
            );
          }
          throw DownloadException(_messageFor(code, message));
      }
    } finally {
      try {
        if (scratchDirectory != null && await scratchDirectory.exists()) {
          await scratchDirectory.delete(recursive: true);
        }
      } on FileSystemException {
        // Non-fatal.
      }
      _downloadDestinationController?.endSave();
    }
  }

  static int _scratchCounter = 0;

  static Future<Directory> _createScratchDirectory() async {
    final cacheRoot = await getTemporaryDirectory();
    final directory = Directory(
      '${cacheRoot.path}/vanne_download_'
      '${DateTime.now().microsecondsSinceEpoch}_${_scratchCounter++}',
    );
    await directory.create(recursive: true);
    return directory;
  }

  static String _mimeTypeFor(Wallpaper wallpaper) {
    final mimeType = wallpaper.fileType.toLowerCase();
    return switch (mimeType) {
      'image/png' => 'image/png',
      'image/webp' => 'image/webp',
      'image/gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }

  static String _messageFor(DownloadSaveErrorCode code, String fallback) {
    return switch (code) {
      DownloadSaveErrorCode.noSpace =>
        'Not enough storage space to save the wallpaper.',
      DownloadSaveErrorCode.unsupported =>
        'This wallpaper format is not supported.',
      DownloadSaveErrorCode.nativeUnavailable =>
        'Saving downloads is unavailable in this build.',
      DownloadSaveErrorCode.notFound || DownloadSaveErrorCode.invalidArgs =>
        'Could not save the wallpaper. Please try again.',
      DownloadSaveErrorCode.noPermission ||
      DownloadSaveErrorCode.destinationUnavailable =>
        'That download folder is no longer available. '
            'Choose it again in Settings, or use the default folder.',
      DownloadSaveErrorCode.io || DownloadSaveErrorCode.unknown =>
        'Could not save the wallpaper. Please try again.',
    };
  }
}

/// A download failure already phrased for display.
final class DownloadException implements Exception {
  final String message;
  const DownloadException(this.message);

  @override
  String toString() => message;
}
