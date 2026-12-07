import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/mail_data.dart';

void main() {
  test('demo mail source remains deterministic', () {
    const source = DemoMailDataSource();

    expect(source.folders, hasLength(6));
    expect(source.folders.first.displayName, 'Posteingang');
    expect(source.folders.any((folder) => folder.role == 'junk'), isTrue);
    expect(source.messages, hasLength(5));
    expect(source.messages.where((message) => message.unread), hasLength(2));
    expect(source.messages.any((message) => message.hasAttachment), isTrue);
  });

  test('mail dates show the time today and the year when older', () {
    final now = DateTime(2026, 12, 7, 15, 30);
    expect(formatMailTimestamp(DateTime(2026, 12, 7, 9, 5), now: now), '09:05');
    expect(
      formatMailTimestamp(DateTime(2026, 12, 6, 23, 59), now: now),
      'Gestern',
    );
    expect(
      formatMailTimestamp(DateTime(2026, 3, 4, 8), now: now),
      '04.03.2026',
    );
    expect(
      formatMailTimestamp(DateTime(2023, 12, 7, 8), now: now),
      '07.12.2023',
    );
  });
}
