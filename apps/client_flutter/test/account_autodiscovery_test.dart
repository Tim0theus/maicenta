import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:maicenta/features/mail/account_autodiscovery.dart';

void main() {
  test('parses secure Mozilla autoconfig settings and usernames', () {
    final settings = parseAutoconfig(
      _autoconfig,
      email: 'user@example.org',
      source: 'Test',
    );

    expect(settings, hasLength(1));
    expect(settings.single.imapHost, 'imap.example.org');
    expect(settings.single.imapPort, 993);
    expect(settings.single.imapSecurity, 'tls');
    expect(settings.single.imapUsername, 'user');
    expect(settings.single.smtpHost, 'smtp.example.org');
    expect(settings.single.smtpPort, 587);
    expect(settings.single.smtpSecurity, 'starttls');
    expect(settings.single.smtpUsername, 'user@example.org');
  });

  test('prefers a domain autoconfig document', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'autoconfig.example.org') {
        return http.Response(_autoconfig, 200);
      }
      if (request.url.host == 'cloudflare-dns.com') {
        return http.Response(jsonEncode({'Status': 0}), 200);
      }
      return http.Response('', 404);
    });

    final settings = await MailAccountAutoDiscovery(
      client,
    ).discover('user@example.org');

    expect(settings.first.source, 'Domain-Autokonfiguration');
    expect(settings.first.imapHost, 'imap.example.org');
    expect(settings.first.smtpHost, 'smtp.example.org');
  });

  test('uses secure IMAP and submission SRV records', () async {
    final client = MockClient((request) async {
      if (request.url.host != 'cloudflare-dns.com') {
        return http.Response('', 404);
      }
      final name = request.url.queryParameters['name'];
      if (name == '_imaps._tcp.example.org') {
        return _dnsResponse(33, '0 100 993 mail.example.net.');
      }
      if (name == '_submission._tcp.example.org') {
        return _dnsResponse(33, '0 100 587 mail.example.net.');
      }
      if (name == 'example.org') {
        return _dnsResponse(15, '10 mx.example.net.');
      }
      return http.Response(jsonEncode({'Status': 0}), 200);
    });

    final settings = await MailAccountAutoDiscovery(
      client,
    ).discover('user@example.org');

    expect(settings.first.source, 'DNS-SRV');
    expect(settings.first.imapHost, 'mail.example.net');
    expect(settings.first.imapPort, 993);
    expect(settings.first.imapSecurity, 'tls');
    expect(settings.first.smtpHost, 'mail.example.net');
    expect(settings.first.smtpPort, 587);
    expect(settings.first.smtpSecurity, 'starttls');
  });

  test('recognizes the mail host of an own domain by its MX record', () async {
    for (final (mx, imap, smtp) in [
      ('smtpin.rzone.de.', 'imap.strato.de', 'smtp.strato.de'),
      ('mx00.ionos.de.', 'imap.ionos.de', 'smtp.ionos.de'),
      ('mx01.kundenserver.de.', 'imap.ionos.de', 'smtp.ionos.de'),
    ]) {
      final client = MockClient((request) async {
        if (request.url.host != 'cloudflare-dns.com') {
          return http.Response('', 404);
        }
        if (request.url.queryParameters['name'] == 'meine-firma.de' &&
            request.url.queryParameters['type'] == 'MX') {
          return _dnsResponse(15, '10 $mx');
        }
        return http.Response(jsonEncode({'Status': 0}), 200);
      });

      final settings = await MailAccountAutoDiscovery(
        client,
      ).discover('info@meine-firma.de');

      expect(settings.first.imapHost, imap, reason: mx);
      expect(settings.first.imapPort, 993);
      expect(settings.first.imapSecurity, 'tls');
      expect(settings.first.imapUsername, 'info@meine-firma.de');
      expect(settings.first.smtpHost, smtp);
      expect(settings.first.source, startsWith('Mail-Hoster'));
      // The guesses from the own domain come only afterwards.
      expect(
        settings.indexWhere((item) => item.imapHost == 'imap.meine-firma.de'),
        greaterThan(0),
      );
    }
  });

  test(
    'asks the provider database under the domain of the MX server',
    () async {
      final requested = <Uri>[];
      final client = MockClient((request) async {
        requested.add(request.url);
        if (request.url.host == 'autoconfig.thunderbird.net' &&
            request.url.path == '/v1.1/example-hosting.net') {
          return http.Response(
            _autoconfig.replaceAll('%EMAILDOMAIN%', 'example-hosting.net'),
            200,
          );
        }
        if (request.url.host == 'cloudflare-dns.com' &&
            request.url.queryParameters['name'] == 'meine-firma.de' &&
            request.url.queryParameters['type'] == 'MX') {
          return _dnsResponse(15, '10 mx2.mail.example-hosting.net.');
        }
        if (request.url.host == 'cloudflare-dns.com') {
          return http.Response(jsonEncode({'Status': 0}), 200);
        }
        return http.Response('', 404);
      });

      final settings = await MailAccountAutoDiscovery(
        client,
      ).discover('info@meine-firma.de');

      expect(settings.first.source, 'Providerdatenbank');
      expect(settings.first.imapHost, 'imap.example-hosting.net');
    },
  );

  test('finds the registered domain of an MX server', () {
    expect(mxProviderDomain(['mx1.mail.example.net']), 'example.net');
    expect(mxProviderDomain(['mx00.ionos.co.uk']), 'ionos.co.uk');
    expect(mxProviderDomain(const []), isNull);
  });

  test('rejects malformed email domains before network discovery', () async {
    final client = MockClient((_) async => http.Response('', 500));

    expect(
      () => MailAccountAutoDiscovery(client).discover('invalid'),
      throwsFormatException,
    );
  });
}

http.Response _dnsResponse(int type, String data) => http.Response(
  jsonEncode({
    'Status': 0,
    'Answer': [
      {'name': 'example.org.', 'type': type, 'TTL': 300, 'data': data},
    ],
  }),
  200,
);

const _autoconfig = '''
<?xml version="1.0" encoding="UTF-8"?>
<clientConfig version="1.1">
  <emailProvider id="example.org">
    <domain>example.org</domain>
    <displayName>Example Mail</displayName>
    <incomingServer type="imap">
      <hostname>imap.%EMAILDOMAIN%</hostname>
      <port>993</port>
      <socketType>SSL</socketType>
      <authentication>password-cleartext</authentication>
      <username>%EMAILLOCALPART%</username>
    </incomingServer>
    <outgoingServer type="smtp">
      <hostname>smtp.%EMAILDOMAIN%</hostname>
      <port>587</port>
      <socketType>STARTTLS</socketType>
      <authentication>password-cleartext</authentication>
      <username>%EMAILADDRESS%</username>
    </outgoingServer>
  </emailProvider>
</clientConfig>
''';
