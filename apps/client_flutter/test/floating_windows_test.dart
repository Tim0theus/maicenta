import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/workspace/floating_windows.dart';
import 'package:maicenta/l10n/app_localizations.dart';
import 'package:maicenta/main.dart';
import 'package:material_ui/material_ui.dart';

/// A workspace with a button that opens a window named [title]; what the
/// window closes with lands in [results].
Widget _workspace({
  required List<Object?> results,
  bool hosted = true,
  String title = 'Steuer',
  String? id,
}) {
  Widget workspace(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          key: const Key('open'),
          onPressed: () async {
            results.add(
              await showFloatingWindow<String>(
                context,
                title: title,
                id: id,
                icon: Icons.check_box_outlined,
                size: const Size(500, 400),
                builder: (windowContext) => Column(
                  children: [
                    const TextField(key: Key('window-field')),
                    TextButton(
                      key: const Key('window-done'),
                      onPressed: () =>
                          closeFloatingWindow(windowContext, 'fertig'),
                      child: const Text('Fertig'),
                    ),
                  ],
                ),
                fallback: () => showDialog<String>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    content: TextButton(
                      key: const Key('window-done'),
                      onPressed: () =>
                          closeFloatingWindow(dialogContext, 'im Dialog'),
                      child: const Text('Fertig'),
                    ),
                  ),
                ),
              ),
            );
          },
          child: const Text('Öffnen'),
        ),
        TextButton(
          key: const Key('workspace-button'),
          onPressed: () => results.add('workspace'),
          child: const Text('Arbeitsbereich'),
        ),
      ],
    ),
  );
  return MaterialApp(
    locale: const Locale('de'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: hosted
        ? FloatingWindowHost(child: Builder(builder: workspace))
        : Builder(builder: workspace),
  );
}

Future<void> _setUp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Rect _windowRect(WidgetTester tester) => tester
    .getRect(find.byKey(const Key('floating-window-title')))
    .expandToInclude(tester.getRect(find.byKey(const Key('window-field'))));

void main() {
  testWidgets('a window floats above the workspace, which stays usable', (
    tester,
  ) async {
    await _setUp(tester);
    final results = <Object?>[];
    await tester.pumpWidget(_workspace(results: results));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();

    expect(find.text('Steuer'), findsOneWidget);
    // No barrier: the workspace still answers while the window is open.
    await tester.tap(find.byKey(const Key('workspace-button')));
    await tester.pump();
    expect(results, ['workspace']);

    await tester.enterText(find.byKey(const Key('window-field')), 'Belege');
    await tester.tap(find.byKey(const Key('window-done')));
    await tester.pumpAndSettle();
    expect(results, ['workspace', 'fertig']);
    expect(find.byKey(const Key('floating-window-title')), findsNothing);
  });

  testWidgets('minimizes into the bar and comes back as it was', (
    tester,
  ) async {
    await _setUp(tester);
    final results = <Object?>[];
    await tester.pumpWidget(_workspace(results: results));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('window-field')), 'Belege');

    await tester.tap(find.byKey(const Key('floating-window-minimize')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('window-field')), findsNothing);
    expect(find.byKey(const Key('floating-window-bar')), findsOneWidget);
    expect(results, isEmpty, reason: 'minimizing does not close');

    await tester.tap(find.byKey(const Key('floating-window-bar-Steuer')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('floating-window-bar')), findsNothing);
    expect(find.text('Belege'), findsOneWidget, reason: 'the input stays');

    // Closing from the bar closes the window like its close button.
    await tester.tap(find.byKey(const Key('floating-window-minimize')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('floating-window-bar-close-Steuer')));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(find.byKey(const Key('floating-window-bar')), findsNothing);
  });

  testWidgets('moves, resizes, maximizes and closes with Escape', (
    tester,
  ) async {
    await _setUp(tester);
    final results = <Object?>[];
    await tester.pumpWidget(_workspace(results: results));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    final start = _windowRect(tester);

    await tester.drag(
      find.byKey(const Key('floating-window-drag')),
      const Offset(-120, 80),
    );
    await tester.pumpAndSettle();
    final moved = _windowRect(tester);
    expect(moved.left, lessThan(start.left - 60));
    expect(moved.top, greaterThan(start.top + 40));

    final title = tester.getSize(
      find.byKey(const Key('floating-window-title')),
    );
    await tester.dragFrom(
      tester.getTopRight(find.byKey(const Key('floating-window-title'))) +
          Offset(-2, moved.height - 4),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('floating-window-title'))).width,
      greaterThan(title.width + 50),
    );

    await tester.tap(find.byKey(const Key('floating-window-maximize')));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('floating-window-title'))).width,
      closeTo(1400, 2),
      reason: 'maximized it fills the workspace, inside its border',
    );
    await tester.tap(find.byKey(const Key('floating-window-maximize')));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('floating-window-title'))).width,
      lessThan(1400),
    );

    await tester.tap(find.byKey(const Key('window-field')));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(find.byKey(const Key('floating-window-title')), findsNothing);
  });

  testWidgets('brings an open window to the front instead of a second one', (
    tester,
  ) async {
    await _setUp(tester);
    final results = <Object?>[];
    await tester.pumpWidget(_workspace(results: results, id: 'task:1'));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('floating-window-minimize')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('floating-window-title')), findsOneWidget);
    expect(find.byKey(const Key('floating-window-bar')), findsNothing);
    expect(results, [null], reason: 'the second request opens nothing');
  });

  testWidgets('without a host the content opens as a dialog', (tester) async {
    await _setUp(tester);
    final results = <Object?>[];
    await tester.pumpWidget(_workspace(results: results, hosted: false));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.byKey(const Key('window-done')));
    await tester.pumpAndSettle();
    expect(results, ['im Dialog']);
  });

  testWidgets('tasks open in a window beside the workspace', (tester) async {
    await _setUp(tester);
    await tester.pumpWidget(const MaicentaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-Aufgaben')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const Key('floating-window-title-text')))
          .data,
      'Neue Aufgabe',
    );
    expect(find.byType(AlertDialog), findsNothing);
    // A mail can be written while the task stays open.
    await tester.tap(find.byKey(const Key('module-E-Mail')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('floating-window-title')), findsNWidgets(2));
    expect(
      tester
          .widgetList<Text>(find.byKey(const Key('floating-window-title-text')))
          .last
          .data,
      'Neue E-Mail',
    );
  });
}
