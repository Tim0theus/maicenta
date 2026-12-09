/// Public OAuth client identifiers shipped with MAICENTA.
///
/// MAICENTA is a native public client: it authenticates with Authorization
/// Code + PKCE and never holds a client secret, so these identifiers are not
/// confidential. They identify the MAICENTA app registration to the identity
/// provider the same way Thunderbird or Outlook identify themselves, and let a
/// user sign in without creating their own app registration.
///
/// A `--dart-define` of the same name overrides a built-in value, which keeps
/// forks and development builds independent from the project registration.
///
/// Microsoft: one multi-tenant registration in Microsoft Entra ID ("Accounts
/// in any organizational directory and personal Microsoft accounts") with the
/// redirect URIs `com.maicenta.app://oauth2redirect` and
/// `http://localhost:43821/oauth2redirect`, public client flows enabled, and
/// the delegated permissions `Mail.ReadWrite`, `Mail.Send`,
/// `Calendars.ReadWrite`, `Contacts.ReadWrite`, `Tasks.ReadWrite`,
/// `offline_access`, `openid`, `profile`, `email` (Microsoft Graph) plus
/// `IMAP.AccessAsUser.All` and `SMTP.Send` (Office 365 Exchange Online).
/// Both Microsoft providers share this registration.
///
/// Google: one "Desktop app" OAuth client in the Google Cloud project
/// `maicenta` with the scopes `openid`, `email`, and `https://mail.google.com/`
/// (required for IMAP/SMTP with XOAUTH2). Desktop clients redirect to a
/// loopback address on any port, so MAICENTA receives the Google redirect on
/// `http://127.0.0.1:<random port>/` on every desktop platform.
///
/// An empty value means no project registration is available yet; the
/// account dialog then explains how to pass a client ID for development.
library;

/// Application (client) ID of the MAICENTA registration in Microsoft Entra ID.
const String builtInMicrosoftOAuthClientId =
    'f54ff26f-b4e1-4e32-80a2-e196c8952496';

/// OAuth client ID of the MAICENTA project in Google Cloud.
const String builtInGoogleOAuthClientId =
    '887440680033-hjj57c6aloj11tshja1oo6clhak57231.apps.googleusercontent.com';

/// Client secret of the Google desktop client.
///
/// Google issues a secret for every desktop client and requires it in token
/// requests even with PKCE, but does not treat it as confidential for
/// installed apps (RFC 8252, section 8.5). It is still kept out of the
/// repository, and Google sign-in is offered only in builds that carry it.
/// Release builds do not: the Gmail scope is restricted and needs a paid
/// annual security assessment for public apps, so released builds connect
/// Gmail with an app password. Development builds pass
/// `--dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET=<secret>`.
const String builtInGoogleOAuthClientSecret = String.fromEnvironment(
  'MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET',
);
