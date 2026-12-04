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
  String get startupLogoLabel => 'MAICENTA logo';

  @override
  String get startupFailedTitle => 'MAICENTA could not be started';

  @override
  String get startupFailedExplanation =>
      'The local profile database or the Rust core could not be opened.';

  @override
  String get startupDownloadCurrentVersion => 'Download current version';

  @override
  String shellSearchFailed(String error) {
    return 'The local profile search failed: $error';
  }

  @override
  String get shellSearchIncludesContent =>
      'Locally stored message text and attachment names are now searched as well.';

  @override
  String get shellContentNotAvailableOffline =>
      'The content of this cataloged message is not available locally yet.';

  @override
  String get shellLoadingContent =>
      'Securely loading message content from the IMAP server…';

  @override
  String get shellMessageRemovedOnServer =>
      'The message has since been removed from the IMAP server and was deleted from the local catalog.';

  @override
  String get shellContentUnavailableTitle => 'Message content unavailable';

  @override
  String shellContentUnavailableMessage(String error) {
    return 'The metadata remains searchable. The content could not be loaded from the IMAP server.\n\n$error';
  }

  @override
  String shellLoadOlderFailed(String error) {
    return 'Older messages could not be loaded: $error';
  }

  @override
  String get shellDraftsOpenWithEdit => 'Drafts open with “Edit draft”.';

  @override
  String get shellDraftCannotBeForwarded => 'A draft can\'t be forwarded.';

  @override
  String get shellDraftNotEditableTitle => 'Draft can\'t be edited locally';

  @override
  String get shellDraftNotEditableMessage =>
      'This IMAP draft contains parts that are not available locally yet. It stays read-only so that no attachment on the server is lost while editing.';

  @override
  String get shellOfflineSavedAsDraft =>
      'Offline mode: The message will be saved as a local draft.';

  @override
  String get shellSmtpSendFailedTitle => 'SMTP sending failed';

  @override
  String shellSmtpSendFailedMessage(String error) {
    return 'The message was not filed as sent.\n\n$error';
  }

  @override
  String get shellEmptyMessage => '(Empty message)';

  @override
  String get shellSenderMe => 'Me';

  @override
  String get shellSenderDraft => 'Draft';

  @override
  String get shellTimeNow => 'Now';

  @override
  String get shellSentViaSmtp =>
      'The message was sent via SMTP and filed locally.';

  @override
  String get shellSentLocally => 'The message was filed locally in “Sent”.';

  @override
  String get shellDraftSavedQueued =>
      'The draft was saved locally and queued for IMAP.';

  @override
  String get shellDraftSavedLocally => 'The draft was saved locally.';

  @override
  String get shellDraftSavedImap =>
      'The draft was saved locally and in the IMAP account.';

  @override
  String shellOldImapDraftRemoved(String notice) {
    return '$notice The old IMAP draft was removed.';
  }

  @override
  String shellImapWarning(String notice, String warning) {
    return '$notice IMAP: $warning';
  }

  @override
  String shellImapRetryLater(String notice, String error) {
    return '$notice IMAP sync will be retried later: $error';
  }

  @override
  String shellMessageMovedToFolder(String subject, String folder) {
    return '“$subject” was moved to “$folder”.';
  }

  @override
  String get shellFolderFallback => 'Folder';

  @override
  String get shellMoveAcrossAccounts =>
      'Messages can currently only be moved within the same account.';

  @override
  String shellMessageArchived(String subject) {
    return '“$subject” was archived.';
  }

  @override
  String shellMessageTrashed(String subject) {
    return '“$subject” was moved to Trash.';
  }

  @override
  String shellMessageMarkedJunk(String subject) {
    return '“$subject” was marked as junk.';
  }

  @override
  String shellMessageMarkedNotJunk(String subject) {
    return '“$subject” was marked as not junk.';
  }

  @override
  String get shellNoMatchingImapFolder =>
      'No matching IMAP folder is available for this account.';

  @override
  String get shellNoMessageSelected => 'No message selected.';

  @override
  String get shellFlagRemoved => 'Flag removed.';

  @override
  String get shellMessageFlagged => 'Message flagged.';

  @override
  String shellMarkedAllRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages were marked as read.',
      one: '1 message was marked as read.',
    );
    return '$_temp0';
  }

  @override
  String get shellAccountRemovalInProgress =>
      'An account is being removed. You can sync again afterward.';

  @override
  String get shellSyncAlreadyRunning => 'Sync is already running.';

  @override
  String get shellOfflineSyncUnavailable =>
      'Offline mode is on: Local data is available.';

  @override
  String get shellSetUpAccountFirst => 'Please set up an account first.';

  @override
  String get shellSyncRunning => 'Syncing…';

  @override
  String get shellCatalogStalled =>
      'The message catalog is not making further progress right now. It will be retried at the next sync.';

  @override
  String shellCatalogContinues(int remaining) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other:
          'The search catalog continues in the background: $remaining messages left.',
      one: 'The search catalog continues in the background: 1 message left.',
    );
    return '$_temp0';
  }

  @override
  String shellDavSummary(int uploaded, int downloaded, int removed) {
    return 'Calendars and contacts: $uploaded sent, $downloaded received, $removed removed.';
  }

  @override
  String shellCatalogSummary(int catalogued, int delta, int full, int qresync) {
    String _temp0 = intl.Intl.pluralLogic(
      catalogued,
      locale: localeName,
      other:
          '$catalogued messages are cataloged locally ($delta delta, $full full reconciliation, $qresync QRESYNC).',
      one:
          '1 message is cataloged locally ($delta delta, $full full reconciliation, $qresync QRESYNC).',
    );
    return '$_temp0';
  }

  @override
  String get shellSyncCompletedTitle => 'Sync complete';

  @override
  String shellSyncCompletedWarnings(String warnings) {
    return 'The available accounts were updated. Notes on the search catalog, content, or individual accounts:\n\n$warnings';
  }

  @override
  String get shellSyncFailedTitle => 'Sync failed';

  @override
  String shellSyncFailedMessage(String error) {
    return 'Local data remains available.\n\n$error';
  }

  @override
  String get shellOfflineEnabled => 'Offline mode turned on.';

  @override
  String get shellOnlinePrepared => 'Online mode ready.';

  @override
  String shellSortNotice(String label) {
    return 'Sort by: $label';
  }

  @override
  String get shellSortReceived => 'Date received';

  @override
  String get shellSortSender => 'From';

  @override
  String get shellSortSubject => 'Subject';

  @override
  String shellReadingZoom(int percent) {
    return 'Reading zoom: $percent%';
  }

  @override
  String get shellNewFolderTitle => 'New folder';

  @override
  String get shellFolderNameLabel => 'Folder name';

  @override
  String get shellVirtualFavoritesNoRename =>
      'Virtual favorites can\'t be renamed.';

  @override
  String get shellOnlyOwnFoldersRename =>
      'Only local folders you created can be renamed.';

  @override
  String get shellRenameFolderTitle => 'Rename folder';

  @override
  String get shellNewNameLabel => 'New name';

  @override
  String get shellOnlyOwnFoldersDelete =>
      'Only local folders you created can be deleted.';

  @override
  String get shellLocalFolderDeleted =>
      'The local folder was deleted; its messages are now in the Inbox.';

  @override
  String get shellEventSaved => 'The event was saved.';

  @override
  String get shellEventDeleted => 'The event was deleted.';
}
