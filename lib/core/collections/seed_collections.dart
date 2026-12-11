import 'package:wallhaven_client/wallhaven_client.dart';

import 'collection_entry.dart';
import 'collections_repository.dart';

/// Bundled covers for curated collections; they render with no network.
const seedArtCover = 'assets/collections/art.jpg';
const seedNatureCover = 'assets/collections/nature.jpg';
const seedAbstractCover = 'assets/collections/abstract.jpg';
const seedMinimalCover = 'assets/collections/minimal.jpg';

/// Curated ids: permanent (restored if missing, never deletable).
/// Legacy rows without origin are promoted to tag by the controller.
const curatedSeedIds = <String>{
  'seed-art',
  'seed-nature',
  'seed-abstract',
  'seed-minimal',
};

/// Covers by seed id, including for rows saved before cover metadata.
const seedCoverAssets = <String, String>{
  'seed-art': seedArtCover,
  'seed-nature': seedNatureCover,
  'seed-abstract': seedAbstractCover,
  'seed-minimal': seedMinimalCover,
};

/// Palettes sampled from the bundled covers, most common colour first.
const seedCoverColors = <String, List<String>>{
  'seed-art': ['#192717', '#384628', '#B9B8A7', '#C8C5A9'],
  'seed-nature': ['#797968', '#595647', '#898667', '#272818'],
  'seed-abstract': ['#161616', '#E7E7E7', '#484848', '#C8C8C8'],
  'seed-minimal': ['#324353', '#989898', '#A8A8A6', '#A2B4C2'],
};

/// Saved palette wins; curated seeds fall back to sampled constants.
List<String> coverPaletteFor(CollectionEntry entry) {
  if (entry.coverColors.isNotEmpty) return entry.coverColors;
  return seedCoverColors[entry.id] ?? const [];
}

/// Whether [id] is a curated collection.
bool isCuratedCollection(String id) => curatedSeedIds.contains(id);

/// Curated seeds, all tag collections, with stable ids.
final List<CollectionEntry> seedCollections = List.unmodifiable(
  <CollectionEntry>[
    CollectionEntry(
      id: 'seed-art',
      name: 'Art',
      query: 'art',
      kinds: const [],
      coverAsset: seedArtCover,
      coverColors: seedCoverColors['seed-art']!,
      origin: CollectionOrigin.tag,
      createdAt: DateTime(2025, 1, 1),
    ),
    CollectionEntry(
      id: 'seed-nature',
      name: 'Nature',
      query: 'nature landscape',
      kinds: const [],
      coverAsset: seedNatureCover,
      coverColors: seedCoverColors['seed-nature']!,
      origin: CollectionOrigin.tag,
      createdAt: DateTime(2025, 1, 2),
    ),
    CollectionEntry(
      id: 'seed-abstract',
      name: 'Abstract',
      query: 'abstract',
      kinds: const [WallhavenCategory.general],
      coverAsset: seedAbstractCover,
      coverColors: seedCoverColors['seed-abstract']!,
      origin: CollectionOrigin.tag,
      createdAt: DateTime(2025, 1, 3),
    ),
    CollectionEntry(
      id: 'seed-minimal',
      name: 'Minimal',
      query: 'minimalist',
      kinds: const [],
      coverAsset: seedMinimalCover,
      coverColors: seedCoverColors['seed-minimal']!,
      origin: CollectionOrigin.tag,
      createdAt: DateTime(2025, 1, 4),
    ),
  ],
);

/// Restores missing curated collections (appended). Idempotent; existing
/// rows are never rewritten. Runs at startup before state is published.
Future<void> reconcileCollections(CollectionsRepository repository) async {
  final existing = await repository.getAll();
  final present = {for (final entry in existing) entry.id};
  final missing = [
    for (final seed in seedCollections)
      if (!present.contains(seed.id)) seed,
  ];
  if (missing.isNotEmpty) {
    await repository.addAll(missing);
  }
}
