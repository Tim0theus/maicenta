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
