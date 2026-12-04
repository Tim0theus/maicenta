// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mailModule => 'Mail';

  @override
  String get favorites => 'Favorites';

  @override
  String get localArea => 'Local area';

  @override
  String get noMailAccountConnected => 'No mail account connected';

  @override
  String mailAccountsConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mail accounts connected',
      one: '1 mail account connected',
    );
    return '$_temp0';
  }

  @override
  String get unreadEmails => 'Unread Mail';

  @override
  String get followUp => 'For Follow Up';

  @override
  String get accountMenu => 'Account menu';

  @override
  String get accountSettings => 'Account Settings';

  @override
  String get newLocalFolder => 'New local folder';

  @override
  String get mailboxInbox => 'Inbox';

  @override
  String get mailboxDrafts => 'Drafts';

  @override
  String get mailboxSent => 'Sent';

  @override
  String get mailboxArchive => 'Archive';

  @override
  String get mailboxTrash => 'Trash';

  @override
  String get mailboxJunk => 'Junk Email';

  @override
  String get virtualFlagged => 'Flagged';

  @override
  String get virtualUnread => 'Unread';

  @override
  String get optionsLanguage => 'Language';

  @override
  String get optionsLanguageSystem => 'System language';

  @override
  String composePersonalSender(String address) {
    return 'Personal account <$address>';
  }

  @override
  String get composeEditorPlaceholder => 'Write your message…';

  @override
  String get composeDropFilesHere => 'Drop files here';

  @override
  String get composeDropFilesHint => 'The files will be added as attachments.';

  @override
  String get composeSend => 'Send';

  @override
  String get composeFrom => 'From';

  @override
  String get composeTo => 'To';

  @override
  String get composeToHint => 'Enter a name or email address';

  @override
  String get composeCcHint => 'Add Cc recipients';

  @override
  String get composeBccHint => 'Add Bcc recipients';

  @override
  String get composeSubject => 'Subject';

  @override
  String get composeSubjectHint => 'Add a subject';

  @override
  String get composeGroupDraft => 'Draft';

  @override
  String get composeSave => 'Save';

  @override
  String get composeClose => 'Close';

  @override
  String get composeGroupShowFields => 'Show Fields';

  @override
  String get composeGroupFollowUp => 'Tracking';

  @override
  String get composeGroupInclude => 'Include';

  @override
  String get composeAttachFile => 'Attach File';

  @override
  String get composeSignature => 'Signature';

  @override
  String get composeGroupTextAndLinks => 'Text and Links';

  @override
  String get composeGroupFontAndParagraph => 'Font and Paragraph';

  @override
  String get composeGroupTags => 'Tags';

  @override
  String get composeGroupText => 'Text';

  @override
  String get composeHighPriority => 'High Priority';

  @override
  String get composeImportance => 'Importance';

  @override
  String get composeMarkedImportant =>
      'This message is marked as high importance.';

  @override
  String get composeSignatureClosing => 'Best regards';

  @override
  String get composeAttachConfirm => 'Attach';

  @override
  String composeFilePickerFailed(String error) {
    return 'Couldn\'t select files: $error';
  }

  @override
  String get composeFoldersNotAttachable =>
      'Folders can\'t be added as attachments.';

  @override
  String get composeTooManyAttachments => 'You can attach up to 10 files.';

  @override
  String composeFileUnreadable(String name, String error) {
    return '“$name” couldn\'t be read: $error';
  }

  @override
  String get composeAttachmentsTooLarge =>
      'Attachments can\'t exceed 18 MiB in total.';

  @override
  String get composeRecipientRequired => 'Please enter at least one recipient.';

  @override
  String get composeSubjectRequired => 'Please enter a subject.';

  @override
  String get composeNoSubject => '(No subject)';

  @override
  String get composeSaveDraftQuestion => 'Save draft?';

  @override
  String get composeSaveDraftPrompt =>
      'Do you want to keep this message as a draft or discard it?';

  @override
  String get composeDiscard => 'Discard';

  @override
  String get composeSaveDraft => 'Save draft';

  @override
  String get composeWindowTitle => 'New Message · HTML';

  @override
  String get composeCloseWindow => 'Close window';

  @override
  String get composeTabFile => 'File';

  @override
  String get composeTabMessage => 'Message';

  @override
  String get composeTabFormatText => 'Format Text';

  @override
  String get composeTabInsert => 'Insert';

  @override
  String get composeTabOptions => 'Options';

  @override
  String get composeRemoveAttachment => 'Remove attachment';

  @override
  String get composeHtmlMail => 'HTML email';

  @override
  String composeWordCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count words',
      one: '1 word',
    );
    return '$_temp0';
  }

  @override
  String get composeDraftLocal => 'Draft stored locally';

  @override
  String get composeNoExternalContent => 'No external content';

  @override
  String get composeUnsupportedContent => '[Unsupported content]';

  @override
  String get messageWindowNoDisplayableExternalImages =>
      'The copy on the server contains no external images that can be displayed.';

  @override
  String get messageWindowNoSubject => '(No subject)';

  @override
  String messageWindowTitle(String subject) {
    return '$subject – Message';
  }

  @override
  String get messageWindowClose => 'Close';

  @override
  String get messageWindowTabFile => 'File';

  @override
  String get messageWindowTabMessage => 'Message';

  @override
  String get messageWindowTabView => 'View';

  @override
  String get messageWindowGroupWindow => 'Window';

  @override
  String get messageWindowGroupAttachments => 'Attachments';

  @override
  String get messageWindowSaveAll => 'Save All';

  @override
  String get messageWindowGroupZoom => 'Zoom';

  @override
  String get messageWindowZoomOut => 'Smaller';

  @override
  String messageWindowZoomPercent(int percent) {
    return '$percent%';
  }

  @override
  String get messageWindowZoomIn => 'Larger';

  @override
  String get messageWindowGroupHeaders => 'Headers';

  @override
  String get messageWindowLessDetails => 'Less';

  @override
  String get messageWindowMoreDetails => 'Details';

  @override
  String get messageWindowGroupDraft => 'Draft';

  @override
  String get messageWindowEditDraft => 'Edit';

  @override
  String get messageWindowGroupRespond => 'Respond';

  @override
  String get messageWindowReply => 'Reply';

  @override
  String get messageWindowReplyAll => 'Reply All';

  @override
  String get messageWindowForward => 'Forward';

  @override
  String get messageWindowGroupTags => 'Tags';

  @override
  String get messageWindowMarkRead => 'Mark Read';

  @override
  String get messageWindowMarkUnread => 'Mark Unread';

  @override
  String get messageWindowFlagged => 'Flagged';

  @override
  String get messageWindowFlag => 'Flag';

  @override
  String get messageWindowGroupMove => 'Move';

  @override
  String get messageWindowArchive => 'Archive';

  @override
  String get messageWindowMoveToFolder => 'Move to folder';

  @override
  String get messageWindowMove => 'Move';

  @override
  String get messageWindowDelete => 'Delete';

  @override
  String get messageWindowTo => 'To';

  @override
  String messageWindowAddressLine(String label, String value) {
    return '$label: $value';
  }

  @override
  String get messageWindowNotSpecified => 'Not specified';

  @override
  String get messageWindowImapDraftSynchronized => 'IMAP draft · Synchronized';

  @override
  String get messageWindowLocalDraftPending => 'Local draft · Sync pending';

  @override
  String get messageWindowSafeViewImagesLoaded =>
      'Safe standard HTML view · External images loaded · Scripts blocked';

  @override
  String get messageWindowSafeViewImagesBlocked =>
      'Safe standard HTML view · External images and scripts blocked';

  @override
  String get messageWindowSafeViewContentBlocked =>
      'Safe standard HTML view · External content blocked';

  @override
  String get messageWindowLoadImages => 'Load images';

  @override
  String get messageWindowReloadContent => 'Reload content';

  @override
  String get messageWindowOnlyExternalImages =>
      'This message contains no text that can be displayed locally. It may consist only of external images.';

  @override
  String get messageWindowNoLocalText =>
      'No displayable text is stored locally for this message. The content can be loaded again from the mail server.';

  @override
  String messageWindowExternalLinkBlocked(String url) {
    return 'External link blocked: $url';
  }

  @override
  String get messageWindowStatusUnread => 'Unread';

  @override
  String get messageWindowStatusRead => 'Read';

  @override
  String aliasesInvalidAddress(String address) {
    return '“$address” is not a valid email address.';
  }

  @override
  String aliasesAlreadyPrimary(String address) {
    return '“$address” is already the primary address of this account.';
  }

  @override
  String aliasesDuplicate(String address) {
    return '“$address” is listed more than once.';
  }

  @override
  String aliasesTitle(String accountName) {
    return 'Sender addresses · $accountName';
  }

  @override
  String get aliasesIntro =>
      'Enter aliases your provider has enabled for this mailbox, for example at Strato, IONOS or mailbox.org. When writing a message, choose one in the “From” field. The mail server decides whether an address may actually send.';

  @override
  String aliasesPrimaryAddress(String accountName) {
    return 'Primary address · $accountName';
  }

  @override
  String get aliasesAddressLabel => 'Alias address';

  @override
  String get aliasesAddressHint => 'contact@example.com';

  @override
  String get aliasesDisplayNameLabel => 'Display name (optional)';

  @override
  String get aliasesRemove => 'Remove';

  @override
  String get aliasesAddAddress => 'Add address';

  @override
  String get aliasesCancel => 'Cancel';

  @override
  String get aliasesSave => 'Save';
}
