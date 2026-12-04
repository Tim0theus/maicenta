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

/// Switches [appL10n] and the default `intl` locale to [locale].
void setAppLocale(Locale locale) {
  _current = lookupAppLocalizations(locale);
  Intl.defaultLocale = _current.localeName;
}

extension AppL10nContext on BuildContext {
  /// Texts for this widget; falls back to [appL10n] outside a localized app,
  /// for example in tests that pump a single dialog.
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _current;
}
