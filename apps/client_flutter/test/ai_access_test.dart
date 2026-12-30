import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/app_theme.dart';
import 'package:maicenta/features/ai_access/ai_access.dart';
import 'package:maicenta/features/mail/mail_data.dart';
import 'package:maicenta/main.dart';
import 'package:material_ui/material_ui.dart';

const _accounts = [
  AiAccessAccount(id: 'work', name: 'Arbeit', address: 'ich@example.org'),
  AiAccessAccount(id: 'personal', name: 'Lokale Ordner', address: ''),
];

Future<void> _openAiAccess(WidgetTester tester, AiAccessBackend backend) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaicentaApp(aiAccess: backend));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('ribbon-action-Optionen')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('options-ai-access')));
  await tester.pumpAndSettle();
}

/// The demo mail, read again from a profile in which an AI client moved
/// [movedId] away.
class _ChangedProfile extends DemoMailDataSource {
  _ChangedProfile(this.movedId);

  final String movedId;
  int reloads = 0;

  @override
  Future<WorkspaceDataSnapshot> reloadWorkspace() async {
    reloads += 1;
    return WorkspaceDataSnapshot(
      folders: demoFolders,
      favoriteFolderIds: favoriteFolderIds,
      messages: [
        for (final message in demoMessages)
          message.id == movedId
              ? message.copyWith(mailboxId: 'personal.archive')
              : message,
      ],
      calendarEvents: demoCalendarEvents,
      tasks: demoTasks,
      contacts: demoContacts,
      mailAccounts: const [],
      pendingMailOperations: 0,
      syncWarnings: const [],
    );
  }
}

Checkbox _checkbox(WidgetTester tester, String key) =>
    tester.widget<Checkbox>(find.byKey(Key(key)));

String _status(WidgetTester tester) => tester
    .widget<SelectableText>(find.byKey(const Key('ai-access-status')))
    .data!;

void main() {
  testWidgets('turns the AI access on, shares accounts and shows the setup', (
    tester,
  ) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final backend = MemoryAiAccessBackend(accounts: _accounts);
    await _openAiAccess(tester, backend);

    expect(_status(tester), 'Aus');
    expect(find.byKey(const Key('ai-access-disconnect')), findsNothing);
    expect(find.byKey(const Key('ai-access-setup-text')), findsNothing);

    await tester.tap(find.byKey(const Key('ai-access-toggle')));
    await tester.pumpAndSettle();
    expect(backend.enabled, isTrue);
    expect(backend.token, 'mct_demo1');
    expect(_status(tester), 'Bereit unter http://127.0.0.1:47823/mcp');
    expect(
      find.text('Noch kein Konto freigegeben: Die KI sieht keine Mails.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('ai-access-account-work')));
    await tester.pumpAndSettle();
    expect(backend.accountIds, {'work'});
    expect(
      find.text('Noch kein Konto freigegeben: Die KI sieht keine Mails.'),
      findsNothing,
    );

    // The token stays hidden on screen until asked for, but is copied whole.
    String setupText() => tester
        .widget<SelectableText>(find.byKey(const Key('ai-access-setup-text')))
        .data!;
    expect(setupText(), contains('url = "http://127.0.0.1:47823/mcp"'));
    expect(setupText(), isNot(contains('mct_demo1')));
    await tester.ensureVisible(find.byKey(const Key('ai-access-copy-setup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-copy-setup')));
    await tester.pump();
    expect(clipboard.single, contains('"Authorization" = "Bearer mct_demo1"'));
    await tester.pump(const Duration(seconds: 3));

    await tester.ensureVisible(find.text('Claude Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claude Code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('ai-access-token-visibility')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-token-visibility')));
    await tester.pumpAndSettle();
    expect(
      setupText(),
      'claude mcp add --transport http maicenta '
      'http://127.0.0.1:47823/mcp '
      '--header "Authorization: Bearer mct_demo1"',
    );

    await tester.ensureVisible(find.byKey(const Key('ai-access-renew-token')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-renew-token')));
    await tester.pumpAndSettle();
    expect(backend.token, 'mct_demo2');
    expect(setupText(), contains('mct_demo2'));

    // Disconnecting is a red, destructive action.
    final disconnect = find.byKey(const Key('ai-access-disconnect'));
    final palette = MaicentaPalette.of(tester.element(disconnect));
    final button = tester.widget<ButtonStyleButton>(disconnect);
    expect(button.style?.foregroundColor?.resolve({}), palette.danger);
    await tester.tap(disconnect);
    await tester.pumpAndSettle();
    expect(backend.enabled, isFalse);
    expect(backend.accountIds, {'work'});
    expect(_status(tester), 'Aus');
    expect(find.byKey(const Key('ai-access-disconnect')), findsNothing);
  });

  testWidgets('lets the user allow changes per shared account', (tester) async {
    final backend = MemoryAiAccessBackend(accounts: _accounts);
    await _openAiAccess(tester, backend);
    await tester.tap(find.byKey(const Key('ai-access-toggle')));
    await tester.pumpAndSettle();

    // Changes need reading: unshared accounts offer no rights.
    expect(_checkbox(tester, 'ai-access-mark-work').onChanged, isNull);
    await tester.tap(find.byKey(const Key('ai-access-account-work')));
    await tester.pumpAndSettle();
    expect(_checkbox(tester, 'ai-access-mark-work').onChanged, isNotNull);
    expect(_checkbox(tester, 'ai-access-mark-personal').onChanged, isNull);

    await tester.tap(find.byKey(const Key('ai-access-mark-work')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-drafts-work')));
    await tester.pumpAndSettle();
    expect(backend.rights[AiAccessRight.mark], {'work'});
    expect(backend.rights[AiAccessRight.move], isEmpty);
    expect(backend.rights[AiAccessRight.drafts], {'work'});
    expect(_checkbox(tester, 'ai-access-drafts-work').value, isTrue);

    expect(backend.fetchContent, isFalse);
    await tester.tap(find.byKey(const Key('ai-access-fetch')));
    await tester.pumpAndSettle();
    expect(backend.fetchContent, isTrue);

    // Taking back the sharing takes back every right.
    await tester.tap(find.byKey(const Key('ai-access-account-work')));
    await tester.pumpAndSettle();
    expect(backend.accountIds, isEmpty);
    expect(backend.rights.values.every((ids) => ids.isEmpty), isTrue);
    expect(_checkbox(tester, 'ai-access-mark-work').value, isFalse);
    expect(_checkbox(tester, 'ai-access-mark-work').onChanged, isNull);
  });

  testWidgets('lets the user share tasks step by step', (tester) async {
    final backend = MemoryAiAccessBackend(accounts: _accounts);
    await _openAiAccess(tester, backend);
    // Off until the user decides otherwise.
    expect(backend.tasks, AiTaskAccess.off);
    expect(find.text('Die KI sieht keine Aufgaben.'), findsOneWidget);

    for (final access in [AiTaskAccess.edit, AiTaskAccess.delete]) {
      final segment = find.byKey(Key('ai-access-tasks-${access.name}'));
      await tester.ensureVisible(segment);
      await tester.pumpAndSettle();
      await tester.tap(segment);
      await tester.pumpAndSettle();
      expect(backend.tasks, access);
    }
    // Deleting is for good and says so in red.
    final hint = tester.widget<Text>(
      find.textContaining('lassen sich nicht wiederherstellen'),
    );
    final palette = MaicentaPalette.of(
      tester.element(find.byKey(const Key('ai-access-tasks'))),
    );
    expect(hint.style?.color, palette.danger);

    // Other settings leave the choice alone.
    await tester.ensureVisible(find.byKey(const Key('ai-access-fetch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-fetch')));
    await tester.pumpAndSettle();
    expect(backend.tasks, AiTaskAccess.delete);
    expect(backend.enabled, isFalse);
  });

  testWidgets('shows at once what an AI client changed', (tester) async {
    final moved = demoMessages.firstWhere(
      (message) => message.mailboxId == 'personal.inbox',
    );
    final profile = _ChangedProfile(moved.id);
    final backend = MemoryAiAccessBackend(accounts: _accounts);
    tester.view.physicalSize = const Size(1600, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaicentaApp(mailDataSource: profile, aiAccess: backend),
    );
    await tester.pumpAndSettle();
    // Without accounts the app is offline: no mail text is fetched.
    expect(backend.online, isFalse);
    expect(find.text(moved.subject), findsWidgets);

    backend.noteChange();
    await tester.pump();
    // Changes in a row are shown together, once the client pauses.
    expect(profile.reloads, 0);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(profile.reloads, 1);
    expect(find.text(moved.subject), findsNothing);
  });

  testWidgets('says why the access did not start and refuses bad ports', (
    tester,
  ) async {
    final backend = MemoryAiAccessBackend(
      accounts: _accounts,
      failure: 'Address already in use',
    );
    await _openAiAccess(tester, backend);
    await tester.tap(find.byKey(const Key('ai-access-toggle')));
    await tester.pumpAndSettle();
    expect(_status(tester), 'Nicht gestartet: Address already in use');

    await tester.enterText(find.byKey(const Key('ai-access-port')), '80');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Port zwischen 1024 und 65535 wählen'), findsOneWidget);
    expect(backend.port, 47823);

    backend.failure = null;
    await tester.enterText(find.byKey(const Key('ai-access-port')), '50123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Port zwischen 1024 und 65535 wählen'), findsNothing);
    expect(backend.port, 50123);
    expect(_status(tester), 'Bereit unter http://127.0.0.1:50123/mcp');
  });

  testWidgets('lists what AI clients accessed and clears the log', (
    tester,
  ) async {
    final backend = MemoryAiAccessBackend(
      accounts: _accounts,
      log: [
        AiAccessLogEntry(
          at: DateTime(2026, 12, 21, 9, 33),
          tool: 'create_draft',
          detail: 'Angebot',
        ),
        AiAccessLogEntry(
          at: DateTime(2026, 12, 21, 9, 32),
          tool: 'move_messages',
          detail: 'Archiv',
          count: 3,
        ),
        AiAccessLogEntry(
          at: DateTime(2026, 12, 21, 9, 31),
          tool: 'mark_messages',
          detail: 'gelesen · Ihre Rechnung',
          count: 1,
        ),
        AiAccessLogEntry(
          at: DateTime(2026, 12, 21, 9, 30),
          tool: 'read_message',
          detail: 'Ihre Rechnung',
        ),
        AiAccessLogEntry(
          at: DateTime(2026, 12, 21, 9, 29),
          tool: 'search_messages',
          detail: 'rechnung',
          count: 3,
        ),
        AiAccessLogEntry(
          at: DateTime(2026, 12, 21, 9, 28),

          tool: 'list_messages',
          detail: 'private',
          error: 'No shared folder has the id private.',
        ),
      ],
    );
    await _openAiAccess(tester, backend);
    // Rows out of sight are not built.
    await tester.ensureVisible(find.byKey(const Key('ai-access-log')));
    await tester.pumpAndSettle();

    String rowText(int index) => tester
        .widgetList<RichText>(
          find.descendant(
            of: find.byKey(const Key('ai-access-log')),
            matching: find.byType(RichText),
          ),
        )
        .map((text) => text.text.toPlainText())
        // Leaves out the icons and the times of the entries.
        .where(
          (text) => text.length > 3 && !RegExp(r'\d\d:\d\d').hasMatch(text),
        )
        .elementAt(index);
    expect(rowText(0), 'Entwurf angelegt  Angebot');
    expect(rowText(1), 'Verschoben nach  Archiv · 3 Mails');
    expect(rowText(2), 'Status geändert  gelesen · Ihre Rechnung · 1 Mail');
    expect(rowText(3), 'Mail gelesen  Ihre Rechnung');
    expect(rowText(4), 'Gesucht  „rechnung“ · 3 Treffer');
    expect(
      rowText(5),
      'Ordner gelesen  private · No shared folder has the id private.',
    );

    await tester.ensureVisible(find.byKey(const Key('ai-access-log-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-log-clear')));
    await tester.pumpAndSettle();
    expect(backend.log, isEmpty);
    expect(find.text('Noch keine Zugriffe.'), findsOneWidget);
  });

  testWidgets('names what AI clients did with tasks', (tester) async {
    final backend = MemoryAiAccessBackend(
      accounts: _accounts,
      log: [
        for (final tool in ['delete_task', 'update_task', 'list_tasks'])
          AiAccessLogEntry(
            at: DateTime(2026, 12, 21, 9, 33),
            tool: tool,
            detail: 'Belege',
          ),
      ],
    );
    await _openAiAccess(tester, backend);
    for (final text in [
      'Aufgabe gelöscht  Belege',
      'Aufgabe geändert  Belege',
      'Aufgaben gelesen  Belege',
    ]) {
      expect(find.text(text, findRichText: true), findsOneWidget);
    }
    final log = find.byKey(const Key('ai-access-log'));
    Finder icons(IconData icon) =>
        find.descendant(of: log, matching: find.byIcon(icon));
    expect(icons(Icons.edit_outlined), findsNWidgets(2));
    expect(icons(Icons.visibility_outlined), findsOneWidget);
  });

  test('writes the setup of each client with the endpoint and token', () {
    const state = AiAccessState(
      enabled: true,
      port: 47900,
      token: 'mct_x',
      accountIds: {},
      accounts: [],
      running: true,
    );
    expect(
      codexAiAccessSetup(state),
      '[mcp_servers.maicenta]\n'
      'url = "http://127.0.0.1:47900/mcp"\n'
      'http_headers = { "Authorization" = "Bearer mct_x" }\n',
    );
    final desktop = claudeDesktopAiAccessSetup(state);
    expect(desktop, contains('"http://127.0.0.1:47900/mcp"'));
    expect(desktop, contains(r'"Authorization:${MAICENTA_AUTH}"'));
    expect(desktop, contains('"MAICENTA_AUTH": "Bearer mct_x"'));
  });
}
