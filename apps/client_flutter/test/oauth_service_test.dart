import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/oauth_client_ids.dart';
import 'package:maicenta/features/mail/oauth_service.dart';
import 'package:maicenta/l10n/l10n.dart';

void main() {
  test('uses provider-approved OAuth endpoints and mail scopes', () {
    expect(
      MailOAuthProvider.microsoft365.tokenEndpoint,
      'https://login.microsoftonline.com/common/oauth2/v2.0/token',
    );
    expect(
      MailOAuthProvider.microsoft365.scopes,
      contains('https://outlook.office.com/IMAP.AccessAsUser.All'),
    );
    expect(
      MailOAuthProvider.microsoft365.scopes,
      contains('https://outlook.office.com/SMTP.Send'),
    );
    expect(
      MailOAuthProvider.google.scopes,
      contains('https://mail.google.com/'),
    );
  });

  test('Graph provider requests Graph mail scopes and the Graph connector', () {
    expect(
      MailOAuthProvider.microsoftGraph.tokenEndpoint,
      MailOAuthProvider.microsoft365.tokenEndpoint,
    );
    expect(
      MailOAuthProvider.microsoftGraph.scopes,
      containsAll([
        'offline_access',
        'https://graph.microsoft.com/Mail.ReadWrite',
        'https://graph.microsoft.com/Mail.Send',
      ]),
    );
    expect(
      MailOAuthProvider.microsoftGraph.scopes,
      isNot(contains('https://outlook.office.com/IMAP.AccessAsUser.All')),
    );
    expect(MailOAuthProvider.microsoftGraph.storageName, 'microsoft_graph');
    expect(MailOAuthProvider.microsoftGraph.mailProvider, 'microsoft_graph');
    expect(MailOAuthProvider.microsoft365.mailProvider, 'imap');
    expect(MailOAuthProvider.google.mailProvider, 'imap');
    expect(
      MailOAuthProviderConfiguration.fromStorageName('microsoft_graph'),
      MailOAuthProvider.microsoftGraph,
    );
    expect(MailOAuthProviderConfiguration.fromStorageName('unknown'), isNull);
  });

  test('falls back to the built-in project client ID without a define', () {
    // Tests run without --dart-define, so the built-in registration applies.
    expect(
      MailOAuthProvider.microsoftGraph.configuredClientId,
      builtInMicrosoftOAuthClientId,
    );
    expect(
      MailOAuthProvider.microsoft365.configuredClientId,
      builtInMicrosoftOAuthClientId,
    );
    expect(
      MailOAuthProvider.google.configuredClientId,
      builtInGoogleOAuthClientId,
    );
  });

  test('offers Google sign-in only with the desktop client secret', () {
    // Tests run without --dart-define, like a build without the secret.
    expect(MailOAuthProvider.google.configuredClientId, isNotEmpty);
    expect(MailOAuthProvider.google.configuredClientSecret, isEmpty);
    expect(MailOAuthProvider.google.signInAvailable, isFalse);
    expect(MailOAuthProvider.microsoft365.configuredClientSecret, isEmpty);
    expect(MailOAuthProvider.microsoft365.signInAvailable, isTrue);
    expect(MailOAuthProvider.google.usesLoopbackRedirect, isTrue);
    expect(MailOAuthProvider.microsoft365.usesLoopbackRedirect, isFalse);
  });

  test('refuses Google sign-in without opening a browser when the secret is '
      'missing', () async {
    var opened = false;
    final service = MailOAuthService(
      openBrowser: (_) async {
        opened = true;
        return true;
      },
    );
    await expectLater(
      service.authorize(
        provider: MailOAuthProvider.google,
        loginHint: 'alex@gmail.com',
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET'),
        ),
      ),
    );
    expect(opened, isFalse);
  });

  test(
    'loopback receiver returns the redirect and ignores other requests',
    () async {
      final receiver = await LoopbackRedirectReceiver.start();
      final client = HttpClient();
      try {
        final redirect = receiver.redirectUri;
        expect(redirect.scheme, 'http');
        expect(redirect.host, '127.0.0.1');
        expect(redirect.path, '/');
        final received = receiver.waitForRedirect(
          timeout: const Duration(seconds: 10),
        );

        Future<int> get(String pathAndQuery) async {
          final request = await client.getUrl(redirect.resolve(pathAndQuery));
          final response = await request.close();
          await response.drain<void>();
          return response.statusCode;
        }

        expect(await get('/favicon.ico'), HttpStatus.notFound);
        expect(await get('/?state=only'), HttpStatus.notFound);
        expect(await get('/?code=abc&state=xyz'), HttpStatus.ok);

        final uri = await received;
        expect(uri.queryParameters['code'], 'abc');
        expect(uri.queryParameters['state'], 'xyz');
        expect(uri.port, redirect.port);
      } finally {
        client.close(force: true);
        await receiver.close();
      }
    },
  );

  test('loopback receiver gives up after the timeout', () async {
    final receiver = await LoopbackRedirectReceiver.start();
    try {
      await expectLater(
        receiver.waitForRedirect(timeout: const Duration(milliseconds: 50)),
        throwsA(isA<StateError>()),
      );
    } finally {
      await receiver.close();
    }
  });

  test('the provider sign-in pages follow the app language', () {
    addTearDown(() => setAppLocale(const Locale('de')));
    Uri google() => MailOAuthService.authorizationUriFor(
      provider: MailOAuthProvider.google,
      loginHint: 'alex@gmail.com',
    );
    expect(google().queryParameters['hl'], 'de');

    setAppLocale(const Locale('en'));
    expect(google().queryParameters['hl'], 'en');
    expect(
      MailOAuthService.authorizationUriFor(
        provider: MailOAuthProvider.microsoft365,
        loginHint: 'alex@example.org',
      ).queryParameters['ui_locales'],
      'en',
    );
  });

  test(
    'loopback receiver stops waiting when the sign-in is cancelled',
    () async {
      final receiver = await LoopbackRedirectReceiver.start();
      final cancelled = Completer<void>();
      try {
        final received = receiver.waitForRedirect(cancelled: cancelled.future);
        cancelled.complete();
        await expectLater(received, throwsA(isA<OAuthSignInCancelled>()));
      } finally {
        await receiver.close();
      }
    },
  );

  test('notices a Google sign-in without the Gmail permission', () {
    void check(MailOAuthProvider provider, String? scope) =>
        MailOAuthService.ensureMailAccessGranted(provider, scope);

    // Google reports only what the user ticked on its consent page.
    expect(
      () => check(
        MailOAuthProvider.google,
        'openid https://www.googleapis.com/auth/userinfo.email',
      ),
      throwsA(isA<OAuthMailAccessNotGranted>()),
    );
    check(
      MailOAuthProvider.google,
      'https://mail.google.com/ openid '
      'https://www.googleapis.com/auth/userinfo.email',
    );
    // Without a scope report there is nothing to judge.
    check(MailOAuthProvider.google, null);
    check(MailOAuthProvider.microsoftGraph, 'Mail.ReadWrite Mail.Send');
  });

  test('accepts provider-normalized callbacks and rejects foreign ones', () {
    final callback = Uri.parse('com.maicenta.app://oauth2redirect');
    expect(
      MailOAuthService.callbackLocationMatches(
        Uri.parse('com.maicenta.app://oauth2redirect/?code=x&state=y'),
        callback,
      ),
      isTrue,
    );
    expect(
      MailOAuthService.callbackLocationMatches(
        Uri.parse('COM.MAICENTA.APP://OAuth2Redirect?code=x'),
        callback,
      ),
      isTrue,
    );
    expect(
      MailOAuthService.callbackLocationMatches(
        Uri.parse('com.maicenta.app://other?code=x'),
        callback,
      ),
      isFalse,
    );
    expect(
      MailOAuthService.callbackLocationMatches(
        Uri.parse('https://oauth2redirect/?code=x'),
        callback,
      ),
      isFalse,
    );
  });

  test('uses loopback only on Windows and Linux desktop', () {
    final redirect = Uri.parse(MailOAuthService.redirectUri);
    if (Platform.isWindows || Platform.isLinux) {
      expect(redirect.scheme, 'http');
      expect(redirect.host, 'localhost');
      expect(redirect.port, 43821);
    } else {
      expect(redirect.scheme, 'com.maicenta.app');
      // Entra ID accepts custom schemes only as `scheme://host`.
      expect(redirect.host, 'oauth2redirect');
      expect(redirect.toString(), 'com.maicenta.app://oauth2redirect');
    }
  });
}
