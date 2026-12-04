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
  String get mailDataYesterday => 'Yesterday';

  @override
  String mailDataShortDate(String day, String month) {
    return '$month/$day';
  }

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
      'OAuth 2.0 with PKCE, Microsoft Graph API (Mail.ReadWrite, Mail.Send). No push notifications; periodic sync.';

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
      'Google account detected. This version can\'t sign in to Google in the browser yet: create an app password in your Google account settings and use it as the password here.';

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
}
