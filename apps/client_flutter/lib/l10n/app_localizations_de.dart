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
}
