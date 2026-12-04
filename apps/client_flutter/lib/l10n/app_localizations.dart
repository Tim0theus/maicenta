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

  /// No description provided for @messageWindowExternalLinkBlocked.
  ///
  /// In de, this message translates to:
  /// **'Externer Link blockiert: {url}'**
  String messageWindowExternalLinkBlocked(String url);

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
