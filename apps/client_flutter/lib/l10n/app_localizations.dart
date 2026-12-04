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
