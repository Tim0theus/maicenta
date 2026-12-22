import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/app_theme.dart';
import 'package:maicenta/features/ai_access/ai_access.dart';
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
    await tester.tap(find.byKey(const Key('ai-access-copy-setup')));
    await tester.pump();
    expect(clipboard.single, contains('"Authorization" = "Bearer mct_demo1"'));
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.text('Claude Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-access-token-visibility')));
    await tester.pumpAndSettle();
    expect(
      setupText(),
      'claude mcp add --transport http maicenta '
      'http://127.0.0.1:47823/mcp '
      '--header "Authorization: Bearer mct_demo1"',
    );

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
    expect(rowText(0), 'Mail gelesen  Ihre Rechnung');
    expect(rowText(1), 'Gesucht  „rechnung“ · 3 Treffer');
    expect(
      rowText(2),
      'Ordner gelesen  private · No shared folder has the id private.',
    );

    await tester.tap(find.byKey(const Key('ai-access-log-clear')));
    await tester.pumpAndSettle();
    expect(backend.log, isEmpty);
    expect(find.text('Noch keine Zugriffe.'), findsOneWidget);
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
