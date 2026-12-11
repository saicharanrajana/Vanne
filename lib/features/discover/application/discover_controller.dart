import 'package:signals/signals.dart';

import '../../../core/domain/feed_filter.dart';
import '../../../core/wallpaper/feed_controller.dart';

/// Owns the Discover feed and its filter.
final class DiscoverController extends FeedController {
  DiscoverController(super.repository) {
    reload();
  }

  final _filter = signal(FeedFilter.discoverDefault);

  late final ReadonlySignal<FeedFilter> filter = _filter.readonly();

  @override
  SearchRequestSpec buildSpec() => SearchRequestSpec(filter: _filter.value);

  /// Applies [newFilter] and reloads; no-op when unchanged.
  Future<void> applyFilter(FeedFilter newFilter) async {
    if (newFilter == _filter.value) return;
    _filter.set(newFilter);
    await reload();
  }
}
