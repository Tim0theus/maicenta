import 'dart:convert';
import 'dart:io';
import 'dart:ui';

/// The language the user chose for the app.
enum AppLanguage {
  /// Follow the operating system: German for German systems, otherwise
  /// English.
  system,
  german,
  english;

  static AppLanguage fromName(Object? name) => AppLanguage.values.firstWhere(
    (language) => language.name == name,
    orElse: () => AppLanguage.system,
  );

  /// The locale to show for this choice on a system set to [systemLocale].
  Locale resolve(Locale systemLocale) => switch (this) {
    AppLanguage.german => const Locale('de'),
    AppLanguage.english => const Locale('en'),
    AppLanguage.system =>
      systemLocale.languageCode == 'de'
          ? const Locale('de')
          : const Locale('en'),
  };
}

/// Keeps the language choice of this installation as JSON next to the
/// profile. It belongs to the installed app, not to the profile, and must
/// be known before the profile is unlocked.
class AppLanguageStore {
  AppLanguageStore(this.file);

  final File file;

  Future<AppLanguage> load() async {
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, Object?>) {
        return AppLanguage.fromName(decoded['language']);
      }
    } on Object {
      // A missing or unreadable file means the default.
    }
    return AppLanguage.system;
  }

  Future<void> save(AppLanguage language) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({'language': language.name}),
      flush: true,
    );
    await temporary.rename(file.path);
  }
}
