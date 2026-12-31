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
  String get allInboxes => 'All Inboxes';

  @override
  String get unreadEmails => 'Unread Mail';

  @override
  String get followUp => 'For Follow Up';

  @override
  String get accountMenu => 'Account menu';

  @override
  String get accountReorderHint => 'Drag to rearrange the accounts';

  @override
  String get accountMoveUp => 'Move up';

  @override
  String get accountMoveDown => 'Move down';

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
  String get accountSetupStoredSource => 'Saved';

  @override
  String get accountSetupIdentityAndPasswordRequired =>
      'Please enter an account name, a valid email address, and a password.';

  @override
  String get accountSetupIdentityRequired =>
      'Please enter an account name and a valid email address.';

  @override
  String get accountSetupServerFieldsRequired =>
      'Please fill in all server fields and enter valid ports between 1 and 65535.';

  @override
  String accountSetupDetectingProvider(String address) {
    return 'Detecting the provider for $address…';
  }

  @override
  String accountSetupDetectionFailed(String error) {
    return 'Automatic detection was not possible. Please enter the server settings manually.\n\n$error';
  }

  @override
  String accountSetupOpeningBrowser(String provider) {
    return 'Opening $provider in your browser… Closed the window? Click “Cancel sign-in” and start again.';
  }

  @override
  String get accountSetupOAuthTestUnavailable =>
      'The OAuth connection test is not available.';

  @override
  String get accountSetupSignedInCheckingMailbox =>
      'Signed in. Checking mailbox access…';

  @override
  String get accountSetupSignedInCheckingServers =>
      'Signed in. Checking incoming and outgoing mail…';

  @override
  String accountSetupProviderConnected(String provider) {
    return '$provider connected successfully.';
  }

  @override
  String get accountSetupSignInCancelled => 'Sign-in canceled.';

  @override
  String accountSetupSignInFailed(String error) {
    return 'Sign-in failed: $error';
  }

  @override
  String get accountSetupNoServersFound =>
      'No server settings were found for this address. Please enter the servers manually.';

  @override
  String accountSetupCheckingHosts(String imapHost, String smtpHost) {
    return 'Checking $imapHost and $smtpHost…';
  }

  @override
  String get accountSetupConnectionVerified =>
      'Connection verified successfully.';

  @override
  String accountSetupDetectedServersRejected(String error) {
    return 'The detected servers did not accept the sign-in. Please check your password or enter the servers manually.\n\n$error';
  }

  @override
  String get accountSetupCheckingServers =>
      'Checking incoming and outgoing mail…';

  @override
  String accountSetupConnectionFailed(String error) {
    return 'Connection failed: $error';
  }

  @override
  String get accountSetupEditTitle => 'Edit Account';

  @override
  String get accountSetupAddTitle => 'Add Email Account';

  @override
  String get accountSetupCancel => 'Cancel';

  @override
  String get accountSetupContinue => 'Next';

  @override
  String get accountSetupBack => 'Back';

  @override
  String get accountSetupSignInAndTest => 'Sign in and test';

  @override
  String get accountSetupTestConnection => 'Test connection';

  @override
  String get accountSetupSave => 'Save';

  @override
  String get accountSetupAddAccount => 'Add account';

  @override
  String get accountSetupIdentityIntro =>
      'Enter your email address. MAICENTA detects the right way to connect and suggests it. You can change the choice at any time.';

  @override
  String get accountSetupAccountName => 'Account name (shown only in MAICENTA)';

  @override
  String get accountSetupSenderName =>
      'Your name (shown to recipients as the sender)';

  @override
  String get accountSetupEmailAddress => 'Email address';

  @override
  String get accountSetupAdvanced => 'Advanced';

  @override
  String get accountSetupEditServersManually => 'Edit servers manually';

  @override
  String get accountSetupSignInWithMicrosoft => 'Sign in with Microsoft';

  @override
  String get accountSetupSignInWithGoogle => 'Sign in with Google';

  @override
  String get accountSetupCancelSignIn => 'Cancel sign-in';

  @override
  String get accountSetupSignInAgain => 'Sign in again in browser';

  @override
  String get accountSetupOAuthEditHint =>
      'Sign-in opens your system browser. MAICENTA never sees your password; it only stores the access tokens in your encrypted profile.';

  @override
  String get accountSetupOAuthAddHint =>
      'Sign-in opens your system browser. After you confirm, MAICENTA checks access and adds the account. MAICENTA never sees your password; it only stores the access tokens in your encrypted profile.';

  @override
  String get accountSetupMailboxPassword => 'Password for your mailbox';

  @override
  String accountSetupDetectedServers(
    String imapHost,
    String smtpHost,
    String source,
  ) {
    return 'Incoming $imapHost, outgoing $smtpHost ($source). Your password is only sent to these servers and stored in your encrypted profile.';
  }

  @override
  String get accountSetupPasswordOrAppPassword => 'Password or app password';

  @override
  String get accountSetupKeepPasswordHint =>
      'When editing, you can leave the password blank to keep the saved one.';

  @override
  String get accountSetupIncomingImap => 'Incoming mail (IMAP)';

  @override
  String get accountSetupImapUsername => 'IMAP username';

  @override
  String get accountSetupOutgoingSmtp => 'Outgoing mail (SMTP)';

  @override
  String get accountSetupSmtpUsername => 'SMTP username';

  @override
  String get accountSetupRecommended => 'Recommended';

  @override
  String get accountSetupServer => 'Server';

  @override
  String get accountSetupPort => 'Port';

  @override
  String get accountSetupSecurity => 'Security';

  @override
  String get mailDataYesterday => 'Yesterday';

  @override
  String mailDataShortDate(String day, String month, String year) {
    return '$day/$month/$year';
  }

  @override
  String oauthMailAccessNotGranted(String provider) {
    return 'You did not allow MAICENTA to access your $provider email. Sign in again and tick the email access box on the sign-in page before you continue.';
  }

  @override
  String get reauthenticationTitle => 'Sign-in required';

  @override
  String reauthenticationMessage(String account) {
    return 'Access to “$account” was revoked or has expired. Sign in again so MAICENTA can fetch and send mail again.';
  }

  @override
  String reauthenticationPasswordMessage(String account) {
    return 'The mail server of “$account” rejected the password several times. If you changed it or the provider asks for a new app password, sign in again so MAICENTA can fetch and send mail again.';
  }

  @override
  String reauthenticationShort(String account) {
    return '“$account”: Please sign in again, access was revoked or has expired.';
  }

  @override
  String get reauthenticationSignIn => 'Sign in again';

  @override
  String get reauthenticationLater => 'Later';

  @override
  String get oauthSignInCancelled => 'Sign-in was canceled.';

  @override
  String oauthMissingClientId(String provider, String defineName) {
    return 'This build doesn\'t include an OAuth app ID for $provider yet. Official builds include the MAICENTA registration; for your own build, run with --dart-define=$defineName=<Client-ID>.';
  }

  @override
  String oauthMissingClientSecret(String provider) {
    return 'This build doesn\'t include a client secret for $provider. For your own build, run with --dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET=<Secret>.';
  }

  @override
  String get oauthInvalidRedirectUri =>
      'The OAuth redirect URI isn\'t valid for this app.';

  @override
  String oauthInvalidCallback(String returned, String expected) {
    return 'The OAuth response used an invalid redirect ($returned instead of $expected).';
  }

  @override
  String get oauthBrowserLaunchFailed =>
      'Couldn\'t open the browser to sign in.';

  @override
  String get oauthInvalidState =>
      'The OAuth response had an invalid state value.';

  @override
  String get oauthMissingAuthorizationCode =>
      'The OAuth provider didn\'t return an authorization code.';

  @override
  String get oauthTokenExchangeRejected =>
      'The OAuth provider rejected the token exchange.';

  @override
  String get oauthIncompleteTokens =>
      'The OAuth provider didn\'t return a complete, renewable set of tokens.';

  @override
  String get oauthBrowserTimeout =>
      'Sign-in in the browser wasn\'t completed in time.';

  @override
  String get oauthCompletionCancelled =>
      'Sign-in was canceled. You can close this window and return to MAICENTA.';

  @override
  String get oauthCompletionSucceeded =>
      'Sign-in complete. You can close this window and return to MAICENTA.';

  @override
  String get setupDetectionMicrosoftImapTitle =>
      'Microsoft 365 classic (IMAP/SMTP)';

  @override
  String get setupDetectionImapPasswordTitle => 'Mail server with password';

  @override
  String get setupDetectionManualTitle => 'Enter server settings manually';

  @override
  String get setupDetectionExchangeOnPremisesTitle =>
      'On-premises Exchange server detected';

  @override
  String get setupDetectionMicrosoftGraphDescription =>
      'Sign in with your Microsoft account in the browser. Works even if your organization has turned off classic mail access.';

  @override
  String get setupDetectionMicrosoftImapDescription =>
      'Sign in with your Microsoft account and get mail over the classic mail protocols. Only needed if the recommended option isn\'t enabled.';

  @override
  String get setupDetectionGoogleDescription =>
      'Sign in with your Google account in the browser. No app password needed.';

  @override
  String get setupDetectionImapPasswordDescription =>
      'The servers were detected automatically. You sign in with the password of your mailbox.';

  @override
  String get setupDetectionManualDescription =>
      'For special cases or when automatic detection found nothing.';

  @override
  String get setupDetectionExchangeOnPremisesDescription =>
      'This version doesn\'t support on-premises Exchange servers yet. Ask your administrator for IMAP access.';

  @override
  String get setupDetectionMicrosoftGraphTechnical =>
      'OAuth 2.0 with PKCE, Microsoft Graph API (Mail.ReadWrite, Mail.Send, Calendars.ReadWrite, Contacts.ReadWrite, Tasks.ReadWrite). Calendars, contacts, and To Do lists come along automatically. No push notifications; periodic sync.';

  @override
  String get setupDetectionMicrosoftImapTechnical =>
      'OAuth 2.0 with PKCE, IMAP and SMTP with XOAUTH2 via outlook.office365.com and smtp.office365.com.';

  @override
  String get setupDetectionGoogleTechnical =>
      'OAuth 2.0 with PKCE, IMAP and SMTP with XOAUTH2 via imap.gmail.com and smtp.gmail.com.';

  @override
  String get setupDetectionImapPasswordTechnical =>
      'IMAP and SMTP with password. Servers from domain autoconfiguration, DNS, or the provider database.';

  @override
  String get setupDetectionManualTechnical =>
      'IMAP and SMTP with password, servers entered manually.';

  @override
  String get setupDetectionExchangeOnPremisesTechnical =>
      'Found DNS record _autodiscover._tcp. EWS isn\'t supported.';

  @override
  String setupDetectionStoredSetup(String method) {
    return 'Saved setup: $method';
  }

  @override
  String get setupDetectionMicrosoftAccountDetected =>
      'Microsoft account detected.';

  @override
  String setupDetectionMicrosoft365Domain(String domain) {
    return 'The domain $domain is registered with Microsoft 365.';
  }

  @override
  String get setupDetectionGoogleAccountDetected => 'Google account detected.';

  @override
  String get setupDetectionGoogleAppPasswordNeeded =>
      'Google account detected. Gmail connects with an app password: turn on 2-Step Verification in your Google account, create an app password, and enter it below as the password.';

  @override
  String get accountSetupCreateGoogleAppPassword =>
      'Create an app password at Google';

  @override
  String setupDetectionServerSettingsFound(String domain, String source) {
    return 'Found server settings for $domain ($source).';
  }

  @override
  String setupDetectionNoProviderDetected(String domain) {
    return 'No provider was detected automatically for $domain.';
  }

  @override
  String get setupDetectionGoogleDefaultServers => 'Google default servers';

  @override
  String get autodiscoveryInvalidEmail => 'The email address is invalid.';

  @override
  String get autodiscoveryInvalidDomain => 'The email domain is invalid.';

  @override
  String get autodiscoverySourceDomainAutoconfig => 'Domain autoconfiguration';

  @override
  String get autodiscoverySourceProviderDatabase => 'Provider database';

  @override
  String get autodiscoverySourceKnownProvider => 'Known provider';

  @override
  String get autodiscoverySourceStandardHostNames => 'Standard host names';

  @override
  String get autodiscoverySourceMxHint => 'DNS MX hint';

  @override
  String autodiscoverySourceMailHost(String provider) {
    return 'Mail host $provider (MX record)';
  }

  @override
  String get mailTitleAppModules => 'MAICENTA modules';

  @override
  String get mailTitleLogo => 'MAICENTA logo';

  @override
  String get mailSyncAllFolders => 'Sync all folders';

  @override
  String get mailSearchHint =>
      'Search subjects, people, content, and attachments';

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
  String get paneResizeTooltip =>
      'Drag to change the width · Double-click: default width';

  @override
  String get folderAddFavorite => 'Add to favorites';

  @override
  String get folderRemoveFavorite => 'Remove from favorites';

  @override
  String get folderMarkAllRead => 'Mark all as read';

  @override
  String get folderEmpty => 'Empty folder';

  @override
  String get folderNew => 'New folder';

  @override
  String get folderRename => 'Rename';

  @override
  String get folderDelete => 'Delete folder';

  @override
  String shellEmptyFolderTitle(String folder) {
    return 'Empty “$folder”?';
  }

  @override
  String shellEmptyFolderLocalMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count messages will be deleted permanently. This cannot be undone.',
      one: '1 message will be deleted permanently. This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String shellEmptyFolderRemoteMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count messages will be deleted permanently, on the server as well with the next sync. This cannot be undone.',
      one:
          '1 message will be deleted permanently, on the server as well with the next sync. This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get shellEmptyFolderGraphMessage =>
      'Only messages already stored on this device in this folder are included. With the next sync they will also be permanently deleted from the server if they are still in this folder. This cannot be undone.';

  @override
  String shellFolderAlreadyEmpty(String folder) {
    return '“$folder” is already empty.';
  }

  @override
  String shellFolderEmptied(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages were deleted from “$folder”.',
      one: '1 message was deleted from “$folder”.',
    );
    return '$_temp0';
  }

  @override
  String shellFolderEmptiedWithKept(int count, String folder, int kept) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count messages were deleted from “$folder”; $kept stay until their changes reach the server.',
      one:
          '1 message was deleted from “$folder”; $kept stay until their changes reach the server.',
    );
    return '$_temp0';
  }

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
  String get messageFilterMenu => 'Sort and filter';

  @override
  String get messageFilterAllMessages => 'All messages';

  @override
  String get messageFilterUnreadOnly => 'Unread only';

  @override
  String get messageFilterFlaggedOnly => 'Flagged only';

  @override
  String get messageListFirstSync =>
      'Loading your mail …\nThe newest messages appear in a moment.';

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
  String get messageAnsweredMark => 'Replied';

  @override
  String get messageForwardedMark => 'Forwarded';

  @override
  String conversationTitle(int count) {
    return 'Conversation ($count)';
  }

  @override
  String get conversationShow =>
      'Show earlier and later messages of this conversation';

  @override
  String get conversationHide => 'Hide conversation';

  @override
  String get conversationCurrent => 'This message';

  @override
  String get conversationOpen => 'Open in its own window';

  @override
  String messageOriginTooltip(String account, String folder) {
    return 'Account: $account\nFolder: $folder';
  }

  @override
  String messageOriginAccountTooltip(String account) {
    return 'Account: $account';
  }

  @override
  String mailLinkInvalid(String url) {
    return 'Invalid link: $url';
  }

  @override
  String mailLinkBlocked(String url) {
    return 'This kind of link is not opened for your safety: $url';
  }

  @override
  String mailLinkNotOpened(String url) {
    return 'The link could not be opened: $url';
  }

  @override
  String get mailLinkOpen => 'Open Link';

  @override
  String get mailLinkCopy => 'Copy Link';

  @override
  String get mailLinkCopyAddress => 'Copy Email Address';

  @override
  String get mailLinkCopied => 'Link copied';

  @override
  String get mailLinkAddressCopied => 'Email address copied';

  @override
  String get attachmentOpen => 'Open';

  @override
  String get attachmentDownloadAndOpen => 'Download and open';

  @override
  String get attachmentMoreActions => 'More actions';

  @override
  String get attachmentNotOpened => 'Attachment could not be opened';

  @override
  String attachmentNoViewer(String fileName) {
    return 'No app is set up to open “$fileName”. Save the file with the arrow next to it.';
  }

  @override
  String get attachmentBlockedTitle => 'Attachment not opened';

  @override
  String attachmentBlockedMessage(String fileName) {
    return '“$fileName” can run programs when opened, so it is not opened directly. If you trust the sender, save the file with the arrow next to it.';
  }

  @override
  String get linkedTextEdit => 'Edit';

  @override
  String get advancedSearchOpen =>
      'Advanced search: filter by sender, recipient, subject, time or attachment';

  @override
  String get advancedSearchTitle => 'Advanced search';

  @override
  String get advancedSearchWords => 'Words';

  @override
  String get advancedSearchWordsHint =>
      'Searched everywhere, best matches first';

  @override
  String get advancedSearchFrom => 'From';

  @override
  String get advancedSearchFromHint => 'Name, address or @domain.com';

  @override
  String get advancedSearchTo => 'To';

  @override
  String get advancedSearchToHint => 'Name or address of a recipient';

  @override
  String get advancedSearchSubject => 'Subject contains';

  @override
  String get advancedSearchText => 'Text contains';

  @override
  String get advancedSearchSince => 'Received from';

  @override
  String get advancedSearchUntil => 'Received until';

  @override
  String get advancedSearchPickDate => 'Choose date';

  @override
  String get advancedSearchClearDate => 'Remove date';

  @override
  String get advancedSearchAttachments => 'Only mail with attachments';

  @override
  String get advancedSearchSyntax =>
      'Tip: filters can be typed into the search field too, such as from:anna subject:invoice since:2025-01-01 has:attachment';

  @override
  String get advancedSearchReset => 'Reset';

  @override
  String get advancedSearchSubmit => 'Search';

  @override
  String get searchScopeCurrentFolder => 'Current Folder';

  @override
  String get searchScopeCurrentFolderHint => 'Only the selected folder';

  @override
  String get searchScopeSubfolders => 'Subfolders';

  @override
  String get searchScopeSubfoldersHint =>
      'The selected folder and every folder below it';

  @override
  String get searchScopeCurrentMailbox => 'Current Mailbox';

  @override
  String get searchScopeCurrentMailboxHint => 'All folders of the account';

  @override
  String get searchScopeAllMailboxes => 'All Mailboxes';

  @override
  String get searchScopeAllMailboxesHint =>
      'All accounts with all their folders';

  @override
  String searchScopeTooltip(String scope) {
    return 'Search in: $scope';
  }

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
  String get messageDeleteForGood => 'Delete permanently';

  @override
  String get shellDeleteForGoodTitle => 'Delete permanently?';

  @override
  String shellDeleteForGoodLocalMessage(String subject) {
    return '“$subject” will be deleted permanently. This cannot be undone.';
  }

  @override
  String shellDeleteForGoodRemoteMessage(String subject) {
    return '“$subject” will be deleted permanently, on the server as well with the next sync. This cannot be undone.';
  }

  @override
  String shellDeletedForGood(String subject) {
    return '“$subject” was deleted permanently.';
  }

  @override
  String get shellDeleteForGoodKept =>
      'The draft is still waiting to sync with the server and can only be deleted afterwards.';

  @override
  String get messageQuoteTitle => '--- Original Message ---';

  @override
  String get messageQuoteDate => 'Date';

  @override
  String get messageQuoteSubject => 'Subject';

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
      'Server draft · MAICENTA downloads it completely when you edit it';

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
  String get readingMessageWithoutText => 'This message has no text.';

  @override
  String get readingOnlyRemoteImages =>
      'This message contains no text that can be displayed locally. It may consist only of external images.';

  @override
  String get readingNoLocalText =>
      'No displayable text is stored locally for this message. The content can be reloaded from the mail server.';

  @override
  String get readingLoadingContent =>
      'Loading the content from the mail server…';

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
  String readingSenderTo(String email, String recipients) {
    return '$email  ·  to $recipients';
  }

  @override
  String readingRecipientMe(String address) {
    return 'me ($address)';
  }

  @override
  String get readingRecipientsUnknown => 'unknown recipients';

  @override
  String get readingRecipientsShow => 'Show all recipients';

  @override
  String get readingRecipientsHide => 'Hide recipients';

  @override
  String get readingAddressFrom => 'From';

  @override
  String get readingAddressTo => 'To';

  @override
  String get readingAddressCc => 'Cc';

  @override
  String get readingAddressBcc => 'Bcc';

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
  String get statusDisconnected => 'No connection';

  @override
  String get connectionMissingTitle => 'No connection';

  @override
  String get connectionMissingMessage =>
      'MAICENTA cannot reach your servers right now. Your accounts, mail and appointments stay stored, and you do not need to sign in again. MAICENTA synchronizes by itself once the connection is back.';

  @override
  String get connectionInterceptedMessage =>
      'This network does not let MAICENTA through to your servers. On public Wi-Fi, open the browser and sign in to the network there. Your data stays stored; MAICENTA then synchronizes by itself.';

  @override
  String get statusLocalOfflineMode => 'Local offline mode';

  @override
  String get statusLocalOnlineMode => 'Local online mode';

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
  String get shellForwardLoadingAttachments =>
      'Loading attachments for the forward …';

  @override
  String shellForwardAttachmentsMissing(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attachments could not be added: $names',
      one: 'One attachment could not be added: $names',
    );
    return '$_temp0';
  }

  @override
  String get shellDraftNotEditableTitle => 'Draft can\'t be edited';

  @override
  String get shellDraftNotEditableMessage =>
      'Text or attachments of this draft are only on the server. Once you are online again, MAICENTA downloads it completely when you edit it.';

  @override
  String get shellFormattingSimplified =>
      'The editor cannot take over images from the web and tables. They were simplified or left out.';

  @override
  String get shellDraftPreparing =>
      'Downloading the complete draft from the server…';

  @override
  String shellDraftPrepareFailed(String error) {
    return 'The draft stays read-only so that nothing is lost while editing.\n\n$error';
  }

  @override
  String get shellUndo => 'Undo';

  @override
  String shellMoveUndone(String subject) {
    return '“$subject” is back in its previous folder.';
  }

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
    return 'Your accounts were synchronized. The following came up:\n\n$warnings';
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
  String get shellSortRelevance => 'Relevance (best matches first)';

  @override
  String get shellSortReceived => 'Date received';

  @override
  String get shellSortSender => 'From';

  @override
  String get shellSortSubject => 'Subject';

  @override
  String get shellSortSize => 'Size (largest first)';

  @override
  String get messageSortMenu => 'Change sort order';

  @override
  String get messageSizeUnknown =>
      'Size not known yet – it is determined during the next synchronization';

  @override
  String messageSizeTooltip(String size) {
    return 'Size on the server: $size';
  }

  @override
  String get largestMessagesMenu => 'Show largest emails';

  @override
  String largestMessagesTitle(String account) {
    return 'Largest emails · $account';
  }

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
  String get composeSuggestionRemove => 'Remove from suggestions';

  @override
  String get composeSuggestionContact => 'From your contacts';

  @override
  String get composeSuggestionRecent => 'You wrote to this address before';

  @override
  String get composeSuggestionsLabel => 'Recipient suggestions';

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
  String composeOpenAttachment(String fileName) {
    return 'Open “$fileName”';
  }

  @override
  String composeAttachmentNoViewer(String fileName) {
    return 'No app is set up to open “$fileName”.';
  }

  @override
  String composeAttachmentBlocked(String fileName) {
    return '“$fileName” can run programs when opened, so it is not opened from the mail.';
  }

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
  String get composeImageNotSent => 'Web image';

  @override
  String get composeImageNotSentHint =>
      'Images from the web aren\'t sent. Copy the image itself to insert it.';

  @override
  String get composeInsertImage => 'Picture';

  @override
  String get composeInsertImageConfirm => 'Insert';

  @override
  String get composeImageFiles => 'Images';

  @override
  String get composeImageUnsupported =>
      'Only PNG, JPEG, and GIF images can be inserted into the text.';

  @override
  String get composeImageTooLarge =>
      'The image is larger than 10 MiB and wasn\'t inserted.';

  @override
  String get composeTooManyImages =>
      'A message can contain at most 20 images in its text.';

  @override
  String get composeImagesTooLarge =>
      'Attachments and images can\'t exceed 18 MiB in total.';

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

  @override
  String get datesMonday => 'Monday';

  @override
  String get datesTuesday => 'Tuesday';

  @override
  String get datesWednesday => 'Wednesday';

  @override
  String get datesThursday => 'Thursday';

  @override
  String get datesFriday => 'Friday';

  @override
  String get datesSaturday => 'Saturday';

  @override
  String get datesSunday => 'Sunday';

  @override
  String get datesMondayShort => 'Mon';

  @override
  String get datesTuesdayShort => 'Tue';

  @override
  String get datesWednesdayShort => 'Wed';

  @override
  String get datesThursdayShort => 'Thu';

  @override
  String get datesFridayShort => 'Fri';

  @override
  String get datesSaturdayShort => 'Sat';

  @override
  String get datesSundayShort => 'Sun';

  @override
  String get datesJanuary => 'January';

  @override
  String get datesFebruary => 'February';

  @override
  String get datesMarch => 'March';

  @override
  String get datesApril => 'April';

  @override
  String get datesMay => 'May';

  @override
  String get datesJune => 'June';

  @override
  String get datesJuly => 'July';

  @override
  String get datesAugust => 'August';

  @override
  String get datesSeptember => 'September';

  @override
  String get datesOctober => 'October';

  @override
  String get datesNovember => 'November';

  @override
  String get datesDecember => 'December';

  @override
  String datesShortDate(String day, String month, String year) {
    return '$day/$month/$year';
  }

  @override
  String datesDateTime(String date, String time) {
    return '$date $time';
  }

  @override
  String datesLongDate(String weekday, String day, String month, String year) {
    return '$weekday, $day $month $year';
  }

  @override
  String datesMediumDate(String day, String month, String year) {
    return '$day $month $year';
  }

  @override
  String datesMonthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String get datesToday => 'Today';

  @override
  String get datesTomorrow => 'Tomorrow';

  @override
  String get datesYesterday => 'Yesterday';

  @override
  String get datesDateHint => 'DD/MM/YYYY';

  @override
  String get datesPickDate => 'Choose date';

  @override
  String get datesDateRequired => 'Please enter a date.';

  @override
  String get datesDateFormatError => 'Format: DD/MM/YYYY';

  @override
  String get datesTimeHint => 'HH:MM';

  @override
  String get datesPickTime => 'Choose time';

  @override
  String get datesTimeRequired => 'Please enter a time.';

  @override
  String get datesTimeFormatError => 'Format: HH:MM';

  @override
  String get calendarViewDay => 'Day';

  @override
  String get calendarViewWorkWeek => 'Work Week';

  @override
  String get calendarViewWeek => 'Week';

  @override
  String get calendarViewMonth => 'Month';

  @override
  String calendarRangeSameMonth(
    String startDay,
    String endDay,
    String month,
    String year,
  ) {
    return '$startDay – $endDay $month $year';
  }

  @override
  String calendarRangeSameYear(
    String startDay,
    String startMonth,
    String endDay,
    String endMonth,
    String year,
  ) {
    return '$startDay $startMonth – $endDay $endMonth $year';
  }

  @override
  String calendarRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get calendarPreviousMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarPrevious => 'Back';

  @override
  String get calendarNext => 'Forward';

  @override
  String calendarDayHeader(String weekday, String day) {
    return '$weekday $day';
  }

  @override
  String get calendarAllDayRow => 'all day';

  @override
  String calendarMoreEvents(int count) {
    return '+$count more';
  }

  @override
  String get eventEditTitle => 'Edit Event';

  @override
  String get eventNewTitle => 'New Event';

  @override
  String get eventDeleteOccurrence => 'This occurrence only';

  @override
  String get eventDeleteSeries => 'Entire series';

  @override
  String get eventDelete => 'Delete';

  @override
  String get eventCancel => 'Cancel';

  @override
  String get eventSave => 'Save';

  @override
  String get eventDeleteSeriesTitle => 'Delete entire series?';

  @override
  String get eventDeleteTitle => 'Delete event?';

  @override
  String eventDeleteSeriesMessage(String title) {
    return '“$title” and all of its occurrences will be removed.';
  }

  @override
  String eventDeleteMessage(String title) {
    return '“$title” will be permanently deleted.';
  }

  @override
  String get eventDeleteOccurrenceTitle => 'Delete this occurrence only?';

  @override
  String eventDeleteOccurrenceMessage(String date) {
    return 'The occurrence on $date will be removed from the series; all other occurrences remain.';
  }

  @override
  String get eventEndBeforeStart => 'The end must be after the start.';

  @override
  String get eventWeekdayRequired => 'Please choose at least one weekday.';

  @override
  String get eventSeriesEndRequired =>
      'Please enter an end date for the series.';

  @override
  String get eventSubject => 'Title';

  @override
  String get eventSubjectRequired => 'Please enter a title.';

  @override
  String get eventLocation => 'Location';

  @override
  String get eventCalendar => 'Calendar';

  @override
  String get eventPersonalCalendar => 'Personal calendar';

  @override
  String get eventAllDay => 'All-day event';

  @override
  String get eventStart => 'Start';

  @override
  String get eventTime => 'Time';

  @override
  String get eventEnd => 'End';

  @override
  String get eventReminder => 'Reminder';

  @override
  String get eventDescription => 'Description';

  @override
  String get eventJoinMeeting => 'Join';

  @override
  String eventJoinMeetingTooltip(String service) {
    return 'Join $service meeting';
  }

  @override
  String get eventJoinMeetingFailed => 'The meeting link could not be opened.';

  @override
  String get eventRepeat => 'Repeat';

  @override
  String get eventRepeatEvery => 'Every';

  @override
  String eventRepeatUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String get eventNumberRequired => 'Number from 1';

  @override
  String get eventRepeatEnd => 'Ends';

  @override
  String get eventRepeatEndNever => 'Never';

  @override
  String get eventRepeatEndOnDate => 'On date';

  @override
  String get eventRepeatEndAfterCount => 'After occurrences';

  @override
  String get eventRepeatUntil => 'Until';

  @override
  String get eventRepeatCount => 'Occurrences';

  @override
  String get recurrenceNone => 'Does not repeat';

  @override
  String get recurrenceDaily => 'Daily';

  @override
  String get recurrenceWeekly => 'Weekly';

  @override
  String get recurrenceMonthly => 'Monthly';

  @override
  String get recurrenceYearly => 'Yearly';

  @override
  String recurrenceEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Daily',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Weekly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
      one: 'Monthly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count years',
      one: 'Yearly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceOnWeekdays(String rule, String weekdays) {
    return '$rule on $weekdays';
  }

  @override
  String recurrenceUntil(String rule, String date) {
    return '$rule until $date';
  }

  @override
  String recurrenceCount(String rule, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$rule, $count times',
      one: '$rule, once',
    );
    return '$_temp0';
  }

  @override
  String reminderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Reminders',
      one: '1 Reminder',
    );
    return '$_temp0';
  }

  @override
  String get reminderSnoozeTooltip => 'Remind again';

  @override
  String reminderSnoozeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind me in $count minutes',
      one: 'Remind me in 1 minute',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind me in $count hours',
      one: 'Remind me in 1 hour',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind me in $count days',
      one: 'Remind me in 1 day',
    );
    return '$_temp0';
  }

  @override
  String get reminderDueNow => 'Due now';

  @override
  String reminderDueMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due $count minutes ago',
      one: 'Due 1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String reminderDueHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due $count hours ago',
      one: 'Due 1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String reminderDueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due $count days ago',
      one: 'Due 1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get reminderLater => 'Snooze';

  @override
  String get reminderDismiss => 'Dismiss';

  @override
  String get reminderHideAll => 'Hide';

  @override
  String get reminderDismissAll => 'Dismiss All';

  @override
  String get notificationOpen => 'Open';

  @override
  String get itemsPriorityLow => 'Low';

  @override
  String get itemsPriorityNormal => 'Normal';

  @override
  String get itemsPriorityHigh => 'High';

  @override
  String get itemsStatusNotStarted => 'Not Started';

  @override
  String get itemsStatusInProgress => 'In Progress';

  @override
  String get itemsStatusWaiting => 'Waiting on someone else';

  @override
  String get itemsStatusDeferred => 'Deferred';

  @override
  String get itemsStatusCompleted => 'Completed';

  @override
  String get itemsContactWork => 'Work';

  @override
  String get itemsContactHome => 'Home';

  @override
  String get itemsContactMobile => 'Mobile';

  @override
  String get itemsContactFax => 'Fax';

  @override
  String get itemsContactOther => 'Other';

  @override
  String get itemsCollectionCalendar => 'Calendar';

  @override
  String get itemsCollectionTaskList => 'Task list';

  @override
  String get itemsCollectionAddressBook => 'Address book';

  @override
  String get itemsReminderNone => 'None';

  @override
  String get itemsReminderAtStart => 'At start time';

  @override
  String itemsReminderMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes before',
      one: '1 minute before',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours before',
      one: '1 hour before',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days before',
      one: '1 day before',
    );
    return '$_temp0';
  }

  @override
  String get itemsAllDay => 'All day';

  @override
  String get itemsDueNoDate => 'No date';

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
  String get tasksTopics => 'TOPICS';

  @override
  String get tasksTopicsEmpty =>
      'No topics yet. Give a task a topic when you edit it, such as House or Tax.';

  @override
  String get tasksTopicNone => 'No topic';

  @override
  String get tasksTopicShowAll => 'Show all topics';

  @override
  String tasksTopicTooltip(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open tasks',
      one: '1 open task',
    );
    return '$name: $_temp0';
  }

  @override
  String tasksTopicFilterBy(String name) {
    return 'Show tasks about “$name”';
  }

  @override
  String get tasksByDue => 'Due date';

  @override
  String get tasksByTopic => 'Topic';

  @override
  String get tasksByStart => 'Start';

  @override
  String get tasksGroupByNothing => 'No groups';

  @override
  String get tasksGroupMenu => 'Group tasks';

  @override
  String tasksGroupedBy(String value) {
    return 'Grouped: $value';
  }

  @override
  String tasksGroupPriority(String priority) {
    return 'Priority: $priority';
  }

  @override
  String get tasksSortMenu => 'Sort tasks';

  @override
  String tasksSortedBy(String value) {
    return 'Sorted: $value';
  }

  @override
  String get tasksSortForward => 'Normal order';

  @override
  String get tasksSortBackward => 'Reverse the order';

  @override
  String get taskTopics => 'Topics';

  @override
  String get taskTopicsHint => 'Type a topic, several with commas';

  @override
  String get taskTopicAdd => 'Add topic';

  @override
  String taskTopicAddNamed(String name) {
    return 'Add “$name”';
  }

  @override
  String taskTopicRemove(String name) {
    return 'Remove “$name”';
  }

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

  @override
  String get mailBodyShowLight => 'Show mail on a light background';

  @override
  String get mailBodyShowDark => 'Show mail on a dark background';

  @override
  String get ribbonGroupAppearance => 'Appearance';

  @override
  String get ribbonDarkMode => 'Dark Mode';

  @override
  String get ribbonLightMode => 'Light Mode';

  @override
  String get shortcutKeyControl => 'Ctrl';

  @override
  String get shortcutKeyShift => 'Shift';

  @override
  String get shortcutKeyDelete => 'Del';

  @override
  String get shortcutKeyInsert => 'Ins';

  @override
  String get spacesAll => 'All';

  @override
  String get spacesSwitcherTooltip =>
      'Switch space: shows only this space\'s accounts';

  @override
  String get spacesManage => 'Manage spaces…';

  @override
  String get spacesDialogTitle => 'Spaces';

  @override
  String get spacesDialogIntro =>
      'A space shows only the accounts you assign to it: their mail, calendars, tasks and contacts. All accounts keep syncing, and everything stays in your profile, including exports.';

  @override
  String get spacesAdd => 'New space';

  @override
  String get spacesDefaultName => 'New space';

  @override
  String get spacesName => 'Name';

  @override
  String get spacesColor => 'Color';

  @override
  String get spacesAccounts => 'Accounts in this space';

  @override
  String get spacesDelete => 'Delete space';

  @override
  String get spacesEmpty =>
      'No spaces yet. Create, for example, “Work” and “Private”.';

  @override
  String get spacesNoAccounts => 'No accounts connected yet.';

  @override
  String get spacesKindMail => 'Email';

  @override
  String get spacesKindDav => 'Calendars and contacts';

  @override
  String get spacesKindLocal =>
      'Local folders, personal calendar, tasks and contacts';

  @override
  String get spacesNameRequired => 'Every space needs a name.';

  @override
  String get spacesSaved => 'Spaces saved.';

  @override
  String get spacesEmptyView =>
      'This space has no accounts. Assign accounts under “Manage spaces”.';

  @override
  String calendarAccessConnect(String account) {
    return '$account: connect calendars, contacts and tasks';
  }

  @override
  String get calendarAccessTooltip =>
      'Sign in once more so MAICENTA may synchronize the calendars, contacts, and tasks of this Microsoft account.';

  @override
  String get rulesTitle => 'Rules';

  @override
  String get rulesIntro =>
      'Rules run on new mail in the inbox whenever MAICENTA synchronizes. Use “Run now” for older mail.';

  @override
  String get rulesAdd => 'New rule';

  @override
  String get rulesEmpty => 'No rules yet.\nCreate a new rule on the left.';

  @override
  String get rulesDefaultName => 'New rule';

  @override
  String get rulesName => 'Name';

  @override
  String get rulesAccount => 'Account';

  @override
  String get rulesAllAccounts => 'All accounts';

  @override
  String get rulesEnabled => 'Rule enabled';

  @override
  String get rulesConditions => 'When all of these conditions match';

  @override
  String get rulesNoConditions =>
      'Without a condition the rule applies to every new mail.';

  @override
  String get rulesExceptions => 'Except when any of these match';

  @override
  String get rulesNoExceptions => 'No exceptions.';

  @override
  String get rulesActions => 'Then';

  @override
  String get rulesNoActions => 'No action yet.';

  @override
  String get rulesAddCondition => 'Add condition';

  @override
  String get rulesAddException => 'Add exception';

  @override
  String get rulesAddAction => 'Add action';

  @override
  String get rulesStopProcessing => 'Stop processing more rules';

  @override
  String get rulesRemove => 'Remove';

  @override
  String get rulesDelete => 'Delete rule';

  @override
  String get rulesMoveUp => 'Run earlier';

  @override
  String get rulesMoveDown => 'Run later';

  @override
  String get rulesRunNow => 'Save and run now…';

  @override
  String get rulesValuesHint => 'Type a value, Enter adds it';

  @override
  String get rulesAddressesHint => 'Type an address, Enter adds it';

  @override
  String get rulesFieldSender => 'Sender';

  @override
  String get rulesFieldRecipients => 'Recipients (To/Cc)';

  @override
  String get rulesFieldSubject => 'Subject';

  @override
  String get rulesFieldBody => 'Message text';

  @override
  String get rulesFieldSubjectOrBody => 'Subject or message text';

  @override
  String get rulesMatchContains => 'contains';

  @override
  String get rulesMatchWord => 'contains the word';

  @override
  String get rulesMatchEquals => 'is exactly';

  @override
  String get rulesConditionAttachment => 'Has an attachment';

  @override
  String get rulesConditionToMe => 'Sent to me (To/Cc)';

  @override
  String get rulesConditionOnlyToMe => 'Sent only to me';

  @override
  String get rulesConditionLargerThan => 'Larger than';

  @override
  String get rulesKilobytes => 'KB';

  @override
  String get rulesActionMove => 'Move to folder';

  @override
  String get rulesActionDelete => 'Delete (move to trash)';

  @override
  String get rulesActionForward => 'Forward to';

  @override
  String get rulesActionMarkRead => 'Mark as read';

  @override
  String get rulesActionFlag => 'Flag for follow-up';

  @override
  String get rulesChooseFolder => 'Choose folder';

  @override
  String get rulesMoveNeedsAccount => 'Moving needs a rule for one account.';

  @override
  String get rulesProblemName => 'Give the rule a name.';

  @override
  String get rulesProblemNoAction => 'Add at least one action.';

  @override
  String get rulesProblemEmptyValue =>
      'Every text condition needs at least one value.';

  @override
  String get rulesProblemSize => 'Enter a size above 0 KB.';

  @override
  String get rulesProblemMoveNeedsAccount =>
      'Moving only works in a rule for one account.';

  @override
  String get rulesProblemMoveTarget => 'Choose the target folder.';

  @override
  String get rulesProblemForwardAddress =>
      'Enter valid addresses to forward to.';

  @override
  String rulesRunTitle(String name) {
    return 'Run rule “$name”';
  }

  @override
  String get rulesRunIntro =>
      'The rule runs over every mail in the folder, older ones too. Changes reach the server with the next sync.';

  @override
  String get rulesRunFolder => 'Folder';

  @override
  String get rulesRunCounting => 'Counting matching mail…';

  @override
  String rulesRunMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mails match.',
      one: '1 mail matches.',
      zero: 'No mail in this folder matches.',
    );
    return '$_temp0';
  }

  @override
  String get rulesRunForwardWarning => 'Matching mail is forwarded as well.';

  @override
  String get rulesRunApply => 'Apply';

  @override
  String rulesRunDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rule applied to $count mails',
      one: 'Rule applied to 1 mail',
    );
    return '$_temp0';
  }

  @override
  String rulesRunFailed(String error) {
    return 'The rule could not run: $error';
  }

  @override
  String rulesFromSender(String sender) {
    return 'Mail from $sender';
  }

  @override
  String get ribbonRules => 'Rules';

  @override
  String get ribbonGroupMove => 'Move';

  @override
  String get messageCreateRule => 'Create rule…';

  @override
  String get accountsOffline => 'Available offline';

  @override
  String accountsOfflineSummary(String period) {
    return 'Offline: $period';
  }

  @override
  String get accountsOfflineSaved =>
      'Offline setting saved. The download runs in the background.';

  @override
  String get accountsOfflineNotSavedTitle => 'Offline setting not saved';

  @override
  String accountsOfflineNotSavedMessage(String error) {
    return 'The setting could not be saved: $error';
  }

  @override
  String offlineDialogTitle(String account) {
    return 'Available offline · $account';
  }

  @override
  String get offlineDialogIntro =>
      'MAICENTA downloads the text of every mail from this period to this device, newest first, so you can read it without a connection.';

  @override
  String get offlinePeriodOneMonth => '1 month';

  @override
  String get offlinePeriodThreeMonths => '3 months';

  @override
  String get offlinePeriodTwelveMonths => '12 months';

  @override
  String get offlinePeriodAll => 'All';

  @override
  String get offlinePeriodOneMonthTooltip => 'Mail from the last 31 days';

  @override
  String get offlinePeriodThreeMonthsTooltip =>
      'Mail from the last three months';

  @override
  String get offlinePeriodTwelveMonthsTooltip => 'Mail from the last year';

  @override
  String get offlinePeriodAllTooltip =>
      'Every mail of the account, however old';

  @override
  String get offlineAttachments => 'Download attachments too';

  @override
  String get offlineAttachmentsHint =>
      'Takes considerably more storage. Without it, attachments are downloaded when you open them.';

  @override
  String get offlineKeepsDownloads =>
      'What is already downloaded stays stored, even if you shorten the period.';

  @override
  String statusOfflineDownloadRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Offline download · $count items left',
      one: 'Offline download · 1 item left',
    );
    return '$_temp0';
  }

  @override
  String get searchServerRunning => 'Searching older mail on the server…';

  @override
  String searchServerMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more matches on the server',
      one: '1 more match on the server',
    );
    return '$_temp0';
  }

  @override
  String get searchServerLoadMore => 'Load';

  @override
  String get searchServerLoadMoreTooltip =>
      'Downloads the next matches from the server so they appear here';

  @override
  String get optionsAiAccess => 'AI access';

  @override
  String get optionsAiAccessSubtitle =>
      'Let Claude, ChatGPT and other AI apps read mail';

  @override
  String get aiAccessIntro =>
      'AI apps such as Claude, ChatGPT or Codex can use the accounts and tasks you share here through the Model Context Protocol (MCP). For each account you can also let them mark mail, move mail and write drafts. They can never send mail or delete it for good.';

  @override
  String get aiAccessEnable => 'Allow AI access';

  @override
  String get aiAccessEnableSubtitle => 'On this device only';

  @override
  String get aiAccessStatusOff => 'Off';

  @override
  String aiAccessStatusRunning(String endpoint) {
    return 'Ready at $endpoint';
  }

  @override
  String aiAccessStatusFailed(String error) {
    return 'Not started: $error';
  }

  @override
  String get aiAccessWarning =>
      'What the AI reads goes to its provider, such as Anthropic or OpenAI. Mail can contain instructions meant to trick an AI, so allow changes to mail and tasks only where you need them. You always send drafts yourself.';

  @override
  String get aiAccessAccounts => 'Shared accounts';

  @override
  String get aiAccessNoAccounts =>
      'No account shared yet: the AI sees no mail.';

  @override
  String get aiAccessConnection => 'Connection';

  @override
  String get aiAccessPort => 'Port';

  @override
  String get aiAccessPortInvalid => 'Choose a port from 1024 to 65535';

  @override
  String get aiAccessToken => 'Token';

  @override
  String get aiAccessShowToken => 'Show token';

  @override
  String get aiAccessHideToken => 'Hide token';

  @override
  String get aiAccessCopyToken => 'Copy token';

  @override
  String get aiAccessRenewToken => 'New token';

  @override
  String get aiAccessRenewTokenTooltip =>
      'Replaces the token. AI apps with the old token lose access until you give them the new one.';

  @override
  String get aiAccessCopied => 'Copied';

  @override
  String get aiAccessSetup => 'Set up';

  @override
  String get aiAccessSetupCodex =>
      'ChatGPT desktop app and Codex: add to ~/.codex/config.toml.';

  @override
  String get aiAccessSetupClaudeCode => 'Claude Code: run in a terminal.';

  @override
  String get aiAccessSetupClaudeDesktop =>
      'Claude Desktop: add to claude_desktop_config.json. Needs Node.js.';

  @override
  String get aiAccessCopySetup => 'Copy';

  @override
  String get aiAccessSetupHint =>
      'MAICENTA has to be open while the AI works. What the AI changes shows right away and reaches the server with the next synchronization. After changing rights, reconnect the AI so it sees the new tools.';

  @override
  String get aiAccessLog => 'Log';

  @override
  String get aiAccessLogEmpty => 'No access yet.';

  @override
  String get aiAccessLogRefresh => 'Refresh log';

  @override
  String get aiAccessLogClear => 'Clear log';

  @override
  String get aiAccessToolListAccounts => 'Listed accounts';

  @override
  String get aiAccessToolListFolders => 'Listed folders';

  @override
  String get aiAccessToolListMessages => 'Listed a folder';

  @override
  String get aiAccessToolSearch => 'Searched';

  @override
  String get aiAccessToolRead => 'Read a mail';

  @override
  String get aiAccessToolReadAttachment => 'Opened an attachment';

  @override
  String aiAccessResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get aiAccessRightRead => 'Read';

  @override
  String get aiAccessRightReadTooltip =>
      'The AI sees the folders and mail of this account, including attachments.';

  @override
  String get aiAccessRightMark => 'Status';

  @override
  String get aiAccessRightMarkTooltip => 'Mark mail read or unread and flag it';

  @override
  String get aiAccessRightMove => 'Move';

  @override
  String get aiAccessRightMoveTooltip =>
      'Move mail into other folders of the account, the trash included';

  @override
  String get aiAccessRightDrafts => 'Drafts';

  @override
  String get aiAccessRightDraftsTooltip =>
      'Write drafts, also with attachments. Only you can send them.';

  @override
  String get aiAccessRightNeedsRead => 'Allow reading first';

  @override
  String get aiAccessFetch =>
      'Fetch missing mail text and attachments from the server';

  @override
  String get aiAccessFetchSubtitle =>
      'Only while MAICENTA is online. Otherwise the AI reads only what is stored locally.';

  @override
  String get aiAccessToolMark => 'Status changed';

  @override
  String get aiAccessToolMove => 'Moved to';

  @override
  String get aiAccessToolDraft => 'Draft written';

  @override
  String get aiAccessToolAttachment => 'Attachment prepared';

  @override
  String aiAccessMails(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mails',
      one: '1 mail',
    );
    return '$_temp0';
  }

  @override
  String get aiAccessTasks => 'Tasks';

  @override
  String get aiAccessTasksOff => 'Off';

  @override
  String get aiAccessTasksOffHint => 'The AI sees no tasks.';

  @override
  String get aiAccessTasksRead => 'Read';

  @override
  String get aiAccessTasksReadHint =>
      'The AI sees your tasks, lists and topics but cannot change anything.';

  @override
  String get aiAccessTasksEdit => 'Edit';

  @override
  String get aiAccessTasksEditHint =>
      'The AI can read, create, change and complete tasks but not delete them.';

  @override
  String get aiAccessTasksDelete => 'Also delete';

  @override
  String get aiAccessTasksDeleteHint =>
      'The AI can delete tasks as well. Deleted tasks cannot be restored.';

  @override
  String get aiAccessToolTaskLists => 'Listed task lists';

  @override
  String get aiAccessToolTasks => 'Listed tasks';

  @override
  String get aiAccessToolReadTask => 'Read a task';

  @override
  String get aiAccessToolCreateTask => 'Task created';

  @override
  String get aiAccessToolUpdateTask => 'Task changed';

  @override
  String get aiAccessToolDeleteTask => 'Task deleted';

  @override
  String get aiAccessDisconnect => 'Disconnect now';

  @override
  String get aiAccessDisconnectTooltip =>
      'Turns the AI access off. Connected AI apps lose it at once.';

  @override
  String aiAccessSaveFailed(String error) {
    return 'Not saved: $error';
  }

  @override
  String get windowMinimize => 'Minimize';

  @override
  String get windowMaximize => 'Maximize';

  @override
  String get windowRestore => 'Restore down';

  @override
  String get windowClose => 'Close';

  @override
  String windowShow(String title) {
    return 'Show $title again';
  }
}
