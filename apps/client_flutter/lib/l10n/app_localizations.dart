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

  /// No description provided for @shellSearchIncludesContent.
  ///
  /// In de, this message translates to:
  /// **'Zusätzlich werden lokal gespeicherte Mailtexte und Anhangsnamen durchsucht.'**
  String get shellSearchIncludesContent;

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

  /// No description provided for @shellDraftNotEditableTitle.
  ///
  /// In de, this message translates to:
  /// **'Entwurf nicht lokal bearbeitbar'**
  String get shellDraftNotEditableTitle;

  /// No description provided for @shellDraftNotEditableMessage.
  ///
  /// In de, this message translates to:
  /// **'Dieser IMAP-Entwurf enthält noch nicht lokal verfügbare Bestandteile. Er bleibt schreibgeschützt, damit beim Bearbeiten keine Serveranlage verloren geht.'**
  String get shellDraftNotEditableMessage;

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
  /// **'Die verfügbaren Konten wurden aktualisiert. Hinweise zu Suchkatalog, Inhalten oder einzelnen Konten:\n\n{warnings}'**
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
