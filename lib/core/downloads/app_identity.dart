/// On-device download folder name. Renaming affects only new downloads.
abstract final class AppIdentity {
  static const String storageFolderName = 'VanneWallpapers';

  /// Gallery-indexed, so default downloads need no permission.
  static const String defaultParentName = 'Pictures';

  static String get defaultFolderPath =>
      '$defaultParentName/$storageFolderName';
  static String folderPathIn(String parentLabel) =>
      '$parentLabel/$storageFolderName';
}
