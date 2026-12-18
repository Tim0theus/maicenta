import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/workspace/linked_text_field.dart';
import 'package:maicenta/l10n/app_localizations.dart';

const invitation = '''
Teilnehmen: https://teams.microsoft.com/meet/3611569783264003?p=rjDNzxO9tsAlBQ5V9j
Besprechungs-ID: 361 156 978 326 400 3
________________________________
Benötigen Sie Hilfe?<https://aka.ms/JoinTeamsMeeting?omkt=de-DE> | Systemreferenz<https://teams.microsoft.com/l/meetup-join/19%3ameeting_ZDM4%40thread.v2/0?context=%7b%22Tid%22%7d>
Siehe www.example.org. Oder (https://example.org/a_(b)).''';

void main() {
  test('finds the links of a meeting invitation', () {
    final urls = findWebLinks(invitation).map((link) => link.url).toList();

    expect(urls, [
      'https://teams.microsoft.com/meet/3611569783264003?p=rjDNzxO9tsAlBQ5V9j',
      'https://aka.ms/JoinTeamsMeeting?omkt=de-DE',
      'https://teams.microsoft.com/l/meetup-join/19%3ameeting_ZDM4%40thread.v2/0?context=%7b%22Tid%22%7d',
      'https://www.example.org',
      'https://example.org/a_(b)',
    ]);
    expect(findWebLinks('Keine Links, nur www. und http://'), isEmpty);
  });

  Future<List<String>> pumpField(WidgetTester tester, String text) async {
    final opened = <String>[];
    final controller = TextEditingController(text: text);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('de'),
        home: Scaffold(
          body: Column(
            children: [
              LinkedTextField(
                fieldKey: const ValueKey('notes'),
                controller: controller,
                labelText: 'Beschreibung',
                onOpenLink: (url) async {
                  opened.add(url);
                  return true;
                },
              ),
              const TextField(key: Key('other')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('opens a link with a click and edits with a click beside it', (
    tester,
  ) async {
    final opened = await pumpField(
      tester,
      'Teilnehmen: https://teams.microsoft.com/meet/1\nPasscode: Ww9',
    );
    expect(find.byKey(const ValueKey('notes-links')), findsOneWidget);
    expect(find.byKey(const ValueKey('notes')), findsNothing);

    final text = find.descendant(
      of: find.byKey(const ValueKey('notes-links')),
      matching: find.byType(RichText),
    );
    // "Teilnehmen: " is 12 characters; the link starts right after it.
    final paragraph = tester.renderObject<RenderParagraph>(text.first);
    final linkBox = paragraph
        .getBoxesForSelection(
          const TextSelection(baseOffset: 13, extentOffset: 20),
        )
        .first;
    await tester.tapAt(tester.getTopLeft(text.first) + linkBox.toRect().center);
    await tester.pumpAndSettle();
    expect(opened, ['https://teams.microsoft.com/meet/1']);
    expect(find.byKey(const ValueKey('notes')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('notes-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('notes-links')), findsNothing);

    await tester.tap(find.byKey(const Key('other')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notes-links')), findsOneWidget);
  });

  testWidgets('is a plain field without links', (tester) async {
    await pumpField(tester, 'Vertrag besprechen');
    expect(find.byKey(const ValueKey('notes')), findsOneWidget);
    expect(find.byKey(const ValueKey('notes-links')), findsNothing);
  });
}
