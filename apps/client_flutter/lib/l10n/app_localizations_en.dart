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
  String get accountSetupAccountName => 'Account name';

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
}
