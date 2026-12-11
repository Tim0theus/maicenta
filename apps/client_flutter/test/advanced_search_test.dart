import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/advanced_search.dart';
import 'package:maicenta/features/mail/mail_data.dart';

void main() {
  test('reads words and filters in German and English', () {
    final search = AdvancedSearch.parse(
      'Rechnung von:"Bayern Portal" an:anna@example.org betreff:Bescheid '
      'text:Frist anhang:ja ab:01.03.2025 until:2025-03-31',
    );
    expect(search.words, 'Rechnung');
    expect(search.from, 'Bayern Portal');
    expect(search.to, 'anna@example.org');
    expect(search.subject, 'Bescheid');
    expect(search.text, 'Frist');
    expect(search.hasAttachments, isTrue);
    expect(search.since, DateTime(2025, 3));
    expect(search.until, DateTime(2025, 3, 31));
    expect(search.hasFilters, isTrue);
  });

  test('keeps unknown names, empty filters and wrong dates as words', () {
    final search = AdvancedSearch.parse(
      'Re: Termin https://example.org ab:31.02.2025 anhang:vielleicht',
    );
    expect(
      search.words,
      'Re: Termin https://example.org ab:31.02.2025 anhang:vielleicht',
    );
    expect(search.hasFilters, isFalse);
  });

  test('writes a search that reads back the same', () {
    final search = AdvancedSearch(
      words: 'Rechnung',
      from: 'Bayern Portal',
      subject: 'Bescheid',
      hasAttachments: true,
      since: DateTime(2025, 3),
      until: DateTime(2025, 3, 31),
    );
    expect(
      search.toQuery(),
      'Rechnung von:"Bayern Portal" betreff:Bescheid anhang:ja '
      'ab:01.03.2025 bis:31.03.2025',
    );
    expect(
      search.toQuery(english: true),
      'Rechnung from:"Bayern Portal" subject:Bescheid has:attachment '
      'since:2025-03-01 until:2025-03-31',
    );
    for (final english in [false, true]) {
      final again = AdvancedSearch.parse(search.toQuery(english: english));
      expect(again.toQuery(english: english), search.toQuery(english: english));
    }
  });

  test('matches messages without the index', () {
    const message = DemoMessage(
      id: 'm',
      mailboxId: 'inbox',
      sender: 'Bayernportal',
      email: 'noreply@bayernportal.de',
      subject: 'Ihr Bescheid',
      preview: '',
      body: '',
      plainText: 'Die Frist endet morgen.',
      time: 'Heute',
      hasAttachment: true,
    );
    bool matches(String query, {bool includeContent = false}) =>
        AdvancedSearch.parse(
          query,
        ).matches(message, includeContent: includeContent);

    expect(matches('bayern'), isTrue);
    expect(matches('von:@bayernportal.de betreff:bescheid anhang:ja'), isTrue);
    expect(matches('von:noreply@bayernportal.de'), isTrue);
    expect(matches('von:info@bayernportal.de'), isFalse);
    expect(matches('text:frist'), isTrue);
    expect(matches('frist'), isFalse);
    expect(matches('frist', includeContent: true), isTrue);
    expect(matches('an:anna'), isFalse);
  });
}
