import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/collections/collection_entry.dart';
import '../../../../shared/widgets/app_snack.dart';
import '../../application/collections_controller.dart';
import 'collection_card.dart';

/// The reorderable grid itself.
///
/// A [StatefulWidget] (not a plain sliver) because the drag has cross-item
/// state: the pending order, the card currently lifted, the last pointer
/// position, and the auto-scroller. It renders exactly one sliver, so it can
/// sit directly in [CustomScrollView.slivers].
///
/// Reordering is local while the finger is down — the grid rebuilds in the
/// pending order, which is what the user sees — and is persisted once, on
/// drop. A failed write rolls back inside the controller, so the grid snaps
/// back to the stored order and a snackbar explains why.
final class CollectionsGridSliver extends StatefulWidget {
  final List<CollectionEntry> entries;
  final CollectionsController controller;
  final ValueChanged<String> onOpenCollection;

  const CollectionsGridSliver({
    super.key,
    required this.entries,
    required this.controller,
    required this.onOpenCollection,
  });

  @override
  State<CollectionsGridSliver> createState() => _CollectionsGridSliverState();
}

final class _CollectionsGridSliverState extends State<CollectionsGridSliver> {
  static const int _crossAxisCount = 2;

  /// Pending order while a drag is in flight; `null` means "use the
  /// controller's persisted order".
  List<String>? _dragOrder;

  String? _draggingId;
  Offset? _pointer;
  Size? _draggedCardSize;
  EdgeDraggingAutoScroller? _autoScroller;

  /// One key per card, so a card can be located under the pointer even while
  /// the auto-scroller is moving content (the drag avatar itself never moves,
  /// so [DragTarget] callbacks alone cannot notice that).
  final Map<String, GlobalKey> _cardKeys = {};

  GlobalKey _keyFor(String id) =>
      _cardKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'collection-$id'));

  @override
  void dispose() {
    _autoScroller?.stopAutoScroll();
    super.dispose();
  }

  List<String> get _order =>
      _dragOrder ?? [for (final entry in widget.entries) entry.id];

  void _beginDrag(String id) {
    M3EHaptics.trigger(M3EHapticFeedback.medium);
    final box = _cardKeys[id]?.currentContext?.findRenderObject();
    setState(() {
      _draggingId = id;
      _dragOrder = _order;
      _draggedCardSize = box is RenderBox && box.hasSize ? box.size : null;
    });
  }

  Future<void> _endDrag() async {
    final order = _dragOrder;
    if (_draggingId == null) return;
    _autoScroller?.stopAutoScroll();
    setState(() {
      _draggingId = null;
      _dragOrder = null;
      _pointer = null;
    });
    if (order == null) return;
    await _persistOrder(order);
  }

  /// Moves the lifted card to [targetId]'s slot.
  ///
  /// Standard move semantics: the dragged card lands *after* a target it was
  /// above, and *before* one it was below, which is what makes a drag feel
  /// like it is pushing the grid rather than swapping neighbours.
  void _moveOver(String targetId) {
    final draggingId = _draggingId;
    if (draggingId == null || draggingId == targetId) return;
    final order = List<String>.from(_order);
    final from = order.indexOf(draggingId);
    final to = order.indexOf(targetId);
    if (from < 0 || to < 0 || from == to) return;
    order.removeAt(from);
    order.insert(to.clamp(0, order.length), draggingId);
    if (listEquals(order, _order)) return;
    setState(() => _dragOrder = order);
  }

  Future<void> _persistOrder(List<String> order) async {
    final stored = [for (final entry in widget.entries) entry.id];
    if (listEquals(order, stored)) return;
    final persisted = await widget.controller.reorder(order);
    if (persisted) return;
    AppSnack.showRoot(
      'Couldn’t save the new order. Please try again.',
      type: AppSnackType.error,
    );
  }

  Future<void> _moveToEdge(String id, {required bool toStart}) async {
    final order = List<String>.from(_order)..remove(id);
    if (toStart) {
      order.insert(0, id);
    } else {
      order.add(id);
    }
    M3EHaptics.trigger(M3EHapticFeedback.light);
    setState(() => _dragOrder = null);
    await _persistOrder(order);
  }

  void _trackPointer(Offset globalPosition) {
    _pointer = globalPosition;
    _startAutoScroll(globalPosition);
  }

  void _startAutoScroll(Offset globalPosition) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    final scroller = _autoScroller ??= EdgeDraggingAutoScroller(
      scrollable,
      velocityScalar: 20,
      onScrollViewScrolled: _reorderUnderPointer,
    );
    scroller.startAutoScrollIfNecessary(
      Rect.fromCenter(center: globalPosition, width: 1, height: 1),
    );
  }

  /// After an auto-scroll step, the card under the finger has changed even
  /// though no new pointer event arrived. Recompute it from the rendered
  /// cards so a long drag keeps reordering while the grid scrolls.
  void _reorderUnderPointer() {
    final pointer = _pointer;
    if (pointer == null || _draggingId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pointer = _pointer;
      if (!mounted || pointer == null || _draggingId == null) return;
      final targetId = _cardIdAt(pointer);
      if (targetId != null) _moveOver(targetId);
    });
  }

  String? _cardIdAt(Offset globalPosition) {
    for (final entry in _cardKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.contains(globalPosition)) return entry.key;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final byId = {for (final entry in widget.entries) entry.id: entry};
    // Keys for rows that no longer exist would otherwise accumulate for the
    // lifetime of the tab, which stays mounted.
    if (_cardKeys.length > byId.length) {
      _cardKeys.removeWhere((id, _) => !byId.containsKey(id));
    }
    final ids = _order.where(byId.containsKey).toList(growable: false);
    if (ids.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());

    final dragging = _draggingId;

    return SliverPadding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _crossAxisCount,
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing: AppSpacing.md,
          childAspectRatio: 1,
        ),
        itemCount: ids.length,
        itemBuilder: (ctx, index) {
          final id = ids[index];
          final entry = byId[id]!;
          final card = KeyedSubtree(
            key: _keyFor(id),
            child: CollectionCard(
              key: ValueKey('collection-${entry.id}'),
              entry: entry,
              onTap: () {
                if (dragging != null) return;
                widget.onOpenCollection(entry.id);
              },
              onMoveToStart: index == 0
                  ? null
                  : () => _moveToEdge(entry.id, toStart: true),
              onMoveToEnd: index == ids.length - 1
                  ? null
                  : () => _moveToEdge(entry.id, toStart: false),
            ),
          );

          if (ids.length < 2) return card;

          return DragTarget<String>(
            onWillAcceptWithDetails: (details) {
              if (details.data == id) return false;
              _trackPointer(details.offset);
              _moveOver(id);
              return true;
            },
            onMove: (details) => _trackPointer(details.offset),
            builder: (context, candidate, rejected) => LongPressDraggable<String>(
              data: id,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              hapticFeedbackOnStart: false,
              // The preview is a key-free copy of the card: the lifted card
              // is mounted in the overlay while its original is still in the
              // grid, so sharing keys (or a GlobalKey) would be a duplicate.
              feedback: CollectionDragPreview(
                size: _draggedCardSize,
                child: CollectionCard(
                  entry: entry,
                  preview: true,
                  onTap: () {},
                  onMoveToStart: null,
                  onMoveToEnd: null,
                ),
              ),
              childWhenDragging: AbsorbPointer(
                child: Opacity(opacity: 0.35, child: card),
              ),
              onDragStarted: () => _beginDrag(id),
              onDragEnd: (_) => _endDrag(),
              onDraggableCanceled: (_, _) => _endDrag(),
              child: card,
            ),
          );
        },
      ),
    );
  }
}

/// The lifted card: slightly grown and floating, so the grid reads as
/// "holding a card" rather than "the card vanished".
final class CollectionDragPreview extends StatelessWidget {
  final Size? size;
  final Widget child;

  const CollectionDragPreview({
    super.key,
    required this.size,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: 1.04,
      child: SizedBox.fromSize(
        size: size ?? const Size.square(160),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}
