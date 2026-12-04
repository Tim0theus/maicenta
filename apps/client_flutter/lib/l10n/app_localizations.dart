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

  /// No description provided for @accountSetupStoredSource.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert'**
  String get accountSetupStoredSource;

  /// No description provided for @accountSetupIdentityAndPasswordRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte Kontoname, gültige E-Mail-Adresse und Passwort angeben.'**
  String get accountSetupIdentityAndPasswordRequired;

  /// No description provided for @accountSetupIdentityRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte Kontoname und eine gültige E-Mail-Adresse angeben.'**
  String get accountSetupIdentityRequired;

  /// No description provided for @accountSetupServerFieldsRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte alle Serverfelder und gültige Ports zwischen 1 und 65535 angeben.'**
  String get accountSetupServerFieldsRequired;

  /// No description provided for @accountSetupDetectingProvider.
  ///
  /// In de, this message translates to:
  /// **'Anbieter für {address} wird erkannt …'**
  String accountSetupDetectingProvider(String address);

  /// No description provided for @accountSetupDetectionFailed.
  ///
  /// In de, this message translates to:
  /// **'Die automatische Erkennung war nicht möglich. Bitte die Servereinstellungen manuell eingeben.\n\n{error}'**
  String accountSetupDetectionFailed(String error);

  /// No description provided for @accountSetupOpeningBrowser.
  ///
  /// In de, this message translates to:
  /// **'{provider} wird im Browser geöffnet … Fenster geschlossen? Dann „Anmeldung abbrechen“ und neu starten.'**
  String accountSetupOpeningBrowser(String provider);

  /// No description provided for @accountSetupOAuthTestUnavailable.
  ///
  /// In de, this message translates to:
  /// **'OAuth-Verbindungstest ist nicht verfügbar.'**
  String get accountSetupOAuthTestUnavailable;

  /// No description provided for @accountSetupSignedInCheckingMailbox.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung erfolgreich. Zugriff auf das Postfach wird geprüft …'**
  String get accountSetupSignedInCheckingMailbox;

  /// No description provided for @accountSetupSignedInCheckingServers.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung erfolgreich. Posteingang und Postausgang werden geprüft …'**
  String get accountSetupSignedInCheckingServers;

  /// No description provided for @accountSetupProviderConnected.
  ///
  /// In de, this message translates to:
  /// **'{provider} wurde erfolgreich verbunden.'**
  String accountSetupProviderConnected(String provider);

  /// No description provided for @accountSetupSignInCancelled.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung abgebrochen.'**
  String get accountSetupSignInCancelled;

  /// No description provided for @accountSetupSignInFailed.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung fehlgeschlagen: {error}'**
  String accountSetupSignInFailed(String error);

  /// No description provided for @accountSetupNoServersFound.
  ///
  /// In de, this message translates to:
  /// **'Für diese Adresse wurden keine Servereinstellungen gefunden. Bitte die Server manuell eingeben.'**
  String get accountSetupNoServersFound;

  /// No description provided for @accountSetupCheckingHosts.
  ///
  /// In de, this message translates to:
  /// **'{imapHost} und {smtpHost} werden geprüft …'**
  String accountSetupCheckingHosts(String imapHost, String smtpHost);

  /// No description provided for @accountSetupConnectionVerified.
  ///
  /// In de, this message translates to:
  /// **'Verbindung erfolgreich geprüft.'**
  String get accountSetupConnectionVerified;

  /// No description provided for @accountSetupDetectedServersRejected.
  ///
  /// In de, this message translates to:
  /// **'Die erkannten Server haben die Anmeldung nicht bestätigt. Bitte Passwort prüfen oder die Server manuell eingeben.\n\n{error}'**
  String accountSetupDetectedServersRejected(String error);

  /// No description provided for @accountSetupCheckingServers.
  ///
  /// In de, this message translates to:
  /// **'Posteingang und Postausgang werden geprüft …'**
  String get accountSetupCheckingServers;

  /// No description provided for @accountSetupConnectionFailed.
  ///
  /// In de, this message translates to:
  /// **'Verbindung fehlgeschlagen: {error}'**
  String accountSetupConnectionFailed(String error);

  /// No description provided for @accountSetupEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto bearbeiten'**
  String get accountSetupEditTitle;

  /// No description provided for @accountSetupAddTitle.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Konto hinzufügen'**
  String get accountSetupAddTitle;

  /// No description provided for @accountSetupCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get accountSetupCancel;

  /// No description provided for @accountSetupContinue.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get accountSetupContinue;

  /// No description provided for @accountSetupBack.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get accountSetupBack;

  /// No description provided for @accountSetupSignInAndTest.
  ///
  /// In de, this message translates to:
  /// **'Anmelden und testen'**
  String get accountSetupSignInAndTest;

  /// No description provided for @accountSetupTestConnection.
  ///
  /// In de, this message translates to:
  /// **'Verbindung testen'**
  String get accountSetupTestConnection;

  /// No description provided for @accountSetupSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get accountSetupSave;

  /// No description provided for @accountSetupAddAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto hinzufügen'**
  String get accountSetupAddAccount;

  /// No description provided for @accountSetupIdentityIntro.
  ///
  /// In de, this message translates to:
  /// **'Gib deine E-Mail-Adresse ein. MAICENTA erkennt den passenden Zugang automatisch und schlägt ihn dir vor. Du kannst die Auswahl danach jederzeit ändern.'**
  String get accountSetupIdentityIntro;

  /// No description provided for @accountSetupAccountName.
  ///
  /// In de, this message translates to:
  /// **'Kontoname'**
  String get accountSetupAccountName;

  /// No description provided for @accountSetupEmailAddress.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse'**
  String get accountSetupEmailAddress;

  /// No description provided for @accountSetupAdvanced.
  ///
  /// In de, this message translates to:
  /// **'Erweitert'**
  String get accountSetupAdvanced;

  /// No description provided for @accountSetupEditServersManually.
  ///
  /// In de, this message translates to:
  /// **'Server manuell anpassen'**
  String get accountSetupEditServersManually;

  /// No description provided for @accountSetupSignInWithMicrosoft.
  ///
  /// In de, this message translates to:
  /// **'Mit Microsoft anmelden'**
  String get accountSetupSignInWithMicrosoft;

  /// No description provided for @accountSetupSignInWithGoogle.
  ///
  /// In de, this message translates to:
  /// **'Mit Google anmelden'**
  String get accountSetupSignInWithGoogle;

  /// No description provided for @accountSetupCancelSignIn.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung abbrechen'**
  String get accountSetupCancelSignIn;

  /// No description provided for @accountSetupSignInAgain.
  ///
  /// In de, this message translates to:
  /// **'Erneut im Browser anmelden'**
  String get accountSetupSignInAgain;

  /// No description provided for @accountSetupOAuthEditHint.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung öffnet den Browser deines Systems. MAICENTA sieht dein Passwort nie; es speichert nur die Zugangsschlüssel im verschlüsselten Profil.'**
  String get accountSetupOAuthEditHint;

  /// No description provided for @accountSetupOAuthAddHint.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung öffnet den Browser deines Systems. Nach der Bestätigung prüft MAICENTA den Zugriff und legt das Konto an. Dein Passwort sieht MAICENTA nie; es speichert nur die Zugangsschlüssel im verschlüsselten Profil.'**
  String get accountSetupOAuthAddHint;

  /// No description provided for @accountSetupMailboxPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort deines E-Mail-Postfachs'**
  String get accountSetupMailboxPassword;

  /// No description provided for @accountSetupDetectedServers.
  ///
  /// In de, this message translates to:
  /// **'Posteingang {imapHost}, Postausgang {smtpHost} ({source}). Das Passwort wird nur an diese Server gesendet und im verschlüsselten Profil gespeichert.'**
  String accountSetupDetectedServers(
    String imapHost,
    String smtpHost,
    String source,
  );

  /// No description provided for @accountSetupPasswordOrAppPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort oder App-Passwort'**
  String get accountSetupPasswordOrAppPassword;

  /// No description provided for @accountSetupKeepPasswordHint.
  ///
  /// In de, this message translates to:
  /// **'Beim Bearbeiten kann das Passwort leer bleiben; das gespeicherte bleibt dann erhalten.'**
  String get accountSetupKeepPasswordHint;

  /// No description provided for @accountSetupIncomingImap.
  ///
  /// In de, this message translates to:
  /// **'Posteingang (IMAP)'**
  String get accountSetupIncomingImap;

  /// No description provided for @accountSetupImapUsername.
  ///
  /// In de, this message translates to:
  /// **'IMAP-Benutzername'**
  String get accountSetupImapUsername;

  /// No description provided for @accountSetupOutgoingSmtp.
  ///
  /// In de, this message translates to:
  /// **'Postausgang (SMTP)'**
  String get accountSetupOutgoingSmtp;

  /// No description provided for @accountSetupSmtpUsername.
  ///
  /// In de, this message translates to:
  /// **'SMTP-Benutzername'**
  String get accountSetupSmtpUsername;

  /// No description provided for @accountSetupRecommended.
  ///
  /// In de, this message translates to:
  /// **'Empfohlen'**
  String get accountSetupRecommended;

  /// No description provided for @accountSetupServer.
  ///
  /// In de, this message translates to:
  /// **'Server'**
  String get accountSetupServer;

  /// No description provided for @accountSetupPort.
  ///
  /// In de, this message translates to:
  /// **'Port'**
  String get accountSetupPort;

  /// No description provided for @accountSetupSecurity.
  ///
  /// In de, this message translates to:
  /// **'Sicherheit'**
  String get accountSetupSecurity;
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
