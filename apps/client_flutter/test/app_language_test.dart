import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/settings/app_language.dart';
import 'package:maicenta/features/workspace/german_dates.dart';
import 'package:maicenta/l10n/l10n.dart';

void main() {
  tearDown(() => setAppLocale(const Locale('de')));

  test('the system language picks German only for German systems', () {
    expect(
      AppLanguage.system.resolve(const Locale('de', 'AT')),
      const Locale('de'),
    );
    expect(AppLanguage.system.resolve(const Locale('fr')), const Locale('en'));
    expect(AppLanguage.english.resolve(const Locale('de')), const Locale('en'));
    expect(AppLanguage.german.resolve(const Locale('en')), const Locale('de'));
  });

  test('the language choice survives a restart', () async {
    final directory = await Directory.systemTemp.createTemp('maicenta-lang');
    addTearDown(() => directory.delete(recursive: true));
    final store = AppLanguageStore(File('${directory.path}/app_language.json'));

    expect(await store.load(), AppLanguage.system);
    await store.save(AppLanguage.english);
    expect(
      await AppLanguageStore(
        File('${directory.path}/app_language.json'),
      ).load(),
      AppLanguage.english,
    );
  });

  test('dates follow the app language', () {
    final day = DateTime(2026, 7, 27, 9, 30);
    expect(formatDate(day), '27.07.2026');
    expect(formatLongDate(day), 'Montag, 27. Juli 2026');

    setAppLocale(const Locale('en'));
    expect(formatDate(day), '27/07/2026');
    expect(formatLongDate(day), 'Monday, 27 July 2026');
    expect(formatClock(day), '09:30');
    expect(parseGermanDate('27/07/2026'), DateTime(2026, 7, 27));
    expect(parseGermanDate('27.07.2026'), DateTime(2026, 7, 27));
  });
}
