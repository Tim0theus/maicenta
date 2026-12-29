import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/connection/server_reach.dart';
import 'package:maicenta/features/mail/mail_data.dart';

MailAccountConfig account({
  String provider = 'imap',
  String security = 'tls',
}) => MailAccountConfig(
  id: 'account.$provider.$security',
  provider: provider,
  displayName: 'Arbeit',
  email: 'user@example.org',
  imapHost: provider == 'imap' ? 'imap.example.org' : '',
  imapPort: security == 'tls' ? 993 : 143,
  imapSecurity: security,
  imapUsername: 'user@example.org',
  smtpHost: 'smtp.example.org',
  smtpPort: 587,
  smtpSecurity: 'starttls',
  smtpUsername: 'user@example.org',
);

void main() {
  test('asks only the servers of the accounts', () {
    expect(
      accountServers(
        [
          account(),
          account(security: 'starttls'),
          account(provider: 'microsoft_graph'),
        ],
        const [
          DavAccountConfig(
            id: 'dav',
            displayName: 'Cloud',
            serverUrl: 'https://cloud.example.org/dav/',
            username: 'user',
          ),
        ],
      ),
      {
        const ServerEndpoint('imap.example.org', 993),
        const ServerEndpoint('imap.example.org', 143, tls: false),
        const ServerEndpoint('graph.microsoft.com', 443),
        const ServerEndpoint('cloud.example.org', 443),
      },
    );
  });

  test('tells a missing connection from an intercepted one', () async {
    // Answers without TLS, like the sign-in page of a public Wi-Fi network.
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((socket) {
      socket.listen((_) {
        socket.write('HTTP/1.1 302 Found\r\n\r\n');
        socket.destroy();
      }, onError: (_) {});
    });
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final closedPort = closed.port;
    await closed.close();

    final nobody = ServerEndpoint('127.0.0.1', closedPort);
    final portal = ServerEndpoint('127.0.0.1', server.port);
    final plain = ServerEndpoint('127.0.0.1', server.port, tls: false);
    expect(await probeServers({nobody}), ServerReach.unreachable);
    expect(await probeServers({nobody, portal}), ServerReach.intercepted);
    expect(await probeServers({nobody, portal, plain}), ServerReach.reachable);
    expect(await probeServers({}), ServerReach.reachable);
    await server.close();
  });
}
