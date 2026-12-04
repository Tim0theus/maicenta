/// Access to the app's translated texts.
///
/// Widgets read their texts with `context.l10n`, which also rebuilds them
/// when the language changes. Code without a [BuildContext] (data sources,
/// services, formatting helpers) uses [appL10n], which follows the language
/// the app currently shows.
library;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

AppLocalizations _current = lookupAppLocalizations(const Locale('de'));

/// Texts in the language the app currently shows.
AppLocalizations get appL10n => _current;

/// Called with the language code whenever the app language changes, for
/// example to switch the texts the Rust core produces.
void Function(String languageCode)? onAppLanguageChanged;

/// Switches [appL10n] and the default `intl` locale to [locale].
void setAppLocale(Locale locale) {
  final previous = _current.localeName;
  _current = lookupAppLocalizations(locale);
  Intl.defaultLocale = _current.localeName;
  if (_current.localeName != previous || !_announced) {
    _announced = true;
    onAppLanguageChanged?.call(_current.localeName);
  }
}

bool _announced = false;

extension AppL10nContext on BuildContext {
  /// Texts for this widget; falls back to [appL10n] outside a localized app,
  /// for example in tests that pump a single dialog.
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _current;
}
