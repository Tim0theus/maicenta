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
  String get mailTitleAppModules => 'MAICENTA modules';

  @override
  String get mailTitleLogo => 'MAICENTA logo';

  @override
  String get mailSyncAllFolders => 'Sync all folders';

  @override
  String get mailSearchHintWithContent =>
      'Search subjects, people, content, and attachments';

  @override
  String get mailSearchHint => 'Search subject, sender, or recipient';

  @override
  String get mailSearchIncludesContent =>
      'Message text and attachment names are searched';

  @override
  String get mailSearchIncludeContent =>
      'Also search message text and attachment names';

  @override
  String get mailNotifications => 'Notifications';

  @override
  String get mailSettings => 'Settings';

  @override
  String get mailLocalProfile => 'Local profile';

  @override
  String get mailModuleCalendar => 'Calendar';

  @override
  String get mailModuleTasks => 'Tasks';

  @override
  String get mailModuleContacts => 'Contacts';

  @override
  String get mailModuleMoreApps => 'More apps';

  @override
  String get mailMyCalendar => 'My Calendar';

  @override
  String get mailMyTasks => 'My Tasks';

  @override
  String get mailMyContacts => 'My Contacts';

  @override
  String get ribbonTabFile => 'File';

  @override
  String get ribbonTabHome => 'Home';

  @override
  String get ribbonTabSendReceive => 'Send / Receive';

  @override
  String get ribbonTabFolder => 'Folder';

  @override
  String get ribbonTabView => 'View';

  @override
  String get ribbonNewMail => 'New Email';

  @override
  String get ribbonNewEvent => 'New Event';

  @override
  String get ribbonNewTask => 'New Task';

  @override
  String get ribbonNewContact => 'New Contact';

  @override
  String get ribbonGroupNew => 'New';

  @override
  String get ribbonGroupActions => 'Actions';

  @override
  String get ribbonRefresh => 'Refresh';

  @override
  String get ribbonOptions => 'Options';

  @override
  String get ribbonGroupSendReceive => 'Send and Receive';

  @override
  String get ribbonAllFolders => 'All Folders';

  @override
  String get ribbonUpdateFolder => 'Update Folder';

  @override
  String get ribbonGroupConnection => 'Connection';

  @override
  String get ribbonWorkOnline => 'Work Online';

  @override
  String get ribbonWorkOffline => 'Work Offline';

  @override
  String get ribbonShowProgress => 'Show Progress';

  @override
  String get ribbonNewFolder => 'New Folder';

  @override
  String get ribbonGroupFolderActions => 'Folder Actions';

  @override
  String get ribbonRename => 'Rename';

  @override
  String get ribbonDeleteFolder => 'Delete Folder';

  @override
  String get ribbonMarkAllRead => 'Mark All as Read';

  @override
  String get ribbonGroupLayout => 'Layout';

  @override
  String get ribbonFolderPane => 'Folder Pane';

  @override
  String get ribbonReadingPane => 'Reading Pane';

  @override
  String get ribbonGroupCurrentView => 'Current View';

  @override
  String get ribbonSort => 'Sort';

  @override
  String get ribbonZoom => 'Zoom';

  @override
  String get ribbonGroupProfile => 'Profile';

  @override
  String get ribbonImportExport => 'Import/Export';

  @override
  String get ribbonGroupApplication => 'Application';

  @override
  String get ribbonGroupDraft => 'Draft';

  @override
  String get ribbonGroupRespond => 'Respond';

  @override
  String get ribbonGroupDelete => 'Delete';

  @override
  String get ribbonGroupTags => 'Tags';

  @override
  String get ribbonFollowUp => 'Follow Up';

  @override
  String get ribbonSynchronize => 'Sync';

  @override
  String get folderShowSubfolders => 'Show subfolders';

  @override
  String get folderHideSubfolders => 'Hide subfolders';

  @override
  String messageListCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return '$_temp0';
  }

  @override
  String messageListCountOfTotal(int shown, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$shown of $total items',
      one: '$shown of $total item',
    );
    return '$_temp0';
  }

  @override
  String get messageFilterAll => 'All';

  @override
  String get messageFilterUnread => 'Unread';

  @override
  String get messageSortByDate => 'By Date';

  @override
  String get messageFilterMenu => 'Sort and filter';

  @override
  String get messageFilterAllMessages => 'All messages';

  @override
  String get messageFilterUnreadOnly => 'Unread only';

  @override
  String get messageFilterFlaggedOnly => 'Flagged only';

  @override
  String get messageListEmpty => 'No messages found';

  @override
  String get messageLoadingOlder => 'Loading older messages…';

  @override
  String get messageLoadOlder => 'Load older messages';

  @override
  String get messageEditDraft => 'Edit Draft';

  @override
  String get messageOpen => 'Open';

  @override
  String get messageReply => 'Reply';

  @override
  String get messageReplyAll => 'Reply All';

  @override
  String get messageForward => 'Forward';

  @override
  String get messageMarkRead => 'Mark as Read';

  @override
  String get messageMarkUnread => 'Mark as Unread';

  @override
  String get messageClearFlag => 'Clear Flag';

  @override
  String get messageFlagForFollowUp => 'Flag for Follow Up';

  @override
  String get messageArchive => 'Archive';

  @override
  String get messageMove => 'Move';

  @override
  String get messageNotJunk => 'Not Junk';

  @override
  String get messageMarkJunk => 'Mark as Junk';

  @override
  String get messageDelete => 'Delete';

  @override
  String get messageMoveToTrash => 'Move to Trash';

  @override
  String messageQuoteHeader(String sender, String email, String subject) {
    return '--- Original Message ---\nFrom: $sender <$email>\nSubject: $subject';
  }

  @override
  String mailPersonalAccountSender(String address) {
    return 'Personal account <$address>';
  }

  @override
  String get mailPromptCancel => 'Cancel';

  @override
  String get mailPromptSave => 'Save';

  @override
  String get readingNoDisplayableRemoteImages =>
      'The server copy contains no external images that can be displayed.';

  @override
  String get readingNoMessageSelected => 'No message selected';

  @override
  String get readingImapDraftSynced =>
      'IMAP draft · Editable locally and synced';

  @override
  String get readingLocalDraftPending => 'Local draft · IMAP sync pending';

  @override
  String get readingServerDraft =>
      'Server draft · Remote parts protect the message from incomplete editing';

  @override
  String get readingSafeHtmlImagesLoaded =>
      'Safe HTML view · External images loaded for this message · Scripts blocked';

  @override
  String get readingSafeHtmlImagesBlocked =>
      'Safe HTML view · External images and scripts are blocked';

  @override
  String get readingSafeHtmlContentBlocked =>
      'Safe HTML view · Scripts and external content are blocked';

  @override
  String get readingLoadImages => 'Load images';

  @override
  String get readingReloadContent => 'Reload content';

  @override
  String get readingOnlyRemoteImages =>
      'This message contains no text that can be displayed locally. It may consist only of external images.';

  @override
  String get readingNoLocalText =>
      'No displayable text is stored locally for this message. The content can be reloaded from the mail server.';

  @override
  String readingExternalLinkNotOpened(String url) {
    return 'External link was not opened automatically: $url';
  }

  @override
  String readingAttachmentDetails(String type, String size) {
    return '$type · $size';
  }

  @override
  String readingAttachmentDetailsOnServer(String type, String size) {
    return '$type · $size · On server';
  }

  @override
  String get readingSaveAs => 'Save as…';

  @override
  String get readingDownloadAndSave => 'Download from server and save…';

  @override
  String get readingAttachmentPending =>
      'The attachment is on the mail server but not yet available locally. Sync again or check the size limit.';

  @override
  String readingDraftTo(String recipients) {
    return 'To: $recipients';
  }

  @override
  String get readingNoRecipientYet => 'No recipient yet';

  @override
  String readingSenderToMe(String email) {
    return '$email  ·  to me';
  }

  @override
  String get readingMoreActions => 'More actions';

  @override
  String statusMailCounts(int items, int unread) {
    return 'Items: $items · Unread: $unread';
  }

  @override
  String statusMailCountsPending(int items, int unread, int pending) {
    return 'Items: $items · Unread: $unread · $pending pending';
  }

  @override
  String statusSyncRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Syncing · $count messages left',
      one: 'Syncing · 1 message left',
    );
    return '$_temp0';
  }

  @override
  String get statusSyncRunning => 'Syncing…';

  @override
  String get statusOfflineLocalData => 'Offline · local data';

  @override
  String get statusAllFoldersAvailable => 'All folders are available';

  @override
  String statusZoom(int percent) {
    return '$percent%';
  }

  @override
  String get statusLocalOfflineMode => 'Local offline mode';

  @override
  String get statusLocalOnlineMode => 'Local online mode';
}
