import 'collection_entry.dart';

/// Joins stored ids against existing rows: drop missing/dupes, append the
/// rest in creation order (id breaks ties). Result has every row once.
abstract final class CollectionOrder {
  /// Display order of [entries] as ids, each exactly once.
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

  static int _byCreation(CollectionEntry first, CollectionEntry second) {
    final byDate = first.createdAt.compareTo(second.createdAt);
    return byDate != 0 ? byDate : first.id.compareTo(second.id);
  }
}
