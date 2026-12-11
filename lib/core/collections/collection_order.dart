import 'collection_entry.dart';

/// Joins a collection id order against the rows that exist.
///
/// The persisted order lives on the rows themselves (`sortPosition`, written
/// transactionally with every row change), so storage can no longer drift.
/// [resolve] is the in-memory consistency step for the controller's
/// optimistic state — every publish joins the entries map and the order list
/// through it so partial orders stay safe. It is idempotent:
///
/// * stored ids that no longer exist are dropped,
/// * duplicate ids keep their first position,
/// * rows missing from the stored order are appended in creation order,
/// * two rows created in the same microsecond fall back to id order, so the
///   result never depends on map iteration.
///
/// A `null` [stored] means no order was written yet. Every row is then placed
/// in creation order (id breaks a same-microsecond tie), so the result is
/// deterministic and contains every row exactly once.
abstract final class CollectionOrder {
  /// Returns the display order for [entries] as a list of collection ids.
  ///
  /// The result always contains every id in [entries] exactly once, so callers
  /// can treat it as authoritative.
  static List<String> resolve({
    required List<String>? stored,
    required Iterable<CollectionEntry> entries,
  }) {
    final byId = <String, CollectionEntry>{
      for (final entry in entries) entry.id: entry,
    };
    final ordered = <String>[];
    final placed = <String>{};
    for (final id in stored ?? const <String>[]) {
      if (!byId.containsKey(id)) continue;
      if (!placed.add(id)) continue;
      ordered.add(id);
    }
    final unplaced = [
      for (final entry in byId.values)
        if (!placed.contains(entry.id)) entry,
    ]..sort(_byCreation);
    ordered.addAll(unplaced.map((entry) => entry.id));
    return ordered;
  }

  static int _byCreation(CollectionEntry a, CollectionEntry b) {
    final byDate = a.createdAt.compareTo(b.createdAt);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  }
}
