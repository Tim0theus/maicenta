import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import 'motion.dart';

/// Height of a window's title bar, by which it is moved.
const double floatingWindowTitleHeight = 36;

/// The smallest a window can be made.
const Size floatingWindowMinSize = Size(360, 240);

/// How much of a window stays inside the host when it is moved away, so it
/// can always be grabbed again.
const double _visibleWhenMovedAway = 120;
const double _resizeHandle = 6;
const double _cascadeStep = 28;

/// Opens [builder] in a window that floats above the workspace: it can be
/// moved, resized, maximized and minimized into the bar below the
/// workspace, and several can be open while the workspace stays usable.
///
/// Completes with what the content passes to [closeFloatingWindow] once the window
/// closes. Without a [FloatingWindowHost] above [context] the content opens
/// as a dialog, as before. A window with the [id] of an open one is not
/// opened twice: the open one comes to the front and this call completes
/// with `null`.
Future<T?> showFloatingWindow<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  required String title,
  required IconData icon,
  Size size = const Size(680, 620),
  String? id,
  required Future<T?> Function() fallback,
}) {
  final host = context.findAncestorStateOfType<FloatingWindowHostState>();
  if (host == null) return fallback();
  return host.open<T>(
    builder: builder,
    title: title,
    icon: icon,
    size: size,
    id: id,
  );
}

/// Closes the window [context] is in with [result], or pops the route of
/// a dialog when the content was opened as one.
void closeFloatingWindow<T>(BuildContext context, [T? result]) {
  final scope = FloatingWindowScope.maybeOf(context);
  if (scope == null) {
    Navigator.pop<T>(context, result);
  } else {
    scope.close(result);
  }
}

/// What the content of a floating window can ask of its window.
class FloatingWindowScope extends InheritedWidget {
  const FloatingWindowScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final FloatingWindowController controller;

  static FloatingWindowController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FloatingWindowScope>()
      ?.controller;

  @override
  bool updateShouldNotify(FloatingWindowScope oldWidget) =>
      controller != oldWidget.controller;
}

/// One open window; the content reaches it through [FloatingWindowScope].
class FloatingWindowController {
  FloatingWindowController._(this._host, this.id, String title, this.icon)
    : title = ValueNotifier(title);

  final FloatingWindowHostState _host;

  /// The caller's id for the window, such as `task:<id>`.
  final String? id;
  final ValueNotifier<String> title;
  final IconData icon;

  /// Buttons the content shows in the title bar, before its own buttons.
  final ValueNotifier<List<Widget>> actions = ValueNotifier(const []);
  final Completer<Object?> _result = Completer();

  /// What the close button, Escape and the bar below run instead of closing
  /// at once, such as asking whether to keep a draft.
  VoidCallback? onCloseRequested;

  /// Shows [text] in the title bar and in the bar below the workspace.
  void setTitle(String text) {
    if (title.value == text) return;
    // The content asks while it builds; the bars change after that frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_result.isCompleted) title.value = text;
    });
  }

  /// Shows [buttons] in the title bar, such as saving a draft.
  void setActions(List<Widget> buttons) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_result.isCompleted) actions.value = buttons;
    });
  }

  /// Closes the window with [result].
  void close([Object? result]) => _host._close(this, result);

  /// Closes the window the way its close button does.
  void requestClose() {
    final handler = onCloseRequested;
    if (handler == null) {
      close();
    } else {
      handler();
    }
  }
}

class _WindowEntry {
  _WindowEntry({
    required this.controller,
    required this.builder,
    required this.rect,
  });

  final FloatingWindowController controller;
  final WidgetBuilder builder;
  final GlobalKey contentKey = GlobalKey();
  Rect rect;
  bool minimized = false;
  bool maximized = false;

  /// Bumped when the window appears again, to play its entrance once more.
  int shown = 0;
}

/// Hosts floating windows above [child] and the bar of minimized windows
/// below it.
class FloatingWindowHost extends StatefulWidget {
  const FloatingWindowHost({super.key, required this.child});

  final Widget child;

  @override
  State<FloatingWindowHost> createState() => FloatingWindowHostState();
}

class FloatingWindowHostState extends State<FloatingWindowHost> {
  /// Open windows from back to front.
  final List<_WindowEntry> _windows = [];
  Size _area = Size.zero;

  /// How many windows are open, minimized ones included.
  int get windowCount => _windows.length;

  Future<T?> open<T>({
    required WidgetBuilder builder,
    required String title,
    required IconData icon,
    required Size size,
    String? id,
  }) {
    if (id != null) {
      for (final entry in _windows) {
        if (entry.controller.id == id) {
          _activate(entry);
          return Future.value();
        }
      }
    }
    final controller = FloatingWindowController._(this, id, title, icon);
    setState(() {
      _windows.add(
        _WindowEntry(
          controller: controller,
          builder: builder,
          rect: _initialRect(size),
        ),
      );
    });
    return controller._result.future.then((result) => result as T?);
  }

  /// Centered in the workspace, each further window a step lower right.
  Rect _initialRect(Size wanted) {
    final area = _area == Size.zero ? MediaQuery.sizeOf(context) : _area;
    final width = math.min(wanted.width, math.max(area.width - 32, 0.0));
    final height = math.min(wanted.height, math.max(area.height - 32, 0.0));
    final step = (_windows.length % 6) * _cascadeStep;
    final left = math.max(
      (area.width - width) / 2 + step - 2 * _cascadeStep,
      0,
    );
    final top = math.max(
      (area.height - height) / 2 + step - 2 * _cascadeStep,
      0,
    );
    return Rect.fromLTWH(left.toDouble(), top.toDouble(), width, height);
  }

  void _close(FloatingWindowController controller, Object? result) {
    final index = _windows.indexWhere(
      (entry) => entry.controller == controller,
    );
    if (index < 0) return;
    setState(() => _windows.removeAt(index));
    if (!controller._result.isCompleted) controller._result.complete(result);
    // The title outlives the frame that removes the window's bars.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.title.dispose();
      controller.actions.dispose();
    });
  }

  void _activate(_WindowEntry entry) {
    if (_windows.last == entry && !entry.minimized) return;
    setState(() {
      if (entry.minimized) {
        entry.minimized = false;
        entry.shown += 1;
      }
      _windows
        ..remove(entry)
        ..add(entry);
    });
  }

  void _minimize(_WindowEntry entry) => setState(() => entry.minimized = true);

  void _toggleMaximized(_WindowEntry entry) =>
      setState(() => entry.maximized = !entry.maximized);

  void _move(_WindowEntry entry, Offset delta) {
    setState(() {
      if (entry.maximized) {
        // Dragging a maximized window takes it back to its size, under the
        // pointer.
        entry.maximized = false;
        entry.rect = Rect.fromLTWH(
          math.max((_area.width - entry.rect.width) / 2, 0),
          0,
          entry.rect.width,
          entry.rect.height,
        );
      }
      entry.rect = entry.rect.shift(delta);
    });
  }

  void _resize(_WindowEntry entry, Alignment edge, Offset delta) {
    if (entry.maximized) return;
    setState(() {
      var Rect(:left, :top, :right, :bottom) = _placed(entry);
      if (edge.x < 0) {
        left = math.min(left + delta.dx, right - floatingWindowMinSize.width);
      } else if (edge.x > 0) {
        right = math.max(right + delta.dx, left + floatingWindowMinSize.width);
      }
      if (edge.y < 0) {
        top = math.min(
          math.max(top + delta.dy, 0),
          bottom - floatingWindowMinSize.height,
        );
      } else if (edge.y > 0) {
        bottom = math.max(
          bottom + delta.dy,
          top + floatingWindowMinSize.height,
        );
      }
      entry.rect = Rect.fromLTRB(left, top, right, bottom);
    });
  }

  /// Where [entry] shows: maximized it fills the workspace, otherwise it
  /// keeps its title bar within reach.
  Rect _placed(_WindowEntry entry) {
    if (entry.maximized) return Offset.zero & _area;
    final width = math.min(entry.rect.width, _area.width);
    final height = math.min(entry.rect.height, _area.height);
    final left = entry.rect.left
        .clamp(
          math.min(_visibleWhenMovedAway - width, 0.0),
          math.max(_area.width - _visibleWhenMovedAway, 0.0),
        )
        .toDouble();
    final top = entry.rect.top
        .clamp(0.0, math.max(_area.height - floatingWindowTitleHeight, 0.0))
        .toDouble();
    return Rect.fromLTWH(left, top, width, height);
  }

  @override
  void dispose() {
    for (final entry in _windows) {
      if (!entry.controller._result.isCompleted) {
        entry.controller._result.complete();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minimized = [
      for (final entry in _windows)
        if (entry.minimized) entry,
    ];
    final front = _windows.reversed
        .where((entry) => !entry.minimized)
        .firstOrNull;
    // Text in the title bars and the bar below takes its style from here.
    return Material(
      type: MaterialType.transparency,
      child: _layout(context, minimized, front),
    );
  }

  Widget _layout(
    BuildContext context,
    List<_WindowEntry> minimized,
    _WindowEntry? front,
  ) {
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              _area = constraints.biggest;
              return Stack(
                children: [
                  Positioned.fill(child: widget.child),
                  for (final entry in _windows)
                    _positioned(context, entry, active: entry == front),
                ],
              );
            },
          ),
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.fast),
          alignment: Alignment.topCenter,
          child: minimized.isEmpty
              ? const SizedBox(width: double.infinity)
              : _MinimizedBar(
                  windows: [for (final entry in minimized) entry.controller],
                  onRestore: (controller) => _activate(
                    _windows.firstWhere(
                      (entry) => entry.controller == controller,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _positioned(
    BuildContext context,
    _WindowEntry entry, {
    required bool active,
  }) {
    final rect = _placed(entry);
    return Positioned.fromRect(
      key: ObjectKey(entry),
      rect: rect,
      child: Offstage(
        offstage: entry.minimized,
        child: TickerMode(
          enabled: !entry.minimized,
          child: _FloatingWindow(
            controller: entry.controller,
            active: active,
            maximized: entry.maximized,
            shown: entry.shown,
            size: rect.size,
            onActivate: () => _activate(entry),
            onMinimize: () => _minimize(entry),
            onToggleMaximized: () => _toggleMaximized(entry),
            onMove: (delta) => _move(entry, delta),
            onResize: (edge, delta) => _resize(entry, edge, delta),
            child: KeyedSubtree(
              key: entry.contentKey,
              child: Builder(builder: entry.builder),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingWindow extends StatelessWidget {
  const _FloatingWindow({
    required this.controller,
    required this.active,
    required this.maximized,
    required this.shown,
    required this.size,
    required this.onActivate,
    required this.onMinimize,
    required this.onToggleMaximized,
    required this.onMove,
    required this.onResize,
    required this.child,
  });

  final FloatingWindowController controller;
  final bool active;
  final bool maximized;
  final int shown;
  final Size size;
  final VoidCallback onActivate;
  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximized;
  final ValueChanged<Offset> onMove;
  final void Function(Alignment edge, Offset delta) onResize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final colors = Theme.of(context).colorScheme;
    final contentSize = Size(
      size.width,
      math.max(size.height - floatingWindowTitleHeight, 0),
    );
    final window = AnimatedContainer(
      duration: Motion.of(context, Motion.fast),
      decoration: BoxDecoration(
        color: palette.window,
        borderRadius: BorderRadius.circular(maximized ? 0 : 8),
        border: Border.all(
          color: active
              ? colors.primary.withValues(alpha: 0.6)
              : palette.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: active ? 0.22 : 0.12),
            blurRadius: active ? 24 : 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _TitleBar(
            controller: controller,
            active: active,
            maximized: maximized,
            onMinimize: onMinimize,
            onToggleMaximized: onToggleMaximized,
            onMove: onMove,
          ),
          Expanded(
            child: MediaQuery(
              // Content that sizes itself by the screen sizes itself by the
              // window instead.
              data: MediaQuery.of(context).copyWith(size: contentSize),
              child: FloatingWindowScope(
                controller: controller,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape):
                        controller.requestClose,
                  },
                  child: FocusScope(child: Material(child: child)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Listener(
      onPointerDown: (_) => onActivate(),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(shown),
        tween: Tween(begin: 0, end: 1),
        duration: Motion.of(context, Motion.medium),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(scale: 0.96 + 0.04 * value, child: child),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: window),
            if (!maximized) ..._resizeHandles(),
          ],
        ),
      ),
    );
  }

  List<Widget> _resizeHandles() {
    Widget handle(
      Alignment edge,
      MouseCursor cursor, {
      double? left,
      double? top,
      double? right,
      double? bottom,
      double? width,
      double? height,
    }) => Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      width: width,
      height: height,
      child: MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          key: Key('floating-window-resize-${edge.x}-${edge.y}'),
          behavior: HitTestBehavior.translucent,
          onPanUpdate: (details) => onResize(edge, details.delta),
        ),
      ),
    );
    const corner = _resizeHandle * 2;
    return [
      handle(
        Alignment.centerLeft,
        SystemMouseCursors.resizeLeftRight,
        left: 0,
        top: corner,
        bottom: corner,
        width: _resizeHandle,
      ),
      handle(
        Alignment.centerRight,
        SystemMouseCursors.resizeLeftRight,
        right: 0,
        top: corner,
        bottom: corner,
        width: _resizeHandle,
      ),
      handle(
        Alignment.topCenter,
        SystemMouseCursors.resizeUpDown,
        top: 0,
        left: corner,
        right: corner,
        height: _resizeHandle / 2,
      ),
      handle(
        Alignment.bottomCenter,
        SystemMouseCursors.resizeUpDown,
        bottom: 0,
        left: corner,
        right: corner,
        height: _resizeHandle,
      ),
      handle(
        Alignment.topLeft,
        SystemMouseCursors.resizeUpLeftDownRight,
        left: 0,
        top: 0,
        width: corner,
        height: _resizeHandle,
      ),
      handle(
        Alignment.topRight,
        SystemMouseCursors.resizeUpRightDownLeft,
        right: 0,
        top: 0,
        width: corner,
        height: _resizeHandle,
      ),
      handle(
        Alignment.bottomLeft,
        SystemMouseCursors.resizeUpRightDownLeft,
        left: 0,
        bottom: 0,
        width: corner,
        height: corner,
      ),
      handle(
        Alignment.bottomRight,
        SystemMouseCursors.resizeUpLeftDownRight,
        right: 0,
        bottom: 0,
        width: corner,
        height: corner,
      ),
    ];
  }
}

class _TitleBar extends StatelessWidget {
  const _TitleBar({
    required this.controller,
    required this.active,
    required this.maximized,
    required this.onMinimize,
    required this.onToggleMaximized,
    required this.onMove,
  });

  final FloatingWindowController controller;
  final bool active;
  final bool maximized;
  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximized;
  final ValueChanged<Offset> onMove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final colors = Theme.of(context).colorScheme;
    final foreground = active ? colors.onSurface : palette.mutedText;
    return AnimatedContainer(
      key: const Key('floating-window-title'),
      duration: Motion.of(context, Motion.fast),
      height: floatingWindowTitleHeight,
      color: active ? colors.primary.withValues(alpha: 0.08) : palette.chrome,
      child: Row(
        children: [
          // Only the title moves the window, so the buttons answer a
          // click at once instead of waiting whether it becomes a double
          // click.
          Expanded(
            child: GestureDetector(
              key: const Key('floating-window-drag'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (details) => onMove(details.delta),
              onDoubleTap: onToggleMaximized,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Row(
                  children: [
                    Icon(
                      controller.icon,
                      size: 16,
                      color: active ? colors.primary : foreground,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ValueListenableBuilder<String>(
                        valueListenable: controller.title,
                        builder: (context, title, _) => Text(
                          title,
                          key: const Key('floating-window-title-text'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: foreground,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ValueListenableBuilder<List<Widget>>(
            valueListenable: controller.actions,
            builder: (context, actions, _) =>
                Row(mainAxisSize: MainAxisSize.min, children: actions),
          ),
          _TitleButton(
            key: const Key('floating-window-minimize'),
            icon: Icons.minimize,
            tooltip: l10n.windowMinimize,
            onPressed: onMinimize,
          ),
          _TitleButton(
            key: const Key('floating-window-maximize'),
            icon: maximized ? Icons.filter_none : Icons.crop_square,
            tooltip: maximized ? l10n.windowRestore : l10n.windowMaximize,
            onPressed: onToggleMaximized,
          ),
          _TitleButton(
            key: const Key('floating-window-close'),
            icon: Icons.close,
            tooltip: l10n.windowClose,
            onPressed: controller.requestClose,
            danger: true,
          ),
        ],
      ),
    );
  }
}

/// A button of the title bar that lights up under the pointer; the close
/// button turns red like a destructive action.
class _TitleButton extends StatefulWidget {
  const _TitleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.danger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool danger;

  @override
  State<_TitleButton> createState() => _TitleButtonState();
}

class _TitleButtonState extends State<_TitleButton> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final hoverColor = widget.danger ? palette.danger : palette.subtle;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            width: 42,
            height: floatingWindowTitleHeight,
            color: hovered ? hoverColor : Colors.transparent,
            child: Icon(
              widget.icon,
              size: 16,
              color: hovered && widget.danger ? Colors.white : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// The minimized windows, below the workspace; a click brings one back.
class _MinimizedBar extends StatelessWidget {
  const _MinimizedBar({required this.windows, required this.onRestore});

  final List<FloatingWindowController> windows;
  final ValueChanged<FloatingWindowController> onRestore;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    return Container(
      key: const Key('floating-window-bar'),
      height: 40,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: palette.chrome,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: windows.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) => _MinimizedWindow(
          controller: windows[index],
          onRestore: () => onRestore(windows[index]),
        ),
      ),
    );
  }
}

class _MinimizedWindow extends StatefulWidget {
  const _MinimizedWindow({required this.controller, required this.onRestore});

  final FloatingWindowController controller;
  final VoidCallback onRestore;

  @override
  State<_MinimizedWindow> createState() => _MinimizedWindowState();
}

class _MinimizedWindowState extends State<_MinimizedWindow> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder<String>(
      valueListenable: widget.controller.title,
      builder: (context, title, _) => Tooltip(
        message: l10n.windowShow(title),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => hovered = true),
          onExit: (_) => setState(() => hovered = false),
          child: GestureDetector(
            key: Key('floating-window-bar-$title'),
            onTap: widget.onRestore,
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.fast),
              constraints: const BoxConstraints(maxWidth: 240),
              padding: const EdgeInsets.only(left: 10, right: 2),
              decoration: BoxDecoration(
                color: hovered ? palette.selected : palette.window,
                border: Border.all(
                  color: hovered ? colors.primary : palette.border,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.controller.icon, size: 15, color: colors.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  IconButton(
                    key: Key('floating-window-bar-close-$title'),
                    tooltip: l10n.windowClose,
                    visualDensity: VisualDensity.compact,
                    iconSize: 14,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 26,
                      height: 26,
                    ),
                    icon: const Icon(Icons.close),
                    hoverColor: palette.danger.withValues(alpha: 0.15),
                    onPressed: widget.controller.requestClose,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
