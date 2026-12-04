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
  String get unreadEmails => 'Ungelesene E-Mails';

  @override
  String get followUp => 'Zur Nachverfolgung';

  @override
  String get accountMenu => 'Kontomenü';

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
  String get mailTitleAppModules => 'MAICENTA-Module';

  @override
  String get mailTitleLogo => 'MAICENTA-Logo';

  @override
  String get mailSyncAllFolders => 'Alle Ordner synchronisieren';

  @override
  String get mailSearchHintWithContent =>
      'Betreff, Personen, Inhalte und Anhänge durchsuchen';

  @override
  String get mailSearchHint => 'Betreff, Absender oder Empfänger durchsuchen';

  @override
  String get mailSearchIncludesContent =>
      'Mailtexte und Anhangsnamen werden durchsucht';

  @override
  String get mailSearchIncludeContent =>
      'Auch Mailtexte und Anhangsnamen durchsuchen';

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
  String get messageSortByDate => 'Nach Datum';

  @override
  String get messageFilterMenu => 'Sortieren und filtern';

  @override
  String get messageFilterAllMessages => 'Alle Nachrichten';

  @override
  String get messageFilterUnreadOnly => 'Nur ungelesen';

  @override
  String get messageFilterFlaggedOnly => 'Nur markiert';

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
  String messageQuoteHeader(String sender, String email, String subject) {
    return '--- Ursprüngliche Nachricht ---\nVon: $sender <$email>\nBetreff: $subject';
  }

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
      'Serverentwurf · Remote-Bestandteile schützen die Nachricht vor unvollständiger Bearbeitung';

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
  String get readingOnlyRemoteImages =>
      'Diese Nachricht enthält keinen lokal darstellbaren Text. Sie besteht möglicherweise nur aus externen Bildern.';

  @override
  String get readingNoLocalText =>
      'Für diese Nachricht ist kein darstellbarer Text lokal gespeichert. Der Inhalt kann erneut vom Mailserver geladen werden.';

  @override
  String readingExternalLinkNotOpened(String url) {
    return 'Externer Link wurde nicht automatisch geöffnet: $url';
  }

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
  String readingSenderToMe(String email) {
    return '$email  ·  an mich';
  }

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
  String get statusLocalOfflineMode => 'Lokaler Offline-Modus';

  @override
  String get statusLocalOnlineMode => 'Lokaler Online-Modus';
}
