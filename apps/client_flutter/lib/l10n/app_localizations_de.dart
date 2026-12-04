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
  String messageWindowExternalLinkBlocked(String url) {
    return 'Externer Link blockiert: $url';
  }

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
}
