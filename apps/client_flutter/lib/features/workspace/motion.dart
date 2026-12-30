import 'package:material_ui/material_ui.dart';

/// Shared motion building blocks so the workspace animates consistently.
///
/// Durations stay short (150–250 ms) so the app feels responsive, and every
/// widget here falls back to an instant change when the system asks to
/// reduce motion.
abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 220);

  /// [duration], or zero when the system asks to reduce motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
      ? Duration.zero
      : duration;

  /// Layout for every [AnimatedSwitcher]: like the default one, but a child
  /// that returns while its earlier self still fades out replaces it.
  ///
  /// The default keeps both. They carry the same key (children without a key
  /// count as equal as well), which breaks the widget tree.
  static Widget switcherLayout(Widget? current, List<Widget> previous) {
    final children = <Key?, Widget>{};
    for (final child in [...previous, ?current]) {
      children.remove(child.key);
      children[child.key] = child;
    }
    return Stack(
      alignment: Alignment.center,
      children: children.values.toList(),
    );
  }
}

/// Opens a dialog that fades in and grows slightly into place.
///
/// Drop-in replacement for [showDialog] with the parameters this app uses.
Future<T?> showMaicentaDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (dialogContext) => PopIn(child: builder(dialogContext)),
  );
}

/// Closes the dialog [context] is in, with [result].
///
/// Unlike [Navigator.pop], which closes whatever is on top, this never
/// touches another page: a dialog stays mounted while it fades out, so a
/// double click or a late answer would otherwise close the workspace too.
void closeDialog(BuildContext context, [Object? result]) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}

/// Scales its child from 94 % to full size when it first appears; together
/// with a route's fade this gives dialogs a soft "pop" instead of a cut.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.94, end: 1),
      duration: Motion.of(context, Motion.medium),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}

/// Shows or hides [child] by sliding it open and closed vertically.
///
/// The child stays built while it closes, so the content folds away instead
/// of vanishing before the space shrinks.
class ExpandableSection extends StatefulWidget {
  const ExpandableSection({
    super.key,
    required this.expanded,
    required this.child,
  });

  final bool expanded;
  final Widget child;

  @override
  State<ExpandableSection> createState() => _ExpandableSectionState();
}

class _ExpandableSectionState extends State<ExpandableSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: Motion.medium,
    value: widget.expanded ? 1 : 0,
  );
  late final Animation<double> curve = CurvedAnimation(
    parent: controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didUpdateWidget(ExpandableSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    controller.duration = Motion.of(context, Motion.medium);
    if (widget.expanded) {
      controller.forward();
    } else {
      controller.reverse();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (context, child) {
        if (controller.isDismissed) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: curve.value,
            child: Opacity(opacity: curve.value, child: child),
          ),
        );
      },
    );
  }
}

/// A [ListView] whose rows slide out and fold away when they are removed,
/// e.g. after a mail was deleted or archived.
///
/// Only small removals animate. When most rows change at once, for example
/// after switching folders, the list updates instantly.
class AnimatedRemovalList<T extends Object> extends StatefulWidget {
  const AnimatedRemovalList({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    this.footer,
    this.view,
  });

  /// Identifies what the list shows, e.g. folder, search and filter. Rows
  /// that disappear because [view] changed are not deletions and vanish
  /// without animation.
  final Object? view;

  final List<T> items;
  final String Function(T item) idOf;

  /// Builds the row at [index] of [items].
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// Optional last row, such as a "load more" button.
  final Widget? footer;

  /// Removals larger than this are treated as a new list, not a deletion.
  static const maxAnimatedRemovals = 8;

  @override
  State<AnimatedRemovalList<T>> createState() => _AnimatedRemovalListState<T>();
}

class _Leaving<T extends Object> {
  _Leaving(this.item, this.controller);

  final T item;
  final AnimationController controller;
}

class _AnimatedRemovalListState<T extends Object>
    extends State<AnimatedRemovalList<T>>
    with TickerProviderStateMixin {
  /// Rows in display order: live items and rows that are still leaving.
  late List<Object> rows = [...widget.items];
  final Map<String, _Leaving<T>> leaving = {};

  @override
  void didUpdateWidget(AnimatedRemovalList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newIds = {for (final item in widget.items) widget.idOf(item)};
    final oldItems = oldWidget.items;
    final removed = [
      for (final item in oldItems)
        if (!newIds.contains(widget.idOf(item))) item,
    ];
    final added = widget.items.length - (oldItems.length - removed.length);
    final animate =
        removed.isNotEmpty &&
        removed.length <= AnimatedRemovalList.maxAnimatedRemovals &&
        added == 0 &&
        widget.view == oldWidget.view &&
        Motion.of(context, Motion.medium) != Duration.zero;
    if (!animate) {
      _dropLeaving();
      rows = [...widget.items];
      return;
    }
    for (final item in removed) {
      final id = widget.idOf(item);
      final controller = AnimationController(
        vsync: this,
        duration: Motion.medium,
        value: 1,
      );
      leaving[id] = _Leaving(item, controller);
      controller.reverse().whenCompleteOrCancel(() {
        if (!mounted || leaving[id]?.controller != controller) return;
        setState(() {
          leaving.remove(id)?.controller.dispose();
          rows.removeWhere((row) => row is _Leaving<T> && row.item == item);
        });
      });
    }
    _rebuildRows(oldItems);
  }

  /// Merges the live items with leaving rows at their previous positions.
  void _rebuildRows(List<T> oldItems) {
    final previousOrder = [
      for (final row in rows)
        row is _Leaving<T> ? widget.idOf(row.item) : widget.idOf(row as T),
    ];
    if (previousOrder.isEmpty) {
      previousOrder.addAll(oldItems.map(widget.idOf));
    }
    final live = {for (final item in widget.items) widget.idOf(item): item};
    final merged = <Object>[];
    final placed = <String>{};
    for (final id in previousOrder) {
      final item = live[id];
      if (item != null) {
        merged.add(item);
        placed.add(id);
      } else if (leaving[id] != null) {
        merged.add(leaving[id]!);
      }
    }
    for (final item in widget.items) {
      if (!placed.contains(widget.idOf(item))) merged.add(item);
    }
    rows = merged;
  }

  void _dropLeaving() {
    for (final entry in leaving.values) {
      entry.controller.dispose();
    }
    leaving.clear();
  }

  @override
  void dispose() {
    _dropLeaving();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final indexById = <String, int>{
      for (var index = 0; index < widget.items.length; index++)
        widget.idOf(widget.items[index]): index,
    };
    final footer = widget.footer;
    return ListView.builder(
      itemCount: rows.length + (footer == null ? 0 : 1),
      itemBuilder: (context, position) {
        if (position == rows.length) return footer!;
        final row = rows[position];
        if (row is _Leaving<T>) {
          final animation = CurvedAnimation(
            parent: row.controller,
            curve: Curves.easeInCubic,
          );
          return IgnorePointer(
            key: ValueKey('leaving-${widget.idOf(row.item)}'),
            child: SizeTransition(
              sizeFactor: animation,
              alignment: Alignment.topCenter,
              child: FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(-0.25, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: widget.itemBuilder(context, row.item, -1),
                ),
              ),
            ),
          );
        }
        final item = row as T;
        final id = widget.idOf(item);
        return KeyedSubtree(
          key: ValueKey(id),
          child: widget.itemBuilder(context, item, indexById[id]!),
        );
      },
    );
  }
}
