import 'dart:async';

import '../../src/rust/api/ai_access.dart' as rust;

/// What AI clients may change in a shared account besides reading it.
enum AiAccessRight {
  /// Mark mail read, unread or flagged.
  mark,

  /// Move mail between the account's folders.
  move,

  /// Write drafts, which the user sends.
  drafts,
}

/// How far AI clients may work with the user's tasks; each step includes the
/// ones before it.
enum AiTaskAccess {
  off,
  read,

  /// Create and change tasks, also complete them.
  edit,

  /// Delete tasks as well, for good.
  delete;

  static AiTaskAccess fromKey(String key) =>
      values.asNameMap()[key] ?? AiTaskAccess.off;
}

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
    this.rights = const {},
    this.fetchContent = false,
    this.tasks = AiTaskAccess.off,
    required this.accounts,
    required this.running,
    this.error,
  });

  final bool enabled;
  final int port;
  final String token;

  /// The accounts the user shared.
  final Set<String> accountIds;

  /// The shared accounts in which clients have each right.
  final Map<AiAccessRight, Set<String>> rights;

  /// Whether mail text MAICENTA does not hold yet is fetched from the
  /// server when a client reads the mail.
  final bool fetchContent;

  /// What clients may do with the tasks.
  final AiTaskAccess tasks;

  /// Every account that can be shared.
  final List<AiAccessAccount> accounts;
  final bool running;

  /// Why the endpoint does not run although it is enabled.
  final String? error;

  /// Where AI clients reach the endpoint.
  String get endpoint => 'http://127.0.0.1:$port/mcp';

  /// The accounts in which clients have [right].
  Set<String> accountsWith(AiAccessRight right) => rights[right] ?? const {};

  bool allows(AiAccessRight right, String accountId) =>
      accountsWith(right).contains(accountId);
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

  /// Saves what the user allows; a right is kept only for a shared account.
  Future<AiAccessState> save({
    required bool enabled,
    required int port,
    required Set<String> accountIds,
    required Map<AiAccessRight, Set<String>> rights,
    required bool fetchContent,
    required AiTaskAccess tasks,
  });

  /// Replaces the token, which disconnects every client with the old one.
  Future<AiAccessState> renewToken();

  /// The logged accesses, newest first.
  Future<List<AiAccessLogEntry>> loadLog();
  Future<void> clearLog();

  /// Tells the endpoint whether the app is online: mail text is fetched
  /// from the server only then.
  void setOnline(bool online);

  /// How many changes AI clients made since the app started.
  int get changes;

  /// Completes with [changes] once it differs from [seen], or with [seen]
  /// after [timeout].
  Future<int> waitForChange(
    int seen, {
    Duration timeout = const Duration(seconds: 60),
  });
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
    required Map<AiAccessRight, Set<String>> rights,
    required bool fetchContent,
    required AiTaskAccess tasks,
  }) async => _state(
    await rust.saveAiAccess(
      databasePath: databasePath,
      input: rust.AiAccessSettingsInput(
        enabled: enabled,
        port: port,
        accountIds: accountIds.toList(),
        markAccountIds: (rights[AiAccessRight.mark] ?? const {}).toList(),
        moveAccountIds: (rights[AiAccessRight.move] ?? const {}).toList(),
        draftAccountIds: (rights[AiAccessRight.drafts] ?? const {}).toList(),
        fetchContent: fetchContent,
        taskAccess: tasks.name,
      ),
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

  @override
  void setOnline(bool online) => rust.setAiAccessOnline(online: online);

  @override
  int get changes => rust.aiAccessChanges().toInt();

  @override
  Future<int> waitForChange(
    int seen, {
    Duration timeout = const Duration(seconds: 60),
  }) async => (await rust.waitForAiAccessChange(
    seen: BigInt.from(seen),
    timeoutSeconds: timeout.inSeconds,
  )).toInt();

  static AiAccessState _state(rust.AiAccessStateDto dto) => AiAccessState(
    enabled: dto.enabled,
    port: dto.port,
    token: dto.token,
    accountIds: dto.accountIds.toSet(),
    rights: {
      AiAccessRight.mark: dto.markAccountIds.toSet(),
      AiAccessRight.move: dto.moveAccountIds.toSet(),
      AiAccessRight.drafts: dto.draftAccountIds.toSet(),
    },
    fetchContent: dto.fetchContent,
    tasks: AiTaskAccess.fromKey(dto.taskAccess),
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
  Map<AiAccessRight, Set<String>> rights = {};
  bool fetchContent = false;
  AiTaskAccess tasks = AiTaskAccess.off;
  int _tokens = 0;

  /// What the app last said about being online.
  bool? online;
  int _changes = 0;
  final _changed = StreamController<int>.broadcast();

  /// Acts as if a client changed the profile.
  void noteChange() => _changed.add(++_changes);

  AiAccessState get _state => AiAccessState(
    enabled: enabled,
    port: port,
    token: token,
    accountIds: {...accountIds},
    rights: {
      for (final MapEntry(:key, :value) in rights.entries) key: {...value},
    },
    fetchContent: fetchContent,
    tasks: tasks,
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
    required Map<AiAccessRight, Set<String>> rights,
    required bool fetchContent,
    required AiTaskAccess tasks,
  }) async {
    if (port < 1024 || port > 65535) {
      throw ArgumentError.value(port, 'port');
    }
    this.enabled = enabled;
    this.port = port;
    this.accountIds = accountIds
        .where((id) => accounts.any((account) => account.id == id))
        .toSet();
    this.rights = {
      for (final MapEntry(:key, :value) in rights.entries)
        key: value.where(this.accountIds.contains).toSet(),
    };
    this.fetchContent = fetchContent;
    this.tasks = tasks;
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

  @override
  void setOnline(bool online) => this.online = online;

  @override
  int get changes => _changes;

  /// Waits without a timer, so a test that ends while the app waits for
  /// changes leaves none pending.
  @override
  Future<int> waitForChange(
    int seen, {
    Duration timeout = const Duration(seconds: 60),
  }) async {
    if (_changes != seen) return _changes;
    return _changed.stream.first;
  }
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
