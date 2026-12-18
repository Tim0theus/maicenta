import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/compose/recipient_field.dart';
import 'package:maicenta/features/compose/recipient_suggestions.dart';
import 'package:maicenta/l10n/app_localizations.dart';

void main() {
  group('remembered recipients', () {
    test('count each address once and keep the newest name', () {
      var remembered = rememberRecipients(const [], [
        'Anna <anna@example.org>',
        'ben@example.org',
        'kein Empfänger',
      ], 100);
      remembered = rememberRecipients(remembered, [
        'ANNA@example.org',
        'Ben Berg <ben@example.org>',
      ], 200);

      expect(remembered, const [
        RecipientSuggestion(
          address: 'anna@example.org',
          name: 'Anna',
          lastUsedMs: 200,
          uses: 2,
        ),
        RecipientSuggestion(
          address: 'ben@example.org',
          name: 'Ben Berg',
          lastUsedMs: 200,
          uses: 2,
        ),
      ]);
      expect(
        decodeRecipientSuggestions(encodeRecipientSuggestions(remembered)),
        remembered,
      );
    });

    test('start from the recipients of sent mail, newest first', () {
      final remembered = rememberSentRecipients([
        (recipients: '"Beckmann, Timm" <timm@example.org>, , ', sentAtMs: 300),
        (recipients: 'anna@example.org, timm@example.org, ', sentAtMs: 100),
      ]);

      expect(remembered.map((item) => item.recipient), [
        '"Beckmann, Timm" <timm@example.org>',
        'anna@example.org',
      ]);
      expect(remembered.first.uses, 2);
    });

    test('forget an address', () {
      final remembered = rememberRecipients(const [], [
        'anna@example.org',
        'ben@example.org',
      ], 1);

      expect(
        forgetRecipient(remembered, 'Anna@Example.org').map((s) => s.address),
        ['ben@example.org'],
      );
    });

    test('drop the longest unused addresses to fit the profile', () {
      final remembered = [
        for (var index = 0; index < 400; index++)
          RecipientSuggestion(
            address: 'person.$index.with.a.long.address@example.org',
            name: 'Person mit langem Namen $index',
            lastUsedMs: index,
            uses: 1,
          ),
      ];

      final encoded = encodeRecipientSuggestions(remembered);
      final kept = decodeRecipientSuggestions(encoded);

      expect(encoded.length, lessThanOrEqualTo(19000));
      expect(kept.length, lessThanOrEqualTo(maxRememberedRecipients));
      expect(kept.first.lastUsedMs, 399);
      expect(kept.last.lastUsedMs, greaterThan(399 - kept.length));
    });

    test('read nothing from damaged values', () {
      expect(decodeRecipientSuggestions(null), isEmpty);
      expect(decodeRecipientSuggestions('kaputt'), isEmpty);
      expect(decodeRecipientSuggestions('[{"a":"kein at"}]'), isEmpty);
    });
  });

  group('matching', () {
    final suggestions = combineRecipientSuggestions(
      rememberRecipients(
        rememberRecipients(const [], ['info@schneiderei.de'], 5),
        [
          'Marta Schneider <m.schneider@example.org>',
          'Anna Alt <anna@example.org>',
        ],
        6,
      ),
      [(name: 'Jonas Becker', address: 'jonas@example.org')],
    );

    List<String> match(String query, {Set<String> exclude = const {}}) => [
      for (final suggestion in matchRecipientSuggestions(
        suggestions,
        query,
        exclude: exclude,
      ))
        suggestion.address,
    ];

    test('prefers names and addresses that start with the text', () {
      expect(match('schn'), ['m.schneider@example.org', 'info@schneiderei.de']);
      expect(match('jo'), ['jonas@example.org']);
      expect(match('ALT'), ['anna@example.org']);
      expect(match('neider'), [
        'm.schneider@example.org',
        'info@schneiderei.de',
      ]);
      expect(match('   '), isEmpty);
    });

    test('leaves out addresses already in the field', () {
      expect(match('schn', exclude: {'info@schneiderei.de'}), [
        'm.schneider@example.org',
      ]);
    });

    test('marks contacts and remembered addresses', () {
      final jonas = suggestions.singleWhere(
        (item) => item.address == 'jonas@example.org',
      );
      expect(jonas.fromContacts, isTrue);
      expect(jonas.remembered, isFalse);
    });
  });

  group('address field text', () {
    test('finds the recipient being typed', () {
      const text = 'anna@example.org; be';
      expect(recipientTokenAt(text, text.length).query, 'be');
      expect(recipientTokenAt('an', 2).query, 'an');
      expect(recipientTokenAt('anna@example.org; ', 18).query, '');
    });

    test('replaces the typed recipient and adds a separator', () {
      const text = 'anna@example.org; be';
      final replaced = replaceRecipientToken(
        text,
        text.length,
        'Ben <ben@example.org>',
      );
      expect(replaced.text, 'anna@example.org; Ben <ben@example.org>; ');
      expect(replaced.cursor, replaced.text.length);

      final middle = replaceRecipientToken(
        'a@x.org; be; c@x.org',
        11,
        'b@x.org',
      );
      expect(middle.text, 'a@x.org; b@x.org; c@x.org');
      expect(middle.cursor, 'a@x.org; b@x.org'.length);
    });

    test('lists the other addresses in the field', () {
      expect(recipientsOutsideToken('Anna <ANNA@example.org>; be', 27), {
        'anna@example.org',
      });
    });
  });

  group('RecipientField', () {
    final controller = TextEditingController();
    late List<RecipientSuggestion> forgotten;
    final remembered = rememberRecipients(const [], [
      'Anna Alt <anna@example.org>',
      'Andreas Berg <andreas@example.org>',
    ], 1);

    Future<void> pumpField(
      WidgetTester tester,
      List<RecipientSuggestion> suggestions,
    ) async {
      controller.clear();
      forgotten = [];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: StatefulBuilder(
                builder: (context, setState) => RecipientField(
                  fieldKey: const Key('field'),
                  controller: controller,
                  suggestions: suggestions,
                  onForget: (suggestion) {
                    forgotten.add(suggestion);
                    setState(() {
                      suggestions = [
                        for (final item in suggestions)
                          if (item.key != suggestion.key) item,
                      ];
                    });
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('takes a suggestion with the arrow keys and Enter', (
      tester,
    ) async {
      await pumpField(tester, remembered);
      await tester.tap(find.byKey(const Key('field')));
      await tester.enterText(find.byKey(const Key('field')), 'an');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('recipient-suggestions')), findsOneWidget);
      expect(find.text('Anna Alt'), findsOneWidget);
      expect(find.text('Andreas Berg'), findsOneWidget);

      // Equally recent, so in alphabetical order: Andreas, then Anna.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(controller.text, 'Anna Alt <anna@example.org>; ');
      expect(find.byKey(const Key('recipient-suggestions')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('field')),
        '${controller.text}a',
      );
      await tester.pumpAndSettle();
      expect(find.text('Andreas Berg'), findsOneWidget);
      expect(find.text('Anna Alt'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('recipient-suggestions')), findsNothing);
    });

    testWidgets('takes a suggestion with a click', (tester) async {
      await pumpField(tester, remembered);
      await tester.tap(find.byKey(const Key('field')));
      await tester.enterText(find.byKey(const Key('field')), 'alt');
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('recipient-suggestion-anna@example.org')),
      );
      await tester.pumpAndSettle();

      expect(controller.text, 'Anna Alt <anna@example.org>; ');
    });

    testWidgets('removes a remembered address with the X', (tester) async {
      final suggestions = combineRecipientSuggestions(remembered, [
        (name: 'Andreas Berg', address: 'andreas@example.org'),
      ]);
      await pumpField(tester, suggestions);
      await tester.tap(find.byKey(const Key('field')));
      await tester.enterText(find.byKey(const Key('field')), 'an');
      await tester.pumpAndSettle();

      // A contact stays a suggestion; only addresses mail went to have an X.
      expect(
        find.byKey(const Key('recipient-forget-andreas@example.org')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const Key('recipient-forget-anna@example.org')),
      );
      await tester.pumpAndSettle();

      expect(forgotten.single.address, 'anna@example.org');
      expect(find.text('Anna Alt'), findsNothing);
      expect(find.text('Andreas Berg'), findsOneWidget);
      expect(controller.text, 'an');
    });
  });
}
