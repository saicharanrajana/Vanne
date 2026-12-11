import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/collections/collection_entry.dart';
import '../../../../shared/widgets/app_snack.dart';
import '../../application/collections_controller.dart';
import 'collection_card.dart';

/// Reorderable grid. Stateful for drag state. Reordering is local while
/// dragging and persisted once on drop; a failed write snaps back.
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

  /// Pending drag order; null means use the persisted order.
  List<String>? _dragOrder;

  String? _draggingId;
  Offset? _pointerPosition;
  Size? _draggedCardSize;
  EdgeDraggingAutoScroller? _autoScroller;

  /// One key per card, to find the card under the pointer while the
  /// auto-scroller moves content (the drag avatar itself never moves).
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
      _pointerPosition = null;
    });
    if (order == null) return;
    await _persistOrder(order);
  }

  /// Moves the lifted card to [targetId]'s slot (after if it was above,
  /// before if below), pushing neighbours rather than swapping.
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
    _pointerPosition = globalPosition;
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

  /// After auto-scroll, recomputes the card under the pointer so a long
  /// drag keeps reordering while the grid scrolls.
  void _reorderUnderPointer() {
    final pointer = _pointerPosition;
    if (pointer == null || _draggingId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pointer = _pointerPosition;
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
    // Drop keys for rows that no longer exist.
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
        itemBuilder: (context, index) {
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
            builder: (context, candidate, rejected) =>
                LongPressDraggable<String>(
                  data: id,
                  dragAnchorStrategy: pointerDragAnchorStrategy,
                  hapticFeedbackOnStart: false,
                  // Key-free preview copy: the original is still in the grid,
                  // so sharing a key would duplicate it.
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

/// Lifted drag preview: slightly grown, to read as holding the card.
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
