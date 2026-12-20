import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../../app/theme/app_shapes.dart';
import '../../../../core/collections/collection_entry.dart';
import '../../../../core/collections/seed_collections.dart';
import '../../../../core/domain/feed_filter.dart';
import '../../../../shared/utils/color_display.dart';
import '../../../../shared/utils/collection_display.dart';
import '../../../../shared/utils/hex_color.dart';
import '../../../../shared/widgets/smart_network_image.dart';
import '../../../../shared/widgets/cover_label.dart';

/// Geometry shared by the two Search filter carousels.
abstract final class SearchFilterCarouselSpec {
  /// Gutter matching the bar and headings.
  static const double gutter = 16;

  /// Card size, wider than tall.
  static const double cardWidth = 148;
  static const double cardHeight = 104;

  /// Gap between cards.
  static const double gap = 6;

  /// Card plus trailing gap (carousel item extent).
  static const double itemExtent = cardWidth + gap;

  static const double radius = AppShapes.largeIncreased;

  /// Selection stroke, painted inside so size/gaps never change.
  static const double selectionWidth = 3;

  /// Card height plus the carousel's 8dp padding above and below.
  static const double height = cardHeight + 16;
}

/// Heading above a Search filter carousel.
final class SearchFilterHeading extends StatelessWidget {
  final String text;

  const SearchFilterHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: SearchFilterCarouselSpec.gutter,
      ),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          letterSpacing: 0,
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}

/// Colour filter row: saved colour collections first, then swatches.
/// Single-select (tap another replaces, tap again clears).
final class SearchColorCarousel extends StatelessWidget {
  final Set<FeedColor> selected;
  final ValueChanged<FeedColor> onToggle;

  /// Saved colour collections leading the row.
  final List<CollectionEntry> entries;

  /// Applied colour collection id, or null.
  final String? selectedCollectionId;
  final ValueChanged<CollectionEntry> onToggleCollection;

  const SearchColorCarousel({
    super.key,
    required this.selected,
    required this.onToggle,
    this.entries = const [],
    this.selectedCollectionId,
    required this.onToggleCollection,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _FilterCarousel(
      rowKey: 'search-color-carousel',
      colorRow: true,
      cards: [
        // Skip a saved colour with no parseable hex (no swatch to show).
        for (final entry in entries)
          if (_swatchFor(entry) case final Color swatch)
            _collectionCard(entry, swatch, scheme),
        for (final color in FeedColor.values) _colorCard(color, scheme),
      ],
    );
  }

  /// Saved colour for a collection card, or null when none can be shown.
  static Color? _swatchFor(CollectionEntry entry) {
    if (entry.colors.isEmpty) return null;
    return parseHexColor(entry.colors.first);
  }

  _FilterCardSpec _colorCard(FeedColor color, ColorScheme scheme) {
    final swatch = Color(color.colorValue);
    // Saved RGB background; readable label; gentler selection stroke.
    final label = ColorDisplay.onColorFor(swatch);
    final isSelected = selected.contains(color);
    return _FilterCardSpec(
      key: ValueKey('search-color-${color.name}'),
      label: color.label,
      semantics:
          'Filter by color ${color.label}${isSelected ? ', selected' : ''}',
      selected: isSelected,
      ringColor: scheme.onSurface,
      // Label tint keeps white/black cards visible without a fixed outline.
      checkColor: label,
      background: ColoredBox(color: swatch),
      onTap: () => onToggle(color),
    );
  }

  /// Saved colour collection as a colour card.
  _FilterCardSpec _collectionCard(
    CollectionEntry entry,
    Color swatch,
    ColorScheme scheme,
  ) {
    final label = ColorDisplay.onColorFor(swatch);
    final isSelected = entry.id == selectedCollectionId;
    final title = CollectionDisplay.titleFor(entry);
    return _FilterCardSpec(
      key: ValueKey('search-color-collection-${entry.id}'),
      label: title,
      semantics: 'Collection $title${isSelected ? ', selected' : ''}',
      selected: isSelected,
      ringColor: scheme.onSurface,
      checkColor: label,
      background: ColoredBox(color: swatch),
      onTap: () => onToggleCollection(entry),
    );
  }
}

/// Saved tag-collection row. Caller lists only tag collections and
/// hides the section when the list is empty.
final class SearchTagCollectionCarousel extends StatelessWidget {
  final List<CollectionEntry> entries;
  final String? selectedId;
  final ValueChanged<CollectionEntry> onToggle;

  const SearchTagCollectionCarousel({
    super.key,
    required this.entries,
    required this.selectedId,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _FilterCarousel(
      rowKey: 'search-tag-carousel',
      cards: [for (final entry in entries) _tagCard(entry, scheme: scheme)],
    );
  }

  _FilterCardSpec _tagCard(
    CollectionEntry entry, {
    required ColorScheme scheme,
  }) {
    final coverAsset = entry.coverAsset ?? seedCoverAssets[entry.id];
    final coverUrl = entry.coverUrl;
    final hasCover = coverAsset != null || coverUrl != null;
    // Saved palette tints the selection stroke; no palette: neutral outline.
    final palette = coverPaletteFor(entry);
    final swatch = palette.isEmpty ? null : parseHexColor(palette.first);
    final isSelected = entry.id == selectedId;
    return _FilterCardSpec(
      key: ValueKey('search-tag-${entry.id}'),
      label: entry.displayName,
      semantics:
          'Collection ${entry.displayName}${isSelected ? ', selected' : ''}',
      selected: isSelected,
      ringColor: swatch == null
          ? scheme.outline
          : ColorDisplay.selectionColorFor(
              swatch,
              brightness: scheme.brightness,
            ),
      coverSeed: swatch,
      // Cover's dominant colour as base, so a loading/failed cover still
      // reads as a card.
      background: ColoredBox(
        color: swatch ?? scheme.secondaryContainer,
        child: hasCover
            ? _cover(entry, coverAsset: coverAsset, coverUrl: coverUrl)
            : null,
      ),
      onTap: () => onToggle(entry),
    );
  }

  Widget _cover(CollectionEntry entry, {String? coverAsset, String? coverUrl}) {
    final key = ValueKey('search-tag-cover-${entry.id}');
    final asset = coverAsset;
    if (asset != null) {
      return Image.asset(
        asset,
        key: key,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }
    return SmartNetworkImage(
      coverUrl!,
      key: key,
      fit: BoxFit.cover,
      memCacheWidth: 400,
    );
  }
}

/// One carousel card, described independently of the carousel shell.
final class _FilterCardSpec {
  final Key key;
  final String label;
  final String semantics;
  final bool selected;
  final Color ringColor;
  final Color? checkColor;
  final Color? coverSeed;
  final Widget background;
  final VoidCallback onTap;

  const _FilterCardSpec({
    required this.key,
    required this.label,
    required this.semantics,
    required this.selected,
    required this.ringColor,
    this.checkColor,
    this.coverSeed,
    required this.background,
    required this.onTap,
  });
}

/// Shared carousel shell for both rows (stock [M3ECarousel]).
final class _FilterCarousel extends StatefulWidget {
  final String rowKey;
  final List<_FilterCardSpec> cards;

  final bool colorRow;
  const _FilterCarousel({
    required this.rowKey,
    required this.cards,
    this.colorRow = false,
  });

  @override
  State<_FilterCarousel> createState() => _FilterCarouselState();
}

final class _FilterCarouselState extends State<_FilterCarousel> {
  final Map<Key, GlobalKey> _cardBounds = {};
  Key? _pressedCard;
  Offset? _pointerOrigin;

  GlobalKey _keyFor(Key key) => _cardBounds.putIfAbsent(key, GlobalKey.new);

  void _onPointerDown(PointerDownEvent event) {
    _pointerOrigin = event.position;
    Key? pressed;
    for (final entry in _cardBounds.entries) {
      final renderObject = entry.value.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) continue;
      final bounds =
          renderObject.localToGlobal(Offset.zero) & renderObject.size;
      if (bounds.contains(event.position)) {
        pressed = entry.key;
        break;
      }
    }
    if (pressed != _pressedCard) setState(() => _pressedCard = pressed);
  }

  void _onPointerMove(PointerMoveEvent event) {
    final origin = _pointerOrigin;
    if (origin != null && (event.position - origin).distance > 8) {
      _clearPressed();
    }
  }

  void _clearPressed() {
    _pointerOrigin = null;
    if (_pressedCard == null) return;
    setState(() => _pressedCard = null);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cards.isEmpty) return const SizedBox.shrink();
    final visibleKeys = widget.cards.map((card) => card.key).toSet();
    _cardBounds.removeWhere((key, _) => !visibleKeys.contains(key));
    final colors = widget.colorRow;
    final labelHeight = MediaQuery.textScalerOf(context).scale(12) * 1.3;
    return Padding(
      key: ValueKey(widget.rowKey),
      padding: const EdgeInsetsDirectional.only(
        start: SearchFilterCarouselSpec.gutter,
      ),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: (_) => _clearPressed(),
        onPointerCancel: (_) => _clearPressed(),
        child: M3ECarousel(
          height: colors ? 80 + labelHeight : SearchFilterCarouselSpec.height,
          type: M3ECarouselType.uncontained,
          freeScroll: true,
          uncontainedItemExtent: colors
              ? 64
              : SearchFilterCarouselSpec.itemExtent,
          // Reserve the full circular outline even at the carousel edge.
          uncontainedShrinkExtent: colors ? 62 : 96,
          itemPadding: const EdgeInsetsDirectional.only(
            end: SearchFilterCarouselSpec.gap,
          ),
          childElementBorderRadius: colors
              ? 0
              : SearchFilterCarouselSpec.radius,
          fixedPulseDelta: 0,
          haptic: M3EHapticFeedback.light,
          // Row tap handler exists only so the carousel fires its haptic;
          // per-card actions live on each item.
          onTap: (_) {},
          children: [
            for (final card in widget.cards)
              M3ECarouselItem(
                image: KeyedSubtree(
                  key: _keyFor(card.key),
                  child: _FilterCard(
                    card: card,
                    pressed: _pressedCard == card.key,
                  ),
                ),
                semanticLabel: card.semantics,
                onTap: card.onTap,
              ),
          ],
        ),
      ),
    );
  }
}

/// Card visual: background, scrim, selection stroke. Moves/shrinks as
/// one surface with the carousel's animated item extent.
final class _FilterCard extends StatelessWidget {
  final _FilterCardSpec card;
  final bool pressed;

  const _FilterCard({required this.card, required this.pressed});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(SearchFilterCarouselSpec.radius);
    final checkColor = card.checkColor;
    return Transform.scale(
      key: pressed ? ValueKey('search-filter-pressed-${card.label}') : null,
      scale: pressed ? 0.97 : 1,
      child: checkColor != null
          ? Column(
              key: card.key,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension: 56,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: card.selected
                          ? Border.all(color: card.ringColor, width: 2.5)
                          : null,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ClipOval(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            card.background,
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: checkColor.withValues(alpha: .28),
                                ),
                              ),
                            ),
                            if (card.selected)
                              Icon(
                                PhosphorIconsBold.check,
                                color: checkColor,
                                size: 22,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    card.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      height: 1.2,
                      fontWeight: card.selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            )
          : ClipRRect(
              borderRadius: radius,
              child: Stack(
                key: card.key,
                fit: StackFit.expand,
                children: [
                  card.background,
                  coverFade,
                  PositionedDirectional(
                    start: 8,
                    end: 8,
                    bottom: 8,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: CoverLabel(
                        card.label,
                        scheme: coverLabelScheme(context, card.coverSeed),
                      ),
                    ),
                  ),
                  if (card.selected) ...[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: card.ringColor,
                          width: SearchFilterCarouselSpec.selectionWidth,
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 8,
                      end: 8,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: Icon(
                          PhosphorIconsBold.check,
                          size: 16,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
