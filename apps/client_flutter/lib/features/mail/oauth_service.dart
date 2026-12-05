import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import 'oauth_client_ids.dart';

/// OAuth providers MAICENTA can sign in to.
///
/// `microsoft365` and `microsoftGraph` share the same Microsoft identity
/// platform and app registration but request tokens for different resources:
/// the IMAP/SMTP scopes of Exchange Online versus the Microsoft Graph mail
/// API. A token for one resource cannot be used for the other.
enum MailOAuthProvider { microsoft365, microsoftGraph, google }

extension MailOAuthProviderConfiguration on MailOAuthProvider {
  String get storageName => switch (this) {
    MailOAuthProvider.microsoft365 => 'microsoft365',
    MailOAuthProvider.microsoftGraph => 'microsoft_graph',
    MailOAuthProvider.google => 'google',
  };

  static MailOAuthProvider? fromStorageName(String? value) => switch (value) {
    'microsoft365' => MailOAuthProvider.microsoft365,
    'microsoft_graph' => MailOAuthProvider.microsoftGraph,
    'google' => MailOAuthProvider.google,
    _ => null,
  };

  String get displayName => switch (this) {
    MailOAuthProvider.microsoft365 =>
      'Microsoft 365 / Exchange Online (IMAP/SMTP)',
    MailOAuthProvider.microsoftGraph =>
      'Microsoft 365 / Exchange Online (Graph API)',
    MailOAuthProvider.google => 'Google Workspace / Gmail',
  };

  /// Mail connector the Rust core uses for accounts signed in with this
  /// provider.
  String get mailProvider => switch (this) {
    MailOAuthProvider.microsoftGraph => 'microsoft_graph',
    MailOAuthProvider.microsoft365 || MailOAuthProvider.google => 'imap',
  };

  bool get usesMicrosoftIdentity =>
      this == MailOAuthProvider.microsoft365 ||
      this == MailOAuthProvider.microsoftGraph;

  String get authorizationEndpoint => switch (this) {
    MailOAuthProvider.microsoft365 || MailOAuthProvider.microsoftGraph =>
      'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
    MailOAuthProvider.google => 'https://accounts.google.com/o/oauth2/v2/auth',
  };

  String get tokenEndpoint => switch (this) {
    MailOAuthProvider.microsoft365 || MailOAuthProvider.microsoftGraph =>
      'https://login.microsoftonline.com/common/oauth2/v2.0/token',
    MailOAuthProvider.google => 'https://oauth2.googleapis.com/token',
  };

  List<String> get scopes => switch (this) {
    MailOAuthProvider.microsoft365 => const [
      'openid',
      'profile',
      'email',
      'offline_access',
      'https://outlook.office.com/IMAP.AccessAsUser.All',
      'https://outlook.office.com/SMTP.Send',
    ],
    MailOAuthProvider.microsoftGraph => const [
      'openid',
      'profile',
      'email',
      'offline_access',
      'https://graph.microsoft.com/Mail.ReadWrite',
      'https://graph.microsoft.com/Mail.Send',
      // Calendars, contacts, and To Do lists come along with the account.
      'https://graph.microsoft.com/Calendars.ReadWrite',
      'https://graph.microsoft.com/Contacts.ReadWrite',
      'https://graph.microsoft.com/Tasks.ReadWrite',
    ],
    MailOAuthProvider.google => const [
      'openid',
      'email',
      'https://mail.google.com/',
    ],
  };

  /// Scopes without which the account cannot read or send mail.
  ///
  /// Google lets the user untick the Gmail permission on its consent page
  /// and still finish the sign-in; the token then lacks mail access.
  List<String> get requiredMailScopes => switch (this) {
    MailOAuthProvider.google => const ['https://mail.google.com/'],
    MailOAuthProvider.microsoft365 ||
    MailOAuthProvider.microsoftGraph => const [],
  };

  String get clientIdDefineName => switch (this) {
    MailOAuthProvider.microsoft365 ||
    MailOAuthProvider.microsoftGraph => 'MAICENTA_MICROSOFT_OAUTH_CLIENT_ID',
    MailOAuthProvider.google => 'MAICENTA_GOOGLE_OAUTH_CLIENT_ID',
  };

  /// Client ID compiled into this build.
  ///
  /// A `--dart-define` override wins; otherwise the project's public
  /// registration from `oauth_client_ids.dart` is used.
  String get configuredClientId {
    final override = switch (this) {
      MailOAuthProvider.microsoft365 || MailOAuthProvider.microsoftGraph =>
        const String.fromEnvironment('MAICENTA_MICROSOFT_OAUTH_CLIENT_ID'),
      MailOAuthProvider.google => const String.fromEnvironment(
        'MAICENTA_GOOGLE_OAUTH_CLIENT_ID',
      ),
    };
    if (override.trim().isNotEmpty) return override.trim();
    return switch (this) {
      MailOAuthProvider.microsoft365 ||
      MailOAuthProvider.microsoftGraph => builtInMicrosoftOAuthClientId,
      MailOAuthProvider.google => builtInGoogleOAuthClientId,
    };
  }

  /// Client secret compiled into this build; empty for providers that
  /// accept public clients without one.
  ///
  /// Only Google desktop clients need it (see `oauth_client_ids.dart`).
  String get configuredClientSecret => switch (this) {
    MailOAuthProvider.microsoft365 || MailOAuthProvider.microsoftGraph => '',
    MailOAuthProvider.google => builtInGoogleOAuthClientSecret.trim(),
  };

  /// Whether this build can sign in with this provider at all.
  bool get signInAvailable =>
      configuredClientId.isNotEmpty &&
      (this != MailOAuthProvider.google || configuredClientSecret.isNotEmpty);

  /// Google desktop clients accept only loopback redirects, so Google
  /// sign-in opens the system browser and receives the redirect on a local
  /// port on every platform.
  bool get usesLoopbackRedirect => this == MailOAuthProvider.google;
}

class MailOAuthTokens {
  const MailOAuthTokens({
    required this.provider,
    required this.clientId,
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.tokenEndpoint,
    required this.scopes,
    this.clientSecret,
  });

  final MailOAuthProvider provider;
  final String clientId;

  /// Public client secret used for token refreshes; only Google needs one.
  final String? clientSecret;
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final String tokenEndpoint;
  final String scopes;
}

/// The user stopped a sign-in before the provider redirected back.
class OAuthSignInCancelled implements Exception {
  const OAuthSignInCancelled();

  @override
  String toString() => appL10n.oauthSignInCancelled;
}

/// The user finished the sign-in without allowing access to their mail.
class OAuthMailAccessNotGranted implements Exception {
  const OAuthMailAccessNotGranted(this.provider);

  final MailOAuthProvider provider;

  @override
  String toString() => appL10n.oauthMailAccessNotGranted(provider.displayName);
}

/// Opens [uri] in the system browser; returns whether that worked.
typedef OAuthBrowserLauncher = Future<bool> Function(Uri uri);

Future<bool> _openInSystemBrowser(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class MailOAuthService {
  MailOAuthService({http.Client? client, OAuthBrowserLauncher? openBrowser})
    : _client = client ?? http.Client(),
      _openBrowser = openBrowser ?? _openInSystemBrowser;

  static const _configuredRedirectUri = String.fromEnvironment(
    'MAICENTA_OAUTH_REDIRECT_URI',
  );

  /// Redirect for Microsoft sign-in; Google uses [LoopbackRedirectReceiver].
  static String get redirectUri {
    if (_configuredRedirectUri.isNotEmpty) return _configuredRedirectUri;
    if (Platform.isWindows || Platform.isLinux) {
      return 'http://localhost:43821/oauth2redirect';
    }
    return 'com.maicenta.app://oauth2redirect';
  }

  final http.Client _client;
  final OAuthBrowserLauncher _openBrowser;

  /// The authorization address the browser opens, for tests.
  @visibleForTesting
  static Uri authorizationUriFor({
    required MailOAuthProvider provider,
    required String loginHint,
  }) => _AuthorizationRequest(
    provider: provider,
    clientId: 'test-client',
    redirectUri: 'http://127.0.0.1:1/',
    loginHint: loginHint,
  ).authorizationUri;

  /// Completing [cancelled] stops a sign-in that still waits for the
  /// browser and makes this throw [OAuthSignInCancelled].
  Future<MailOAuthTokens> authorize({
    required MailOAuthProvider provider,
    required String loginHint,
    Future<void>? cancelled,
  }) async {
    final clientId = provider.configuredClientId.trim();
    if (clientId.isEmpty) {
      final defineName = provider.clientIdDefineName;
      throw StateError(
        appL10n.oauthMissingClientId(provider.displayName, defineName),
      );
    }

    final clientSecret = provider.configuredClientSecret;
    if (provider == MailOAuthProvider.google && clientSecret.isEmpty) {
      throw StateError(appL10n.oauthMissingClientSecret(provider.displayName));
    }
    if (provider.usesLoopbackRedirect) {
      return _authorizeWithLoopback(
        provider: provider,
        loginHint: loginHint,
        clientId: clientId,
        clientSecret: clientSecret,
        cancelled: cancelled,
      );
    }

    final callback = Uri.parse(redirectUri);
    final loopbackCallback =
        callback.scheme == 'http' &&
        (callback.host == 'localhost' || callback.host == '127.0.0.1') &&
        callback.hasPort;
    if (callback.scheme.isEmpty ||
        (callback.scheme == 'http' && !loopbackCallback)) {
      throw StateError(appL10n.oauthInvalidRedirectUri);
    }
    final request = _AuthorizationRequest(
      provider: provider,
      clientId: clientId,
      redirectUri: redirectUri,
      loginHint: loginHint,
    );
    final String result;
    try {
      result = await FlutterWebAuth2.authenticate(
        url: request.authorizationUri.toString(),
        callbackUrlScheme: loopbackCallback ? redirectUri : callback.scheme,
        options: FlutterWebAuth2Options(useWebview: !loopbackCallback),
      );
    } on PlatformException catch (error) {
      if (error.code == 'CANCELED') throw const OAuthSignInCancelled();
      rethrow;
    }
    final returned = Uri.parse(result);
    // Entra ID requires custom schemes in the form `scheme://host`, so the
    // callback carries its path segment as the URI host. Providers may
    // normalize the redirect (for example by appending a trailing slash or
    // changing letter case), so compare the canonical location rather than
    // the raw components. Query and fragment are deliberately ignored here;
    // they carry the code and state that are validated below.
    if (!callbackLocationMatches(returned, callback) ||
        (loopbackCallback && returned.port != callback.port)) {
      throw StateError(
        appL10n.oauthInvalidCallback(
          _describeLocation(returned),
          _describeLocation(callback),
        ),
      );
    }
    return _exchangeCode(request, returned, clientSecret: '');
  }

  /// Google sign-in: the system browser redirects to a one-shot listener on
  /// an ephemeral loopback port (RFC 8252, section 7.3).
  Future<MailOAuthTokens> _authorizeWithLoopback({
    required MailOAuthProvider provider,
    required String loginHint,
    required String clientId,
    required String clientSecret,
    Future<void>? cancelled,
  }) async {
    final receiver = await LoopbackRedirectReceiver.start();
    try {
      final request = _AuthorizationRequest(
        provider: provider,
        clientId: clientId,
        redirectUri: receiver.redirectUri.toString(),
        loginHint: loginHint,
      );
      if (!await _openBrowser(request.authorizationUri)) {
        throw StateError(appL10n.oauthBrowserLaunchFailed);
      }
      final returned = await receiver.waitForRedirect(cancelled: cancelled);
      return await _exchangeCode(request, returned, clientSecret: clientSecret);
    } finally {
      await receiver.close();
    }
  }

  Future<MailOAuthTokens> _exchangeCode(
    _AuthorizationRequest request,
    Uri returned, {
    required String clientSecret,
  }) async {
    final provider = request.provider;
    if (returned.queryParameters['state'] != request.state) {
      throw StateError(appL10n.oauthInvalidState);
    }
    final providerError = returned.queryParameters['error'];
    if (providerError != null) {
      throw StateError(
        returned.queryParameters['error_description'] ?? providerError,
      );
    }
    final code = returned.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw StateError(appL10n.oauthMissingAuthorizationCode);
    }

    final response = await _client.post(
      Uri.parse(provider.tokenEndpoint),
      headers: const {'Accept': 'application/json'},
      body: {
        'client_id': request.clientId,
        if (clientSecret.isNotEmpty) 'client_secret': clientSecret,
        'code': code,
        'code_verifier': request.verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': request.redirectUri,
        'scope': request.scope,
      },
    );
    final payload = _jsonObject(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        payload['error_description']?.toString() ??
            payload['error']?.toString() ??
            appL10n.oauthTokenExchangeRejected,
      );
    }
    final accessToken = payload['access_token']?.toString() ?? '';
    final refreshToken = payload['refresh_token']?.toString() ?? '';
    final expiresIn = int.tryParse(payload['expires_in']?.toString() ?? '');
    if (accessToken.isEmpty || refreshToken.isEmpty || expiresIn == null) {
      throw StateError(appL10n.oauthIncompleteTokens);
    }
    ensureMailAccessGranted(provider, payload['scope']?.toString());
    return MailOAuthTokens(
      provider: provider,
      clientId: request.clientId,
      clientSecret: clientSecret.isEmpty ? null : clientSecret,
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresIn)),
      tokenEndpoint: provider.tokenEndpoint,
      scopes: request.scope,
    );
  }

  /// Throws [OAuthMailAccessNotGranted] when the provider reported the
  /// granted scopes and they lack one of [MailOAuthProvider.requiredMailScopes].
  @visibleForTesting
  static void ensureMailAccessGranted(
    MailOAuthProvider provider,
    String? grantedScope,
  ) {
    if (grantedScope == null) return;
    final granted = grantedScope.split(RegExp(r'\s+')).toSet();
    if (!provider.requiredMailScopes.every(granted.contains)) {
      throw OAuthMailAccessNotGranted(provider);
    }
  }

  /// Whether [returned] points to the same scheme, host, and path as
  /// [callback], ignoring letter case and a trailing slash.
  static bool callbackLocationMatches(Uri returned, Uri callback) {
    String canonical(Uri uri) {
      final path = uri.path.endsWith('/')
          ? uri.path.substring(0, uri.path.length - 1)
          : uri.path;
      return '${uri.scheme.toLowerCase()}://${uri.host.toLowerCase()}$path';
    }

    return canonical(returned) == canonical(callback);
  }

  static String _describeLocation(Uri uri) =>
      uri.replace(query: null, fragment: null).toString();

  static Map<String, dynamic> _jsonObject(String value) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // The caller presents a provider-neutral error below.
    }
    return const {};
  }
}

String _randomUrlSafe(int byteCount) {
  final random = Random.secure();
  final bytes = List<int>.generate(byteCount, (_) => random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// One Authorization Code + PKCE request: its parameters, state, and
/// verifier.
class _AuthorizationRequest {
  _AuthorizationRequest({
    required this.provider,
    required this.clientId,
    required this.redirectUri,
    required String loginHint,
  }) : state = _randomUrlSafe(32),
       verifier = _randomUrlSafe(64),
       scope = provider.scopes.join(' '),
       _loginHint = loginHint.trim();

  final MailOAuthProvider provider;
  final String clientId;
  final String redirectUri;
  final String state;
  final String verifier;
  final String scope;
  final String _loginHint;

  Uri get authorizationUri {
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    final google = provider == MailOAuthProvider.google;
    return Uri.parse(provider.authorizationEndpoint).replace(
      queryParameters: {
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': scope,
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'login_hint': _loginHint,
        'prompt': google ? 'consent select_account' : 'select_account',
        // Google's and Microsoft's sign-in pages follow the app language.
        if (google)
          'hl': appL10n.localeName
        else
          'ui_locales': appL10n.localeName,
        if (google) 'access_type': 'offline',
        if (google) 'include_granted_scopes': 'true',
      },
    );
  }
}

/// Receives a single OAuth redirect on `http://127.0.0.1:<port>/`.
///
/// The listener binds only to the loopback interface on a port the system
/// picks, answers the browser with a short page, and ignores every request
/// that is not the redirect itself (for example a favicon request).
class LoopbackRedirectReceiver {
  LoopbackRedirectReceiver._(this._server);

  static Future<LoopbackRedirectReceiver> start() async =>
      LoopbackRedirectReceiver._(
        await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      );

  final HttpServer _server;

  Uri get redirectUri => Uri.parse('http://127.0.0.1:${_server.port}/');

  /// Waits for the provider's redirect and returns it with its query.
  ///
  /// The browser gives no signal when its window is closed, so the caller
  /// completes [cancelled] when the user gives up; this then throws
  /// [OAuthSignInCancelled].
  Future<Uri> waitForRedirect({
    Duration timeout = const Duration(minutes: 10),
    Future<void>? cancelled,
  }) async {
    final completer = Completer<Uri>();
    unawaited(
      cancelled?.then((_) {
        if (!completer.isCompleted) {
          completer.completeError(const OAuthSignInCancelled());
        }
      }),
    );
    final subscription = _server.listen((request) async {
      final parameters = request.uri.queryParameters;
      final isRedirect =
          request.method == 'GET' &&
          request.uri.path == '/' &&
          (parameters.containsKey('code') || parameters.containsKey('error'));
      final response = request.response;
      if (!isRedirect || completer.isCompleted) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      completer.complete(redirectUri.resolveUri(request.uri));
      response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..headers.set(HttpHeaders.cacheControlHeader, 'no-store')
        ..write(_completionPage(failed: parameters.containsKey('error')));
      await response.close();
    });
    try {
      return await completer.future.timeout(
        timeout,
        onTimeout: () => throw StateError(appL10n.oauthBrowserTimeout),
      );
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> close() => _server.close(force: true);

  static String _completionPage({required bool failed}) {
    final l10n = appL10n;
    final message = failed
        ? l10n.oauthCompletionCancelled
        : l10n.oauthCompletionSucceeded;
    return '<!DOCTYPE html><html lang="${l10n.localeName}"><head>'
        '<meta charset="utf-8">'
        '<title>MAICENTA</title></head>'
        '<body style="font-family: system-ui, sans-serif; margin: 3rem;">'
        '<h1>MAICENTA</h1><p>$message</p></body></html>';
  }
}
