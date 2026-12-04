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
  String get tasksFilterAll => 'All Tasks';

  @override
  String get tasksFilterToday => 'Today';

  @override
  String get tasksFilterOverdue => 'Overdue';

  @override
  String get tasksFilterUpcoming => 'Next 7 Days';

  @override
  String get tasksFilterCompleted => 'Completed';

  @override
  String get tasksGroupOverdue => 'Overdue';

  @override
  String get tasksGroupToday => 'Today';

  @override
  String get tasksGroupTomorrow => 'Tomorrow';

  @override
  String get tasksGroupThisWeek => 'This Week';

  @override
  String get tasksGroupLater => 'Later';

  @override
  String get tasksGroupUndated => 'No Due Date';

  @override
  String get tasksGroupCompleted => 'Completed';

  @override
  String tasksGroupHeading(String group, int count) {
    return '$group ($count)';
  }

  @override
  String tasksOpenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open tasks',
      one: '1 open task',
    );
    return '$_temp0';
  }

  @override
  String get tasksQuickAddHint => 'Type a new task and press Enter';

  @override
  String get tasksQuickAddTooltip => 'Add task';

  @override
  String get tasksEmptyList => 'No tasks in this list.';

  @override
  String get tasksNoneSelected => 'No task selected.';

  @override
  String get taskReopen => 'Reopen';

  @override
  String get taskMarkDone => 'Mark as Completed';

  @override
  String get taskEdit => 'Edit';

  @override
  String get taskDelete => 'Delete';

  @override
  String get taskStatus => 'Status';

  @override
  String get taskPriority => 'Priority';

  @override
  String get taskStartsOn => 'Starts';

  @override
  String get taskDueOn => 'Due';

  @override
  String get taskNoDate => 'No date';

  @override
  String taskDueOverdue(String date) {
    return '$date · overdue';
  }

  @override
  String get taskReminder => 'Reminder';

  @override
  String get taskReminderNone => 'None';

  @override
  String taskReminderDismissed(String dateTime) {
    return '$dateTime · dismissed';
  }

  @override
  String get taskCompletedOn => 'Completed';

  @override
  String get taskNotesHeading => 'NOTES';

  @override
  String get taskNoNotes => 'No notes.';

  @override
  String get taskRangeError => 'The due date can\'t be before the start date.';

  @override
  String get taskDeleteTitle => 'Delete task?';

  @override
  String taskDeleteContent(String title) {
    return '“$title” will be permanently deleted.';
  }

  @override
  String get taskCancel => 'Cancel';

  @override
  String get taskSave => 'Save';

  @override
  String get taskEditTitle => 'Edit Task';

  @override
  String get taskNewTitle => 'New Task';

  @override
  String get taskSubject => 'Subject';

  @override
  String get taskSubjectRequired => 'Please enter a subject.';

  @override
  String get taskList => 'Task list';

  @override
  String get taskListLocal => 'My Tasks (local)';

  @override
  String get taskReminderOn => 'Remind on';

  @override
  String get taskReminderTime => 'Time';

  @override
  String get taskNotes => 'Notes';

  @override
  String get contactsTitle => 'Contacts';

  @override
  String contactsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count contacts',
      one: '1 contact',
    );
    return '$_temp0';
  }

  @override
  String get contactsSearchHint => 'Search contacts';

  @override
  String get contactsEmpty => 'No contacts yet.';

  @override
  String get contactsNoMatches => 'No matches.';

  @override
  String get contactsNoneSelected => 'No contact selected.';

  @override
  String get contactSendMail => 'Send Email';

  @override
  String get contactEdit => 'Edit';

  @override
  String get contactDelete => 'Delete';

  @override
  String get contactSectionEmail => 'EMAIL';

  @override
  String contactSendMailTo(String address) {
    return 'Email $address';
  }

  @override
  String get contactSectionPhone => 'PHONE';

  @override
  String get contactSectionAddress => 'ADDRESS';

  @override
  String get contactSectionMore => 'MORE';

  @override
  String get contactBirthday => 'Birthday';

  @override
  String get contactWebsite => 'Website';

  @override
  String get contactSectionNotes => 'NOTES';

  @override
  String get contactNoNotes => 'No notes.';

  @override
  String get contactDeleteTitle => 'Delete contact?';

  @override
  String contactDeleteContent(String name) {
    return '“$name” will be permanently deleted.';
  }

  @override
  String get contactCancel => 'Cancel';

  @override
  String get contactSave => 'Save';

  @override
  String get contactEditTitle => 'Edit Contact';

  @override
  String get contactNewTitle => 'New Contact';

  @override
  String get contactName => 'Name';

  @override
  String get contactNameRequired => 'Please enter a name.';

  @override
  String get contactCompany => 'Company';

  @override
  String get contactJobTitle => 'Job title';

  @override
  String get contactAddressBook => 'Address book';

  @override
  String get contactAddressBookLocal => 'My Contacts (local)';

  @override
  String get contactEmailAddresses => 'Email addresses';

  @override
  String get contactInvalidEmail => 'Invalid email address';

  @override
  String get contactAddEmail => 'Add email address';

  @override
  String get contactPhoneNumbers => 'Phone numbers';

  @override
  String get contactAddPhone => 'Add phone number';

  @override
  String get contactAddresses => 'Addresses';

  @override
  String get contactAddAddress => 'Add address';

  @override
  String get contactMore => 'More';

  @override
  String get contactNotes => 'Notes';

  @override
  String get contactRemove => 'Remove';

  @override
  String get contactRemoveAddress => 'Remove address';

  @override
  String get contactStreet => 'Street address';

  @override
  String get contactPostalCode => 'ZIP code';

  @override
  String get contactCity => 'City';

  @override
  String get contactCountry => 'Country';

  @override
  String get davEditTitle => 'Edit Calendar and Contacts Account';

  @override
  String get davAddTitle => 'Add Calendar and Contacts Account';

  @override
  String get davCancel => 'Cancel';

  @override
  String get davTestConnection => 'Test Connection';

  @override
  String get davSave => 'Save';

  @override
  String get davIntro =>
      'Connects a CalDAV/CardDAV server such as Nextcloud, iCloud, Posteo, mailbox.org, Synology, or Radicale. The account\'s calendars, task lists, and address books are synchronized in both directions.';

  @override
  String get davAccountName => 'Account name';

  @override
  String get davNameRequired => 'Please enter a name.';

  @override
  String get davServerAddress => 'Server address';

  @override
  String get davServerRequired => 'Please enter the server address.';

  @override
  String get davHttpsOnly => 'Only https:// is supported.';

  @override
  String get davUsername => 'Username';

  @override
  String get davUsernameRequired => 'Please enter the username.';

  @override
  String get davPasswordUnchanged => 'Password (leave empty to keep)';

  @override
  String get davPasswordOrAppPassword => 'Password or app password';

  @override
  String get davPasswordRequired => 'Please enter the password.';

  @override
  String get davTestSuccessEmpty =>
      'Connection successful, but no calendars or address books were found.';

  @override
  String get davTestSuccessFound => 'Connection successful. Found:';

  @override
  String updateDownloadLinkFailed(String link) {
    return 'Couldn\'t open the download link: $link';
  }

  @override
  String get updateTitleReady => 'Update Ready';

  @override
  String get updateTitleFailed => 'Update Failed';

  @override
  String get updateTitleAvailable => 'New Version Available';

  @override
  String updateVersionAvailable(String version, String currentVersion) {
    return 'MAICENTA $version is available. You have $currentVersion installed.';
  }

  @override
  String updateDownloadSize(String size) {
    return 'Download: $size';
  }

  @override
  String get updateReleaseNotes => 'What\'s New';

  @override
  String get updateManualInstallHint =>
      'After the download, quit MAICENTA, open the DMG, and drag the app into the Applications folder to replace the old version. Your profile is kept.';

  @override
  String get updateRestartHint =>
      'MAICENTA restarts to install the update. The new version takes over your profile. For beta versions, export your profile first (File → Import/Export).';

  @override
  String updateDownloading(int progress) {
    return 'Downloading … $progress%';
  }

  @override
  String get updateReadyHint =>
      'The update has been downloaded and verified. Restart now, or install it the next time MAICENTA starts.';

  @override
  String get updateRestarting => 'Restarting MAICENTA …';

  @override
  String get updateUnknownError => 'Unknown error';

  @override
  String get updateSkipVersion => 'Skip This Version';

  @override
  String get updateLater => 'Later';

  @override
  String get updateNow => 'Update Now';

  @override
  String get updateDownload => 'Download';

  @override
  String get updateOnNextStart => 'On Next Start';

  @override
  String get updateRestartNow => 'Restart Now';

  @override
  String get updateClose => 'Close';

  @override
  String get updateRetry => 'Try Again';

  @override
  String get aboutTitle => 'About MAICENTA';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutBeta => 'Beta';

  @override
  String get aboutDescription =>
      'Local, modular workspace for mail, calendar, tasks, and contacts. License: Mozilla Public License 2.0.';

  @override
  String get aboutDiagnosticsHint => 'Please include this line in bug reports:';

  @override
  String get aboutCopyToClipboard => 'Copy to clipboard';

  @override
  String get aboutSourceCode => 'Source code';

  @override
  String get aboutReleases => 'Releases and notes';

  @override
  String get aboutReportIssue => 'Report a bug or suggest an idea';

  @override
  String get aboutReportSecurity => 'Report a security vulnerability privately';

  @override
  String get aboutLicenses => 'Open-Source Licenses';

  @override
  String get aboutClose => 'Close';

  @override
  String get newerProfileTitle => 'Profile Is From a Newer Version';

  @override
  String get newerProfileStartupExplanation =>
      'This profile was last opened with a newer version of MAICENTA and can\'t be read by this version. Your data is unchanged. Install the current version to continue.';

  @override
  String get newerProfileImportExplanation =>
      'This backup was created with a newer version of MAICENTA and can\'t be read by this version. Your current profile is unchanged. Install the current version, then import the backup again.';

  @override
  String newerProfileDetails(int profileSchema, int supportedSchema) {
    return 'Profile schema $profileSchema; this version supports up to schema $supportedSchema.';
  }
}
