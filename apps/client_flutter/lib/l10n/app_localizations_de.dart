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
  String get shellSearchIncludesContent =>
      'Zusätzlich werden lokal gespeicherte Mailtexte und Anhangsnamen durchsucht.';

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
  String get shellDraftNotEditableTitle => 'Entwurf nicht lokal bearbeitbar';

  @override
  String get shellDraftNotEditableMessage =>
      'Dieser IMAP-Entwurf enthält noch nicht lokal verfügbare Bestandteile. Er bleibt schreibgeschützt, damit beim Bearbeiten keine Serveranlage verloren geht.';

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
    return 'Die verfügbaren Konten wurden aktualisiert. Hinweise zu Suchkatalog, Inhalten oder einzelnen Konten:\n\n$warnings';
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
  String get shellSortReceived => 'Empfangsreihenfolge';

  @override
  String get shellSortSender => 'Absender';

  @override
  String get shellSortSubject => 'Betreff';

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
}
