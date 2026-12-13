import 'package:signals/signals.dart';

import '../../../core/domain/feed_filter.dart';
import '../../../core/storage/settings_store.dart';
import '../../../core/wallpaper/feed_controller.dart';

/// Owns the Discover feed and its filter. When filter memory is enabled
/// in settings, the last filter is restored here and each applied change
/// is written back.
final class DiscoverController extends FeedController {
  DiscoverController(super.repository, {this._settingsStore}) {
    reload();
  }

  final SettingsStore? _settingsStore;

  late final _filter = signal(_restoredFilter());

  late final ReadonlySignal<FeedFilter> filter = _filter.readonly();

  FeedFilter _restoredFilter() {
    final store = _settingsStore;
    if (store == null || !store.rememberFilters) {
      return FeedFilter.discoverDefault;
    }
    return FeedFilter.fromStorageTokens(store.discoverFilterTokens) ??
        FeedFilter.discoverDefault;
  }

  @override
  SearchRequestSpec buildSpec() => SearchRequestSpec(filter: _filter.value);

  /// Applies [newFilter] and reloads; no-op when unchanged.
  Future<void> applyFilter(FeedFilter newFilter) async {
    if (newFilter == _filter.value) return;
    _filter.set(newFilter);
    await _remember(newFilter);
    await reload();
  }

  Future<void> _remember(FeedFilter filter) async {
    final store = _settingsStore;
    if (store == null || !store.rememberFilters) return;
    try {
      await store.setDiscoverFilterTokens(filter.toStorageTokens());
    } catch (_) {
      // Best effort: the next change retries the write.
    }
  }
}
