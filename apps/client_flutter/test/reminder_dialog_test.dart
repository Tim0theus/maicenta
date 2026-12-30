import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/reminders/reminder_dialog.dart';
import 'package:maicenta/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

ReminderEntry _entry(String id) => ReminderEntry(
  id: id,
  itemId: id,
  kind: ReminderKind.task,
  title: 'Task $id',
  detail: 'Due',
  dueAt: DateTime(2026, 12, 30, 15, 30),
);

void main() {
  /// Opens the reminder window above a page; saving waits for [saved].
  Future<void> open(
    WidgetTester tester,
    List<ReminderEntry> entries,
    Future<void> saved,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showReminderDialog(
              context,
              entries: entries,
              onDismiss: (_) => saved,
              onSnooze: (_, _) {},
              onOpen: (_) {},
            ),
            child: const Text('workspace'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('workspace'));
    await tester.pumpAndSettle();
  }

  // Saving takes a moment, so a second click still reaches the window.
  for (final (name, buttons) in [
    ('dismissing one twice', ['reminder-dismiss-a', 'reminder-dismiss-a']),
    ('dismissing all twice', ['reminder-dismiss-all', 'reminder-dismiss-all']),
    (
      'dismissing one, then all',
      ['reminder-dismiss-a', 'reminder-dismiss-all'],
    ),
    (
      'dismissing all, then hiding',
      ['reminder-dismiss-all', 'reminder-hide-all'],
    ),
  ]) {
    testWidgets('$name closes only the reminder window', (tester) async {
      final saved = Completer<void>();
      await open(tester, [_entry('a')], saved.future);
      for (final button in buttons) {
        await tester.tap(find.byKey(Key(button)));
      }
      saved.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminder-dialog')), findsNothing);
      expect(find.text('workspace'), findsOneWidget);
    });
  }
}
