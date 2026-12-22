import '../../src/rust/api/ai_access.dart' as rust;

/// An account the user can share with AI clients.
class AiAccessAccount {
  const AiAccessAccount({
    required this.id,
    required this.name,
    required this.address,
  });

  final String id;
  final String name;

  /// Empty for the local folders.
  final String address;
}

/// The settings of the AI access and whether its endpoint runs.
class AiAccessState {
  const AiAccessState({
    required this.enabled,
    required this.port,
    required this.token,
    required this.accountIds,
    required this.accounts,
    required this.running,
    this.error,
  });

  final bool enabled;
  final int port;
  final String token;

  /// The accounts the user shared.
  final Set<String> accountIds;

  /// Every account that can be shared.
  final List<AiAccessAccount> accounts;
  final bool running;

  /// Why the endpoint does not run although it is enabled.
  final String? error;

  /// Where AI clients reach the endpoint.
  String get endpoint => 'http://127.0.0.1:$port/mcp';
}

/// One access of an AI client.
class AiAccessLogEntry {
  const AiAccessLogEntry({
    required this.at,
    required this.tool,
    required this.detail,
    this.count,
    this.error,
  });

  final DateTime at;

  /// The tool the client used, such as `read_message`.
  final String tool;

  /// What it asked for: a folder, a search, the subject of a mail.
  final String detail;
  final int? count;

  /// Why the tool failed; `null` when it succeeded.
  final String? error;
}

/// Where the AI access keeps its settings and log and runs its endpoint.
abstract interface class AiAccessBackend {
  Future<AiAccessState> load();

  /// Starts or stops the endpoint as the saved settings say.
  Future<AiAccessState> apply();
  Future<AiAccessState> save({
    required bool enabled,
    required int port,
    required Set<String> accountIds,
  });

  /// Replaces the token, which disconnects every client with the old one.
  Future<AiAccessState> renewToken();

  /// The logged accesses, newest first.
  Future<List<AiAccessLogEntry>> loadLog();
  Future<void> clearLog();
}

/// The AI access of the profile at [databasePath], served by the Rust core.
class RustAiAccessBackend implements AiAccessBackend {
  RustAiAccessBackend(this.databasePath, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final String databasePath;
  final DateTime Function() _now;

  int get _utcOffsetMinutes => _now().timeZoneOffset.inMinutes;

  @override
  Future<AiAccessState> load() async =>
      _state(await rust.loadAiAccess(databasePath: databasePath));

  @override
  Future<AiAccessState> apply() async => _state(
    await rust.applyAiAccess(
      databasePath: databasePath,
      utcOffsetMinutes: _utcOffsetMinutes,
    ),
  );

  @override
  Future<AiAccessState> save({
    required bool enabled,
    required int port,
    required Set<String> accountIds,
  }) async => _state(
    await rust.saveAiAccess(
      databasePath: databasePath,
      enabled: enabled,
      port: port,
      accountIds: accountIds.toList(),
      utcOffsetMinutes: _utcOffsetMinutes,
    ),
  );

  @override
  Future<AiAccessState> renewToken() async => _state(
    await rust.renewAiAccessToken(
      databasePath: databasePath,
      utcOffsetMinutes: _utcOffsetMinutes,
    ),
  );

  @override
  Future<List<AiAccessLogEntry>> loadLog() async {
    final entries = await rust.loadAiAccessLog(databasePath: databasePath);
    return [
      for (final entry in entries)
        AiAccessLogEntry(
          at: DateTime.fromMillisecondsSinceEpoch(entry.atMs.toInt()),
          tool: entry.tool,
          detail: entry.detail,
          count: entry.count,
          error: entry.error,
        ),
    ];
  }

  @override
  Future<void> clearLog() => rust.clearAiAccessLog(databasePath: databasePath);

  static AiAccessState _state(rust.AiAccessStateDto dto) => AiAccessState(
    enabled: dto.enabled,
    port: dto.port,
    token: dto.token,
    accountIds: dto.accountIds.toSet(),
    accounts: [
      for (final account in dto.accounts)
        AiAccessAccount(
          id: account.id,
          name: account.name,
          address: account.address,
        ),
    ],
    running: dto.running,
    error: dto.error,
  );
}

/// An AI access that only remembers its settings, for the demo and tests.
class MemoryAiAccessBackend implements AiAccessBackend {
  MemoryAiAccessBackend({
    required this.accounts,
    this.failure,
    List<AiAccessLogEntry>? log,
  }) : log = log ?? [];

  final List<AiAccessAccount> accounts;

  /// Reported as the reason the endpoint does not run, when set.
  String? failure;
  final List<AiAccessLogEntry> log;
  bool enabled = false;
  int port = 47823;
  String token = '';
  Set<String> accountIds = {};
  int _tokens = 0;

  AiAccessState get _state => AiAccessState(
    enabled: enabled,
    port: port,
    token: token,
    accountIds: {...accountIds},
    accounts: accounts,
    running: enabled && failure == null,
    error: enabled ? failure : null,
  );

  @override
  Future<AiAccessState> load() async => _state;

  @override
  Future<AiAccessState> apply() async => _state;

  @override
  Future<AiAccessState> save({
    required bool enabled,
    required int port,
    required Set<String> accountIds,
  }) async {
    if (port < 1024 || port > 65535) {
      throw ArgumentError.value(port, 'port');
    }
    this.enabled = enabled;
    this.port = port;
    this.accountIds = accountIds
        .where((id) => accounts.any((account) => account.id == id))
        .toSet();
    if (token.isEmpty && enabled) token = _newToken();
    return _state;
  }

  @override
  Future<AiAccessState> renewToken() async {
    token = _newToken();
    return _state;
  }

  String _newToken() => 'mct_demo${++_tokens}';

  @override
  Future<List<AiAccessLogEntry>> loadLog() async => [...log];

  @override
  Future<void> clearLog() async => log.clear();
}

/// The `config.toml` entry with which the ChatGPT desktop app and Codex
/// reach the endpoint.
String codexAiAccessSetup(AiAccessState state) =>
    '''
[mcp_servers.maicenta]
url = "${state.endpoint}"
http_headers = { "Authorization" = "Bearer ${state.token}" }
''';

/// The command that adds the endpoint to Claude Code.
String claudeCodeAiAccessSetup(AiAccessState state) =>
    'claude mcp add --transport http maicenta ${state.endpoint} '
    '--header "Authorization: Bearer ${state.token}"';

/// The `claude_desktop_config.json` entry for Claude Desktop, which starts
/// only local programs and reaches the endpoint through `mcp-remote`.
String claudeDesktopAiAccessSetup(AiAccessState state) =>
    '''
{
  "mcpServers": {
    "maicenta": {
      "command": "npx",
      "args": [
        "-y", "mcp-remote", "${state.endpoint}",
        "--allow-http", "--header", "Authorization:\${MAICENTA_AUTH}"
      ],
      "env": { "MAICENTA_AUTH": "Bearer ${state.token}" }
    }
  }
}
''';
