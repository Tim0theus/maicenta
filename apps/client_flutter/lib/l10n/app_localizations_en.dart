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
  String get workspaceTaskCreated => 'Task created.';

  @override
  String get workspaceTaskDeleted => 'Task deleted.';

  @override
  String get workspaceDeleteTaskTitle => 'Delete task?';

  @override
  String workspaceDeletedPermanently(String name) {
    return '“$name” will be permanently deleted.';
  }

  @override
  String get workspaceContactSaved => 'Contact saved.';

  @override
  String get workspaceContactDeleted => 'Contact deleted.';

  @override
  String get workspaceDeleteContactTitle => 'Delete contact?';

  @override
  String get workspaceCancel => 'Cancel';

  @override
  String get workspaceDelete => 'Delete';

  @override
  String get workspaceClose => 'Close';

  @override
  String get workspaceSave => 'Save';

  @override
  String workspaceReminderAllDay(String date) {
    return 'All day on $date';
  }

  @override
  String workspaceReminderStarts(String dateTime) {
    return 'Starts: $dateTime';
  }

  @override
  String get workspaceReminderNoDueDate => 'Task without a due date';

  @override
  String workspaceReminderDue(String date) {
    return 'Due $date';
  }

  @override
  String get workspaceUpdatesOffline =>
      'Updates are not checked in offline mode.';

  @override
  String get workspaceUpToDate => 'MAICENTA is up to date.';

  @override
  String get workspaceUpdateCheckFailedTitle => 'Update check failed';

  @override
  String workspaceUpdateCheckFailedMessage(String error) {
    return 'The list of releases could not be retrieved.\n\n$error';
  }

  @override
  String get workspaceChangeNotSavedTitle => 'Change not saved';

  @override
  String workspaceChangeNotSavedMessage(String error) {
    return 'The local database could not save the change.\n\n$error';
  }

  @override
  String workspaceAttachmentSaved(String fileName) {
    return '“$fileName” was saved.';
  }

  @override
  String get workspaceAttachmentNotSaved => 'Attachment could not be saved';

  @override
  String get workspaceModuleCalendar => 'Calendar';

  @override
  String get workspaceModuleTasks => 'Tasks';

  @override
  String get workspaceModuleContacts => 'Contacts';

  @override
  String get workspaceNotificationsTitle => 'Notifications';

  @override
  String get workspaceNotificationsMessage =>
      'No new notifications. The local workspace is ready.';

  @override
  String get workspaceSettingsTitle => 'Settings';

  @override
  String get workspaceSettingsMessage =>
      'Privacy: External email content is blocked. Offline mode can be changed on the “Send/Receive” tab.';

  @override
  String get workspaceAppModulesTitle => 'MAICENTA modules';

  @override
  String get workspaceAppModulesMessage =>
      'Mail, Calendar, Tasks, and Contacts are available in the classic navigation area at the bottom.';

  @override
  String get workspaceSyncStatusTitle => 'Sync status';

  @override
  String get workspaceSyncNoPending => 'No pending server changes.';

  @override
  String workspaceSyncPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count server changes are waiting for the next IMAP sync.',
      one: '1 server change is waiting for the next IMAP sync.',
    );
    return '$_temp0';
  }

  @override
  String get workspaceSyncRunning =>
      'Syncing with the accounts is in progress.';

  @override
  String workspaceSyncCatalogRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Metadata of $count messages is still being cataloged.',
      one: 'Metadata of 1 message is still being cataloged.',
    );
    return '$_temp0';
  }

  @override
  String workspaceSyncLastPass(int delta, int full) {
    String _temp0 = intl.Intl.pluralLogic(
      delta,
      locale: localeName,
      other: '$delta folders',
      one: '1 folder',
    );
    return 'Last sync: $_temp0 by delta, $full as a full sync.';
  }

  @override
  String workspaceSyncQresync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders used QRESYNC for deletion changes.',
      one: '1 folder used QRESYNC for deletion changes.',
    );
    return '$_temp0';
  }

  @override
  String get workspaceMyCalendars => 'MY CALENDARS';

  @override
  String get workspacePersonalCalendar => 'Personal calendar';

  @override
  String get workspaceConnectCalendarAccount => 'Connect calendar account';

  @override
  String get workspaceTaskLists => 'TASK LISTS';

  @override
  String get workspaceAddressBooks => 'ADDRESS BOOKS';

  @override
  String get workspaceMyContacts => 'My contacts';

  @override
  String workspaceCalendarSummary(int events, int today) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events events',
      one: '1 event',
    );
    return '$_temp0 · $today today';
  }

  @override
  String workspaceTasksSummary(int open) {
    String _temp0 = intl.Intl.pluralLogic(
      open,
      locale: localeName,
      other: '$open open tasks',
      one: '1 open task',
    );
    return '$_temp0';
  }

  @override
  String workspaceTasksSummaryOverdue(int open, int overdue) {
    String _temp0 = intl.Intl.pluralLogic(
      open,
      locale: localeName,
      other: '$open open tasks',
      one: '1 open task',
    );
    return '$_temp0 · $overdue overdue';
  }

  @override
  String workspaceContactsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count contacts',
      one: '1 contact',
    );
    return '$_temp0';
  }

  @override
  String get workspaceMoreAppsTitle => 'More apps';

  @override
  String get workspaceMoreAppsMessage =>
      'Notes, Vault, Assistant, and extensions will follow in later roadmap phases.';

  @override
  String get accountsRemoveTitle => 'Remove account?';

  @override
  String accountsRemoveMailMessage(String name) {
    return '“$name” and all locally cached messages of this account will be removed. The messages on the mail server stay unchanged.';
  }

  @override
  String get accountsRemoveConfirm => 'Remove account';

  @override
  String get accountsNotSavedTitle => 'Account not saved';

  @override
  String accountsNotSavedMailMessage(String error) {
    return 'Saving the configuration or the encrypted profile failed.\n\n$error';
  }

  @override
  String get accountsSavedSyncStarts =>
      'Account saved. The first sync is starting.';

  @override
  String accountsNotSavedDavMessage(String error) {
    return 'The server could not be reached, or the encrypted profile did not accept the change.\n\n$error';
  }

  @override
  String get accountsDavSaved =>
      'Account saved. Calendars and contacts are being synced.';

  @override
  String accountsRemoveDavMessage(String name) {
    return '“$name” will be removed along with all locally stored calendars, task lists, and address books of this account. Nothing changes on the server.';
  }

  @override
  String get accountsRemoved => 'Account removed.';

  @override
  String get accountsAliasesNotSavedTitle => 'Sender addresses not saved';

  @override
  String accountsAliasesNotSavedMessage(String error) {
    return 'The encrypted profile could not be updated.\n\n$error';
  }

  @override
  String accountsNoAliasesLeft(String name) {
    return 'No aliases left for $name.';
  }

  @override
  String get accountsAliasesSaved =>
      'Sender addresses saved. Choose them in the “From” field when composing.';

  @override
  String get accountsNotRemovedTitle => 'Account not removed';

  @override
  String accountsNotRemovedMessage(String name, String error) {
    return 'The encrypted profile did not accept the change. “$name” remains set up.\n\n$error';
  }

  @override
  String accountsRemovedFromProfile(String name) {
    return '“$name” and its credentials were removed from the profile.';
  }

  @override
  String get accountsMailSection => 'EMAIL ACCOUNTS';

  @override
  String get accountsNoMailAccount =>
      'No real email account set up yet. Add an IMAP/SMTP account to sync messages.';

  @override
  String accountsAliasCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aliases',
      one: '1 alias',
    );
    return '$_temp0';
  }

  @override
  String get accountsNotSyncedYet => 'Not synced yet';

  @override
  String accountsLastSynced(String dateTime) {
    return 'Last synced: $dateTime';
  }

  @override
  String accountsDavLastSynced(String dateTime) {
    return 'Last synced: $dateTime';
  }

  @override
  String get accountsEdit => 'Edit';

  @override
  String get accountsSenderAddresses => 'Sender addresses';

  @override
  String get accountsRemove => 'Remove';

  @override
  String get accountsDavSection =>
      'CALENDAR AND CONTACT ACCOUNTS (CALDAV/CARDDAV)';

  @override
  String get accountsNoDavAccount =>
      'No calendar or contact account connected yet. A CalDAV/CardDAV account syncs calendars, task lists, and address books in both directions.';

  @override
  String get accountsConnectDav => 'Connect calendar/contacts';

  @override
  String get accountsAddMail => 'Add email account';

  @override
  String get profileTransferTitle => 'Back up or restore profile';

  @override
  String get profileTransferMessage =>
      'A full profile backup contains accounts, messages, attachments, calendars, tasks, contacts, and credentials. It is always encrypted with its own export password.';

  @override
  String get profileImport => 'Import';

  @override
  String get profileCreateBackup => 'Create backup';

  @override
  String get profileFileType => 'MAICENTA profile';

  @override
  String get profileBackupCreatedTitle => 'Profile backup created';

  @override
  String profileBackupCreatedMessage(String path) {
    return 'The full encrypted profile was saved to:\n\n$path\n\nKeep the export password in a separate place. Without it, the backup cannot be restored.';
  }

  @override
  String get profileExportFailed => 'Export failed';

  @override
  String get profileReplaceTitle => 'Replace current profile?';

  @override
  String get profileReplaceMessage =>
      'The selected backup replaces the local profile that is currently open. A rollback copy is kept during the import.';

  @override
  String get profileRestore => 'Restore profile';

  @override
  String get profileRestoredTitle => 'Profile restored';

  @override
  String get profileRestoredMessage =>
      'Accounts, local data, and included credentials were restored from the encrypted backup.';

  @override
  String get profileImportFailed => 'Import failed';

  @override
  String get profileSetExportPassword => 'Set export password';

  @override
  String get profileExportPassword => 'Export password';

  @override
  String get profilePassword => 'Password';

  @override
  String get profilePasswordHelper =>
      'At least 12 characters; cannot be recovered';

  @override
  String get profileRepeatPassword => 'Confirm password';

  @override
  String get profilePasswordTooShort => 'At least 12 characters required';

  @override
  String get profilePasswordsDoNotMatch => 'The passwords do not match';

  @override
  String get profileEncrypt => 'Encrypt';

  @override
  String get profileUnlock => 'Unlock';

  @override
  String get profileLocalTitle => 'Local profile';

  @override
  String get profileNoMailAccount =>
      'No email account set up yet.\n\nAdd an account under File → Account Settings.';

  @override
  String get optionsTitle => 'Options';

  @override
  String get optionsDarkMode => 'Dark mode';

  @override
  String get optionsDarkModeSubtitle => 'Use this appearance for this profile';

  @override
  String get optionsOfflineMode => 'Offline mode';

  @override
  String get optionsOfflineModeSubtitle =>
      'Don\'t open any network connections';

  @override
  String get optionsShowFolderPane => 'Show folder pane';

  @override
  String get optionsShowReadingPane => 'Show reading pane';

  @override
  String get optionsHtmlFilter => 'HTML security filter';

  @override
  String get optionsAlwaysOn => 'Always on';

  @override
  String get optionsAutomaticUpdates => 'Check for updates automatically';

  @override
  String get optionsAutomaticUpdatesSubtitle =>
      'Check the releases on GitHub once a day';

  @override
  String get optionsAutomaticUpdatesUnsupported =>
      'Only available in versions set up with the installer';

  @override
  String get optionsCheckForUpdates => 'Check for updates';

  @override
  String get optionsAbout => 'About MAICENTA';

  @override
  String get optionsAboutSubtitle =>
      'Version, platform, licenses, and bug reports';

  @override
  String get optionsDone => 'Done';
}
