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
}
