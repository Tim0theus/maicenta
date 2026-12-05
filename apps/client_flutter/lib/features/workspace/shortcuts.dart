import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';

/// Keyboard commands of the main window.
///
/// macOS follows Apple Mail (⌘R, ⇧⌘R, ⇧⌘F, ⌫); Windows and Linux follow
/// Outlook (Ctrl+R, Ctrl+Shift+R, Ctrl+F, Del, F9, Insert).
enum WorkspaceShortcut {
  newItem,
  reply,
  replyAll,
  forward,
  delete,
  toggleFlag,
  synchronize,
}

bool get _mac => defaultTargetPlatform == TargetPlatform.macOS;

/// Every key combination that triggers [shortcut] on this platform.
List<SingleActivator> shortcutActivators(WorkspaceShortcut shortcut) {
  final mac = _mac;
  SingleActivator primary(LogicalKeyboardKey key, {bool shift = false}) =>
      SingleActivator(key, meta: mac, control: !mac, shift: shift);
  return switch (shortcut) {
    WorkspaceShortcut.newItem => [primary(LogicalKeyboardKey.keyN)],
    WorkspaceShortcut.reply => [primary(LogicalKeyboardKey.keyR)],
    WorkspaceShortcut.replyAll => [
      primary(LogicalKeyboardKey.keyR, shift: true),
    ],
    WorkspaceShortcut.forward => [
      mac
          ? primary(LogicalKeyboardKey.keyF, shift: true)
          : primary(LogicalKeyboardKey.keyF),
    ],
    WorkspaceShortcut.delete => [
      if (mac) const SingleActivator(LogicalKeyboardKey.backspace),
      const SingleActivator(LogicalKeyboardKey.delete),
    ],
    WorkspaceShortcut.toggleFlag => [
      mac
          ? primary(LogicalKeyboardKey.keyL, shift: true)
          : const SingleActivator(LogicalKeyboardKey.insert),
    ],
    WorkspaceShortcut.synchronize => [
      const SingleActivator(LogicalKeyboardKey.f9),
      if (mac) primary(LogicalKeyboardKey.keyN, shift: true),
    ],
  };
}

/// The first key combination of [shortcut] as it is printed on the keys,
/// e.g. "⇧⌘R" on macOS or "Strg+Umschalt+R" in German elsewhere.
String shortcutLabel(BuildContext context, WorkspaceShortcut shortcut) {
  final activator = shortcutActivators(shortcut).first;
  final l10n = context.l10n;
  final key = switch (activator.trigger) {
    LogicalKeyboardKey.backspace => '⌫',
    LogicalKeyboardKey.delete => _mac ? '⌦' : l10n.shortcutKeyDelete,
    LogicalKeyboardKey.insert => l10n.shortcutKeyInsert,
    final other => other.keyLabel.toUpperCase(),
  };
  if (_mac) {
    return [
      if (activator.control) '⌃',
      if (activator.alt) '⌥',
      if (activator.shift) '⇧',
      if (activator.meta) '⌘',
      key,
    ].join();
  }
  return [
    if (activator.control) l10n.shortcutKeyControl,
    if (activator.alt) 'Alt',
    if (activator.shift) l10n.shortcutKeyShift,
    key,
  ].join('+');
}

/// "[label] ([shortcut])" for tooltips.
String withShortcut(
  BuildContext context,
  String label,
  WorkspaceShortcut shortcut,
) => '$label (${shortcutLabel(context, shortcut)})';

class _WorkspaceIntent extends Intent {
  const _WorkspaceIntent(this.shortcut, {required this.plainKey});

  final WorkspaceShortcut shortcut;

  /// A key without Ctrl or ⌘, such as Delete; text fields keep those.
  final bool plainKey;
}

class _WorkspaceAction extends Action<_WorkspaceIntent> {
  _WorkspaceAction(this.onShortcut);

  final ValueChanged<WorkspaceShortcut> onShortcut;

  /// Whether the keyboard focus is in a text field.
  static bool get _typing {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    return context.widget is EditableText ||
        context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  // A disabled action lets the key through, so Delete and Backspace keep
  // editing the search field instead of deleting the selected mail.
  @override
  bool isEnabled(_WorkspaceIntent intent) => !(intent.plainKey && _typing);

  @override
  Object? invoke(_WorkspaceIntent intent) {
    onShortcut(intent.shortcut);
    return null;
  }
}

/// Binds the [WorkspaceShortcut]s for everything below it.
class WorkspaceShortcuts extends StatefulWidget {
  const WorkspaceShortcuts({
    super.key,
    required this.onShortcut,
    required this.child,
  });

  final ValueChanged<WorkspaceShortcut> onShortcut;
  final Widget child;

  @override
  State<WorkspaceShortcuts> createState() => _WorkspaceShortcutsState();
}

class _WorkspaceShortcutsState extends State<WorkspaceShortcuts> {
  late final action = _WorkspaceAction(
    (shortcut) => widget.onShortcut(shortcut),
  );

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        for (final shortcut in WorkspaceShortcut.values)
          for (final activator in shortcutActivators(shortcut))
            activator: _WorkspaceIntent(
              shortcut,
              plainKey: !activator.control && !activator.meta,
            ),
      },
      child: Actions(actions: {_WorkspaceIntent: action}, child: widget.child),
    );
  }
}
