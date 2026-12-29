/// Tells a missing network from a problem with an account, by asking the
/// accounts' own servers whether they answer. No other server is contacted.
library;

import 'dart:async';
import 'dart:io';

import '../mail/mail_data.dart';

/// What the network makes of the accounts' servers.
enum ServerReach {
  /// At least one server answers.
  reachable,

  /// Something else answers in their place, usually the sign-in page of a
  /// public Wi-Fi network.
  intercepted,

  /// No server answers.
  unreachable,
}

/// A server that one of the accounts uses.
class ServerEndpoint {
  const ServerEndpoint(this.host, this.port, {this.tls = true});

  final String host;
  final int port;

  /// Whether the connection starts with TLS, which proves that the server
  /// itself answers.
  final bool tls;

  @override
  bool operator ==(Object other) =>
      other is ServerEndpoint &&
      other.host == host &&
      other.port == port &&
      other.tls == tls;

  @override
  int get hashCode => Object.hash(host, port, tls);

  @override
  String toString() => '$host:$port${tls ? ' (TLS)' : ''}';
}

/// Finds out how the given servers can be reached; tests use a fake.
typedef ServerProbe = Future<ServerReach> Function(Set<ServerEndpoint> servers);

/// The servers the given accounts synchronize with.
Set<ServerEndpoint> accountServers(
  Iterable<MailAccountConfig> mailAccounts,
  Iterable<DavAccountConfig> davAccounts,
) => {
  for (final account in mailAccounts)
    if (account.provider == 'microsoft_graph')
      const ServerEndpoint('graph.microsoft.com', 443)
    else if (account.imapHost.isNotEmpty)
      ServerEndpoint(
        account.imapHost,
        account.imapPort,
        tls: account.imapSecurity == 'tls',
      ),
  for (final account in davAccounts)
    if (Uri.tryParse(account.serverUrl) case final uri? when uri.host != '')
      ServerEndpoint(uri.host, uri.port, tls: uri.scheme == 'https'),
};

/// Connects to all servers at once and returns the best result. The
/// connections are closed right away; nothing is sent.
Future<ServerReach> probeServers(
  Set<ServerEndpoint> servers, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  if (servers.isEmpty) return ServerReach.reachable;
  final results = await Future.wait([
    for (final server in servers) _probe(server, timeout),
  ]);
  return results.reduce((a, b) => a.index <= b.index ? a : b);
}

Future<ServerReach> _probe(ServerEndpoint server, Duration timeout) async {
  final Socket socket;
  try {
    socket = await Socket.connect(server.host, server.port, timeout: timeout);
  } on Object {
    return ServerReach.unreachable;
  }
  if (!server.tls) {
    socket.destroy();
    return ServerReach.reachable;
  }
  try {
    final secure = await SecureSocket.secure(
      socket,
      host: server.host,
    ).timeout(timeout);
    secure.destroy();
    return ServerReach.reachable;
  } on Object {
    socket.destroy();
    return ServerReach.intercepted;
  }
}
