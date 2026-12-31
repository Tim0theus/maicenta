// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get mailModule => 'E-Mail';

  @override
  String get favorites => 'Favoriten';

  @override
  String get localArea => 'Lokaler Bereich';

  @override
  String get noMailAccountConnected => 'Kein Mailkonto verbunden';

  @override
  String mailAccountsConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Mailkonten verbunden',
      one: '1 Mailkonto verbunden',
    );
    return '$_temp0';
  }

  @override
  String get allInboxes => 'Alle Posteingänge';

  @override
  String get unreadEmails => 'Ungelesene E-Mails';

  @override
  String get followUp => 'Zur Nachverfolgung';

  @override
  String get accountMenu => 'Kontomenü';

  @override
  String get accountReorderHint => 'Ziehen, um die Konten anzuordnen';

  @override
  String get accountMoveUp => 'Nach oben verschieben';

  @override
  String get accountMoveDown => 'Nach unten verschieben';

  @override
  String get accountSettings => 'Kontoeinstellungen';

  @override
  String get newLocalFolder => 'Neuer lokaler Ordner';

  @override
  String get mailboxInbox => 'Posteingang';

  @override
  String get mailboxDrafts => 'Entwürfe';

  @override
  String get mailboxSent => 'Gesendet';

  @override
  String get mailboxArchive => 'Archiv';

  @override
  String get mailboxTrash => 'Papierkorb';

  @override
  String get mailboxJunk => 'Spam';

  @override
  String get virtualFlagged => 'Markiert';

  @override
  String get virtualUnread => 'Ungelesen';

  @override
  String get optionsLanguage => 'Sprache';

  @override
  String get optionsLanguageSystem => 'Systemsprache';

  @override
  String get accountSetupStoredSource => 'Gespeichert';

  @override
  String get accountSetupIdentityAndPasswordRequired =>
      'Bitte Kontoname, gültige E-Mail-Adresse und Passwort angeben.';

  @override
  String get accountSetupIdentityRequired =>
      'Bitte Kontoname und eine gültige E-Mail-Adresse angeben.';

  @override
  String get accountSetupServerFieldsRequired =>
      'Bitte alle Serverfelder und gültige Ports zwischen 1 und 65535 angeben.';

  @override
  String accountSetupDetectingProvider(String address) {
    return 'Anbieter für $address wird erkannt …';
  }

  @override
  String accountSetupDetectionFailed(String error) {
    return 'Die automatische Erkennung war nicht möglich. Bitte die Servereinstellungen manuell eingeben.\n\n$error';
  }

  @override
  String accountSetupOpeningBrowser(String provider) {
    return '$provider wird im Browser geöffnet … Fenster geschlossen? Dann „Anmeldung abbrechen“ und neu starten.';
  }

  @override
  String get accountSetupOAuthTestUnavailable =>
      'OAuth-Verbindungstest ist nicht verfügbar.';

  @override
  String get accountSetupSignedInCheckingMailbox =>
      'Anmeldung erfolgreich. Zugriff auf das Postfach wird geprüft …';

  @override
  String get accountSetupSignedInCheckingServers =>
      'Anmeldung erfolgreich. Posteingang und Postausgang werden geprüft …';

  @override
  String accountSetupProviderConnected(String provider) {
    return '$provider wurde erfolgreich verbunden.';
  }

  @override
  String get accountSetupSignInCancelled => 'Anmeldung abgebrochen.';

  @override
  String accountSetupSignInFailed(String error) {
    return 'Anmeldung fehlgeschlagen: $error';
  }

  @override
  String get accountSetupNoServersFound =>
      'Für diese Adresse wurden keine Servereinstellungen gefunden. Bitte die Server manuell eingeben.';

  @override
  String accountSetupCheckingHosts(String imapHost, String smtpHost) {
    return '$imapHost und $smtpHost werden geprüft …';
  }

  @override
  String get accountSetupConnectionVerified =>
      'Verbindung erfolgreich geprüft.';

  @override
  String accountSetupDetectedServersRejected(String error) {
    return 'Die erkannten Server haben die Anmeldung nicht bestätigt. Bitte Passwort prüfen oder die Server manuell eingeben.\n\n$error';
  }

  @override
  String get accountSetupCheckingServers =>
      'Posteingang und Postausgang werden geprüft …';

  @override
  String accountSetupConnectionFailed(String error) {
    return 'Verbindung fehlgeschlagen: $error';
  }

  @override
  String get accountSetupEditTitle => 'Konto bearbeiten';

  @override
  String get accountSetupAddTitle => 'E-Mail-Konto hinzufügen';

  @override
  String get accountSetupCancel => 'Abbrechen';

  @override
  String get accountSetupContinue => 'Weiter';

  @override
  String get accountSetupBack => 'Zurück';

  @override
  String get accountSetupSignInAndTest => 'Anmelden und testen';

  @override
  String get accountSetupTestConnection => 'Verbindung testen';

  @override
  String get accountSetupSave => 'Speichern';

  @override
  String get accountSetupAddAccount => 'Konto hinzufügen';

  @override
  String get accountSetupIdentityIntro =>
      'Gib deine E-Mail-Adresse ein. MAICENTA erkennt den passenden Zugang automatisch und schlägt ihn dir vor. Du kannst die Auswahl danach jederzeit ändern.';

  @override
  String get accountSetupAccountName => 'Kontoname (nur in MAICENTA sichtbar)';

  @override
  String get accountSetupSenderName =>
      'Dein Name (sehen Empfänger als Absender)';

  @override
  String get accountSetupEmailAddress => 'E-Mail-Adresse';

  @override
  String get accountSetupAdvanced => 'Erweitert';

  @override
  String get accountSetupEditServersManually => 'Server manuell anpassen';

  @override
  String get accountSetupSignInWithMicrosoft => 'Mit Microsoft anmelden';

  @override
  String get accountSetupSignInWithGoogle => 'Mit Google anmelden';

  @override
  String get accountSetupCancelSignIn => 'Anmeldung abbrechen';

  @override
  String get accountSetupSignInAgain => 'Erneut im Browser anmelden';

  @override
  String get accountSetupOAuthEditHint =>
      'Die Anmeldung öffnet den Browser deines Systems. MAICENTA sieht dein Passwort nie; es speichert nur die Zugangsschlüssel im verschlüsselten Profil.';

  @override
  String get accountSetupOAuthAddHint =>
      'Die Anmeldung öffnet den Browser deines Systems. Nach der Bestätigung prüft MAICENTA den Zugriff und legt das Konto an. Dein Passwort sieht MAICENTA nie; es speichert nur die Zugangsschlüssel im verschlüsselten Profil.';

  @override
  String get accountSetupMailboxPassword => 'Passwort deines E-Mail-Postfachs';

  @override
  String accountSetupDetectedServers(
    String imapHost,
    String smtpHost,
    String source,
  ) {
    return 'Posteingang $imapHost, Postausgang $smtpHost ($source). Das Passwort wird nur an diese Server gesendet und im verschlüsselten Profil gespeichert.';
  }

  @override
  String get accountSetupPasswordOrAppPassword => 'Passwort oder App-Passwort';

  @override
  String get accountSetupKeepPasswordHint =>
      'Beim Bearbeiten kann das Passwort leer bleiben; das gespeicherte bleibt dann erhalten.';

  @override
  String get accountSetupIncomingImap => 'Posteingang (IMAP)';

  @override
  String get accountSetupImapUsername => 'IMAP-Benutzername';

  @override
  String get accountSetupOutgoingSmtp => 'Postausgang (SMTP)';

  @override
  String get accountSetupSmtpUsername => 'SMTP-Benutzername';

  @override
  String get accountSetupRecommended => 'Empfohlen';

  @override
  String get accountSetupServer => 'Server';

  @override
  String get accountSetupPort => 'Port';

  @override
  String get accountSetupSecurity => 'Sicherheit';

  @override
  String get mailDataYesterday => 'Gestern';

  @override
  String mailDataShortDate(String day, String month, String year) {
    return '$day.$month.$year';
  }

  @override
  String oauthMailAccessNotGranted(String provider) {
    return 'Du hast MAICENTA keinen Zugriff auf deine E-Mails bei $provider erlaubt. Bitte melde dich erneut an und setze auf der Anmeldeseite den Haken beim E-Mail-Zugriff, bevor du fortfährst.';
  }

  @override
  String get reauthenticationTitle => 'Erneute Anmeldung nötig';

  @override
  String reauthenticationMessage(String account) {
    return 'Der Zugriff auf „$account“ wurde widerrufen oder ist abgelaufen. Bitte melde dich erneut an, damit MAICENTA wieder E-Mails abrufen und senden kann.';
  }

  @override
  String reauthenticationPasswordMessage(String account) {
    return 'Der Mailserver von „$account“ hat das Passwort wiederholt abgelehnt. Falls du es geändert hast oder der Anbieter ein neues App-Passwort verlangt, melde dich erneut an, damit MAICENTA wieder E-Mails abrufen und senden kann.';
  }

  @override
  String reauthenticationShort(String account) {
    return '„$account“: Bitte erneut anmelden, der Zugriff wurde widerrufen oder ist abgelaufen.';
  }

  @override
  String get reauthenticationSignIn => 'Erneut anmelden';

  @override
  String get reauthenticationLater => 'Später';

  @override
  String get oauthSignInCancelled => 'Die Anmeldung wurde abgebrochen.';

  @override
  String oauthMissingClientId(String provider, String defineName) {
    return 'Dieser Build enthält noch keine OAuth-App-ID für $provider. Offizielle Builds bringen die MAICENTA-Registrierung mit; für einen eigenen Build starte mit --dart-define=$defineName=<Client-ID>.';
  }

  @override
  String oauthMissingClientSecret(String provider) {
    return 'Dieser Build enthält kein Client-Secret für $provider. Für einen eigenen Build starte mit --dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET=<Secret>.';
  }

  @override
  String get oauthInvalidRedirectUri =>
      'Die OAuth-Redirect-URI ist für diese App ungültig.';

  @override
  String oauthInvalidCallback(String returned, String expected) {
    return 'Die OAuth-Antwort verwendete einen ungültigen Rücksprung ($returned statt $expected).';
  }

  @override
  String get oauthBrowserLaunchFailed =>
      'Der Browser für die Anmeldung ließ sich nicht öffnen.';

  @override
  String get oauthInvalidState =>
      'Die OAuth-Antwort hatte einen ungültigen Statuswert.';

  @override
  String get oauthMissingAuthorizationCode =>
      'Der OAuth-Anbieter hat keinen Autorisierungscode geliefert.';

  @override
  String get oauthTokenExchangeRejected =>
      'Der OAuth-Anbieter hat den Token-Austausch abgelehnt.';

  @override
  String get oauthIncompleteTokens =>
      'Der OAuth-Anbieter hat keinen vollständig erneuerbaren Token-Satz geliefert.';

  @override
  String get oauthBrowserTimeout =>
      'Die Anmeldung im Browser wurde nicht rechtzeitig abgeschlossen.';

  @override
  String get oauthCompletionCancelled =>
      'Die Anmeldung wurde abgebrochen. Du kannst dieses Fenster schließen und zu MAICENTA zurückkehren.';

  @override
  String get oauthCompletionSucceeded =>
      'Anmeldung abgeschlossen. Du kannst dieses Fenster schließen und zu MAICENTA zurückkehren.';

  @override
  String get setupDetectionMicrosoftImapTitle =>
      'Microsoft 365 klassisch (IMAP/SMTP)';

  @override
  String get setupDetectionImapPasswordTitle => 'E-Mail-Server mit Passwort';

  @override
  String get setupDetectionManualTitle => 'Servereinstellungen selbst eingeben';

  @override
  String get setupDetectionExchangeOnPremisesTitle =>
      'Lokaler Exchange-Server erkannt';

  @override
  String get setupDetectionMicrosoftGraphDescription =>
      'Anmeldung mit deinem Microsoft-Konto im Browser. Funktioniert auch, wenn dein Unternehmen den klassischen Mailabruf abgeschaltet hat.';

  @override
  String get setupDetectionMicrosoftImapDescription =>
      'Anmeldung mit deinem Microsoft-Konto, Abruf über die klassischen Mailprotokolle. Nur nötig, wenn die empfohlene Variante nicht freigegeben ist.';

  @override
  String get setupDetectionGoogleDescription =>
      'Anmeldung mit deinem Google-Konto im Browser. Kein App-Passwort nötig.';

  @override
  String get setupDetectionImapPasswordDescription =>
      'Die Server wurden automatisch erkannt. Du meldest dich mit dem Passwort deines E-Mail-Postfachs an.';

  @override
  String get setupDetectionManualDescription =>
      'Für Sonderfälle oder wenn die automatische Erkennung nichts gefunden hat.';

  @override
  String get setupDetectionExchangeOnPremisesDescription =>
      'Diese Version unterstützt lokale Exchange-Server noch nicht. Frag deine Administration nach einem IMAP-Zugang.';

  @override
  String get setupDetectionMicrosoftGraphTechnical =>
      'OAuth 2.0 mit PKCE, Microsoft Graph API (Mail.ReadWrite, Mail.Send, Calendars.ReadWrite, Contacts.ReadWrite, Tasks.ReadWrite). Kalender, Kontakte und To-Do-Listen kommen automatisch mit. Keine Push-Benachrichtigungen; regelmäßiger Abgleich.';

  @override
  String get setupDetectionMicrosoftImapTechnical =>
      'OAuth 2.0 mit PKCE, IMAP und SMTP mit XOAUTH2 über outlook.office365.com und smtp.office365.com.';

  @override
  String get setupDetectionGoogleTechnical =>
      'OAuth 2.0 mit PKCE, IMAP und SMTP mit XOAUTH2 über imap.gmail.com und smtp.gmail.com.';

  @override
  String get setupDetectionImapPasswordTechnical =>
      'IMAP und SMTP mit Passwort. Server aus Domain-Autokonfiguration, DNS oder Providerdatenbank.';

  @override
  String get setupDetectionManualTechnical =>
      'IMAP und SMTP mit Passwort, Server manuell.';

  @override
  String get setupDetectionExchangeOnPremisesTechnical =>
      'DNS-Eintrag _autodiscover._tcp gefunden. EWS wird nicht unterstützt.';

  @override
  String setupDetectionStoredSetup(String method) {
    return 'Gespeicherte Einrichtung: $method';
  }

  @override
  String get setupDetectionMicrosoftAccountDetected =>
      'Microsoft-Konto erkannt.';

  @override
  String setupDetectionMicrosoft365Domain(String domain) {
    return 'Die Domain $domain ist bei Microsoft 365 registriert.';
  }

  @override
  String get setupDetectionGoogleAccountDetected => 'Google-Konto erkannt.';

  @override
  String get setupDetectionGoogleAppPasswordNeeded =>
      'Google-Konto erkannt. Gmail verbindet sich mit einem App-Passwort: Schalte in deinem Google-Konto die Bestätigung in zwei Schritten ein, erstelle ein App-Passwort und gib es unten als Passwort ein.';

  @override
  String get accountSetupCreateGoogleAppPassword =>
      'App-Passwort bei Google erstellen';

  @override
  String setupDetectionServerSettingsFound(String domain, String source) {
    return 'Servereinstellungen für $domain gefunden ($source).';
  }

  @override
  String setupDetectionNoProviderDetected(String domain) {
    return 'Für $domain wurde kein Anbieter automatisch erkannt.';
  }

  @override
  String get setupDetectionGoogleDefaultServers => 'Google-Standardserver';

  @override
  String get autodiscoveryInvalidEmail => 'Die E-Mail-Adresse ist ungültig.';

  @override
  String get autodiscoveryInvalidDomain => 'Die E-Mail-Domain ist ungültig.';

  @override
  String get autodiscoverySourceDomainAutoconfig => 'Domain-Autokonfiguration';

  @override
  String get autodiscoverySourceProviderDatabase => 'Providerdatenbank';

  @override
  String get autodiscoverySourceKnownProvider => 'Bekannter Anbieter';

  @override
  String get autodiscoverySourceStandardHostNames => 'Standard-Hostnamen';

  @override
  String get autodiscoverySourceMxHint => 'DNS-MX-Hinweis';

  @override
  String autodiscoverySourceMailHost(String provider) {
    return 'Mail-Hoster $provider (MX-Eintrag)';
  }

  @override
  String get mailTitleAppModules => 'MAICENTA-Module';

  @override
  String get mailTitleLogo => 'MAICENTA-Logo';

  @override
  String get mailSyncAllFolders => 'Alle Ordner synchronisieren';

  @override
  String get mailSearchHint =>
      'Betreff, Personen, Inhalte und Anhänge durchsuchen';

  @override
  String get mailNotifications => 'Benachrichtigungen';

  @override
  String get mailSettings => 'Einstellungen';

  @override
  String get mailLocalProfile => 'Lokales Profil';

  @override
  String get mailModuleCalendar => 'Kalender';

  @override
  String get mailModuleTasks => 'Aufgaben';

  @override
  String get mailModuleContacts => 'Kontakte';

  @override
  String get mailModuleMoreApps => 'Weitere Apps';

  @override
  String get mailMyCalendar => 'Mein Kalender';

  @override
  String get mailMyTasks => 'Meine Aufgaben';

  @override
  String get mailMyContacts => 'Meine Kontakte';

  @override
  String get ribbonTabFile => 'Datei';

  @override
  String get ribbonTabHome => 'Start';

  @override
  String get ribbonTabSendReceive => 'Senden/Empfangen';

  @override
  String get ribbonTabFolder => 'Ordner';

  @override
  String get ribbonTabView => 'Ansicht';

  @override
  String get ribbonNewMail => 'Neue E-Mail';

  @override
  String get ribbonNewEvent => 'Neuer Termin';

  @override
  String get ribbonNewTask => 'Neue Aufgabe';

  @override
  String get ribbonNewContact => 'Neuer Kontakt';

  @override
  String get ribbonGroupNew => 'Neu';

  @override
  String get ribbonGroupActions => 'Aktionen';

  @override
  String get ribbonRefresh => 'Aktualisieren';

  @override
  String get ribbonOptions => 'Optionen';

  @override
  String get ribbonGroupSendReceive => 'Senden und Empfangen';

  @override
  String get ribbonAllFolders => 'Alle Ordner';

  @override
  String get ribbonUpdateFolder => 'Ordner aktualisieren';

  @override
  String get ribbonGroupConnection => 'Verbindung';

  @override
  String get ribbonWorkOnline => 'Online arbeiten';

  @override
  String get ribbonWorkOffline => 'Offline arbeiten';

  @override
  String get ribbonShowProgress => 'Fortschritt anzeigen';

  @override
  String get ribbonNewFolder => 'Neuer Ordner';

  @override
  String get ribbonGroupFolderActions => 'Ordneraktionen';

  @override
  String get ribbonRename => 'Umbenennen';

  @override
  String get ribbonDeleteFolder => 'Ordner löschen';

  @override
  String get ribbonMarkAllRead => 'Alle als gelesen';

  @override
  String get ribbonGroupLayout => 'Layout';

  @override
  String get ribbonFolderPane => 'Ordnerbereich';

  @override
  String get ribbonReadingPane => 'Lesebereich';

  @override
  String get ribbonGroupCurrentView => 'Aktuelle Ansicht';

  @override
  String get ribbonSort => 'Sortieren';

  @override
  String get ribbonZoom => 'Zoom';

  @override
  String get ribbonGroupProfile => 'Profil';

  @override
  String get ribbonImportExport => 'Import/Export';

  @override
  String get ribbonGroupApplication => 'Anwendung';

  @override
  String get ribbonGroupDraft => 'Entwurf';

  @override
  String get ribbonGroupRespond => 'Antworten';

  @override
  String get ribbonGroupDelete => 'Löschen';

  @override
  String get ribbonGroupTags => 'Kategorien';

  @override
  String get ribbonFollowUp => 'Nachverfolgen';

  @override
  String get ribbonSynchronize => 'Synchronisieren';

  @override
  String get folderShowSubfolders => 'Unterordner anzeigen';

  @override
  String get folderHideSubfolders => 'Unterordner ausblenden';

  @override
  String get paneResizeTooltip =>
      'Ziehen, um die Breite zu ändern · Doppelklick: Standardbreite';

  @override
  String get folderAddFavorite => 'Zu Favoriten hinzufügen';

  @override
  String get folderRemoveFavorite => 'Aus Favoriten entfernen';

  @override
  String get folderMarkAllRead => 'Alle als gelesen markieren';

  @override
  String get folderEmpty => 'Ordner leeren';

  @override
  String get folderNew => 'Neuer Ordner';

  @override
  String get folderRename => 'Umbenennen';

  @override
  String get folderDelete => 'Ordner löschen';

  @override
  String shellEmptyFolderTitle(String folder) {
    return '„$folder“ leeren?';
  }

  @override
  String shellEmptyFolderLocalMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Nachrichten werden endgültig gelöscht. Das lässt sich nicht rückgängig machen.',
      one:
          '1 Nachricht wird endgültig gelöscht. Das lässt sich nicht rückgängig machen.',
    );
    return '$_temp0';
  }

  @override
  String shellEmptyFolderRemoteMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Nachrichten werden endgültig gelöscht, beim nächsten Abgleich auch auf dem Server. Das lässt sich nicht rückgängig machen.',
      one:
          '1 Nachricht wird endgültig gelöscht, beim nächsten Abgleich auch auf dem Server. Das lässt sich nicht rückgängig machen.',
    );
    return '$_temp0';
  }

  @override
  String get shellEmptyFolderGraphMessage =>
      'Erfasst werden nur Nachrichten, die in diesem Ordner bereits auf diesem Gerät gespeichert sind. Beim nächsten Abgleich werden sie auch auf dem Server endgültig gelöscht, sofern sie noch in diesem Ordner liegen. Das lässt sich nicht rückgängig machen.';

  @override
  String shellFolderAlreadyEmpty(String folder) {
    return '„$folder“ ist bereits leer.';
  }

  @override
  String shellFolderEmptied(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Nachrichten aus „$folder“ wurden gelöscht.',
      one: '1 Nachricht aus „$folder“ wurde gelöscht.',
    );
    return '$_temp0';
  }

  @override
  String shellFolderEmptiedWithKept(int count, String folder, int kept) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Nachrichten aus „$folder“ wurden gelöscht; $kept bleiben, bis ihre Änderungen beim Server angekommen sind.',
      one:
          '1 Nachricht aus „$folder“ wurde gelöscht; $kept bleiben, bis ihre Änderungen beim Server angekommen sind.',
    );
    return '$_temp0';
  }

  @override
  String messageListCount(int count) {
    return '$count Elemente';
  }

  @override
  String messageListCountOfTotal(int shown, int total) {
    return '$shown von $total Elementen';
  }

  @override
  String get messageFilterAll => 'Alle';

  @override
  String get messageFilterUnread => 'Ungelesen';

  @override
  String get messageFilterMenu => 'Sortieren und filtern';

  @override
  String get messageFilterAllMessages => 'Alle Nachrichten';

  @override
  String get messageFilterUnreadOnly => 'Nur ungelesen';

  @override
  String get messageFilterFlaggedOnly => 'Nur markiert';

  @override
  String get messageListFirstSync =>
      'Deine E-Mails werden geladen …\nDie neuesten Nachrichten erscheinen gleich.';

  @override
  String get messageListEmpty => 'Keine Nachrichten gefunden';

  @override
  String get messageLoadingOlder => 'Ältere Nachrichten werden geladen …';

  @override
  String get messageLoadOlder => 'Ältere Nachrichten laden';

  @override
  String get messageEditDraft => 'Entwurf bearbeiten';

  @override
  String get messageOpen => 'Öffnen';

  @override
  String get messageReply => 'Antworten';

  @override
  String get messageReplyAll => 'Allen antworten';

  @override
  String get messageForward => 'Weiterleiten';

  @override
  String get messageAnsweredMark => 'Beantwortet';

  @override
  String get messageForwardedMark => 'Weitergeleitet';

  @override
  String conversationTitle(int count) {
    return 'Konversation ($count)';
  }

  @override
  String get conversationShow =>
      'Frühere und spätere Nachrichten dieser Konversation anzeigen';

  @override
  String get conversationHide => 'Konversation ausblenden';

  @override
  String get conversationCurrent => 'Diese Nachricht';

  @override
  String get conversationOpen => 'In eigenem Fenster öffnen';

  @override
  String messageOriginTooltip(String account, String folder) {
    return 'Konto: $account\nOrdner: $folder';
  }

  @override
  String messageOriginAccountTooltip(String account) {
    return 'Konto: $account';
  }

  @override
  String mailLinkInvalid(String url) {
    return 'Ungültiger Link: $url';
  }

  @override
  String mailLinkBlocked(String url) {
    return 'Dieser Link-Typ wird aus Sicherheitsgründen nicht geöffnet: $url';
  }

  @override
  String mailLinkNotOpened(String url) {
    return 'Der Link konnte nicht geöffnet werden: $url';
  }

  @override
  String get mailLinkOpen => 'Link öffnen';

  @override
  String get mailLinkCopy => 'Link kopieren';

  @override
  String get mailLinkCopyAddress => 'E-Mail-Adresse kopieren';

  @override
  String get mailLinkCopied => 'Link kopiert';

  @override
  String get mailLinkAddressCopied => 'E-Mail-Adresse kopiert';

  @override
  String get attachmentOpen => 'Öffnen';

  @override
  String get attachmentDownloadAndOpen => 'Vom Server laden und öffnen';

  @override
  String get attachmentMoreActions => 'Weitere Aktionen';

  @override
  String get attachmentNotOpened => 'Anhang konnte nicht geöffnet werden';

  @override
  String attachmentNoViewer(String fileName) {
    return 'Für „$fileName“ ist keine App zum Öffnen eingerichtet. Speichern Sie die Datei über den Pfeil daneben.';
  }

  @override
  String get attachmentBlockedTitle => 'Anhang wird nicht geöffnet';

  @override
  String attachmentBlockedMessage(String fileName) {
    return '„$fileName“ kann beim Öffnen Programme ausführen und wird deshalb nicht direkt geöffnet. Wenn Sie dem Absender vertrauen, speichern Sie die Datei über den Pfeil daneben.';
  }

  @override
  String get linkedTextEdit => 'Bearbeiten';

  @override
  String get advancedSearchOpen =>
      'Erweiterte Suche: nach Absender, Empfänger, Betreff, Zeitraum oder Anhang filtern';

  @override
  String get advancedSearchTitle => 'Erweiterte Suche';

  @override
  String get advancedSearchWords => 'Suchbegriffe';

  @override
  String get advancedSearchWordsHint => 'Überall gesucht, beste Treffer zuerst';

  @override
  String get advancedSearchFrom => 'Von';

  @override
  String get advancedSearchFromHint => 'Name, Adresse oder @domain.de';

  @override
  String get advancedSearchTo => 'An';

  @override
  String get advancedSearchToHint => 'Name oder Adresse eines Empfängers';

  @override
  String get advancedSearchSubject => 'Betreff enthält';

  @override
  String get advancedSearchText => 'Text enthält';

  @override
  String get advancedSearchSince => 'Empfangen ab';

  @override
  String get advancedSearchUntil => 'Empfangen bis';

  @override
  String get advancedSearchPickDate => 'Datum wählen';

  @override
  String get advancedSearchClearDate => 'Datum entfernen';

  @override
  String get advancedSearchAttachments => 'Nur Mails mit Anhang';

  @override
  String get advancedSearchSyntax =>
      'Tipp: Filter lassen sich auch direkt ins Suchfeld schreiben, z. B. von:anna betreff:Rechnung ab:01.01.2025 anhang:ja';

  @override
  String get advancedSearchReset => 'Zurücksetzen';

  @override
  String get advancedSearchSubmit => 'Suchen';

  @override
  String get searchScopeCurrentFolder => 'Aktueller Ordner';

  @override
  String get searchScopeCurrentFolderHint => 'Nur der ausgewählte Ordner';

  @override
  String get searchScopeSubfolders => 'Unterordner';

  @override
  String get searchScopeSubfoldersHint =>
      'Der ausgewählte Ordner und alle Ordner darunter';

  @override
  String get searchScopeCurrentMailbox => 'Aktuelles Postfach';

  @override
  String get searchScopeCurrentMailboxHint => 'Alle Ordner des Kontos';

  @override
  String get searchScopeAllMailboxes => 'Alle Postfächer';

  @override
  String get searchScopeAllMailboxesHint => 'Alle Konten mit allen Ordnern';

  @override
  String searchScopeTooltip(String scope) {
    return 'Suchbereich: $scope';
  }

  @override
  String get messageMarkRead => 'Als gelesen markieren';

  @override
  String get messageMarkUnread => 'Als ungelesen markieren';

  @override
  String get messageClearFlag => 'Nachverfolgung löschen';

  @override
  String get messageFlagForFollowUp => 'Zur Nachverfolgung';

  @override
  String get messageArchive => 'Archivieren';

  @override
  String get messageMove => 'Verschieben';

  @override
  String get messageNotJunk => 'Kein Spam';

  @override
  String get messageMarkJunk => 'Als Spam behandeln';

  @override
  String get messageDelete => 'Löschen';

  @override
  String get messageMoveToTrash => 'In den Papierkorb';

  @override
  String get messageDeleteForGood => 'Endgültig löschen';

  @override
  String get shellDeleteForGoodTitle => 'Endgültig löschen?';

  @override
  String shellDeleteForGoodLocalMessage(String subject) {
    return '„$subject“ wird endgültig gelöscht. Das lässt sich nicht rückgängig machen.';
  }

  @override
  String shellDeleteForGoodRemoteMessage(String subject) {
    return '„$subject“ wird endgültig gelöscht, beim nächsten Abgleich auch auf dem Server. Das lässt sich nicht rückgängig machen.';
  }

  @override
  String shellDeletedForGood(String subject) {
    return '„$subject“ wurde endgültig gelöscht.';
  }

  @override
  String get shellDeleteForGoodKept =>
      'Der Entwurf wartet noch auf den Abgleich mit dem Server und kann erst danach gelöscht werden.';

  @override
  String get messageQuoteTitle => '--- Ursprüngliche Nachricht ---';

  @override
  String get messageQuoteDate => 'Datum';

  @override
  String get messageQuoteSubject => 'Betreff';

  @override
  String mailPersonalAccountSender(String address) {
    return 'Persönliches Konto <$address>';
  }

  @override
  String get mailPromptCancel => 'Abbrechen';

  @override
  String get mailPromptSave => 'Speichern';

  @override
  String get readingNoDisplayableRemoteImages =>
      'Die Serverkopie enthält keine darstellbaren externen Bilder.';

  @override
  String get readingNoMessageSelected => 'Keine Nachricht ausgewählt';

  @override
  String get readingImapDraftSynced =>
      'IMAP-Entwurf · Lokal bearbeitbar und synchronisiert';

  @override
  String get readingLocalDraftPending =>
      'Lokaler Entwurf · IMAP-Synchronisierung ausstehend';

  @override
  String get readingServerDraft =>
      'Serverentwurf · Beim Bearbeiten lädt MAICENTA ihn vollständig herunter';

  @override
  String get readingSafeHtmlImagesLoaded =>
      'Sichere HTML-Ansicht · Externe Bilder für diese Nachricht geladen · Skripte blockiert';

  @override
  String get readingSafeHtmlImagesBlocked =>
      'Sichere HTML-Ansicht · Externe Bilder und Skripte sind blockiert';

  @override
  String get readingSafeHtmlContentBlocked =>
      'Sichere HTML-Ansicht · Skripte und externe Inhalte sind blockiert';

  @override
  String get readingLoadImages => 'Bilder laden';

  @override
  String get readingReloadContent => 'Inhalt erneut laden';

  @override
  String get readingMessageWithoutText =>
      'Diese Nachricht enthält keinen Text.';

  @override
  String get readingOnlyRemoteImages =>
      'Diese Nachricht enthält keinen lokal darstellbaren Text. Sie besteht möglicherweise nur aus externen Bildern.';

  @override
  String get readingNoLocalText =>
      'Für diese Nachricht ist kein darstellbarer Text lokal gespeichert. Der Inhalt kann erneut vom Mailserver geladen werden.';

  @override
  String get readingLoadingContent => 'Inhalt wird vom Mailserver geladen …';

  @override
  String readingAttachmentDetails(String type, String size) {
    return '$type · $size';
  }

  @override
  String readingAttachmentDetailsOnServer(String type, String size) {
    return '$type · $size · Auf Server';
  }

  @override
  String get readingSaveAs => 'Speichern unter …';

  @override
  String get readingDownloadAndSave => 'Vom Server laden und speichern …';

  @override
  String get readingAttachmentPending =>
      'Anhang ist auf dem Mailserver vorhanden, lokal aber noch nicht verfügbar. Erneut synchronisieren oder Größenlimit prüfen.';

  @override
  String readingDraftTo(String recipients) {
    return 'An: $recipients';
  }

  @override
  String get readingNoRecipientYet => 'Noch kein Empfänger';

  @override
  String readingSenderTo(String email, String recipients) {
    return '$email  ·  an $recipients';
  }

  @override
  String readingRecipientMe(String address) {
    return 'mich ($address)';
  }

  @override
  String get readingRecipientsUnknown => 'unbekannte Empfänger';

  @override
  String get readingRecipientsShow => 'Alle Empfänger anzeigen';

  @override
  String get readingRecipientsHide => 'Empfänger ausblenden';

  @override
  String get readingAddressFrom => 'Von';

  @override
  String get readingAddressTo => 'An';

  @override
  String get readingAddressCc => 'Cc';

  @override
  String get readingAddressBcc => 'Bcc';

  @override
  String get readingMoreActions => 'Weitere Aktionen';

  @override
  String statusMailCounts(int items, int unread) {
    return 'Elemente: $items · Ungelesen: $unread';
  }

  @override
  String statusMailCountsPending(int items, int unread, int pending) {
    return 'Elemente: $items · Ungelesen: $unread · $pending ausstehend';
  }

  @override
  String statusSyncRemaining(int count) {
    return 'Synchronisierung läuft · noch $count Nachrichten';
  }

  @override
  String get statusSyncRunning => 'Synchronisierung läuft …';

  @override
  String get statusOfflineLocalData => 'Offline · lokaler Datenbestand';

  @override
  String get statusAllFoldersAvailable => 'Alle Ordner sind verfügbar';

  @override
  String statusZoom(int percent) {
    return '$percent %';
  }

  @override
  String get statusDisconnected => 'Keine Verbindung';

  @override
  String get connectionMissingTitle => 'Keine Verbindung';

  @override
  String get connectionMissingMessage =>
      'MAICENTA erreicht deine Server gerade nicht. Deine Konten, Mails und Termine bleiben gespeichert, und du musst dich nicht neu anmelden. Sobald die Verbindung wieder da ist, gleicht MAICENTA von selbst ab.';

  @override
  String get connectionInterceptedMessage =>
      'Dieses Netzwerk lässt MAICENTA nicht zu deinen Servern durch. In einem öffentlichen WLAN öffne den Browser und melde dich dort beim WLAN an. Deine Daten bleiben gespeichert; danach gleicht MAICENTA von selbst ab.';

  @override
  String get statusLocalOfflineMode => 'Lokaler Offline-Modus';

  @override
  String get statusLocalOnlineMode => 'Lokaler Online-Modus';

  @override
  String get startupLogoLabel => 'MAICENTA-Logo';

  @override
  String get startupFailedTitle => 'MAICENTA konnte nicht gestartet werden';

  @override
  String get startupFailedExplanation =>
      'Die lokale Profildatenbank oder der Rust-Core konnte nicht geöffnet werden.';

  @override
  String get startupDownloadCurrentVersion => 'Aktuelle Version herunterladen';

  @override
  String shellSearchFailed(String error) {
    return 'Die lokale Profilsuche ist fehlgeschlagen: $error';
  }

  @override
  String get shellContentNotAvailableOffline =>
      'Der Inhalt dieser katalogisierten Nachricht ist noch nicht lokal verfügbar.';

  @override
  String get shellLoadingContent =>
      'Nachrichteninhalt wird sicher vom IMAP-Server geladen …';

  @override
  String get shellMessageRemovedOnServer =>
      'Die Nachricht wurde inzwischen auf dem IMAP-Server entfernt und lokal aus dem Katalog gelöscht.';

  @override
  String get shellContentUnavailableTitle =>
      'Nachrichteninhalt nicht verfügbar';

  @override
  String shellContentUnavailableMessage(String error) {
    return 'Die Metadaten bleiben durchsuchbar. Der Inhalt konnte nicht vom IMAP-Server geladen werden.\n\n$error';
  }

  @override
  String shellLoadOlderFailed(String error) {
    return 'Ältere Nachrichten konnten nicht geladen werden: $error';
  }

  @override
  String get shellDraftsOpenWithEdit =>
      'Entwürfe werden mit „Entwurf bearbeiten“ geöffnet.';

  @override
  String get shellDraftCannotBeForwarded =>
      'Ein Entwurf kann nicht weitergeleitet werden.';

  @override
  String get shellForwardLoadingAttachments =>
      'Anhänge für die Weiterleitung werden geladen …';

  @override
  String shellForwardAttachmentsMissing(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Anhänge konnten nicht übernommen werden: $names',
      one: 'Ein Anhang konnte nicht übernommen werden: $names',
    );
    return '$_temp0';
  }

  @override
  String get shellDraftNotEditableTitle =>
      'Entwurf kann nicht bearbeitet werden';

  @override
  String get shellDraftNotEditableMessage =>
      'Text oder Anhänge dieses Entwurfs liegen nur auf dem Server. Sobald du wieder online bist, lädt MAICENTA ihn beim Bearbeiten vollständig herunter.';

  @override
  String get shellFormattingSimplified =>
      'Bilder aus dem Web und Tabellen kann der Editor nicht übernehmen. Sie wurden vereinfacht oder ausgelassen.';

  @override
  String get shellDraftPreparing =>
      'Entwurf wird vollständig vom Server geladen …';

  @override
  String shellDraftPrepareFailed(String error) {
    return 'Der Entwurf bleibt schreibgeschützt, damit beim Bearbeiten nichts verloren geht.\n\n$error';
  }

  @override
  String get shellUndo => 'Rückgängig';

  @override
  String shellMoveUndone(String subject) {
    return '„$subject“ ist wieder im vorherigen Ordner.';
  }

  @override
  String get shellOfflineSavedAsDraft =>
      'Offline-Modus: Die Nachricht wird als lokaler Entwurf gespeichert.';

  @override
  String get shellSmtpSendFailedTitle => 'SMTP-Versand fehlgeschlagen';

  @override
  String shellSmtpSendFailedMessage(String error) {
    return 'Die Nachricht wurde nicht als gesendet abgelegt.\n\n$error';
  }

  @override
  String get shellEmptyMessage => '(Leere Nachricht)';

  @override
  String get shellSenderMe => 'Ich';

  @override
  String get shellSenderDraft => 'Entwurf';

  @override
  String get shellTimeNow => 'Jetzt';

  @override
  String get shellSentViaSmtp =>
      'Die Nachricht wurde über SMTP gesendet und lokal abgelegt.';

  @override
  String get shellSentLocally =>
      'Die Nachricht wurde lokal unter „Gesendet“ abgelegt.';

  @override
  String get shellDraftSavedQueued =>
      'Der Entwurf wurde lokal gespeichert und für IMAP vorgemerkt.';

  @override
  String get shellDraftSavedLocally => 'Der Entwurf wurde lokal gespeichert.';

  @override
  String get shellDraftSavedImap =>
      'Der Entwurf wurde lokal und im IMAP-Konto gespeichert.';

  @override
  String shellOldImapDraftRemoved(String notice) {
    return '$notice Der alte IMAP-Entwurf wurde entfernt.';
  }

  @override
  String shellImapWarning(String notice, String warning) {
    return '$notice IMAP: $warning';
  }

  @override
  String shellImapRetryLater(String notice, String error) {
    return '$notice Der IMAP-Abgleich wird später erneut versucht: $error';
  }

  @override
  String shellMessageMovedToFolder(String subject, String folder) {
    return '„$subject“ wurde nach „$folder“ verschoben.';
  }

  @override
  String get shellFolderFallback => 'Ordner';

  @override
  String get shellMoveAcrossAccounts =>
      'Nachrichten können derzeit nur innerhalb desselben Kontos verschoben werden.';

  @override
  String shellMessageArchived(String subject) {
    return '„$subject“ wurde archiviert.';
  }

  @override
  String shellMessageTrashed(String subject) {
    return '„$subject“ wurde in den Papierkorb verschoben.';
  }

  @override
  String shellMessageMarkedJunk(String subject) {
    return '„$subject“ wurde als Spam behandelt.';
  }

  @override
  String shellMessageMarkedNotJunk(String subject) {
    return '„$subject“ wurde als „Kein Spam“ behandelt.';
  }

  @override
  String get shellNoMatchingImapFolder =>
      'Für dieses Konto ist kein passender IMAP-Ordner verfügbar.';

  @override
  String get shellNoMessageSelected => 'Keine Nachricht ausgewählt.';

  @override
  String get shellFlagRemoved => 'Markierung entfernt.';

  @override
  String get shellMessageFlagged => 'Nachricht markiert.';

  @override
  String shellMarkedAllRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Nachrichten wurden als gelesen markiert.',
    );
    return '$_temp0';
  }

  @override
  String get shellAccountRemovalInProgress =>
      'Ein Konto wird gerade entfernt. Danach kann erneut synchronisiert werden.';

  @override
  String get shellSyncAlreadyRunning => 'Die Synchronisierung läuft bereits.';

  @override
  String get shellOfflineSyncUnavailable =>
      'Offline-Modus aktiv: Der lokale Datenbestand ist verfügbar.';

  @override
  String get shellSetUpAccountFirst => 'Bitte zuerst ein Konto einrichten.';

  @override
  String get shellSyncRunning => 'Synchronisierung läuft …';

  @override
  String get shellCatalogStalled =>
      'Der Nachrichtenkatalog macht momentan keinen weiteren Fortschritt. Er wird beim nächsten Abgleich erneut versucht.';

  @override
  String shellCatalogContinues(int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other:
          'Der Suchkatalog wird im Hintergrund fortgesetzt: noch $remaining Nachrichten.',
    );
    return '$_temp0';
  }

  @override
  String shellDavSummary(int uploaded, int downloaded, int removed) {
    return 'Kalender und Kontakte: $uploaded gesendet, $downloaded empfangen, $removed entfernt.';
  }

  @override
  String shellCatalogSummary(int catalogued, int delta, int full, int qresync) {
    String _temp0 = intl.Intl.pluralLogic(
      catalogued,
      locale: localeName,
      other:
          '$catalogued Nachrichten sind lokal katalogisiert ($delta Delta-, $full Vollabgleich, $qresync QRESYNC).',
    );
    return '$_temp0';
  }

  @override
  String get shellSyncCompletedTitle => 'Synchronisierung abgeschlossen';

  @override
  String shellSyncCompletedWarnings(String warnings) {
    return 'Deine Konten wurden abgeglichen. Dabei ist Folgendes aufgefallen:\n\n$warnings';
  }

  @override
  String get shellSyncFailedTitle => 'Synchronisierung fehlgeschlagen';

  @override
  String shellSyncFailedMessage(String error) {
    return 'Der lokale Datenbestand bleibt verfügbar.\n\n$error';
  }

  @override
  String get shellOfflineEnabled => 'Offline-Modus aktiviert.';

  @override
  String get shellOnlinePrepared => 'Online-Modus vorbereitet.';

  @override
  String shellSortNotice(String label) {
    return 'Sortierung: $label';
  }

  @override
  String get shellSortRelevance => 'Relevanz (beste Treffer zuerst)';

  @override
  String get shellSortReceived => 'Empfangsreihenfolge';

  @override
  String get shellSortSender => 'Absender';

  @override
  String get shellSortSubject => 'Betreff';

  @override
  String get shellSortSize => 'Größe (größte zuerst)';

  @override
  String get messageSortMenu => 'Sortierung ändern';

  @override
  String get messageSizeUnknown =>
      'Größe noch unbekannt – sie wird beim nächsten Abgleich ermittelt';

  @override
  String messageSizeTooltip(String size) {
    return 'Größe auf dem Server: $size';
  }

  @override
  String get largestMessagesMenu => 'Größte E-Mails anzeigen';

  @override
  String largestMessagesTitle(String account) {
    return 'Größte E-Mails · $account';
  }

  @override
  String shellReadingZoom(int percent) {
    return 'Lesezoom: $percent %';
  }

  @override
  String get shellNewFolderTitle => 'Neuer Ordner';

  @override
  String get shellFolderNameLabel => 'Ordnername';

  @override
  String get shellVirtualFavoritesNoRename =>
      'Virtuelle Favoriten können nicht umbenannt werden.';

  @override
  String get shellOnlyOwnFoldersRename =>
      'Nur selbst erstellte lokale Ordner können umbenannt werden.';

  @override
  String get shellRenameFolderTitle => 'Ordner umbenennen';

  @override
  String get shellNewNameLabel => 'Neuer Name';

  @override
  String get shellOnlyOwnFoldersDelete =>
      'Nur selbst erstellte lokale Ordner können gelöscht werden.';

  @override
  String get shellLocalFolderDeleted =>
      'Der lokale Ordner wurde gelöscht; enthaltene Nachrichten liegen im Posteingang.';

  @override
  String get shellEventSaved => 'Der Termin wurde gespeichert.';

  @override
  String get shellEventDeleted => 'Der Termin wurde gelöscht.';

  @override
  String get workspaceTaskCreated => 'Die Aufgabe wurde angelegt.';

  @override
  String get workspaceTaskDeleted => 'Die Aufgabe wurde gelöscht.';

  @override
  String get workspaceDeleteTaskTitle => 'Aufgabe löschen?';

  @override
  String workspaceDeletedPermanently(String name) {
    return '„$name“ wird endgültig entfernt.';
  }

  @override
  String get workspaceContactSaved => 'Der Kontakt wurde gespeichert.';

  @override
  String get workspaceContactDeleted => 'Der Kontakt wurde gelöscht.';

  @override
  String get workspaceDeleteContactTitle => 'Kontakt löschen?';

  @override
  String get workspaceCancel => 'Abbrechen';

  @override
  String get workspaceDelete => 'Löschen';

  @override
  String get workspaceClose => 'Schließen';

  @override
  String get workspaceSave => 'Speichern';

  @override
  String workspaceReminderAllDay(String date) {
    return 'Ganztägig am $date';
  }

  @override
  String workspaceReminderStarts(String dateTime) {
    return 'Beginn: $dateTime';
  }

  @override
  String get workspaceReminderNoDueDate => 'Aufgabe ohne Fälligkeitsdatum';

  @override
  String workspaceReminderDue(String date) {
    return 'Fällig am $date';
  }

  @override
  String get workspaceUpdatesOffline =>
      'Im Offline-Modus wird nicht nach Updates gesucht.';

  @override
  String get workspaceUpToDate => 'MAICENTA ist auf dem neuesten Stand.';

  @override
  String get workspaceUpdateCheckFailedTitle => 'Update-Suche fehlgeschlagen';

  @override
  String workspaceUpdateCheckFailedMessage(String error) {
    return 'Die Release-Liste konnte nicht abgerufen werden.\n\n$error';
  }

  @override
  String get workspaceChangeNotSavedTitle => 'Änderung nicht gespeichert';

  @override
  String workspaceChangeNotSavedMessage(String error) {
    return 'Die lokale Datenbank konnte die Änderung nicht übernehmen.\n\n$error';
  }

  @override
  String workspaceAttachmentSaved(String fileName) {
    return '„$fileName“ wurde gespeichert.';
  }

  @override
  String get workspaceAttachmentNotSaved =>
      'Anhang konnte nicht gespeichert werden';

  @override
  String get workspaceModuleCalendar => 'Kalender';

  @override
  String get workspaceModuleTasks => 'Aufgaben';

  @override
  String get workspaceModuleContacts => 'Kontakte';

  @override
  String get workspaceNotificationsTitle => 'Benachrichtigungen';

  @override
  String get workspaceNotificationsMessage =>
      'Keine neuen Benachrichtigungen. Der lokale Workspace ist bereit.';

  @override
  String get workspaceSettingsTitle => 'Einstellungen';

  @override
  String get workspaceSettingsMessage =>
      'Datenschutz: Externe Mail-Inhalte werden blockiert. Der Offline-Modus kann im Reiter „Senden/Empfangen“ geändert werden.';

  @override
  String get workspaceAppModulesTitle => 'MAICENTA-Module';

  @override
  String get workspaceAppModulesMessage =>
      'E-Mail, Kalender, Aufgaben und Kontakte sind unten im klassischen Navigationsbereich verfügbar.';

  @override
  String get workspaceSyncStatusTitle => 'Synchronisierungsstatus';

  @override
  String get workspaceSyncNoPending => 'Keine ausstehenden Serveränderungen.';

  @override
  String workspaceSyncPending(int count) {
    return '$count Serveränderungen warten auf den nächsten IMAP-Abgleich.';
  }

  @override
  String get workspaceSyncRunning => 'Der Abgleich mit den Konten läuft.';

  @override
  String workspaceSyncCatalogRemaining(int count) {
    return '$count Nachrichtenmetadaten werden noch katalogisiert.';
  }

  @override
  String workspaceSyncLastPass(int delta, int full) {
    return 'Letzter Abgleich: $delta Ordner per Delta, $full als Vollabgleich.';
  }

  @override
  String workspaceSyncQresync(int count) {
    return '$count Ordner nutzten QRESYNC für Löschungsänderungen.';
  }

  @override
  String get workspaceMyCalendars => 'MEINE KALENDER';

  @override
  String get workspacePersonalCalendar => 'Persönlicher Kalender';

  @override
  String get workspaceConnectCalendarAccount => 'Kalenderkonto verbinden';

  @override
  String get workspaceTaskLists => 'AUFGABENLISTEN';

  @override
  String get workspaceAddressBooks => 'ADRESSBÜCHER';

  @override
  String get workspaceMyContacts => 'Meine Kontakte';

  @override
  String workspaceCalendarSummary(int events, int today) {
    return '$events Termine · $today heute';
  }

  @override
  String workspaceTasksSummary(int open) {
    return '$open offene Aufgaben';
  }

  @override
  String workspaceTasksSummaryOverdue(int open, int overdue) {
    return '$open offene Aufgaben · $overdue überfällig';
  }

  @override
  String workspaceContactsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kontakte',
      one: '1 Kontakt',
    );
    return '$_temp0';
  }

  @override
  String get workspaceMoreAppsTitle => 'Weitere Apps';

  @override
  String get workspaceMoreAppsMessage =>
      'Notizen, Vault, Assistant und Erweiterungen folgen in späteren Roadmap-Phasen.';

  @override
  String get accountsRemoveTitle => 'Konto entfernen?';

  @override
  String accountsRemoveMailMessage(String name) {
    return '„$name“ und alle lokal zwischengespeicherten Nachrichten dieses Kontos werden entfernt. Auf dem Mailserver bleiben die Nachrichten unverändert.';
  }

  @override
  String get accountsRemoveConfirm => 'Konto entfernen';

  @override
  String get accountsNotSavedTitle => 'Konto nicht gespeichert';

  @override
  String accountsNotSavedMailMessage(String error) {
    return 'Konfiguration oder verschlüsselter Profilspeicher ist fehlgeschlagen.\n\n$error';
  }

  @override
  String get accountsSavedSyncStarts =>
      'Konto gespeichert. Die erste Synchronisierung startet.';

  @override
  String accountsNotSavedDavMessage(String error) {
    return 'Der Server konnte nicht erreicht werden oder das verschlüsselte Profil hat die Änderung nicht übernommen.\n\n$error';
  }

  @override
  String get accountsDavSaved =>
      'Konto gespeichert. Kalender und Kontakte werden abgeglichen.';

  @override
  String accountsRemoveDavMessage(String name) {
    return '„$name“ wird mit allen lokal gespeicherten Kalendern, Aufgabenlisten und Adressbüchern dieses Kontos entfernt. Auf dem Server bleibt alles unverändert.';
  }

  @override
  String get accountsRemoved => 'Das Konto wurde entfernt.';

  @override
  String get accountsAliasesNotSavedTitle =>
      'Absenderadressen nicht gespeichert';

  @override
  String accountsAliasesNotSavedMessage(String error) {
    return 'Das verschlüsselte Profil konnte nicht aktualisiert werden.\n\n$error';
  }

  @override
  String accountsNoAliasesLeft(String name) {
    return 'Keine Aliase mehr für $name.';
  }

  @override
  String get accountsAliasesSaved =>
      'Absenderadressen gespeichert. Wähle sie beim Schreiben im Feld „Von“.';

  @override
  String get accountsNotRemovedTitle => 'Konto nicht entfernt';

  @override
  String accountsNotRemovedMessage(String name, String error) {
    return 'Das verschlüsselte Profil hat die Änderung nicht übernommen. „$name“ bleibt eingerichtet.\n\n$error';
  }

  @override
  String accountsRemovedFromProfile(String name) {
    return '„$name“ und seine Zugangsdaten wurden aus dem Profil entfernt.';
  }

  @override
  String get accountsMailSection => 'E-MAIL-KONTEN';

  @override
  String get accountsNoMailAccount =>
      'Noch kein echtes Mailkonto eingerichtet. Füge ein IMAP-/SMTP-Konto hinzu, um Nachrichten zu synchronisieren.';

  @override
  String accountsAliasCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Aliase',
      one: '1 Alias',
    );
    return '$_temp0';
  }

  @override
  String get accountsNotSyncedYet => 'Noch nicht synchronisiert';

  @override
  String accountsLastSynced(String dateTime) {
    return 'Zuletzt synchronisiert: $dateTime';
  }

  @override
  String accountsDavLastSynced(String dateTime) {
    return 'Zuletzt: $dateTime';
  }

  @override
  String get accountsEdit => 'Bearbeiten';

  @override
  String get accountsSenderAddresses => 'Absenderadressen';

  @override
  String get accountsRemove => 'Entfernen';

  @override
  String get accountsDavSection =>
      'KALENDER- UND KONTAKTKONTEN (CALDAV/CARDDAV)';

  @override
  String get accountsNoDavAccount =>
      'Noch kein Kalender- oder Kontaktkonto verbunden. Ein CalDAV/CardDAV-Konto gleicht Kalender, Aufgabenlisten und Adressbücher in beide Richtungen ab.';

  @override
  String get accountsConnectDav => 'Kalender/Kontakte verbinden';

  @override
  String get accountsAddMail => 'E-Mail-Konto hinzufügen';

  @override
  String get profileTransferTitle => 'Profil sichern oder wiederherstellen';

  @override
  String get profileTransferMessage =>
      'Eine vollständige Profilsicherung enthält Konten, Nachrichten, Anhänge, Kalender, Aufgaben, Kontakte und Zugangsdaten. Sie ist immer mit einem eigenen Exportpasswort verschlüsselt.';

  @override
  String get profileImport => 'Importieren';

  @override
  String get profileCreateBackup => 'Sicherung erstellen';

  @override
  String get profileFileType => 'MAICENTA-Profil';

  @override
  String get profileBackupCreatedTitle => 'Profilsicherung erstellt';

  @override
  String profileBackupCreatedMessage(String path) {
    return 'Das vollständige verschlüsselte Profil wurde gespeichert unter:\n\n$path\n\nBewahre das Exportpasswort getrennt auf. Ohne dieses Passwort kann die Sicherung nicht wiederhergestellt werden.';
  }

  @override
  String get profileExportFailed => 'Export fehlgeschlagen';

  @override
  String get profileReplaceTitle => 'Aktuelles Profil ersetzen?';

  @override
  String get profileReplaceMessage =>
      'Die ausgewählte Sicherung ersetzt das aktuell geöffnete lokale Profil. Während des Imports bleibt eine Rückrollkopie erhalten.';

  @override
  String get profileRestore => 'Profil wiederherstellen';

  @override
  String get profileRestoredTitle => 'Profil wiederhergestellt';

  @override
  String get profileRestoredMessage =>
      'Konten, lokale Daten und enthaltene Zugangsdaten wurden aus der verschlüsselten Sicherung übernommen.';

  @override
  String get profileImportFailed => 'Import fehlgeschlagen';

  @override
  String get profileSetExportPassword => 'Exportpasswort festlegen';

  @override
  String get profileExportPassword => 'Exportpasswort';

  @override
  String get profilePassword => 'Passwort';

  @override
  String get profilePasswordHelper =>
      'Mindestens 12 Zeichen; nicht wiederherstellbar';

  @override
  String get profileRepeatPassword => 'Passwort wiederholen';

  @override
  String get profilePasswordTooShort => 'Mindestens 12 Zeichen erforderlich';

  @override
  String get profilePasswordsDoNotMatch =>
      'Die Passwörter stimmen nicht überein';

  @override
  String get profileEncrypt => 'Verschlüsseln';

  @override
  String get profileUnlock => 'Entsperren';

  @override
  String get profileLocalTitle => 'Lokales Profil';

  @override
  String get profileNoMailAccount =>
      'Noch kein Mailkonto eingerichtet.\n\nUnter Datei → Kontoeinstellungen fügst du ein Konto hinzu.';

  @override
  String get optionsTitle => 'Optionen';

  @override
  String get optionsDarkMode => 'Dunkler Modus';

  @override
  String get optionsDarkModeSubtitle =>
      'Darstellung für dieses Profil verwenden';

  @override
  String get optionsOfflineMode => 'Offline-Modus';

  @override
  String get optionsOfflineModeSubtitle =>
      'Keine Netzwerkverbindungen aufbauen';

  @override
  String get optionsShowFolderPane => 'Ordnerbereich anzeigen';

  @override
  String get optionsShowReadingPane => 'Lesebereich anzeigen';

  @override
  String get optionsHtmlFilter => 'HTML-Sicherheitsfilter';

  @override
  String get optionsAlwaysOn => 'Immer aktiv';

  @override
  String get optionsAutomaticUpdates => 'Automatisch nach Updates suchen';

  @override
  String get optionsAutomaticUpdatesSubtitle =>
      'Einmal täglich die Releases auf GitHub prüfen';

  @override
  String get optionsAutomaticUpdatesUnsupported =>
      'Nur in mit dem Installer eingerichteten Versionen verfügbar';

  @override
  String get optionsCheckForUpdates => 'Nach Updates suchen';

  @override
  String get optionsAbout => 'Über MAICENTA';

  @override
  String get optionsAboutSubtitle =>
      'Version, Plattform, Lizenzen und Fehlermeldung';

  @override
  String get optionsDone => 'Fertig';

  @override
  String composePersonalSender(String address) {
    return 'Persönliches Konto <$address>';
  }

  @override
  String get composeEditorPlaceholder => 'Nachricht verfassen …';

  @override
  String get composeDropFilesHere => 'Dateien hier ablegen';

  @override
  String get composeDropFilesHint =>
      'Die Dateien werden als Anhänge hinzugefügt.';

  @override
  String get composeSend => 'Senden';

  @override
  String get composeFrom => 'Von';

  @override
  String get composeTo => 'An';

  @override
  String get composeToHint => 'Name oder E-Mail-Adresse eingeben';

  @override
  String get composeCcHint => 'Kopieempfänger hinzufügen';

  @override
  String get composeBccHint => 'Blindkopieempfänger hinzufügen';

  @override
  String get composeSuggestionRemove => 'Aus den Vorschlägen entfernen';

  @override
  String get composeSuggestionContact => 'Aus deinen Kontakten';

  @override
  String get composeSuggestionRecent =>
      'Du hast schon an diese Adresse geschrieben';

  @override
  String get composeSuggestionsLabel => 'Vorschläge für Empfänger';

  @override
  String get composeSubject => 'Betreff';

  @override
  String get composeSubjectHint => 'Betreff hinzufügen';

  @override
  String get composeGroupDraft => 'Entwurf';

  @override
  String get composeSave => 'Speichern';

  @override
  String get composeClose => 'Schließen';

  @override
  String get composeGroupShowFields => 'Felder anzeigen';

  @override
  String get composeGroupFollowUp => 'Nachverfolgung';

  @override
  String get composeGroupInclude => 'Einschließen';

  @override
  String get composeAttachFile => 'Datei anfügen';

  @override
  String get composeSignature => 'Signatur';

  @override
  String get composeGroupTextAndLinks => 'Text und Links';

  @override
  String get composeGroupFontAndParagraph => 'Schriftart und Absatz';

  @override
  String get composeGroupTags => 'Kategorien';

  @override
  String get composeGroupText => 'Text';

  @override
  String get composeHighPriority => 'Hohe Priorität';

  @override
  String get composeImportance => 'Wichtigkeit';

  @override
  String get composeMarkedImportant =>
      'Die Nachricht ist als wichtig markiert.';

  @override
  String get composeSignatureClosing => 'Viele Grüße';

  @override
  String get composeAttachConfirm => 'Anfügen';

  @override
  String composeFilePickerFailed(String error) {
    return 'Dateiauswahl fehlgeschlagen: $error';
  }

  @override
  String get composeFoldersNotAttachable =>
      'Ordner können nicht als Anhang abgelegt werden.';

  @override
  String get composeTooManyAttachments =>
      'Es können höchstens 10 Dateien angefügt werden.';

  @override
  String composeFileUnreadable(String name, String error) {
    return '„$name“ konnte nicht gelesen werden: $error';
  }

  @override
  String get composeAttachmentsTooLarge =>
      'Die Anhänge dürfen zusammen höchstens 18 MiB groß sein.';

  @override
  String get composeRecipientRequired =>
      'Bitte mindestens einen Empfänger angeben.';

  @override
  String get composeSubjectRequired => 'Bitte einen Betreff angeben.';

  @override
  String get composeNoSubject => '(Kein Betreff)';

  @override
  String get composeSaveDraftQuestion => 'Entwurf speichern?';

  @override
  String get composeSaveDraftPrompt =>
      'Möchtest du diese Nachricht als Entwurf behalten oder verwerfen?';

  @override
  String get composeDiscard => 'Verwerfen';

  @override
  String get composeSaveDraft => 'Entwurf speichern';

  @override
  String get composeWindowTitle => 'Neue Nachricht · HTML';

  @override
  String get composeCloseWindow => 'Fenster schließen';

  @override
  String get composeTabFile => 'Datei';

  @override
  String get composeTabMessage => 'Nachricht';

  @override
  String get composeTabFormatText => 'Text formatieren';

  @override
  String get composeTabInsert => 'Einfügen';

  @override
  String get composeTabOptions => 'Optionen';

  @override
  String get composeRemoveAttachment => 'Anhang entfernen';

  @override
  String composeOpenAttachment(String fileName) {
    return '„$fileName“ öffnen';
  }

  @override
  String composeAttachmentNoViewer(String fileName) {
    return 'Für „$fileName“ ist keine App zum Öffnen eingerichtet.';
  }

  @override
  String composeAttachmentBlocked(String fileName) {
    return '„$fileName“ kann beim Öffnen Programme ausführen und wird deshalb nicht aus der Mail heraus geöffnet.';
  }

  @override
  String get composeHtmlMail => 'HTML-E-Mail';

  @override
  String composeWordCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Wörter',
    );
    return '$_temp0';
  }

  @override
  String get composeDraftLocal => 'Entwurf lokal';

  @override
  String get composeNoExternalContent => 'Keine externen Inhalte';

  @override
  String get composeUnsupportedContent => '[Nicht unterstützter Inhalt]';

  @override
  String get composeImageNotSent => 'Bild aus dem Web';

  @override
  String get composeImageNotSentHint =>
      'Bilder aus dem Web werden nicht mitgesendet. Kopiere das Bild selbst, um es einzufügen.';

  @override
  String get composeInsertImage => 'Bild';

  @override
  String get composeInsertImageConfirm => 'Einfügen';

  @override
  String get composeImageFiles => 'Bilder';

  @override
  String get composeImageUnsupported =>
      'Nur PNG-, JPEG- und GIF-Bilder können in den Text eingefügt werden.';

  @override
  String get composeImageTooLarge =>
      'Das Bild ist größer als 10 MiB und wurde nicht eingefügt.';

  @override
  String get composeTooManyImages =>
      'Eine Nachricht kann höchstens 20 Bilder im Text enthalten.';

  @override
  String get composeImagesTooLarge =>
      'Anhänge und Bilder dürfen zusammen höchstens 18 MiB groß sein.';

  @override
  String get messageWindowNoDisplayableExternalImages =>
      'Die Serverkopie enthält keine darstellbaren externen Bilder.';

  @override
  String get messageWindowNoSubject => '(Kein Betreff)';

  @override
  String messageWindowTitle(String subject) {
    return '$subject – Nachricht';
  }

  @override
  String get messageWindowClose => 'Schließen';

  @override
  String get messageWindowTabFile => 'Datei';

  @override
  String get messageWindowTabMessage => 'Nachricht';

  @override
  String get messageWindowTabView => 'Ansicht';

  @override
  String get messageWindowGroupWindow => 'Fenster';

  @override
  String get messageWindowGroupAttachments => 'Anlagen';

  @override
  String get messageWindowSaveAll => 'Alle speichern';

  @override
  String get messageWindowGroupZoom => 'Zoom';

  @override
  String get messageWindowZoomOut => 'Kleiner';

  @override
  String messageWindowZoomPercent(int percent) {
    return '$percent %';
  }

  @override
  String get messageWindowZoomIn => 'Größer';

  @override
  String get messageWindowGroupHeaders => 'Kopfzeilen';

  @override
  String get messageWindowLessDetails => 'Weniger';

  @override
  String get messageWindowMoreDetails => 'Details';

  @override
  String get messageWindowGroupDraft => 'Entwurf';

  @override
  String get messageWindowEditDraft => 'Bearbeiten';

  @override
  String get messageWindowGroupRespond => 'Antworten';

  @override
  String get messageWindowReply => 'Antworten';

  @override
  String get messageWindowReplyAll => 'Allen antworten';

  @override
  String get messageWindowForward => 'Weiterleiten';

  @override
  String get messageWindowGroupTags => 'Markierungen';

  @override
  String get messageWindowMarkRead => 'Gelesen';

  @override
  String get messageWindowMarkUnread => 'Ungelesen';

  @override
  String get messageWindowFlagged => 'Markiert';

  @override
  String get messageWindowFlag => 'Markieren';

  @override
  String get messageWindowGroupMove => 'Verschieben';

  @override
  String get messageWindowArchive => 'Archivieren';

  @override
  String get messageWindowMoveToFolder => 'In Ordner verschieben';

  @override
  String get messageWindowMove => 'Verschieben';

  @override
  String get messageWindowDelete => 'Löschen';

  @override
  String get messageWindowTo => 'An';

  @override
  String messageWindowAddressLine(String label, String value) {
    return '$label: $value';
  }

  @override
  String get messageWindowNotSpecified => 'Nicht angegeben';

  @override
  String get messageWindowImapDraftSynchronized =>
      'IMAP-Entwurf · Synchronisiert';

  @override
  String get messageWindowLocalDraftPending =>
      'Lokaler Entwurf · Synchronisierung ausstehend';

  @override
  String get messageWindowSafeViewImagesLoaded =>
      'Sichere Standard-HTML-Ansicht · Externe Bilder geladen · Skripte blockiert';

  @override
  String get messageWindowSafeViewImagesBlocked =>
      'Sichere Standard-HTML-Ansicht · Externe Bilder und Skripte blockiert';

  @override
  String get messageWindowSafeViewContentBlocked =>
      'Sichere Standard-HTML-Ansicht · Externe Inhalte blockiert';

  @override
  String get messageWindowLoadImages => 'Bilder laden';

  @override
  String get messageWindowReloadContent => 'Inhalt erneut laden';

  @override
  String get messageWindowOnlyExternalImages =>
      'Diese Nachricht enthält keinen lokal darstellbaren Text. Sie besteht möglicherweise nur aus externen Bildern.';

  @override
  String get messageWindowNoLocalText =>
      'Für diese Nachricht ist kein darstellbarer Text lokal gespeichert. Der Inhalt kann erneut vom Mailserver geladen werden.';

  @override
  String get messageWindowStatusUnread => 'Ungelesen';

  @override
  String get messageWindowStatusRead => 'Gelesen';

  @override
  String aliasesInvalidAddress(String address) {
    return '„$address“ ist keine gültige E-Mail-Adresse.';
  }

  @override
  String aliasesAlreadyPrimary(String address) {
    return '„$address“ ist bereits die Hauptadresse dieses Kontos.';
  }

  @override
  String aliasesDuplicate(String address) {
    return '„$address“ ist doppelt eingetragen.';
  }

  @override
  String aliasesTitle(String accountName) {
    return 'Absenderadressen · $accountName';
  }

  @override
  String get aliasesIntro =>
      'Trage Aliase ein, die dein Anbieter für dieses Postfach freigegeben hat, zum Beispiel bei Strato, IONOS oder mailbox.org. Beim Schreiben wählst du sie im Feld „Von“. Ob eine Adresse wirklich senden darf, entscheidet der Mailserver.';

  @override
  String aliasesPrimaryAddress(String accountName) {
    return 'Hauptadresse · $accountName';
  }

  @override
  String get aliasesAddressLabel => 'Alias-Adresse';

  @override
  String get aliasesAddressHint => 'kontakt@beispiel.de';

  @override
  String get aliasesDisplayNameLabel => 'Anzeigename (optional)';

  @override
  String get aliasesRemove => 'Entfernen';

  @override
  String get aliasesAddAddress => 'Adresse hinzufügen';

  @override
  String get aliasesCancel => 'Abbrechen';

  @override
  String get aliasesSave => 'Speichern';

  @override
  String get datesMonday => 'Montag';

  @override
  String get datesTuesday => 'Dienstag';

  @override
  String get datesWednesday => 'Mittwoch';

  @override
  String get datesThursday => 'Donnerstag';

  @override
  String get datesFriday => 'Freitag';

  @override
  String get datesSaturday => 'Samstag';

  @override
  String get datesSunday => 'Sonntag';

  @override
  String get datesMondayShort => 'Mo';

  @override
  String get datesTuesdayShort => 'Di';

  @override
  String get datesWednesdayShort => 'Mi';

  @override
  String get datesThursdayShort => 'Do';

  @override
  String get datesFridayShort => 'Fr';

  @override
  String get datesSaturdayShort => 'Sa';

  @override
  String get datesSundayShort => 'So';

  @override
  String get datesJanuary => 'Januar';

  @override
  String get datesFebruary => 'Februar';

  @override
  String get datesMarch => 'März';

  @override
  String get datesApril => 'April';

  @override
  String get datesMay => 'Mai';

  @override
  String get datesJune => 'Juni';

  @override
  String get datesJuly => 'Juli';

  @override
  String get datesAugust => 'August';

  @override
  String get datesSeptember => 'September';

  @override
  String get datesOctober => 'Oktober';

  @override
  String get datesNovember => 'November';

  @override
  String get datesDecember => 'Dezember';

  @override
  String datesShortDate(String day, String month, String year) {
    return '$day.$month.$year';
  }

  @override
  String datesDateTime(String date, String time) {
    return '$date $time';
  }

  @override
  String datesLongDate(String weekday, String day, String month, String year) {
    return '$weekday, $day. $month $year';
  }

  @override
  String datesMediumDate(String day, String month, String year) {
    return '$day. $month $year';
  }

  @override
  String datesMonthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String get datesToday => 'Heute';

  @override
  String get datesTomorrow => 'Morgen';

  @override
  String get datesYesterday => 'Gestern';

  @override
  String get datesDateHint => 'TT.MM.JJJJ';

  @override
  String get datesPickDate => 'Datum wählen';

  @override
  String get datesDateRequired => 'Bitte ein Datum eingeben.';

  @override
  String get datesDateFormatError => 'Format: TT.MM.JJJJ';

  @override
  String get datesTimeHint => 'HH:MM';

  @override
  String get datesPickTime => 'Uhrzeit wählen';

  @override
  String get datesTimeRequired => 'Bitte eine Uhrzeit eingeben.';

  @override
  String get datesTimeFormatError => 'Format: HH:MM';

  @override
  String get calendarViewDay => 'Tag';

  @override
  String get calendarViewWorkWeek => 'Arbeitswoche';

  @override
  String get calendarViewWeek => 'Woche';

  @override
  String get calendarViewMonth => 'Monat';

  @override
  String calendarRangeSameMonth(
    String startDay,
    String endDay,
    String month,
    String year,
  ) {
    return '$startDay. – $endDay. $month $year';
  }

  @override
  String calendarRangeSameYear(
    String startDay,
    String startMonth,
    String endDay,
    String endMonth,
    String year,
  ) {
    return '$startDay. $startMonth – $endDay. $endMonth $year';
  }

  @override
  String calendarRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get calendarPreviousMonth => 'Vorheriger Monat';

  @override
  String get calendarNextMonth => 'Nächster Monat';

  @override
  String get calendarPrevious => 'Zurück';

  @override
  String get calendarNext => 'Weiter';

  @override
  String calendarDayHeader(String weekday, String day) {
    return '$weekday, $day.';
  }

  @override
  String get calendarAllDayRow => 'ganztägig';

  @override
  String calendarMoreEvents(int count) {
    return '+$count weitere';
  }

  @override
  String get eventEditTitle => 'Termin bearbeiten';

  @override
  String get eventNewTitle => 'Neuer Termin';

  @override
  String get eventDeleteOccurrence => 'Nur diesen Termin';

  @override
  String get eventDeleteSeries => 'Ganze Serie';

  @override
  String get eventDelete => 'Löschen';

  @override
  String get eventCancel => 'Abbrechen';

  @override
  String get eventSave => 'Speichern';

  @override
  String get eventDeleteSeriesTitle => 'Gesamte Serie löschen?';

  @override
  String get eventDeleteTitle => 'Termin löschen?';

  @override
  String eventDeleteSeriesMessage(String title) {
    return '„$title“ wird mit allen Wiederholungen entfernt.';
  }

  @override
  String eventDeleteMessage(String title) {
    return '„$title“ wird endgültig entfernt.';
  }

  @override
  String get eventDeleteOccurrenceTitle => 'Nur diesen Termin löschen?';

  @override
  String eventDeleteOccurrenceMessage(String date) {
    return 'Der Termin am $date wird aus der Serie entfernt; alle anderen Wiederholungen bleiben.';
  }

  @override
  String get eventEndBeforeStart => 'Das Ende muss nach dem Beginn liegen.';

  @override
  String get eventWeekdayRequired => 'Bitte mindestens einen Wochentag wählen.';

  @override
  String get eventSeriesEndRequired => 'Bitte ein Enddatum der Serie eingeben.';

  @override
  String get eventSubject => 'Betreff';

  @override
  String get eventSubjectRequired => 'Bitte einen Betreff eingeben.';

  @override
  String get eventLocation => 'Ort';

  @override
  String get eventCalendar => 'Kalender';

  @override
  String get eventPersonalCalendar => 'Persönlicher Kalender';

  @override
  String get eventAllDay => 'Ganztägiges Ereignis';

  @override
  String get eventStart => 'Beginn';

  @override
  String get eventTime => 'Uhrzeit';

  @override
  String get eventEnd => 'Ende';

  @override
  String get eventReminder => 'Erinnerung';

  @override
  String get eventDescription => 'Beschreibung';

  @override
  String get eventJoinMeeting => 'Teilnehmen';

  @override
  String eventJoinMeetingTooltip(String service) {
    return '$service-Besprechung beitreten';
  }

  @override
  String get eventJoinMeetingFailed =>
      'Der Besprechungslink konnte nicht geöffnet werden.';

  @override
  String get eventRepeat => 'Wiederholung';

  @override
  String get eventRepeatEvery => 'Alle';

  @override
  String eventRepeatUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tage',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wochen',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Monate',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Jahre',
    );
    return '$_temp0';
  }

  @override
  String get eventNumberRequired => 'Zahl ab 1';

  @override
  String get eventRepeatEnd => 'Ende';

  @override
  String get eventRepeatEndNever => 'Nie';

  @override
  String get eventRepeatEndOnDate => 'Am Datum';

  @override
  String get eventRepeatEndAfterCount => 'Nach Anzahl';

  @override
  String get eventRepeatUntil => 'Bis';

  @override
  String get eventRepeatCount => 'Termine';

  @override
  String get recurrenceNone => 'Keine Wiederholung';

  @override
  String get recurrenceDaily => 'Täglich';

  @override
  String get recurrenceWeekly => 'Wöchentlich';

  @override
  String get recurrenceMonthly => 'Monatlich';

  @override
  String get recurrenceYearly => 'Jährlich';

  @override
  String recurrenceEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Tage',
      one: 'Täglich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Wochen',
      one: 'Wöchentlich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Monate',
      one: 'Monatlich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Jahre',
      one: 'Jährlich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceOnWeekdays(String rule, String weekdays) {
    return '$rule am $weekdays';
  }

  @override
  String recurrenceUntil(String rule, String date) {
    return '$rule bis $date';
  }

  @override
  String recurrenceCount(String rule, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$rule, $count Termine',
    );
    return '$_temp0';
  }

  @override
  String reminderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Erinnerungen',
      one: '1 Erinnerung',
    );
    return '$_temp0';
  }

  @override
  String get reminderSnoozeTooltip => 'Erneut erinnern';

  @override
  String reminderSnoozeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Minuten erneut erinnern',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Stunden erneut erinnern',
      one: 'In 1 Stunde erneut erinnern',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Tagen erneut erinnern',
      one: 'In 1 Tag erneut erinnern',
    );
    return '$_temp0';
  }

  @override
  String get reminderDueNow => 'Fällig jetzt';

  @override
  String reminderDueMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fällig seit $count Minuten',
    );
    return '$_temp0';
  }

  @override
  String reminderDueHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fällig seit $count Stunden',
    );
    return '$_temp0';
  }

  @override
  String reminderDueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fällig seit $count Tagen',
      one: 'Fällig seit 1 Tag',
    );
    return '$_temp0';
  }

  @override
  String get reminderLater => 'Später';

  @override
  String get reminderDismiss => 'Schließen';

  @override
  String get reminderHideAll => 'Ausblenden';

  @override
  String get reminderDismissAll => 'Alle schließen';

  @override
  String get notificationOpen => 'Öffnen';

  @override
  String get itemsPriorityLow => 'Niedrig';

  @override
  String get itemsPriorityNormal => 'Normal';

  @override
  String get itemsPriorityHigh => 'Hoch';

  @override
  String get itemsStatusNotStarted => 'Nicht begonnen';

  @override
  String get itemsStatusInProgress => 'In Bearbeitung';

  @override
  String get itemsStatusWaiting => 'Wartet auf jemand anderen';

  @override
  String get itemsStatusDeferred => 'Zurückgestellt';

  @override
  String get itemsStatusCompleted => 'Erledigt';

  @override
  String get itemsContactWork => 'Geschäftlich';

  @override
  String get itemsContactHome => 'Privat';

  @override
  String get itemsContactMobile => 'Mobil';

  @override
  String get itemsContactFax => 'Fax';

  @override
  String get itemsContactOther => 'Sonstige';

  @override
  String get itemsCollectionCalendar => 'Kalender';

  @override
  String get itemsCollectionTaskList => 'Aufgabenliste';

  @override
  String get itemsCollectionAddressBook => 'Adressbuch';

  @override
  String get itemsReminderNone => 'Keine';

  @override
  String get itemsReminderAtStart => 'Zum Beginn';

  @override
  String itemsReminderMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Minuten vorher',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stunden vorher',
      one: '1 Stunde vorher',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage vorher',
      one: '1 Tag vorher',
    );
    return '$_temp0';
  }

  @override
  String get itemsAllDay => 'Ganztägig';

  @override
  String get itemsDueNoDate => 'Ohne Datum';

  @override
  String get tasksFilterAll => 'Alle Aufgaben';

  @override
  String get tasksFilterToday => 'Heute';

  @override
  String get tasksFilterOverdue => 'Überfällig';

  @override
  String get tasksFilterUpcoming => 'Nächste 7 Tage';

  @override
  String get tasksFilterCompleted => 'Erledigt';

  @override
  String get tasksGroupOverdue => 'Überfällig';

  @override
  String get tasksGroupToday => 'Heute';

  @override
  String get tasksGroupTomorrow => 'Morgen';

  @override
  String get tasksGroupThisWeek => 'Diese Woche';

  @override
  String get tasksGroupLater => 'Später';

  @override
  String get tasksGroupUndated => 'Ohne Fälligkeitsdatum';

  @override
  String get tasksGroupCompleted => 'Erledigt';

  @override
  String tasksGroupHeading(String group, int count) {
    return '$group ($count)';
  }

  @override
  String tasksOpenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offene Aufgaben',
      one: '1 offene Aufgabe',
    );
    return '$_temp0';
  }

  @override
  String get tasksQuickAddHint => 'Neue Aufgabe eingeben und Eingabe drücken';

  @override
  String get tasksQuickAddTooltip => 'Aufgabe anlegen';

  @override
  String get tasksTopics => 'THEMEN';

  @override
  String get tasksTopicsEmpty =>
      'Noch keine Themen. Gib einer Aufgabe beim Bearbeiten ein Thema, etwa Haus oder Steuer.';

  @override
  String get tasksTopicNone => 'Ohne Thema';

  @override
  String get tasksTopicShowAll => 'Alle Themen anzeigen';

  @override
  String tasksTopicTooltip(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offene Aufgaben',
      one: '1 offene Aufgabe',
    );
    return '$name: $_temp0';
  }

  @override
  String tasksTopicFilterBy(String name) {
    return 'Aufgaben zu „$name“ anzeigen';
  }

  @override
  String get tasksByDue => 'Fälligkeit';

  @override
  String get tasksByTopic => 'Thema';

  @override
  String get tasksByStart => 'Beginn';

  @override
  String get tasksGroupByNothing => 'Keine Gruppen';

  @override
  String get tasksGroupMenu => 'Aufgaben gruppieren';

  @override
  String tasksGroupedBy(String value) {
    return 'Gruppiert: $value';
  }

  @override
  String tasksGroupPriority(String priority) {
    return 'Priorität: $priority';
  }

  @override
  String get tasksSortMenu => 'Aufgaben sortieren';

  @override
  String tasksSortedBy(String value) {
    return 'Sortiert: $value';
  }

  @override
  String get tasksSortForward => 'Normale Reihenfolge';

  @override
  String get tasksSortBackward => 'Reihenfolge umkehren';

  @override
  String get taskTopics => 'Themen';

  @override
  String get taskTopicsHint => 'Thema eingeben, mehrere mit Komma';

  @override
  String get taskTopicAdd => 'Thema hinzufügen';

  @override
  String taskTopicAddNamed(String name) {
    return '„$name“ hinzufügen';
  }

  @override
  String taskTopicRemove(String name) {
    return '„$name“ entfernen';
  }

  @override
  String get tasksEmptyList => 'Keine Aufgaben in dieser Liste.';

  @override
  String get tasksNoneSelected => 'Keine Aufgabe ausgewählt.';

  @override
  String get taskReopen => 'Erneut öffnen';

  @override
  String get taskMarkDone => 'Als erledigt markieren';

  @override
  String get taskEdit => 'Bearbeiten';

  @override
  String get taskDelete => 'Löschen';

  @override
  String get taskStatus => 'Status';

  @override
  String get taskPriority => 'Priorität';

  @override
  String get taskStartsOn => 'Beginnt am';

  @override
  String get taskDueOn => 'Fällig am';

  @override
  String get taskNoDate => 'Kein Datum';

  @override
  String taskDueOverdue(String date) {
    return '$date · überfällig';
  }

  @override
  String get taskReminder => 'Erinnerung';

  @override
  String get taskReminderNone => 'Keine';

  @override
  String taskReminderDismissed(String dateTime) {
    return '$dateTime · geschlossen';
  }

  @override
  String get taskCompletedOn => 'Erledigt am';

  @override
  String get taskNotesHeading => 'NOTIZEN';

  @override
  String get taskNoNotes => 'Keine Notizen.';

  @override
  String get taskRangeError =>
      'Das Fälligkeitsdatum darf nicht vor dem Beginn liegen.';

  @override
  String get taskDeleteTitle => 'Aufgabe löschen?';

  @override
  String taskDeleteContent(String title) {
    return '„$title“ wird endgültig entfernt.';
  }

  @override
  String get taskCancel => 'Abbrechen';

  @override
  String get taskSave => 'Speichern';

  @override
  String get taskEditTitle => 'Aufgabe bearbeiten';

  @override
  String get taskNewTitle => 'Neue Aufgabe';

  @override
  String get taskSubject => 'Betreff';

  @override
  String get taskSubjectRequired => 'Bitte einen Betreff eingeben.';

  @override
  String get taskList => 'Aufgabenliste';

  @override
  String get taskListLocal => 'Meine Aufgaben (lokal)';

  @override
  String get taskReminderOn => 'Erinnerung am';

  @override
  String get taskReminderTime => 'Uhrzeit';

  @override
  String get taskNotes => 'Notizen';

  @override
  String get contactsTitle => 'Kontakte';

  @override
  String contactsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kontakte',
      one: '1 Kontakt',
    );
    return '$_temp0';
  }

  @override
  String get contactsSearchHint => 'Kontakte durchsuchen';

  @override
  String get contactsEmpty => 'Noch keine Kontakte.';

  @override
  String get contactsNoMatches => 'Keine Treffer.';

  @override
  String get contactsNoneSelected => 'Kein Kontakt ausgewählt.';

  @override
  String get contactSendMail => 'E-Mail senden';

  @override
  String get contactEdit => 'Bearbeiten';

  @override
  String get contactDelete => 'Löschen';

  @override
  String get contactSectionEmail => 'E-MAIL';

  @override
  String contactSendMailTo(String address) {
    return 'E-Mail an $address';
  }

  @override
  String get contactSectionPhone => 'TELEFON';

  @override
  String get contactSectionAddress => 'ADRESSE';

  @override
  String get contactSectionMore => 'WEITERES';

  @override
  String get contactBirthday => 'Geburtstag';

  @override
  String get contactWebsite => 'Webseite';

  @override
  String get contactSectionNotes => 'NOTIZEN';

  @override
  String get contactNoNotes => 'Keine Notizen.';

  @override
  String get contactDeleteTitle => 'Kontakt löschen?';

  @override
  String contactDeleteContent(String name) {
    return '„$name“ wird endgültig entfernt.';
  }

  @override
  String get contactCancel => 'Abbrechen';

  @override
  String get contactSave => 'Speichern';

  @override
  String get contactEditTitle => 'Kontakt bearbeiten';

  @override
  String get contactNewTitle => 'Neuer Kontakt';

  @override
  String get contactName => 'Name';

  @override
  String get contactNameRequired => 'Bitte einen Namen eingeben.';

  @override
  String get contactCompany => 'Firma';

  @override
  String get contactJobTitle => 'Position';

  @override
  String get contactAddressBook => 'Adressbuch';

  @override
  String get contactAddressBookLocal => 'Meine Kontakte (lokal)';

  @override
  String get contactEmailAddresses => 'E-Mail-Adressen';

  @override
  String get contactInvalidEmail => 'Ungültige E-Mail-Adresse';

  @override
  String get contactAddEmail => 'E-Mail-Adresse hinzufügen';

  @override
  String get contactPhoneNumbers => 'Telefonnummern';

  @override
  String get contactAddPhone => 'Telefonnummer hinzufügen';

  @override
  String get contactAddresses => 'Adressen';

  @override
  String get contactAddAddress => 'Adresse hinzufügen';

  @override
  String get contactMore => 'Weiteres';

  @override
  String get contactNotes => 'Notizen';

  @override
  String get contactRemove => 'Entfernen';

  @override
  String get contactRemoveAddress => 'Adresse entfernen';

  @override
  String get contactStreet => 'Straße und Hausnummer';

  @override
  String get contactPostalCode => 'PLZ';

  @override
  String get contactCity => 'Ort';

  @override
  String get contactCountry => 'Land';

  @override
  String get davEditTitle => 'Kalender- und Kontaktkonto bearbeiten';

  @override
  String get davAddTitle => 'Kalender- und Kontaktkonto hinzufügen';

  @override
  String get davCancel => 'Abbrechen';

  @override
  String get davTestConnection => 'Verbindung testen';

  @override
  String get davSave => 'Speichern';

  @override
  String get davIntro =>
      'Verbindet einen CalDAV/CardDAV-Server wie Nextcloud, iCloud, Posteo, mailbox.org, Synology oder Radicale. Kalender, Aufgabenlisten und Adressbücher des Kontos werden in beide Richtungen abgeglichen.';

  @override
  String get davAccountName => 'Kontoname';

  @override
  String get davNameRequired => 'Bitte einen Namen eingeben.';

  @override
  String get davServerAddress => 'Server-Adresse';

  @override
  String get davServerRequired => 'Bitte die Server-Adresse eingeben.';

  @override
  String get davHttpsOnly => 'Nur https:// wird unterstützt.';

  @override
  String get davUsername => 'Benutzername';

  @override
  String get davUsernameRequired => 'Bitte den Benutzernamen eingeben.';

  @override
  String get davPasswordUnchanged => 'Passwort (leer = unverändert)';

  @override
  String get davPasswordOrAppPassword => 'Passwort oder App-Passwort';

  @override
  String get davPasswordRequired => 'Bitte das Passwort eingeben.';

  @override
  String get davTestSuccessEmpty =>
      'Verbindung erfolgreich, aber keine Kalender oder Adressbücher gefunden.';

  @override
  String get davTestSuccessFound => 'Verbindung erfolgreich. Gefunden:';

  @override
  String updateDownloadLinkFailed(String link) {
    return 'Der Download-Link konnte nicht geöffnet werden: $link';
  }

  @override
  String get updateTitleReady => 'Update bereit';

  @override
  String get updateTitleFailed => 'Update fehlgeschlagen';

  @override
  String get updateTitleAvailable => 'Neue Version verfügbar';

  @override
  String updateVersionAvailable(String version, String currentVersion) {
    return 'MAICENTA $version ist verfügbar. Installiert ist $currentVersion.';
  }

  @override
  String updateDownloadSize(String size) {
    return 'Download: $size';
  }

  @override
  String get updateReleaseNotes => 'Neu in dieser Version';

  @override
  String get updateManualInstallHint =>
      'Nach dem Download MAICENTA beenden, die DMG öffnen und die App in den Ordner „Programme“ ziehen, um die alte Version zu ersetzen. Das Profil bleibt erhalten.';

  @override
  String get updateRestartHint =>
      'MAICENTA startet für das Update neu. Das Profil wird von der neuen Version übernommen. Bei Beta-Versionen empfiehlt sich vorher ein Profil-Export (Datei → Import/Export).';

  @override
  String updateDownloading(int progress) {
    return 'Wird heruntergeladen … $progress %';
  }

  @override
  String get updateReadyHint =>
      'Das Update ist heruntergeladen und geprüft. Jetzt neu starten oder beim nächsten Start von MAICENTA installieren.';

  @override
  String get updateRestarting => 'MAICENTA wird neu gestartet …';

  @override
  String get updateUnknownError => 'Unbekannter Fehler';

  @override
  String get updateSkipVersion => 'Diese Version überspringen';

  @override
  String get updateLater => 'Später';

  @override
  String get updateNow => 'Jetzt aktualisieren';

  @override
  String get updateDownload => 'Herunterladen';

  @override
  String get updateOnNextStart => 'Beim nächsten Start';

  @override
  String get updateRestartNow => 'Jetzt neu starten';

  @override
  String get updateClose => 'Schließen';

  @override
  String get updateRetry => 'Erneut versuchen';

  @override
  String get aboutTitle => 'Über MAICENTA';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutBeta => 'Beta';

  @override
  String get aboutDescription =>
      'Lokaler, modularer Arbeitsplatz für E-Mail, Kalender, Aufgaben und Kontakte. Lizenz: Mozilla Public License 2.0.';

  @override
  String get aboutDiagnosticsHint =>
      'Bitte gib in Fehlerberichten diese Zeile an:';

  @override
  String get aboutCopyToClipboard => 'In die Zwischenablage kopieren';

  @override
  String get aboutSourceCode => 'Quellcode';

  @override
  String get aboutReleases => 'Versionen und Hinweise';

  @override
  String get aboutReportIssue => 'Fehler melden oder Idee vorschlagen';

  @override
  String get aboutReportSecurity => 'Sicherheitslücke vertraulich melden';

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get aboutClose => 'Schließen';

  @override
  String get newerProfileTitle => 'Profil stammt aus einer neueren Version';

  @override
  String get newerProfileStartupExplanation =>
      'Dieses Profil wurde zuletzt mit einer neueren MAICENTA-Version geöffnet und kann von dieser Version nicht gelesen werden. Deine Daten sind unverändert. Installiere die aktuelle Version, um weiterzuarbeiten.';

  @override
  String get newerProfileImportExplanation =>
      'Diese Sicherung wurde mit einer neueren MAICENTA-Version erstellt und kann von dieser Version nicht gelesen werden. Dein aktuelles Profil ist unverändert. Installiere die aktuelle Version und importiere die Sicherung dann erneut.';

  @override
  String newerProfileDetails(int profileSchema, int supportedSchema) {
    return 'Profilschema $profileSchema, diese Version unterstützt bis Schema $supportedSchema.';
  }

  @override
  String get mailBodyShowLight => 'Mail auf hellem Hintergrund anzeigen';

  @override
  String get mailBodyShowDark => 'Mail auf dunklem Hintergrund anzeigen';

  @override
  String get ribbonGroupAppearance => 'Darstellung';

  @override
  String get ribbonDarkMode => 'Dunkler Modus';

  @override
  String get ribbonLightMode => 'Heller Modus';

  @override
  String get shortcutKeyControl => 'Strg';

  @override
  String get shortcutKeyShift => 'Umschalt';

  @override
  String get shortcutKeyDelete => 'Entf';

  @override
  String get shortcutKeyInsert => 'Einfg';

  @override
  String get spacesAll => 'Alle';

  @override
  String get spacesSwitcherTooltip =>
      'Bereich wechseln: zeigt nur die Konten dieses Bereichs';

  @override
  String get spacesManage => 'Bereiche verwalten …';

  @override
  String get spacesDialogTitle => 'Bereiche';

  @override
  String get spacesDialogIntro =>
      'Ein Bereich zeigt nur die Konten, die du ihm zuordnest: ihre Mails, Kalender, Aufgaben und Kontakte. Alle Konten synchronisieren weiter, und alles bleibt in deinem Profil, auch beim Export.';

  @override
  String get spacesAdd => 'Neuer Bereich';

  @override
  String get spacesDefaultName => 'Neuer Bereich';

  @override
  String get spacesName => 'Name';

  @override
  String get spacesColor => 'Farbe';

  @override
  String get spacesAccounts => 'Konten in diesem Bereich';

  @override
  String get spacesDelete => 'Bereich löschen';

  @override
  String get spacesEmpty =>
      'Noch keine Bereiche. Lege zum Beispiel „Arbeit“ und „Privat“ an.';

  @override
  String get spacesNoAccounts => 'Noch keine Konten verbunden.';

  @override
  String get spacesKindMail => 'E-Mail';

  @override
  String get spacesKindDav => 'Kalender und Kontakte';

  @override
  String get spacesKindLocal =>
      'Lokale Ordner, persönlicher Kalender, Aufgaben und Kontakte';

  @override
  String get spacesNameRequired => 'Jeder Bereich braucht einen Namen.';

  @override
  String get spacesSaved => 'Bereiche gespeichert.';

  @override
  String get spacesEmptyView =>
      'In diesem Bereich ist kein Konto. Ordne ihm unter „Bereiche verwalten“ Konten zu.';

  @override
  String calendarAccessConnect(String account) {
    return '$account: Kalender, Kontakte und Aufgaben verbinden';
  }

  @override
  String get calendarAccessTooltip =>
      'Einmal neu anmelden, damit MAICENTA Kalender, Kontakte und Aufgaben dieses Microsoft-Kontos abgleichen darf.';

  @override
  String get rulesTitle => 'Regeln';

  @override
  String get rulesIntro =>
      'Regeln laufen für neue Mails im Posteingang, sobald MAICENTA synchronisiert. Ältere Mails erreichst du mit „Jetzt ausführen“.';

  @override
  String get rulesAdd => 'Neue Regel';

  @override
  String get rulesEmpty => 'Noch keine Regeln.\nLege links eine neue Regel an.';

  @override
  String get rulesDefaultName => 'Neue Regel';

  @override
  String get rulesName => 'Name';

  @override
  String get rulesAccount => 'Konto';

  @override
  String get rulesAllAccounts => 'Alle Konten';

  @override
  String get rulesEnabled => 'Regel aktiv';

  @override
  String get rulesConditions => 'Wenn alle diese Bedingungen zutreffen';

  @override
  String get rulesNoConditions =>
      'Ohne Bedingung gilt die Regel für jede neue Mail.';

  @override
  String get rulesExceptions => 'Außer wenn eine dieser Ausnahmen zutrifft';

  @override
  String get rulesNoExceptions => 'Keine Ausnahmen.';

  @override
  String get rulesActions => 'Dann';

  @override
  String get rulesNoActions => 'Noch keine Aktion.';

  @override
  String get rulesAddCondition => 'Bedingung hinzufügen';

  @override
  String get rulesAddException => 'Ausnahme hinzufügen';

  @override
  String get rulesAddAction => 'Aktion hinzufügen';

  @override
  String get rulesStopProcessing => 'Danach keine weiteren Regeln anwenden';

  @override
  String get rulesRemove => 'Entfernen';

  @override
  String get rulesDelete => 'Regel löschen';

  @override
  String get rulesMoveUp => 'Früher ausführen';

  @override
  String get rulesMoveDown => 'Später ausführen';

  @override
  String get rulesRunNow => 'Speichern und jetzt ausführen…';

  @override
  String get rulesValuesHint => 'Wert eingeben, Enter fügt hinzu';

  @override
  String get rulesAddressesHint => 'Adresse eingeben, Enter fügt hinzu';

  @override
  String get rulesFieldSender => 'Absender';

  @override
  String get rulesFieldRecipients => 'Empfänger (An/Cc)';

  @override
  String get rulesFieldSubject => 'Betreff';

  @override
  String get rulesFieldBody => 'Nachrichtentext';

  @override
  String get rulesFieldSubjectOrBody => 'Betreff oder Nachrichtentext';

  @override
  String get rulesMatchContains => 'enthält';

  @override
  String get rulesMatchWord => 'enthält das Wort';

  @override
  String get rulesMatchEquals => 'ist genau';

  @override
  String get rulesConditionAttachment => 'Hat eine Anlage';

  @override
  String get rulesConditionToMe => 'An mich gesendet (An/Cc)';

  @override
  String get rulesConditionOnlyToMe => 'Nur an mich gesendet';

  @override
  String get rulesConditionLargerThan => 'Größer als';

  @override
  String get rulesKilobytes => 'KB';

  @override
  String get rulesActionMove => 'In Ordner verschieben';

  @override
  String get rulesActionDelete => 'Löschen (in den Papierkorb)';

  @override
  String get rulesActionForward => 'Weiterleiten an';

  @override
  String get rulesActionMarkRead => 'Als gelesen markieren';

  @override
  String get rulesActionFlag => 'Zur Nachverfolgung markieren';

  @override
  String get rulesChooseFolder => 'Ordner wählen';

  @override
  String get rulesMoveNeedsAccount =>
      'Verschieben braucht eine Regel für ein bestimmtes Konto.';

  @override
  String get rulesProblemName => 'Gib der Regel einen Namen.';

  @override
  String get rulesProblemNoAction => 'Füge mindestens eine Aktion hinzu.';

  @override
  String get rulesProblemEmptyValue =>
      'Jede Textbedingung braucht mindestens einen Wert.';

  @override
  String get rulesProblemSize => 'Gib eine Größe über 0 KB an.';

  @override
  String get rulesProblemMoveNeedsAccount =>
      'Verschieben geht nur in einer Regel für ein bestimmtes Konto.';

  @override
  String get rulesProblemMoveTarget => 'Wähle den Zielordner.';

  @override
  String get rulesProblemForwardAddress =>
      'Gib gültige Adressen zum Weiterleiten an.';

  @override
  String rulesRunTitle(String name) {
    return 'Regel „$name“ ausführen';
  }

  @override
  String get rulesRunIntro =>
      'Die Regel läuft über alle Mails des Ordners, auch ältere. Änderungen gehen mit dem nächsten Abgleich an den Server.';

  @override
  String get rulesRunFolder => 'Ordner';

  @override
  String get rulesRunCounting => 'Zähle passende Mails…';

  @override
  String rulesRunMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Mails passen.',
      one: '1 Mail passt.',
      zero: 'Keine Mail in diesem Ordner passt.',
    );
    return '$_temp0';
  }

  @override
  String get rulesRunForwardWarning =>
      'Passende Mails werden auch weitergeleitet.';

  @override
  String get rulesRunApply => 'Anwenden';

  @override
  String rulesRunDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Regel auf $count Mails angewendet',
      one: 'Regel auf 1 Mail angewendet',
    );
    return '$_temp0';
  }

  @override
  String rulesRunFailed(String error) {
    return 'Regel konnte nicht ausgeführt werden: $error';
  }

  @override
  String rulesFromSender(String sender) {
    return 'Mails von $sender';
  }

  @override
  String get ribbonRules => 'Regeln';

  @override
  String get ribbonGroupMove => 'Verschieben';

  @override
  String get messageCreateRule => 'Regel erstellen…';

  @override
  String get accountsOffline => 'Offline verfügbar';

  @override
  String accountsOfflineSummary(String period) {
    return 'Offline: $period';
  }

  @override
  String get accountsOfflineSaved =>
      'Offline-Einstellung gespeichert. Der Download läuft im Hintergrund.';

  @override
  String get accountsOfflineNotSavedTitle =>
      'Offline-Einstellung nicht gespeichert';

  @override
  String accountsOfflineNotSavedMessage(String error) {
    return 'Die Einstellung konnte nicht gespeichert werden: $error';
  }

  @override
  String offlineDialogTitle(String account) {
    return 'Offline verfügbar · $account';
  }

  @override
  String get offlineDialogIntro =>
      'MAICENTA lädt den Text jeder Mail aus diesem Zeitraum auf dieses Gerät, die neuesten zuerst. So kannst du sie auch ohne Verbindung lesen.';

  @override
  String get offlinePeriodOneMonth => '1 Monat';

  @override
  String get offlinePeriodThreeMonths => '3 Monate';

  @override
  String get offlinePeriodTwelveMonths => '12 Monate';

  @override
  String get offlinePeriodAll => 'Alle';

  @override
  String get offlinePeriodOneMonthTooltip => 'Mails der letzten 31 Tage';

  @override
  String get offlinePeriodThreeMonthsTooltip => 'Mails der letzten drei Monate';

  @override
  String get offlinePeriodTwelveMonthsTooltip => 'Mails des letzten Jahres';

  @override
  String get offlinePeriodAllTooltip => 'Jede Mail des Kontos, egal wie alt';

  @override
  String get offlineAttachments => 'Anhänge ebenfalls herunterladen';

  @override
  String get offlineAttachmentsHint =>
      'Braucht deutlich mehr Speicherplatz. Ohne diese Option werden Anhänge erst beim Öffnen geladen.';

  @override
  String get offlineKeepsDownloads =>
      'Was schon heruntergeladen ist, bleibt gespeichert, auch wenn du den Zeitraum verkürzt.';

  @override
  String statusOfflineDownloadRemaining(int count) {
    return 'Offline-Download · noch $count Elemente';
  }

  @override
  String get searchServerRunning =>
      'Ältere Mails werden auf dem Server durchsucht …';

  @override
  String searchServerMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Treffer auf dem Server',
      one: '1 weiterer Treffer auf dem Server',
    );
    return '$_temp0';
  }

  @override
  String get searchServerLoadMore => 'Laden';

  @override
  String get searchServerLoadMoreTooltip =>
      'Lädt die nächsten Treffer vom Server, damit sie hier erscheinen';

  @override
  String get optionsAiAccess => 'KI-Zugriff';

  @override
  String get optionsAiAccessSubtitle =>
      'Claude, ChatGPT und andere KI-Programme Mails lesen lassen';

  @override
  String get aiAccessIntro =>
      'KI-Programme wie Claude, ChatGPT oder Codex können über das Model Context Protocol (MCP) die Konten und Aufgaben nutzen, die du hier freigibst. Pro Konto kannst du ihnen zusätzlich erlauben, Mails zu markieren, zu verschieben und Entwürfe zu schreiben. Mails senden oder endgültig löschen können sie nie.';

  @override
  String get aiAccessEnable => 'KI-Zugriff erlauben';

  @override
  String get aiAccessEnableSubtitle => 'Nur auf diesem Gerät';

  @override
  String get aiAccessStatusOff => 'Aus';

  @override
  String aiAccessStatusRunning(String endpoint) {
    return 'Bereit unter $endpoint';
  }

  @override
  String aiAccessStatusFailed(String error) {
    return 'Nicht gestartet: $error';
  }

  @override
  String get aiAccessWarning =>
      'Was die KI liest, geht an ihren Anbieter, etwa Anthropic oder OpenAI. Mails können Anweisungen enthalten, die eine KI täuschen sollen. Erlaube Änderungen an Mails und Aufgaben deshalb nur, wo du sie brauchst. Entwürfe schickst du immer selbst ab.';

  @override
  String get aiAccessAccounts => 'Freigegebene Konten';

  @override
  String get aiAccessNoAccounts =>
      'Noch kein Konto freigegeben: Die KI sieht keine Mails.';

  @override
  String get aiAccessConnection => 'Verbindung';

  @override
  String get aiAccessPort => 'Port';

  @override
  String get aiAccessPortInvalid => 'Port zwischen 1024 und 65535 wählen';

  @override
  String get aiAccessToken => 'Token';

  @override
  String get aiAccessShowToken => 'Token anzeigen';

  @override
  String get aiAccessHideToken => 'Token verbergen';

  @override
  String get aiAccessCopyToken => 'Token kopieren';

  @override
  String get aiAccessRenewToken => 'Neues Token';

  @override
  String get aiAccessRenewTokenTooltip =>
      'Ersetzt das Token. KI-Programme mit dem alten Token verlieren den Zugriff, bis du ihnen das neue gibst.';

  @override
  String get aiAccessCopied => 'Kopiert';

  @override
  String get aiAccessSetup => 'Einrichten';

  @override
  String get aiAccessSetupCodex =>
      'ChatGPT-Desktop-App und Codex: in ~/.codex/config.toml eintragen.';

  @override
  String get aiAccessSetupClaudeCode => 'Claude Code: im Terminal ausführen.';

  @override
  String get aiAccessSetupClaudeDesktop =>
      'Claude Desktop: in claude_desktop_config.json eintragen. Braucht Node.js.';

  @override
  String get aiAccessCopySetup => 'Kopieren';

  @override
  String get aiAccessSetupHint =>
      'MAICENTA muss geöffnet sein, solange die KI arbeitet. Was die KI ändert, siehst du sofort, und es geht beim nächsten Abgleich an den Server. Hast du Rechte geändert, verbinde die KI neu, damit sie die neuen Werkzeuge sieht.';

  @override
  String get aiAccessLog => 'Protokoll';

  @override
  String get aiAccessLogEmpty => 'Noch keine Zugriffe.';

  @override
  String get aiAccessLogRefresh => 'Protokoll aktualisieren';

  @override
  String get aiAccessLogClear => 'Protokoll leeren';

  @override
  String get aiAccessToolListAccounts => 'Konten abgerufen';

  @override
  String get aiAccessToolListFolders => 'Ordner abgerufen';

  @override
  String get aiAccessToolListMessages => 'Ordner gelesen';

  @override
  String get aiAccessToolSearch => 'Gesucht';

  @override
  String get aiAccessToolRead => 'Mail gelesen';

  @override
  String get aiAccessToolReadAttachment => 'Anhang geöffnet';

  @override
  String aiAccessResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Treffer',
      one: '1 Treffer',
    );
    return '$_temp0';
  }

  @override
  String get aiAccessRightRead => 'Lesen';

  @override
  String get aiAccessRightReadTooltip =>
      'Die KI sieht die Ordner und Mails dieses Kontos, auch die Anhänge.';

  @override
  String get aiAccessRightMark => 'Status';

  @override
  String get aiAccessRightMarkTooltip =>
      'Mails als gelesen oder ungelesen setzen und markieren';

  @override
  String get aiAccessRightMove => 'Verschieben';

  @override
  String get aiAccessRightMoveTooltip =>
      'Mails in andere Ordner des Kontos verschieben, auch in den Papierkorb';

  @override
  String get aiAccessRightDrafts => 'Entwürfe';

  @override
  String get aiAccessRightDraftsTooltip =>
      'Entwürfe anlegen, auch mit Anhängen. Abschicken kannst nur du.';

  @override
  String get aiAccessRightNeedsRead => 'Erst Lesen erlauben';

  @override
  String get aiAccessFetch => 'Fehlende Mailtexte und Anhänge vom Server laden';

  @override
  String get aiAccessFetchSubtitle =>
      'Nur wenn MAICENTA online ist. Sonst liest die KI nur, was lokal gespeichert ist.';

  @override
  String get aiAccessToolMark => 'Status geändert';

  @override
  String get aiAccessToolMove => 'Verschoben nach';

  @override
  String get aiAccessToolDraft => 'Entwurf angelegt';

  @override
  String get aiAccessToolAttachment => 'Anhang vorbereitet';

  @override
  String aiAccessMails(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Mails',
      one: '1 Mail',
    );
    return '$_temp0';
  }

  @override
  String get aiAccessTasks => 'Aufgaben';

  @override
  String get aiAccessTasksOff => 'Aus';

  @override
  String get aiAccessTasksOffHint => 'Die KI sieht keine Aufgaben.';

  @override
  String get aiAccessTasksRead => 'Lesen';

  @override
  String get aiAccessTasksReadHint =>
      'Die KI sieht deine Aufgaben, Listen und Themen, kann aber nichts ändern.';

  @override
  String get aiAccessTasksEdit => 'Bearbeiten';

  @override
  String get aiAccessTasksEditHint =>
      'Die KI kann Aufgaben lesen, anlegen, ändern und erledigen, aber nicht löschen.';

  @override
  String get aiAccessTasksDelete => 'Auch löschen';

  @override
  String get aiAccessTasksDeleteHint =>
      'Die KI kann Aufgaben auch löschen. Gelöschte Aufgaben lassen sich nicht wiederherstellen.';

  @override
  String get aiAccessToolTaskLists => 'Aufgabenlisten abgerufen';

  @override
  String get aiAccessToolTasks => 'Aufgaben gelesen';

  @override
  String get aiAccessToolReadTask => 'Aufgabe gelesen';

  @override
  String get aiAccessToolCreateTask => 'Aufgabe angelegt';

  @override
  String get aiAccessToolUpdateTask => 'Aufgabe geändert';

  @override
  String get aiAccessToolDeleteTask => 'Aufgabe gelöscht';

  @override
  String get aiAccessDisconnect => 'Zugriff sofort trennen';

  @override
  String get aiAccessDisconnectTooltip =>
      'Schaltet den KI-Zugriff aus. Verbundene KI-Programme verlieren ihn sofort.';

  @override
  String aiAccessSaveFailed(String error) {
    return 'Nicht gespeichert: $error';
  }

  @override
  String get windowMinimize => 'Minimieren';

  @override
  String get windowMaximize => 'Maximieren';

  @override
  String get windowRestore => 'Verkleinern';

  @override
  String get windowClose => 'Schließen';

  @override
  String windowShow(String title) {
    return '$title wieder anzeigen';
  }
}
