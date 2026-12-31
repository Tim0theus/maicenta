import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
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
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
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

  /// No description provided for @allInboxes.
  ///
  /// In de, this message translates to:
  /// **'Alle Posteingänge'**
  String get allInboxes;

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

  /// No description provided for @accountReorderHint.
  ///
  /// In de, this message translates to:
  /// **'Ziehen, um die Konten anzuordnen'**
  String get accountReorderHint;

  /// No description provided for @accountMoveUp.
  ///
  /// In de, this message translates to:
  /// **'Nach oben verschieben'**
  String get accountMoveUp;

  /// No description provided for @accountMoveDown.
  ///
  /// In de, this message translates to:
  /// **'Nach unten verschieben'**
  String get accountMoveDown;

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
  /// **'Kontoname (nur in MAICENTA sichtbar)'**
  String get accountSetupAccountName;

  /// No description provided for @accountSetupSenderName.
  ///
  /// In de, this message translates to:
  /// **'Dein Name (sehen Empfänger als Absender)'**
  String get accountSetupSenderName;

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

  /// No description provided for @mailDataYesterday.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get mailDataYesterday;

  /// No description provided for @mailDataShortDate.
  ///
  /// In de, this message translates to:
  /// **'{day}.{month}.{year}'**
  String mailDataShortDate(String day, String month, String year);

  /// No description provided for @oauthMailAccessNotGranted.
  ///
  /// In de, this message translates to:
  /// **'Du hast MAICENTA keinen Zugriff auf deine E-Mails bei {provider} erlaubt. Bitte melde dich erneut an und setze auf der Anmeldeseite den Haken beim E-Mail-Zugriff, bevor du fortfährst.'**
  String oauthMailAccessNotGranted(String provider);

  /// No description provided for @reauthenticationTitle.
  ///
  /// In de, this message translates to:
  /// **'Erneute Anmeldung nötig'**
  String get reauthenticationTitle;

  /// No description provided for @reauthenticationMessage.
  ///
  /// In de, this message translates to:
  /// **'Der Zugriff auf „{account}“ wurde widerrufen oder ist abgelaufen. Bitte melde dich erneut an, damit MAICENTA wieder E-Mails abrufen und senden kann.'**
  String reauthenticationMessage(String account);

  /// No description provided for @reauthenticationPasswordMessage.
  ///
  /// In de, this message translates to:
  /// **'Der Mailserver von „{account}“ hat das Passwort wiederholt abgelehnt. Falls du es geändert hast oder der Anbieter ein neues App-Passwort verlangt, melde dich erneut an, damit MAICENTA wieder E-Mails abrufen und senden kann.'**
  String reauthenticationPasswordMessage(String account);

  /// No description provided for @reauthenticationShort.
  ///
  /// In de, this message translates to:
  /// **'„{account}“: Bitte erneut anmelden, der Zugriff wurde widerrufen oder ist abgelaufen.'**
  String reauthenticationShort(String account);

  /// No description provided for @reauthenticationSignIn.
  ///
  /// In de, this message translates to:
  /// **'Erneut anmelden'**
  String get reauthenticationSignIn;

  /// No description provided for @reauthenticationLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get reauthenticationLater;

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
  /// **'OAuth 2.0 mit PKCE, Microsoft Graph API (Mail.ReadWrite, Mail.Send, Calendars.ReadWrite, Contacts.ReadWrite, Tasks.ReadWrite). Kalender, Kontakte und To-Do-Listen kommen automatisch mit. Keine Push-Benachrichtigungen; regelmäßiger Abgleich.'**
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
  /// **'Google-Konto erkannt. Gmail verbindet sich mit einem App-Passwort: Schalte in deinem Google-Konto die Bestätigung in zwei Schritten ein, erstelle ein App-Passwort und gib es unten als Passwort ein.'**
  String get setupDetectionGoogleAppPasswordNeeded;

  /// No description provided for @accountSetupCreateGoogleAppPassword.
  ///
  /// In de, this message translates to:
  /// **'App-Passwort bei Google erstellen'**
  String get accountSetupCreateGoogleAppPassword;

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

  /// No description provided for @autodiscoverySourceMailHost.
  ///
  /// In de, this message translates to:
  /// **'Mail-Hoster {provider} (MX-Eintrag)'**
  String autodiscoverySourceMailHost(String provider);

  /// No description provided for @mailTitleAppModules.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA-Module'**
  String get mailTitleAppModules;

  /// No description provided for @mailTitleLogo.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA-Logo'**
  String get mailTitleLogo;

  /// No description provided for @mailSyncAllFolders.
  ///
  /// In de, this message translates to:
  /// **'Alle Ordner synchronisieren'**
  String get mailSyncAllFolders;

  /// No description provided for @mailSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Betreff, Personen, Inhalte und Anhänge durchsuchen'**
  String get mailSearchHint;

  /// No description provided for @mailNotifications.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get mailNotifications;

  /// No description provided for @mailSettings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get mailSettings;

  /// No description provided for @mailLocalProfile.
  ///
  /// In de, this message translates to:
  /// **'Lokales Profil'**
  String get mailLocalProfile;

  /// No description provided for @mailModuleCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get mailModuleCalendar;

  /// No description provided for @mailModuleTasks.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben'**
  String get mailModuleTasks;

  /// No description provided for @mailModuleContacts.
  ///
  /// In de, this message translates to:
  /// **'Kontakte'**
  String get mailModuleContacts;

  /// No description provided for @mailModuleMoreApps.
  ///
  /// In de, this message translates to:
  /// **'Weitere Apps'**
  String get mailModuleMoreApps;

  /// No description provided for @mailMyCalendar.
  ///
  /// In de, this message translates to:
  /// **'Mein Kalender'**
  String get mailMyCalendar;

  /// No description provided for @mailMyTasks.
  ///
  /// In de, this message translates to:
  /// **'Meine Aufgaben'**
  String get mailMyTasks;

  /// No description provided for @mailMyContacts.
  ///
  /// In de, this message translates to:
  /// **'Meine Kontakte'**
  String get mailMyContacts;

  /// No description provided for @ribbonTabFile.
  ///
  /// In de, this message translates to:
  /// **'Datei'**
  String get ribbonTabFile;

  /// No description provided for @ribbonTabHome.
  ///
  /// In de, this message translates to:
  /// **'Start'**
  String get ribbonTabHome;

  /// No description provided for @ribbonTabSendReceive.
  ///
  /// In de, this message translates to:
  /// **'Senden/Empfangen'**
  String get ribbonTabSendReceive;

  /// No description provided for @ribbonTabFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get ribbonTabFolder;

  /// No description provided for @ribbonTabView.
  ///
  /// In de, this message translates to:
  /// **'Ansicht'**
  String get ribbonTabView;

  /// No description provided for @ribbonNewMail.
  ///
  /// In de, this message translates to:
  /// **'Neue E-Mail'**
  String get ribbonNewMail;

  /// No description provided for @ribbonNewEvent.
  ///
  /// In de, this message translates to:
  /// **'Neuer Termin'**
  String get ribbonNewEvent;

  /// No description provided for @ribbonNewTask.
  ///
  /// In de, this message translates to:
  /// **'Neue Aufgabe'**
  String get ribbonNewTask;

  /// No description provided for @ribbonNewContact.
  ///
  /// In de, this message translates to:
  /// **'Neuer Kontakt'**
  String get ribbonNewContact;

  /// No description provided for @ribbonGroupNew.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get ribbonGroupNew;

  /// No description provided for @ribbonGroupActions.
  ///
  /// In de, this message translates to:
  /// **'Aktionen'**
  String get ribbonGroupActions;

  /// No description provided for @ribbonRefresh.
  ///
  /// In de, this message translates to:
  /// **'Aktualisieren'**
  String get ribbonRefresh;

  /// No description provided for @ribbonOptions.
  ///
  /// In de, this message translates to:
  /// **'Optionen'**
  String get ribbonOptions;

  /// No description provided for @ribbonGroupSendReceive.
  ///
  /// In de, this message translates to:
  /// **'Senden und Empfangen'**
  String get ribbonGroupSendReceive;

  /// No description provided for @ribbonAllFolders.
  ///
  /// In de, this message translates to:
  /// **'Alle Ordner'**
  String get ribbonAllFolders;

  /// No description provided for @ribbonUpdateFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner aktualisieren'**
  String get ribbonUpdateFolder;

  /// No description provided for @ribbonGroupConnection.
  ///
  /// In de, this message translates to:
  /// **'Verbindung'**
  String get ribbonGroupConnection;

  /// No description provided for @ribbonWorkOnline.
  ///
  /// In de, this message translates to:
  /// **'Online arbeiten'**
  String get ribbonWorkOnline;

  /// No description provided for @ribbonWorkOffline.
  ///
  /// In de, this message translates to:
  /// **'Offline arbeiten'**
  String get ribbonWorkOffline;

  /// No description provided for @ribbonShowProgress.
  ///
  /// In de, this message translates to:
  /// **'Fortschritt anzeigen'**
  String get ribbonShowProgress;

  /// No description provided for @ribbonNewFolder.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get ribbonNewFolder;

  /// No description provided for @ribbonGroupFolderActions.
  ///
  /// In de, this message translates to:
  /// **'Ordneraktionen'**
  String get ribbonGroupFolderActions;

  /// No description provided for @ribbonRename.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get ribbonRename;

  /// No description provided for @ribbonDeleteFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner löschen'**
  String get ribbonDeleteFolder;

  /// No description provided for @ribbonMarkAllRead.
  ///
  /// In de, this message translates to:
  /// **'Alle als gelesen'**
  String get ribbonMarkAllRead;

  /// No description provided for @ribbonGroupLayout.
  ///
  /// In de, this message translates to:
  /// **'Layout'**
  String get ribbonGroupLayout;

  /// No description provided for @ribbonFolderPane.
  ///
  /// In de, this message translates to:
  /// **'Ordnerbereich'**
  String get ribbonFolderPane;

  /// No description provided for @ribbonReadingPane.
  ///
  /// In de, this message translates to:
  /// **'Lesebereich'**
  String get ribbonReadingPane;

  /// No description provided for @ribbonGroupCurrentView.
  ///
  /// In de, this message translates to:
  /// **'Aktuelle Ansicht'**
  String get ribbonGroupCurrentView;

  /// No description provided for @ribbonSort.
  ///
  /// In de, this message translates to:
  /// **'Sortieren'**
  String get ribbonSort;

  /// No description provided for @ribbonZoom.
  ///
  /// In de, this message translates to:
  /// **'Zoom'**
  String get ribbonZoom;

  /// No description provided for @ribbonGroupProfile.
  ///
  /// In de, this message translates to:
  /// **'Profil'**
  String get ribbonGroupProfile;

  /// No description provided for @ribbonImportExport.
  ///
  /// In de, this message translates to:
  /// **'Import/Export'**
  String get ribbonImportExport;

  /// No description provided for @ribbonGroupApplication.
  ///
  /// In de, this message translates to:
  /// **'Anwendung'**
  String get ribbonGroupApplication;

  /// No description provided for @ribbonGroupDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf'**
  String get ribbonGroupDraft;

  /// No description provided for @ribbonGroupRespond.
  ///
  /// In de, this message translates to:
  /// **'Antworten'**
  String get ribbonGroupRespond;

  /// No description provided for @ribbonGroupDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get ribbonGroupDelete;

  /// No description provided for @ribbonGroupTags.
  ///
  /// In de, this message translates to:
  /// **'Kategorien'**
  String get ribbonGroupTags;

  /// No description provided for @ribbonFollowUp.
  ///
  /// In de, this message translates to:
  /// **'Nachverfolgen'**
  String get ribbonFollowUp;

  /// No description provided for @ribbonSynchronize.
  ///
  /// In de, this message translates to:
  /// **'Synchronisieren'**
  String get ribbonSynchronize;

  /// No description provided for @folderShowSubfolders.
  ///
  /// In de, this message translates to:
  /// **'Unterordner anzeigen'**
  String get folderShowSubfolders;

  /// No description provided for @folderHideSubfolders.
  ///
  /// In de, this message translates to:
  /// **'Unterordner ausblenden'**
  String get folderHideSubfolders;

  /// No description provided for @paneResizeTooltip.
  ///
  /// In de, this message translates to:
  /// **'Ziehen, um die Breite zu ändern · Doppelklick: Standardbreite'**
  String get paneResizeTooltip;

  /// No description provided for @folderAddFavorite.
  ///
  /// In de, this message translates to:
  /// **'Zu Favoriten hinzufügen'**
  String get folderAddFavorite;

  /// No description provided for @folderRemoveFavorite.
  ///
  /// In de, this message translates to:
  /// **'Aus Favoriten entfernen'**
  String get folderRemoveFavorite;

  /// No description provided for @folderMarkAllRead.
  ///
  /// In de, this message translates to:
  /// **'Alle als gelesen markieren'**
  String get folderMarkAllRead;

  /// No description provided for @folderEmpty.
  ///
  /// In de, this message translates to:
  /// **'Ordner leeren'**
  String get folderEmpty;

  /// No description provided for @folderNew.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get folderNew;

  /// No description provided for @folderRename.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get folderRename;

  /// No description provided for @folderDelete.
  ///
  /// In de, this message translates to:
  /// **'Ordner löschen'**
  String get folderDelete;

  /// No description provided for @shellEmptyFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'„{folder}“ leeren?'**
  String shellEmptyFolderTitle(String folder);

  /// No description provided for @shellEmptyFolderLocalMessage.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Nachricht wird endgültig gelöscht. Das lässt sich nicht rückgängig machen.} other{{count} Nachrichten werden endgültig gelöscht. Das lässt sich nicht rückgängig machen.}}'**
  String shellEmptyFolderLocalMessage(int count);

  /// No description provided for @shellEmptyFolderRemoteMessage.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Nachricht wird endgültig gelöscht, beim nächsten Abgleich auch auf dem Server. Das lässt sich nicht rückgängig machen.} other{{count} Nachrichten werden endgültig gelöscht, beim nächsten Abgleich auch auf dem Server. Das lässt sich nicht rückgängig machen.}}'**
  String shellEmptyFolderRemoteMessage(int count);

  /// No description provided for @shellEmptyFolderGraphMessage.
  ///
  /// In de, this message translates to:
  /// **'Erfasst werden nur Nachrichten, die in diesem Ordner bereits auf diesem Gerät gespeichert sind. Beim nächsten Abgleich werden sie auch auf dem Server endgültig gelöscht, sofern sie noch in diesem Ordner liegen. Das lässt sich nicht rückgängig machen.'**
  String get shellEmptyFolderGraphMessage;

  /// No description provided for @shellFolderAlreadyEmpty.
  ///
  /// In de, this message translates to:
  /// **'„{folder}“ ist bereits leer.'**
  String shellFolderAlreadyEmpty(String folder);

  /// No description provided for @shellFolderEmptied.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Nachricht aus „{folder}“ wurde gelöscht.} other{{count} Nachrichten aus „{folder}“ wurden gelöscht.}}'**
  String shellFolderEmptied(int count, String folder);

  /// No description provided for @shellFolderEmptiedWithKept.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Nachricht aus „{folder}“ wurde gelöscht; {kept} bleiben, bis ihre Änderungen beim Server angekommen sind.} other{{count} Nachrichten aus „{folder}“ wurden gelöscht; {kept} bleiben, bis ihre Änderungen beim Server angekommen sind.}}'**
  String shellFolderEmptiedWithKept(int count, String folder, int kept);

  /// No description provided for @messageListCount.
  ///
  /// In de, this message translates to:
  /// **'{count} Elemente'**
  String messageListCount(int count);

  /// No description provided for @messageListCountOfTotal.
  ///
  /// In de, this message translates to:
  /// **'{shown} von {total} Elementen'**
  String messageListCountOfTotal(int shown, int total);

  /// No description provided for @messageFilterAll.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get messageFilterAll;

  /// No description provided for @messageFilterUnread.
  ///
  /// In de, this message translates to:
  /// **'Ungelesen'**
  String get messageFilterUnread;

  /// No description provided for @messageFilterMenu.
  ///
  /// In de, this message translates to:
  /// **'Sortieren und filtern'**
  String get messageFilterMenu;

  /// No description provided for @messageFilterAllMessages.
  ///
  /// In de, this message translates to:
  /// **'Alle Nachrichten'**
  String get messageFilterAllMessages;

  /// No description provided for @messageFilterUnreadOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur ungelesen'**
  String get messageFilterUnreadOnly;

  /// No description provided for @messageFilterFlaggedOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur markiert'**
  String get messageFilterFlaggedOnly;

  /// No description provided for @messageListFirstSync.
  ///
  /// In de, this message translates to:
  /// **'Deine E-Mails werden geladen …\nDie neuesten Nachrichten erscheinen gleich.'**
  String get messageListFirstSync;

  /// No description provided for @messageListEmpty.
  ///
  /// In de, this message translates to:
  /// **'Keine Nachrichten gefunden'**
  String get messageListEmpty;

  /// No description provided for @messageLoadingOlder.
  ///
  /// In de, this message translates to:
  /// **'Ältere Nachrichten werden geladen …'**
  String get messageLoadingOlder;

  /// No description provided for @messageLoadOlder.
  ///
  /// In de, this message translates to:
  /// **'Ältere Nachrichten laden'**
  String get messageLoadOlder;

  /// No description provided for @messageEditDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf bearbeiten'**
  String get messageEditDraft;

  /// No description provided for @messageOpen.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get messageOpen;

  /// No description provided for @messageReply.
  ///
  /// In de, this message translates to:
  /// **'Antworten'**
  String get messageReply;

  /// No description provided for @messageReplyAll.
  ///
  /// In de, this message translates to:
  /// **'Allen antworten'**
  String get messageReplyAll;

  /// No description provided for @messageForward.
  ///
  /// In de, this message translates to:
  /// **'Weiterleiten'**
  String get messageForward;

  /// No description provided for @messageAnsweredMark.
  ///
  /// In de, this message translates to:
  /// **'Beantwortet'**
  String get messageAnsweredMark;

  /// No description provided for @messageForwardedMark.
  ///
  /// In de, this message translates to:
  /// **'Weitergeleitet'**
  String get messageForwardedMark;

  /// No description provided for @conversationTitle.
  ///
  /// In de, this message translates to:
  /// **'Konversation ({count})'**
  String conversationTitle(int count);

  /// No description provided for @conversationShow.
  ///
  /// In de, this message translates to:
  /// **'Frühere und spätere Nachrichten dieser Konversation anzeigen'**
  String get conversationShow;

  /// No description provided for @conversationHide.
  ///
  /// In de, this message translates to:
  /// **'Konversation ausblenden'**
  String get conversationHide;

  /// No description provided for @conversationCurrent.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht'**
  String get conversationCurrent;

  /// No description provided for @conversationOpen.
  ///
  /// In de, this message translates to:
  /// **'In eigenem Fenster öffnen'**
  String get conversationOpen;

  /// No description provided for @messageOriginTooltip.
  ///
  /// In de, this message translates to:
  /// **'Konto: {account}\nOrdner: {folder}'**
  String messageOriginTooltip(String account, String folder);

  /// No description provided for @messageOriginAccountTooltip.
  ///
  /// In de, this message translates to:
  /// **'Konto: {account}'**
  String messageOriginAccountTooltip(String account);

  /// No description provided for @mailLinkInvalid.
  ///
  /// In de, this message translates to:
  /// **'Ungültiger Link: {url}'**
  String mailLinkInvalid(String url);

  /// No description provided for @mailLinkBlocked.
  ///
  /// In de, this message translates to:
  /// **'Dieser Link-Typ wird aus Sicherheitsgründen nicht geöffnet: {url}'**
  String mailLinkBlocked(String url);

  /// No description provided for @mailLinkNotOpened.
  ///
  /// In de, this message translates to:
  /// **'Der Link konnte nicht geöffnet werden: {url}'**
  String mailLinkNotOpened(String url);

  /// No description provided for @mailLinkOpen.
  ///
  /// In de, this message translates to:
  /// **'Link öffnen'**
  String get mailLinkOpen;

  /// No description provided for @mailLinkCopy.
  ///
  /// In de, this message translates to:
  /// **'Link kopieren'**
  String get mailLinkCopy;

  /// No description provided for @mailLinkCopyAddress.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse kopieren'**
  String get mailLinkCopyAddress;

  /// No description provided for @mailLinkCopied.
  ///
  /// In de, this message translates to:
  /// **'Link kopiert'**
  String get mailLinkCopied;

  /// No description provided for @mailLinkAddressCopied.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse kopiert'**
  String get mailLinkAddressCopied;

  /// No description provided for @attachmentOpen.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get attachmentOpen;

  /// No description provided for @attachmentDownloadAndOpen.
  ///
  /// In de, this message translates to:
  /// **'Vom Server laden und öffnen'**
  String get attachmentDownloadAndOpen;

  /// No description provided for @attachmentMoreActions.
  ///
  /// In de, this message translates to:
  /// **'Weitere Aktionen'**
  String get attachmentMoreActions;

  /// No description provided for @attachmentNotOpened.
  ///
  /// In de, this message translates to:
  /// **'Anhang konnte nicht geöffnet werden'**
  String get attachmentNotOpened;

  /// No description provided for @attachmentNoViewer.
  ///
  /// In de, this message translates to:
  /// **'Für „{fileName}“ ist keine App zum Öffnen eingerichtet. Speichern Sie die Datei über den Pfeil daneben.'**
  String attachmentNoViewer(String fileName);

  /// No description provided for @attachmentBlockedTitle.
  ///
  /// In de, this message translates to:
  /// **'Anhang wird nicht geöffnet'**
  String get attachmentBlockedTitle;

  /// No description provided for @attachmentBlockedMessage.
  ///
  /// In de, this message translates to:
  /// **'„{fileName}“ kann beim Öffnen Programme ausführen und wird deshalb nicht direkt geöffnet. Wenn Sie dem Absender vertrauen, speichern Sie die Datei über den Pfeil daneben.'**
  String attachmentBlockedMessage(String fileName);

  /// No description provided for @linkedTextEdit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get linkedTextEdit;

  /// No description provided for @advancedSearchOpen.
  ///
  /// In de, this message translates to:
  /// **'Erweiterte Suche: nach Absender, Empfänger, Betreff, Zeitraum oder Anhang filtern'**
  String get advancedSearchOpen;

  /// No description provided for @advancedSearchTitle.
  ///
  /// In de, this message translates to:
  /// **'Erweiterte Suche'**
  String get advancedSearchTitle;

  /// No description provided for @advancedSearchWords.
  ///
  /// In de, this message translates to:
  /// **'Suchbegriffe'**
  String get advancedSearchWords;

  /// No description provided for @advancedSearchWordsHint.
  ///
  /// In de, this message translates to:
  /// **'Überall gesucht, beste Treffer zuerst'**
  String get advancedSearchWordsHint;

  /// No description provided for @advancedSearchFrom.
  ///
  /// In de, this message translates to:
  /// **'Von'**
  String get advancedSearchFrom;

  /// No description provided for @advancedSearchFromHint.
  ///
  /// In de, this message translates to:
  /// **'Name, Adresse oder @domain.de'**
  String get advancedSearchFromHint;

  /// No description provided for @advancedSearchTo.
  ///
  /// In de, this message translates to:
  /// **'An'**
  String get advancedSearchTo;

  /// No description provided for @advancedSearchToHint.
  ///
  /// In de, this message translates to:
  /// **'Name oder Adresse eines Empfängers'**
  String get advancedSearchToHint;

  /// No description provided for @advancedSearchSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff enthält'**
  String get advancedSearchSubject;

  /// No description provided for @advancedSearchText.
  ///
  /// In de, this message translates to:
  /// **'Text enthält'**
  String get advancedSearchText;

  /// No description provided for @advancedSearchSince.
  ///
  /// In de, this message translates to:
  /// **'Empfangen ab'**
  String get advancedSearchSince;

  /// No description provided for @advancedSearchUntil.
  ///
  /// In de, this message translates to:
  /// **'Empfangen bis'**
  String get advancedSearchUntil;

  /// No description provided for @advancedSearchPickDate.
  ///
  /// In de, this message translates to:
  /// **'Datum wählen'**
  String get advancedSearchPickDate;

  /// No description provided for @advancedSearchClearDate.
  ///
  /// In de, this message translates to:
  /// **'Datum entfernen'**
  String get advancedSearchClearDate;

  /// No description provided for @advancedSearchAttachments.
  ///
  /// In de, this message translates to:
  /// **'Nur Mails mit Anhang'**
  String get advancedSearchAttachments;

  /// No description provided for @advancedSearchSyntax.
  ///
  /// In de, this message translates to:
  /// **'Tipp: Filter lassen sich auch direkt ins Suchfeld schreiben, z. B. von:anna betreff:Rechnung ab:01.01.2025 anhang:ja'**
  String get advancedSearchSyntax;

  /// No description provided for @advancedSearchReset.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen'**
  String get advancedSearchReset;

  /// No description provided for @advancedSearchSubmit.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get advancedSearchSubmit;

  /// No description provided for @searchScopeCurrentFolder.
  ///
  /// In de, this message translates to:
  /// **'Aktueller Ordner'**
  String get searchScopeCurrentFolder;

  /// No description provided for @searchScopeCurrentFolderHint.
  ///
  /// In de, this message translates to:
  /// **'Nur der ausgewählte Ordner'**
  String get searchScopeCurrentFolderHint;

  /// No description provided for @searchScopeSubfolders.
  ///
  /// In de, this message translates to:
  /// **'Unterordner'**
  String get searchScopeSubfolders;

  /// No description provided for @searchScopeSubfoldersHint.
  ///
  /// In de, this message translates to:
  /// **'Der ausgewählte Ordner und alle Ordner darunter'**
  String get searchScopeSubfoldersHint;

  /// No description provided for @searchScopeCurrentMailbox.
  ///
  /// In de, this message translates to:
  /// **'Aktuelles Postfach'**
  String get searchScopeCurrentMailbox;

  /// No description provided for @searchScopeCurrentMailboxHint.
  ///
  /// In de, this message translates to:
  /// **'Alle Ordner des Kontos'**
  String get searchScopeCurrentMailboxHint;

  /// No description provided for @searchScopeAllMailboxes.
  ///
  /// In de, this message translates to:
  /// **'Alle Postfächer'**
  String get searchScopeAllMailboxes;

  /// No description provided for @searchScopeAllMailboxesHint.
  ///
  /// In de, this message translates to:
  /// **'Alle Konten mit allen Ordnern'**
  String get searchScopeAllMailboxesHint;

  /// No description provided for @searchScopeTooltip.
  ///
  /// In de, this message translates to:
  /// **'Suchbereich: {scope}'**
  String searchScopeTooltip(String scope);

  /// No description provided for @messageMarkRead.
  ///
  /// In de, this message translates to:
  /// **'Als gelesen markieren'**
  String get messageMarkRead;

  /// No description provided for @messageMarkUnread.
  ///
  /// In de, this message translates to:
  /// **'Als ungelesen markieren'**
  String get messageMarkUnread;

  /// No description provided for @messageClearFlag.
  ///
  /// In de, this message translates to:
  /// **'Nachverfolgung löschen'**
  String get messageClearFlag;

  /// No description provided for @messageFlagForFollowUp.
  ///
  /// In de, this message translates to:
  /// **'Zur Nachverfolgung'**
  String get messageFlagForFollowUp;

  /// No description provided for @messageArchive.
  ///
  /// In de, this message translates to:
  /// **'Archivieren'**
  String get messageArchive;

  /// No description provided for @messageMove.
  ///
  /// In de, this message translates to:
  /// **'Verschieben'**
  String get messageMove;

  /// No description provided for @messageNotJunk.
  ///
  /// In de, this message translates to:
  /// **'Kein Spam'**
  String get messageNotJunk;

  /// No description provided for @messageMarkJunk.
  ///
  /// In de, this message translates to:
  /// **'Als Spam behandeln'**
  String get messageMarkJunk;

  /// No description provided for @messageDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get messageDelete;

  /// No description provided for @messageMoveToTrash.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb'**
  String get messageMoveToTrash;

  /// No description provided for @messageDeleteForGood.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen'**
  String get messageDeleteForGood;

  /// No description provided for @shellDeleteForGoodTitle.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen?'**
  String get shellDeleteForGoodTitle;

  /// No description provided for @shellDeleteForGoodLocalMessage.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wird endgültig gelöscht. Das lässt sich nicht rückgängig machen.'**
  String shellDeleteForGoodLocalMessage(String subject);

  /// No description provided for @shellDeleteForGoodRemoteMessage.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wird endgültig gelöscht, beim nächsten Abgleich auch auf dem Server. Das lässt sich nicht rückgängig machen.'**
  String shellDeleteForGoodRemoteMessage(String subject);

  /// No description provided for @shellDeletedForGood.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wurde endgültig gelöscht.'**
  String shellDeletedForGood(String subject);

  /// No description provided for @shellDeleteForGoodKept.
  ///
  /// In de, this message translates to:
  /// **'Der Entwurf wartet noch auf den Abgleich mit dem Server und kann erst danach gelöscht werden.'**
  String get shellDeleteForGoodKept;

  /// No description provided for @messageQuoteTitle.
  ///
  /// In de, this message translates to:
  /// **'--- Ursprüngliche Nachricht ---'**
  String get messageQuoteTitle;

  /// No description provided for @messageQuoteDate.
  ///
  /// In de, this message translates to:
  /// **'Datum'**
  String get messageQuoteDate;

  /// No description provided for @messageQuoteSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get messageQuoteSubject;

  /// No description provided for @mailPersonalAccountSender.
  ///
  /// In de, this message translates to:
  /// **'Persönliches Konto <{address}>'**
  String mailPersonalAccountSender(String address);

  /// No description provided for @mailPromptCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get mailPromptCancel;

  /// No description provided for @mailPromptSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get mailPromptSave;

  /// No description provided for @readingNoDisplayableRemoteImages.
  ///
  /// In de, this message translates to:
  /// **'Die Serverkopie enthält keine darstellbaren externen Bilder.'**
  String get readingNoDisplayableRemoteImages;

  /// No description provided for @readingNoMessageSelected.
  ///
  /// In de, this message translates to:
  /// **'Keine Nachricht ausgewählt'**
  String get readingNoMessageSelected;

  /// No description provided for @readingImapDraftSynced.
  ///
  /// In de, this message translates to:
  /// **'IMAP-Entwurf · Lokal bearbeitbar und synchronisiert'**
  String get readingImapDraftSynced;

  /// No description provided for @readingLocalDraftPending.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Entwurf · IMAP-Synchronisierung ausstehend'**
  String get readingLocalDraftPending;

  /// No description provided for @readingServerDraft.
  ///
  /// In de, this message translates to:
  /// **'Serverentwurf · Beim Bearbeiten lädt MAICENTA ihn vollständig herunter'**
  String get readingServerDraft;

  /// No description provided for @readingSafeHtmlImagesLoaded.
  ///
  /// In de, this message translates to:
  /// **'Sichere HTML-Ansicht · Externe Bilder für diese Nachricht geladen · Skripte blockiert'**
  String get readingSafeHtmlImagesLoaded;

  /// No description provided for @readingSafeHtmlImagesBlocked.
  ///
  /// In de, this message translates to:
  /// **'Sichere HTML-Ansicht · Externe Bilder und Skripte sind blockiert'**
  String get readingSafeHtmlImagesBlocked;

  /// No description provided for @readingSafeHtmlContentBlocked.
  ///
  /// In de, this message translates to:
  /// **'Sichere HTML-Ansicht · Skripte und externe Inhalte sind blockiert'**
  String get readingSafeHtmlContentBlocked;

  /// No description provided for @readingLoadImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder laden'**
  String get readingLoadImages;

  /// No description provided for @readingReloadContent.
  ///
  /// In de, this message translates to:
  /// **'Inhalt erneut laden'**
  String get readingReloadContent;

  /// No description provided for @readingMessageWithoutText.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht enthält keinen Text.'**
  String get readingMessageWithoutText;

  /// No description provided for @readingOnlyRemoteImages.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht enthält keinen lokal darstellbaren Text. Sie besteht möglicherweise nur aus externen Bildern.'**
  String get readingOnlyRemoteImages;

  /// No description provided for @readingNoLocalText.
  ///
  /// In de, this message translates to:
  /// **'Für diese Nachricht ist kein darstellbarer Text lokal gespeichert. Der Inhalt kann erneut vom Mailserver geladen werden.'**
  String get readingNoLocalText;

  /// No description provided for @readingLoadingContent.
  ///
  /// In de, this message translates to:
  /// **'Inhalt wird vom Mailserver geladen …'**
  String get readingLoadingContent;

  /// No description provided for @readingAttachmentDetails.
  ///
  /// In de, this message translates to:
  /// **'{type} · {size}'**
  String readingAttachmentDetails(String type, String size);

  /// No description provided for @readingAttachmentDetailsOnServer.
  ///
  /// In de, this message translates to:
  /// **'{type} · {size} · Auf Server'**
  String readingAttachmentDetailsOnServer(String type, String size);

  /// No description provided for @readingSaveAs.
  ///
  /// In de, this message translates to:
  /// **'Speichern unter …'**
  String get readingSaveAs;

  /// No description provided for @readingDownloadAndSave.
  ///
  /// In de, this message translates to:
  /// **'Vom Server laden und speichern …'**
  String get readingDownloadAndSave;

  /// No description provided for @readingAttachmentPending.
  ///
  /// In de, this message translates to:
  /// **'Anhang ist auf dem Mailserver vorhanden, lokal aber noch nicht verfügbar. Erneut synchronisieren oder Größenlimit prüfen.'**
  String get readingAttachmentPending;

  /// No description provided for @readingDraftTo.
  ///
  /// In de, this message translates to:
  /// **'An: {recipients}'**
  String readingDraftTo(String recipients);

  /// No description provided for @readingNoRecipientYet.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Empfänger'**
  String get readingNoRecipientYet;

  /// No description provided for @readingSenderTo.
  ///
  /// In de, this message translates to:
  /// **'{email}  ·  an {recipients}'**
  String readingSenderTo(String email, String recipients);

  /// No description provided for @readingRecipientMe.
  ///
  /// In de, this message translates to:
  /// **'mich ({address})'**
  String readingRecipientMe(String address);

  /// No description provided for @readingRecipientsUnknown.
  ///
  /// In de, this message translates to:
  /// **'unbekannte Empfänger'**
  String get readingRecipientsUnknown;

  /// No description provided for @readingRecipientsShow.
  ///
  /// In de, this message translates to:
  /// **'Alle Empfänger anzeigen'**
  String get readingRecipientsShow;

  /// No description provided for @readingRecipientsHide.
  ///
  /// In de, this message translates to:
  /// **'Empfänger ausblenden'**
  String get readingRecipientsHide;

  /// No description provided for @readingAddressFrom.
  ///
  /// In de, this message translates to:
  /// **'Von'**
  String get readingAddressFrom;

  /// No description provided for @readingAddressTo.
  ///
  /// In de, this message translates to:
  /// **'An'**
  String get readingAddressTo;

  /// No description provided for @readingAddressCc.
  ///
  /// In de, this message translates to:
  /// **'Cc'**
  String get readingAddressCc;

  /// No description provided for @readingAddressBcc.
  ///
  /// In de, this message translates to:
  /// **'Bcc'**
  String get readingAddressBcc;

  /// No description provided for @readingMoreActions.
  ///
  /// In de, this message translates to:
  /// **'Weitere Aktionen'**
  String get readingMoreActions;

  /// No description provided for @statusMailCounts.
  ///
  /// In de, this message translates to:
  /// **'Elemente: {items} · Ungelesen: {unread}'**
  String statusMailCounts(int items, int unread);

  /// No description provided for @statusMailCountsPending.
  ///
  /// In de, this message translates to:
  /// **'Elemente: {items} · Ungelesen: {unread} · {pending} ausstehend'**
  String statusMailCountsPending(int items, int unread, int pending);

  /// No description provided for @statusSyncRemaining.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung läuft · noch {count} Nachrichten'**
  String statusSyncRemaining(int count);

  /// No description provided for @statusSyncRunning.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung läuft …'**
  String get statusSyncRunning;

  /// No description provided for @statusOfflineLocalData.
  ///
  /// In de, this message translates to:
  /// **'Offline · lokaler Datenbestand'**
  String get statusOfflineLocalData;

  /// No description provided for @statusAllFoldersAvailable.
  ///
  /// In de, this message translates to:
  /// **'Alle Ordner sind verfügbar'**
  String get statusAllFoldersAvailable;

  /// No description provided for @statusZoom.
  ///
  /// In de, this message translates to:
  /// **'{percent} %'**
  String statusZoom(int percent);

  /// No description provided for @statusDisconnected.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung'**
  String get statusDisconnected;

  /// No description provided for @connectionMissingTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung'**
  String get connectionMissingTitle;

  /// No description provided for @connectionMissingMessage.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA erreicht deine Server gerade nicht. Deine Konten, Mails und Termine bleiben gespeichert, und du musst dich nicht neu anmelden. Sobald die Verbindung wieder da ist, gleicht MAICENTA von selbst ab.'**
  String get connectionMissingMessage;

  /// No description provided for @connectionInterceptedMessage.
  ///
  /// In de, this message translates to:
  /// **'Dieses Netzwerk lässt MAICENTA nicht zu deinen Servern durch. In einem öffentlichen WLAN öffne den Browser und melde dich dort beim WLAN an. Deine Daten bleiben gespeichert; danach gleicht MAICENTA von selbst ab.'**
  String get connectionInterceptedMessage;

  /// No description provided for @statusLocalOfflineMode.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Offline-Modus'**
  String get statusLocalOfflineMode;

  /// No description provided for @statusLocalOnlineMode.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Online-Modus'**
  String get statusLocalOnlineMode;

  /// No description provided for @startupLogoLabel.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA-Logo'**
  String get startupLogoLabel;

  /// No description provided for @startupFailedTitle.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA konnte nicht gestartet werden'**
  String get startupFailedTitle;

  /// No description provided for @startupFailedExplanation.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Profildatenbank oder der Rust-Core konnte nicht geöffnet werden.'**
  String get startupFailedExplanation;

  /// No description provided for @startupDownloadCurrentVersion.
  ///
  /// In de, this message translates to:
  /// **'Aktuelle Version herunterladen'**
  String get startupDownloadCurrentVersion;

  /// No description provided for @shellSearchFailed.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Profilsuche ist fehlgeschlagen: {error}'**
  String shellSearchFailed(String error);

  /// No description provided for @shellContentNotAvailableOffline.
  ///
  /// In de, this message translates to:
  /// **'Der Inhalt dieser katalogisierten Nachricht ist noch nicht lokal verfügbar.'**
  String get shellContentNotAvailableOffline;

  /// No description provided for @shellLoadingContent.
  ///
  /// In de, this message translates to:
  /// **'Nachrichteninhalt wird sicher vom IMAP-Server geladen …'**
  String get shellLoadingContent;

  /// No description provided for @shellMessageRemovedOnServer.
  ///
  /// In de, this message translates to:
  /// **'Die Nachricht wurde inzwischen auf dem IMAP-Server entfernt und lokal aus dem Katalog gelöscht.'**
  String get shellMessageRemovedOnServer;

  /// No description provided for @shellContentUnavailableTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachrichteninhalt nicht verfügbar'**
  String get shellContentUnavailableTitle;

  /// No description provided for @shellContentUnavailableMessage.
  ///
  /// In de, this message translates to:
  /// **'Die Metadaten bleiben durchsuchbar. Der Inhalt konnte nicht vom IMAP-Server geladen werden.\n\n{error}'**
  String shellContentUnavailableMessage(String error);

  /// No description provided for @shellLoadOlderFailed.
  ///
  /// In de, this message translates to:
  /// **'Ältere Nachrichten konnten nicht geladen werden: {error}'**
  String shellLoadOlderFailed(String error);

  /// No description provided for @shellDraftsOpenWithEdit.
  ///
  /// In de, this message translates to:
  /// **'Entwürfe werden mit „Entwurf bearbeiten“ geöffnet.'**
  String get shellDraftsOpenWithEdit;

  /// No description provided for @shellDraftCannotBeForwarded.
  ///
  /// In de, this message translates to:
  /// **'Ein Entwurf kann nicht weitergeleitet werden.'**
  String get shellDraftCannotBeForwarded;

  /// No description provided for @shellForwardLoadingAttachments.
  ///
  /// In de, this message translates to:
  /// **'Anhänge für die Weiterleitung werden geladen …'**
  String get shellForwardLoadingAttachments;

  /// No description provided for @shellForwardAttachmentsMissing.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Ein Anhang konnte nicht übernommen werden: {names}} other{{count} Anhänge konnten nicht übernommen werden: {names}}}'**
  String shellForwardAttachmentsMissing(int count, String names);

  /// No description provided for @shellDraftNotEditableTitle.
  ///
  /// In de, this message translates to:
  /// **'Entwurf kann nicht bearbeitet werden'**
  String get shellDraftNotEditableTitle;

  /// No description provided for @shellDraftNotEditableMessage.
  ///
  /// In de, this message translates to:
  /// **'Text oder Anhänge dieses Entwurfs liegen nur auf dem Server. Sobald du wieder online bist, lädt MAICENTA ihn beim Bearbeiten vollständig herunter.'**
  String get shellDraftNotEditableMessage;

  /// No description provided for @shellFormattingSimplified.
  ///
  /// In de, this message translates to:
  /// **'Bilder aus dem Web und Tabellen kann der Editor nicht übernehmen. Sie wurden vereinfacht oder ausgelassen.'**
  String get shellFormattingSimplified;

  /// No description provided for @shellDraftPreparing.
  ///
  /// In de, this message translates to:
  /// **'Entwurf wird vollständig vom Server geladen …'**
  String get shellDraftPreparing;

  /// No description provided for @shellDraftPrepareFailed.
  ///
  /// In de, this message translates to:
  /// **'Der Entwurf bleibt schreibgeschützt, damit beim Bearbeiten nichts verloren geht.\n\n{error}'**
  String shellDraftPrepareFailed(String error);

  /// No description provided for @shellUndo.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get shellUndo;

  /// No description provided for @shellMoveUndone.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ ist wieder im vorherigen Ordner.'**
  String shellMoveUndone(String subject);

  /// No description provided for @shellOfflineSavedAsDraft.
  ///
  /// In de, this message translates to:
  /// **'Offline-Modus: Die Nachricht wird als lokaler Entwurf gespeichert.'**
  String get shellOfflineSavedAsDraft;

  /// No description provided for @shellSmtpSendFailedTitle.
  ///
  /// In de, this message translates to:
  /// **'SMTP-Versand fehlgeschlagen'**
  String get shellSmtpSendFailedTitle;

  /// No description provided for @shellSmtpSendFailedMessage.
  ///
  /// In de, this message translates to:
  /// **'Die Nachricht wurde nicht als gesendet abgelegt.\n\n{error}'**
  String shellSmtpSendFailedMessage(String error);

  /// No description provided for @shellEmptyMessage.
  ///
  /// In de, this message translates to:
  /// **'(Leere Nachricht)'**
  String get shellEmptyMessage;

  /// No description provided for @shellSenderMe.
  ///
  /// In de, this message translates to:
  /// **'Ich'**
  String get shellSenderMe;

  /// No description provided for @shellSenderDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf'**
  String get shellSenderDraft;

  /// No description provided for @shellTimeNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt'**
  String get shellTimeNow;

  /// No description provided for @shellSentViaSmtp.
  ///
  /// In de, this message translates to:
  /// **'Die Nachricht wurde über SMTP gesendet und lokal abgelegt.'**
  String get shellSentViaSmtp;

  /// No description provided for @shellSentLocally.
  ///
  /// In de, this message translates to:
  /// **'Die Nachricht wurde lokal unter „Gesendet“ abgelegt.'**
  String get shellSentLocally;

  /// No description provided for @shellDraftSavedQueued.
  ///
  /// In de, this message translates to:
  /// **'Der Entwurf wurde lokal gespeichert und für IMAP vorgemerkt.'**
  String get shellDraftSavedQueued;

  /// No description provided for @shellDraftSavedLocally.
  ///
  /// In de, this message translates to:
  /// **'Der Entwurf wurde lokal gespeichert.'**
  String get shellDraftSavedLocally;

  /// No description provided for @shellDraftSavedImap.
  ///
  /// In de, this message translates to:
  /// **'Der Entwurf wurde lokal und im IMAP-Konto gespeichert.'**
  String get shellDraftSavedImap;

  /// No description provided for @shellOldImapDraftRemoved.
  ///
  /// In de, this message translates to:
  /// **'{notice} Der alte IMAP-Entwurf wurde entfernt.'**
  String shellOldImapDraftRemoved(String notice);

  /// No description provided for @shellImapWarning.
  ///
  /// In de, this message translates to:
  /// **'{notice} IMAP: {warning}'**
  String shellImapWarning(String notice, String warning);

  /// No description provided for @shellImapRetryLater.
  ///
  /// In de, this message translates to:
  /// **'{notice} Der IMAP-Abgleich wird später erneut versucht: {error}'**
  String shellImapRetryLater(String notice, String error);

  /// No description provided for @shellMessageMovedToFolder.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wurde nach „{folder}“ verschoben.'**
  String shellMessageMovedToFolder(String subject, String folder);

  /// No description provided for @shellFolderFallback.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get shellFolderFallback;

  /// No description provided for @shellMoveAcrossAccounts.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten können derzeit nur innerhalb desselben Kontos verschoben werden.'**
  String get shellMoveAcrossAccounts;

  /// No description provided for @shellMessageArchived.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wurde archiviert.'**
  String shellMessageArchived(String subject);

  /// No description provided for @shellMessageTrashed.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wurde in den Papierkorb verschoben.'**
  String shellMessageTrashed(String subject);

  /// No description provided for @shellMessageMarkedJunk.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wurde als Spam behandelt.'**
  String shellMessageMarkedJunk(String subject);

  /// No description provided for @shellMessageMarkedNotJunk.
  ///
  /// In de, this message translates to:
  /// **'„{subject}“ wurde als „Kein Spam“ behandelt.'**
  String shellMessageMarkedNotJunk(String subject);

  /// No description provided for @shellNoMatchingImapFolder.
  ///
  /// In de, this message translates to:
  /// **'Für dieses Konto ist kein passender IMAP-Ordner verfügbar.'**
  String get shellNoMatchingImapFolder;

  /// No description provided for @shellNoMessageSelected.
  ///
  /// In de, this message translates to:
  /// **'Keine Nachricht ausgewählt.'**
  String get shellNoMessageSelected;

  /// No description provided for @shellFlagRemoved.
  ///
  /// In de, this message translates to:
  /// **'Markierung entfernt.'**
  String get shellFlagRemoved;

  /// No description provided for @shellMessageFlagged.
  ///
  /// In de, this message translates to:
  /// **'Nachricht markiert.'**
  String get shellMessageFlagged;

  /// No description provided for @shellMarkedAllRead.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{count} Nachrichten wurden als gelesen markiert.}}'**
  String shellMarkedAllRead(int count);

  /// No description provided for @shellAccountRemovalInProgress.
  ///
  /// In de, this message translates to:
  /// **'Ein Konto wird gerade entfernt. Danach kann erneut synchronisiert werden.'**
  String get shellAccountRemovalInProgress;

  /// No description provided for @shellSyncAlreadyRunning.
  ///
  /// In de, this message translates to:
  /// **'Die Synchronisierung läuft bereits.'**
  String get shellSyncAlreadyRunning;

  /// No description provided for @shellOfflineSyncUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Offline-Modus aktiv: Der lokale Datenbestand ist verfügbar.'**
  String get shellOfflineSyncUnavailable;

  /// No description provided for @shellSetUpAccountFirst.
  ///
  /// In de, this message translates to:
  /// **'Bitte zuerst ein Konto einrichten.'**
  String get shellSetUpAccountFirst;

  /// No description provided for @shellSyncRunning.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung läuft …'**
  String get shellSyncRunning;

  /// No description provided for @shellCatalogStalled.
  ///
  /// In de, this message translates to:
  /// **'Der Nachrichtenkatalog macht momentan keinen weiteren Fortschritt. Er wird beim nächsten Abgleich erneut versucht.'**
  String get shellCatalogStalled;

  /// No description provided for @shellCatalogContinues.
  ///
  /// In de, this message translates to:
  /// **'{remaining, plural, other{Der Suchkatalog wird im Hintergrund fortgesetzt: noch {remaining} Nachrichten.}}'**
  String shellCatalogContinues(int remaining);

  /// No description provided for @shellDavSummary.
  ///
  /// In de, this message translates to:
  /// **'Kalender und Kontakte: {uploaded} gesendet, {downloaded} empfangen, {removed} entfernt.'**
  String shellDavSummary(int uploaded, int downloaded, int removed);

  /// No description provided for @shellCatalogSummary.
  ///
  /// In de, this message translates to:
  /// **'{catalogued, plural, other{{catalogued} Nachrichten sind lokal katalogisiert ({delta} Delta-, {full} Vollabgleich, {qresync} QRESYNC).}}'**
  String shellCatalogSummary(int catalogued, int delta, int full, int qresync);

  /// No description provided for @shellSyncCompletedTitle.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung abgeschlossen'**
  String get shellSyncCompletedTitle;

  /// No description provided for @shellSyncCompletedWarnings.
  ///
  /// In de, this message translates to:
  /// **'Deine Konten wurden abgeglichen. Dabei ist Folgendes aufgefallen:\n\n{warnings}'**
  String shellSyncCompletedWarnings(String warnings);

  /// No description provided for @shellSyncFailedTitle.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierung fehlgeschlagen'**
  String get shellSyncFailedTitle;

  /// No description provided for @shellSyncFailedMessage.
  ///
  /// In de, this message translates to:
  /// **'Der lokale Datenbestand bleibt verfügbar.\n\n{error}'**
  String shellSyncFailedMessage(String error);

  /// No description provided for @shellOfflineEnabled.
  ///
  /// In de, this message translates to:
  /// **'Offline-Modus aktiviert.'**
  String get shellOfflineEnabled;

  /// No description provided for @shellOnlinePrepared.
  ///
  /// In de, this message translates to:
  /// **'Online-Modus vorbereitet.'**
  String get shellOnlinePrepared;

  /// No description provided for @shellSortNotice.
  ///
  /// In de, this message translates to:
  /// **'Sortierung: {label}'**
  String shellSortNotice(String label);

  /// No description provided for @shellSortRelevance.
  ///
  /// In de, this message translates to:
  /// **'Relevanz (beste Treffer zuerst)'**
  String get shellSortRelevance;

  /// No description provided for @shellSortReceived.
  ///
  /// In de, this message translates to:
  /// **'Empfangsreihenfolge'**
  String get shellSortReceived;

  /// No description provided for @shellSortSender.
  ///
  /// In de, this message translates to:
  /// **'Absender'**
  String get shellSortSender;

  /// No description provided for @shellSortSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get shellSortSubject;

  /// No description provided for @shellSortSize.
  ///
  /// In de, this message translates to:
  /// **'Größe (größte zuerst)'**
  String get shellSortSize;

  /// No description provided for @messageSortMenu.
  ///
  /// In de, this message translates to:
  /// **'Sortierung ändern'**
  String get messageSortMenu;

  /// No description provided for @messageSizeUnknown.
  ///
  /// In de, this message translates to:
  /// **'Größe noch unbekannt – sie wird beim nächsten Abgleich ermittelt'**
  String get messageSizeUnknown;

  /// No description provided for @messageSizeTooltip.
  ///
  /// In de, this message translates to:
  /// **'Größe auf dem Server: {size}'**
  String messageSizeTooltip(String size);

  /// No description provided for @largestMessagesMenu.
  ///
  /// In de, this message translates to:
  /// **'Größte E-Mails anzeigen'**
  String get largestMessagesMenu;

  /// No description provided for @largestMessagesTitle.
  ///
  /// In de, this message translates to:
  /// **'Größte E-Mails · {account}'**
  String largestMessagesTitle(String account);

  /// No description provided for @shellReadingZoom.
  ///
  /// In de, this message translates to:
  /// **'Lesezoom: {percent} %'**
  String shellReadingZoom(int percent);

  /// No description provided for @shellNewFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get shellNewFolderTitle;

  /// No description provided for @shellFolderNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Ordnername'**
  String get shellFolderNameLabel;

  /// No description provided for @shellVirtualFavoritesNoRename.
  ///
  /// In de, this message translates to:
  /// **'Virtuelle Favoriten können nicht umbenannt werden.'**
  String get shellVirtualFavoritesNoRename;

  /// No description provided for @shellOnlyOwnFoldersRename.
  ///
  /// In de, this message translates to:
  /// **'Nur selbst erstellte lokale Ordner können umbenannt werden.'**
  String get shellOnlyOwnFoldersRename;

  /// No description provided for @shellRenameFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'Ordner umbenennen'**
  String get shellRenameFolderTitle;

  /// No description provided for @shellNewNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Neuer Name'**
  String get shellNewNameLabel;

  /// No description provided for @shellOnlyOwnFoldersDelete.
  ///
  /// In de, this message translates to:
  /// **'Nur selbst erstellte lokale Ordner können gelöscht werden.'**
  String get shellOnlyOwnFoldersDelete;

  /// No description provided for @shellLocalFolderDeleted.
  ///
  /// In de, this message translates to:
  /// **'Der lokale Ordner wurde gelöscht; enthaltene Nachrichten liegen im Posteingang.'**
  String get shellLocalFolderDeleted;

  /// No description provided for @shellEventSaved.
  ///
  /// In de, this message translates to:
  /// **'Der Termin wurde gespeichert.'**
  String get shellEventSaved;

  /// No description provided for @shellEventDeleted.
  ///
  /// In de, this message translates to:
  /// **'Der Termin wurde gelöscht.'**
  String get shellEventDeleted;

  /// No description provided for @workspaceTaskCreated.
  ///
  /// In de, this message translates to:
  /// **'Die Aufgabe wurde angelegt.'**
  String get workspaceTaskCreated;

  /// No description provided for @workspaceTaskDeleted.
  ///
  /// In de, this message translates to:
  /// **'Die Aufgabe wurde gelöscht.'**
  String get workspaceTaskDeleted;

  /// No description provided for @workspaceDeleteTaskTitle.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe löschen?'**
  String get workspaceDeleteTaskTitle;

  /// No description provided for @workspaceDeletedPermanently.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wird endgültig entfernt.'**
  String workspaceDeletedPermanently(String name);

  /// No description provided for @workspaceContactSaved.
  ///
  /// In de, this message translates to:
  /// **'Der Kontakt wurde gespeichert.'**
  String get workspaceContactSaved;

  /// No description provided for @workspaceContactDeleted.
  ///
  /// In de, this message translates to:
  /// **'Der Kontakt wurde gelöscht.'**
  String get workspaceContactDeleted;

  /// No description provided for @workspaceDeleteContactTitle.
  ///
  /// In de, this message translates to:
  /// **'Kontakt löschen?'**
  String get workspaceDeleteContactTitle;

  /// No description provided for @workspaceCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get workspaceCancel;

  /// No description provided for @workspaceDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get workspaceDelete;

  /// No description provided for @workspaceClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get workspaceClose;

  /// No description provided for @workspaceSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get workspaceSave;

  /// No description provided for @workspaceReminderAllDay.
  ///
  /// In de, this message translates to:
  /// **'Ganztägig am {date}'**
  String workspaceReminderAllDay(String date);

  /// No description provided for @workspaceReminderStarts.
  ///
  /// In de, this message translates to:
  /// **'Beginn: {dateTime}'**
  String workspaceReminderStarts(String dateTime);

  /// No description provided for @workspaceReminderNoDueDate.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe ohne Fälligkeitsdatum'**
  String get workspaceReminderNoDueDate;

  /// No description provided for @workspaceReminderDue.
  ///
  /// In de, this message translates to:
  /// **'Fällig am {date}'**
  String workspaceReminderDue(String date);

  /// No description provided for @workspaceUpdatesOffline.
  ///
  /// In de, this message translates to:
  /// **'Im Offline-Modus wird nicht nach Updates gesucht.'**
  String get workspaceUpdatesOffline;

  /// No description provided for @workspaceUpToDate.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA ist auf dem neuesten Stand.'**
  String get workspaceUpToDate;

  /// No description provided for @workspaceUpdateCheckFailedTitle.
  ///
  /// In de, this message translates to:
  /// **'Update-Suche fehlgeschlagen'**
  String get workspaceUpdateCheckFailedTitle;

  /// No description provided for @workspaceUpdateCheckFailedMessage.
  ///
  /// In de, this message translates to:
  /// **'Die Release-Liste konnte nicht abgerufen werden.\n\n{error}'**
  String workspaceUpdateCheckFailedMessage(String error);

  /// No description provided for @workspaceChangeNotSavedTitle.
  ///
  /// In de, this message translates to:
  /// **'Änderung nicht gespeichert'**
  String get workspaceChangeNotSavedTitle;

  /// No description provided for @workspaceChangeNotSavedMessage.
  ///
  /// In de, this message translates to:
  /// **'Die lokale Datenbank konnte die Änderung nicht übernehmen.\n\n{error}'**
  String workspaceChangeNotSavedMessage(String error);

  /// No description provided for @workspaceAttachmentSaved.
  ///
  /// In de, this message translates to:
  /// **'„{fileName}“ wurde gespeichert.'**
  String workspaceAttachmentSaved(String fileName);

  /// No description provided for @workspaceAttachmentNotSaved.
  ///
  /// In de, this message translates to:
  /// **'Anhang konnte nicht gespeichert werden'**
  String get workspaceAttachmentNotSaved;

  /// No description provided for @workspaceModuleCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get workspaceModuleCalendar;

  /// No description provided for @workspaceModuleTasks.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben'**
  String get workspaceModuleTasks;

  /// No description provided for @workspaceModuleContacts.
  ///
  /// In de, this message translates to:
  /// **'Kontakte'**
  String get workspaceModuleContacts;

  /// No description provided for @workspaceNotificationsTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get workspaceNotificationsTitle;

  /// No description provided for @workspaceNotificationsMessage.
  ///
  /// In de, this message translates to:
  /// **'Keine neuen Benachrichtigungen. Der lokale Workspace ist bereit.'**
  String get workspaceNotificationsMessage;

  /// No description provided for @workspaceSettingsTitle.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get workspaceSettingsTitle;

  /// No description provided for @workspaceSettingsMessage.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz: Externe Mail-Inhalte werden blockiert. Der Offline-Modus kann im Reiter „Senden/Empfangen“ geändert werden.'**
  String get workspaceSettingsMessage;

  /// No description provided for @workspaceAppModulesTitle.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA-Module'**
  String get workspaceAppModulesTitle;

  /// No description provided for @workspaceAppModulesMessage.
  ///
  /// In de, this message translates to:
  /// **'E-Mail, Kalender, Aufgaben und Kontakte sind unten im klassischen Navigationsbereich verfügbar.'**
  String get workspaceAppModulesMessage;

  /// No description provided for @workspaceSyncStatusTitle.
  ///
  /// In de, this message translates to:
  /// **'Synchronisierungsstatus'**
  String get workspaceSyncStatusTitle;

  /// No description provided for @workspaceSyncNoPending.
  ///
  /// In de, this message translates to:
  /// **'Keine ausstehenden Serveränderungen.'**
  String get workspaceSyncNoPending;

  /// No description provided for @workspaceSyncPending.
  ///
  /// In de, this message translates to:
  /// **'{count} Serveränderungen warten auf den nächsten IMAP-Abgleich.'**
  String workspaceSyncPending(int count);

  /// No description provided for @workspaceSyncRunning.
  ///
  /// In de, this message translates to:
  /// **'Der Abgleich mit den Konten läuft.'**
  String get workspaceSyncRunning;

  /// No description provided for @workspaceSyncCatalogRemaining.
  ///
  /// In de, this message translates to:
  /// **'{count} Nachrichtenmetadaten werden noch katalogisiert.'**
  String workspaceSyncCatalogRemaining(int count);

  /// No description provided for @workspaceSyncLastPass.
  ///
  /// In de, this message translates to:
  /// **'Letzter Abgleich: {delta} Ordner per Delta, {full} als Vollabgleich.'**
  String workspaceSyncLastPass(int delta, int full);

  /// No description provided for @workspaceSyncQresync.
  ///
  /// In de, this message translates to:
  /// **'{count} Ordner nutzten QRESYNC für Löschungsänderungen.'**
  String workspaceSyncQresync(int count);

  /// No description provided for @workspaceMyCalendars.
  ///
  /// In de, this message translates to:
  /// **'MEINE KALENDER'**
  String get workspaceMyCalendars;

  /// No description provided for @workspacePersonalCalendar.
  ///
  /// In de, this message translates to:
  /// **'Persönlicher Kalender'**
  String get workspacePersonalCalendar;

  /// No description provided for @workspaceConnectCalendarAccount.
  ///
  /// In de, this message translates to:
  /// **'Kalenderkonto verbinden'**
  String get workspaceConnectCalendarAccount;

  /// No description provided for @workspaceTaskLists.
  ///
  /// In de, this message translates to:
  /// **'AUFGABENLISTEN'**
  String get workspaceTaskLists;

  /// No description provided for @workspaceAddressBooks.
  ///
  /// In de, this message translates to:
  /// **'ADRESSBÜCHER'**
  String get workspaceAddressBooks;

  /// No description provided for @workspaceMyContacts.
  ///
  /// In de, this message translates to:
  /// **'Meine Kontakte'**
  String get workspaceMyContacts;

  /// No description provided for @workspaceCalendarSummary.
  ///
  /// In de, this message translates to:
  /// **'{events} Termine · {today} heute'**
  String workspaceCalendarSummary(int events, int today);

  /// No description provided for @workspaceTasksSummary.
  ///
  /// In de, this message translates to:
  /// **'{open} offene Aufgaben'**
  String workspaceTasksSummary(int open);

  /// No description provided for @workspaceTasksSummaryOverdue.
  ///
  /// In de, this message translates to:
  /// **'{open} offene Aufgaben · {overdue} überfällig'**
  String workspaceTasksSummaryOverdue(int open, int overdue);

  /// No description provided for @workspaceContactsSummary.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Kontakt} other{{count} Kontakte}}'**
  String workspaceContactsSummary(int count);

  /// No description provided for @workspaceMoreAppsTitle.
  ///
  /// In de, this message translates to:
  /// **'Weitere Apps'**
  String get workspaceMoreAppsTitle;

  /// No description provided for @workspaceMoreAppsMessage.
  ///
  /// In de, this message translates to:
  /// **'Notizen, Vault, Assistant und Erweiterungen folgen in späteren Roadmap-Phasen.'**
  String get workspaceMoreAppsMessage;

  /// No description provided for @accountsRemoveTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto entfernen?'**
  String get accountsRemoveTitle;

  /// No description provided for @accountsRemoveMailMessage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ und alle lokal zwischengespeicherten Nachrichten dieses Kontos werden entfernt. Auf dem Mailserver bleiben die Nachrichten unverändert.'**
  String accountsRemoveMailMessage(String name);

  /// No description provided for @accountsRemoveConfirm.
  ///
  /// In de, this message translates to:
  /// **'Konto entfernen'**
  String get accountsRemoveConfirm;

  /// No description provided for @accountsNotSavedTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto nicht gespeichert'**
  String get accountsNotSavedTitle;

  /// No description provided for @accountsNotSavedMailMessage.
  ///
  /// In de, this message translates to:
  /// **'Konfiguration oder verschlüsselter Profilspeicher ist fehlgeschlagen.\n\n{error}'**
  String accountsNotSavedMailMessage(String error);

  /// No description provided for @accountsSavedSyncStarts.
  ///
  /// In de, this message translates to:
  /// **'Konto gespeichert. Die erste Synchronisierung startet.'**
  String get accountsSavedSyncStarts;

  /// No description provided for @accountsNotSavedDavMessage.
  ///
  /// In de, this message translates to:
  /// **'Der Server konnte nicht erreicht werden oder das verschlüsselte Profil hat die Änderung nicht übernommen.\n\n{error}'**
  String accountsNotSavedDavMessage(String error);

  /// No description provided for @accountsDavSaved.
  ///
  /// In de, this message translates to:
  /// **'Konto gespeichert. Kalender und Kontakte werden abgeglichen.'**
  String get accountsDavSaved;

  /// No description provided for @accountsRemoveDavMessage.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wird mit allen lokal gespeicherten Kalendern, Aufgabenlisten und Adressbüchern dieses Kontos entfernt. Auf dem Server bleibt alles unverändert.'**
  String accountsRemoveDavMessage(String name);

  /// No description provided for @accountsRemoved.
  ///
  /// In de, this message translates to:
  /// **'Das Konto wurde entfernt.'**
  String get accountsRemoved;

  /// No description provided for @accountsAliasesNotSavedTitle.
  ///
  /// In de, this message translates to:
  /// **'Absenderadressen nicht gespeichert'**
  String get accountsAliasesNotSavedTitle;

  /// No description provided for @accountsAliasesNotSavedMessage.
  ///
  /// In de, this message translates to:
  /// **'Das verschlüsselte Profil konnte nicht aktualisiert werden.\n\n{error}'**
  String accountsAliasesNotSavedMessage(String error);

  /// No description provided for @accountsNoAliasesLeft.
  ///
  /// In de, this message translates to:
  /// **'Keine Aliase mehr für {name}.'**
  String accountsNoAliasesLeft(String name);

  /// No description provided for @accountsAliasesSaved.
  ///
  /// In de, this message translates to:
  /// **'Absenderadressen gespeichert. Wähle sie beim Schreiben im Feld „Von“.'**
  String get accountsAliasesSaved;

  /// No description provided for @accountsNotRemovedTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto nicht entfernt'**
  String get accountsNotRemovedTitle;

  /// No description provided for @accountsNotRemovedMessage.
  ///
  /// In de, this message translates to:
  /// **'Das verschlüsselte Profil hat die Änderung nicht übernommen. „{name}“ bleibt eingerichtet.\n\n{error}'**
  String accountsNotRemovedMessage(String name, String error);

  /// No description provided for @accountsRemovedFromProfile.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ und seine Zugangsdaten wurden aus dem Profil entfernt.'**
  String accountsRemovedFromProfile(String name);

  /// No description provided for @accountsMailSection.
  ///
  /// In de, this message translates to:
  /// **'E-MAIL-KONTEN'**
  String get accountsMailSection;

  /// No description provided for @accountsNoMailAccount.
  ///
  /// In de, this message translates to:
  /// **'Noch kein echtes Mailkonto eingerichtet. Füge ein IMAP-/SMTP-Konto hinzu, um Nachrichten zu synchronisieren.'**
  String get accountsNoMailAccount;

  /// No description provided for @accountsAliasCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Alias} other{{count} Aliase}}'**
  String accountsAliasCount(int count);

  /// No description provided for @accountsNotSyncedYet.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht synchronisiert'**
  String get accountsNotSyncedYet;

  /// No description provided for @accountsLastSynced.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt synchronisiert: {dateTime}'**
  String accountsLastSynced(String dateTime);

  /// No description provided for @accountsDavLastSynced.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt: {dateTime}'**
  String accountsDavLastSynced(String dateTime);

  /// No description provided for @accountsEdit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get accountsEdit;

  /// No description provided for @accountsSenderAddresses.
  ///
  /// In de, this message translates to:
  /// **'Absenderadressen'**
  String get accountsSenderAddresses;

  /// No description provided for @accountsRemove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get accountsRemove;

  /// No description provided for @accountsDavSection.
  ///
  /// In de, this message translates to:
  /// **'KALENDER- UND KONTAKTKONTEN (CALDAV/CARDDAV)'**
  String get accountsDavSection;

  /// No description provided for @accountsNoDavAccount.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Kalender- oder Kontaktkonto verbunden. Ein CalDAV/CardDAV-Konto gleicht Kalender, Aufgabenlisten und Adressbücher in beide Richtungen ab.'**
  String get accountsNoDavAccount;

  /// No description provided for @accountsConnectDav.
  ///
  /// In de, this message translates to:
  /// **'Kalender/Kontakte verbinden'**
  String get accountsConnectDav;

  /// No description provided for @accountsAddMail.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Konto hinzufügen'**
  String get accountsAddMail;

  /// No description provided for @profileTransferTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil sichern oder wiederherstellen'**
  String get profileTransferTitle;

  /// No description provided for @profileTransferMessage.
  ///
  /// In de, this message translates to:
  /// **'Eine vollständige Profilsicherung enthält Konten, Nachrichten, Anhänge, Kalender, Aufgaben, Kontakte und Zugangsdaten. Sie ist immer mit einem eigenen Exportpasswort verschlüsselt.'**
  String get profileTransferMessage;

  /// No description provided for @profileImport.
  ///
  /// In de, this message translates to:
  /// **'Importieren'**
  String get profileImport;

  /// No description provided for @profileCreateBackup.
  ///
  /// In de, this message translates to:
  /// **'Sicherung erstellen'**
  String get profileCreateBackup;

  /// No description provided for @profileFileType.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA-Profil'**
  String get profileFileType;

  /// No description provided for @profileBackupCreatedTitle.
  ///
  /// In de, this message translates to:
  /// **'Profilsicherung erstellt'**
  String get profileBackupCreatedTitle;

  /// No description provided for @profileBackupCreatedMessage.
  ///
  /// In de, this message translates to:
  /// **'Das vollständige verschlüsselte Profil wurde gespeichert unter:\n\n{path}\n\nBewahre das Exportpasswort getrennt auf. Ohne dieses Passwort kann die Sicherung nicht wiederhergestellt werden.'**
  String profileBackupCreatedMessage(String path);

  /// No description provided for @profileExportFailed.
  ///
  /// In de, this message translates to:
  /// **'Export fehlgeschlagen'**
  String get profileExportFailed;

  /// No description provided for @profileReplaceTitle.
  ///
  /// In de, this message translates to:
  /// **'Aktuelles Profil ersetzen?'**
  String get profileReplaceTitle;

  /// No description provided for @profileReplaceMessage.
  ///
  /// In de, this message translates to:
  /// **'Die ausgewählte Sicherung ersetzt das aktuell geöffnete lokale Profil. Während des Imports bleibt eine Rückrollkopie erhalten.'**
  String get profileReplaceMessage;

  /// No description provided for @profileRestore.
  ///
  /// In de, this message translates to:
  /// **'Profil wiederherstellen'**
  String get profileRestore;

  /// No description provided for @profileRestoredTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil wiederhergestellt'**
  String get profileRestoredTitle;

  /// No description provided for @profileRestoredMessage.
  ///
  /// In de, this message translates to:
  /// **'Konten, lokale Daten und enthaltene Zugangsdaten wurden aus der verschlüsselten Sicherung übernommen.'**
  String get profileRestoredMessage;

  /// No description provided for @profileImportFailed.
  ///
  /// In de, this message translates to:
  /// **'Import fehlgeschlagen'**
  String get profileImportFailed;

  /// No description provided for @profileSetExportPassword.
  ///
  /// In de, this message translates to:
  /// **'Exportpasswort festlegen'**
  String get profileSetExportPassword;

  /// No description provided for @profileExportPassword.
  ///
  /// In de, this message translates to:
  /// **'Exportpasswort'**
  String get profileExportPassword;

  /// No description provided for @profilePassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get profilePassword;

  /// No description provided for @profilePasswordHelper.
  ///
  /// In de, this message translates to:
  /// **'Mindestens 12 Zeichen; nicht wiederherstellbar'**
  String get profilePasswordHelper;

  /// No description provided for @profileRepeatPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort wiederholen'**
  String get profileRepeatPassword;

  /// No description provided for @profilePasswordTooShort.
  ///
  /// In de, this message translates to:
  /// **'Mindestens 12 Zeichen erforderlich'**
  String get profilePasswordTooShort;

  /// No description provided for @profilePasswordsDoNotMatch.
  ///
  /// In de, this message translates to:
  /// **'Die Passwörter stimmen nicht überein'**
  String get profilePasswordsDoNotMatch;

  /// No description provided for @profileEncrypt.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsseln'**
  String get profileEncrypt;

  /// No description provided for @profileUnlock.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get profileUnlock;

  /// No description provided for @profileLocalTitle.
  ///
  /// In de, this message translates to:
  /// **'Lokales Profil'**
  String get profileLocalTitle;

  /// No description provided for @profileNoMailAccount.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Mailkonto eingerichtet.\n\nUnter Datei → Kontoeinstellungen fügst du ein Konto hinzu.'**
  String get profileNoMailAccount;

  /// No description provided for @optionsTitle.
  ///
  /// In de, this message translates to:
  /// **'Optionen'**
  String get optionsTitle;

  /// No description provided for @optionsDarkMode.
  ///
  /// In de, this message translates to:
  /// **'Dunkler Modus'**
  String get optionsDarkMode;

  /// No description provided for @optionsDarkModeSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Darstellung für dieses Profil verwenden'**
  String get optionsDarkModeSubtitle;

  /// No description provided for @optionsOfflineMode.
  ///
  /// In de, this message translates to:
  /// **'Offline-Modus'**
  String get optionsOfflineMode;

  /// No description provided for @optionsOfflineModeSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Keine Netzwerkverbindungen aufbauen'**
  String get optionsOfflineModeSubtitle;

  /// No description provided for @optionsShowFolderPane.
  ///
  /// In de, this message translates to:
  /// **'Ordnerbereich anzeigen'**
  String get optionsShowFolderPane;

  /// No description provided for @optionsShowReadingPane.
  ///
  /// In de, this message translates to:
  /// **'Lesebereich anzeigen'**
  String get optionsShowReadingPane;

  /// No description provided for @optionsHtmlFilter.
  ///
  /// In de, this message translates to:
  /// **'HTML-Sicherheitsfilter'**
  String get optionsHtmlFilter;

  /// No description provided for @optionsAlwaysOn.
  ///
  /// In de, this message translates to:
  /// **'Immer aktiv'**
  String get optionsAlwaysOn;

  /// No description provided for @optionsAutomaticUpdates.
  ///
  /// In de, this message translates to:
  /// **'Automatisch nach Updates suchen'**
  String get optionsAutomaticUpdates;

  /// No description provided for @optionsAutomaticUpdatesSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Einmal täglich die Releases auf GitHub prüfen'**
  String get optionsAutomaticUpdatesSubtitle;

  /// No description provided for @optionsAutomaticUpdatesUnsupported.
  ///
  /// In de, this message translates to:
  /// **'Nur in mit dem Installer eingerichteten Versionen verfügbar'**
  String get optionsAutomaticUpdatesUnsupported;

  /// No description provided for @optionsCheckForUpdates.
  ///
  /// In de, this message translates to:
  /// **'Nach Updates suchen'**
  String get optionsCheckForUpdates;

  /// No description provided for @optionsAbout.
  ///
  /// In de, this message translates to:
  /// **'Über MAICENTA'**
  String get optionsAbout;

  /// No description provided for @optionsAboutSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Version, Plattform, Lizenzen und Fehlermeldung'**
  String get optionsAboutSubtitle;

  /// No description provided for @optionsDone.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get optionsDone;

  /// No description provided for @composePersonalSender.
  ///
  /// In de, this message translates to:
  /// **'Persönliches Konto <{address}>'**
  String composePersonalSender(String address);

  /// No description provided for @composeEditorPlaceholder.
  ///
  /// In de, this message translates to:
  /// **'Nachricht verfassen …'**
  String get composeEditorPlaceholder;

  /// No description provided for @composeDropFilesHere.
  ///
  /// In de, this message translates to:
  /// **'Dateien hier ablegen'**
  String get composeDropFilesHere;

  /// No description provided for @composeDropFilesHint.
  ///
  /// In de, this message translates to:
  /// **'Die Dateien werden als Anhänge hinzugefügt.'**
  String get composeDropFilesHint;

  /// No description provided for @composeSend.
  ///
  /// In de, this message translates to:
  /// **'Senden'**
  String get composeSend;

  /// No description provided for @composeFrom.
  ///
  /// In de, this message translates to:
  /// **'Von'**
  String get composeFrom;

  /// No description provided for @composeTo.
  ///
  /// In de, this message translates to:
  /// **'An'**
  String get composeTo;

  /// No description provided for @composeToHint.
  ///
  /// In de, this message translates to:
  /// **'Name oder E-Mail-Adresse eingeben'**
  String get composeToHint;

  /// No description provided for @composeCcHint.
  ///
  /// In de, this message translates to:
  /// **'Kopieempfänger hinzufügen'**
  String get composeCcHint;

  /// No description provided for @composeBccHint.
  ///
  /// In de, this message translates to:
  /// **'Blindkopieempfänger hinzufügen'**
  String get composeBccHint;

  /// No description provided for @composeSuggestionRemove.
  ///
  /// In de, this message translates to:
  /// **'Aus den Vorschlägen entfernen'**
  String get composeSuggestionRemove;

  /// No description provided for @composeSuggestionContact.
  ///
  /// In de, this message translates to:
  /// **'Aus deinen Kontakten'**
  String get composeSuggestionContact;

  /// No description provided for @composeSuggestionRecent.
  ///
  /// In de, this message translates to:
  /// **'Du hast schon an diese Adresse geschrieben'**
  String get composeSuggestionRecent;

  /// No description provided for @composeSuggestionsLabel.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge für Empfänger'**
  String get composeSuggestionsLabel;

  /// No description provided for @composeSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get composeSubject;

  /// No description provided for @composeSubjectHint.
  ///
  /// In de, this message translates to:
  /// **'Betreff hinzufügen'**
  String get composeSubjectHint;

  /// No description provided for @composeGroupDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf'**
  String get composeGroupDraft;

  /// No description provided for @composeSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get composeSave;

  /// No description provided for @composeClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get composeClose;

  /// No description provided for @composeGroupShowFields.
  ///
  /// In de, this message translates to:
  /// **'Felder anzeigen'**
  String get composeGroupShowFields;

  /// No description provided for @composeGroupFollowUp.
  ///
  /// In de, this message translates to:
  /// **'Nachverfolgung'**
  String get composeGroupFollowUp;

  /// No description provided for @composeGroupInclude.
  ///
  /// In de, this message translates to:
  /// **'Einschließen'**
  String get composeGroupInclude;

  /// No description provided for @composeAttachFile.
  ///
  /// In de, this message translates to:
  /// **'Datei anfügen'**
  String get composeAttachFile;

  /// No description provided for @composeSignature.
  ///
  /// In de, this message translates to:
  /// **'Signatur'**
  String get composeSignature;

  /// No description provided for @composeGroupTextAndLinks.
  ///
  /// In de, this message translates to:
  /// **'Text und Links'**
  String get composeGroupTextAndLinks;

  /// No description provided for @composeGroupFontAndParagraph.
  ///
  /// In de, this message translates to:
  /// **'Schriftart und Absatz'**
  String get composeGroupFontAndParagraph;

  /// No description provided for @composeGroupTags.
  ///
  /// In de, this message translates to:
  /// **'Kategorien'**
  String get composeGroupTags;

  /// No description provided for @composeGroupText.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get composeGroupText;

  /// No description provided for @composeHighPriority.
  ///
  /// In de, this message translates to:
  /// **'Hohe Priorität'**
  String get composeHighPriority;

  /// No description provided for @composeImportance.
  ///
  /// In de, this message translates to:
  /// **'Wichtigkeit'**
  String get composeImportance;

  /// No description provided for @composeMarkedImportant.
  ///
  /// In de, this message translates to:
  /// **'Die Nachricht ist als wichtig markiert.'**
  String get composeMarkedImportant;

  /// No description provided for @composeSignatureClosing.
  ///
  /// In de, this message translates to:
  /// **'Viele Grüße'**
  String get composeSignatureClosing;

  /// No description provided for @composeAttachConfirm.
  ///
  /// In de, this message translates to:
  /// **'Anfügen'**
  String get composeAttachConfirm;

  /// No description provided for @composeFilePickerFailed.
  ///
  /// In de, this message translates to:
  /// **'Dateiauswahl fehlgeschlagen: {error}'**
  String composeFilePickerFailed(String error);

  /// No description provided for @composeFoldersNotAttachable.
  ///
  /// In de, this message translates to:
  /// **'Ordner können nicht als Anhang abgelegt werden.'**
  String get composeFoldersNotAttachable;

  /// No description provided for @composeTooManyAttachments.
  ///
  /// In de, this message translates to:
  /// **'Es können höchstens 10 Dateien angefügt werden.'**
  String get composeTooManyAttachments;

  /// No description provided for @composeFileUnreadable.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ konnte nicht gelesen werden: {error}'**
  String composeFileUnreadable(String name, String error);

  /// No description provided for @composeAttachmentsTooLarge.
  ///
  /// In de, this message translates to:
  /// **'Die Anhänge dürfen zusammen höchstens 18 MiB groß sein.'**
  String get composeAttachmentsTooLarge;

  /// No description provided for @composeRecipientRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte mindestens einen Empfänger angeben.'**
  String get composeRecipientRequired;

  /// No description provided for @composeSubjectRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Betreff angeben.'**
  String get composeSubjectRequired;

  /// No description provided for @composeNoSubject.
  ///
  /// In de, this message translates to:
  /// **'(Kein Betreff)'**
  String get composeNoSubject;

  /// No description provided for @composeSaveDraftQuestion.
  ///
  /// In de, this message translates to:
  /// **'Entwurf speichern?'**
  String get composeSaveDraftQuestion;

  /// No description provided for @composeSaveDraftPrompt.
  ///
  /// In de, this message translates to:
  /// **'Möchtest du diese Nachricht als Entwurf behalten oder verwerfen?'**
  String get composeSaveDraftPrompt;

  /// No description provided for @composeDiscard.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get composeDiscard;

  /// No description provided for @composeSaveDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf speichern'**
  String get composeSaveDraft;

  /// No description provided for @composeWindowTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Nachricht · HTML'**
  String get composeWindowTitle;

  /// No description provided for @composeCloseWindow.
  ///
  /// In de, this message translates to:
  /// **'Fenster schließen'**
  String get composeCloseWindow;

  /// No description provided for @composeTabFile.
  ///
  /// In de, this message translates to:
  /// **'Datei'**
  String get composeTabFile;

  /// No description provided for @composeTabMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht'**
  String get composeTabMessage;

  /// No description provided for @composeTabFormatText.
  ///
  /// In de, this message translates to:
  /// **'Text formatieren'**
  String get composeTabFormatText;

  /// No description provided for @composeTabInsert.
  ///
  /// In de, this message translates to:
  /// **'Einfügen'**
  String get composeTabInsert;

  /// No description provided for @composeTabOptions.
  ///
  /// In de, this message translates to:
  /// **'Optionen'**
  String get composeTabOptions;

  /// No description provided for @composeRemoveAttachment.
  ///
  /// In de, this message translates to:
  /// **'Anhang entfernen'**
  String get composeRemoveAttachment;

  /// No description provided for @composeOpenAttachment.
  ///
  /// In de, this message translates to:
  /// **'„{fileName}“ öffnen'**
  String composeOpenAttachment(String fileName);

  /// No description provided for @composeAttachmentNoViewer.
  ///
  /// In de, this message translates to:
  /// **'Für „{fileName}“ ist keine App zum Öffnen eingerichtet.'**
  String composeAttachmentNoViewer(String fileName);

  /// No description provided for @composeAttachmentBlocked.
  ///
  /// In de, this message translates to:
  /// **'„{fileName}“ kann beim Öffnen Programme ausführen und wird deshalb nicht aus der Mail heraus geöffnet.'**
  String composeAttachmentBlocked(String fileName);

  /// No description provided for @composeHtmlMail.
  ///
  /// In de, this message translates to:
  /// **'HTML-E-Mail'**
  String get composeHtmlMail;

  /// No description provided for @composeWordCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{count} Wörter}}'**
  String composeWordCount(int count);

  /// No description provided for @composeDraftLocal.
  ///
  /// In de, this message translates to:
  /// **'Entwurf lokal'**
  String get composeDraftLocal;

  /// No description provided for @composeNoExternalContent.
  ///
  /// In de, this message translates to:
  /// **'Keine externen Inhalte'**
  String get composeNoExternalContent;

  /// No description provided for @composeUnsupportedContent.
  ///
  /// In de, this message translates to:
  /// **'[Nicht unterstützter Inhalt]'**
  String get composeUnsupportedContent;

  /// No description provided for @composeImageNotSent.
  ///
  /// In de, this message translates to:
  /// **'Bild aus dem Web'**
  String get composeImageNotSent;

  /// No description provided for @composeImageNotSentHint.
  ///
  /// In de, this message translates to:
  /// **'Bilder aus dem Web werden nicht mitgesendet. Kopiere das Bild selbst, um es einzufügen.'**
  String get composeImageNotSentHint;

  /// No description provided for @composeInsertImage.
  ///
  /// In de, this message translates to:
  /// **'Bild'**
  String get composeInsertImage;

  /// No description provided for @composeInsertImageConfirm.
  ///
  /// In de, this message translates to:
  /// **'Einfügen'**
  String get composeInsertImageConfirm;

  /// No description provided for @composeImageFiles.
  ///
  /// In de, this message translates to:
  /// **'Bilder'**
  String get composeImageFiles;

  /// No description provided for @composeImageUnsupported.
  ///
  /// In de, this message translates to:
  /// **'Nur PNG-, JPEG- und GIF-Bilder können in den Text eingefügt werden.'**
  String get composeImageUnsupported;

  /// No description provided for @composeImageTooLarge.
  ///
  /// In de, this message translates to:
  /// **'Das Bild ist größer als 10 MiB und wurde nicht eingefügt.'**
  String get composeImageTooLarge;

  /// No description provided for @composeTooManyImages.
  ///
  /// In de, this message translates to:
  /// **'Eine Nachricht kann höchstens 20 Bilder im Text enthalten.'**
  String get composeTooManyImages;

  /// No description provided for @composeImagesTooLarge.
  ///
  /// In de, this message translates to:
  /// **'Anhänge und Bilder dürfen zusammen höchstens 18 MiB groß sein.'**
  String get composeImagesTooLarge;

  /// No description provided for @messageWindowNoDisplayableExternalImages.
  ///
  /// In de, this message translates to:
  /// **'Die Serverkopie enthält keine darstellbaren externen Bilder.'**
  String get messageWindowNoDisplayableExternalImages;

  /// No description provided for @messageWindowNoSubject.
  ///
  /// In de, this message translates to:
  /// **'(Kein Betreff)'**
  String get messageWindowNoSubject;

  /// No description provided for @messageWindowTitle.
  ///
  /// In de, this message translates to:
  /// **'{subject} – Nachricht'**
  String messageWindowTitle(String subject);

  /// No description provided for @messageWindowClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get messageWindowClose;

  /// No description provided for @messageWindowTabFile.
  ///
  /// In de, this message translates to:
  /// **'Datei'**
  String get messageWindowTabFile;

  /// No description provided for @messageWindowTabMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht'**
  String get messageWindowTabMessage;

  /// No description provided for @messageWindowTabView.
  ///
  /// In de, this message translates to:
  /// **'Ansicht'**
  String get messageWindowTabView;

  /// No description provided for @messageWindowGroupWindow.
  ///
  /// In de, this message translates to:
  /// **'Fenster'**
  String get messageWindowGroupWindow;

  /// No description provided for @messageWindowGroupAttachments.
  ///
  /// In de, this message translates to:
  /// **'Anlagen'**
  String get messageWindowGroupAttachments;

  /// No description provided for @messageWindowSaveAll.
  ///
  /// In de, this message translates to:
  /// **'Alle speichern'**
  String get messageWindowSaveAll;

  /// No description provided for @messageWindowGroupZoom.
  ///
  /// In de, this message translates to:
  /// **'Zoom'**
  String get messageWindowGroupZoom;

  /// No description provided for @messageWindowZoomOut.
  ///
  /// In de, this message translates to:
  /// **'Kleiner'**
  String get messageWindowZoomOut;

  /// No description provided for @messageWindowZoomPercent.
  ///
  /// In de, this message translates to:
  /// **'{percent} %'**
  String messageWindowZoomPercent(int percent);

  /// No description provided for @messageWindowZoomIn.
  ///
  /// In de, this message translates to:
  /// **'Größer'**
  String get messageWindowZoomIn;

  /// No description provided for @messageWindowGroupHeaders.
  ///
  /// In de, this message translates to:
  /// **'Kopfzeilen'**
  String get messageWindowGroupHeaders;

  /// No description provided for @messageWindowLessDetails.
  ///
  /// In de, this message translates to:
  /// **'Weniger'**
  String get messageWindowLessDetails;

  /// No description provided for @messageWindowMoreDetails.
  ///
  /// In de, this message translates to:
  /// **'Details'**
  String get messageWindowMoreDetails;

  /// No description provided for @messageWindowGroupDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf'**
  String get messageWindowGroupDraft;

  /// No description provided for @messageWindowEditDraft.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get messageWindowEditDraft;

  /// No description provided for @messageWindowGroupRespond.
  ///
  /// In de, this message translates to:
  /// **'Antworten'**
  String get messageWindowGroupRespond;

  /// No description provided for @messageWindowReply.
  ///
  /// In de, this message translates to:
  /// **'Antworten'**
  String get messageWindowReply;

  /// No description provided for @messageWindowReplyAll.
  ///
  /// In de, this message translates to:
  /// **'Allen antworten'**
  String get messageWindowReplyAll;

  /// No description provided for @messageWindowForward.
  ///
  /// In de, this message translates to:
  /// **'Weiterleiten'**
  String get messageWindowForward;

  /// No description provided for @messageWindowGroupTags.
  ///
  /// In de, this message translates to:
  /// **'Markierungen'**
  String get messageWindowGroupTags;

  /// No description provided for @messageWindowMarkRead.
  ///
  /// In de, this message translates to:
  /// **'Gelesen'**
  String get messageWindowMarkRead;

  /// No description provided for @messageWindowMarkUnread.
  ///
  /// In de, this message translates to:
  /// **'Ungelesen'**
  String get messageWindowMarkUnread;

  /// No description provided for @messageWindowFlagged.
  ///
  /// In de, this message translates to:
  /// **'Markiert'**
  String get messageWindowFlagged;

  /// No description provided for @messageWindowFlag.
  ///
  /// In de, this message translates to:
  /// **'Markieren'**
  String get messageWindowFlag;

  /// No description provided for @messageWindowGroupMove.
  ///
  /// In de, this message translates to:
  /// **'Verschieben'**
  String get messageWindowGroupMove;

  /// No description provided for @messageWindowArchive.
  ///
  /// In de, this message translates to:
  /// **'Archivieren'**
  String get messageWindowArchive;

  /// No description provided for @messageWindowMoveToFolder.
  ///
  /// In de, this message translates to:
  /// **'In Ordner verschieben'**
  String get messageWindowMoveToFolder;

  /// No description provided for @messageWindowMove.
  ///
  /// In de, this message translates to:
  /// **'Verschieben'**
  String get messageWindowMove;

  /// No description provided for @messageWindowDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get messageWindowDelete;

  /// No description provided for @messageWindowTo.
  ///
  /// In de, this message translates to:
  /// **'An'**
  String get messageWindowTo;

  /// No description provided for @messageWindowAddressLine.
  ///
  /// In de, this message translates to:
  /// **'{label}: {value}'**
  String messageWindowAddressLine(String label, String value);

  /// No description provided for @messageWindowNotSpecified.
  ///
  /// In de, this message translates to:
  /// **'Nicht angegeben'**
  String get messageWindowNotSpecified;

  /// No description provided for @messageWindowImapDraftSynchronized.
  ///
  /// In de, this message translates to:
  /// **'IMAP-Entwurf · Synchronisiert'**
  String get messageWindowImapDraftSynchronized;

  /// No description provided for @messageWindowLocalDraftPending.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Entwurf · Synchronisierung ausstehend'**
  String get messageWindowLocalDraftPending;

  /// No description provided for @messageWindowSafeViewImagesLoaded.
  ///
  /// In de, this message translates to:
  /// **'Sichere Standard-HTML-Ansicht · Externe Bilder geladen · Skripte blockiert'**
  String get messageWindowSafeViewImagesLoaded;

  /// No description provided for @messageWindowSafeViewImagesBlocked.
  ///
  /// In de, this message translates to:
  /// **'Sichere Standard-HTML-Ansicht · Externe Bilder und Skripte blockiert'**
  String get messageWindowSafeViewImagesBlocked;

  /// No description provided for @messageWindowSafeViewContentBlocked.
  ///
  /// In de, this message translates to:
  /// **'Sichere Standard-HTML-Ansicht · Externe Inhalte blockiert'**
  String get messageWindowSafeViewContentBlocked;

  /// No description provided for @messageWindowLoadImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder laden'**
  String get messageWindowLoadImages;

  /// No description provided for @messageWindowReloadContent.
  ///
  /// In de, this message translates to:
  /// **'Inhalt erneut laden'**
  String get messageWindowReloadContent;

  /// No description provided for @messageWindowOnlyExternalImages.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht enthält keinen lokal darstellbaren Text. Sie besteht möglicherweise nur aus externen Bildern.'**
  String get messageWindowOnlyExternalImages;

  /// No description provided for @messageWindowNoLocalText.
  ///
  /// In de, this message translates to:
  /// **'Für diese Nachricht ist kein darstellbarer Text lokal gespeichert. Der Inhalt kann erneut vom Mailserver geladen werden.'**
  String get messageWindowNoLocalText;

  /// No description provided for @messageWindowStatusUnread.
  ///
  /// In de, this message translates to:
  /// **'Ungelesen'**
  String get messageWindowStatusUnread;

  /// No description provided for @messageWindowStatusRead.
  ///
  /// In de, this message translates to:
  /// **'Gelesen'**
  String get messageWindowStatusRead;

  /// No description provided for @aliasesInvalidAddress.
  ///
  /// In de, this message translates to:
  /// **'„{address}“ ist keine gültige E-Mail-Adresse.'**
  String aliasesInvalidAddress(String address);

  /// No description provided for @aliasesAlreadyPrimary.
  ///
  /// In de, this message translates to:
  /// **'„{address}“ ist bereits die Hauptadresse dieses Kontos.'**
  String aliasesAlreadyPrimary(String address);

  /// No description provided for @aliasesDuplicate.
  ///
  /// In de, this message translates to:
  /// **'„{address}“ ist doppelt eingetragen.'**
  String aliasesDuplicate(String address);

  /// No description provided for @aliasesTitle.
  ///
  /// In de, this message translates to:
  /// **'Absenderadressen · {accountName}'**
  String aliasesTitle(String accountName);

  /// No description provided for @aliasesIntro.
  ///
  /// In de, this message translates to:
  /// **'Trage Aliase ein, die dein Anbieter für dieses Postfach freigegeben hat, zum Beispiel bei Strato, IONOS oder mailbox.org. Beim Schreiben wählst du sie im Feld „Von“. Ob eine Adresse wirklich senden darf, entscheidet der Mailserver.'**
  String get aliasesIntro;

  /// No description provided for @aliasesPrimaryAddress.
  ///
  /// In de, this message translates to:
  /// **'Hauptadresse · {accountName}'**
  String aliasesPrimaryAddress(String accountName);

  /// No description provided for @aliasesAddressLabel.
  ///
  /// In de, this message translates to:
  /// **'Alias-Adresse'**
  String get aliasesAddressLabel;

  /// No description provided for @aliasesAddressHint.
  ///
  /// In de, this message translates to:
  /// **'kontakt@beispiel.de'**
  String get aliasesAddressHint;

  /// No description provided for @aliasesDisplayNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Anzeigename (optional)'**
  String get aliasesDisplayNameLabel;

  /// No description provided for @aliasesRemove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get aliasesRemove;

  /// No description provided for @aliasesAddAddress.
  ///
  /// In de, this message translates to:
  /// **'Adresse hinzufügen'**
  String get aliasesAddAddress;

  /// No description provided for @aliasesCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get aliasesCancel;

  /// No description provided for @aliasesSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get aliasesSave;

  /// No description provided for @datesMonday.
  ///
  /// In de, this message translates to:
  /// **'Montag'**
  String get datesMonday;

  /// No description provided for @datesTuesday.
  ///
  /// In de, this message translates to:
  /// **'Dienstag'**
  String get datesTuesday;

  /// No description provided for @datesWednesday.
  ///
  /// In de, this message translates to:
  /// **'Mittwoch'**
  String get datesWednesday;

  /// No description provided for @datesThursday.
  ///
  /// In de, this message translates to:
  /// **'Donnerstag'**
  String get datesThursday;

  /// No description provided for @datesFriday.
  ///
  /// In de, this message translates to:
  /// **'Freitag'**
  String get datesFriday;

  /// No description provided for @datesSaturday.
  ///
  /// In de, this message translates to:
  /// **'Samstag'**
  String get datesSaturday;

  /// No description provided for @datesSunday.
  ///
  /// In de, this message translates to:
  /// **'Sonntag'**
  String get datesSunday;

  /// No description provided for @datesMondayShort.
  ///
  /// In de, this message translates to:
  /// **'Mo'**
  String get datesMondayShort;

  /// No description provided for @datesTuesdayShort.
  ///
  /// In de, this message translates to:
  /// **'Di'**
  String get datesTuesdayShort;

  /// No description provided for @datesWednesdayShort.
  ///
  /// In de, this message translates to:
  /// **'Mi'**
  String get datesWednesdayShort;

  /// No description provided for @datesThursdayShort.
  ///
  /// In de, this message translates to:
  /// **'Do'**
  String get datesThursdayShort;

  /// No description provided for @datesFridayShort.
  ///
  /// In de, this message translates to:
  /// **'Fr'**
  String get datesFridayShort;

  /// No description provided for @datesSaturdayShort.
  ///
  /// In de, this message translates to:
  /// **'Sa'**
  String get datesSaturdayShort;

  /// No description provided for @datesSundayShort.
  ///
  /// In de, this message translates to:
  /// **'So'**
  String get datesSundayShort;

  /// No description provided for @datesJanuary.
  ///
  /// In de, this message translates to:
  /// **'Januar'**
  String get datesJanuary;

  /// No description provided for @datesFebruary.
  ///
  /// In de, this message translates to:
  /// **'Februar'**
  String get datesFebruary;

  /// No description provided for @datesMarch.
  ///
  /// In de, this message translates to:
  /// **'März'**
  String get datesMarch;

  /// No description provided for @datesApril.
  ///
  /// In de, this message translates to:
  /// **'April'**
  String get datesApril;

  /// No description provided for @datesMay.
  ///
  /// In de, this message translates to:
  /// **'Mai'**
  String get datesMay;

  /// No description provided for @datesJune.
  ///
  /// In de, this message translates to:
  /// **'Juni'**
  String get datesJune;

  /// No description provided for @datesJuly.
  ///
  /// In de, this message translates to:
  /// **'Juli'**
  String get datesJuly;

  /// No description provided for @datesAugust.
  ///
  /// In de, this message translates to:
  /// **'August'**
  String get datesAugust;

  /// No description provided for @datesSeptember.
  ///
  /// In de, this message translates to:
  /// **'September'**
  String get datesSeptember;

  /// No description provided for @datesOctober.
  ///
  /// In de, this message translates to:
  /// **'Oktober'**
  String get datesOctober;

  /// No description provided for @datesNovember.
  ///
  /// In de, this message translates to:
  /// **'November'**
  String get datesNovember;

  /// No description provided for @datesDecember.
  ///
  /// In de, this message translates to:
  /// **'Dezember'**
  String get datesDecember;

  /// No description provided for @datesShortDate.
  ///
  /// In de, this message translates to:
  /// **'{day}.{month}.{year}'**
  String datesShortDate(String day, String month, String year);

  /// No description provided for @datesDateTime.
  ///
  /// In de, this message translates to:
  /// **'{date} {time}'**
  String datesDateTime(String date, String time);

  /// No description provided for @datesLongDate.
  ///
  /// In de, this message translates to:
  /// **'{weekday}, {day}. {month} {year}'**
  String datesLongDate(String weekday, String day, String month, String year);

  /// No description provided for @datesMediumDate.
  ///
  /// In de, this message translates to:
  /// **'{day}. {month} {year}'**
  String datesMediumDate(String day, String month, String year);

  /// No description provided for @datesMonthYear.
  ///
  /// In de, this message translates to:
  /// **'{month} {year}'**
  String datesMonthYear(String month, String year);

  /// No description provided for @datesToday.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get datesToday;

  /// No description provided for @datesTomorrow.
  ///
  /// In de, this message translates to:
  /// **'Morgen'**
  String get datesTomorrow;

  /// No description provided for @datesYesterday.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get datesYesterday;

  /// No description provided for @datesDateHint.
  ///
  /// In de, this message translates to:
  /// **'TT.MM.JJJJ'**
  String get datesDateHint;

  /// No description provided for @datesPickDate.
  ///
  /// In de, this message translates to:
  /// **'Datum wählen'**
  String get datesPickDate;

  /// No description provided for @datesDateRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte ein Datum eingeben.'**
  String get datesDateRequired;

  /// No description provided for @datesDateFormatError.
  ///
  /// In de, this message translates to:
  /// **'Format: TT.MM.JJJJ'**
  String get datesDateFormatError;

  /// No description provided for @datesTimeHint.
  ///
  /// In de, this message translates to:
  /// **'HH:MM'**
  String get datesTimeHint;

  /// No description provided for @datesPickTime.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit wählen'**
  String get datesPickTime;

  /// No description provided for @datesTimeRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Uhrzeit eingeben.'**
  String get datesTimeRequired;

  /// No description provided for @datesTimeFormatError.
  ///
  /// In de, this message translates to:
  /// **'Format: HH:MM'**
  String get datesTimeFormatError;

  /// No description provided for @calendarViewDay.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get calendarViewDay;

  /// No description provided for @calendarViewWorkWeek.
  ///
  /// In de, this message translates to:
  /// **'Arbeitswoche'**
  String get calendarViewWorkWeek;

  /// No description provided for @calendarViewWeek.
  ///
  /// In de, this message translates to:
  /// **'Woche'**
  String get calendarViewWeek;

  /// No description provided for @calendarViewMonth.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get calendarViewMonth;

  /// No description provided for @calendarRangeSameMonth.
  ///
  /// In de, this message translates to:
  /// **'{startDay}. – {endDay}. {month} {year}'**
  String calendarRangeSameMonth(
    String startDay,
    String endDay,
    String month,
    String year,
  );

  /// No description provided for @calendarRangeSameYear.
  ///
  /// In de, this message translates to:
  /// **'{startDay}. {startMonth} – {endDay}. {endMonth} {year}'**
  String calendarRangeSameYear(
    String startDay,
    String startMonth,
    String endDay,
    String endMonth,
    String year,
  );

  /// No description provided for @calendarRange.
  ///
  /// In de, this message translates to:
  /// **'{start} – {end}'**
  String calendarRange(String start, String end);

  /// No description provided for @calendarPreviousMonth.
  ///
  /// In de, this message translates to:
  /// **'Vorheriger Monat'**
  String get calendarPreviousMonth;

  /// No description provided for @calendarNextMonth.
  ///
  /// In de, this message translates to:
  /// **'Nächster Monat'**
  String get calendarNextMonth;

  /// No description provided for @calendarPrevious.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get calendarPrevious;

  /// No description provided for @calendarNext.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get calendarNext;

  /// No description provided for @calendarDayHeader.
  ///
  /// In de, this message translates to:
  /// **'{weekday}, {day}.'**
  String calendarDayHeader(String weekday, String day);

  /// No description provided for @calendarAllDayRow.
  ///
  /// In de, this message translates to:
  /// **'ganztägig'**
  String get calendarAllDayRow;

  /// No description provided for @calendarMoreEvents.
  ///
  /// In de, this message translates to:
  /// **'+{count} weitere'**
  String calendarMoreEvents(int count);

  /// No description provided for @eventEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Termin bearbeiten'**
  String get eventEditTitle;

  /// No description provided for @eventNewTitle.
  ///
  /// In de, this message translates to:
  /// **'Neuer Termin'**
  String get eventNewTitle;

  /// No description provided for @eventDeleteOccurrence.
  ///
  /// In de, this message translates to:
  /// **'Nur diesen Termin'**
  String get eventDeleteOccurrence;

  /// No description provided for @eventDeleteSeries.
  ///
  /// In de, this message translates to:
  /// **'Ganze Serie'**
  String get eventDeleteSeries;

  /// No description provided for @eventDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get eventDelete;

  /// No description provided for @eventCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get eventCancel;

  /// No description provided for @eventSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get eventSave;

  /// No description provided for @eventDeleteSeriesTitle.
  ///
  /// In de, this message translates to:
  /// **'Gesamte Serie löschen?'**
  String get eventDeleteSeriesTitle;

  /// No description provided for @eventDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Termin löschen?'**
  String get eventDeleteTitle;

  /// No description provided for @eventDeleteSeriesMessage.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ wird mit allen Wiederholungen entfernt.'**
  String eventDeleteSeriesMessage(String title);

  /// No description provided for @eventDeleteMessage.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ wird endgültig entfernt.'**
  String eventDeleteMessage(String title);

  /// No description provided for @eventDeleteOccurrenceTitle.
  ///
  /// In de, this message translates to:
  /// **'Nur diesen Termin löschen?'**
  String get eventDeleteOccurrenceTitle;

  /// No description provided for @eventDeleteOccurrenceMessage.
  ///
  /// In de, this message translates to:
  /// **'Der Termin am {date} wird aus der Serie entfernt; alle anderen Wiederholungen bleiben.'**
  String eventDeleteOccurrenceMessage(String date);

  /// No description provided for @eventEndBeforeStart.
  ///
  /// In de, this message translates to:
  /// **'Das Ende muss nach dem Beginn liegen.'**
  String get eventEndBeforeStart;

  /// No description provided for @eventWeekdayRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte mindestens einen Wochentag wählen.'**
  String get eventWeekdayRequired;

  /// No description provided for @eventSeriesEndRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte ein Enddatum der Serie eingeben.'**
  String get eventSeriesEndRequired;

  /// No description provided for @eventSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get eventSubject;

  /// No description provided for @eventSubjectRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Betreff eingeben.'**
  String get eventSubjectRequired;

  /// No description provided for @eventLocation.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get eventLocation;

  /// No description provided for @eventCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get eventCalendar;

  /// No description provided for @eventPersonalCalendar.
  ///
  /// In de, this message translates to:
  /// **'Persönlicher Kalender'**
  String get eventPersonalCalendar;

  /// No description provided for @eventAllDay.
  ///
  /// In de, this message translates to:
  /// **'Ganztägiges Ereignis'**
  String get eventAllDay;

  /// No description provided for @eventStart.
  ///
  /// In de, this message translates to:
  /// **'Beginn'**
  String get eventStart;

  /// No description provided for @eventTime.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit'**
  String get eventTime;

  /// No description provided for @eventEnd.
  ///
  /// In de, this message translates to:
  /// **'Ende'**
  String get eventEnd;

  /// No description provided for @eventReminder.
  ///
  /// In de, this message translates to:
  /// **'Erinnerung'**
  String get eventReminder;

  /// No description provided for @eventDescription.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get eventDescription;

  /// Button in the event window that opens the join link of an online meeting.
  ///
  /// In de, this message translates to:
  /// **'Teilnehmen'**
  String get eventJoinMeeting;

  /// No description provided for @eventJoinMeetingTooltip.
  ///
  /// In de, this message translates to:
  /// **'{service}-Besprechung beitreten'**
  String eventJoinMeetingTooltip(String service);

  /// No description provided for @eventJoinMeetingFailed.
  ///
  /// In de, this message translates to:
  /// **'Der Besprechungslink konnte nicht geöffnet werden.'**
  String get eventJoinMeetingFailed;

  /// No description provided for @eventRepeat.
  ///
  /// In de, this message translates to:
  /// **'Wiederholung'**
  String get eventRepeat;

  /// No description provided for @eventRepeatEvery.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get eventRepeatEvery;

  /// No description provided for @eventRepeatUnitDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Tage}}'**
  String eventRepeatUnitDays(int count);

  /// No description provided for @eventRepeatUnitWeeks.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Wochen}}'**
  String eventRepeatUnitWeeks(int count);

  /// No description provided for @eventRepeatUnitMonths.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Monate}}'**
  String eventRepeatUnitMonths(int count);

  /// No description provided for @eventRepeatUnitYears.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Jahre}}'**
  String eventRepeatUnitYears(int count);

  /// No description provided for @eventNumberRequired.
  ///
  /// In de, this message translates to:
  /// **'Zahl ab 1'**
  String get eventNumberRequired;

  /// No description provided for @eventRepeatEnd.
  ///
  /// In de, this message translates to:
  /// **'Ende'**
  String get eventRepeatEnd;

  /// No description provided for @eventRepeatEndNever.
  ///
  /// In de, this message translates to:
  /// **'Nie'**
  String get eventRepeatEndNever;

  /// No description provided for @eventRepeatEndOnDate.
  ///
  /// In de, this message translates to:
  /// **'Am Datum'**
  String get eventRepeatEndOnDate;

  /// No description provided for @eventRepeatEndAfterCount.
  ///
  /// In de, this message translates to:
  /// **'Nach Anzahl'**
  String get eventRepeatEndAfterCount;

  /// No description provided for @eventRepeatUntil.
  ///
  /// In de, this message translates to:
  /// **'Bis'**
  String get eventRepeatUntil;

  /// No description provided for @eventRepeatCount.
  ///
  /// In de, this message translates to:
  /// **'Termine'**
  String get eventRepeatCount;

  /// No description provided for @recurrenceNone.
  ///
  /// In de, this message translates to:
  /// **'Keine Wiederholung'**
  String get recurrenceNone;

  /// No description provided for @recurrenceDaily.
  ///
  /// In de, this message translates to:
  /// **'Täglich'**
  String get recurrenceDaily;

  /// No description provided for @recurrenceWeekly.
  ///
  /// In de, this message translates to:
  /// **'Wöchentlich'**
  String get recurrenceWeekly;

  /// No description provided for @recurrenceMonthly.
  ///
  /// In de, this message translates to:
  /// **'Monatlich'**
  String get recurrenceMonthly;

  /// No description provided for @recurrenceYearly.
  ///
  /// In de, this message translates to:
  /// **'Jährlich'**
  String get recurrenceYearly;

  /// No description provided for @recurrenceEveryDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Täglich} other{Alle {count} Tage}}'**
  String recurrenceEveryDays(int count);

  /// No description provided for @recurrenceEveryWeeks.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Wöchentlich} other{Alle {count} Wochen}}'**
  String recurrenceEveryWeeks(int count);

  /// No description provided for @recurrenceEveryMonths.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Monatlich} other{Alle {count} Monate}}'**
  String recurrenceEveryMonths(int count);

  /// No description provided for @recurrenceEveryYears.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Jährlich} other{Alle {count} Jahre}}'**
  String recurrenceEveryYears(int count);

  /// No description provided for @recurrenceOnWeekdays.
  ///
  /// In de, this message translates to:
  /// **'{rule} am {weekdays}'**
  String recurrenceOnWeekdays(String rule, String weekdays);

  /// No description provided for @recurrenceUntil.
  ///
  /// In de, this message translates to:
  /// **'{rule} bis {date}'**
  String recurrenceUntil(String rule, String date);

  /// No description provided for @recurrenceCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{rule}, {count} Termine}}'**
  String recurrenceCount(String rule, int count);

  /// No description provided for @reminderCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Erinnerung} other{{count} Erinnerungen}}'**
  String reminderCount(int count);

  /// No description provided for @reminderSnoozeTooltip.
  ///
  /// In de, this message translates to:
  /// **'Erneut erinnern'**
  String get reminderSnoozeTooltip;

  /// No description provided for @reminderSnoozeMinutes.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{In {count} Minuten erneut erinnern}}'**
  String reminderSnoozeMinutes(int count);

  /// No description provided for @reminderSnoozeHours.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{In 1 Stunde erneut erinnern} other{In {count} Stunden erneut erinnern}}'**
  String reminderSnoozeHours(int count);

  /// No description provided for @reminderSnoozeDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{In 1 Tag erneut erinnern} other{In {count} Tagen erneut erinnern}}'**
  String reminderSnoozeDays(int count);

  /// No description provided for @reminderDueNow.
  ///
  /// In de, this message translates to:
  /// **'Fällig jetzt'**
  String get reminderDueNow;

  /// No description provided for @reminderDueMinutes.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Fällig seit {count} Minuten}}'**
  String reminderDueMinutes(int count);

  /// No description provided for @reminderDueHours.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Fällig seit {count} Stunden}}'**
  String reminderDueHours(int count);

  /// No description provided for @reminderDueDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Fällig seit 1 Tag} other{Fällig seit {count} Tagen}}'**
  String reminderDueDays(int count);

  /// No description provided for @reminderLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get reminderLater;

  /// No description provided for @reminderDismiss.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get reminderDismiss;

  /// No description provided for @reminderHideAll.
  ///
  /// In de, this message translates to:
  /// **'Ausblenden'**
  String get reminderHideAll;

  /// No description provided for @reminderDismissAll.
  ///
  /// In de, this message translates to:
  /// **'Alle schließen'**
  String get reminderDismissAll;

  /// No description provided for @notificationOpen.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get notificationOpen;

  /// No description provided for @itemsPriorityLow.
  ///
  /// In de, this message translates to:
  /// **'Niedrig'**
  String get itemsPriorityLow;

  /// No description provided for @itemsPriorityNormal.
  ///
  /// In de, this message translates to:
  /// **'Normal'**
  String get itemsPriorityNormal;

  /// No description provided for @itemsPriorityHigh.
  ///
  /// In de, this message translates to:
  /// **'Hoch'**
  String get itemsPriorityHigh;

  /// No description provided for @itemsStatusNotStarted.
  ///
  /// In de, this message translates to:
  /// **'Nicht begonnen'**
  String get itemsStatusNotStarted;

  /// No description provided for @itemsStatusInProgress.
  ///
  /// In de, this message translates to:
  /// **'In Bearbeitung'**
  String get itemsStatusInProgress;

  /// No description provided for @itemsStatusWaiting.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf jemand anderen'**
  String get itemsStatusWaiting;

  /// No description provided for @itemsStatusDeferred.
  ///
  /// In de, this message translates to:
  /// **'Zurückgestellt'**
  String get itemsStatusDeferred;

  /// No description provided for @itemsStatusCompleted.
  ///
  /// In de, this message translates to:
  /// **'Erledigt'**
  String get itemsStatusCompleted;

  /// No description provided for @itemsContactWork.
  ///
  /// In de, this message translates to:
  /// **'Geschäftlich'**
  String get itemsContactWork;

  /// No description provided for @itemsContactHome.
  ///
  /// In de, this message translates to:
  /// **'Privat'**
  String get itemsContactHome;

  /// No description provided for @itemsContactMobile.
  ///
  /// In de, this message translates to:
  /// **'Mobil'**
  String get itemsContactMobile;

  /// No description provided for @itemsContactFax.
  ///
  /// In de, this message translates to:
  /// **'Fax'**
  String get itemsContactFax;

  /// No description provided for @itemsContactOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstige'**
  String get itemsContactOther;

  /// No description provided for @itemsCollectionCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get itemsCollectionCalendar;

  /// No description provided for @itemsCollectionTaskList.
  ///
  /// In de, this message translates to:
  /// **'Aufgabenliste'**
  String get itemsCollectionTaskList;

  /// No description provided for @itemsCollectionAddressBook.
  ///
  /// In de, this message translates to:
  /// **'Adressbuch'**
  String get itemsCollectionAddressBook;

  /// No description provided for @itemsReminderNone.
  ///
  /// In de, this message translates to:
  /// **'Keine'**
  String get itemsReminderNone;

  /// No description provided for @itemsReminderAtStart.
  ///
  /// In de, this message translates to:
  /// **'Zum Beginn'**
  String get itemsReminderAtStart;

  /// No description provided for @itemsReminderMinutesBefore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{count} Minuten vorher}}'**
  String itemsReminderMinutesBefore(int count);

  /// No description provided for @itemsReminderHoursBefore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Stunde vorher} other{{count} Stunden vorher}}'**
  String itemsReminderHoursBefore(int count);

  /// No description provided for @itemsReminderDaysBefore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Tag vorher} other{{count} Tage vorher}}'**
  String itemsReminderDaysBefore(int count);

  /// No description provided for @itemsAllDay.
  ///
  /// In de, this message translates to:
  /// **'Ganztägig'**
  String get itemsAllDay;

  /// No description provided for @itemsDueNoDate.
  ///
  /// In de, this message translates to:
  /// **'Ohne Datum'**
  String get itemsDueNoDate;

  /// No description provided for @tasksFilterAll.
  ///
  /// In de, this message translates to:
  /// **'Alle Aufgaben'**
  String get tasksFilterAll;

  /// No description provided for @tasksFilterToday.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get tasksFilterToday;

  /// No description provided for @tasksFilterOverdue.
  ///
  /// In de, this message translates to:
  /// **'Überfällig'**
  String get tasksFilterOverdue;

  /// No description provided for @tasksFilterUpcoming.
  ///
  /// In de, this message translates to:
  /// **'Nächste 7 Tage'**
  String get tasksFilterUpcoming;

  /// No description provided for @tasksFilterCompleted.
  ///
  /// In de, this message translates to:
  /// **'Erledigt'**
  String get tasksFilterCompleted;

  /// No description provided for @tasksGroupOverdue.
  ///
  /// In de, this message translates to:
  /// **'Überfällig'**
  String get tasksGroupOverdue;

  /// No description provided for @tasksGroupToday.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get tasksGroupToday;

  /// No description provided for @tasksGroupTomorrow.
  ///
  /// In de, this message translates to:
  /// **'Morgen'**
  String get tasksGroupTomorrow;

  /// No description provided for @tasksGroupThisWeek.
  ///
  /// In de, this message translates to:
  /// **'Diese Woche'**
  String get tasksGroupThisWeek;

  /// No description provided for @tasksGroupLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get tasksGroupLater;

  /// No description provided for @tasksGroupUndated.
  ///
  /// In de, this message translates to:
  /// **'Ohne Fälligkeitsdatum'**
  String get tasksGroupUndated;

  /// No description provided for @tasksGroupCompleted.
  ///
  /// In de, this message translates to:
  /// **'Erledigt'**
  String get tasksGroupCompleted;

  /// No description provided for @tasksGroupHeading.
  ///
  /// In de, this message translates to:
  /// **'{group} ({count})'**
  String tasksGroupHeading(String group, int count);

  /// No description provided for @tasksOpenCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 offene Aufgabe} other{{count} offene Aufgaben}}'**
  String tasksOpenCount(int count);

  /// No description provided for @tasksQuickAddHint.
  ///
  /// In de, this message translates to:
  /// **'Neue Aufgabe eingeben und Eingabe drücken'**
  String get tasksQuickAddHint;

  /// No description provided for @tasksQuickAddTooltip.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe anlegen'**
  String get tasksQuickAddTooltip;

  /// No description provided for @tasksTopics.
  ///
  /// In de, this message translates to:
  /// **'THEMEN'**
  String get tasksTopics;

  /// No description provided for @tasksTopicsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Themen. Gib einer Aufgabe beim Bearbeiten ein Thema, etwa Haus oder Steuer.'**
  String get tasksTopicsEmpty;

  /// No description provided for @tasksTopicNone.
  ///
  /// In de, this message translates to:
  /// **'Ohne Thema'**
  String get tasksTopicNone;

  /// No description provided for @tasksTopicShowAll.
  ///
  /// In de, this message translates to:
  /// **'Alle Themen anzeigen'**
  String get tasksTopicShowAll;

  /// No description provided for @tasksTopicTooltip.
  ///
  /// In de, this message translates to:
  /// **'{name}: {count, plural, one{1 offene Aufgabe} other{{count} offene Aufgaben}}'**
  String tasksTopicTooltip(String name, int count);

  /// No description provided for @tasksTopicFilterBy.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben zu „{name}“ anzeigen'**
  String tasksTopicFilterBy(String name);

  /// No description provided for @tasksByDue.
  ///
  /// In de, this message translates to:
  /// **'Fälligkeit'**
  String get tasksByDue;

  /// No description provided for @tasksByTopic.
  ///
  /// In de, this message translates to:
  /// **'Thema'**
  String get tasksByTopic;

  /// No description provided for @tasksByStart.
  ///
  /// In de, this message translates to:
  /// **'Beginn'**
  String get tasksByStart;

  /// No description provided for @tasksGroupByNothing.
  ///
  /// In de, this message translates to:
  /// **'Keine Gruppen'**
  String get tasksGroupByNothing;

  /// No description provided for @tasksGroupMenu.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben gruppieren'**
  String get tasksGroupMenu;

  /// No description provided for @tasksGroupedBy.
  ///
  /// In de, this message translates to:
  /// **'Gruppiert: {value}'**
  String tasksGroupedBy(String value);

  /// No description provided for @tasksGroupPriority.
  ///
  /// In de, this message translates to:
  /// **'Priorität: {priority}'**
  String tasksGroupPriority(String priority);

  /// No description provided for @tasksSortMenu.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben sortieren'**
  String get tasksSortMenu;

  /// No description provided for @tasksSortedBy.
  ///
  /// In de, this message translates to:
  /// **'Sortiert: {value}'**
  String tasksSortedBy(String value);

  /// No description provided for @tasksSortForward.
  ///
  /// In de, this message translates to:
  /// **'Normale Reihenfolge'**
  String get tasksSortForward;

  /// No description provided for @tasksSortBackward.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge umkehren'**
  String get tasksSortBackward;

  /// No description provided for @taskTopics.
  ///
  /// In de, this message translates to:
  /// **'Themen'**
  String get taskTopics;

  /// No description provided for @taskTopicsHint.
  ///
  /// In de, this message translates to:
  /// **'Thema eingeben, mehrere mit Komma'**
  String get taskTopicsHint;

  /// No description provided for @taskTopicAdd.
  ///
  /// In de, this message translates to:
  /// **'Thema hinzufügen'**
  String get taskTopicAdd;

  /// No description provided for @taskTopicAddNamed.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ hinzufügen'**
  String taskTopicAddNamed(String name);

  /// No description provided for @taskTopicRemove.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernen'**
  String taskTopicRemove(String name);

  /// No description provided for @tasksEmptyList.
  ///
  /// In de, this message translates to:
  /// **'Keine Aufgaben in dieser Liste.'**
  String get tasksEmptyList;

  /// No description provided for @tasksNoneSelected.
  ///
  /// In de, this message translates to:
  /// **'Keine Aufgabe ausgewählt.'**
  String get tasksNoneSelected;

  /// No description provided for @taskReopen.
  ///
  /// In de, this message translates to:
  /// **'Erneut öffnen'**
  String get taskReopen;

  /// No description provided for @taskMarkDone.
  ///
  /// In de, this message translates to:
  /// **'Als erledigt markieren'**
  String get taskMarkDone;

  /// No description provided for @taskEdit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get taskEdit;

  /// No description provided for @taskDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get taskDelete;

  /// No description provided for @taskStatus.
  ///
  /// In de, this message translates to:
  /// **'Status'**
  String get taskStatus;

  /// No description provided for @taskPriority.
  ///
  /// In de, this message translates to:
  /// **'Priorität'**
  String get taskPriority;

  /// No description provided for @taskStartsOn.
  ///
  /// In de, this message translates to:
  /// **'Beginnt am'**
  String get taskStartsOn;

  /// No description provided for @taskDueOn.
  ///
  /// In de, this message translates to:
  /// **'Fällig am'**
  String get taskDueOn;

  /// No description provided for @taskNoDate.
  ///
  /// In de, this message translates to:
  /// **'Kein Datum'**
  String get taskNoDate;

  /// No description provided for @taskDueOverdue.
  ///
  /// In de, this message translates to:
  /// **'{date} · überfällig'**
  String taskDueOverdue(String date);

  /// No description provided for @taskReminder.
  ///
  /// In de, this message translates to:
  /// **'Erinnerung'**
  String get taskReminder;

  /// No description provided for @taskReminderNone.
  ///
  /// In de, this message translates to:
  /// **'Keine'**
  String get taskReminderNone;

  /// No description provided for @taskReminderDismissed.
  ///
  /// In de, this message translates to:
  /// **'{dateTime} · geschlossen'**
  String taskReminderDismissed(String dateTime);

  /// No description provided for @taskCompletedOn.
  ///
  /// In de, this message translates to:
  /// **'Erledigt am'**
  String get taskCompletedOn;

  /// No description provided for @taskNotesHeading.
  ///
  /// In de, this message translates to:
  /// **'NOTIZEN'**
  String get taskNotesHeading;

  /// No description provided for @taskNoNotes.
  ///
  /// In de, this message translates to:
  /// **'Keine Notizen.'**
  String get taskNoNotes;

  /// No description provided for @taskRangeError.
  ///
  /// In de, this message translates to:
  /// **'Das Fälligkeitsdatum darf nicht vor dem Beginn liegen.'**
  String get taskRangeError;

  /// No description provided for @taskDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe löschen?'**
  String get taskDeleteTitle;

  /// No description provided for @taskDeleteContent.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ wird endgültig entfernt.'**
  String taskDeleteContent(String title);

  /// No description provided for @taskCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get taskCancel;

  /// No description provided for @taskSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get taskSave;

  /// No description provided for @taskEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe bearbeiten'**
  String get taskEditTitle;

  /// No description provided for @taskNewTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Aufgabe'**
  String get taskNewTitle;

  /// No description provided for @taskSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get taskSubject;

  /// No description provided for @taskSubjectRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Betreff eingeben.'**
  String get taskSubjectRequired;

  /// No description provided for @taskList.
  ///
  /// In de, this message translates to:
  /// **'Aufgabenliste'**
  String get taskList;

  /// No description provided for @taskListLocal.
  ///
  /// In de, this message translates to:
  /// **'Meine Aufgaben (lokal)'**
  String get taskListLocal;

  /// No description provided for @taskReminderOn.
  ///
  /// In de, this message translates to:
  /// **'Erinnerung am'**
  String get taskReminderOn;

  /// No description provided for @taskReminderTime.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit'**
  String get taskReminderTime;

  /// No description provided for @taskNotes.
  ///
  /// In de, this message translates to:
  /// **'Notizen'**
  String get taskNotes;

  /// No description provided for @contactsTitle.
  ///
  /// In de, this message translates to:
  /// **'Kontakte'**
  String get contactsTitle;

  /// No description provided for @contactsCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Kontakt} other{{count} Kontakte}}'**
  String contactsCount(int count);

  /// No description provided for @contactsSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Kontakte durchsuchen'**
  String get contactsSearchHint;

  /// No description provided for @contactsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Kontakte.'**
  String get contactsEmpty;

  /// No description provided for @contactsNoMatches.
  ///
  /// In de, this message translates to:
  /// **'Keine Treffer.'**
  String get contactsNoMatches;

  /// No description provided for @contactsNoneSelected.
  ///
  /// In de, this message translates to:
  /// **'Kein Kontakt ausgewählt.'**
  String get contactsNoneSelected;

  /// No description provided for @contactSendMail.
  ///
  /// In de, this message translates to:
  /// **'E-Mail senden'**
  String get contactSendMail;

  /// No description provided for @contactEdit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get contactEdit;

  /// No description provided for @contactDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get contactDelete;

  /// No description provided for @contactSectionEmail.
  ///
  /// In de, this message translates to:
  /// **'E-MAIL'**
  String get contactSectionEmail;

  /// No description provided for @contactSendMailTo.
  ///
  /// In de, this message translates to:
  /// **'E-Mail an {address}'**
  String contactSendMailTo(String address);

  /// No description provided for @contactSectionPhone.
  ///
  /// In de, this message translates to:
  /// **'TELEFON'**
  String get contactSectionPhone;

  /// No description provided for @contactSectionAddress.
  ///
  /// In de, this message translates to:
  /// **'ADRESSE'**
  String get contactSectionAddress;

  /// No description provided for @contactSectionMore.
  ///
  /// In de, this message translates to:
  /// **'WEITERES'**
  String get contactSectionMore;

  /// No description provided for @contactBirthday.
  ///
  /// In de, this message translates to:
  /// **'Geburtstag'**
  String get contactBirthday;

  /// No description provided for @contactWebsite.
  ///
  /// In de, this message translates to:
  /// **'Webseite'**
  String get contactWebsite;

  /// No description provided for @contactSectionNotes.
  ///
  /// In de, this message translates to:
  /// **'NOTIZEN'**
  String get contactSectionNotes;

  /// No description provided for @contactNoNotes.
  ///
  /// In de, this message translates to:
  /// **'Keine Notizen.'**
  String get contactNoNotes;

  /// No description provided for @contactDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Kontakt löschen?'**
  String get contactDeleteTitle;

  /// No description provided for @contactDeleteContent.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wird endgültig entfernt.'**
  String contactDeleteContent(String name);

  /// No description provided for @contactCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get contactCancel;

  /// No description provided for @contactSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get contactSave;

  /// No description provided for @contactEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Kontakt bearbeiten'**
  String get contactEditTitle;

  /// No description provided for @contactNewTitle.
  ///
  /// In de, this message translates to:
  /// **'Neuer Kontakt'**
  String get contactNewTitle;

  /// No description provided for @contactName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get contactName;

  /// No description provided for @contactNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen eingeben.'**
  String get contactNameRequired;

  /// No description provided for @contactCompany.
  ///
  /// In de, this message translates to:
  /// **'Firma'**
  String get contactCompany;

  /// No description provided for @contactJobTitle.
  ///
  /// In de, this message translates to:
  /// **'Position'**
  String get contactJobTitle;

  /// No description provided for @contactAddressBook.
  ///
  /// In de, this message translates to:
  /// **'Adressbuch'**
  String get contactAddressBook;

  /// No description provided for @contactAddressBookLocal.
  ///
  /// In de, this message translates to:
  /// **'Meine Kontakte (lokal)'**
  String get contactAddressBookLocal;

  /// No description provided for @contactEmailAddresses.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adressen'**
  String get contactEmailAddresses;

  /// No description provided for @contactInvalidEmail.
  ///
  /// In de, this message translates to:
  /// **'Ungültige E-Mail-Adresse'**
  String get contactInvalidEmail;

  /// No description provided for @contactAddEmail.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse hinzufügen'**
  String get contactAddEmail;

  /// No description provided for @contactPhoneNumbers.
  ///
  /// In de, this message translates to:
  /// **'Telefonnummern'**
  String get contactPhoneNumbers;

  /// No description provided for @contactAddPhone.
  ///
  /// In de, this message translates to:
  /// **'Telefonnummer hinzufügen'**
  String get contactAddPhone;

  /// No description provided for @contactAddresses.
  ///
  /// In de, this message translates to:
  /// **'Adressen'**
  String get contactAddresses;

  /// No description provided for @contactAddAddress.
  ///
  /// In de, this message translates to:
  /// **'Adresse hinzufügen'**
  String get contactAddAddress;

  /// No description provided for @contactMore.
  ///
  /// In de, this message translates to:
  /// **'Weiteres'**
  String get contactMore;

  /// No description provided for @contactNotes.
  ///
  /// In de, this message translates to:
  /// **'Notizen'**
  String get contactNotes;

  /// No description provided for @contactRemove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get contactRemove;

  /// No description provided for @contactRemoveAddress.
  ///
  /// In de, this message translates to:
  /// **'Adresse entfernen'**
  String get contactRemoveAddress;

  /// No description provided for @contactStreet.
  ///
  /// In de, this message translates to:
  /// **'Straße und Hausnummer'**
  String get contactStreet;

  /// No description provided for @contactPostalCode.
  ///
  /// In de, this message translates to:
  /// **'PLZ'**
  String get contactPostalCode;

  /// No description provided for @contactCity.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get contactCity;

  /// No description provided for @contactCountry.
  ///
  /// In de, this message translates to:
  /// **'Land'**
  String get contactCountry;

  /// No description provided for @davEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Kalender- und Kontaktkonto bearbeiten'**
  String get davEditTitle;

  /// No description provided for @davAddTitle.
  ///
  /// In de, this message translates to:
  /// **'Kalender- und Kontaktkonto hinzufügen'**
  String get davAddTitle;

  /// No description provided for @davCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get davCancel;

  /// No description provided for @davTestConnection.
  ///
  /// In de, this message translates to:
  /// **'Verbindung testen'**
  String get davTestConnection;

  /// No description provided for @davSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get davSave;

  /// No description provided for @davIntro.
  ///
  /// In de, this message translates to:
  /// **'Verbindet einen CalDAV/CardDAV-Server wie Nextcloud, iCloud, Posteo, mailbox.org, Synology oder Radicale. Kalender, Aufgabenlisten und Adressbücher des Kontos werden in beide Richtungen abgeglichen.'**
  String get davIntro;

  /// No description provided for @davAccountName.
  ///
  /// In de, this message translates to:
  /// **'Kontoname'**
  String get davAccountName;

  /// No description provided for @davNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen eingeben.'**
  String get davNameRequired;

  /// No description provided for @davServerAddress.
  ///
  /// In de, this message translates to:
  /// **'Server-Adresse'**
  String get davServerAddress;

  /// No description provided for @davServerRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte die Server-Adresse eingeben.'**
  String get davServerRequired;

  /// No description provided for @davHttpsOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur https:// wird unterstützt.'**
  String get davHttpsOnly;

  /// No description provided for @davUsername.
  ///
  /// In de, this message translates to:
  /// **'Benutzername'**
  String get davUsername;

  /// No description provided for @davUsernameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte den Benutzernamen eingeben.'**
  String get davUsernameRequired;

  /// No description provided for @davPasswordUnchanged.
  ///
  /// In de, this message translates to:
  /// **'Passwort (leer = unverändert)'**
  String get davPasswordUnchanged;

  /// No description provided for @davPasswordOrAppPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort oder App-Passwort'**
  String get davPasswordOrAppPassword;

  /// No description provided for @davPasswordRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte das Passwort eingeben.'**
  String get davPasswordRequired;

  /// No description provided for @davTestSuccessEmpty.
  ///
  /// In de, this message translates to:
  /// **'Verbindung erfolgreich, aber keine Kalender oder Adressbücher gefunden.'**
  String get davTestSuccessEmpty;

  /// No description provided for @davTestSuccessFound.
  ///
  /// In de, this message translates to:
  /// **'Verbindung erfolgreich. Gefunden:'**
  String get davTestSuccessFound;

  /// No description provided for @updateDownloadLinkFailed.
  ///
  /// In de, this message translates to:
  /// **'Der Download-Link konnte nicht geöffnet werden: {link}'**
  String updateDownloadLinkFailed(String link);

  /// No description provided for @updateTitleReady.
  ///
  /// In de, this message translates to:
  /// **'Update bereit'**
  String get updateTitleReady;

  /// No description provided for @updateTitleFailed.
  ///
  /// In de, this message translates to:
  /// **'Update fehlgeschlagen'**
  String get updateTitleFailed;

  /// No description provided for @updateTitleAvailable.
  ///
  /// In de, this message translates to:
  /// **'Neue Version verfügbar'**
  String get updateTitleAvailable;

  /// No description provided for @updateVersionAvailable.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA {version} ist verfügbar. Installiert ist {currentVersion}.'**
  String updateVersionAvailable(String version, String currentVersion);

  /// No description provided for @updateDownloadSize.
  ///
  /// In de, this message translates to:
  /// **'Download: {size}'**
  String updateDownloadSize(String size);

  /// No description provided for @updateReleaseNotes.
  ///
  /// In de, this message translates to:
  /// **'Neu in dieser Version'**
  String get updateReleaseNotes;

  /// No description provided for @updateManualInstallHint.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Download MAICENTA beenden, die DMG öffnen und die App in den Ordner „Programme“ ziehen, um die alte Version zu ersetzen. Das Profil bleibt erhalten.'**
  String get updateManualInstallHint;

  /// No description provided for @updateRestartHint.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA startet für das Update neu. Das Profil wird von der neuen Version übernommen. Bei Beta-Versionen empfiehlt sich vorher ein Profil-Export (Datei → Import/Export).'**
  String get updateRestartHint;

  /// No description provided for @updateDownloading.
  ///
  /// In de, this message translates to:
  /// **'Wird heruntergeladen … {progress} %'**
  String updateDownloading(int progress);

  /// No description provided for @updateReadyHint.
  ///
  /// In de, this message translates to:
  /// **'Das Update ist heruntergeladen und geprüft. Jetzt neu starten oder beim nächsten Start von MAICENTA installieren.'**
  String get updateReadyHint;

  /// No description provided for @updateRestarting.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA wird neu gestartet …'**
  String get updateRestarting;

  /// No description provided for @updateUnknownError.
  ///
  /// In de, this message translates to:
  /// **'Unbekannter Fehler'**
  String get updateUnknownError;

  /// No description provided for @updateSkipVersion.
  ///
  /// In de, this message translates to:
  /// **'Diese Version überspringen'**
  String get updateSkipVersion;

  /// No description provided for @updateLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get updateLater;

  /// No description provided for @updateNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt aktualisieren'**
  String get updateNow;

  /// No description provided for @updateDownload.
  ///
  /// In de, this message translates to:
  /// **'Herunterladen'**
  String get updateDownload;

  /// No description provided for @updateOnNextStart.
  ///
  /// In de, this message translates to:
  /// **'Beim nächsten Start'**
  String get updateOnNextStart;

  /// No description provided for @updateRestartNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt neu starten'**
  String get updateRestartNow;

  /// No description provided for @updateClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get updateClose;

  /// No description provided for @updateRetry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get updateRetry;

  /// No description provided for @aboutTitle.
  ///
  /// In de, this message translates to:
  /// **'Über MAICENTA'**
  String get aboutTitle;

  /// No description provided for @aboutVersion.
  ///
  /// In de, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutBeta.
  ///
  /// In de, this message translates to:
  /// **'Beta'**
  String get aboutBeta;

  /// No description provided for @aboutDescription.
  ///
  /// In de, this message translates to:
  /// **'Lokaler, modularer Arbeitsplatz für E-Mail, Kalender, Aufgaben und Kontakte. Lizenz: Mozilla Public License 2.0.'**
  String get aboutDescription;

  /// No description provided for @aboutDiagnosticsHint.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib in Fehlerberichten diese Zeile an:'**
  String get aboutDiagnosticsHint;

  /// No description provided for @aboutCopyToClipboard.
  ///
  /// In de, this message translates to:
  /// **'In die Zwischenablage kopieren'**
  String get aboutCopyToClipboard;

  /// No description provided for @aboutSourceCode.
  ///
  /// In de, this message translates to:
  /// **'Quellcode'**
  String get aboutSourceCode;

  /// No description provided for @aboutReleases.
  ///
  /// In de, this message translates to:
  /// **'Versionen und Hinweise'**
  String get aboutReleases;

  /// No description provided for @aboutReportIssue.
  ///
  /// In de, this message translates to:
  /// **'Fehler melden oder Idee vorschlagen'**
  String get aboutReportIssue;

  /// No description provided for @aboutReportSecurity.
  ///
  /// In de, this message translates to:
  /// **'Sicherheitslücke vertraulich melden'**
  String get aboutReportSecurity;

  /// No description provided for @aboutLicenses.
  ///
  /// In de, this message translates to:
  /// **'Open-Source-Lizenzen'**
  String get aboutLicenses;

  /// No description provided for @aboutClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get aboutClose;

  /// No description provided for @newerProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil stammt aus einer neueren Version'**
  String get newerProfileTitle;

  /// No description provided for @newerProfileStartupExplanation.
  ///
  /// In de, this message translates to:
  /// **'Dieses Profil wurde zuletzt mit einer neueren MAICENTA-Version geöffnet und kann von dieser Version nicht gelesen werden. Deine Daten sind unverändert. Installiere die aktuelle Version, um weiterzuarbeiten.'**
  String get newerProfileStartupExplanation;

  /// No description provided for @newerProfileImportExplanation.
  ///
  /// In de, this message translates to:
  /// **'Diese Sicherung wurde mit einer neueren MAICENTA-Version erstellt und kann von dieser Version nicht gelesen werden. Dein aktuelles Profil ist unverändert. Installiere die aktuelle Version und importiere die Sicherung dann erneut.'**
  String get newerProfileImportExplanation;

  /// No description provided for @newerProfileDetails.
  ///
  /// In de, this message translates to:
  /// **'Profilschema {profileSchema}, diese Version unterstützt bis Schema {supportedSchema}.'**
  String newerProfileDetails(int profileSchema, int supportedSchema);

  /// No description provided for @mailBodyShowLight.
  ///
  /// In de, this message translates to:
  /// **'Mail auf hellem Hintergrund anzeigen'**
  String get mailBodyShowLight;

  /// No description provided for @mailBodyShowDark.
  ///
  /// In de, this message translates to:
  /// **'Mail auf dunklem Hintergrund anzeigen'**
  String get mailBodyShowDark;

  /// No description provided for @ribbonGroupAppearance.
  ///
  /// In de, this message translates to:
  /// **'Darstellung'**
  String get ribbonGroupAppearance;

  /// No description provided for @ribbonDarkMode.
  ///
  /// In de, this message translates to:
  /// **'Dunkler Modus'**
  String get ribbonDarkMode;

  /// No description provided for @ribbonLightMode.
  ///
  /// In de, this message translates to:
  /// **'Heller Modus'**
  String get ribbonLightMode;

  /// Name of the Control key as printed on the keyboard, used in shortcut tooltips.
  ///
  /// In de, this message translates to:
  /// **'Strg'**
  String get shortcutKeyControl;

  /// No description provided for @shortcutKeyShift.
  ///
  /// In de, this message translates to:
  /// **'Umschalt'**
  String get shortcutKeyShift;

  /// No description provided for @shortcutKeyDelete.
  ///
  /// In de, this message translates to:
  /// **'Entf'**
  String get shortcutKeyDelete;

  /// No description provided for @shortcutKeyInsert.
  ///
  /// In de, this message translates to:
  /// **'Einfg'**
  String get shortcutKeyInsert;

  /// No description provided for @spacesAll.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get spacesAll;

  /// No description provided for @spacesSwitcherTooltip.
  ///
  /// In de, this message translates to:
  /// **'Bereich wechseln: zeigt nur die Konten dieses Bereichs'**
  String get spacesSwitcherTooltip;

  /// No description provided for @spacesManage.
  ///
  /// In de, this message translates to:
  /// **'Bereiche verwalten …'**
  String get spacesManage;

  /// No description provided for @spacesDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'Bereiche'**
  String get spacesDialogTitle;

  /// No description provided for @spacesDialogIntro.
  ///
  /// In de, this message translates to:
  /// **'Ein Bereich zeigt nur die Konten, die du ihm zuordnest: ihre Mails, Kalender, Aufgaben und Kontakte. Alle Konten synchronisieren weiter, und alles bleibt in deinem Profil, auch beim Export.'**
  String get spacesDialogIntro;

  /// No description provided for @spacesAdd.
  ///
  /// In de, this message translates to:
  /// **'Neuer Bereich'**
  String get spacesAdd;

  /// No description provided for @spacesDefaultName.
  ///
  /// In de, this message translates to:
  /// **'Neuer Bereich'**
  String get spacesDefaultName;

  /// No description provided for @spacesName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get spacesName;

  /// No description provided for @spacesColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get spacesColor;

  /// No description provided for @spacesAccounts.
  ///
  /// In de, this message translates to:
  /// **'Konten in diesem Bereich'**
  String get spacesAccounts;

  /// No description provided for @spacesDelete.
  ///
  /// In de, this message translates to:
  /// **'Bereich löschen'**
  String get spacesDelete;

  /// No description provided for @spacesEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bereiche. Lege zum Beispiel „Arbeit“ und „Privat“ an.'**
  String get spacesEmpty;

  /// No description provided for @spacesNoAccounts.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Konten verbunden.'**
  String get spacesNoAccounts;

  /// No description provided for @spacesKindMail.
  ///
  /// In de, this message translates to:
  /// **'E-Mail'**
  String get spacesKindMail;

  /// No description provided for @spacesKindDav.
  ///
  /// In de, this message translates to:
  /// **'Kalender und Kontakte'**
  String get spacesKindDav;

  /// No description provided for @spacesKindLocal.
  ///
  /// In de, this message translates to:
  /// **'Lokale Ordner, persönlicher Kalender, Aufgaben und Kontakte'**
  String get spacesKindLocal;

  /// No description provided for @spacesNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Jeder Bereich braucht einen Namen.'**
  String get spacesNameRequired;

  /// No description provided for @spacesSaved.
  ///
  /// In de, this message translates to:
  /// **'Bereiche gespeichert.'**
  String get spacesSaved;

  /// No description provided for @spacesEmptyView.
  ///
  /// In de, this message translates to:
  /// **'In diesem Bereich ist kein Konto. Ordne ihm unter „Bereiche verwalten“ Konten zu.'**
  String get spacesEmptyView;

  /// No description provided for @calendarAccessConnect.
  ///
  /// In de, this message translates to:
  /// **'{account}: Kalender, Kontakte und Aufgaben verbinden'**
  String calendarAccessConnect(String account);

  /// No description provided for @calendarAccessTooltip.
  ///
  /// In de, this message translates to:
  /// **'Einmal neu anmelden, damit MAICENTA Kalender, Kontakte und Aufgaben dieses Microsoft-Kontos abgleichen darf.'**
  String get calendarAccessTooltip;

  /// No description provided for @rulesTitle.
  ///
  /// In de, this message translates to:
  /// **'Regeln'**
  String get rulesTitle;

  /// No description provided for @rulesIntro.
  ///
  /// In de, this message translates to:
  /// **'Regeln laufen für neue Mails im Posteingang, sobald MAICENTA synchronisiert. Ältere Mails erreichst du mit „Jetzt ausführen“.'**
  String get rulesIntro;

  /// No description provided for @rulesAdd.
  ///
  /// In de, this message translates to:
  /// **'Neue Regel'**
  String get rulesAdd;

  /// No description provided for @rulesEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Regeln.\nLege links eine neue Regel an.'**
  String get rulesEmpty;

  /// No description provided for @rulesDefaultName.
  ///
  /// In de, this message translates to:
  /// **'Neue Regel'**
  String get rulesDefaultName;

  /// No description provided for @rulesName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get rulesName;

  /// No description provided for @rulesAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto'**
  String get rulesAccount;

  /// No description provided for @rulesAllAccounts.
  ///
  /// In de, this message translates to:
  /// **'Alle Konten'**
  String get rulesAllAccounts;

  /// No description provided for @rulesEnabled.
  ///
  /// In de, this message translates to:
  /// **'Regel aktiv'**
  String get rulesEnabled;

  /// No description provided for @rulesConditions.
  ///
  /// In de, this message translates to:
  /// **'Wenn alle diese Bedingungen zutreffen'**
  String get rulesConditions;

  /// No description provided for @rulesNoConditions.
  ///
  /// In de, this message translates to:
  /// **'Ohne Bedingung gilt die Regel für jede neue Mail.'**
  String get rulesNoConditions;

  /// No description provided for @rulesExceptions.
  ///
  /// In de, this message translates to:
  /// **'Außer wenn eine dieser Ausnahmen zutrifft'**
  String get rulesExceptions;

  /// No description provided for @rulesNoExceptions.
  ///
  /// In de, this message translates to:
  /// **'Keine Ausnahmen.'**
  String get rulesNoExceptions;

  /// No description provided for @rulesActions.
  ///
  /// In de, this message translates to:
  /// **'Dann'**
  String get rulesActions;

  /// No description provided for @rulesNoActions.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aktion.'**
  String get rulesNoActions;

  /// No description provided for @rulesAddCondition.
  ///
  /// In de, this message translates to:
  /// **'Bedingung hinzufügen'**
  String get rulesAddCondition;

  /// No description provided for @rulesAddException.
  ///
  /// In de, this message translates to:
  /// **'Ausnahme hinzufügen'**
  String get rulesAddException;

  /// No description provided for @rulesAddAction.
  ///
  /// In de, this message translates to:
  /// **'Aktion hinzufügen'**
  String get rulesAddAction;

  /// No description provided for @rulesStopProcessing.
  ///
  /// In de, this message translates to:
  /// **'Danach keine weiteren Regeln anwenden'**
  String get rulesStopProcessing;

  /// No description provided for @rulesRemove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get rulesRemove;

  /// No description provided for @rulesDelete.
  ///
  /// In de, this message translates to:
  /// **'Regel löschen'**
  String get rulesDelete;

  /// No description provided for @rulesMoveUp.
  ///
  /// In de, this message translates to:
  /// **'Früher ausführen'**
  String get rulesMoveUp;

  /// No description provided for @rulesMoveDown.
  ///
  /// In de, this message translates to:
  /// **'Später ausführen'**
  String get rulesMoveDown;

  /// No description provided for @rulesRunNow.
  ///
  /// In de, this message translates to:
  /// **'Speichern und jetzt ausführen…'**
  String get rulesRunNow;

  /// No description provided for @rulesValuesHint.
  ///
  /// In de, this message translates to:
  /// **'Wert eingeben, Enter fügt hinzu'**
  String get rulesValuesHint;

  /// No description provided for @rulesAddressesHint.
  ///
  /// In de, this message translates to:
  /// **'Adresse eingeben, Enter fügt hinzu'**
  String get rulesAddressesHint;

  /// No description provided for @rulesFieldSender.
  ///
  /// In de, this message translates to:
  /// **'Absender'**
  String get rulesFieldSender;

  /// No description provided for @rulesFieldRecipients.
  ///
  /// In de, this message translates to:
  /// **'Empfänger (An/Cc)'**
  String get rulesFieldRecipients;

  /// No description provided for @rulesFieldSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get rulesFieldSubject;

  /// No description provided for @rulesFieldBody.
  ///
  /// In de, this message translates to:
  /// **'Nachrichtentext'**
  String get rulesFieldBody;

  /// No description provided for @rulesFieldSubjectOrBody.
  ///
  /// In de, this message translates to:
  /// **'Betreff oder Nachrichtentext'**
  String get rulesFieldSubjectOrBody;

  /// No description provided for @rulesMatchContains.
  ///
  /// In de, this message translates to:
  /// **'enthält'**
  String get rulesMatchContains;

  /// No description provided for @rulesMatchWord.
  ///
  /// In de, this message translates to:
  /// **'enthält das Wort'**
  String get rulesMatchWord;

  /// No description provided for @rulesMatchEquals.
  ///
  /// In de, this message translates to:
  /// **'ist genau'**
  String get rulesMatchEquals;

  /// No description provided for @rulesConditionAttachment.
  ///
  /// In de, this message translates to:
  /// **'Hat eine Anlage'**
  String get rulesConditionAttachment;

  /// No description provided for @rulesConditionToMe.
  ///
  /// In de, this message translates to:
  /// **'An mich gesendet (An/Cc)'**
  String get rulesConditionToMe;

  /// No description provided for @rulesConditionOnlyToMe.
  ///
  /// In de, this message translates to:
  /// **'Nur an mich gesendet'**
  String get rulesConditionOnlyToMe;

  /// No description provided for @rulesConditionLargerThan.
  ///
  /// In de, this message translates to:
  /// **'Größer als'**
  String get rulesConditionLargerThan;

  /// No description provided for @rulesKilobytes.
  ///
  /// In de, this message translates to:
  /// **'KB'**
  String get rulesKilobytes;

  /// No description provided for @rulesActionMove.
  ///
  /// In de, this message translates to:
  /// **'In Ordner verschieben'**
  String get rulesActionMove;

  /// No description provided for @rulesActionDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen (in den Papierkorb)'**
  String get rulesActionDelete;

  /// No description provided for @rulesActionForward.
  ///
  /// In de, this message translates to:
  /// **'Weiterleiten an'**
  String get rulesActionForward;

  /// No description provided for @rulesActionMarkRead.
  ///
  /// In de, this message translates to:
  /// **'Als gelesen markieren'**
  String get rulesActionMarkRead;

  /// No description provided for @rulesActionFlag.
  ///
  /// In de, this message translates to:
  /// **'Zur Nachverfolgung markieren'**
  String get rulesActionFlag;

  /// No description provided for @rulesChooseFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner wählen'**
  String get rulesChooseFolder;

  /// No description provided for @rulesMoveNeedsAccount.
  ///
  /// In de, this message translates to:
  /// **'Verschieben braucht eine Regel für ein bestimmtes Konto.'**
  String get rulesMoveNeedsAccount;

  /// No description provided for @rulesProblemName.
  ///
  /// In de, this message translates to:
  /// **'Gib der Regel einen Namen.'**
  String get rulesProblemName;

  /// No description provided for @rulesProblemNoAction.
  ///
  /// In de, this message translates to:
  /// **'Füge mindestens eine Aktion hinzu.'**
  String get rulesProblemNoAction;

  /// No description provided for @rulesProblemEmptyValue.
  ///
  /// In de, this message translates to:
  /// **'Jede Textbedingung braucht mindestens einen Wert.'**
  String get rulesProblemEmptyValue;

  /// No description provided for @rulesProblemSize.
  ///
  /// In de, this message translates to:
  /// **'Gib eine Größe über 0 KB an.'**
  String get rulesProblemSize;

  /// No description provided for @rulesProblemMoveNeedsAccount.
  ///
  /// In de, this message translates to:
  /// **'Verschieben geht nur in einer Regel für ein bestimmtes Konto.'**
  String get rulesProblemMoveNeedsAccount;

  /// No description provided for @rulesProblemMoveTarget.
  ///
  /// In de, this message translates to:
  /// **'Wähle den Zielordner.'**
  String get rulesProblemMoveTarget;

  /// No description provided for @rulesProblemForwardAddress.
  ///
  /// In de, this message translates to:
  /// **'Gib gültige Adressen zum Weiterleiten an.'**
  String get rulesProblemForwardAddress;

  /// No description provided for @rulesRunTitle.
  ///
  /// In de, this message translates to:
  /// **'Regel „{name}“ ausführen'**
  String rulesRunTitle(String name);

  /// No description provided for @rulesRunIntro.
  ///
  /// In de, this message translates to:
  /// **'Die Regel läuft über alle Mails des Ordners, auch ältere. Änderungen gehen mit dem nächsten Abgleich an den Server.'**
  String get rulesRunIntro;

  /// No description provided for @rulesRunFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get rulesRunFolder;

  /// No description provided for @rulesRunCounting.
  ///
  /// In de, this message translates to:
  /// **'Zähle passende Mails…'**
  String get rulesRunCounting;

  /// No description provided for @rulesRunMatches.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Keine Mail in diesem Ordner passt.} one{1 Mail passt.} other{{count} Mails passen.}}'**
  String rulesRunMatches(int count);

  /// No description provided for @rulesRunForwardWarning.
  ///
  /// In de, this message translates to:
  /// **'Passende Mails werden auch weitergeleitet.'**
  String get rulesRunForwardWarning;

  /// No description provided for @rulesRunApply.
  ///
  /// In de, this message translates to:
  /// **'Anwenden'**
  String get rulesRunApply;

  /// No description provided for @rulesRunDone.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{Regel auf 1 Mail angewendet} other{Regel auf {count} Mails angewendet}}'**
  String rulesRunDone(int count);

  /// No description provided for @rulesRunFailed.
  ///
  /// In de, this message translates to:
  /// **'Regel konnte nicht ausgeführt werden: {error}'**
  String rulesRunFailed(String error);

  /// No description provided for @rulesFromSender.
  ///
  /// In de, this message translates to:
  /// **'Mails von {sender}'**
  String rulesFromSender(String sender);

  /// No description provided for @ribbonRules.
  ///
  /// In de, this message translates to:
  /// **'Regeln'**
  String get ribbonRules;

  /// No description provided for @ribbonGroupMove.
  ///
  /// In de, this message translates to:
  /// **'Verschieben'**
  String get ribbonGroupMove;

  /// No description provided for @messageCreateRule.
  ///
  /// In de, this message translates to:
  /// **'Regel erstellen…'**
  String get messageCreateRule;

  /// No description provided for @accountsOffline.
  ///
  /// In de, this message translates to:
  /// **'Offline verfügbar'**
  String get accountsOffline;

  /// No description provided for @accountsOfflineSummary.
  ///
  /// In de, this message translates to:
  /// **'Offline: {period}'**
  String accountsOfflineSummary(String period);

  /// No description provided for @accountsOfflineSaved.
  ///
  /// In de, this message translates to:
  /// **'Offline-Einstellung gespeichert. Der Download läuft im Hintergrund.'**
  String get accountsOfflineSaved;

  /// No description provided for @accountsOfflineNotSavedTitle.
  ///
  /// In de, this message translates to:
  /// **'Offline-Einstellung nicht gespeichert'**
  String get accountsOfflineNotSavedTitle;

  /// No description provided for @accountsOfflineNotSavedMessage.
  ///
  /// In de, this message translates to:
  /// **'Die Einstellung konnte nicht gespeichert werden: {error}'**
  String accountsOfflineNotSavedMessage(String error);

  /// No description provided for @offlineDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'Offline verfügbar · {account}'**
  String offlineDialogTitle(String account);

  /// No description provided for @offlineDialogIntro.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA lädt den Text jeder Mail aus diesem Zeitraum auf dieses Gerät, die neuesten zuerst. So kannst du sie auch ohne Verbindung lesen.'**
  String get offlineDialogIntro;

  /// No description provided for @offlinePeriodOneMonth.
  ///
  /// In de, this message translates to:
  /// **'1 Monat'**
  String get offlinePeriodOneMonth;

  /// No description provided for @offlinePeriodThreeMonths.
  ///
  /// In de, this message translates to:
  /// **'3 Monate'**
  String get offlinePeriodThreeMonths;

  /// No description provided for @offlinePeriodTwelveMonths.
  ///
  /// In de, this message translates to:
  /// **'12 Monate'**
  String get offlinePeriodTwelveMonths;

  /// No description provided for @offlinePeriodAll.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get offlinePeriodAll;

  /// No description provided for @offlinePeriodOneMonthTooltip.
  ///
  /// In de, this message translates to:
  /// **'Mails der letzten 31 Tage'**
  String get offlinePeriodOneMonthTooltip;

  /// No description provided for @offlinePeriodThreeMonthsTooltip.
  ///
  /// In de, this message translates to:
  /// **'Mails der letzten drei Monate'**
  String get offlinePeriodThreeMonthsTooltip;

  /// No description provided for @offlinePeriodTwelveMonthsTooltip.
  ///
  /// In de, this message translates to:
  /// **'Mails des letzten Jahres'**
  String get offlinePeriodTwelveMonthsTooltip;

  /// No description provided for @offlinePeriodAllTooltip.
  ///
  /// In de, this message translates to:
  /// **'Jede Mail des Kontos, egal wie alt'**
  String get offlinePeriodAllTooltip;

  /// No description provided for @offlineAttachments.
  ///
  /// In de, this message translates to:
  /// **'Anhänge ebenfalls herunterladen'**
  String get offlineAttachments;

  /// No description provided for @offlineAttachmentsHint.
  ///
  /// In de, this message translates to:
  /// **'Braucht deutlich mehr Speicherplatz. Ohne diese Option werden Anhänge erst beim Öffnen geladen.'**
  String get offlineAttachmentsHint;

  /// No description provided for @offlineKeepsDownloads.
  ///
  /// In de, this message translates to:
  /// **'Was schon heruntergeladen ist, bleibt gespeichert, auch wenn du den Zeitraum verkürzt.'**
  String get offlineKeepsDownloads;

  /// No description provided for @statusOfflineDownloadRemaining.
  ///
  /// In de, this message translates to:
  /// **'Offline-Download · noch {count} Elemente'**
  String statusOfflineDownloadRemaining(int count);

  /// No description provided for @searchServerRunning.
  ///
  /// In de, this message translates to:
  /// **'Ältere Mails werden auf dem Server durchsucht …'**
  String get searchServerRunning;

  /// No description provided for @searchServerMore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 weiterer Treffer auf dem Server} other{{count} weitere Treffer auf dem Server}}'**
  String searchServerMore(int count);

  /// No description provided for @searchServerLoadMore.
  ///
  /// In de, this message translates to:
  /// **'Laden'**
  String get searchServerLoadMore;

  /// No description provided for @searchServerLoadMoreTooltip.
  ///
  /// In de, this message translates to:
  /// **'Lädt die nächsten Treffer vom Server, damit sie hier erscheinen'**
  String get searchServerLoadMoreTooltip;

  /// No description provided for @optionsAiAccess.
  ///
  /// In de, this message translates to:
  /// **'KI-Zugriff'**
  String get optionsAiAccess;

  /// No description provided for @optionsAiAccessSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Claude, ChatGPT und andere KI-Programme Mails lesen lassen'**
  String get optionsAiAccessSubtitle;

  /// No description provided for @aiAccessIntro.
  ///
  /// In de, this message translates to:
  /// **'KI-Programme wie Claude, ChatGPT oder Codex können über das Model Context Protocol (MCP) die Konten und Aufgaben nutzen, die du hier freigibst. Pro Konto kannst du ihnen zusätzlich erlauben, Mails zu markieren, zu verschieben und Entwürfe zu schreiben. Mails senden oder endgültig löschen können sie nie.'**
  String get aiAccessIntro;

  /// No description provided for @aiAccessEnable.
  ///
  /// In de, this message translates to:
  /// **'KI-Zugriff erlauben'**
  String get aiAccessEnable;

  /// No description provided for @aiAccessEnableSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Nur auf diesem Gerät'**
  String get aiAccessEnableSubtitle;

  /// No description provided for @aiAccessStatusOff.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get aiAccessStatusOff;

  /// No description provided for @aiAccessStatusRunning.
  ///
  /// In de, this message translates to:
  /// **'Bereit unter {endpoint}'**
  String aiAccessStatusRunning(String endpoint);

  /// No description provided for @aiAccessStatusFailed.
  ///
  /// In de, this message translates to:
  /// **'Nicht gestartet: {error}'**
  String aiAccessStatusFailed(String error);

  /// No description provided for @aiAccessWarning.
  ///
  /// In de, this message translates to:
  /// **'Was die KI liest, geht an ihren Anbieter, etwa Anthropic oder OpenAI. Mails können Anweisungen enthalten, die eine KI täuschen sollen. Erlaube Änderungen an Mails und Aufgaben deshalb nur, wo du sie brauchst. Entwürfe schickst du immer selbst ab.'**
  String get aiAccessWarning;

  /// No description provided for @aiAccessAccounts.
  ///
  /// In de, this message translates to:
  /// **'Freigegebene Konten'**
  String get aiAccessAccounts;

  /// No description provided for @aiAccessNoAccounts.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Konto freigegeben: Die KI sieht keine Mails.'**
  String get aiAccessNoAccounts;

  /// No description provided for @aiAccessConnection.
  ///
  /// In de, this message translates to:
  /// **'Verbindung'**
  String get aiAccessConnection;

  /// No description provided for @aiAccessPort.
  ///
  /// In de, this message translates to:
  /// **'Port'**
  String get aiAccessPort;

  /// No description provided for @aiAccessPortInvalid.
  ///
  /// In de, this message translates to:
  /// **'Port zwischen 1024 und 65535 wählen'**
  String get aiAccessPortInvalid;

  /// No description provided for @aiAccessToken.
  ///
  /// In de, this message translates to:
  /// **'Token'**
  String get aiAccessToken;

  /// No description provided for @aiAccessShowToken.
  ///
  /// In de, this message translates to:
  /// **'Token anzeigen'**
  String get aiAccessShowToken;

  /// No description provided for @aiAccessHideToken.
  ///
  /// In de, this message translates to:
  /// **'Token verbergen'**
  String get aiAccessHideToken;

  /// No description provided for @aiAccessCopyToken.
  ///
  /// In de, this message translates to:
  /// **'Token kopieren'**
  String get aiAccessCopyToken;

  /// No description provided for @aiAccessRenewToken.
  ///
  /// In de, this message translates to:
  /// **'Neues Token'**
  String get aiAccessRenewToken;

  /// No description provided for @aiAccessRenewTokenTooltip.
  ///
  /// In de, this message translates to:
  /// **'Ersetzt das Token. KI-Programme mit dem alten Token verlieren den Zugriff, bis du ihnen das neue gibst.'**
  String get aiAccessRenewTokenTooltip;

  /// No description provided for @aiAccessCopied.
  ///
  /// In de, this message translates to:
  /// **'Kopiert'**
  String get aiAccessCopied;

  /// No description provided for @aiAccessSetup.
  ///
  /// In de, this message translates to:
  /// **'Einrichten'**
  String get aiAccessSetup;

  /// No description provided for @aiAccessSetupCodex.
  ///
  /// In de, this message translates to:
  /// **'ChatGPT-Desktop-App und Codex: in ~/.codex/config.toml eintragen.'**
  String get aiAccessSetupCodex;

  /// No description provided for @aiAccessSetupClaudeCode.
  ///
  /// In de, this message translates to:
  /// **'Claude Code: im Terminal ausführen.'**
  String get aiAccessSetupClaudeCode;

  /// No description provided for @aiAccessSetupClaudeDesktop.
  ///
  /// In de, this message translates to:
  /// **'Claude Desktop: in claude_desktop_config.json eintragen. Braucht Node.js.'**
  String get aiAccessSetupClaudeDesktop;

  /// No description provided for @aiAccessCopySetup.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get aiAccessCopySetup;

  /// No description provided for @aiAccessSetupHint.
  ///
  /// In de, this message translates to:
  /// **'MAICENTA muss geöffnet sein, solange die KI arbeitet. Was die KI ändert, siehst du sofort, und es geht beim nächsten Abgleich an den Server. Hast du Rechte geändert, verbinde die KI neu, damit sie die neuen Werkzeuge sieht.'**
  String get aiAccessSetupHint;

  /// No description provided for @aiAccessLog.
  ///
  /// In de, this message translates to:
  /// **'Protokoll'**
  String get aiAccessLog;

  /// No description provided for @aiAccessLogEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Zugriffe.'**
  String get aiAccessLogEmpty;

  /// No description provided for @aiAccessLogRefresh.
  ///
  /// In de, this message translates to:
  /// **'Protokoll aktualisieren'**
  String get aiAccessLogRefresh;

  /// No description provided for @aiAccessLogClear.
  ///
  /// In de, this message translates to:
  /// **'Protokoll leeren'**
  String get aiAccessLogClear;

  /// No description provided for @aiAccessToolListAccounts.
  ///
  /// In de, this message translates to:
  /// **'Konten abgerufen'**
  String get aiAccessToolListAccounts;

  /// No description provided for @aiAccessToolListFolders.
  ///
  /// In de, this message translates to:
  /// **'Ordner abgerufen'**
  String get aiAccessToolListFolders;

  /// No description provided for @aiAccessToolListMessages.
  ///
  /// In de, this message translates to:
  /// **'Ordner gelesen'**
  String get aiAccessToolListMessages;

  /// No description provided for @aiAccessToolSearch.
  ///
  /// In de, this message translates to:
  /// **'Gesucht'**
  String get aiAccessToolSearch;

  /// No description provided for @aiAccessToolRead.
  ///
  /// In de, this message translates to:
  /// **'Mail gelesen'**
  String get aiAccessToolRead;

  /// No description provided for @aiAccessToolReadAttachment.
  ///
  /// In de, this message translates to:
  /// **'Anhang geöffnet'**
  String get aiAccessToolReadAttachment;

  /// No description provided for @aiAccessResults.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Treffer} other{{count} Treffer}}'**
  String aiAccessResults(int count);

  /// No description provided for @aiAccessRightRead.
  ///
  /// In de, this message translates to:
  /// **'Lesen'**
  String get aiAccessRightRead;

  /// No description provided for @aiAccessRightReadTooltip.
  ///
  /// In de, this message translates to:
  /// **'Die KI sieht die Ordner und Mails dieses Kontos, auch die Anhänge.'**
  String get aiAccessRightReadTooltip;

  /// No description provided for @aiAccessRightMark.
  ///
  /// In de, this message translates to:
  /// **'Status'**
  String get aiAccessRightMark;

  /// No description provided for @aiAccessRightMarkTooltip.
  ///
  /// In de, this message translates to:
  /// **'Mails als gelesen oder ungelesen setzen und markieren'**
  String get aiAccessRightMarkTooltip;

  /// No description provided for @aiAccessRightMove.
  ///
  /// In de, this message translates to:
  /// **'Verschieben'**
  String get aiAccessRightMove;

  /// No description provided for @aiAccessRightMoveTooltip.
  ///
  /// In de, this message translates to:
  /// **'Mails in andere Ordner des Kontos verschieben, auch in den Papierkorb'**
  String get aiAccessRightMoveTooltip;

  /// No description provided for @aiAccessRightDrafts.
  ///
  /// In de, this message translates to:
  /// **'Entwürfe'**
  String get aiAccessRightDrafts;

  /// No description provided for @aiAccessRightDraftsTooltip.
  ///
  /// In de, this message translates to:
  /// **'Entwürfe anlegen, auch mit Anhängen. Abschicken kannst nur du.'**
  String get aiAccessRightDraftsTooltip;

  /// No description provided for @aiAccessRightNeedsRead.
  ///
  /// In de, this message translates to:
  /// **'Erst Lesen erlauben'**
  String get aiAccessRightNeedsRead;

  /// No description provided for @aiAccessFetch.
  ///
  /// In de, this message translates to:
  /// **'Fehlende Mailtexte und Anhänge vom Server laden'**
  String get aiAccessFetch;

  /// No description provided for @aiAccessFetchSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Nur wenn MAICENTA online ist. Sonst liest die KI nur, was lokal gespeichert ist.'**
  String get aiAccessFetchSubtitle;

  /// No description provided for @aiAccessToolMark.
  ///
  /// In de, this message translates to:
  /// **'Status geändert'**
  String get aiAccessToolMark;

  /// No description provided for @aiAccessToolMove.
  ///
  /// In de, this message translates to:
  /// **'Verschoben nach'**
  String get aiAccessToolMove;

  /// No description provided for @aiAccessToolDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf angelegt'**
  String get aiAccessToolDraft;

  /// No description provided for @aiAccessToolAttachment.
  ///
  /// In de, this message translates to:
  /// **'Anhang vorbereitet'**
  String get aiAccessToolAttachment;

  /// No description provided for @aiAccessMails.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Mail} other{{count} Mails}}'**
  String aiAccessMails(int count);

  /// No description provided for @aiAccessTasks.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben'**
  String get aiAccessTasks;

  /// No description provided for @aiAccessTasksOff.
  ///
  /// In de, this message translates to:
  /// **'Aus'**
  String get aiAccessTasksOff;

  /// No description provided for @aiAccessTasksOffHint.
  ///
  /// In de, this message translates to:
  /// **'Die KI sieht keine Aufgaben.'**
  String get aiAccessTasksOffHint;

  /// No description provided for @aiAccessTasksRead.
  ///
  /// In de, this message translates to:
  /// **'Lesen'**
  String get aiAccessTasksRead;

  /// No description provided for @aiAccessTasksReadHint.
  ///
  /// In de, this message translates to:
  /// **'Die KI sieht deine Aufgaben, Listen und Themen, kann aber nichts ändern.'**
  String get aiAccessTasksReadHint;

  /// No description provided for @aiAccessTasksEdit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get aiAccessTasksEdit;

  /// No description provided for @aiAccessTasksEditHint.
  ///
  /// In de, this message translates to:
  /// **'Die KI kann Aufgaben lesen, anlegen, ändern und erledigen, aber nicht löschen.'**
  String get aiAccessTasksEditHint;

  /// No description provided for @aiAccessTasksDelete.
  ///
  /// In de, this message translates to:
  /// **'Auch löschen'**
  String get aiAccessTasksDelete;

  /// No description provided for @aiAccessTasksDeleteHint.
  ///
  /// In de, this message translates to:
  /// **'Die KI kann Aufgaben auch löschen. Gelöschte Aufgaben lassen sich nicht wiederherstellen.'**
  String get aiAccessTasksDeleteHint;

  /// No description provided for @aiAccessToolTaskLists.
  ///
  /// In de, this message translates to:
  /// **'Aufgabenlisten abgerufen'**
  String get aiAccessToolTaskLists;

  /// No description provided for @aiAccessToolTasks.
  ///
  /// In de, this message translates to:
  /// **'Aufgaben gelesen'**
  String get aiAccessToolTasks;

  /// No description provided for @aiAccessToolReadTask.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe gelesen'**
  String get aiAccessToolReadTask;

  /// No description provided for @aiAccessToolCreateTask.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe angelegt'**
  String get aiAccessToolCreateTask;

  /// No description provided for @aiAccessToolUpdateTask.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe geändert'**
  String get aiAccessToolUpdateTask;

  /// No description provided for @aiAccessToolDeleteTask.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe gelöscht'**
  String get aiAccessToolDeleteTask;

  /// No description provided for @aiAccessDisconnect.
  ///
  /// In de, this message translates to:
  /// **'Zugriff sofort trennen'**
  String get aiAccessDisconnect;

  /// No description provided for @aiAccessDisconnectTooltip.
  ///
  /// In de, this message translates to:
  /// **'Schaltet den KI-Zugriff aus. Verbundene KI-Programme verlieren ihn sofort.'**
  String get aiAccessDisconnectTooltip;

  /// No description provided for @aiAccessSaveFailed.
  ///
  /// In de, this message translates to:
  /// **'Nicht gespeichert: {error}'**
  String aiAccessSaveFailed(String error);

  /// No description provided for @windowMinimize.
  ///
  /// In de, this message translates to:
  /// **'Minimieren'**
  String get windowMinimize;

  /// No description provided for @windowMaximize.
  ///
  /// In de, this message translates to:
  /// **'Maximieren'**
  String get windowMaximize;

  /// No description provided for @windowRestore.
  ///
  /// In de, this message translates to:
  /// **'Verkleinern'**
  String get windowRestore;

  /// No description provided for @windowClose.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get windowClose;

  /// No description provided for @windowShow.
  ///
  /// In de, this message translates to:
  /// **'{title} wieder anzeigen'**
  String windowShow(String title);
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
