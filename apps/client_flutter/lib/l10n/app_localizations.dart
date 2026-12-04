import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @mailModule.
  ///
  /// In de, this message translates to:
  /// **'E-Mail'**
  String get mailModule;

  /// No description provided for @favorites.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get favorites;

  /// No description provided for @localArea.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Bereich'**
  String get localArea;

  /// No description provided for @noMailAccountConnected.
  ///
  /// In de, this message translates to:
  /// **'Kein Mailkonto verbunden'**
  String get noMailAccountConnected;

  /// No description provided for @mailAccountsConnected.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Mailkonto verbunden} other{{count} Mailkonten verbunden}}'**
  String mailAccountsConnected(int count);

  /// No description provided for @unreadEmails.
  ///
  /// In de, this message translates to:
  /// **'Ungelesene E-Mails'**
  String get unreadEmails;

  /// No description provided for @followUp.
  ///
  /// In de, this message translates to:
  /// **'Zur Nachverfolgung'**
  String get followUp;

  /// No description provided for @accountMenu.
  ///
  /// In de, this message translates to:
  /// **'Kontomenü'**
  String get accountMenu;

  /// No description provided for @accountSettings.
  ///
  /// In de, this message translates to:
  /// **'Kontoeinstellungen'**
  String get accountSettings;

  /// No description provided for @newLocalFolder.
  ///
  /// In de, this message translates to:
  /// **'Neuer lokaler Ordner'**
  String get newLocalFolder;

  /// No description provided for @mailboxInbox.
  ///
  /// In de, this message translates to:
  /// **'Posteingang'**
  String get mailboxInbox;

  /// No description provided for @mailboxDrafts.
  ///
  /// In de, this message translates to:
  /// **'Entwürfe'**
  String get mailboxDrafts;

  /// No description provided for @mailboxSent.
  ///
  /// In de, this message translates to:
  /// **'Gesendet'**
  String get mailboxSent;

  /// No description provided for @mailboxArchive.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get mailboxArchive;

  /// No description provided for @mailboxTrash.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get mailboxTrash;

  /// No description provided for @mailboxJunk.
  ///
  /// In de, this message translates to:
  /// **'Spam'**
  String get mailboxJunk;

  /// No description provided for @virtualFlagged.
  ///
  /// In de, this message translates to:
  /// **'Markiert'**
  String get virtualFlagged;

  /// No description provided for @virtualUnread.
  ///
  /// In de, this message translates to:
  /// **'Ungelesen'**
  String get virtualUnread;

  /// No description provided for @optionsLanguage.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get optionsLanguage;

  /// No description provided for @optionsLanguageSystem.
  ///
  /// In de, this message translates to:
  /// **'Systemsprache'**
  String get optionsLanguageSystem;

  /// No description provided for @mailDataYesterday.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get mailDataYesterday;

  /// No description provided for @mailDataShortDate.
  ///
  /// In de, this message translates to:
  /// **'{day}.{month}.'**
  String mailDataShortDate(String day, String month);

  /// No description provided for @oauthSignInCancelled.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung wurde abgebrochen.'**
  String get oauthSignInCancelled;

  /// No description provided for @oauthMissingClientId.
  ///
  /// In de, this message translates to:
  /// **'Dieser Build enthält noch keine OAuth-App-ID für {provider}. Offizielle Builds bringen die MAICENTA-Registrierung mit; für einen eigenen Build starte mit --dart-define={defineName}=<Client-ID>.'**
  String oauthMissingClientId(String provider, String defineName);

  /// No description provided for @oauthMissingClientSecret.
  ///
  /// In de, this message translates to:
  /// **'Dieser Build enthält kein Client-Secret für {provider}. Für einen eigenen Build starte mit --dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET=<Secret>.'**
  String oauthMissingClientSecret(String provider);

  /// No description provided for @oauthInvalidRedirectUri.
  ///
  /// In de, this message translates to:
  /// **'Die OAuth-Redirect-URI ist für diese App ungültig.'**
  String get oauthInvalidRedirectUri;

  /// No description provided for @oauthInvalidCallback.
  ///
  /// In de, this message translates to:
  /// **'Die OAuth-Antwort verwendete einen ungültigen Rücksprung ({returned} statt {expected}).'**
  String oauthInvalidCallback(String returned, String expected);

  /// No description provided for @oauthBrowserLaunchFailed.
  ///
  /// In de, this message translates to:
  /// **'Der Browser für die Anmeldung ließ sich nicht öffnen.'**
  String get oauthBrowserLaunchFailed;

  /// No description provided for @oauthInvalidState.
  ///
  /// In de, this message translates to:
  /// **'Die OAuth-Antwort hatte einen ungültigen Statuswert.'**
  String get oauthInvalidState;

  /// No description provided for @oauthMissingAuthorizationCode.
  ///
  /// In de, this message translates to:
  /// **'Der OAuth-Anbieter hat keinen Autorisierungscode geliefert.'**
  String get oauthMissingAuthorizationCode;

  /// No description provided for @oauthTokenExchangeRejected.
  ///
  /// In de, this message translates to:
  /// **'Der OAuth-Anbieter hat den Token-Austausch abgelehnt.'**
  String get oauthTokenExchangeRejected;

  /// No description provided for @oauthIncompleteTokens.
  ///
  /// In de, this message translates to:
  /// **'Der OAuth-Anbieter hat keinen vollständig erneuerbaren Token-Satz geliefert.'**
  String get oauthIncompleteTokens;

  /// No description provided for @oauthBrowserTimeout.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung im Browser wurde nicht rechtzeitig abgeschlossen.'**
  String get oauthBrowserTimeout;

  /// No description provided for @oauthCompletionCancelled.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung wurde abgebrochen. Du kannst dieses Fenster schließen und zu MAICENTA zurückkehren.'**
  String get oauthCompletionCancelled;

  /// No description provided for @oauthCompletionSucceeded.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung abgeschlossen. Du kannst dieses Fenster schließen und zu MAICENTA zurückkehren.'**
  String get oauthCompletionSucceeded;

  /// No description provided for @setupDetectionMicrosoftImapTitle.
  ///
  /// In de, this message translates to:
  /// **'Microsoft 365 klassisch (IMAP/SMTP)'**
  String get setupDetectionMicrosoftImapTitle;

  /// No description provided for @setupDetectionImapPasswordTitle.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Server mit Passwort'**
  String get setupDetectionImapPasswordTitle;

  /// No description provided for @setupDetectionManualTitle.
  ///
  /// In de, this message translates to:
  /// **'Servereinstellungen selbst eingeben'**
  String get setupDetectionManualTitle;

  /// No description provided for @setupDetectionExchangeOnPremisesTitle.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Exchange-Server erkannt'**
  String get setupDetectionExchangeOnPremisesTitle;

  /// No description provided for @setupDetectionMicrosoftGraphDescription.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung mit deinem Microsoft-Konto im Browser. Funktioniert auch, wenn dein Unternehmen den klassischen Mailabruf abgeschaltet hat.'**
  String get setupDetectionMicrosoftGraphDescription;

  /// No description provided for @setupDetectionMicrosoftImapDescription.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung mit deinem Microsoft-Konto, Abruf über die klassischen Mailprotokolle. Nur nötig, wenn die empfohlene Variante nicht freigegeben ist.'**
  String get setupDetectionMicrosoftImapDescription;

  /// No description provided for @setupDetectionGoogleDescription.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung mit deinem Google-Konto im Browser. Kein App-Passwort nötig.'**
  String get setupDetectionGoogleDescription;

  /// No description provided for @setupDetectionImapPasswordDescription.
  ///
  /// In de, this message translates to:
  /// **'Die Server wurden automatisch erkannt. Du meldest dich mit dem Passwort deines E-Mail-Postfachs an.'**
  String get setupDetectionImapPasswordDescription;

  /// No description provided for @setupDetectionManualDescription.
  ///
  /// In de, this message translates to:
  /// **'Für Sonderfälle oder wenn die automatische Erkennung nichts gefunden hat.'**
  String get setupDetectionManualDescription;

  /// No description provided for @setupDetectionExchangeOnPremisesDescription.
  ///
  /// In de, this message translates to:
  /// **'Diese Version unterstützt lokale Exchange-Server noch nicht. Frag deine Administration nach einem IMAP-Zugang.'**
  String get setupDetectionExchangeOnPremisesDescription;

  /// No description provided for @setupDetectionMicrosoftGraphTechnical.
  ///
  /// In de, this message translates to:
  /// **'OAuth 2.0 mit PKCE, Microsoft Graph API (Mail.ReadWrite, Mail.Send). Keine Push-Benachrichtigungen; regelmäßiger Abgleich.'**
  String get setupDetectionMicrosoftGraphTechnical;

  /// No description provided for @setupDetectionMicrosoftImapTechnical.
  ///
  /// In de, this message translates to:
  /// **'OAuth 2.0 mit PKCE, IMAP und SMTP mit XOAUTH2 über outlook.office365.com und smtp.office365.com.'**
  String get setupDetectionMicrosoftImapTechnical;

  /// No description provided for @setupDetectionGoogleTechnical.
  ///
  /// In de, this message translates to:
  /// **'OAuth 2.0 mit PKCE, IMAP und SMTP mit XOAUTH2 über imap.gmail.com und smtp.gmail.com.'**
  String get setupDetectionGoogleTechnical;

  /// No description provided for @setupDetectionImapPasswordTechnical.
  ///
  /// In de, this message translates to:
  /// **'IMAP und SMTP mit Passwort. Server aus Domain-Autokonfiguration, DNS oder Providerdatenbank.'**
  String get setupDetectionImapPasswordTechnical;

  /// No description provided for @setupDetectionManualTechnical.
  ///
  /// In de, this message translates to:
  /// **'IMAP und SMTP mit Passwort, Server manuell.'**
  String get setupDetectionManualTechnical;

  /// No description provided for @setupDetectionExchangeOnPremisesTechnical.
  ///
  /// In de, this message translates to:
  /// **'DNS-Eintrag _autodiscover._tcp gefunden. EWS wird nicht unterstützt.'**
  String get setupDetectionExchangeOnPremisesTechnical;

  /// No description provided for @setupDetectionStoredSetup.
  ///
  /// In de, this message translates to:
  /// **'Gespeicherte Einrichtung: {method}'**
  String setupDetectionStoredSetup(String method);

  /// No description provided for @setupDetectionMicrosoftAccountDetected.
  ///
  /// In de, this message translates to:
  /// **'Microsoft-Konto erkannt.'**
  String get setupDetectionMicrosoftAccountDetected;

  /// No description provided for @setupDetectionMicrosoft365Domain.
  ///
  /// In de, this message translates to:
  /// **'Die Domain {domain} ist bei Microsoft 365 registriert.'**
  String setupDetectionMicrosoft365Domain(String domain);

  /// No description provided for @setupDetectionGoogleAccountDetected.
  ///
  /// In de, this message translates to:
  /// **'Google-Konto erkannt.'**
  String get setupDetectionGoogleAccountDetected;

  /// No description provided for @setupDetectionGoogleAppPasswordNeeded.
  ///
  /// In de, this message translates to:
  /// **'Google-Konto erkannt. Diese Version meldet sich bei Google noch nicht im Browser an: Bitte in den Google-Kontoeinstellungen ein App-Passwort erstellen und hier als Passwort verwenden.'**
  String get setupDetectionGoogleAppPasswordNeeded;

  /// No description provided for @setupDetectionServerSettingsFound.
  ///
  /// In de, this message translates to:
  /// **'Servereinstellungen für {domain} gefunden ({source}).'**
  String setupDetectionServerSettingsFound(String domain, String source);

  /// No description provided for @setupDetectionNoProviderDetected.
  ///
  /// In de, this message translates to:
  /// **'Für {domain} wurde kein Anbieter automatisch erkannt.'**
  String setupDetectionNoProviderDetected(String domain);

  /// No description provided for @setupDetectionGoogleDefaultServers.
  ///
  /// In de, this message translates to:
  /// **'Google-Standardserver'**
  String get setupDetectionGoogleDefaultServers;

  /// No description provided for @autodiscoveryInvalidEmail.
  ///
  /// In de, this message translates to:
  /// **'Die E-Mail-Adresse ist ungültig.'**
  String get autodiscoveryInvalidEmail;

  /// No description provided for @autodiscoveryInvalidDomain.
  ///
  /// In de, this message translates to:
  /// **'Die E-Mail-Domain ist ungültig.'**
  String get autodiscoveryInvalidDomain;

  /// No description provided for @autodiscoverySourceDomainAutoconfig.
  ///
  /// In de, this message translates to:
  /// **'Domain-Autokonfiguration'**
  String get autodiscoverySourceDomainAutoconfig;

  /// No description provided for @autodiscoverySourceProviderDatabase.
  ///
  /// In de, this message translates to:
  /// **'Providerdatenbank'**
  String get autodiscoverySourceProviderDatabase;

  /// No description provided for @autodiscoverySourceKnownProvider.
  ///
  /// In de, this message translates to:
  /// **'Bekannter Anbieter'**
  String get autodiscoverySourceKnownProvider;

  /// No description provided for @autodiscoverySourceStandardHostNames.
  ///
  /// In de, this message translates to:
  /// **'Standard-Hostnamen'**
  String get autodiscoverySourceStandardHostNames;

  /// No description provided for @autodiscoverySourceMxHint.
  ///
  /// In de, this message translates to:
  /// **'DNS-MX-Hinweis'**
  String get autodiscoverySourceMxHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
