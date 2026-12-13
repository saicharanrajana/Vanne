import 'package:signals/signals.dart';
import 'package:system_wallpaper/system_wallpaper.dart';

import '../../core/storage/settings_store.dart';
import 'download_destination.dart';

/// Result of a user-initiated folder choice, for snack feedback.
enum DestinationPickOutcome { picked, canceled, failed, busy }

/// Owns the download destination and its grant availability.
/// Restoring re-validates the grant so a lost folder surfaces early.
final class DownloadDestinationController {
  DownloadDestinationController(
    this._settingsStore, {
    DownloadStoragePlatform? platform,
  }) : _storagePlatform = platform ?? const DownloadStoragePlatform();

  final SettingsStore _settingsStore;
  final DownloadStoragePlatform _storagePlatform;

  /// Active destination; defaults to `Pictures/<app folder>`.
  final _destination = signal<DownloadDestination>(
    const DefaultDownloadDestination(),
  );

  late final ReadonlySignal<DownloadDestination> destination = _destination
      .readonly();

  final _access = signal(DestinationAccess.available);

  late final ReadonlySignal<DestinationAccess> access = _access.readonly();

  /// True while the system folder picker is open.
  final _isPickingFolder = signal(false);

  late final ReadonlySignal<bool> picking = _isPickingFolder.readonly();

  /// Last picker failure, already phrased for display.
  final _error = signal<String?>(null);

  late final ReadonlySignal<String?> error = _error.readonly();

  int _activeSaveCount = 0;
  final _pendingReleases = <String>{};

  /// Restores the persisted destination and re-validates its grant.
  Future<void> restore() async {
    final treeUri = _settingsStore.downloadTreeUri;
    final label = _settingsStore.downloadParentLabel;
    if (treeUri == null || label == null) return;

    _destination.set(
      ChosenDownloadDestination(treeUri: treeUri, parentLabel: label),
    );
    final result = await _storagePlatform.checkParent(treeUri);
    switch (result) {
      case ParentAccessAvailable(:final label):
        // Folder may have been renamed.
        if (label.isNotEmpty) {
          _destination.set(
            ChosenDownloadDestination(treeUri: treeUri, parentLabel: label),
          );
        }
        _access.set(DestinationAccess.available);
      case ParentAccessLost():
        _access.set(DestinationAccess.lost);
      case ParentAccessUnknown():
        // Cannot prove the grant is gone; keep it.
        _access.set(DestinationAccess.available);
    }
  }

  /// Opens the picker and persists the pick. Cancel keeps the old folder;
  /// a concurrent pick returns busy.
  Future<DestinationPickOutcome> chooseParent() async {
    if (_isPickingFolder.value) return DestinationPickOutcome.busy;
    _isPickingFolder.set(true);
    _error.set(null);
    try {
      final result = await _storagePlatform.pickParent(
        initialTreeUri: _destination.peek().treeUri,
      );
      switch (result) {
        case ParentPickCanceled():
          return DestinationPickOutcome.canceled;
        case ParentPickFailure(:final message):
          _error.set(message);
          return DestinationPickOutcome.failed;
        case ParentPicked(:final treeUri, :final label):
          // Grant was validated natively; only now release the old one.
          final previous = _destination.peek().treeUri;
          await _settingsStore.setDownloadDestination(
            treeUri: treeUri,
            parentLabel: label,
          );
          _destination.set(
            ChosenDownloadDestination(treeUri: treeUri, parentLabel: label),
          );
          _access.set(DestinationAccess.available);
          _pendingReleases.remove(treeUri); // live again: keep its grant
          if (previous != null && previous != treeUri) {
            _release(previous);
          }
          return DestinationPickOutcome.picked;
      }
    } finally {
      _isPickingFolder.set(false);
    }
  }

  /// Back to the default folder; release the chosen grant.
  Future<void> resetToDefault() async {
    final previous = _destination.peek();
    await _settingsStore.clearDownloadDestination();
    _destination.set(const DefaultDownloadDestination());
    _access.set(DestinationAccess.available);
    _error.set(null);
    final treeUri = previous.treeUri;
    if (treeUri != null) _release(treeUri);
  }

  /// Marks the failed (snapshotted) destination unusable. A newer picked
  /// folder is untouched.
  void markAccessLost(String? treeUri) {
    if (treeUri == null) return;
    if (_destination.peek().treeUri != treeUri) return;
    _access.set(DestinationAccess.lost);
  }

  // Around writes, so grants are not released mid-save.
  void beginSave() => _activeSaveCount++;

  void endSave() {
    if (_activeSaveCount > 0) _activeSaveCount--;
    if (_activeSaveCount > 0 || _pendingReleases.isEmpty) return;
    final current = _destination.peek().treeUri;
    final pending = _pendingReleases.toList();
    _pendingReleases.clear();
    for (final treeUri in pending) {
      // Never release the grant the app is currently saving into.
      if (treeUri == current) continue;
      _storagePlatform.releaseParent(treeUri);
    }
  }

  void _release(String treeUri) {
    if (_activeSaveCount > 0) {
      _pendingReleases.add(treeUri);
      return;
    }
    _storagePlatform.releaseParent(treeUri);
  }

  void dispose() {
    _destination.dispose();
    _access.dispose();
    _isPickingFolder.dispose();
    _error.dispose();
  }
}
