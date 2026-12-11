import 'package:flutter/foundation.dart';

import 'app_identity.dart';

/// Where downloads are written. Chosen folders are addressed only by tree
/// URI, never a raw path; [parentLabel] is a display name, not a path.
sealed class DownloadDestination {
  const DownloadDestination();

  String get folderPath;
  String? get treeUri;
}

/// Default `Pictures/<app folder>` via MediaStore (no permission needed).
final class DefaultDownloadDestination extends DownloadDestination {
  const DefaultDownloadDestination();

  @override
  String get folderPath => AppIdentity.defaultFolderPath;

  @override
  String? get treeUri => null;

  @override
  bool operator ==(Object other) => other is DefaultDownloadDestination;

  @override
  int get hashCode => (DefaultDownloadDestination).hashCode;
}

/// User-picked parent folder. A revoked/moved grant fails saves explicitly,
/// never silently writing elsewhere.
@immutable
final class ChosenDownloadDestination extends DownloadDestination {
  const ChosenDownloadDestination({
    required this.treeUri,
    required this.parentLabel,
  });

  @override
  final String treeUri;

  final String parentLabel;

  @override
  String get folderPath => AppIdentity.folderPathIn(parentLabel);

  @override
  bool operator ==(Object other) =>
      other is ChosenDownloadDestination &&
      other.treeUri == treeUri &&
      other.parentLabel == parentLabel;

  @override
  int get hashCode => Object.hash(treeUri, parentLabel);
}

/// Whether a chosen folder's grant is still usable. Default is always available.
enum DestinationAccess { available, lost }
