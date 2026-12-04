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

  /// No description provided for @mailSearchHintWithContent.
  ///
  /// In de, this message translates to:
  /// **'Betreff, Personen, Inhalte und Anhänge durchsuchen'**
  String get mailSearchHintWithContent;

  /// No description provided for @mailSearchHint.
  ///
  /// In de, this message translates to:
  /// **'Betreff, Absender oder Empfänger durchsuchen'**
  String get mailSearchHint;

  /// No description provided for @mailSearchIncludesContent.
  ///
  /// In de, this message translates to:
  /// **'Mailtexte und Anhangsnamen werden durchsucht'**
  String get mailSearchIncludesContent;

  /// No description provided for @mailSearchIncludeContent.
  ///
  /// In de, this message translates to:
  /// **'Auch Mailtexte und Anhangsnamen durchsuchen'**
  String get mailSearchIncludeContent;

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

  /// No description provided for @messageSortByDate.
  ///
  /// In de, this message translates to:
  /// **'Nach Datum'**
  String get messageSortByDate;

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

  /// No description provided for @messageQuoteHeader.
  ///
  /// In de, this message translates to:
  /// **'--- Ursprüngliche Nachricht ---\nVon: {sender} <{email}>\nBetreff: {subject}'**
  String messageQuoteHeader(String sender, String email, String subject);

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
  /// **'Serverentwurf · Remote-Bestandteile schützen die Nachricht vor unvollständiger Bearbeitung'**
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

  /// No description provided for @readingExternalLinkNotOpened.
  ///
  /// In de, this message translates to:
  /// **'Externer Link wurde nicht automatisch geöffnet: {url}'**
  String readingExternalLinkNotOpened(String url);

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

  /// No description provided for @readingSenderToMe.
  ///
  /// In de, this message translates to:
  /// **'{email}  ·  an mich'**
  String readingSenderToMe(String email);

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
