import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, Platform;
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_theme.dart';
import 'build_version.dart';
import 'features/about/about_dialog.dart';
import 'features/ai_access/ai_access.dart';
import 'features/ai_access/ai_access_dialog.dart';
import 'features/calendar/calendar_workspace.dart';
import 'features/calendar/event_editor.dart';
import 'features/calendar/recurrence.dart';
import 'features/compose/compose_window.dart';
import 'features/compose/html_to_delta.dart';
import 'features/compose/recipient_suggestions.dart';
import 'features/connection/server_reach.dart';
import 'features/contacts/contact_editor.dart';
import 'features/contacts/contacts_workspace.dart';
import 'features/dav/dav_account_dialog.dart';
import 'features/diagnostics/error_log.dart';
import 'features/mail/account_autodiscovery.dart';
import 'features/mail/account_setup_detection.dart';
import 'features/mail/advanced_search.dart';
import 'features/mail/attachment_viewer.dart';
import 'features/mail/content_loads.dart';
import 'features/mail/forward_attachments.dart';
import 'features/mail/folder_tree.dart';
import 'features/mail/mail_rules_dialog.dart';
import 'features/mail/mail_data.dart';
import 'features/mail/mail_links.dart';
import 'features/mail/mail_text_links.dart';
import 'features/mail/mailbox_labels.dart';
import 'features/mail/message_attachments.dart';
import 'features/mail/message_origin.dart';
import 'features/mail/message_window.dart';
import 'features/mail/oauth_service.dart';
import 'features/mail/offline_mail_dialog.dart';
import 'features/mail/quote_text.dart';
import 'features/mail/recipients.dart';
import 'features/mail/reauthentication.dart';
import 'features/mail/safe_message_html.dart';
import 'features/mail/search_scope.dart';
import 'features/mail/server_search_notice.dart';
import 'features/mail/sender_aliases_dialog.dart';
import 'features/mail/trash_button.dart';
import 'features/reminders/reminder_dialog.dart';
import 'features/reminders/system_notifications.dart';
import 'features/startup/newer_profile_failure.dart';
import 'features/tasks/task_editor.dart';
import 'features/tasks/task_order.dart';
import 'features/tasks/task_topics.dart';
import 'features/tasks/tasks_workspace.dart';
import 'features/updates/app_updates.dart';
import 'features/updates/update_dialog.dart';
import 'features/workspace/floating_windows.dart';
import 'features/workspace/german_dates.dart';
import 'features/workspace/motion.dart';
import 'features/workspace/notice.dart';
import 'features/workspace/pane_resize_handle.dart';
import 'features/workspace/shortcuts.dart';
import 'features/workspace/space_switcher.dart';
import 'features/workspace/spaces.dart';
import 'features/workspace/spaces_dialog.dart';
import 'features/settings/app_language.dart';
import 'l10n/l10n.dart';
import 'src/rust/api/workspace.dart' as rust show setUiLanguage;
import 'src/rust/frb_generated.dart';

const maicentaSymbolAsset = 'assets/branding/maicenta-symbol.png';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerRustLicenses();
  ErrorLog? errorLog;
  try {
    final supportDirectory = await getApplicationSupportDirectory();
    errorLog = ErrorLog.inDirectory(supportDirectory)
      ..install(version: maicentaVersion);
    await RustLib.init();
    final languageStore = AppLanguageStore(
      File('${supportDirectory.path}/app_language.json'),
    );
    final language = await languageStore.load();
    onAppLanguageChanged = (code) => rust.setUiLanguage(languageCode: code);
    setAppLocale(
      language.resolve(WidgetsBinding.instance.platformDispatcher.locale),
    );
    final databasePath = '${supportDirectory.path}/maicenta.sqlite';
    final dataSource = await RustMailDataSource.open(databasePath);
    final aiAccess = RustAiAccessBackend(databasePath);
    // Starts the endpoint when the user enabled it; a port that is taken
    // shows in its settings, so a failure here must not stop the app.
    unawaited(
      aiAccess.apply().then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) =>
            errorLog?.record('AI access did not start: $error', stack),
      ),
    );
    final appUpdates = await AppUpdateService.open(
      // The sandboxed macOS app cannot replace itself; it only points to the
      // new DMG. Debug builds never check.
      updater: Platform.isMacOS
          ? ReleaseNoticeUpdater(
              currentVersion: maicentaVersion,
              assetSuffix: '-macos.dmg',
              supported: kReleaseMode,
            )
          : RustAppUpdater(),
      store: FileUpdatePreferencesStore(
        File('${supportDirectory.path}/update_preferences.json'),
      ),
    );
    // Taps on system notifications bring the reminder window up. The
    // notifier initializes after the first frame: on macOS that may show a
    // permission prompt, which must not delay the window.
    final notificationTaps = ValueNotifier<int>(0);
    final systemNotifier = DeferredSystemNotifier();
    runApp(
      MaicentaApp(
        mailDataSource: dataSource,
        locale: null,
        language: language,
        onLanguageSaved: languageStore.save,
        appUpdates: appUpdates,
        aiAccess: aiAccess,
        systemNotifier: systemNotifier,
        notificationTaps: notificationTaps,
        serverProbe: probeServers,
      ),
    );
    unawaited(
      systemNotifier.attach(
        LocalSystemNotifier.open(
          onSelected: (_) => notificationTaps.value += 1,
        ),
      ),
    );
  } on Object catch (error, stack) {
    errorLog?.record('Startup failed: $error', stack);
    runApp(StartupFailureApp(message: error.toString()));
  }
}

class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final newerProfile = NewerProfileFailure.tryParse(message);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    maicentaSymbolAsset,
                    width: 82,
                    height: 72,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    semanticLabel: context.l10n.startupLogoLabel,
                  ),
                  const SizedBox(height: 14),
                  if (newerProfile == null)
                    const Icon(Icons.error_outline, size: 48, color: Colors.red)
                  else
                    const Icon(
                      Icons.system_update_alt_outlined,
                      size: 48,
                      color: maicentaPrimaryBlue,
                    ),
                  const SizedBox(height: 16),
                  Text(
                    newerProfile == null
                        ? context.l10n.startupFailedTitle
                        : NewerProfileFailure.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    newerProfile == null
                        ? context.l10n.startupFailedExplanation
                        : NewerProfileFailure.startupExplanation,
                    textAlign: TextAlign.center,
                  ),
                  if (newerProfile != null) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const Key('startup-download-current-version'),
                      onPressed: () => launchUrl(
                        Uri.parse(maicentaReleasesUrl),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new),
                      label: Text(context.l10n.startupDownloadCurrentVersion),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SelectableText(
                    newerProfile?.details ?? message,
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MaicentaApp extends StatefulWidget {
  const MaicentaApp({
    super.key,
    this.mailDataSource = const DemoMailDataSource(),
    this.locale = const Locale('de'),
    this.language = AppLanguage.system,
    this.onLanguageSaved,
    this.loadBuildInfo,
    this.appUpdates,
    this.aiAccess,
    this.systemNotifier = const NoSystemNotifier(),
    this.notificationTaps,
    this.serverProbe,
  });

  final MailDataSource mailDataSource;

  /// Fixed locale, for tests; null shows the chosen [language].
  final Locale? locale;

  /// Language chosen in the options when [locale] is null.
  final AppLanguage language;

  /// Persists a new language choice.
  final Future<void> Function(AppLanguage language)? onLanguageSaved;

  /// In-app updates; null disables update checks entirely.
  final AppUpdateService? appUpdates;

  /// Access of AI clients to the shared mail; null hides its settings.
  final AiAccessBackend? aiAccess;

  /// Operating-system notifications for reminders.
  final SystemNotifier systemNotifier;

  /// Fires whenever the user taps a system notification.
  final Listenable? notificationTaps;

  /// Checks whether the accounts' servers can be reached; null leaves
  /// failed synchronizations unexplained.
  final ServerProbe? serverProbe;

  /// Overrides how the about dialog reads version and platform, for tests.
  final Future<MaicentaBuildInfo> Function()? loadBuildInfo;

  static const primaryBlue = maicentaPrimaryBlue;

  @override
  State<MaicentaApp> createState() => _MaicentaAppState();
}

class _MaicentaAppState extends State<MaicentaApp> {
  late bool darkModeEnabled;
  late AppLanguage language;

  @override
  void initState() {
    super.initState();
    darkModeEnabled = widget.mailDataSource.darkModeEnabled;
    language = widget.language;
  }

  @override
  void didUpdateWidget(covariant MaicentaApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mailDataSource != widget.mailDataSource) {
      darkModeEnabled = widget.mailDataSource.darkModeEnabled;
    }
    if (oldWidget.language != widget.language) language = widget.language;
  }

  Locale get locale =>
      widget.locale ??
      language.resolve(WidgetsBinding.instance.platformDispatcher.locale);

  Future<void> setLanguage(AppLanguage chosen) async {
    if (chosen == language) return;
    final previous = language;
    setState(() => language = chosen);
    try {
      await widget.onLanguageSaved?.call(chosen);
    } on Object {
      if (mounted) setState(() => language = previous);
      rethrow;
    }
  }

  Future<void> setDarkMode(bool enabled) async {
    if (enabled == darkModeEnabled) return;
    final previous = darkModeEnabled;
    setState(() => darkModeEnabled = enabled);
    try {
      await widget.mailDataSource.saveDarkMode(enabled);
    } on Object {
      if (mounted) setState(() => darkModeEnabled = previous);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = this.locale;
    setAppLocale(locale);
    return MaterialApp(
      title: 'MAICENTA',
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Widgets, Material and Cupertino texts in every supported language.
        ...GlobalMaterialLocalizations.delegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildMaicentaTheme(Brightness.light),
      darkTheme: buildMaicentaTheme(Brightness.dark),
      themeMode: darkModeEnabled ? ThemeMode.dark : ThemeMode.light,
      // flutter_quill (compose editor and toolbar) and
      // flutter_widget_from_html_core still build on package:flutter's
      // Material, which reads its own Theme; without this they fall back to
      // a light default and show dark icons in dark mode. The bridge passes
      // our colors and text styles on until those packages move to
      // material_ui; it is itself marked as a temporary migration aid.
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        child: child ?? const SizedBox.shrink(),
      ),
      // Mails, drafts, tasks, events and contacts open in windows that
      // float above the workspace; dialogs still open above those.
      home: FloatingWindowHost(
        child: WorkspaceShell(
          mailDataSource: widget.mailDataSource,
          darkModeEnabled: darkModeEnabled,
          onDarkModeChanged: setDarkMode,
          language: language,
          onLanguageChanged: setLanguage,
          loadBuildInfo: widget.loadBuildInfo,
          appUpdates: widget.appUpdates,
          aiAccess: widget.aiAccess,
          systemNotifier: widget.systemNotifier,
          notificationTaps: widget.notificationTaps,
          serverProbe: widget.serverProbe,
        ),
      ),
    );
  }
}

enum WorkspaceModule { mail, calendar, tasks, contacts }

enum MailListFilter { all, unread, flagged }

enum MailContextAction {
  open,
  reply,
  replyAll,
  forward,
  toggleRead,
  toggleFlag,
  archive,
  delete,
  spam,
  notSpam,
  move,
  createRule,
}

/// Entries of the right-click menu of a folder.
enum FolderContextAction {
  addFavorite,
  removeFavorite,
  markAllRead,
  empty,
  newFolder,
  rename,
  delete,
}

/// What a check for new mail did: whether it changed mail in the profile,
/// and what went wrong.
typedef NewMailCheck = ({bool changed, Set<String> warnings});

/// Orders of the message list. Relevance exists only for searches.
enum MailSort { relevance, received, size, sender, subject }

/// The orders offered for a folder.
const folderSorts = [
  MailSort.received,
  MailSort.size,
  MailSort.sender,
  MailSort.subject,
];

/// Prefix of the view that lists one account's largest messages.
const largestMessagesFolderPrefix = 'virtual.largest.';

/// The view that lists the inboxes of every account the space shows.
const allInboxesFolderId = 'virtual.inboxes';

enum ProfileTransferAction { export, import }

class RibbonCommands {
  const RibbonCommands({
    required this.newItem,
    required this.editDraft,
    required this.reply,
    required this.replyAll,
    required this.forward,
    required this.archive,
    required this.delete,
    required this.toggleFlag,
    required this.synchronize,
    required this.toggleOffline,
    required this.showProgress,
    required this.newFolder,
    required this.renameFolder,
    required this.deleteFolder,
    required this.markAllRead,
    required this.toggleFolderPane,
    required this.toggleReadingPane,
    required this.cycleSort,
    required this.cycleZoom,
    required this.accountSettings,
    required this.importExport,
    required this.options,
    this.toggleDarkMode,
    this.darkMode = false,
    this.mailRules,
  });

  /// Opens the mail rules; `null` hides the button.
  final VoidCallback? mailRules;

  final VoidCallback newItem;
  final VoidCallback editDraft;
  final VoidCallback reply;
  final VoidCallback replyAll;
  final VoidCallback forward;
  final VoidCallback archive;
  final VoidCallback delete;
  final VoidCallback toggleFlag;
  final VoidCallback synchronize;
  final VoidCallback toggleOffline;
  final VoidCallback showProgress;
  final VoidCallback newFolder;
  final VoidCallback renameFolder;
  final VoidCallback deleteFolder;
  final VoidCallback markAllRead;
  final VoidCallback toggleFolderPane;
  final VoidCallback toggleReadingPane;
  final VoidCallback cycleSort;
  final VoidCallback cycleZoom;
  final VoidCallback accountSettings;
  final VoidCallback importExport;
  final VoidCallback options;

  /// Switches the app between light and dark mode; hidden when null.
  final VoidCallback? toggleDarkMode;
  final bool darkMode;
}

class WorkspaceShell extends StatefulWidget {
  const WorkspaceShell({
    super.key,
    this.mailDataSource = const DemoMailDataSource(),
    this.darkModeEnabled = false,
    this.onDarkModeChanged,
    this.language = AppLanguage.system,
    this.onLanguageChanged,
    this.loadBuildInfo,
    this.appUpdates,
    this.aiAccess,
    this.systemNotifier = const NoSystemNotifier(),
    this.notificationTaps,
    this.serverProbe,
  });

  final MailDataSource mailDataSource;
  final bool darkModeEnabled;
  final Future<void> Function(bool enabled)? onDarkModeChanged;
  final AppLanguage language;
  final Future<void> Function(AppLanguage language)? onLanguageChanged;
  final Future<MaicentaBuildInfo> Function()? loadBuildInfo;
  final AppUpdateService? appUpdates;
  final AiAccessBackend? aiAccess;
  final SystemNotifier systemNotifier;
  final Listenable? notificationTaps;

  /// Checks whether the accounts' servers can be reached.
  final ServerProbe? serverProbe;

  @override
  State<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<WorkspaceShell>
    with WidgetsBindingObserver {
  WorkspaceModule module = WorkspaceModule.mail;
  int selectedMessage = 0;

  /// The mail the user opened last. Opening marks it read, but unread views
  /// keep showing it until another mail or folder is chosen.
  String? openedMessageId;
  late String selectedFolder;
  late List<DemoMessage> messages;
  late List<MailFolder> folders;
  late List<String> favoriteFolderIds;
  late Set<String> collapsedFolderIds;
  late List<String> folderOrderIds;

  /// The user's order of the accounts, including the local area.
  late List<String> accountOrderIds;
  String query = '';

  /// Text of the search field, also filled in by the advanced search.
  final searchController = TextEditingController();
  List<DemoMessage>? profileSearchResults;
  bool searchInProgress = false;

  /// The search whose words the mail servers are asked about, with where it
  /// looks, while it runs and afterwards; `null` without one.
  String? serverSearchKey;
  bool serverSearchRunning = false;

  /// Whether the running server search is shown; a quick one, such as for
  /// accounts that keep all their mail offline, is not worth a flicker.
  bool serverSearchShown = false;

  /// Matches of the last server search whose text is still on the server.
  int serverSearchRemaining = 0;

  /// Starts the server search once the user stops typing, as each one
  /// signs in to the servers.
  Timer? serverSearchTimer;

  /// Where searches look, chosen next to the search field.
  SearchScope searchScope = SearchScope.allMailboxes;

  /// The folders the active search covers, or `null` for all mail.
  Set<String>? get searchMailboxIds => searchScopeMailboxIds(
    searchScope,
    folders: folders,
    selectedFolder: selectedFolder,
    allInboxesId: allInboxesFolderId,
    largestAccountId: largestAccountId,
    inSpace: activeSpace == null ? null : inActiveSpace,
  );

  /// Searches in [scope] from now on, repeating an active search there.
  void selectSearchScope(SearchScope scope) {
    if (scope == searchScope) return;
    setState(() => searchScope = scope);
    if (query.trim().isNotEmpty && !typedSearchPending) {
      searchWorkspace(query);
    }
  }

  /// Messages whose missing text was already requested in this session, so
  /// a message that has none is not fetched again on every selection.
  final Set<String> contentReloadsTried = {};
  final ContentLoads loadingMessageContents = ContentLoads();
  final Set<String> markingMessagesRead = <String>{};
  bool loadingMoreMessages = false;
  bool synchronizing = false;

  /// Set while an account is being removed: no synchronization may start.
  /// Accounts hidden from the UI while the profile removes them in the
  /// background; snapshots that still contain them are filtered.
  final Set<String> accountsBeingRemoved = {};
  Future<void> accountRemovals = Future<void>.value();
  bool get removingAccount => accountsBeingRemoved.isNotEmpty;

  /// Ends the catalogue continuation loop after the current pass.
  bool stopSynchronizationRequested = false;
  int catalogMessagesRemaining = 0;
  int deltaMailboxesSynchronized = 0;
  int fullMailboxesReconciled = 0;
  int qresyncMailboxesSynchronized = 0;
  Timer? searchDebounce;
  Timer? automaticSyncTimer;

  /// Asks for new mail where the server does not announce it.
  Timer? newMailTimer;

  /// The running checks of the inboxes, by account. They run beside
  /// [synchronize] and never wait for it.
  final Map<String, Future<NewMailCheck>> newMailChecks = {};

  /// Accounts to check once more after the running check, which may have
  /// missed what was announced meanwhile.
  final Set<String> newMailCheckAgain = {};

  /// Accounts whose inbox is being watched, and those among them whose
  /// server announces new mail right now.
  final Set<String> watchedInboxes = {};
  final Set<String> announcingInboxes = {};

  /// Accounts whose server cannot announce new mail.
  final Set<String> silentInboxes = {};

  /// Set when a synchronization is needed after the running one.
  bool synchronizeAgain = false;

  /// Starts the next synchronization while mail is still being downloaded
  /// for offline use.
  Timer? offlineFollowUpTimer;

  /// Message texts and attachments still to download for offline use.
  int offlineItemsRemaining = 0;
  Timer? updateCheckTimer;
  bool updateCheckRunning = false;
  int idleWatcherGeneration = 0;
  int searchGeneration = 0;
  MailListFilter mailFilter = MailListFilter.all;
  MailSort mailSort = MailSort.received;

  /// The order of search results, kept apart from the folders' order.
  MailSort searchSort = MailSort.relevance;

  MailSort get activeSort => query.trim().isNotEmpty ? searchSort : mailSort;

  List<MailSort> get sortChoices =>
      query.trim().isNotEmpty ? MailSort.values : folderSorts;

  /// Messages loaded per size-ordered view (`mailbox:<id>` or
  /// `account:<id>`), the views loaded completely, and the messages that are
  /// only present because of such a view. The latter must not count towards
  /// the date-ordered paging of a folder.
  final Map<String, int> largestLoaded = {};
  final Set<String> largestComplete = {};
  final Set<String> largestLoading = {};
  final Set<String> sizeLoadedIds = {};
  bool _offlineMode = true;

  /// Whether the app stays away from the servers. The AI access learns of
  /// every change: it fetches mail text for AI clients only while online.
  bool get offlineMode => _offlineMode;
  set offlineMode(bool value) {
    _offlineMode = value;
    widget.aiAccess?.setOnline(!value);
  }

  /// How the accounts' servers could be reached last. Anything but
  /// [ServerReach.reachable] means the network is the problem, not an
  /// account: nothing asks for a new sign-in, and [reconnectTimer] waits for
  /// the connection to come back.
  ServerReach serverReach = ServerReach.reachable;
  Timer? reconnectTimer;
  bool reconnectProbeRunning = false;

  /// How often a missing connection is checked.
  static const reconnectInterval = Duration(seconds: 15);

  /// Whether nothing can be fetched right now, by choice or for lack of a
  /// connection.
  bool get cannotFetch => offlineMode || serverReach != ServerReach.reachable;

  /// Records how the servers can be reached and starts or ends waiting for
  /// the connection.
  void setServerReach(ServerReach reach) {
    if (!mounted) return;
    if (reach != serverReach) setState(() => serverReach = reach);
    if (reach == ServerReach.reachable) {
      reconnectTimer?.cancel();
      reconnectTimer = null;
    } else {
      reconnectTimer ??= Timer.periodic(
        reconnectInterval,
        (_) => unawaited(tryReconnect()),
      );
    }
  }

  /// Synchronizes as soon as a server answers again.
  Future<void> tryReconnect() async {
    final probe = widget.serverProbe;
    if (probe == null ||
        offlineMode ||
        synchronizing ||
        reconnectProbeRunning ||
        serverReach == ServerReach.reachable) {
      return;
    }
    reconnectProbeRunning = true;
    try {
      final reach = await probe(accountServers(mailAccounts, davAccounts));
      setServerReach(reach);
      if (!mounted || reach != ServerReach.reachable) return;
    } finally {
      reconnectProbeRunning = false;
    }
    await synchronize(automatic: true);
    if (mounted) restartIdleWatcher();
  }

  /// Finds out whether the [warnings] of a synchronization started at
  /// [startedAt] come from a missing connection. An account that got
  /// through, or a server that rejected a sign-in, proves a connection even
  /// where only a proxy leads out and a direct probe would fail.
  Future<ServerReach> reachAfter(
    Set<String> warnings,
    DateTime startedAt,
  ) async {
    final probe = widget.serverProbe;
    bool since(DateTime? time) => time != null && !time.isBefore(startedAt);
    if (probe == null ||
        warnings.isEmpty ||
        warnings.any((warning) => reauthenticationAccountId(warning) != null) ||
        mailAccounts.any((account) => since(account.lastSyncAt)) ||
        davAccounts.any((account) => since(account.lastSyncAt))) {
      return ServerReach.reachable;
    }
    return probe(accountServers(mailAccounts, davAccounts));
  }

  /// Shows what AI clients changed once they pause.
  Timer? aiAccessChangeTimer;

  /// Whether the user switched offline mode on. Without accounts it is on by
  /// default, which must not silence update checks.
  bool offlineModeChosen = false;
  bool showFolderPane = true;
  bool showReadingPane = true;
  bool calendarEnabled = true;
  DateTime calendarFocus = DateTime.now();
  CalendarView calendarView = CalendarView.week;
  TaskListFilter taskFilter = TaskListFilter.all;
  TaskTopicFilter? taskTopic;
  TaskOrder taskOrder = const TaskOrder();
  String? selectedTaskId;
  String? selectedContactId;
  String contactQuery = '';
  Timer? reminderTimer;

  /// Reminders the user postponed, by reminder key, until the given time.
  final Map<String, DateTime> snoozedReminders = {};

  /// Reminder keys already announced through a system notification.
  final Set<String> notifiedReminderIds = {};
  bool reminderDialogOpen = false;
  late List<DavAccountConfig> davAccounts;

  /// User-defined views; see [WorkspaceSpace].
  List<WorkspaceSpace> spaces = const [];

  /// The space the workspace shows; `null` shows every account.
  String? activeSpaceId;
  late List<WorkspaceCollection> collections;
  double readingZoom = 1;

  /// Widths the user dragged the folder pane and the message list to.
  late MailPaneWidths paneWidths;
  late List<LocalCalendarItem> calendarItems;
  late List<LocalTaskItem> tasks;
  late List<LocalContactItem> contacts;

  /// Addresses mail went to, offered again in the composer's address fields.
  List<RecipientSuggestion> rememberedRecipients = const [];

  /// Bumped whenever [rememberedRecipients] changes, so a slow load does not
  /// overwrite what a send or a removal changed in the meantime.
  int rememberedRecipientsVersion = 0;

  /// The running load of [rememberedRecipients]; changes wait for it so they
  /// build on the stored list instead of replacing it.
  Future<void> rememberedRecipientsLoad = Future.value();
  late List<MailAccountConfig> mailAccounts;
  late int pendingMailOperations;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    selectedFolder = widget.mailDataSource.folders.first.id;
    messages = widget.mailDataSource.messages.toList();
    folders = widget.mailDataSource.folders.toList();
    favoriteFolderIds = widget.mailDataSource.favoriteFolderIds.toList();
    collapsedFolderIds = widget.mailDataSource.collapsedFolderIds.toSet();
    folderOrderIds = widget.mailDataSource.folderOrderIds.toList();
    accountOrderIds = widget.mailDataSource.accountOrderIds.toList();
    calendarItems = widget.mailDataSource.calendarEvents.toList();
    tasks = widget.mailDataSource.tasks.toList();
    contacts = widget.mailDataSource.contacts.toList();
    mailAccounts = widget.mailDataSource.mailAccounts.toList();
    davAccounts = widget.mailDataSource.davAccounts.toList();
    spaces = widget.mailDataSource.spaces.toList();
    activeSpaceId = widget.mailDataSource.activeSpaceId;
    if (!spaces.any((space) => space.id == activeSpaceId)) {
      activeSpaceId = null;
    }
    collections = widget.mailDataSource.collections.toList();
    offlineMode = mailAccounts.isEmpty && davAccounts.isEmpty;
    pendingMailOperations = widget.mailDataSource.pendingMailOperations;
    paneWidths = widget.mailDataSource.paneWidths ?? PaneLimits.defaults;
    reminderTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(checkReminders()),
    );
    widget.notificationTaps?.addListener(onNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      planSystemNotifications();
      unawaited(checkReminders());
    });
    rememberedRecipientsLoad = loadRememberedRecipients();
    if (widget.appUpdates?.supported ?? false) {
      // Hourly ticks; the service decides whether a daily check is due.
      updateCheckTimer = Timer.periodic(
        const Duration(hours: 1),
        (_) => unawaited(checkForUpdates(automatic: true)),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(checkForUpdates(automatic: true));
      });
    }
    if (widget.aiAccess case final aiAccess?) {
      unawaited(watchAiAccessChanges(aiAccess));
    }
    if (widget.mailDataSource.automaticSynchronizationEnabled) {
      automaticSyncTimer = Timer.periodic(
        const Duration(minutes: 5),
        (_) => unawaited(synchronize(automatic: true)),
      );
      newMailTimer = Timer.periodic(newMailInterval, (_) => pollNewMail());
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        watchInboxes();
        await synchronize(automatic: true);
        if (mounted) restartIdleWatcher();
      });
    }
  }

  /// Holds the keyboard focus for the window's shortcuts; selecting a mail
  /// takes it back from the search field so Delete removes the mail.
  final FocusNode workspaceFocus = FocusNode(debugLabel: 'workspace');

  void runShortcut(WorkspaceShortcut shortcut) {
    final mail = module == WorkspaceModule.mail;
    switch (shortcut) {
      case WorkspaceShortcut.newItem:
        unawaited(handleNewItem());
      case WorkspaceShortcut.synchronize:
        unawaited(synchronize());
      case WorkspaceShortcut.reply when mail:
        unawaited(replyToSelected());
      case WorkspaceShortcut.replyAll when mail:
        unawaited(replyAllToSelected());
      case WorkspaceShortcut.forward when mail:
        unawaited(forwardSelected());
      case WorkspaceShortcut.delete when mail:
        unawaited(moveSelectedTo('trash'));
      case WorkspaceShortcut.toggleFlag when mail:
        unawaited(toggleSelectedFlag());
      default:
        break;
    }
  }

  @override
  void dispose() {
    workspaceFocus.dispose();
    searchController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    idleWatcherGeneration += 1;
    searchDebounce?.cancel();
    serverSearchTimer?.cancel();
    automaticSyncTimer?.cancel();
    newMailTimer?.cancel();
    aiAccessChangeTimer?.cancel();
    offlineFollowUpTimer?.cancel();
    reconnectTimer?.cancel();
    updateCheckTimer?.cancel();
    reminderTimer?.cancel();
    widget.notificationTaps?.removeListener(onNotificationTap);
    loadingMessageContents.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.mailDataSource.automaticSynchronizationEnabled) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(resumeAutomaticSynchronization());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      // A window that merely lost the focus or is covered keeps watching:
      // new mail should be there when the user comes back.
      idleWatcherGeneration += 1;
    }
  }

  /// Waits for changes of AI clients for as long as the window lives.
  Future<void> watchAiAccessChanges(AiAccessBackend aiAccess) async {
    var seen = aiAccess.changes;
    while (mounted) {
      final int changes;
      try {
        changes = await aiAccess.waitForChange(seen);
      } on Object {
        // The core waits with a timeout and does not fail; should it, ask
        // again later instead of giving up on showing the changes.
        await Future<void>.delayed(const Duration(seconds: 30));
        continue;
      }
      if (!mounted) return;
      if (changes == seen) continue;
      seen = changes;
      // A client often changes several mails in a row; show them together.
      aiAccessChangeTimer?.cancel();
      aiAccessChangeTimer = Timer(
        const Duration(milliseconds: 500),
        () => unawaited(showAiAccessChanges()),
      );
    }
  }

  /// Shows what AI clients changed and, while online, hands it to the
  /// servers with a synchronization.
  Future<void> showAiAccessChanges() async {
    if (!mounted) return;
    try {
      final snapshot = await widget.mailDataSource.reloadWorkspace();
      if (!mounted) return;
      replaceWorkspace(snapshot);
    } on Object catch (error) {
      if (mounted) showPersistenceError(error);
      return;
    }
    if (offlineMode ||
        mailAccounts.isEmpty ||
        !widget.mailDataSource.automaticSynchronizationEnabled) {
      return;
    }
    if (synchronizing) {
      // The running pass may have missed the change; try again after it.
      aiAccessChangeTimer = Timer(
        const Duration(seconds: 5),
        () => unawaited(showAiAccessChanges()),
      );
      return;
    }
    await synchronize(automatic: true);
  }

  Future<void> resumeAutomaticSynchronization() async {
    await synchronize(automatic: true);
    if (mounted) restartIdleWatcher();
  }

  /// How often inboxes are checked whose server does not announce new mail.
  static const newMailInterval = Duration(minutes: 1);

  bool canCheckNewMail(String accountId) =>
      mounted &&
      !offlineMode &&
      !accountsBeingRemoved.contains(accountId) &&
      mailAccounts.any((account) => account.id == accountId);

  /// Checks the inboxes whose server does not announce new mail.
  void pollNewMail() {
    // While the servers are out of reach, [tryReconnect] looks for them.
    if (cannotFetch) return;
    for (final account in mailAccounts) {
      if (announcingInboxes.contains(account.id) ||
          signInFailures.containsKey(account.id)) {
        continue;
      }
      unawaited(checkNewMail(account.id));
    }
  }

  /// Fetches new mail of one account and shows it at once, whatever else is
  /// being synchronized or downloaded.
  Future<NewMailCheck> checkNewMail(String accountId) {
    final running = newMailChecks[accountId];
    if (running != null) {
      newMailCheckAgain.add(accountId);
      return running;
    }
    final check = fetchNewMail(accountId);
    newMailChecks[accountId] = check;
    return check.whenComplete(() => newMailChecks.remove(accountId));
  }

  Future<NewMailCheck> fetchNewMail(String accountId) async {
    final warnings = <String>{};
    var changed = false;
    var changesQueued = false;
    int? previousRemaining;
    var listings = 0;
    do {
      newMailCheckAgain.remove(accountId);
      while (canCheckNewMail(accountId)) {
        final NewMailOutcome outcome;
        try {
          outcome = await widget.mailDataSource.checkNewMail(accountId);
        } on Object catch (error) {
          warnings.add('$error');
          break;
        }
        warnings.addAll(outcome.warnings);
        changesQueued |= outcome.changesQueued;
        if (outcome.snapshot case final snapshot? when mounted) {
          changed = true;
          showBackgroundChanges(snapshot);
        }
        if (outcome.inboxPending && listings++ < 2) continue;
        final remaining = outcome.messagesRemaining;
        if (remaining == 0 ||
            (previousRemaining != null && remaining >= previousRemaining)) {
          break;
        }
        previousRemaining = remaining;
      }
    } while (newMailCheckAgain.contains(accountId) &&
        canCheckNewMail(accountId));
    if (changesQueued && mounted) {
      if (synchronizing) {
        synchronizeAgain = true;
      } else {
        // Not from within the synchronization that waits for this check.
        Timer.run(() => unawaited(synchronize(automatic: true)));
      }
    }
    return (changed: changed, warnings: warnings);
  }

  /// Shows a snapshot of work done beside the synchronization, whose figures
  /// stay.
  void showBackgroundChanges(WorkspaceDataSnapshot snapshot) {
    final remaining = catalogMessagesRemaining;
    final delta = deltaMailboxesSynchronized;
    final full = fullMailboxesReconciled;
    final qresync = qresyncMailboxesSynchronized;
    replaceWorkspace(snapshot);
    setState(() {
      catalogMessagesRemaining = remaining;
      deltaMailboxesSynchronized = delta;
      fullMailboxesReconciled = full;
      qresyncMailboxesSynchronized = qresync;
    });
  }

  /// The inbox of [accountId], once its folders are known.
  MailFolder? inboxOf(String accountId) => folders
      .where(
        (folder) => folder.accountId == accountId && folder.role == 'inbox',
      )
      .firstOrNull;

  /// Lets the server of every account announce new mail in its inbox, not
  /// only in the folder that is open.
  void watchInboxes() {
    if (!widget.mailDataSource.automaticSynchronizationEnabled) return;
    for (final account in mailAccounts) {
      if (watchedInboxes.contains(account.id) ||
          silentInboxes.contains(account.id) ||
          inboxOf(account.id) == null ||
          !canCheckNewMail(account.id)) {
        continue;
      }
      watchedInboxes.add(account.id);
      unawaited(watchInbox(account.id));
    }
  }

  Future<void> watchInbox(String accountId) async {
    try {
      while (canCheckNewMail(accountId)) {
        final inbox = inboxOf(accountId);
        if (inbox == null) return;
        final waited = Stopwatch()..start();
        final MailboxIdleOutcome outcome;
        announcingInboxes.add(accountId);
        try {
          outcome = await widget.mailDataSource.waitForMailboxChange(inbox.id);
        } on Object {
          // Until the connection is back, [pollNewMail] takes over.
          announcingInboxes.remove(accountId);
          await Future<void>.delayed(
            signInFailures.containsKey(accountId)
                ? const Duration(minutes: 5)
                : const Duration(seconds: 30),
          );
          continue;
        }
        if (!outcome.idleSupported) {
          silentInboxes.add(accountId);
          return;
        }
        if (!outcome.changed || !canCheckNewMail(accountId)) continue;
        final check = await checkNewMail(accountId);
        // A server that keeps announcing what cannot be fetched must not be
        // asked without pause.
        if (!check.changed && waited.elapsed < const Duration(seconds: 15)) {
          announcingInboxes.remove(accountId);
          await Future<void>.delayed(const Duration(seconds: 30));
        }
      }
    } finally {
      watchedInboxes.remove(accountId);
      announcingInboxes.remove(accountId);
    }
  }

  void restartIdleWatcher() {
    idleWatcherGeneration += 1;
    if (!mounted ||
        offlineMode ||
        !widget.mailDataSource.automaticSynchronizationEnabled) {
      return;
    }
    final folder = selectedFolderData;
    if (folder == null ||
        folder.accountId == 'personal' ||
        // [watchInboxes] looks after the inboxes.
        folder.role == 'inbox' ||
        !mailAccounts.any((account) => account.id == folder.accountId)) {
      return;
    }
    final generation = idleWatcherGeneration;
    unawaited(watchMailboxWithIdle(folder.id, generation));
  }

  bool idleWatcherIsCurrent(String mailboxId, int generation) =>
      mounted &&
      !offlineMode &&
      generation == idleWatcherGeneration &&
      selectedFolder == mailboxId;

  Future<void> watchMailboxWithIdle(String mailboxId, int generation) async {
    while (idleWatcherIsCurrent(mailboxId, generation)) {
      try {
        final outcome = await widget.mailDataSource.waitForMailboxChange(
          mailboxId,
        );
        if (!idleWatcherIsCurrent(mailboxId, generation)) return;
        if (!outcome.idleSupported) return;
        if (outcome.changed) {
          while (synchronizing && idleWatcherIsCurrent(mailboxId, generation)) {
            await Future<void>.delayed(const Duration(milliseconds: 250));
          }
          if (!idleWatcherIsCurrent(mailboxId, generation)) return;
          await synchronize(automatic: true);
        }
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 30));
      }
    }
  }

  void selectFolder(String folderId) {
    setState(() {
      selectedFolder = folderId;
      selectedMessage = 0;
      openedMessageId = null;
    });
    // Picking a folder means looking at its mail: a search, also one still
    // being typed, ends and the field is cleared.
    clearSearch();
    unawaited(loadLargestMessages());
    restartIdleWatcher();
  }

  /// Folders whose mails the unread view leaves out: deleted mail, junk,
  /// and server views like Gmail's All Mail that repeat other folders.
  Set<String> get setAsideMailboxIds => {
    for (final folder in folders)
      if (!countsAsUnreadMail(folder)) folder.id,
  };

  /// Whether an unread view lists [message]; the mail opened last stays
  /// until the user moves on, so reading it does not pull it away.
  bool showsAsUnread(DemoMessage message) =>
      message.unread && !message.draft || message.id == openedMessageId;

  /// Whether the message list can hold mail of several folders: searches
  /// cover the whole profile, and virtual views combine folders.
  bool get listMixesFolders =>
      query.trim().isNotEmpty ||
      !folders.any((folder) => folder.id == selectedFolder);

  List<DemoMessage> get filteredMessages {
    final normalized = query.trim().toLowerCase();
    late Iterable<DemoMessage> candidates;
    if (normalized.isNotEmpty) {
      final searchResults = profileSearchResults;
      if (searchResults == null && AdvancedSearch.parse(query).hasFilters) {
        // Filters need the index; its results follow in a moment.
        candidates = const [];
      } else if (searchResults == null) {
        // Until the index answers, a quick look at what the list shows;
        // the text of every mail is left to the index.
        candidates = messages.where(
          (message) =>
              message.sender.toLowerCase().contains(normalized) ||
              message.email.toLowerCase().contains(normalized) ||
              message.subject.toLowerCase().contains(normalized) ||
              message.draftTo.toLowerCase().contains(normalized) ||
              message.draftCc.toLowerCase().contains(normalized) ||
              message.draftBcc.toLowerCase().contains(normalized) ||
              message.preview.toLowerCase().contains(normalized) ||
              message.attachments.any(
                (attachment) =>
                    attachment.fileName.toLowerCase().contains(normalized),
              ),
        );
      } else {
        candidates = searchResults;
      }
      if (searchMailboxIds case final mailboxIds?) {
        candidates = candidates.where(
          (message) => mailboxIds.contains(message.mailboxId),
        );
      }
      // In the Unread and Flagged views, their folder is what they show.
      final inView =
          searchScope == SearchScope.currentFolder ||
          searchScope == SearchScope.subfolders;
      if (inView && selectedFolder == 'virtual.unread') {
        candidates = candidates.where(showsAsUnread);
      } else if (inView && selectedFolder == 'virtual.flagged') {
        candidates = candidates.where((message) => message.flagged);
      }
    } else if (largestAccountId case final accountId?) {
      candidates = messages.where((message) => message.accountId == accountId);
    } else if (selectedFolder == 'virtual.flagged') {
      candidates = messages.where((message) => message.flagged);
    } else if (selectedFolder == 'virtual.unread') {
      final setAside = setAsideMailboxIds;
      candidates = messages.where(
        (message) =>
            showsAsUnread(message) && !setAside.contains(message.mailboxId),
      );
    } else if (selectedFolder == allInboxesFolderId) {
      final inboxes = {
        for (final folder in folders)
          if (folder.role == 'inbox') folder.id,
      };
      candidates = messages.where(
        (message) => inboxes.contains(message.mailboxId),
      );
    } else {
      candidates = messages.where(
        (message) => message.mailboxId == selectedFolder,
      );
    }
    // Searches and virtual folders cover only the active space's accounts.
    if (activeSpace != null) {
      candidates = candidates.where(
        (message) => inActiveSpace(message.accountId),
      );
    }
    candidates = switch (mailFilter) {
      MailListFilter.all => candidates,
      MailListFilter.unread => candidates.where(showsAsUnread),
      MailListFilter.flagged => candidates.where((message) => message.flagged),
    };
    // Older unread and flagged mail is loaded for the views that list only
    // such mail; in a full list it would follow the loaded pages after a gap.
    final listsOnlyMarkedMail =
        mailFilter != MailListFilter.all ||
        selectedFolder == 'virtual.unread' ||
        selectedFolder == 'virtual.flagged';
    if (normalized.isEmpty && !listsOnlyMarkedMail && !sortsBySize) {
      candidates = candidates.where((message) => !message.loadedOutOfOrder);
    }
    final result = candidates.toList();
    if (largestAccountId != null) {
      result.sort(compareBySize);
      return result;
    }
    switch (activeSort) {
      // Search results arrive in the chosen order.
      case MailSort.relevance:
        break;
      // Views such as All Inboxes combine folders that each arrive newest
      // first, so the newest mail of one account could follow older mail
      // of another.
      case MailSort.received:
        sortStably(result, compareByReceived);
      case MailSort.size:
        result.sort(compareBySize);
      case MailSort.sender:
        result.sort((left, right) => left.sender.compareTo(right.sender));
      case MailSort.subject:
        result.sort((left, right) => left.subject.compareTo(right.subject));
    }
    return result;
  }

  /// Searches the profile for [value]: subject, people, text and
  /// attachment names, as Outlook does. Unless [searchServer] is `false`,
  /// the mail servers are then asked about mail whose text is not stored
  /// locally; the matches they name are downloaded and found as well.
  void searchWorkspace(String value, {bool searchServer = true}) {
    searchDebounce?.cancel();
    final generation = ++searchGeneration;
    final normalized = value.trim();
    final stopsServerSearch = searchServer || normalized.isEmpty;
    if (stopsServerSearch) {
      serverSearchTimer?.cancel();
      if (serverSearchRunning) {
        unawaited(widget.mailDataSource.cancelServerSearch());
      }
    }
    setState(() {
      query = value;
      selectedMessage = 0;
      // The previous results stay until the new ones are in, so the list
      // does not fall back to scanning every mail in between.
      if (normalized.isEmpty) profileSearchResults = null;
      searchInProgress = normalized.isNotEmpty;
      if (stopsServerSearch) {
        serverSearchKey = null;
        serverSearchRunning = false;
        serverSearchShown = false;
        serverSearchRemaining = 0;
      }
    });
    if (normalized.isEmpty) return;
    unawaited(() async {
      final shown = await runProfileSearch(normalized, generation);
      if (!shown || !searchServer || !mounted) return;
      final key = serverSearchKeyFor(normalized);
      serverSearchTimer?.cancel();
      serverSearchTimer = Timer(const Duration(milliseconds: 700), () {
        if (!mounted ||
            typedSearchPending ||
            query.trim() != normalized ||
            serverSearchKeyFor(normalized) != key) {
          return;
        }
        unawaited(searchServers(normalized));
      });
    }());
  }

  /// Empties the search field and shows the mail of the folder again.
  void clearSearch() {
    if (query.isEmpty && searchController.text.isEmpty && !typedSearchPending) {
      return;
    }
    searchController.clear();
    searchWorkspace('');
  }

  /// How long typing in the search field pauses before the search runs.
  static const searchTypingPause = Duration(milliseconds: 400);

  /// Searches for what is typed in the search field once typing pauses for
  /// [searchTypingPause], so not every keystroke searches the text of every
  /// mail. Until then the current results stay; clearing the field shows
  /// all mail at once.
  void searchAsTyped(String value) {
    searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      searchWorkspace(value);
      return;
    }
    if (!searchInProgress) setState(() => searchInProgress = true);
    searchDebounce = Timer(searchTypingPause, () {
      if (mounted) searchWorkspace(value);
    });
  }

  /// Whether typed words still wait for [searchTypingPause].
  bool get typedSearchPending => searchDebounce?.isActive ?? false;

  /// Runs the profile search and shows its results; `false` when it failed
  /// or a newer search replaced it. With [keepSelection] the selected mail
  /// stays selected, for results that only grew.
  Future<bool> runProfileSearch(
    String normalized,
    int generation, {
    bool keepSelection = false,
  }) async {
    final mailboxIds = searchMailboxIds;
    if (mailboxIds?.isEmpty ?? false) {
      if (!mounted || generation != searchGeneration) return false;
      setState(() {
        profileSearchResults = const [];
        searchInProgress = false;
        selectedMessage = 0;
      });
      return false;
    }
    try {
      final results = await widget.mailDataSource.searchMessages(
        normalized,
        includeContent: true,
        newestFirst: searchSort == MailSort.received,
        mailboxIds: mailboxIds,
      );
      if (!mounted || generation != searchGeneration) return false;
      final selectedId = keepSelection ? selectedMail?.id : null;
      setState(() {
        profileSearchResults = results;
        searchInProgress = false;
        final kept = selectedId == null
            ? -1
            : filteredMessages.indexWhere(
                (message) => message.id == selectedId,
              );
        selectedMessage = kept < 0 ? 0 : kept;
      });
      return true;
    } on Object catch (error) {
      if (!mounted || generation != searchGeneration) return false;
      setState(() {
        searchInProgress = false;
        profileSearchResults = null;
      });
      showNotice(
        context.l10n.shellSearchFailed('$error'),
        tone: NoticeTone.warning,
      );
      return false;
    }
  }

  /// Which search a server search belongs to: its words and where it looks.
  String serverSearchKeyFor(String normalized) {
    final mailboxIds = searchMailboxIds?.toList()?..sort();
    return '$normalized\u0000${mailboxIds?.join('\u0000') ?? '*'}';
  }

  /// Asks the mail servers about mail whose text is not stored locally and,
  /// when they downloaded matches, searches the profile again.
  Future<void> searchServers(String normalized) async {
    final mailboxIds = searchMailboxIds;
    if (typedSearchPending ||
        query.trim() != normalized ||
        (mailboxIds?.isEmpty ?? false)) {
      return;
    }
    final key = serverSearchKeyFor(normalized);
    setState(() {
      serverSearchKey = key;
      serverSearchRunning = true;
      serverSearchShown = false;
      serverSearchRemaining = 0;
    });
    serverSearchTimer?.cancel();
    serverSearchTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted || serverSearchKey != key || !serverSearchRunning) return;
      setState(() => serverSearchShown = true);
    });
    var outcome = ServerSearchOutcome.none;
    try {
      outcome = await widget.mailDataSource.searchServerMessages(
        normalized,
        mailboxIds: mailboxIds,
      );
    } on Object {
      // The local results stand on their own; a server that cannot be
      // searched is retried with the next search.
    }
    if (!mounted || serverSearchKey != key) return;
    serverSearchTimer?.cancel();
    setState(() {
      serverSearchRunning = false;
      serverSearchShown = false;
      serverSearchRemaining = outcome.remaining;
    });
    if (outcome.downloaded > 0 &&
        query.trim() == normalized &&
        !typedSearchPending) {
      await runProfileSearch(
        normalized,
        ++searchGeneration,
        keepSelection: true,
      );
    }
  }

  /// What the message list says about the server search, if anything.
  Widget? get serverSearchNotice {
    if (query.trim().isEmpty || serverSearchKey == null) return null;
    final running = serverSearchRunning && serverSearchShown;
    if (!running && (serverSearchRunning || serverSearchRemaining == 0)) {
      return null;
    }
    return ServerSearchNotice(
      running: running,
      remaining: serverSearchRemaining,
      onLoadMore: () => unawaited(searchServers(query.trim())),
    );
  }

  /// Opens the advanced search with the current search and runs the
  /// search it returns, written into the search field.
  Future<void> openAdvancedSearch() async {
    final search = await showAdvancedSearchDialog(
      context,
      initial: AdvancedSearch.parse(query),
    );
    if (search == null || !mounted) return;
    final english = Localizations.localeOf(context).languageCode == 'en';
    final text = search.toQuery(english: english);
    searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    searchWorkspace(text);
  }

  Future<void> selectMessage(int index) async {
    final visible = filteredMessages;
    if (index < 0 || index >= visible.length) {
      setState(() => selectedMessage = index);
      return;
    }
    final message = visible[index];
    setState(() {
      // The mail opened before may leave an unread view now, which moves
      // the chosen one up a row.
      openedMessageId = message.id;
      selectedMessage = filteredMessages.indexWhere(
        (entry) => entry.id == message.id,
      );
    });
    // Synchronization caches only part of each mailbox's content, and an
    // older cache entry may hold no readable text. Its text is what the
    // reader waits for, so fetching it starts first, once, and marking the
    // mail read runs alongside.
    final contentLoad =
        message.contentComplete ||
            hasDisplayableMessageText(message.body, message.plainText) ||
            hasBlockedRemoteImages(message.body)
        ? null
        : loadMissingContent(message);
    if (message.unread &&
        !message.draft &&
        markingMessagesRead.add(message.id)) {
      try {
        await persistMessageUpdate(message.copyWith(unread: false));
      } finally {
        markingMessagesRead.remove(message.id);
      }
      if (!mounted) return;
    }
    final loaded = await contentLoad;
    if (loaded == null || !mounted) return;
    // Marking the mail read may have finished after the text arrived and put
    // back the copy without it.
    final current = messages
        .where((entry) => entry.id == loaded.id)
        .firstOrNull;
    if (current == null || current.body == loaded.body) return;
    final merged = loaded.copyWith(
      mailboxId: current.mailboxId,
      unread: current.unread,
      flagged: current.flagged,
    );
    setState(() {
      messages = [
        for (final entry in messages) entry.id == merged.id ? merged : entry,
      ];
      profileSearchResults = profileSearchResults
          ?.map((entry) => entry.id == merged.id ? merged : entry)
          .toList();
    });
  }

  /// Fetches the text of a mail opened without any, once per mail: when the
  /// server had none either, opening it again does not ask again.
  Future<DemoMessage?> loadMissingContent(DemoMessage message) async {
    if (message.accountId == 'personal' ||
        message.contentComplete ||
        cannotFetch ||
        !contentReloadsTried.add(message.id)) {
      return null;
    }
    return reloadMessageContent(message, automatic: true);
  }

  /// Fetches the text of [message] from the server. An [automatic] load,
  /// started by opening the mail, shows its progress in the reading pane
  /// instead of a notice.
  Future<DemoMessage?> reloadMessageContent(
    DemoMessage message, {
    bool automatic = false,
  }) async {
    if (message.accountId == 'personal' ||
        loadingMessageContents.contains(message.id)) {
      return null;
    }
    if (cannotFetch) {
      showNotice(
        context.l10n.shellContentNotAvailableOffline,
        tone: NoticeTone.warning,
      );
      return null;
    }
    loadingMessageContents.add(message.id);
    if (!automatic) showNotice(context.l10n.shellLoadingContent);
    try {
      final loaded = await widget.mailDataSource.loadMessageContent(message);
      if (!mounted) return null;
      return applyDownloadedMessage(message, loaded);
    } on Object catch (error) {
      if (!mounted) return null;
      if (!offerSignInAgain(error)) {
        showInformation(
          context.l10n.shellContentUnavailableTitle,
          context.l10n.shellContentUnavailableMessage('$error'),
        );
      }
      return null;
    } finally {
      loadingMessageContents.remove(message.id);
    }
  }

  /// Puts a message downloaded again from the server into the list, or
  /// removes it when [loadedFromSource] is `null` because the server no
  /// longer has it.
  DemoMessage? applyDownloadedMessage(
    DemoMessage message,
    DemoMessage? loadedFromSource,
  ) {
    if (loadedFromSource == null) {
      setState(() {
        final previous = messages
            .where((entry) => entry.id == message.id)
            .firstOrNull;
        _adjustFolderCounters(previous, null);
        messages.removeWhere((entry) => entry.id == message.id);
        profileSearchResults?.removeWhere((entry) => entry.id == message.id);
        final remaining = filteredMessages.length;
        selectedMessage = remaining == 0
            ? 0
            : selectedMessage.clamp(0, remaining - 1);
      });
      ScaffoldMessenger.of(context).clearSnackBars();
      showNotice(
        context.l10n.shellMessageRemovedOnServer,
        tone: NoticeTone.warning,
      );
      return null;
    }
    // Read and flag changes made while the text was on its way win.
    final current =
        messages.where((entry) => entry.id == message.id).firstOrNull ??
        message;
    final loaded = loadedFromSource.copyWith(
      mailboxId: current.mailboxId,
      unread: current.unread,
      flagged: current.flagged,
    );
    setState(() {
      final previous = messages
          .where((entry) => entry.id == loaded.id)
          .firstOrNull;
      _adjustFolderCounters(previous, loaded);
      messages = messages
          .map((entry) => entry.id == loaded.id ? loaded : entry)
          .toList();
      profileSearchResults = profileSearchResults
          ?.map((entry) => entry.id == loaded.id ? loaded : entry)
          .toList();
    });
    return loaded;
  }

  /// Downloads what a server draft still lacks so the composer can open
  /// it with its text and every attachment. Offline, or when part of it
  /// cannot be downloaded, the draft stays read-only and the user learns
  /// why.
  Future<DemoMessage?> prepareDraftForEditing(DemoMessage draft) async {
    final l10n = context.l10n;
    if (offlineMode) {
      showInformation(
        l10n.shellDraftNotEditableTitle,
        l10n.shellDraftNotEditableMessage,
      );
      return null;
    }
    if (!loadingMessageContents.add(draft.id)) return null;
    showNotice(l10n.shellDraftPreparing);
    try {
      final prepared = await widget.mailDataSource.prepareDraftForEditing(
        draft,
      );
      if (!mounted) return null;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      return applyDownloadedMessage(draft, prepared);
    } on Object catch (error) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (!offerSignInAgain(error)) {
        showInformation(
          l10n.shellDraftNotEditableTitle,
          l10n.shellDraftPrepareFailed('$error'),
        );
      }
      return null;
    } finally {
      loadingMessageContents.remove(draft.id);
    }
  }

  WorkspaceSpace? get activeSpace =>
      spaces.where((space) => space.id == activeSpaceId).firstOrNull;

  /// Whether the active space shows [accountId]; "All" shows everything.
  bool inActiveSpace(String accountId) =>
      activeSpace?.contains(accountId) ?? true;

  /// The account a calendar, task list or address book belongs to; local
  /// items (no collection) belong to the local area.
  String accountOfCollection(String? collectionId) {
    if (collectionId == null) return localAreaAccountId;
    return collections
            .where((collection) => collection.id == collectionId)
            .firstOrNull
            ?.accountId ??
        localAreaAccountId;
  }

  bool collectionInActiveSpace(String? collectionId) =>
      inActiveSpace(accountOfCollection(collectionId));

  /// Loaded mails of the accounts the active space shows.
  Iterable<DemoMessage> get spaceMessages =>
      messages.where((message) => inActiveSpace(message.accountId));

  /// The folder to open when the selected one is not part of the space:
  /// the first visible favorite, else the first visible inbox or folder.
  String? firstFolderInSpace() {
    final visible = folders
        .where((folder) => inActiveSpace(folder.accountId))
        .toList();
    if (visible.isEmpty) return null;
    for (final id in favoriteFolderIds) {
      if (visible.any((folder) => folder.id == id)) return id;
    }
    return (visible.where((folder) => folder.role == 'inbox').firstOrNull ??
            visible.first)
        .id;
  }

  Future<void> selectSpace(String? spaceId) async {
    if (spaceId == activeSpaceId) return;
    final previousFolder = selectedFolder;
    setState(() {
      activeSpaceId = spaceId;
      final current = folders
          .where((folder) => folder.id == selectedFolder)
          .firstOrNull;
      if (!selectedFolder.startsWith('virtual.') &&
          (current == null || !inActiveSpace(current.accountId))) {
        selectedFolder = firstFolderInSpace() ?? selectedFolder;
      }
      selectedMessage = 0;
    });
    if (selectedFolder != previousFolder) restartIdleWatcher();
    // Like opening another folder, switching spaces ends a running or
    // pending search. Do not silently send its words to the new accounts.
    clearSearch();
    try {
      await widget.mailDataSource.saveActiveSpace(spaceId);
    } on Object catch (error) {
      showPersistenceError(error);
    }
  }

  List<SpaceAccountOption> spaceAccountOptions(AppLocalizations l10n) => [
    SpaceAccountOption(
      id: localAreaAccountId,
      label: l10n.localArea,
      detail: l10n.spacesKindLocal,
      icon: Icons.computer_outlined,
    ),
    for (final account in mailAccounts)
      SpaceAccountOption(
        id: account.id,
        label: account.displayName,
        detail: '${l10n.spacesKindMail} · ${account.email}',
        icon: Icons.mail_outline,
      ),
    for (final account in davAccounts)
      SpaceAccountOption(
        id: account.id,
        label: account.displayName,
        detail: l10n.spacesKindDav,
        icon: Icons.event_outlined,
      ),
  ];

  /// Drops a removed account from every space that listed it.
  Future<void> forgetAccountInSpaces(String accountId) async {
    if (!spaces.any((space) => space.contains(accountId))) return;
    final updated = [
      for (final space in spaces)
        space.copyWith(
          accountIds: space.accountIds.where((id) => id != accountId).toList(),
        ),
    ];
    setState(() => spaces = updated);
    try {
      await widget.mailDataSource.saveSpaces(updated);
    } on Object catch (error) {
      showPersistenceError(error);
    }
  }

  Future<void> manageSpaces() async {
    final result = await showSpacesDialog(
      context,
      spaces: spaces,
      accounts: spaceAccountOptions(context.l10n),
      initialSpaceId: activeSpaceId,
    );
    if (result == null || !mounted) return;
    final previous = spaces;
    setState(() => spaces = result);
    try {
      await widget.mailDataSource.saveSpaces(result);
    } on Object catch (error) {
      if (mounted) setState(() => spaces = previous);
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    if (activeSpaceId != null &&
        !result.any((space) => space.id == activeSpaceId)) {
      await selectSpace(null);
    } else {
      // Assignments may have changed: keep the selection inside the space.
      final current = folders
          .where((folder) => folder.id == selectedFolder)
          .firstOrNull;
      if (current != null && !inActiveSpace(current.accountId)) {
        setState(() {
          selectedFolder = firstFolderInSpace() ?? selectedFolder;
          selectedMessage = 0;
        });
        restartIdleWatcher();
      }
    }
    if (mounted) showNotice(context.l10n.spacesSaved, tone: NoticeTone.success);
  }

  List<MailFolder> get visibleFolders {
    return folders.where((folder) => inActiveSpace(folder.accountId)).map((
      folder,
    ) {
      final loaded = messages.where(
        (message) => message.mailboxId == folder.id,
      );
      final loadedTotal = loaded.length;
      return folder.copyWith(
        totalCount: folder.totalCount < loadedTotal
            ? loadedTotal
            : folder.totalCount,
        unreadCount: folder.unreadCount,
      );
    }).toList();
  }

  void _adjustFolderCounters(DemoMessage? before, DemoMessage? after) {
    void adjust(String mailboxId, {required int total, required int unread}) {
      final index = folders.indexWhere((folder) => folder.id == mailboxId);
      if (index < 0) return;
      final folder = folders[index];
      final totalCount = folder.totalCount + total;
      final unreadCount = folder.unreadCount + unread;
      folders[index] = folder.copyWith(
        totalCount: totalCount < 0 ? 0 : totalCount,
        unreadCount: unreadCount < 0 ? 0 : unreadCount,
      );
    }

    if (before?.mailboxId == after?.mailboxId &&
        before != null &&
        after != null) {
      adjust(
        before.mailboxId,
        total: 0,
        unread:
            (after.unread && !after.draft ? 1 : 0) -
            (before.unread && !before.draft ? 1 : 0),
      );
      return;
    }
    if (before != null) {
      adjust(
        before.mailboxId,
        total: -1,
        unread: before.unread && !before.draft ? -1 : 0,
      );
    }
    if (after != null) {
      adjust(
        after.mailboxId,
        total: 1,
        unread: after.unread && !after.draft ? 1 : 0,
      );
    }
  }

  MailFolder? get selectedFolderData {
    for (final folder in folders) {
      if (folder.id == selectedFolder) return folder;
    }
    return null;
  }

  /// Messages of a folder loaded in date order, see [sizeLoadedIds] and
  /// [DemoMessage.loadedOutOfOrder].
  int dateLoadedCount(MailFolder folder) => messages
      .where(
        (message) =>
            message.mailboxId == folder.id &&
            !message.loadedOutOfOrder &&
            !sizeLoadedIds.contains(message.id),
      )
      .length;

  bool get canLoadMoreMessages {
    if (sizeScope case final scope?) {
      return !largestComplete.contains(sizeScopeKey(scope));
    }
    final folder = selectedFolderData;
    if (folder == null || query.trim().isNotEmpty) return false;
    return dateLoadedCount(folder) < folder.totalCount;
  }

  /// The account in the "largest emails" view, if it is shown.
  bool get sortsBySize =>
      activeSort == MailSort.size || largestAccountId != null;

  String? get largestAccountId =>
      selectedFolder.startsWith(largestMessagesFolderPrefix)
      ? selectedFolder.substring(largestMessagesFolderPrefix.length)
      : null;

  /// The account and, for a single folder, the mailbox whose messages are
  /// listed largest first; `null` when the list is not ordered by size.
  (String, String?)? get sizeScope {
    if (query.trim().isNotEmpty) return null;
    if (largestAccountId case final accountId?) return (accountId, null);
    if (mailSort != MailSort.size) return null;
    final folder = selectedFolderData;
    return folder == null ? null : (folder.accountId, folder.id);
  }

  String sizeScopeKey((String, String?) scope) => switch (scope) {
    (final accountId, null) => 'account:$accountId',
    (_, final String mailboxId) => 'mailbox:$mailboxId',
  };

  /// Loads the largest messages of the size-ordered view: the first page
  /// once, or the next page when [more] is set. Smaller messages may already
  /// be loaded, so the first pages are what makes the order reliable.
  Future<void> loadLargestMessages({bool more = false}) async {
    final scope = sizeScope;
    if (scope == null) return;
    final key = sizeScopeKey(scope);
    if (largestComplete.contains(key) || !largestLoading.add(key)) return;
    if (!more && largestLoaded.containsKey(key)) {
      largestLoading.remove(key);
      return;
    }
    const pageSize = 100;
    setState(() => loadingMoreMessages = true);
    try {
      final offset = largestLoaded[key] ?? 0;
      final page = await widget.mailDataSource.loadLargestMessages(
        scope.$1,
        mailboxId: scope.$2,
        offset: offset,
        limit: pageSize,
      );
      if (!mounted) return;
      final knownIds = messages.map((message) => message.id).toSet();
      setState(() {
        for (final message in page) {
          if (knownIds.add(message.id)) {
            messages.add(message);
            sizeLoadedIds.add(message.id);
          }
        }
        largestLoaded[key] = offset + page.length;
        if (page.length < pageSize) largestComplete.add(key);
      });
    } on Object catch (error) {
      if (mounted) {
        showNotice(
          context.l10n.shellLoadOlderFailed('$error'),
          tone: NoticeTone.warning,
        );
      }
    } finally {
      largestLoading.remove(key);
      if (mounted) {
        setState(() => loadingMoreMessages = largestLoading.isNotEmpty);
      }
    }
  }

  void showLargestMessages(String accountId) {
    selectFolder('$largestMessagesFolderPrefix$accountId');
  }

  void changeSort(MailSort value) {
    if (query.trim().isNotEmpty) {
      // Relevance and date pick different results under the limit, so the
      // search runs again; other orders sort the results in place.
      final newestFirstChanged =
          (value == MailSort.received) != (searchSort == MailSort.received);
      setState(() {
        searchSort = value;
        selectedMessage = 0;
      });
      if (newestFirstChanged && !typedSearchPending) {
        // The order does not change what the servers find.
        searchWorkspace(query, searchServer: false);
      }
      return;
    }
    setState(() {
      mailSort = value;
      selectedMessage = 0;
    });
    unawaited(loadLargestMessages());
  }

  Future<void> loadMoreMessages() async {
    if (sizeScope != null) {
      await loadLargestMessages(more: true);
      return;
    }
    final folder = selectedFolderData;
    if (folder == null || loadingMoreMessages || !canLoadMoreMessages) return;
    final offset = dateLoadedCount(folder);
    setState(() => loadingMoreMessages = true);
    try {
      final page = await widget.mailDataSource.loadMailboxMessages(
        folder.id,
        offset: offset,
      );
      if (!mounted) return;
      final known = {
        for (final (index, message) in messages.indexed) message.id: index,
      };
      setState(() {
        for (final message in page) {
          // A message loaded ahead of its page or by size is now part of the
          // date order, so the next page starts after it.
          sizeLoadedIds.remove(message.id);
          if (known[message.id] case final index?) {
            if (messages[index].loadedOutOfOrder) {
              messages[index] = messages[index].copyWith(
                loadedOutOfOrder: false,
              );
            }
          } else {
            known[message.id] = messages.length;
            messages.add(message);
          }
        }
      });
    } on Object catch (error) {
      if (mounted) {
        showNotice(
          context.l10n.shellLoadOlderFailed('$error'),
          tone: NoticeTone.warning,
        );
      }
    } finally {
      if (mounted) {
        setState(() => loadingMoreMessages = false);
      }
    }
  }

  void selectModule(WorkspaceModule value) {
    setState(() => module = value);
  }

  DemoMessage? get selectedMail {
    final messages = filteredMessages;
    if (messages.isEmpty) return null;
    return messages[selectedMessage.clamp(0, messages.length - 1)];
  }

  Future<void> replyToSelected() async {
    final message = selectedMail;
    if (message == null) return;
    await replyToMessage(message);
  }

  Future<void> replyAllToSelected() async {
    final message = selectedMail;
    if (message == null) return;
    await replyAllToMessage(message);
  }

  Future<void> replyAllToMessage(DemoMessage message) async {
    await replyToMessage(message, replyAll: true);
  }

  Future<void> replyToMessage(
    DemoMessage message, {
    bool replyAll = false,
  }) async {
    if (message.draft) {
      showNotice(context.l10n.shellDraftsOpenWithEdit);
      return;
    }
    final ownAddresses = {
      for (final account in mailAccounts)
        for (final identity in account.senderIdentities)
          identity.address.toLowerCase(),
    };
    final copiedRecipients = replyAll
        ? <String>{
                ...parseRecipientList(message.toRecipients),
                ...parseRecipientList(message.ccRecipients),
              }
              .where(
                (recipient) =>
                    recipientAddress(recipient).toLowerCase() !=
                        message.email.toLowerCase() &&
                    !ownAddresses.contains(
                      recipientAddress(recipient).toLowerCase(),
                    ),
              )
              .toList()
        : const <String>[];
    final result = await showComposeWindow(
      context,
      initialEditorDeltaJson: quotedMessageDelta(message)?.deltaJson ?? '',
      initialTo: message.email,
      initialCc: copiedRecipients.join('; '),
      initialSubject: prefixedSubject(message.subject, 'Re:'),
      initialBody: quotedMessage(message),
      initialAccountId: message.accountId,
      initialFromAddress: replySenderAddress(
        accountById(message.accountId),
        message,
      ),
      senders: composeSenders(mailAccounts),
      onOpenAttachment: openComposeAttachment,
      recipientSuggestions: composeRecipientSuggestions,
      onForgetRecipient: forgetRememberedRecipient,
    );
    await handleComposeResult(
      result,
      answers: MailAnswer(messageId: message.id, forward: false),
    );
  }

  Future<void> forwardSelected() async {
    final message = selectedMail;
    if (message == null) return;
    await forwardMessage(message);
  }

  Future<void> forwardMessage(DemoMessage message) async {
    if (message.draft) {
      showNotice(
        context.l10n.shellDraftCannotBeForwarded,
        tone: NoticeTone.warning,
      );
      return;
    }
    // A forward carries the attachments along, as mail clients do. They are
    // copied out of the profile, or downloaded first, and then sent and
    // stored like files the user picked.
    final l10n = context.l10n;
    var forwarded = ForwardedAttachments.none;
    if (message.attachments.isNotEmpty) {
      showNotice(l10n.shellForwardLoadingAttachments);
      forwarded = await copyForwardedAttachments(
        message.attachments,
        widget.mailDataSource.exportAttachment,
      );
      if (!mounted) {
        await forwarded.dispose();
        return;
      }
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (forwarded.failed.isNotEmpty) {
        showNotice(
          l10n.shellForwardAttachmentsMissing(
            forwarded.failed.length,
            forwarded.failed.join(', '),
          ),
          tone: NoticeTone.warning,
        );
      }
    }
    final quoted = quotedMessageDelta(
      message,
      attachments: forwarded.attachments,
    );
    if (quoted != null && quoted.simplified) {
      showNotice(l10n.shellFormattingSimplified, tone: NoticeTone.warning);
    }
    try {
      final result = await showComposeWindow(
        context,
        initialEditorDeltaJson: quoted?.deltaJson ?? '',
        initialSubject: prefixedSubject(message.subject, 'Fwd:'),
        initialBody: quotedMessage(message),
        initialAccountId: message.accountId,
        initialFromAddress: replySenderAddress(
          accountById(message.accountId),
          message,
        ),
        initialAttachments: forwarded.attachments,
        senders: composeSenders(mailAccounts),
        onOpenAttachment: openComposeAttachment,
        recipientSuggestions: composeRecipientSuggestions,
        onForgetRecipient: forgetRememberedRecipient,
      );
      await handleComposeResult(
        result,
        answers: MailAnswer(messageId: message.id, forward: true),
      );
    } finally {
      await forwarded.dispose();
    }
  }

  Future<void> createMail() async {
    await handleComposeResult(
      await showComposeWindow(
        context,
        senders: composeSenders(mailAccounts),
        onOpenAttachment: openComposeAttachment,
        recipientSuggestions: composeRecipientSuggestions,
        onForgetRecipient: forgetRememberedRecipient,
      ),
    );
  }

  Future<void> editSelectedDraft() async {
    final message = selectedMail;
    if (message == null || !message.draft) return;
    await editDraftMessage(message);
  }

  Future<void> editDraftMessage(DemoMessage draft) async {
    if (!draft.draft) return;
    final message = draft.editableDraft
        ? draft
        : await prepareDraftForEditing(draft);
    if (message == null || !mounted) return;
    final initialAttachments = message.attachments
        .where((attachment) => attachment.availableLocally)
        .map(
          (attachment) => ComposeAttachment(
            path: '',
            name: attachment.fileName,
            size: attachment.sizeBytes,
            storedAttachmentId: attachment.id,
          ),
        )
        .toList(growable: false);
    // A draft from the server or another program has no editor document.
    var editorDeltaJson = message.editorDeltaJson;
    if (editorDeltaJson.isEmpty) {
      final content = messageContent(message, attachments: initialAttachments);
      if (content != null) {
        editorDeltaJson = jsonEncode(content.operations);
        if (content.simplified) {
          showNotice(
            context.l10n.shellFormattingSimplified,
            tone: NoticeTone.warning,
          );
        }
      }
    }
    final result = await showComposeWindow(
      context,
      initialTo: message.draftTo,
      initialCc: message.draftCc,
      initialBcc: message.draftBcc,
      initialSubject: message.subject,
      initialBody: message.plainText,
      initialAccountId: message.accountId,
      initialFromAddress: message.email,
      initialEditorDeltaJson: editorDeltaJson,
      initialAttachments: initialAttachments,
      initialHighImportance: message.flagged,
      senders: composeSenders(mailAccounts),
      onOpenAttachment: openComposeAttachment,
      recipientSuggestions: composeRecipientSuggestions,
      onForgetRecipient: forgetRememberedRecipient,
    );
    await handleComposeResult(result, replacingDraft: message);
  }

  /// Loads the addresses mail went to for the composer's suggestions.
  Future<void> loadRememberedRecipients() async {
    final version = rememberedRecipientsVersion;
    try {
      final loaded = await widget.mailDataSource.loadRecipientSuggestions();
      if (!mounted || version != rememberedRecipientsVersion) return;
      setState(() => rememberedRecipients = loaded);
    } on Object catch (error, stack) {
      // Suggestions are a convenience; writing mail works without them.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'maicenta',
          context: ErrorDescription('while loading recipient suggestions'),
        ),
      );
    }
  }

  /// Everything the composer suggests: addresses mail went to and the
  /// email addresses of the contacts.
  List<RecipientSuggestion> get composeRecipientSuggestions =>
      combineRecipientSuggestions(rememberedRecipients, [
        for (final contact in contacts)
          for (final email in contact.emails)
            (name: contact.name, address: email.address),
      ]);

  void rememberSentRecipients(ComposeResult result) {
    final recipients = [
      ...parseRecipientList(result.to),
      ...parseRecipientList(result.cc),
      ...parseRecipientList(result.bcc),
    ];
    if (recipients.isEmpty) return;
    final sentAtMs = DateTime.now().millisecondsSinceEpoch;
    updateRememberedRecipients(
      (remembered) => rememberRecipients(remembered, recipients, sentAtMs),
    );
  }

  void forgetRememberedRecipient(RecipientSuggestion suggestion) {
    updateRememberedRecipients(
      (remembered) => forgetRecipient(remembered, suggestion.address),
    );
  }

  /// Changes the addresses mail went to once they are loaded, and stores
  /// the result.
  void updateRememberedRecipients(
    List<RecipientSuggestion> Function(List<RecipientSuggestion>) change,
  ) {
    unawaited(() async {
      await rememberedRecipientsLoad;
      final next = change(rememberedRecipients);
      rememberedRecipientsVersion += 1;
      if (mounted) setState(() => rememberedRecipients = next);
      try {
        await widget.mailDataSource.saveRecipientSuggestions(next);
      } on Object catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'maicenta',
            context: ErrorDescription('while saving recipient suggestions'),
          ),
        );
      }
    }());
  }

  Future<void> handleComposeResult(
    ComposeResult? result, {
    DemoMessage? replacingDraft,
    MailAnswer? answers,
  }) async {
    if (result == null) return;
    try {
      MailAccountConfig? outgoingAccount;
      for (final account in mailAccounts) {
        if (account.id == result.accountId) {
          outgoingAccount = account;
          break;
        }
      }
      final outgoingSender = outgoingAccount?.senderFor(result.fromAddress);
      var effectiveDisposition = result.disposition;
      var sentThroughSmtp = false;
      SentMail? sent;
      if (result.disposition == ComposeDisposition.sent &&
          outgoingAccount != null) {
        if (offlineMode) {
          effectiveDisposition = ComposeDisposition.draft;
          showNotice(
            context.l10n.shellOfflineSavedAsDraft,
            tone: NoticeTone.success,
          );
        } else {
          final to = parseRecipientList(result.to);
          final cc = parseRecipientList(result.cc);
          final bcc = parseRecipientList(result.bcc);
          try {
            sent = await widget.mailDataSource.sendAccountMessage(
              accountId: outgoingAccount.id,
              fromAddress: outgoingSender?.address,
              to: to,
              cc: cc,
              bcc: bcc,
              subject: result.subject,
              plainText: result.plainText,
              htmlText: result.htmlText,
              attachmentPaths: result.attachmentPaths,
              storedAttachmentIds: result.storedAttachmentIds,
              highImportance: result.highImportance,
              answers: answers,
              inlineImages: result.inlineImages,
            );
            sentThroughSmtp = true;
          } on Object catch (error) {
            if (!mounted) return;
            if (!offerSignInAgain(error)) {
              showInformation(
                context.l10n.shellSmtpSendFailedTitle,
                context.l10n.shellSmtpSendFailedMessage('$error'),
              );
            }
            return;
          }
        }
      }
      if (effectiveDisposition == ComposeDisposition.sent) {
        rememberSentRecipients(result);
      }
      final mailboxRole = effectiveDisposition == ComposeDisposition.sent
          ? 'sent'
          : 'drafts';
      final accountId = outgoingAccount?.id ?? 'personal';
      final mailboxId = folderIdForRole(mailboxRole, accountId: accountId);
      final plainText = result.plainText.isEmpty
          ? appL10n.shellEmptyMessage
          : result.plainText;
      final normalized = plainText.replaceAll(RegExp(r'\s+'), ' ').trim();
      final preview = normalized.length > 120
          ? '${normalized.substring(0, 120)}…'
          : normalized;
      final message = DemoMessage(
        id:
            replacingDraft?.id ??
            'local.${DateTime.now().microsecondsSinceEpoch}',
        accountId: accountId,
        mailboxId: mailboxId,
        sender: effectiveDisposition == ComposeDisposition.sent
            ? appL10n.shellSenderMe
            : appL10n.shellSenderDraft,
        email:
            outgoingSender?.address ??
            outgoingAccount?.email ??
            'demo@maicenta.local',
        subject: result.subject,
        preview: preview,
        body: result.htmlText,
        plainText: plainText,
        time: appL10n.shellTimeNow,
        receivedAtMs: DateTime.now().millisecondsSinceEpoch,
        flagged: result.highImportance,
        hasAttachment: result.hasAttachment,
        draft: effectiveDisposition == ComposeDisposition.draft,
        editableDraft: effectiveDisposition == ComposeDisposition.draft,
        draftTo: result.to,
        draftCc: result.cc,
        draftBcc: result.bcc,
        editorDeltaJson: result.editorDeltaJson,
      );
      late final DemoMessage savedMessage;
      try {
        savedMessage = await widget.mailDataSource.saveMessage(
          message,
          plainText: plainText,
          htmlText: result.htmlText,
          attachmentPaths: result.attachmentPaths,
          retainedAttachmentIds: result.storedAttachmentIds,
          draftTo: result.to,
          draftCc: result.cc,
          draftBcc: result.bcc,
          editorDeltaJson: result.editorDeltaJson,
          draft: effectiveDisposition == ComposeDisposition.draft,
          sentAs: sent,
          inlineImages: result.inlineImages,
        );
      } on Object catch (error) {
        showPersistenceError(error);
        return;
      }
      if (!mounted) return;
      final previousMessage = messages
          .where((message) => message.id == savedMessage.id)
          .firstOrNull;
      final answered = sent == null ? null : answers;
      setState(() {
        _adjustFolderCounters(previousMessage, savedMessage);
        if (answered != null) {
          messages = [
            for (final message in messages)
              message.id == answered.messageId
                  ? message.copyWith(
                      answered: message.answered || !answered.forward,
                      forwarded: message.forwarded || answered.forward,
                    )
                  : message,
          ];
        }
        messages.removeWhere((message) => message.id == savedMessage.id);
        messages.insert(0, savedMessage);
        selectedFolder = mailboxId;
        selectedMessage = 0;
        module = WorkspaceModule.mail;
        mailFilter = MailListFilter.all;
      });
      restartIdleWatcher();
      var notice = effectiveDisposition == ComposeDisposition.sent
          ? sentThroughSmtp
                ? context.l10n.shellSentViaSmtp
                : context.l10n.shellSentLocally
          : offlineMode
          ? context.l10n.shellDraftSavedQueued
          : context.l10n.shellDraftSavedLocally;
      final shouldSynchronizeDraft =
          outgoingAccount != null &&
          !offlineMode &&
          (effectiveDisposition == ComposeDisposition.draft ||
              replacingDraft?.draft == true);
      if (shouldSynchronizeDraft) {
        try {
          final outcome = await widget.mailDataSource.synchronizeDrafts(
            outgoingAccount.id,
          );
          if (!mounted) return;
          setState(() {
            pendingMailOperations = outcome.pending;
            if (effectiveDisposition == ComposeDisposition.draft &&
                outcome.warnings.isEmpty &&
                outcome.synchronized > 0) {
              messages = messages
                  .map(
                    (message) => message.id == savedMessage.id
                        ? message.copyWith(draftSynchronized: true)
                        : message,
                  )
                  .toList();
            }
          });
          if (outcome.warnings.isEmpty && outcome.synchronized > 0) {
            notice = effectiveDisposition == ComposeDisposition.draft
                ? context.l10n.shellDraftSavedImap
                : context.l10n.shellOldImapDraftRemoved(notice);
          } else if (outcome.warnings.isNotEmpty) {
            notice = context.l10n.shellImapWarning(
              notice,
              readableMailError(outcome.warnings.first),
            );
          }
        } on Object catch (error) {
          if (!mounted) return;
          notice = context.l10n.shellImapRetryLater(
            notice,
            readableMailError('$error'),
          );
        }
      }
      final sentCopyNotice = sent?.notice;
      if (sentCopyNotice != null) {
        showNotice('$notice $sentCopyNotice', tone: NoticeTone.warning);
      } else {
        showNotice(notice);
      }
    } finally {
      await result.releaseSecurityScopedResources();
    }
  }

  MailAccountConfig? accountById(String accountId) {
    for (final account in mailAccounts) {
      if (account.id == accountId) return account;
    }
    return null;
  }

  String folderIdForRole(String role, {String? accountId}) {
    return folders
        .firstWhere(
          (folder) =>
              folder.role == role &&
              (accountId == null || folder.accountId == accountId),
          orElse: () => folders.firstWhere(
            (folder) => accountId == null || folder.accountId == accountId,
            orElse: () => folders.first,
          ),
        )
        .id;
  }

  Future<void> openMessageWindow(int index) async {
    final visible = filteredMessages;
    if (index < 0 || index >= visible.length) return;
    final messageId = visible[index].id;
    await selectMessage(index);
    if (!mounted) return;
    final message = messages
        .where((entry) => entry.id == messageId)
        .firstOrNull;
    if (message == null) return;
    if (message.draft && (message.editableDraft || !offlineMode)) {
      await editDraftMessage(message);
      return;
    }
    await showMessageWindow(
      context,
      message: message,
      folders: folders,
      onReply: replyToMessage,
      onReplyAll: replyAllToMessage,
      onForward: forwardMessage,
      onEditDraft: editDraftMessage,
      onUpdate: persistMessageUpdate,
      onMove: moveMessageFromWindow,
      onSaveAttachment: saveAttachment,
      onOpenAttachment: openAttachment,
      onReloadContent: reloadMessageContent,
      onLoadMissingContent: loadMissingContent,
      linkActions: mailLinkActions,
    );
  }

  /// Links in mails: `mailto:` opens a new mail here, web links the browser.
  MailLinkActions get mailLinkActions => MailLinkActions(
    composeTo: (to, subject) async => handleComposeResult(
      await showComposeWindow(
        context,
        initialTo: to,
        initialSubject: subject ?? '',
        senders: composeSenders(mailAccounts),
        onOpenAttachment: openComposeAttachment,
        recipientSuggestions: composeRecipientSuggestions,
        onForgetRecipient: forgetRememberedRecipient,
      ),
    ),
  );

  /// Opens a message of the reading pane's conversation in its own window.
  /// A message from a folder page not loaded yet joins the list, so reading
  /// or moving it there is saved like for any other message.
  Future<void> openConversationMessage(DemoMessage target) async {
    final known = messages.where((entry) => entry.id == target.id).firstOrNull;
    if (!inActiveSpace((known ?? target).accountId)) return;
    if (known == null) setState(() => messages = [...messages, target]);
    final message = known ?? target;
    if (message.draft && (message.editableDraft || !offlineMode)) {
      await editDraftMessage(message);
      return;
    }
    await showMessageWindow(
      context,
      message: message,
      folders: folders,
      onReply: replyToMessage,
      onReplyAll: replyAllToMessage,
      onForward: forwardMessage,
      onEditDraft: editDraftMessage,
      onUpdate: persistMessageUpdate,
      onMove: moveMessageFromWindow,
      onSaveAttachment: saveAttachment,
      onOpenAttachment: openAttachment,
      onReloadContent: reloadMessageContent,
      onLoadMissingContent: loadMissingContent,
      linkActions: mailLinkActions,
    );
  }

  Future<DemoMessage?> persistMessageUpdate(DemoMessage updated) async {
    final index = messages.indexWhere((message) => message.id == updated.id);
    if (index < 0) return null;
    late final int updatedPendingOperations;
    try {
      updatedPendingOperations = await widget.mailDataSource.updateMessage(
        updated,
      );
    } on Object catch (error) {
      showPersistenceError(error);
      return null;
    }
    if (!mounted) return null;
    setState(() {
      final currentIndex = messages.indexWhere(
        (message) => message.id == updated.id,
      );
      if (currentIndex < 0) return;
      _adjustFolderCounters(messages[currentIndex], updated);
      messages[currentIndex] = updated;
      profileSearchResults = profileSearchResults
          ?.map((message) => message.id == updated.id ? updated : message)
          .toList();
      pendingMailOperations = updatedPendingOperations;
    });
    return updated;
  }

  Future<bool> moveMessageFromWindow(
    DemoMessage message,
    String mailboxId,
  ) async {
    final updated = await persistMessageUpdate(
      message.copyWith(mailboxId: mailboxId),
    );
    if (updated == null) return false;
    if (!mounted) return false;
    final folder = folders
        .where((folder) => folder.id == mailboxId)
        .firstOrNull;
    showNotice(
      context.l10n.shellMessageMovedToFolder(
        message.subject,
        folder == null
            ? context.l10n.shellFolderFallback
            : mailboxDisplayName(context, folder),
      ),
    );
    return true;
  }

  Future<void> moveMessageByDrop(
    DemoMessage message,
    MailFolder targetFolder,
  ) async {
    if (message.mailboxId == targetFolder.id) return;
    if (message.accountId != targetFolder.accountId) {
      showNotice(
        context.l10n.shellMoveAcrossAccounts,
        tone: NoticeTone.warning,
      );
      return;
    }
    await moveMessageFromWindow(message, targetFolder.id);
  }

  void selectMessageForContext(int index) {
    if (index < 0 || index >= filteredMessages.length) return;
    setState(() => selectedMessage = index);
  }

  Future<void> openMessageFromContext(DemoMessage message) async {
    if (!filteredMessages.any((entry) => entry.id == message.id)) return;
    var openedMessage = message;
    if (message.unread && !message.draft) {
      final updated = await persistMessageUpdate(
        message.copyWith(unread: false),
      );
      if (!mounted || updated == null) return;
      openedMessage = updated;
    }
    if (openedMessage.draft && (openedMessage.editableDraft || !offlineMode)) {
      await editDraftMessage(openedMessage);
      return;
    }
    await showMessageWindow(
      context,
      message: openedMessage,
      folders: folders,
      onReply: replyToMessage,
      onReplyAll: replyAllToMessage,
      onForward: forwardMessage,
      onEditDraft: editDraftMessage,
      onUpdate: persistMessageUpdate,
      onMove: moveMessageFromWindow,
      onSaveAttachment: saveAttachment,
      onOpenAttachment: openAttachment,
      onReloadContent: reloadMessageContent,
      onLoadMissingContent: loadMissingContent,
      linkActions: mailLinkActions,
    );
  }

  Future<void> handleMailContextAction(
    DemoMessage message,
    MailContextAction action,
  ) async {
    switch (action) {
      case MailContextAction.open:
        await openMessageFromContext(message);
        return;
      case MailContextAction.reply:
        await replyToMessage(message);
        return;
      case MailContextAction.replyAll:
        await replyAllToMessage(message);
        return;
      case MailContextAction.forward:
        await forwardMessage(message);
        return;
      case MailContextAction.toggleRead:
        await persistMessageUpdate(message.copyWith(unread: !message.unread));
        return;
      case MailContextAction.toggleFlag:
        await persistMessageUpdate(message.copyWith(flagged: !message.flagged));
        return;
      case MailContextAction.archive:
        await moveMessageToRole(message, 'archive');
        return;
      case MailContextAction.delete:
        await moveMessageToRole(message, 'trash');
        return;
      case MailContextAction.spam:
        await moveMessageToRole(message, 'junk');
        return;
      case MailContextAction.notSpam:
        await moveMessageToRole(message, 'inbox');
        return;
      case MailContextAction.move:
        return;
      case MailContextAction.createRule:
        await manageMailRules(initialRule: ruleFromMessage(message));
        return;
    }
  }

  /// A new rule for mail from the sender of [message], ready for an action.
  MailRule ruleFromMessage(DemoMessage message) => MailRule(
    id: 'rule.${DateTime.now().microsecondsSinceEpoch}',
    name: context.l10n.rulesFromSender(
      message.sender.trim().isEmpty ? message.email : message.sender.trim(),
    ),
    accountId: message.accountId,
    conditions: [
      RuleCondition.text(
        RuleField.sender,
        matching: TextMatch.equals,
        values: [message.email],
      ),
    ],
  );

  List<RuleAccountOption> get ruleAccountOptions => [
    for (final account in mailAccounts)
      RuleAccountOption(id: account.id, label: account.displayName),
  ];

  /// Folders of every mail account in folder-tree order. [qualified]
  /// prefixes each with its account, for a choice across accounts.
  List<RuleFolderOption> ruleFolderOptions({bool qualified = false}) => [
    for (final account in mailAccounts)
      for (final entry in buildFolderTree(
        folders
            .where((folder) => folder.accountId == account.id)
            .toList(growable: false),
        orderIds: folderOrderIds,
      ))
        RuleFolderOption(
          id: entry.folder.id,
          accountId: account.id,
          role: entry.folder.role,
          depth: entry.depth,
          label: [
            if (qualified) account.displayName,
            entry.folder.role == 'custom'
                ? entry.leafName
                : mailboxDisplayName(context, entry.folder),
          ].join(' · '),
        ),
  ];

  /// Opens the rules; [initialRule] is added and selected.
  Future<void> manageMailRules({MailRule? initialRule}) async {
    final List<MailRule> rules;
    try {
      rules = await widget.mailDataSource.loadMailRules();
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    final result = await showMailRulesDialog(
      context,
      rules: rules,
      accounts: ruleAccountOptions,
      folders: ruleFolderOptions(),
      initialRule: initialRule,
    );
    if (result == null || !mounted) return;
    try {
      await widget.mailDataSource.saveMailRules(result.rules);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    final runRule = result.rules
        .where((rule) => rule.id == result.runRuleId)
        .firstOrNull;
    if (runRule != null && mounted) await runMailRuleNow(runRule);
  }

  /// Runs [rule] over a folder the user picks, the selected one if it can.
  Future<void> runMailRuleNow(MailRule rule) async {
    final l10n = context.l10n;
    final options = [
      for (final option in ruleFolderOptions(qualified: rule.accountId == null))
        if (rule.accountId == null || option.accountId == rule.accountId)
          option,
    ];
    final initial =
        options.where((option) => option.id == selectedFolder).firstOrNull ??
        options.where((option) => option.role == 'inbox').firstOrNull;
    final result = await showRunRuleDialog(
      context,
      rule: rule,
      folders: options,
      initialFolderId: initial?.id,
      run: (folderId, dryRun) => widget.mailDataSource.runMailRulesNow(
        folderId,
        [rule.id],
        dryRun: dryRun,
      ),
    );
    if (result == null || !mounted) return;
    showNotice(l10n.rulesRunDone(result.matched), tone: NoticeTone.success);
    for (final warning in result.warnings) {
      showNotice(warning, tone: NoticeTone.warning);
    }
    // Shows the moved mail and hands the changes to the server.
    if (result.changed > 0 && !offlineMode) await synchronize();
  }

  /// Notice after a message moved to the folder with [role].
  String movedToRoleNotice(String subject, String role) => switch (role) {
    'archive' => context.l10n.shellMessageArchived(subject),
    'trash' => context.l10n.shellMessageTrashed(subject),
    'junk' => context.l10n.shellMessageMarkedJunk(subject),
    _ => context.l10n.shellMessageMarkedNotJunk(subject),
  };

  Future<void> moveMessageToRole(DemoMessage message, String role) async {
    final target = folders
        .where(
          (folder) =>
              folder.accountId == message.accountId && folder.role == role,
        )
        .firstOrNull;
    if (target == null) {
      showNotice(
        context.l10n.shellNoMatchingImapFolder,
        tone: NoticeTone.warning,
      );
      return;
    }
    if (target.id == message.mailboxId) {
      // Deleting from the trash removes the mail for good.
      if (role == 'trash') await deleteMessageForGood(message);
      return;
    }
    final previousIndex = filteredMessages.indexWhere(
      (entry) => entry.id == message.id,
    );
    final previouslySelectedId = selectedMail?.id;
    final updated = await persistMessageUpdate(
      message.copyWith(mailboxId: target.id),
    );
    if (!mounted || updated == null) return;
    setState(() {
      selectedMessage = selectionAfterListChange(
        previouslySelectedId,
        previouslySelectedId == message.id ? previousIndex : selectedMessage,
      );
    });
    showNotice(
      movedToRoleNotice(message.subject, role),
      tone: NoticeTone.success,
    );
  }

  /// Deletes a mail for good after a confirmation; a server mail is removed
  /// there with the next synchronization.
  Future<void> deleteMessageForGood(DemoMessage message) async {
    final l10n = context.l10n;
    final remote = message.accountId != 'personal';
    final subject = message.subject.trim().isEmpty
        ? l10n.messageWindowNoSubject
        : message.subject.trim();
    final confirmed = await confirmDestructive(
      title: l10n.shellDeleteForGoodTitle,
      message: remote
          ? l10n.shellDeleteForGoodRemoteMessage(subject)
          : l10n.shellDeleteForGoodLocalMessage(subject),
      confirmLabel: l10n.messageDeleteForGood,
      confirmKey: const Key('confirm-delete-for-good'),
    );
    if (!confirmed || !mounted) return;
    final EmptiedFolder deleted;
    try {
      deleted = await widget.mailDataSource.deleteMessagesPermanently([
        message.id,
      ]);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    if (deleted.removed == 0) {
      showNotice(l10n.shellDeleteForGoodKept, tone: NoticeTone.warning);
      return;
    }
    final previousIndex = filteredMessages.indexWhere(
      (entry) => entry.id == message.id,
    );
    final previouslySelectedId = selectedMail?.id;
    setState(() {
      final cached = messages.where((entry) => entry.id == message.id);
      _adjustFolderCounters(cached.isEmpty ? message : cached.first, null);
      messages = messages.where((entry) => entry.id != message.id).toList();
      profileSearchResults = profileSearchResults
          ?.where((entry) => entry.id != message.id)
          .toList();
      selectedMessage = selectionAfterListChange(
        previouslySelectedId,
        previouslySelectedId == message.id ? previousIndex : selectedMessage,
      );
    });
    showNotice(l10n.shellDeletedForGood(subject), tone: NoticeTone.success);
    if (remote && !offlineMode) unawaited(synchronize(automatic: true));
  }

  /// Selection after a mail changed or left the visible list: the selected
  /// mail stays selected while it is still listed; otherwise the mail that
  /// moved into its place (the next one below, or the last one) is selected
  /// instead of jumping back to the top.
  int selectionAfterListChange(
    String? previouslySelectedId,
    int previousIndex,
  ) {
    final visible = filteredMessages;
    if (visible.isEmpty) return 0;
    final index = previouslySelectedId == null
        ? -1
        : visible.indexWhere((message) => message.id == previouslySelectedId);
    if (index >= 0) return index;
    return previousIndex.clamp(0, visible.length - 1);
  }

  Future<void> updateFavoriteFolders(List<String> orderedIds) async {
    final knownIds = folders.map((folder) => folder.id).toSet();
    final normalized = orderedIds
        .where(knownIds.contains)
        .toSet()
        .take(100)
        .toList(growable: false);
    if (listEquals(normalized, favoriteFolderIds)) return;
    final previous = favoriteFolderIds;
    setState(() => favoriteFolderIds = normalized);
    try {
      await widget.mailDataSource.saveFavoriteFolders(normalized);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => favoriteFolderIds = previous);
      showPersistenceError(error);
    }
  }

  Future<void> updateFolderOrder(List<String> orderedIds) async {
    final knownIds = folders.map((folder) => folder.id).toSet();
    final normalized = orderedIds
        .where(knownIds.contains)
        .toSet()
        .take(2000)
        .toList(growable: false);
    if (listEquals(normalized, folderOrderIds)) return;
    final previous = folderOrderIds;
    setState(() => folderOrderIds = normalized);
    try {
      await widget.mailDataSource.saveFolderOrder(normalized);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => folderOrderIds = previous);
      showPersistenceError(error);
    }
  }

  /// Moves an account, or the local area, to the place of another one.
  /// Accounts hidden by the active space keep their place.
  Future<void> moveAccount(String accountId, String targetId) async {
    final reordered = accountOrderAfterMove(
      accountIds: orderedAccountIds([
        localAreaAccountId,
        for (final account in mailAccounts) account.id,
        for (final folder in folders) folder.accountId,
      ], accountOrderIds),
      draggedId: accountId,
      targetId: targetId,
    );
    if (reordered == null) return;
    final previousOrder = accountOrderIds;
    final previousAccounts = [for (final account in mailAccounts) account.id];
    // Senders and the account settings list the accounts alike.
    void arrange(List<String> order) {
      final byId = {for (final account in mailAccounts) account.id: account};
      mailAccounts = [
        for (final id in orderedAccountIds(byId.keys, order)) byId[id]!,
      ];
    }

    setState(() {
      accountOrderIds = reordered;
      arrange(reordered);
    });
    try {
      await widget.mailDataSource.saveAccountOrder(reordered);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        accountOrderIds = previousOrder;
        arrange(previousAccounts);
      });
      showPersistenceError(error);
    }
  }

  Future<void> toggleFolderCollapsed(String folderId) async {
    final previous = collapsedFolderIds;
    final next = Set<String>.of(previous);
    if (!next.remove(folderId)) next.add(folderId);
    setState(() => collapsedFolderIds = next);
    try {
      await widget.mailDataSource.saveCollapsedFolders(
        next.toList(growable: false),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => collapsedFolderIds = previous);
      showPersistenceError(error);
    }
  }

  Future<bool> mutateSelected(
    DemoMessage Function(DemoMessage message) update,
  ) async {
    final selected = selectedMail;
    if (selected == null) return false;
    final previousIndex = selectedMessage;
    final updated = update(selected);
    final persisted = await persistMessageUpdate(updated);
    if (persisted == null || !mounted) return false;
    setState(() {
      selectedMessage = selectionAfterListChange(selected.id, previousIndex);
    });
    return true;
  }

  Future<void> moveSelectedTo(String role) async {
    final selected = selectedMail;
    if (selected == null) {
      showNotice(context.l10n.shellNoMessageSelected, tone: NoticeTone.warning);
      return;
    }
    if (role == 'trash' &&
        selected.mailboxId ==
            folderIdForRole('trash', accountId: selected.accountId)) {
      await deleteMessageForGood(selected);
      return;
    }
    final changed = await mutateSelected(
      (message) => message.copyWith(
        mailboxId: folderIdForRole(role, accountId: message.accountId),
      ),
    );
    if (changed && mounted) {
      showNotice(
        movedToRoleNotice(selected.subject, role),
        tone: NoticeTone.success,
        action: SnackBarAction(
          key: const ValueKey('notice-undo'),
          label: context.l10n.shellUndo,
          onPressed: () => unawaited(undoMove(selected)),
        ),
      );
    }
  }

  /// Puts [original] back into the folder it was in before a move.
  Future<void> undoMove(DemoMessage original) async {
    final current = messages
        .where((message) => message.id == original.id)
        .firstOrNull;
    if (current == null || current.mailboxId == original.mailboxId) return;
    final restored = await persistMessageUpdate(
      current.copyWith(mailboxId: original.mailboxId),
    );
    if (restored == null || !mounted) return;
    showNotice(context.l10n.shellMoveUndone(original.subject));
  }

  Future<void> toggleSelectedFlag() async {
    final selected = selectedMail;
    if (selected == null) return;
    final changed = await mutateSelected(
      (message) => message.copyWith(flagged: !message.flagged),
    );
    if (changed) {
      showNotice(
        selected.flagged
            ? appL10n.shellFlagRemoved
            : appL10n.shellMessageFlagged,
      );
    }
  }

  Future<void> markAllRead() async {
    final visibleIds = filteredMessages.map((message) => message.id).toSet();
    final updates = filteredMessages
        .where((message) => message.unread && !message.draft)
        .map((message) => message.copyWith(unread: false))
        .toList();
    var updatedPendingOperations = pendingMailOperations;
    try {
      for (final message in updates) {
        updatedPendingOperations = await widget.mailDataSource.updateMessage(
          message,
        );
      }
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      final updatesById = {for (final message in updates) message.id: message};
      for (final message in messages) {
        final updated = updatesById[message.id];
        if (updated != null) _adjustFolderCounters(message, updated);
      }
      messages = messages
          .map(
            (message) => visibleIds.contains(message.id)
                ? message.copyWith(unread: false)
                : message,
          )
          .toList();
      profileSearchResults = profileSearchResults
          ?.map(
            (message) => visibleIds.contains(message.id)
                ? message.copyWith(unread: false)
                : message,
          )
          .toList();
      pendingMailOperations = updatedPendingOperations;
      selectedMessage = 0;
    });
    showNotice(
      context.l10n.shellMarkedAllRead(updates.length),
      tone: NoticeTone.success,
    );
  }

  Future<void> synchronize({bool automatic = false}) async {
    if (removingAccount) {
      if (!automatic) {
        showNotice(
          context.l10n.shellAccountRemovalInProgress,
          tone: NoticeTone.warning,
        );
      }
      return;
    }
    // New mail comes first and never waits for a running synchronization.
    final inboxes = offlineMode
        ? const <Future<NewMailCheck>>[]
        : [for (final account in mailAccounts) checkNewMail(account.id)];
    if (synchronizing) {
      if (!automatic) {
        showNotice(context.l10n.shellSyncAlreadyRunning);
      }
      return;
    }
    if (offlineMode) {
      if (!automatic) {
        showNotice(
          context.l10n.shellOfflineSyncUnavailable,
          tone: NoticeTone.warning,
        );
      }
      return;
    }
    if (mailAccounts.isEmpty && davAccounts.isEmpty) {
      if (!automatic) {
        showNotice(
          context.l10n.shellSetUpAccountFirst,
          tone: NoticeTone.warning,
        );
        await showAccountSettings();
      }
      return;
    }
    setState(() => synchronizing = true);
    widget.mailDataSource.resetSynchronizationStop();
    if (!automatic) showNotice(context.l10n.shellSyncRunning);
    // Whole seconds, in case an account's time is stored less precisely.
    final startedAt = DateTime.now().subtract(const Duration(seconds: 1));
    final warnings = <String>{};
    int? previousRemaining;
    var partialPasses = 0;
    String? davSummary;
    try {
      while (mailAccounts.isNotEmpty &&
          mounted &&
          !offlineMode &&
          !stopSynchronizationRequested) {
        final snapshot = await widget.mailDataSource.synchronizeAccounts();
        if (!mounted) return;
        warnings.addAll(snapshot.syncWarnings);
        replaceWorkspace(snapshot);
        final remaining = snapshot.catalogMessagesRemaining;
        // A pass that left folders out, like the quick first pass of a new
        // account, continues right away. Its counts cover only the folders
        // it reached, so it is no measure for the stall check.
        if (snapshot.mailboxesRemaining > 0 && partialPasses < 3) {
          partialPasses++;
          previousRemaining = null;
          await Future<void>.delayed(const Duration(milliseconds: 100));
          continue;
        }
        if (remaining == 0) break;
        if (previousRemaining != null && remaining >= previousRemaining) {
          warnings.add(context.l10n.shellCatalogStalled);
          break;
        }
        previousRemaining = remaining;
        if (!automatic) {
          showNotice(context.l10n.shellCatalogContinues(remaining));
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (synchronizesCollections &&
          mounted &&
          !offlineMode &&
          !stopSynchronizationRequested) {
        final outcome = await widget.mailDataSource.synchronizeDavAccounts();
        if (!mounted) return;
        warnings.addAll(outcome.warnings);
        replaceWorkspace(outcome.snapshot);
        davSummary = context.l10n.shellDavSummary(
          outcome.uploaded,
          outcome.downloaded,
          outcome.removed,
        );
      }
      for (final check in inboxes) {
        warnings.addAll((await check).warnings);
      }
      if (!mounted) return;
      final reach = await reachAfter(warnings, startedAt);
      if (!mounted) return;
      setServerReach(reach);
      if (reach != ServerReach.reachable) {
        if (!automatic) {
          showInformation(
            context.l10n.connectionMissingTitle,
            reach == ServerReach.intercepted
                ? context.l10n.connectionInterceptedMessage
                : context.l10n.connectionMissingMessage,
          );
        }
        return;
      }
      final signInNeeded = warnings
          .where((warning) => reauthenticationAccountId(warning) != null)
          .toList();
      final otherWarnings = warnings
          .where((warning) => reauthenticationAccountId(warning) == null)
          .toList();
      final rejectedByAccount = <String, String>{};
      for (final warning in signInNeeded) {
        rejectedByAccount.putIfAbsent(
          reauthenticationAccountId(warning)!,
          () => warning,
        );
      }
      signInFailures.removeWhere(
        (accountId, _) => !rejectedByAccount.containsKey(accountId),
      );
      final confirmed = rejectedByAccount.values
          .where((warning) => signInFailureConfirmed(warning, automatic))
          .toList();
      if (confirmed.isNotEmpty) {
        offerSignInAgain(confirmed.first, automatic: automatic);
      }
      if (!automatic && warnings.isEmpty && catalogMessagesRemaining == 0) {
        final catalogued = folders.fold<int>(
          0,
          (count, folder) => count + folder.totalCount,
        );
        showNotice(
          [
            if (mailAccounts.isNotEmpty)
              context.l10n.shellCatalogSummary(
                catalogued,
                deltaMailboxesSynchronized,
                fullMailboxesReconciled,
                qresyncMailboxesSynchronized,
              ),
            ?davSummary,
          ].join(' '),
        );
      } else if (!automatic && otherWarnings.isNotEmpty) {
        showInformation(
          context.l10n.shellSyncCompletedTitle,
          context.l10n.shellSyncCompletedWarnings(otherWarnings.join('\n')),
        );
      }
      if (signInNeeded.isEmpty) await downloadOfflineMail();
    } on Object catch (error) {
      if (!mounted) return;
      final rejected = reauthenticationAccountId('$error') != null;
      if (rejected && !signInFailureConfirmed('$error', automatic)) return;
      if (!offerSignInAgain(error, automatic: automatic) && !automatic) {
        showInformation(
          context.l10n.shellSyncFailedTitle,
          context.l10n.shellSyncFailedMessage('$error'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => synchronizing = false);
        if (synchronizeAgain) {
          synchronizeAgain = false;
          Timer.run(() => unawaited(synchronize(automatic: true)));
        }
      }
    }
  }

  /// How long one synchronization downloads mail for offline use before it
  /// ends, so changes the user made in the meantime reach the servers soon.
  static const offlineDownloadBudget = Duration(seconds: 45);

  /// Downloads message texts and, where the account asks for it,
  /// attachments for offline use, newest first, in short steps until
  /// nothing is left, nothing moves, or [offlineDownloadBudget] is used up.
  /// Then the next synchronization continues shortly afterwards.
  Future<void> downloadOfflineMail() async {
    offlineFollowUpTimer?.cancel();
    final elapsed = Stopwatch()..start();
    WorkspaceDataSnapshot? latest;
    int? previous;
    var outOfTime = false;
    while (mailAccounts.isNotEmpty &&
        mounted &&
        !offlineMode &&
        !stopSynchronizationRequested) {
      if (elapsed.elapsed >= offlineDownloadBudget) {
        outOfTime = true;
        break;
      }
      final WorkspaceDataSnapshot snapshot;
      try {
        snapshot = await widget.mailDataSource.downloadOfflineMail();
      } on Object {
        // The regular synchronization reports connection problems.
        break;
      }
      if (!mounted) return;
      latest = snapshot;
      final remaining = snapshot.offlineItemsRemaining;
      setState(() => offlineItemsRemaining = remaining);
      if (remaining == 0 || (previous != null && remaining >= previous)) {
        break;
      }
      previous = remaining;
    }
    // One refresh at the end shows the downloaded texts without disturbing
    // a search or the list more often than a synchronization pass does. The
    // figures of that pass stay.
    if (latest != null && mounted) showBackgroundChanges(latest);
    if (outOfTime &&
        mounted &&
        widget.mailDataSource.automaticSynchronizationEnabled) {
      offlineFollowUpTimer = Timer(
        const Duration(seconds: 15),
        () => unawaited(synchronize(automatic: true)),
      );
    }
  }

  void toggleOffline() {
    setState(() {
      offlineMode = !offlineMode;
      offlineModeChosen = offlineMode;
    });
    watchInboxes();
    restartIdleWatcher();
    showNotice(
      offlineMode
          ? context.l10n.shellOfflineEnabled
          : context.l10n.shellOnlinePrepared,
    );
  }

  void cycleSort() {
    final choices = sortChoices;
    changeSort(choices[(choices.indexOf(activeSort) + 1) % choices.length]);
    showNotice(
      context.l10n.shellSortNotice(mailSortLabel(context, activeSort)),
    );
  }

  void cycleZoom() {
    setState(() {
      readingZoom = switch (readingZoom) {
        1 => 1.15,
        1.15 => 1.3,
        _ => 1,
      };
    });
    showNotice(context.l10n.shellReadingZoom((readingZoom * 100).round()));
  }

  Future<void> savePaneWidths() async {
    try {
      await widget.mailDataSource.savePaneWidths(paneWidths);
    } on Object catch (error) {
      showPersistenceError(error);
    }
  }

  void resetPaneWidths() {
    setState(() => paneWidths = PaneLimits.defaults);
    unawaited(savePaneWidths());
  }

  Future<void> createFolder() async {
    final name = await showTextPrompt(
      context,
      title: context.l10n.shellNewFolderTitle,
      label: context.l10n.shellFolderNameLabel,
    );
    if (name == null || name.trim().isEmpty) return;
    final folder = MailFolder(
      id: 'local.folder.${DateTime.now().microsecondsSinceEpoch}',
      displayName: name.trim(),
      role: 'custom',
      unreadCount: 0,
      totalCount: 0,
    );
    try {
      await widget.mailDataSource.createFolder(folder);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      folders.add(folder);
      selectedFolder = folder.id;
      selectedMessage = 0;
    });
    restartIdleWatcher();
  }

  Future<void> renameFolder() async {
    final index = folders.indexWhere((folder) => folder.id == selectedFolder);
    if (index < 0) {
      showNotice(
        context.l10n.shellVirtualFavoritesNoRename,
        tone: NoticeTone.warning,
      );
      return;
    }
    if (folders[index].accountId != 'personal' ||
        folders[index].role != 'custom') {
      showNotice(
        context.l10n.shellOnlyOwnFoldersRename,
        tone: NoticeTone.warning,
      );
      return;
    }
    final name = await showTextPrompt(
      context,
      title: context.l10n.shellRenameFolderTitle,
      label: context.l10n.shellNewNameLabel,
      initialValue: folders[index].displayName,
    );
    if (name == null || name.trim().isEmpty) return;
    final renamed = folders[index].copyWith(displayName: name.trim());
    try {
      await widget.mailDataSource.renameFolder(renamed);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() => folders[index] = renamed);
  }

  Future<void> deleteFolder() async {
    final index = folders.indexWhere((folder) => folder.id == selectedFolder);
    if (index < 0 ||
        folders[index].accountId != 'personal' ||
        folders[index].role != 'custom') {
      showNotice(
        context.l10n.shellOnlyOwnFoldersDelete,
        tone: NoticeTone.warning,
      );
      return;
    }
    final inboxId = folderIdForRole('inbox');
    final deletedId = folders[index].id;
    try {
      await widget.mailDataSource.deleteFolder(deletedId, inboxId);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      messages = messages
          .map(
            (message) => message.mailboxId == deletedId
                ? message.copyWith(mailboxId: inboxId)
                : message,
          )
          .toList();
      profileSearchResults = profileSearchResults
          ?.map(
            (message) => message.mailboxId == deletedId
                ? message.copyWith(mailboxId: inboxId)
                : message,
          )
          .toList();
      folders.removeAt(index);
      selectedFolder = inboxId;
      selectedMessage = 0;
    });
    restartIdleWatcher();
    showNotice(context.l10n.shellLocalFolderDeleted, tone: NoticeTone.success);
  }

  /// Permanently deletes every message of [folder] after a confirmation.
  ///
  /// Messages whose change still waits for the server stay; on a server
  /// account the next synchronization removes the messages there as well.
  Future<void> emptyFolder(MailFolder folder) async {
    final l10n = context.l10n;
    final name = mailboxDisplayName(context, folder);
    final cached = messages
        .where((message) => message.mailboxId == folder.id)
        .length;
    final count = cached > folder.totalCount ? cached : folder.totalCount;
    if (count == 0) {
      showNotice(l10n.shellFolderAlreadyEmpty(name));
      return;
    }
    final remote = folder.accountId != 'personal';
    final graph = mailAccounts.any(
      (account) => account.id == folder.accountId && account.bringsCalendars,
    );
    final confirmed = await confirmDestructive(
      title: l10n.shellEmptyFolderTitle(name),
      message: graph
          ? l10n.shellEmptyFolderGraphMessage
          : remote
          ? l10n.shellEmptyFolderRemoteMessage(count)
          : l10n.shellEmptyFolderLocalMessage(count),
      confirmLabel: l10n.folderEmpty,
      confirmKey: const Key('confirm-empty-folder'),
    );
    if (!confirmed || !mounted) return;
    final EmptiedFolder emptied;
    final List<DemoMessage> kept;
    try {
      emptied = await widget.mailDataSource.emptyFolder(folder.id);
      kept = emptied.kept == 0
          ? const []
          : await widget.mailDataSource.loadMailboxMessages(
              folder.id,
              offset: 0,
            );
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      messages = [
        ...messages.where((message) => message.mailboxId != folder.id),
        ...kept,
      ];
      profileSearchResults = profileSearchResults
          ?.where(
            (message) =>
                message.mailboxId != folder.id ||
                kept.any((keptMessage) => keptMessage.id == message.id),
          )
          .toList();
      final index = folders.indexWhere((entry) => entry.id == folder.id);
      if (index >= 0) {
        folders[index] = folders[index].copyWith(
          totalCount: emptied.kept,
          unreadCount: kept
              .where((message) => message.unread && !message.draft)
              .length,
        );
      }
      selectedMessage = 0;
    });
    showNotice(
      emptied.kept == 0
          ? l10n.shellFolderEmptied(emptied.removed, name)
          : l10n.shellFolderEmptiedWithKept(
              emptied.removed,
              name,
              emptied.kept,
            ),
      tone: NoticeTone.success,
    );
    if (remote && !offlineMode) unawaited(synchronize(automatic: true));
  }

  Future<void> handleFolderContextAction(
    MailFolder folder,
    FolderContextAction action,
  ) async {
    switch (action) {
      case FolderContextAction.addFavorite:
        await updateFavoriteFolders([...favoriteFolderIds, folder.id]);
      case FolderContextAction.removeFavorite:
        await updateFavoriteFolders([
          for (final id in favoriteFolderIds)
            if (id != folder.id) id,
        ]);
      case FolderContextAction.markAllRead:
        selectFolder(folder.id);
        await markAllRead();
      case FolderContextAction.empty:
        await emptyFolder(folder);
      case FolderContextAction.newFolder:
        await createFolder();
      case FolderContextAction.rename:
        selectFolder(folder.id);
        await renameFolder();
      case FolderContextAction.delete:
        selectFolder(folder.id);
        await deleteFolder();
    }
  }

  Future<void> handleNewItem() async {
    switch (module) {
      case WorkspaceModule.mail:
        await createMail();
      case WorkspaceModule.calendar:
        await openEvent(null, initialStart: defaultEventStart());
      case WorkspaceModule.tasks:
        await openTask(null);
      case WorkspaceModule.contacts:
        await openContact(null);
    }
  }

  // ---------------------------------------------------------------------
  // Calendar

  /// Start proposed for a new event: the focused day at the next full hour
  /// when it is today, otherwise 09:00.
  DateTime defaultEventStart() {
    final now = DateTime.now();
    if (isSameDay(calendarFocus, now)) {
      return DateTime(now.year, now.month, now.day, now.hour + 1);
    }
    return DateTime(
      calendarFocus.year,
      calendarFocus.month,
      calendarFocus.day,
      9,
    );
  }

  /// Synchronized calendars that may hold events.
  List<WorkspaceCollection> get eventCalendars => collections
      .where(
        (collection) =>
            collection.holdsEvents && inActiveSpace(collection.accountId),
      )
      .toList();

  /// Synchronized lists that may hold tasks. Microsoft calendars hold only
  /// appointments; their tasks live in To Do lists.
  List<WorkspaceCollection> get taskLists => collections
      .where(
        (collection) =>
            collection.holdsTasks &&
            !(collection.holdsEvents &&
                mailAccounts.any(
                  (account) => account.id == collection.accountId,
                )) &&
            inActiveSpace(collection.accountId),
      )
      .toList();

  /// Whether a sync pass also reconciles calendars, contacts, and tasks.
  bool get synchronizesCollections =>
      davAccounts.isNotEmpty ||
      mailAccounts.any(
        (account) => account.bringsCalendars && !account.calendarAccessMissing,
      );

  /// Microsoft accounts of the active space that still need a new sign-in
  /// to bring their calendars, contacts, and tasks.
  List<MailAccountConfig> get accountsWithoutCalendarAccess => mailAccounts
      .where(
        (account) => account.calendarAccessMissing && inActiveSpace(account.id),
      )
      .toList();

  /// Synchronized address books.
  List<WorkspaceCollection> get addressBooks => collections
      .where(
        (collection) =>
            collection.holdsContacts && inActiveSpace(collection.accountId),
      )
      .toList();

  bool collectionEnabled(String? collectionId) {
    if (collectionId == null) return true;
    return collections.any(
      (collection) => collection.id == collectionId && collection.enabled,
    );
  }

  /// Events of the personal calendar and every switched-on calendar.
  List<LocalCalendarItem> get visibleCalendarEvents => calendarItems
      .where(
        (event) =>
            collectionInActiveSpace(event.collectionId) &&
            (event.collectionId == null
                ? calendarEnabled
                : collectionEnabled(event.collectionId)),
      )
      .toList();

  List<LocalTaskItem> get visibleTasks => tasks
      .where(
        (task) =>
            collectionInActiveSpace(task.collectionId) &&
            collectionEnabled(task.collectionId),
      )
      .toList();

  /// The chosen topic, as long as a visible task has it.
  TaskTopicFilter? get activeTaskTopic {
    final topic = taskTopic;
    if (topic == null || topic.name == null) return topic;
    return visibleTasks.any(topic.accepts) ? topic : null;
  }

  List<LocalContactItem> get visibleContacts => contacts
      .where(
        (contact) =>
            collectionInActiveSpace(contact.collectionId) &&
            collectionEnabled(contact.collectionId),
      )
      .toList();

  Color colorForEvent(LocalCalendarItem event) {
    final id = event.collectionId;
    if (id == null) return MaicentaApp.primaryBlue;
    final collection = collections.cast<WorkspaceCollection?>().firstWhere(
      (item) => item!.id == id,
      orElse: () => null,
    );
    return parseCssColor(collection?.color) ?? MaicentaApp.primaryBlue;
  }

  Future<void> toggleCollection(
    WorkspaceCollection collection,
    bool enabled,
  ) async {
    try {
      await widget.mailDataSource.saveCollectionEnabled(collection.id, enabled);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = collections.indexWhere((item) => item.id == collection.id);
      if (index >= 0) {
        collections[index] = collection.copyWith(enabled: enabled);
      }
    });
  }

  Future<void> openEvent(
    LocalCalendarItem? event, {
    DateTime? initialStart,
    bool initialAllDay = false,
    DateTime? occurrenceDate,
  }) async {
    final result = await showEventEditor(
      context,
      event: event,
      initialStart: initialStart,
      initialAllDay: initialAllDay,
      occurrenceDate: occurrenceDate,
      calendars: eventCalendars,
    );
    if (result == null || !mounted) return;
    switch (result.action) {
      case EditorAction.save:
        await saveEvent(result.event);
      case EditorAction.delete:
        await deleteEvent(result.event);
    }
  }

  Future<void> saveEvent(LocalCalendarItem event) async {
    try {
      await widget.mailDataSource.saveCalendarEvent(event);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = calendarItems.indexWhere((item) => item.id == event.id);
      final previousStart = index < 0 ? null : calendarItems[index].startsAt;
      if (index < 0) {
        calendarItems.add(event);
      } else {
        calendarItems[index] = event;
      }
      calendarItems.sort((a, b) => a.startsAt.compareTo(b.startsAt));
      // Jump to a new or moved event; keep the view when only details
      // (or a single occurrence of a series) changed.
      if (previousStart != event.startsAt) calendarFocus = event.startsAt;
      snoozedReminders.removeWhere((key, _) => key.startsWith(event.id));
    });
    planSystemNotifications();
    showNotice(context.l10n.shellEventSaved, tone: NoticeTone.success);
  }

  Future<void> deleteEvent(LocalCalendarItem event) async {
    try {
      await widget.mailDataSource.deleteCalendarEvent(event.id);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      calendarItems.removeWhere((item) => item.id == event.id);
      snoozedReminders.removeWhere((key, _) => key.startsWith(event.id));
    });
    planSystemNotifications();
    showNotice(context.l10n.shellEventDeleted, tone: NoticeTone.success);
  }

  // ---------------------------------------------------------------------
  // Tasks

  Future<void> openTask(LocalTaskItem? task, {String initialTitle = ''}) async {
    final result = await showTaskEditor(
      context,
      task: task,
      initialTitle: initialTitle,
      lists: taskLists,
      knownTopics: topicsOf(visibleTasks),
      initialTopics: [?activeTaskTopic?.name],
    );
    if (result == null || !mounted) return;
    switch (result.action) {
      case EditorAction.save:
        await saveTask(result.task);
      case EditorAction.delete:
        await deleteTask(result.task);
    }
  }

  Future<void> saveTask(LocalTaskItem task) async {
    try {
      await widget.mailDataSource.saveTask(task);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = tasks.indexWhere((item) => item.id == task.id);
      if (index < 0) {
        tasks.insert(0, task);
      } else {
        tasks[index] = task;
      }
      selectedTaskId = task.id;
      snoozedReminders.remove(task.id);
    });
    planSystemNotifications();
  }

  Future<void> quickAddTask(String title) async {
    final now = DateTime.now();
    await saveTask(
      LocalTaskItem(
        id: 'local.task.${now.microsecondsSinceEpoch}',
        title: title,
        dueAt: taskFilter == TaskListFilter.today ? dateOnly(now) : null,
        // Keeps the new task in the list the user is looking at.
        categories: [?activeTaskTopic?.name],
      ),
    );
    if (mounted) {
      showNotice(context.l10n.workspaceTaskCreated, tone: NoticeTone.success);
    }
  }

  Future<void> toggleTask(LocalTaskItem task) async {
    await saveTask(task.withDone(!task.done));
  }

  Future<void> deleteTask(LocalTaskItem task) async {
    try {
      await widget.mailDataSource.deleteTask(task.id);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      tasks.removeWhere((item) => item.id == task.id);
      if (selectedTaskId == task.id) selectedTaskId = null;
      snoozedReminders.remove(task.id);
    });
    planSystemNotifications();
    showNotice(context.l10n.workspaceTaskDeleted, tone: NoticeTone.success);
  }

  Future<void> confirmDeleteTask(LocalTaskItem task) async {
    final confirmed = await confirmDeletion(
      context.l10n.workspaceDeleteTaskTitle,
      context.l10n.workspaceDeletedPermanently(task.title),
    );
    if (confirmed) await deleteTask(task);
  }

  // ---------------------------------------------------------------------
  // Contacts

  Future<void> openContact(LocalContactItem? contact) async {
    final result = await showContactEditor(
      context,
      contact: contact,
      addressBooks: addressBooks,
    );
    if (result == null || !mounted) return;
    switch (result.action) {
      case EditorAction.save:
        await saveContact(result.contact);
      case EditorAction.delete:
        await deleteContact(result.contact);
    }
  }

  Future<void> saveContact(LocalContactItem contact) async {
    try {
      await widget.mailDataSource.saveContact(contact);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = contacts.indexWhere((item) => item.id == contact.id);
      if (index < 0) {
        contacts.add(contact);
      } else {
        contacts[index] = contact;
      }
      selectedContactId = contact.id;
    });
    showNotice(context.l10n.workspaceContactSaved, tone: NoticeTone.success);
  }

  Future<void> deleteContact(LocalContactItem contact) async {
    try {
      await widget.mailDataSource.deleteContact(contact.id);
    } on Object catch (error) {
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      contacts.removeWhere((item) => item.id == contact.id);
      if (selectedContactId == contact.id) selectedContactId = null;
    });
    showNotice(context.l10n.workspaceContactDeleted, tone: NoticeTone.success);
  }

  Future<void> confirmDeleteContact(LocalContactItem contact) async {
    final confirmed = await confirmDeletion(
      context.l10n.workspaceDeleteContactTitle,
      context.l10n.workspaceDeletedPermanently(contact.name),
    );
    if (confirmed) await deleteContact(contact);
  }

  Future<void> composeToContact(
    LocalContactItem contact,
    String address,
  ) async {
    final result = await showComposeWindow(
      context,
      initialTo: '${contact.name} <$address>',
      senders: composeSenders(mailAccounts),
      onOpenAttachment: openComposeAttachment,
      recipientSuggestions: composeRecipientSuggestions,
      onForgetRecipient: forgetRememberedRecipient,
    );
    await handleComposeResult(result);
  }

  Future<bool> confirmDeletion(String title, String message) =>
      confirmDestructive(title: title, message: message);

  /// Asks before an action that cannot be undone; the confirm button is red.
  Future<bool> confirmDestructive({
    required String title,
    required String message,
    String? confirmLabel,
    Key confirmKey = const Key('confirm-delete'),
  }) async {
    final confirmed = await showMaicentaDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => closeDialog(dialogContext, false),
            child: Text(dialogContext.l10n.workspaceCancel),
          ),
          FilledButton(
            key: confirmKey,
            style: FilledButton.styleFrom(
              backgroundColor: MaicentaPalette.of(dialogContext).danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => closeDialog(dialogContext, true),
            child: Text(confirmLabel ?? dialogContext.l10n.workspaceDelete),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  // ---------------------------------------------------------------------
  // Reminders

  /// Reminders that are due now and neither closed nor postponed.
  /// How far back an unanswered reminder is still shown; older ones are
  /// considered stale (for example events downloaded from a shared calendar).
  static const reminderLookback = Duration(days: 7);

  /// How far ahead reminders are handed to the operating system.
  static const reminderHorizon = Duration(days: 14);

  static String reminderKey(
    LocalCalendarItem event,
    EventOccurrence occurrence,
  ) => event.recurring ? '${event.id}#${occurrence.isoDate}' : event.id;

  String eventReminderDetail(EventOccurrence occurrence) => [
    if (occurrence.allDay)
      appL10n.workspaceReminderAllDay(formatDate(occurrence.startsAt))
    else
      appL10n.workspaceReminderStarts(formatDateTime(occurrence.startsAt)),
    if (occurrence.event.location case final location? when location.isNotEmpty)
      location,
  ].join(' · ');

  String taskReminderDetail(LocalTaskItem task) => task.dueAt == null
      ? appL10n.workspaceReminderNoDueDate
      : appL10n.workspaceReminderDue(formatDate(task.dueAt!));

  /// Reminders that are due now and neither closed nor postponed.
  List<ReminderEntry> dueReminders(DateTime now) {
    bool postponed(String id) {
      final until = snoozedReminders[id];
      return until != null && until.isAfter(now);
    }

    final entries = <ReminderEntry>[];
    final windowStart = now.subtract(reminderLookback);
    final windowEnd = now.add(const Duration(days: 3));
    for (final event in calendarItems) {
      if (event.reminderMinutesBefore == null) continue;
      for (final occurrence in occurrencesBetween(
        event,
        windowStart,
        windowEnd,
      )) {
        final at = occurrence.reminderAt;
        if (at == null || at.isAfter(now) || occurrence.reminderDismissed) {
          continue;
        }
        final key = reminderKey(event, occurrence);
        if (postponed(key)) continue;
        entries.add(
          ReminderEntry(
            id: key,
            itemId: event.id,
            kind: ReminderKind.event,
            title: event.title,
            detail: eventReminderDetail(occurrence),
            dueAt: occurrence.startsAt,
            occurrenceStart: occurrence.startsAt,
          ),
        );
      }
    }
    for (final task in tasks) {
      final at = task.reminderAt;
      if (at == null ||
          task.done ||
          task.reminderDismissed ||
          at.isAfter(now) ||
          postponed(task.id)) {
        continue;
      }
      entries.add(
        ReminderEntry(
          id: task.id,
          itemId: task.id,
          kind: ReminderKind.task,
          title: task.title,
          detail: taskReminderDetail(task),
          dueAt: at,
        ),
      );
    }
    entries.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return entries;
  }

  /// Reminders that will become due within [reminderHorizon], including
  /// postponed ones at their new time.
  List<PlannedNotification> upcomingReminders(DateTime now) {
    final horizon = now.add(reminderHorizon);
    final planned = <PlannedNotification>[];
    for (final event in calendarItems) {
      if (event.reminderMinutesBefore == null) continue;
      for (final occurrence in occurrencesBetween(
        event,
        now,
        horizon.add(const Duration(days: 3)),
      )) {
        final at = occurrence.reminderAt;
        if (at == null || occurrence.reminderDismissed) continue;
        final key = reminderKey(event, occurrence);
        final due = snoozedReminders[key] ?? at;
        if (!due.isAfter(now) || due.isAfter(horizon)) continue;
        planned.add(
          PlannedNotification(
            id: key,
            title: event.title,
            body: eventReminderDetail(occurrence),
            at: due,
          ),
        );
      }
    }
    for (final task in tasks) {
      final at = task.reminderAt;
      if (at == null || task.done || task.reminderDismissed) continue;
      final due = snoozedReminders[task.id] ?? at;
      if (!due.isAfter(now) || due.isAfter(horizon)) continue;
      planned.add(
        PlannedNotification(
          id: task.id,
          title: task.title,
          body: taskReminderDetail(task),
          at: due,
        ),
      );
    }
    return planned;
  }

  /// Hands the upcoming reminders to the operating system.
  void planSystemNotifications() {
    unawaited(
      widget.systemNotifier.schedule(upcomingReminders(DateTime.now())),
    );
  }

  void onNotificationTap() {
    if (!mounted) return;
    unawaited(checkReminders());
  }

  Future<void> checkReminders() async {
    if (!mounted || reminderDialogOpen) return;
    final entries = dueReminders(DateTime.now());
    if (entries.isEmpty) return;
    for (final entry in entries) {
      if (notifiedReminderIds.add(entry.id)) {
        unawaited(
          widget.systemNotifier.show(
            PlannedNotification(
              id: entry.id,
              title: entry.title,
              body: entry.detail,
              at: entry.dueAt,
            ),
          ),
        );
      }
    }
    reminderDialogOpen = true;
    try {
      await showReminderDialog(
        context,
        entries: entries,
        onDismiss: dismissReminder,
        onSnooze: (entry, delay) {
          snoozedReminders[entry.id] = DateTime.now().add(delay);
          notifiedReminderIds.remove(entry.id);
          planSystemNotifications();
        },
        onOpen: openReminder,
      );
    } finally {
      reminderDialogOpen = false;
    }
  }

  Future<void> dismissReminder(ReminderEntry entry) async {
    switch (entry.kind) {
      case ReminderKind.event:
        final index = calendarItems.indexWhere(
          (item) => item.id == entry.itemId,
        );
        if (index < 0) return;
        final through = entry.occurrenceStart ?? calendarItems[index].startsAt;
        final current = calendarItems[index].reminderDismissedThrough;
        final updated = calendarItems[index].copyWith(
          reminderDismissedThrough: current != null && current.isAfter(through)
              ? current
              : through,
        );
        try {
          await widget.mailDataSource.saveCalendarEvent(updated);
        } on Object catch (error) {
          showPersistenceError(error);
          return;
        }
        if (mounted) setState(() => calendarItems[index] = updated);
      case ReminderKind.task:
        final index = tasks.indexWhere((item) => item.id == entry.itemId);
        if (index < 0) return;
        final updated = tasks[index].copyWith(reminderDismissed: true);
        try {
          await widget.mailDataSource.saveTask(updated);
        } on Object catch (error) {
          showPersistenceError(error);
          return;
        }
        if (mounted) setState(() => tasks[index] = updated);
    }
    snoozedReminders.remove(entry.id);
    planSystemNotifications();
  }

  void openReminder(ReminderEntry entry) {
    switch (entry.kind) {
      case ReminderKind.event:
        final event = calendarItems.cast<LocalCalendarItem?>().firstWhere(
          (item) => item!.id == entry.itemId,
          orElse: () => null,
        );
        if (event == null) return;
        setState(() {
          module = WorkspaceModule.calendar;
          calendarFocus = entry.occurrenceStart ?? event.startsAt;
        });
        unawaited(openEvent(event, occurrenceDate: entry.occurrenceStart));
      case ReminderKind.task:
        final task = tasks.cast<LocalTaskItem?>().firstWhere(
          (item) => item!.id == entry.itemId,
          orElse: () => null,
        );
        if (task == null) return;
        setState(() {
          module = WorkspaceModule.tasks;
          selectedTaskId = task.id;
        });
        unawaited(openTask(task));
    }
  }

  Future<void> showAccountSettings() async {
    final action = await showMaicentaDialog<AccountManagementAction>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AccountManagerDialog(
        accounts: mailAccounts,
        davAccounts: davAccounts,
        collections: collections,
      ),
    );
    if (action == null || !mounted) return;
    if (action.type == AccountManagementActionType.aliases) {
      await editSenderAliases(action.account!);
      return;
    }
    if (action.type == AccountManagementActionType.offline) {
      await editOfflineMail(action.account!);
      return;
    }
    if (action.type == AccountManagementActionType.addDav ||
        action.type == AccountManagementActionType.editDav) {
      await setupDavAccount(action.davAccount);
      return;
    }
    if (action.type == AccountManagementActionType.deleteDav) {
      await removeDavAccount(action.davAccount!);
      return;
    }
    if (action.type == AccountManagementActionType.delete) {
      final account = action.account!;
      final confirmed = await showMaicentaDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.l10n.accountsRemoveTitle),
          content: Text(
            dialogContext.l10n.accountsRemoveMailMessage(account.displayName),
          ),
          actions: [
            TextButton(
              onPressed: () => closeDialog(dialogContext, false),
              child: Text(dialogContext.l10n.workspaceCancel),
            ),
            FilledButton(
              key: const Key('account-delete-confirm'),
              onPressed: () => closeDialog(dialogContext, true),
              child: Text(dialogContext.l10n.accountsRemoveConfirm),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      unawaited(removeAccount(account));
      return;
    }
    await setupMailAccount(
      action.type == AccountManagementActionType.edit ? action.account : null,
    );
  }

  /// Opens the mail account dialog to add an account or, with [existing],
  /// to change it or sign in to it again; saves and synchronizes the result.
  Future<void> setupMailAccount(MailAccountConfig? existing) async {
    final result = await showMaicentaDialog<AccountSetupResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AccountSetupDialog(
        existing: existing,
        onTest: widget.mailDataSource.testAccount,
        onTestOAuth: widget.mailDataSource.testOAuthAccount,
      ),
    );
    if (result == null) return;
    try {
      if (result.oauthTokens == null) {
        await widget.mailDataSource.saveAccount(
          result.account,
          result.password,
        );
      } else {
        await widget.mailDataSource.saveOAuthAccount(
          result.account,
          result.oauthTokens!,
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      showInformation(
        context.l10n.accountsNotSavedTitle,
        context.l10n.accountsNotSavedMailMessage('$error'),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = mailAccounts.indexWhere(
        (account) => account.id == result.account.id,
      );
      if (index < 0) {
        mailAccounts.add(result.account);
      } else {
        mailAccounts[index] = result.account;
      }
      offlineMode = false;
      offlineModeChosen = false;
    });
    showNotice(context.l10n.accountsSavedSyncStarts, tone: NoticeTone.success);
    await synchronize();
  }

  Future<void> setupDavAccount(DavAccountConfig? existing) async {
    final result = await showDavAccountDialog(
      context,
      existing: existing,
      onTest: widget.mailDataSource.testDavAccount,
    );
    if (result == null || !mounted) return;
    try {
      await widget.mailDataSource.saveDavAccount(
        result.account,
        result.password,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showInformation(
        context.l10n.accountsNotSavedTitle,
        context.l10n.accountsNotSavedDavMessage('$error'),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = davAccounts.indexWhere(
        (account) => account.id == result.account.id,
      );
      if (index < 0) {
        davAccounts.add(result.account);
      } else {
        davAccounts[index] = result.account;
      }
      offlineMode = false;
      offlineModeChosen = false;
    });
    showNotice(context.l10n.accountsDavSaved, tone: NoticeTone.success);
    await synchronize();
  }

  Future<void> removeDavAccount(DavAccountConfig account) async {
    final confirmed = await confirmDeletion(
      context.l10n.accountsRemoveTitle,
      context.l10n.accountsRemoveDavMessage(account.displayName),
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.mailDataSource.deleteDavAccount(account.id);
    } on Object catch (error) {
      if (!mounted) return;
      showPersistenceError(error);
      return;
    }
    if (!mounted) return;
    unawaited(forgetAccountInSpaces(account.id));
    setState(() {
      davAccounts.removeWhere((item) => item.id == account.id);
      final removed = collections
          .where((collection) => collection.accountId == account.id)
          .map((collection) => collection.id)
          .toSet();
      collections.removeWhere((collection) => removed.contains(collection.id));
      calendarItems.removeWhere(
        (event) => removed.contains(event.collectionId),
      );
      tasks.removeWhere((task) => removed.contains(task.collectionId));
      contacts.removeWhere((contact) => removed.contains(contact.collectionId));
      if (mailAccounts.isEmpty && davAccounts.isEmpty) offlineMode = true;
    });
    planSystemNotifications();
    showNotice(context.l10n.accountsRemoved, tone: NoticeTone.success);
  }

  Future<void> editSenderAliases(MailAccountConfig account) async {
    final aliases = await showMaicentaDialog<List<MailSenderAlias>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SenderAliasesDialog(account: account),
    );
    if (aliases == null || !mounted) return;
    final List<MailSenderAlias> stored;
    try {
      stored = await widget.mailDataSource.saveAccountAliases(
        account.id,
        aliases,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showInformation(
        context.l10n.accountsAliasesNotSavedTitle,
        context.l10n.accountsAliasesNotSavedMessage('$error'),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = mailAccounts.indexWhere((item) => item.id == account.id);
      if (index >= 0) {
        mailAccounts[index] = mailAccounts[index].copyWith(aliases: stored);
      }
    });
    showNotice(
      stored.isEmpty
          ? context.l10n.accountsNoAliasesLeft(account.displayName)
          : context.l10n.accountsAliasesSaved,
    );
  }

  /// Lets the user choose how much of [account]'s mail is downloaded for
  /// offline use, saves it, and starts the download.
  Future<void> editOfflineMail(MailAccountConfig account) async {
    final choice = await showMaicentaDialog<OfflineMailChoice>(
      context: context,
      builder: (_) => OfflineMailDialog(account: account),
    );
    if (choice == null || !mounted) return;
    try {
      await widget.mailDataSource.saveOfflineMailPolicy(
        account.id,
        choice.period,
        attachments: choice.attachments,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showInformation(
        context.l10n.accountsOfflineNotSavedTitle,
        context.l10n.accountsOfflineNotSavedMessage('$error'),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = mailAccounts.indexWhere((item) => item.id == account.id);
      if (index >= 0) {
        mailAccounts[index] = mailAccounts[index].copyWith(
          offlinePeriod: choice.period,
          offlineAttachments: choice.attachments,
        );
      }
    });
    showNotice(context.l10n.accountsOfflineSaved, tone: NoticeTone.success);
    if (!offlineMode) unawaited(synchronize(automatic: true));
  }

  /// Removes [account] without making the user wait.
  ///
  /// The account, its folders, and its messages disappear from the UI at once.
  /// The profile removes them in the background: a running synchronization
  /// pass writes to the same profile, so it is asked to stop at its next safe
  /// point (before the next account or IMAP folder) and the removal waits for
  /// that. Removals run one after another. If the profile refuses the
  /// removal, the account is shown again with an explanation.
  Future<void> removeAccount(MailAccountConfig account) {
    final hidden = hideAccount(account.id);
    stopSynchronizationRequested = synchronizing;
    if (synchronizing) widget.mailDataSource.requestSynchronizationStop();
    final removal = accountRemovals.then(
      (_) => removeAccountInBackground(account, hidden),
    );
    accountRemovals = removal;
    return removal;
  }

  /// Removes everything of [accountId] from the visible workspace and returns
  /// it, so a failed removal can put it back.
  ({
    MailAccountConfig? account,
    List<MailFolder> folders,
    List<DemoMessage> messages,
  })
  hideAccount(String accountId) {
    final account = mailAccounts
        .where((item) => item.id == accountId)
        .firstOrNull;
    final hiddenFolders = folders
        .where((folder) => folder.accountId == accountId)
        .toList(growable: false);
    final hiddenMessages = messages
        .where((message) => message.accountId == accountId)
        .toList(growable: false);
    final previouslySelectedId = selectedMail?.id;
    final previousIndex = selectedMessage;
    setState(() {
      accountsBeingRemoved.add(accountId);
      final hiddenFolderIds = {for (final folder in hiddenFolders) folder.id};
      mailAccounts = mailAccounts
          .where((item) => item.id != accountId)
          .toList();
      folders = folders
          .where((folder) => !hiddenFolderIds.contains(folder.id))
          .toList();
      favoriteFolderIds = favoriteFolderIds
          .where((id) => !hiddenFolderIds.contains(id))
          .toList();
      folderOrderIds = folderOrderIds
          .where((id) => !hiddenFolderIds.contains(id))
          .toList();
      messages = messages
          .where((message) => message.accountId != accountId)
          .toList();
      profileSearchResults = profileSearchResults
          ?.where((message) => message.accountId != accountId)
          .toList();
      if (!folders.any((folder) => folder.id == selectedFolder)) {
        selectedFolder = folderIdForRole('inbox');
      }
      selectedMessage = selectionAfterListChange(
        previouslySelectedId,
        previousIndex,
      );
    });
    return (account: account, folders: hiddenFolders, messages: hiddenMessages);
  }

  Future<void> removeAccountInBackground(
    MailAccountConfig account,
    ({
      MailAccountConfig? account,
      List<MailFolder> folders,
      List<DemoMessage> messages,
    })
    hidden,
  ) async {
    try {
      while ((synchronizing || newMailChecks.containsKey(account.id)) &&
          mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!mounted) return;
      final WorkspaceDataSnapshot snapshot;
      try {
        snapshot = await widget.mailDataSource.deleteAccount(account.id);
      } on Object catch (error) {
        if (!mounted) return;
        setState(() {
          accountsBeingRemoved.remove(account.id);
          final restored = hidden.account;
          if (restored != null &&
              !mailAccounts.any((item) => item.id == restored.id)) {
            mailAccounts = [...mailAccounts, restored];
          }
          folders = [...folders, ...hidden.folders];
          messages = [...messages, ...hidden.messages];
        });
        showInformation(
          context.l10n.accountsNotRemovedTitle,
          context.l10n.accountsNotRemovedMessage(account.displayName, '$error'),
        );
        return;
      }
      if (!mounted) return;
      accountsBeingRemoved.remove(account.id);
      replaceWorkspace(snapshot);
      unawaited(forgetAccountInSpaces(account.id));
      showNotice(
        context.l10n.accountsRemovedFromProfile(account.displayName),
        tone: NoticeTone.success,
      );
    } finally {
      accountsBeingRemoved.remove(account.id);
      if (accountsBeingRemoved.isEmpty) stopSynchronizationRequested = false;
    }
  }

  void replaceWorkspace(WorkspaceDataSnapshot snapshot) {
    searchGeneration += 1;
    final previouslySelectedId = selectedMail?.id;
    final previouslySelectedFolder = selectedFolder;
    final activeQuery = query;
    final shouldAdoptTheme =
        snapshot.darkModeEnabled != widget.darkModeEnabled &&
        widget.onDarkModeChanged != null;
    // Accounts that are being removed in the background stay hidden even if
    // a snapshot taken before their removal still contains them.
    final removed = accountsBeingRemoved;
    final visibleFolders = snapshot.folders
        .where((folder) => !removed.contains(folder.accountId))
        .toList();
    final visibleFolderIds = {for (final folder in visibleFolders) folder.id};
    setState(() {
      folders = visibleFolders;
      favoriteFolderIds = snapshot.favoriteFolderIds
          .where(visibleFolderIds.contains)
          .toList();
      collapsedFolderIds = snapshot.collapsedFolderIds.toSet();
      accountOrderIds = snapshot.accountOrderIds.toList();
      folderOrderIds = snapshot.folderOrderIds
          .where(visibleFolderIds.contains)
          .toList();
      messages = snapshot.messages
          .where((message) => !removed.contains(message.accountId))
          .toList();
      // Size-ordered pages are not part of the snapshot; load them again.
      largestLoaded.clear();
      largestComplete.clear();
      largestLoading.clear();
      sizeLoadedIds.clear();
      calendarItems = snapshot.calendarEvents.toList();
      tasks = snapshot.tasks.toList();
      contacts = snapshot.contacts.toList();
      mailAccounts = snapshot.mailAccounts
          .where((account) => !removed.contains(account.id))
          .toList();
      davAccounts = snapshot.davAccounts.toList();
      collections = snapshot.collections.toList();
      pendingMailOperations = snapshot.pendingMailOperations;
      catalogMessagesRemaining = snapshot.catalogMessagesRemaining;
      deltaMailboxesSynchronized = snapshot.deltaMailboxesSynchronized;
      fullMailboxesReconciled = snapshot.fullMailboxesReconciled;
      qresyncMailboxesSynchronized = snapshot.qresyncMailboxesSynchronized;
      profileSearchResults = null;
      searchInProgress = false;
      final largestAccount = largestAccountId;
      final keepsLargestView =
          largestAccount != null &&
          mailAccounts.any((account) => account.id == largestAccount);
      final keepsVirtualView =
          selectedFolder.startsWith('virtual.') &&
          !selectedFolder.startsWith(largestMessagesFolderPrefix);
      if (!keepsLargestView &&
          !keepsVirtualView &&
          !folders.any((folder) => folder.id == selectedFolder)) {
        selectedFolder = folderIdForRole('inbox');
      }
      final refreshedVisible = filteredMessages;
      final refreshedIndex = previouslySelectedId == null
          ? -1
          : refreshedVisible.indexWhere(
              (message) => message.id == previouslySelectedId,
            );
      selectedMessage = refreshedIndex >= 0
          ? refreshedIndex
          : refreshedVisible.isEmpty
          ? 0
          : selectedMessage.clamp(0, refreshedVisible.length - 1);
    });
    if (shouldAdoptTheme) {
      unawaited(changeDarkMode(snapshot.darkModeEnabled));
    }
    watchInboxes();
    if (selectedFolder != previouslySelectedFolder) restartIdleWatcher();
    unawaited(loadLargestMessages());
    // Words still being typed are searched once typing pauses.
    if (activeQuery.trim().isNotEmpty && !typedSearchPending) {
      // A refresh keeps the server search of the same words.
      searchWorkspace(activeQuery, searchServer: false);
    }
  }

  Future<void> changeDarkMode(bool enabled) async {
    try {
      await widget.onDarkModeChanged?.call(enabled);
    } on Object catch (error) {
      if (mounted) showPersistenceError(error);
    }
  }

  /// Looks for a newer release and offers it. Automatic checks run at most
  /// daily, never in offline mode, and fail silently; a check the user
  /// started reports every outcome.
  Future<void> checkForUpdates({required bool automatic}) async {
    final service = widget.appUpdates;
    if (service == null || !service.supported || updateCheckRunning) return;
    final userOffline = offlineMode && offlineModeChosen;
    if (automatic && (userOffline || !service.automaticCheckDue)) return;
    if (!automatic && userOffline) {
      showNotice(
        context.l10n.workspaceUpdatesOffline,
        tone: NoticeTone.warning,
      );
      return;
    }
    updateCheckRunning = true;
    try {
      final update = await service.check(automatic: automatic);
      if (!mounted) return;
      if (update == null) {
        if (!automatic) {
          showNotice(context.l10n.workspaceUpToDate, tone: NoticeTone.success);
        }
        return;
      }
      await showAppUpdateDialog(context, service: service, update: update);
    } on Object catch (error) {
      if (!automatic && mounted) {
        showInformation(
          context.l10n.workspaceUpdateCheckFailedTitle,
          context.l10n.workspaceUpdateCheckFailedMessage('$error'),
        );
      }
    } finally {
      updateCheckRunning = false;
    }
  }

  /// Shows a short notice. An [action], such as undoing what just happened,
  /// keeps the notice a little longer but still lets it go by itself.
  void showNotice(
    String message, {
    NoticeTone tone = NoticeTone.info,
    SnackBarAction? action,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: NoticeContent(message, tone: tone),
        action: action,
        persist: false,
        duration: action == null
            ? const Duration(milliseconds: 4000)
            : const Duration(seconds: 8),
      ),
    );
  }

  void showPersistenceError(Object error) {
    if (!mounted) return;
    showInformation(
      context.l10n.workspaceChangeNotSavedTitle,
      context.l10n.workspaceChangeNotSavedMessage('$error'),
    );
  }

  /// Accounts whose new sign-in the user postponed; automatic
  /// synchronizations do not ask again until the app restarts.
  final Set<String> signInPostponed = {};

  /// Automatic synchronizations in a row in which an account's sign-in was
  /// rejected. The core already retries a sign-in that fails in passing;
  /// a rejection in the background still has to repeat in the next
  /// synchronization before the user is asked to sign in again.
  final Map<String, int> signInFailures = {};

  /// Counts the rejected sign-in that [warning] reports and says whether it
  /// is confirmed: at once when the user started the synchronization, or
  /// when the previous automatic one was rejected as well.
  bool signInFailureConfirmed(String warning, bool automatic) {
    final accountId = reauthenticationAccountId(warning);
    if (accountId == null) return false;
    final failures = (signInFailures[accountId] ?? 0) + 1;
    signInFailures[accountId] = failures;
    return !automatic || failures >= 2;
  }

  bool signInOfferOpen = false;

  /// Replaces a "sign in again" error of the core with a readable text.
  String readableMailError(String error) {
    final accountId = reauthenticationAccountId(error);
    if (accountId == null) return error;
    return context.l10n.reauthenticationShort(
      accountById(accountId)?.displayName ?? accountId,
    );
  }

  /// When [error] says that an account's sign-in was rejected, for example
  /// because its access was revoked, explains this and offers to sign in
  /// again; returns whether it did.
  bool offerSignInAgain(Object error, {bool automatic = false}) {
    final accountId = reauthenticationAccountId('$error');
    final account = accountId == null ? null : accountById(accountId);
    if (account == null) return false;
    if (signInOfferOpen ||
        (automatic && signInPostponed.contains(account.id))) {
      return true;
    }
    signInOfferOpen = true;
    unawaited(() async {
      final signIn = await showMaicentaDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.l10n.reauthenticationTitle),
          content: Text(
            account.authentication == 'password'
                ? dialogContext.l10n.reauthenticationPasswordMessage(
                    account.displayName,
                  )
                : dialogContext.l10n.reauthenticationMessage(
                    account.displayName,
                  ),
          ),
          actions: [
            TextButton(
              key: const Key('reauthentication-later'),
              onPressed: () => closeDialog(dialogContext, false),
              child: Text(dialogContext.l10n.reauthenticationLater),
            ),
            FilledButton(
              key: const Key('reauthentication-sign-in'),
              onPressed: () => closeDialog(dialogContext, true),
              child: Text(dialogContext.l10n.reauthenticationSignIn),
            ),
          ],
        ),
      );
      signInOfferOpen = false;
      if (!mounted) return;
      if (signIn != true) {
        signInPostponed.add(account.id);
        return;
      }
      signInPostponed.remove(account.id);
      await setupMailAccount(account);
    }());
    return true;
  }

  void showInformation(String title, String message) {
    showMaicentaDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => closeDialog(context),
            child: Text(context.l10n.workspaceClose),
          ),
        ],
      ),
    );
  }

  /// Opens [attachment] in the system's default app, such as Preview for
  /// PDFs and pictures. Files that could run code are only saved.
  Future<void> openAttachment(MailAttachmentData attachment) async {
    final l10n = context.l10n;
    if (attachmentMayRunCode(attachment.fileName)) {
      showInformation(
        l10n.attachmentBlockedTitle,
        l10n.attachmentBlockedMessage(attachment.fileName),
      );
      return;
    }
    try {
      final path = await attachmentViewPath(attachment.fileName);
      await widget.mailDataSource.exportAttachment(attachment.id, path);
      final opened = await openAttachmentFile(path);
      if (!mounted || opened) return;
      showInformation(
        l10n.attachmentNotOpened,
        l10n.attachmentNoViewer(attachment.fileName),
      );
    } on Object catch (error) {
      if (!mounted) return;
      if (!offerSignInAgain(error)) {
        showInformation(l10n.attachmentNotOpened, error.toString());
      }
    }
  }

  /// Opens an attachment of the mail being written. The viewer gets a copy,
  /// so changes made there do not alter what is sent.
  Future<void> openComposeAttachment(ComposeAttachment attachment) async {
    final l10n = context.l10n;
    if (attachmentMayRunCode(attachment.name)) {
      showInformation(
        l10n.attachmentBlockedTitle,
        l10n.composeAttachmentBlocked(attachment.name),
      );
      return;
    }
    try {
      final path = await attachmentViewPath(attachment.name);
      final storedId = attachment.storedAttachmentId;
      if (attachment.path.isNotEmpty) {
        await File(attachment.path).copy(path);
      } else if (storedId != null) {
        await widget.mailDataSource.exportAttachment(storedId, path);
      } else {
        return;
      }
      final opened = await openAttachmentFile(path);
      if (!mounted || opened) return;
      showInformation(
        l10n.attachmentNotOpened,
        l10n.composeAttachmentNoViewer(attachment.name),
      );
    } on Object catch (error) {
      if (!mounted) return;
      showInformation(l10n.attachmentNotOpened, error.toString());
    }
  }

  Future<void> saveAttachment(MailAttachmentData attachment) async {
    try {
      final destination = await getSaveLocation(
        suggestedName: attachment.fileName,
        confirmButtonText: context.l10n.workspaceSave,
      );
      if (destination == null) return;
      await widget.mailDataSource.exportAttachment(
        attachment.id,
        destination.path,
      );
      if (!mounted) return;
      showNotice(
        context.l10n.workspaceAttachmentSaved(attachment.fileName),
        tone: NoticeTone.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      if (!offerSignInAgain(error)) {
        showInformation(
          context.l10n.workspaceAttachmentNotSaved,
          error.toString(),
        );
      }
    }
  }

  Future<void> exportWorkspace() async {
    final action = await showMaicentaDialog<ProfileTransferAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.profileTransferTitle),
        content: SizedBox(
          width: 440,
          child: Text(dialogContext.l10n.profileTransferMessage),
        ),
        actions: [
          TextButton(
            onPressed: () => closeDialog(dialogContext),
            child: Text(dialogContext.l10n.workspaceCancel),
          ),
          OutlinedButton.icon(
            onPressed: () =>
                closeDialog(dialogContext, ProfileTransferAction.import),
            icon: const Icon(Icons.file_download_outlined),
            label: Text(dialogContext.l10n.profileImport),
          ),
          FilledButton.icon(
            onPressed: () =>
                closeDialog(dialogContext, ProfileTransferAction.export),
            icon: const Icon(Icons.lock_outline),
            label: Text(dialogContext.l10n.profileCreateBackup),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == ProfileTransferAction.export) {
      await createProfileBackup();
    } else {
      await restoreProfileBackup();
    }
  }

  Future<void> createProfileBackup() async {
    final timestamp = DateTime.now().toUtc().toIso8601String().replaceAll(
      ':',
      '-',
    );
    final destination = await getSaveLocation(
      suggestedName: 'maicenta-profile-$timestamp.maicenta-profile',
      confirmButtonText: context.l10n.profileCreateBackup,
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.profileFileType,
          extensions: const ['maicenta-profile'],
        ),
      ],
    );
    if (!mounted || destination == null) return;
    final password = await requestProfilePassword(confirmPassword: true);
    if (!mounted || password == null) return;
    try {
      await widget.mailDataSource.exportProfile(destination.path, password);
      if (!mounted) return;
      showInformation(
        context.l10n.profileBackupCreatedTitle,
        context.l10n.profileBackupCreatedMessage(destination.path),
      );
    } on Object catch (error) {
      if (!mounted) return;
      showInformation(context.l10n.profileExportFailed, error.toString());
    }
  }

  Future<void> restoreProfileBackup() async {
    final source = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.profileFileType,
          extensions: const ['maicenta-profile'],
        ),
      ],
    );
    if (!mounted || source == null) return;
    final password = await requestProfilePassword(confirmPassword: false);
    if (!mounted || password == null) return;
    final confirmed = await showMaicentaDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.profileReplaceTitle),
        content: Text(dialogContext.l10n.profileReplaceMessage),
        actions: [
          TextButton(
            onPressed: () => closeDialog(dialogContext, false),
            child: Text(dialogContext.l10n.workspaceCancel),
          ),
          FilledButton(
            onPressed: () => closeDialog(dialogContext, true),
            child: Text(dialogContext.l10n.profileRestore),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final snapshot = await widget.mailDataSource.importProfile(
        source.path,
        password,
      );
      if (!mounted) return;
      replaceWorkspace(snapshot);
      rememberedRecipientsLoad = loadRememberedRecipients();
      // The restored profile brings its own AI access settings.
      unawaited(
        widget.aiAccess?.apply().then<void>((_) {}, onError: (Object _) {}),
      );
      setState(() {
        // An imported profile brings its own spaces; a sync never changes
        // them, so they are adopted only here.
        spaces = snapshot.spaces.toList();
        activeSpaceId =
            snapshot.spaces.any((space) => space.id == snapshot.activeSpaceId)
            ? snapshot.activeSpaceId
            : null;
        offlineMode = mailAccounts.isEmpty;
        offlineModeChosen = false;
      });
      showInformation(
        context.l10n.profileRestoredTitle,
        context.l10n.profileRestoredMessage,
      );
    } on Object catch (error) {
      if (!mounted) return;
      final newer = NewerProfileFailure.tryParse(error.toString());
      if (newer != null) {
        showInformation(
          NewerProfileFailure.title,
          '${NewerProfileFailure.importExplanation}\n\n${newer.details}',
        );
      } else {
        showInformation(context.l10n.profileImportFailed, error.toString());
      }
    }
  }

  Future<String?> requestProfilePassword({
    required bool confirmPassword,
  }) async {
    final password = TextEditingController();
    final confirmation = TextEditingController();
    String? validationError;
    final result = await showMaicentaDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text(
            confirmPassword
                ? context.l10n.profileSetExportPassword
                : context.l10n.profileExportPassword,
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: password,
                  obscureText: true,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: context.l10n.profilePassword,
                    helperText: confirmPassword
                        ? context.l10n.profilePasswordHelper
                        : null,
                    errorText: validationError,
                  ),
                ),
                if (confirmPassword) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmation,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: context.l10n.profileRepeatPassword,
                    ),
                    onSubmitted: (_) {},
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => closeDialog(dialogContext),
              child: Text(context.l10n.workspaceCancel),
            ),
            FilledButton(
              onPressed: () {
                final value = password.text;
                if (value.characters.length < 12) {
                  updateDialog(
                    () =>
                        validationError = context.l10n.profilePasswordTooShort,
                  );
                  return;
                }
                if (confirmPassword && value != confirmation.text) {
                  updateDialog(
                    () => validationError =
                        context.l10n.profilePasswordsDoNotMatch,
                  );
                  return;
                }
                closeDialog(dialogContext, value);
              },
              child: Text(
                confirmPassword
                    ? context.l10n.profileEncrypt
                    : context.l10n.profileUnlock,
              ),
            ),
          ],
        ),
      ),
    );
    password.dispose();
    confirmation.dispose();
    return result;
  }

  void showOptions() {
    showMaicentaDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: Text(context.l10n.optionsTitle),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    key: const Key('dark-mode-toggle'),
                    secondary: Icon(
                      widget.darkModeEnabled
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                    ),
                    title: Text(context.l10n.optionsDarkMode),
                    subtitle: Text(context.l10n.optionsDarkModeSubtitle),
                    value: widget.darkModeEnabled,
                    onChanged: (value) async {
                      final changeMode = widget.onDarkModeChanged;
                      if (changeMode == null) return;
                      try {
                        await changeMode(value);
                        if (dialogContext.mounted) updateDialog(() {});
                      } on Object catch (error) {
                        if (!mounted) return;
                        showPersistenceError(error);
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: Text(context.l10n.optionsLanguage),
                    trailing: DropdownButton<AppLanguage>(
                      key: const Key('options-language'),
                      value: widget.language,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(
                          value: AppLanguage.system,
                          child: Text(context.l10n.optionsLanguageSystem),
                        ),
                        // Language names stay in their own language.
                        const DropdownMenuItem(
                          value: AppLanguage.german,
                          child: Text('Deutsch'),
                        ),
                        const DropdownMenuItem(
                          value: AppLanguage.english,
                          child: Text('English'),
                        ),
                      ],
                      onChanged: (value) async {
                        final changeLanguage = widget.onLanguageChanged;
                        if (value == null || changeLanguage == null) return;
                        try {
                          await changeLanguage(value);
                          if (dialogContext.mounted) updateDialog(() {});
                        } on Object catch (error) {
                          if (!mounted) return;
                          showPersistenceError(error);
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    title: Text(context.l10n.optionsOfflineMode),
                    subtitle: Text(context.l10n.optionsOfflineModeSubtitle),
                    value: offlineMode,
                    onChanged: (value) {
                      setState(() {
                        offlineMode = value;
                        offlineModeChosen = value;
                      });
                      updateDialog(() {});
                      restartIdleWatcher();
                    },
                  ),
                  SwitchListTile(
                    title: Text(context.l10n.optionsShowFolderPane),
                    value: showFolderPane,
                    onChanged: (value) {
                      setState(() => showFolderPane = value);
                      updateDialog(() {});
                    },
                  ),
                  SwitchListTile(
                    title: Text(context.l10n.optionsShowReadingPane),
                    value: showReadingPane,
                    onChanged: (value) {
                      setState(() => showReadingPane = value);
                      updateDialog(() {});
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: Text(context.l10n.optionsHtmlFilter),
                    subtitle: Text(context.l10n.optionsAlwaysOn),
                  ),
                  if (widget.appUpdates case final updates?) ...[
                    SwitchListTile(
                      key: const Key('automatic-update-check-toggle'),
                      secondary: const Icon(Icons.update),
                      title: Text(context.l10n.optionsAutomaticUpdates),
                      subtitle: Text(
                        updates.supported
                            ? context.l10n.optionsAutomaticUpdatesSubtitle
                            : context.l10n.optionsAutomaticUpdatesUnsupported,
                      ),
                      value:
                          updates.supported &&
                          updates.preferences.automaticChecks,
                      onChanged: updates.supported
                          ? (value) async {
                              await updates.setAutomaticChecks(value);
                              if (dialogContext.mounted) updateDialog(() {});
                            }
                          : null,
                    ),
                    ListTile(
                      key: const Key('options-check-updates'),
                      leading: const Icon(Icons.system_update_alt_outlined),
                      title: Text(context.l10n.optionsCheckForUpdates),
                      enabled: updates.supported,
                      onTap: () {
                        closeDialog(dialogContext);
                        unawaited(checkForUpdates(automatic: false));
                      },
                    ),
                  ],
                  if (widget.aiAccess case final aiAccess?)
                    ListTile(
                      key: const Key('options-ai-access'),
                      leading: const Icon(Icons.smart_toy_outlined),
                      title: Text(context.l10n.optionsAiAccess),
                      subtitle: Text(context.l10n.optionsAiAccessSubtitle),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () =>
                          showAiAccessDialog(dialogContext, backend: aiAccess),
                    ),
                  ListTile(
                    key: const Key('options-about'),
                    leading: const Icon(Icons.info_outline),
                    title: Text(context.l10n.optionsAbout),
                    subtitle: Text(context.l10n.optionsAboutSubtitle),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => showMaicentaAboutDialog(
                      dialogContext,
                      loadBuildInfo: widget.loadBuildInfo,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => closeDialog(dialogContext),
              child: Text(context.l10n.optionsDone),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return WorkspaceShortcuts(
      onShortcut: runShortcut,
      // Only the message list deletes with a plain key; after a click into
      // the reading pane ⌫ must not move the mail into the trash.
      deleteAllowed: () => FocusManager.instance.primaryFocus == workspaceFocus,
      child: Focus(
        focusNode: workspaceFocus,
        autofocus: true,
        child: workspaceScaffold(context, l10n),
      ),
    );
  }

  Widget workspaceScaffold(BuildContext context, AppLocalizations l10n) {
    return Scaffold(
      body: Column(
        children: [
          AppTitleBar(
            moduleLabel: switch (module) {
              WorkspaceModule.mail => l10n.mailModule,
              WorkspaceModule.calendar => l10n.workspaceModuleCalendar,
              WorkspaceModule.tasks => l10n.workspaceModuleTasks,
              WorkspaceModule.contacts => l10n.workspaceModuleContacts,
            },
            spaceSwitcher: SpaceSwitcher(
              spaces: spaces,
              activeSpaceId: activeSpaceId,
              onSelected: (id) => unawaited(selectSpace(id)),
              onManage: () => unawaited(manageSpaces()),
            ),
            onSearch: searchAsTyped,
            onSearchSubmitted: searchWorkspace,
            searchController: searchController,
            onAdvancedSearch: () => unawaited(openAdvancedSearch()),
            searching: searchInProgress,
            searchScope: searchScope,
            onSearchScope: module == WorkspaceModule.mail
                ? selectSearchScope
                : null,
            onSynchronize: synchronize,
            synchronizing: synchronizing,
            onNotifications: () => showInformation(
              l10n.workspaceNotificationsTitle,
              l10n.workspaceNotificationsMessage,
            ),
            onSettings: () => showInformation(
              l10n.workspaceSettingsTitle,
              l10n.workspaceSettingsMessage,
            ),
            onAppMenu: () => showInformation(
              l10n.workspaceAppModulesTitle,
              l10n.workspaceAppModulesMessage,
            ),
            onProfile: () => showInformation(
              l10n.profileLocalTitle,
              mailAccounts.isEmpty
                  ? l10n.profileNoMailAccount
                  : mailAccounts
                        .map(
                          (account) =>
                              '${account.displayName}\n${account.email}',
                        )
                        .join('\n\n'),
            ),
          ),
          Ribbon(
            module: module,
            offlineMode: offlineMode,
            synchronizing: synchronizing,
            selectedIsDraft: selectedMail?.draft ?? false,
            commands: RibbonCommands(
              newItem: handleNewItem,
              editDraft: editSelectedDraft,
              reply: replyToSelected,
              replyAll: replyAllToSelected,
              forward: forwardSelected,
              archive: () => moveSelectedTo('archive'),
              delete: () => moveSelectedTo('trash'),
              toggleFlag: toggleSelectedFlag,
              synchronize: synchronize,
              mailRules: () => unawaited(manageMailRules()),
              toggleOffline: toggleOffline,
              showProgress: () => showInformation(
                l10n.workspaceSyncStatusTitle,
                [
                  pendingMailOperations == 0
                      ? l10n.workspaceSyncNoPending
                      : l10n.workspaceSyncPending(pendingMailOperations),
                  if (synchronizing) l10n.workspaceSyncRunning,
                  if (catalogMessagesRemaining > 0)
                    l10n.workspaceSyncCatalogRemaining(
                      catalogMessagesRemaining,
                    ),
                  if (deltaMailboxesSynchronized > 0 ||
                      fullMailboxesReconciled > 0)
                    l10n.workspaceSyncLastPass(
                      deltaMailboxesSynchronized,
                      fullMailboxesReconciled,
                    ),
                  if (qresyncMailboxesSynchronized > 0)
                    l10n.workspaceSyncQresync(qresyncMailboxesSynchronized),
                ].join('\n'),
              ),
              newFolder: createFolder,
              renameFolder: renameFolder,
              deleteFolder: deleteFolder,
              markAllRead: markAllRead,
              toggleFolderPane: () =>
                  setState(() => showFolderPane = !showFolderPane),
              toggleReadingPane: () =>
                  setState(() => showReadingPane = !showReadingPane),
              cycleSort: cycleSort,
              cycleZoom: cycleZoom,
              accountSettings: showAccountSettings,
              importExport: exportWorkspace,
              options: showOptions,
              toggleDarkMode: widget.onDarkModeChanged == null
                  ? null
                  : () => unawaited(changeDarkMode(!widget.darkModeEnabled)),
              darkMode: widget.darkModeEnabled,
            ),
          ),
          Expanded(child: moduleView()),
          StatusBar(
            module: module,
            summary: moduleSummary(),
            itemCount: spaceMessages.length,
            unreadCount: spaceMessages
                .where((message) => message.unread && !message.draft)
                .length,
            pendingMailOperations: pendingMailOperations,
            synchronizing: synchronizing,
            catalogMessagesRemaining: catalogMessagesRemaining,
            offlineItemsRemaining: offlineItemsRemaining,
            offlineMode: offlineMode,
            serverReach: serverReach,
            zoom: readingZoom,
          ),
        ],
      ),
    );
  }

  Widget moduleView() {
    final conversationSpace = activeSpace;
    return switch (module) {
      WorkspaceModule.mail => MailWorkspace(
        listNotice: serverSearchNotice,
        firstSyncRunning:
            synchronizing &&
            mailAccounts.any((account) => account.lastSyncAt == null),
        flaggedMessageCount: spaceMessages
            .where((message) => message.flagged)
            .length,
        messageListView: (selectedFolder, query.trim(), mailFilter),
        showMessageOrigin: listMixesFolders,
        messages: filteredMessages,
        folders: visibleFolders,
        accounts: mailAccounts
            .where((account) => inActiveSpace(account.id))
            .toList(),
        showLocalArea: inActiveSpace(localAreaAccountId),
        favoriteFolderIds: favoriteFolderIds,
        collapsedFolderIds: collapsedFolderIds,
        onToggleFolderCollapsed: (folderId) =>
            unawaited(toggleFolderCollapsed(folderId)),
        folderOrderIds: folderOrderIds,
        onFolderOrderChanged: (folderIds) =>
            unawaited(updateFolderOrder(folderIds)),
        accountOrderIds: accountOrderIds,
        onAccountMoved: (accountId, targetId) =>
            unawaited(moveAccount(accountId, targetId)),
        selectedMessage: selectedMessage,
        selectedFolder: selectedFolder,
        onMessageSelected: (index) {
          workspaceFocus.requestFocus();
          unawaited(selectMessage(index));
        },
        onMessageContextSelected: selectMessageForContext,
        onMessageOpened: openMessageWindow,
        onMessageContextAction: handleMailContextAction,
        onFolderSelected: selectFolder,
        onMessageDropped: (message, folder) =>
            unawaited(moveMessageByDrop(message, folder)),
        onFavoriteFolderOrderChanged: (folderIds) =>
            unawaited(updateFavoriteFolders(folderIds)),
        totalMessageCount:
            query.trim().isNotEmpty || selectedFolder.startsWith('virtual.')
            ? filteredMessages.length
            : selectedFolderData?.totalCount ?? filteredMessages.length,
        hasMoreMessages: canLoadMoreMessages,
        loadingMoreMessages: loadingMoreMessages,
        onLoadMoreMessages: loadMoreMessages,
        onReply: replyToSelected,
        onForward: forwardSelected,
        onEditDraft: editSelectedDraft,
        onSaveAttachment: saveAttachment,
        onOpenAttachment: openAttachment,
        onReloadContent: reloadMessageContent,
        contentLoads: loadingMessageContents,
        conversationKey: ValueKey(conversationSpace),
        loadConversation: (messageId) async {
          final loaded = await widget.mailDataSource.loadConversation(
            messageId,
            accountIds: conversationSpace?.accountIds,
          );
          return conversationSpace == null
              ? loaded
              : loaded
                    .where((mail) => conversationSpace.contains(mail.accountId))
                    .toList();
        },
        onOpenConversationMessage: (message) =>
            unawaited(openConversationMessage(message)),
        linkActions: mailLinkActions,
        onAccountSettings: showAccountSettings,
        onNewFolder: createFolder,
        paneWidths: paneWidths,
        onPaneWidthsChanged: (widths) => setState(() => paneWidths = widths),
        onPaneResizeEnd: () => unawaited(savePaneWidths()),
        onPaneWidthsReset: resetPaneWidths,
        onFolderContextAction: (folder, action) =>
            unawaited(handleFolderContextAction(folder, action)),
        filter: mailFilter,
        onFilterChanged: (value) => setState(() {
          mailFilter = value;
          selectedMessage = 0;
        }),
        sort: activeSort,
        sortChoices: sortChoices,
        onSortChanged: largestAccountId == null ? changeSort : null,
        showMessageSizes: sortsBySize,
        onShowLargestMessages: showLargestMessages,
        showFolderPane: showFolderPane,
        showReadingPane: showReadingPane,
        readingZoom: readingZoom,
        module: module,
        onModuleSelected: selectModule,
        onMoreApps: showMoreApps,
      ),
      WorkspaceModule.calendar => ClassicModuleWorkspace(
        module: module,
        onModuleSelected: selectModule,
        onMoreApps: showMoreApps,
        sidebar: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MiniCalendar(
                focused: calendarFocus,
                events: visibleCalendarEvents,
                onSelected: (day) => setState(() {
                  calendarFocus = day;
                  if (calendarView == CalendarView.month &&
                      day.month != calendarFocus.month) {
                    calendarView = CalendarView.day;
                  }
                }),
              ),
              const Divider(height: 28),
              Text(
                context.l10n.workspaceMyCalendars,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: MaicentaPalette.of(context).mutedText,
                ),
              ),
              if (inActiveSpace(localAreaAccountId))
                CollectionToggle(
                  key: const Key('calendar-personal-toggle'),
                  label: context.l10n.workspacePersonalCalendar,
                  color: MaicentaApp.primaryBlue,
                  enabled: calendarEnabled,
                  onChanged: (value) => setState(() => calendarEnabled = value),
                ),
              for (final calendar in eventCalendars)
                CollectionToggle(
                  key: Key('collection-toggle-${calendar.id}'),
                  label: calendar.name,
                  color:
                      parseCssColor(calendar.color) ?? MaicentaApp.primaryBlue,
                  enabled: calendar.enabled,
                  onChanged: (value) =>
                      unawaited(toggleCollection(calendar, value)),
                ),
              ...calendarAccessPrompts(context),
              if (davAccounts.isEmpty &&
                  eventCalendars.isEmpty &&
                  accountsWithoutCalendarAccess.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton.icon(
                    key: const Key('calendar-add-account'),
                    onPressed: () => unawaited(setupDavAccount(null)),
                    icon: const Icon(Icons.cloud_sync_outlined, size: 16),
                    label: Text(
                      context.l10n.workspaceConnectCalendarAccount,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
        ),
        child: CalendarWorkspace(
          events: visibleCalendarEvents,
          focused: calendarFocus,
          view: calendarView,
          colorOf: colorForEvent,
          onFocusedChanged: (day) => setState(() => calendarFocus = day),
          onViewChanged: (view) => setState(() => calendarView = view),
          onOpenEvent: (occurrence) => unawaited(
            openEvent(occurrence.event, occurrenceDate: occurrence.date),
          ),
          onCreateAt: (start, allDay) => unawaited(
            openEvent(null, initialStart: start, initialAllDay: allDay),
          ),
        ),
      ),
      WorkspaceModule.tasks => ClassicModuleWorkspace(
        module: module,
        onModuleSelected: selectModule,
        onMoreApps: showMoreApps,
        sidebar: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TaskFilterList(
              tasks: switch (activeTaskTopic) {
                final topic? => visibleTasks.where(topic.accepts).toList(),
                null => visibleTasks,
              },
              selected: taskFilter,
              onSelected: (filter) => setState(() => taskFilter = filter),
            ),
            TaskTopicList(
              tasks: visibleTasks,
              selected: activeTaskTopic,
              onSelected: (topic) => setState(() => taskTopic = topic),
            ),
            if (taskLists.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 16, 10, 2),
                child: Text(
                  context.l10n.workspaceTaskLists,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: MaicentaPalette.of(context).mutedText,
                  ),
                ),
              ),
              for (final list in taskLists)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: CollectionToggle(
                    key: Key('collection-toggle-${list.id}'),
                    label: list.name,
                    color: parseCssColor(list.color) ?? MaicentaApp.primaryBlue,
                    enabled: list.enabled,
                    onChanged: (value) =>
                        unawaited(toggleCollection(list, value)),
                  ),
                ),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: calendarAccessPrompts(context),
              ),
            ),
          ],
        ),
        child: TasksWorkspace(
          tasks: visibleTasks,
          filter: taskFilter,
          selectedId: selectedTaskId,
          onSelected: (task) => setState(() => selectedTaskId = task.id),
          onToggle: (task) => unawaited(toggleTask(task)),
          onOpen: (task) => unawaited(openTask(task)),
          onDelete: (task) => unawaited(confirmDeleteTask(task)),
          onQuickAdd: (title) => unawaited(quickAddTask(title)),
          topic: activeTaskTopic,
          onTopic: (topic) => setState(() => taskTopic = topic),
          order: taskOrder,
          onOrderChanged: (order) => setState(() => taskOrder = order),
        ),
      ),
      WorkspaceModule.contacts => ClassicModuleWorkspace(
        module: module,
        onModuleSelected: selectModule,
        onMoreApps: showMoreApps,
        sidebar: addressBooks.isEmpty && accountsWithoutCalendarAccess.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.l10n.workspaceAddressBooks,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: MaicentaPalette.of(context).mutedText,
                      ),
                    ),
                    CollectionToggle(
                      label: context.l10n.workspaceMyContacts,
                      color: MaicentaApp.primaryBlue,
                      enabled: true,
                      onChanged: null,
                    ),
                    for (final book in addressBooks)
                      CollectionToggle(
                        key: Key('collection-toggle-${book.id}'),
                        label: book.name,
                        color:
                            parseCssColor(book.color) ??
                            MaicentaApp.primaryBlue,
                        enabled: book.enabled,
                        onChanged: (value) =>
                            unawaited(toggleCollection(book, value)),
                      ),
                    ...calendarAccessPrompts(context),
                  ],
                ),
              ),
        child: ContactsWorkspace(
          contacts: visibleContacts,
          query: contactQuery,
          onQueryChanged: (value) => setState(() => contactQuery = value),
          selectedId: selectedContactId,
          onSelected: (contact) =>
              setState(() => selectedContactId = contact.id),
          onOpen: (contact) => unawaited(openContact(contact)),
          onDelete: (contact) => unawaited(confirmDeleteContact(contact)),
          onCompose: (contact, address) =>
              unawaited(composeToContact(contact, address)),
        ),
      ),
    };
  }

  /// Offers a new sign-in to Microsoft accounts that were added before
  /// MAICENTA asked for their calendars, contacts, and tasks.
  List<Widget> calendarAccessPrompts(BuildContext context) => [
    for (final account in accountsWithoutCalendarAccess)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Tooltip(
          message: context.l10n.calendarAccessTooltip,
          child: OutlinedButton.icon(
            key: Key('calendar-access-${account.id}'),
            onPressed: () => unawaited(setupMailAccount(account)),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            icon: const Icon(Icons.event_available_outlined, size: 16),
            label: Text(
              context.l10n.calendarAccessConnect(account.displayName),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ),
  ];

  /// Status-bar text for the calendar, task, and contact modules.
  String moduleSummary() {
    final today = dateOnly(DateTime.now());
    switch (module) {
      case WorkspaceModule.mail:
        return '';
      case WorkspaceModule.calendar:
        final events = visibleCalendarEvents;
        final todayCount = expandEvents(
          events,
          today,
          addDays(today, 1),
        ).length;
        return context.l10n.workspaceCalendarSummary(events.length, todayCount);
      case WorkspaceModule.tasks:
        final open = tasks.where((task) => !task.done).length;
        final overdue = tasks.where((task) => task.overdue).length;
        return overdue > 0
            ? context.l10n.workspaceTasksSummaryOverdue(open, overdue)
            : context.l10n.workspaceTasksSummary(open);
      case WorkspaceModule.contacts:
        return context.l10n.workspaceContactsSummary(contacts.length);
    }
  }

  void showMoreApps() {
    showInformation(
      context.l10n.workspaceMoreAppsTitle,
      context.l10n.workspaceMoreAppsMessage,
    );
  }
}

class AccountSetupResult {
  const AccountSetupResult({
    required this.account,
    this.password = '',
    this.oauthTokens,
  });

  final MailAccountConfig account;
  final String password;
  final MailOAuthTokens? oauthTokens;
}

enum AccountManagementActionType {
  add,
  edit,
  aliases,
  offline,
  delete,
  addDav,
  editDav,
  deleteDav,
}

class AccountManagementAction {
  const AccountManagementAction(this.type, [this.account, this.davAccount]);

  final AccountManagementActionType type;
  final MailAccountConfig? account;
  final DavAccountConfig? davAccount;
}

/// Checkbox row with a color swatch for a calendar, list, or address book.
class CollectionToggle extends StatelessWidget {
  const CollectionToggle({
    super.key,
    required this.label,
    required this.color,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final Color color;
  final bool enabled;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: CheckboxListTile(
        value: enabled,
        onChanged: onChanged == null
            ? null
            : (value) => onChanged!(value ?? true),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: color,
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AccountManagerDialog extends StatelessWidget {
  const AccountManagerDialog({
    super.key,
    required this.accounts,
    this.davAccounts = const [],
    this.collections = const [],
  });

  final List<MailAccountConfig> accounts;
  final List<DavAccountConfig> davAccounts;
  final List<WorkspaceCollection> collections;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final l10n = context.l10n;
    Widget sectionTitle(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: palette.mutedText,
        ),
      ),
    );
    return AlertDialog(
      title: Text(l10n.accountSettings),
      content: SizedBox(
        width: 680,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 460),
          child: ListView(
            shrinkWrap: true,
            children: [
              sectionTitle(l10n.accountsMailSection),
              if (accounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l10n.accountsNoMailAccount),
                ),
              for (final account in accounts) ...[
                ListTile(
                  key: Key('account-row-${account.id}'),
                  leading: const CircleAvatar(
                    child: Icon(Icons.alternate_email),
                  ),
                  title: Text(account.displayName),
                  subtitle: Text(
                    '${account.email}'
                    '${account.aliases.isEmpty ? '' : ' · ${l10n.accountsAliasCount(account.aliases.length)}'}'
                    '\n${account.imapHost} · '
                    '${account.lastSyncAt == null ? l10n.accountsNotSyncedYet : l10n.accountsLastSynced(formatDateTime(account.lastSyncAt!.toLocal()))}'
                    ' · ${l10n.accountsOfflineSummary(offlinePeriodLabel(l10n, account.offlinePeriod))}',
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('account-edit-${account.id}'),
                        tooltip: l10n.accountsEdit,
                        onPressed: () => closeDialog(
                          context,
                          AccountManagementAction(
                            AccountManagementActionType.edit,
                            account,
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        key: Key('account-aliases-${account.id}'),
                        tooltip: l10n.accountsSenderAddresses,
                        onPressed: () => closeDialog(
                          context,
                          AccountManagementAction(
                            AccountManagementActionType.aliases,
                            account,
                          ),
                        ),
                        icon: const Icon(Icons.alternate_email),
                      ),
                      IconButton(
                        key: Key('account-offline-${account.id}'),
                        tooltip: l10n.accountsOffline,
                        onPressed: () => closeDialog(
                          context,
                          AccountManagementAction(
                            AccountManagementActionType.offline,
                            account,
                          ),
                        ),
                        icon: Icon(
                          account.offlineAttachments
                              ? Icons.offline_pin
                              : Icons.offline_pin_outlined,
                        ),
                      ),
                      IconButton(
                        key: Key('account-delete-${account.id}'),
                        tooltip: l10n.accountsRemove,
                        onPressed: () => closeDialog(
                          context,
                          AccountManagementAction(
                            AccountManagementActionType.delete,
                            account,
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
              ],
              sectionTitle(l10n.accountsDavSection),
              if (davAccounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l10n.accountsNoDavAccount),
                ),
              for (final account in davAccounts) ...[
                ListTile(
                  key: Key('dav-account-row-${account.id}'),
                  leading: const CircleAvatar(
                    child: Icon(Icons.cloud_sync_outlined),
                  ),
                  title: Text(account.displayName),
                  subtitle: Text(
                    '${account.username} · ${account.serverUrl}\n'
                    '${collections.where((collection) => collection.accountId == account.id).map((collection) => collection.name).join(', ')}'
                    '${account.lastSyncAt == null ? '' : ' · ${l10n.accountsDavLastSynced(formatDateTime(account.lastSyncAt!.toLocal()))}'}',
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('dav-account-edit-${account.id}'),
                        tooltip: l10n.accountsEdit,
                        onPressed: () => closeDialog(
                          context,
                          AccountManagementAction(
                            AccountManagementActionType.editDav,
                            null,
                            account,
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        key: Key('dav-account-delete-${account.id}'),
                        tooltip: l10n.accountsRemove,
                        onPressed: () => closeDialog(
                          context,
                          AccountManagementAction(
                            AccountManagementActionType.deleteDav,
                            null,
                            account,
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => closeDialog(context),
          child: Text(l10n.workspaceClose),
        ),
        OutlinedButton.icon(
          key: const Key('dav-account-add'),
          onPressed: () => closeDialog(
            context,
            const AccountManagementAction(AccountManagementActionType.addDav),
          ),
          icon: const Icon(Icons.cloud_sync_outlined),
          label: Text(l10n.accountsConnectDav),
        ),
        FilledButton.icon(
          key: const Key('account-add'),
          onPressed: () => closeDialog(
            context,
            const AccountManagementAction(AccountManagementActionType.add),
          ),
          icon: const Icon(Icons.add),
          label: Text(l10n.accountsAddMail),
        ),
      ],
    );
  }
}

class AccountSetupDialog extends StatefulWidget {
  const AccountSetupDialog({
    super.key,
    this.existing,
    required this.onTest,
    this.onTestOAuth,
    this.onDetect,
    this.onAuthorizeOAuth,
  });

  final MailAccountConfig? existing;
  final Future<void> Function(MailAccountConfig account, String password)
  onTest;
  final Future<void> Function(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  )?
  onTestOAuth;

  /// Probes the address for the best setup method. Defaults to the live
  /// detection; tests inject a fake.
  final MailSetupDetector? onDetect;
  final Future<MailOAuthTokens> Function(
    MailOAuthProvider provider,
    String email,
  )?
  onAuthorizeOAuth;

  @override
  State<AccountSetupDialog> createState() => _AccountSetupDialogState();
}

enum _AccountSetupStep { identity, method }

class _AccountSetupDialogState extends State<AccountSetupDialog> {
  late String accountId;
  final displayName = TextEditingController();

  /// The name recipients see as the sender; empty sends the bare address.
  final senderName = TextEditingController();
  final email = TextEditingController();
  final imapHost = TextEditingController();
  final imapPort = TextEditingController(text: '993');
  final imapUsername = TextEditingController();
  final smtpHost = TextEditingController();
  final smtpPort = TextEditingController(text: '587');
  final smtpUsername = TextEditingController();
  final password = TextEditingController();
  String imapSecurity = 'tls';
  String smtpSecurity = 'starttls';
  _AccountSetupStep step = _AccountSetupStep.identity;
  MailSetupDetection? detection;
  MailSetupSuggestion? selected;
  MailOAuthTokens? oauthTokens;
  String? status;
  bool statusSuccess = false;
  bool busy = false;
  bool showAdvanced = false;
  int? testedConfiguration;

  /// Set while a sign-in waits for the browser. The browser does not report
  /// a closed window, so the user can always stop the wait from here.
  Completer<void>? browserSignIn;

  bool get waitingForBrowser => browserSignIn != null;

  void cancelBrowserSignIn() {
    final pending = browserSignIn;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  MailSetupMethod get method => selected?.method ?? MailSetupMethod.manual;

  bool get isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    loadAccount(widget.existing);
  }

  void loadAccount(MailAccountConfig? account) {
    accountId =
        account?.id ?? 'account.${DateTime.now().microsecondsSinceEpoch}';
    displayName.text = account?.displayName ?? '';
    senderName.text = account?.senderName ?? '';
    email.text = account?.email ?? '';
    imapHost.text = account?.imapHost ?? '';
    imapPort.text = '${account?.imapPort ?? 993}';
    imapSecurity = account?.imapSecurity ?? 'tls';
    imapUsername.text = account?.imapUsername ?? '';
    smtpHost.text = account?.smtpHost ?? '';
    smtpPort.text = '${account?.smtpPort ?? 587}';
    smtpSecurity = account?.smtpSecurity ?? 'starttls';
    smtpUsername.text = account?.smtpUsername ?? '';
    oauthTokens = null;
    password.clear();
    status = null;
    statusSuccess = false;
    showAdvanced = false;
    testedConfiguration = null;
    if (account == null) {
      step = _AccountSetupStep.identity;
      detection = null;
      selected = null;
      return;
    }
    // Editing never re-detects: the stored method stays the recommendation,
    // every other supported method remains one click away.
    detection = MailSetupDetection.forExistingAccount(
      emailAddress: account.email,
      method: _methodOf(account),
      storedSettings: DiscoveredMailSettings(
        imapHost: account.imapHost,
        imapPort: account.imapPort,
        imapSecurity: account.imapSecurity,
        imapUsername: account.imapUsername,
        smtpHost: account.smtpHost,
        smtpPort: account.smtpPort,
        smtpSecurity: account.smtpSecurity,
        smtpUsername: account.smtpUsername,
        source: appL10n.accountSetupStoredSource,
      ),
    );
    selected = detection!.recommended;
    step = _AccountSetupStep.method;
  }

  static MailSetupMethod _methodOf(MailAccountConfig account) {
    if (account.authentication != 'oauth2') return MailSetupMethod.manual;
    if (account.provider == 'microsoft_graph') {
      return MailSetupMethod.microsoftGraph;
    }
    return switch (MailOAuthProviderConfiguration.fromStorageName(
      account.oauthProvider,
    )) {
      MailOAuthProvider.google => MailSetupMethod.google,
      MailOAuthProvider.microsoftGraph => MailSetupMethod.microsoftGraph,
      MailOAuthProvider.microsoft365 || null => MailSetupMethod.microsoftImap,
    };
  }

  @override
  void dispose() {
    displayName.dispose();
    senderName.dispose();
    email.dispose();
    imapHost.dispose();
    imapPort.dispose();
    imapUsername.dispose();
    smtpHost.dispose();
    smtpPort.dispose();
    smtpUsername.dispose();
    password.dispose();
    cancelBrowserSignIn();
    super.dispose();
  }

  bool validateIdentity({
    required bool requirePassword,
    bool reportErrors = true,
  }) {
    final address = email.text.trim();
    final separator = address.lastIndexOf('@');
    final validAddress =
        separator > 0 &&
        separator == address.indexOf('@') &&
        separator < address.length - 1;
    if (displayName.text.trim().isNotEmpty &&
        validAddress &&
        (!requirePassword || password.text.isNotEmpty)) {
      return true;
    }
    if (reportErrors) {
      setState(() {
        status = requirePassword
            ? context.l10n.accountSetupIdentityAndPasswordRequired
            : context.l10n.accountSetupIdentityRequired;
        statusSuccess = false;
      });
    }
    return false;
  }

  MailAccountConfig? configuration({
    required bool requirePassword,
    bool reportErrors = true,
  }) {
    if (!validateIdentity(
      requirePassword: requirePassword,
      reportErrors: reportErrors,
    )) {
      return null;
    }
    final parsedImapPort = int.tryParse(imapPort.text.trim());
    final parsedSmtpPort = int.tryParse(smtpPort.text.trim());
    final requiredValues = [
      imapHost.text,
      imapUsername.text,
      smtpHost.text,
      smtpUsername.text,
    ];
    if (requiredValues.any((value) => value.trim().isEmpty) ||
        parsedImapPort == null ||
        parsedImapPort < 1 ||
        parsedImapPort > 65535 ||
        parsedSmtpPort == null ||
        parsedSmtpPort < 1 ||
        parsedSmtpPort > 65535) {
      if (reportErrors) {
        setState(() {
          status = context.l10n.accountSetupServerFieldsRequired;
          statusSuccess = false;
        });
      }
      return null;
    }
    final oauthProvider = method.oauthProvider;
    return MailAccountConfig(
      id: accountId,
      provider: method.mailProvider,
      displayName: displayName.text.trim(),
      email: email.text.trim(),
      imapHost: imapHost.text.trim(),
      imapPort: parsedImapPort,
      imapSecurity: imapSecurity,
      imapUsername: imapUsername.text.trim(),
      smtpHost: smtpHost.text.trim(),
      smtpPort: parsedSmtpPort,
      smtpSecurity: smtpSecurity,
      smtpUsername: smtpUsername.text.trim(),
      senderName: senderName.text.trim().isEmpty
          ? null
          : senderName.text.trim(),
      authentication: oauthProvider == null ? 'password' : 'oauth2',
      oauthProvider: oauthProvider?.storageName,
      aliases: widget.existing?.aliases ?? const [],
      lastSyncAt: widget.existing?.lastSyncAt,
    );
  }

  int configurationFingerprint(MailAccountConfig account) => Object.hashAll([
    account.provider,
    account.email,
    account.imapHost,
    account.imapPort,
    account.imapSecurity,
    account.imapUsername,
    account.smtpHost,
    account.smtpPort,
    account.smtpSecurity,
    account.smtpUsername,
    account.authentication,
    account.oauthProvider,
    password.text,
  ]);

  void applyOAuthProviderSettings(MailOAuthProvider provider) {
    final address = email.text.trim();
    imapUsername.text = address;
    smtpUsername.text = address;
    imapPort.text = '993';
    imapSecurity = 'tls';
    smtpPort.text = '587';
    smtpSecurity = 'starttls';
    switch (provider) {
      case MailOAuthProvider.microsoft365:
      case MailOAuthProvider.microsoftGraph:
        // Graph accounts keep the standards endpoints only as a documented
        // fallback description; synchronization runs through the Graph API.
        imapHost.text = 'outlook.office365.com';
        smtpHost.text = 'smtp.office365.com';
        break;
      case MailOAuthProvider.google:
        imapHost.text = 'imap.gmail.com';
        smtpHost.text = 'smtp.gmail.com';
        break;
    }
  }

  void applyDiscoveredSettings(DiscoveredMailSettings settings) {
    imapHost.text = settings.imapHost;
    imapPort.text = '${settings.imapPort}';
    imapSecurity = settings.imapSecurity;
    imapUsername.text = settings.imapUsername;
    smtpHost.text = settings.smtpHost;
    smtpPort.text = '${settings.smtpPort}';
    smtpSecurity = settings.smtpSecurity;
    smtpUsername.text = settings.smtpUsername;
  }

  void selectSuggestion(MailSetupSuggestion suggestion) {
    if (!suggestion.method.isSupported) return;
    setState(() {
      selected = suggestion;
      oauthTokens = null;
      testedConfiguration = null;
      status = null;
      statusSuccess = false;
      final provider = suggestion.method.oauthProvider;
      if (provider != null) {
        applyOAuthProviderSettings(provider);
      } else {
        final settings = suggestion.settings;
        if (settings != null) applyDiscoveredSettings(settings);
        final address = email.text.trim();
        if (imapUsername.text.trim().isEmpty) imapUsername.text = address;
        if (smtpUsername.text.trim().isEmpty) smtpUsername.text = address;
      }
    });
  }

  Future<void> continueToMethods() async {
    if (!validateIdentity(requirePassword: false)) return;
    final address = email.text.trim();
    setState(() {
      busy = true;
      statusSuccess = false;
      status = context.l10n.accountSetupDetectingProvider(address);
    });
    MailSetupDetection result;
    try {
      result = await (widget.onDetect ?? detectMailSetup)(address);
    } on Object catch (error) {
      result = MailSetupDetection(
        emailAddress: address,
        suggestions: const [
          MailSetupSuggestion(
            method: MailSetupMethod.manual,
            recommended: true,
          ),
        ],
        summary: appL10n.accountSetupDetectionFailed('$error'),
      );
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      status = null;
      detection = result;
      step = _AccountSetupStep.method;
    });
    selectSuggestion(result.recommended);
  }

  void backToIdentity() {
    setState(() {
      step = _AccountSetupStep.identity;
      status = null;
      statusSuccess = false;
      oauthTokens = null;
      testedConfiguration = null;
    });
  }

  void editServersManually() {
    final current = selected;
    final candidates = current?.settingsCandidates ?? const [];
    final manual = detection?.suggestions.firstWhere(
      (suggestion) => suggestion.method == MailSetupMethod.manual,
      orElse: () => MailSetupSuggestion(
        method: MailSetupMethod.manual,
        settingsCandidates: candidates,
      ),
    );
    if (manual == null) return;
    selectSuggestion(
      MailSetupSuggestion(
        method: MailSetupMethod.manual,
        settingsCandidates: candidates.isEmpty
            ? manual.settingsCandidates
            : candidates,
      ),
    );
  }

  Future<MailOAuthTokens> authorizeOAuth(
    MailOAuthProvider provider,
    Future<void> cancelled,
  ) {
    final callback = widget.onAuthorizeOAuth;
    final authorization = callback != null
        ? callback(provider, email.text.trim())
        : MailOAuthService().authorize(
            provider: provider,
            loginHint: email.text.trim(),
            cancelled: cancelled,
          );
    return Future.any([
      authorization,
      cancelled.then<MailOAuthTokens>(
        (_) => throw const OAuthSignInCancelled(),
      ),
    ]);
  }

  Future<void> connectOAuth({bool closeAfterSuccess = false}) async {
    final provider = method.oauthProvider;
    if (provider == null || !validateIdentity(requirePassword: false)) return;
    setState(() {
      busy = true;
      statusSuccess = false;
      status = context.l10n.accountSetupOpeningBrowser(provider.displayName);
      applyOAuthProviderSettings(provider);
    });
    var dialogClosed = false;
    final cancelled = Completer<void>();
    browserSignIn = cancelled;
    try {
      final MailOAuthTokens tokens;
      try {
        tokens = await authorizeOAuth(provider, cancelled.future);
      } finally {
        if (identical(browserSignIn, cancelled)) browserSignIn = null;
      }
      if (!mounted) return;
      final account = configuration(requirePassword: false);
      if (account == null) return;
      final testOAuth = widget.onTestOAuth;
      if (testOAuth == null) {
        throw StateError(context.l10n.accountSetupOAuthTestUnavailable);
      }
      setState(() {
        status = provider == MailOAuthProvider.microsoftGraph
            ? context.l10n.accountSetupSignedInCheckingMailbox
            : context.l10n.accountSetupSignedInCheckingServers;
      });
      await testOAuth(account, tokens);
      if (!mounted) return;
      oauthTokens = tokens;
      testedConfiguration = configurationFingerprint(account);
      setState(() {
        status = context.l10n.accountSetupProviderConnected(
          provider.displayName,
        );
        statusSuccess = true;
      });
      if (closeAfterSuccess) {
        dialogClosed = true;
        closeDialog(
          context,
          AccountSetupResult(account: account, oauthTokens: tokens),
        );
      }
    } on OAuthSignInCancelled {
      if (!mounted) return;
      setState(() {
        status = context.l10n.accountSetupSignInCancelled;
        statusSuccess = false;
      });
    } on OAuthMailAccessNotGranted catch (error) {
      if (!mounted) return;
      setState(() {
        status = '$error';
        statusSuccess = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        status = context.l10n.accountSetupSignInFailed('$error');
        statusSuccess = false;
      });
    } finally {
      if (mounted && !dialogClosed) setState(() => busy = false);
    }
  }

  /// Verifies the detected server candidates in order with the password.
  Future<MailAccountConfig?> testDetectedServers({
    required bool saveAfterSuccess,
  }) async {
    if (!validateIdentity(requirePassword: true)) return null;
    final candidates = selected?.settingsCandidates ?? const [];
    if (candidates.isEmpty) {
      setState(() {
        status = context.l10n.accountSetupNoServersFound;
        statusSuccess = false;
      });
      return null;
    }
    setState(() {
      busy = true;
      statusSuccess = false;
    });
    var dialogClosed = false;
    try {
      Object? lastError;
      for (final settings in candidates.take(3)) {
        setState(() {
          applyDiscoveredSettings(settings);
          status = context.l10n.accountSetupCheckingHosts(
            settings.imapHost,
            settings.smtpHost,
          );
        });
        final account = configuration(
          requirePassword: true,
          reportErrors: false,
        );
        if (account == null) continue;
        try {
          await widget.onTest(account, password.text);
          if (!mounted) return null;
          testedConfiguration = configurationFingerprint(account);
          setState(() {
            status = context.l10n.accountSetupConnectionVerified;
            statusSuccess = true;
          });
          if (saveAfterSuccess) {
            dialogClosed = true;
            closeDialog(
              context,
              AccountSetupResult(account: account, password: password.text),
            );
          }
          return account;
        } on Object catch (error) {
          lastError = error;
          final message = error.toString().toLowerCase();
          if (message.contains('authentication') ||
              message.contains('authentifizierung') ||
              message.contains('login') ||
              message.contains('anmeldung')) {
            break;
          }
        }
      }
      if (!mounted) return null;
      setState(() {
        status = context.l10n.accountSetupDetectedServersRejected('$lastError');
        statusSuccess = false;
      });
    } finally {
      if (mounted && !dialogClosed) setState(() => busy = false);
    }
    return null;
  }

  Future<void> testManualServers() async {
    final account = configuration(requirePassword: true);
    if (account == null) return;
    setState(() {
      busy = true;
      status = context.l10n.accountSetupCheckingServers;
      statusSuccess = false;
    });
    try {
      await widget.onTest(account, password.text);
      if (!mounted) return;
      testedConfiguration = configurationFingerprint(account);
      setState(() {
        status = context.l10n.accountSetupConnectionVerified;
        statusSuccess = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        status = context.l10n.accountSetupConnectionFailed('$error');
        statusSuccess = false;
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> testConnection() async {
    switch (method) {
      case MailSetupMethod.microsoftGraph:
      case MailSetupMethod.microsoftImap:
      case MailSetupMethod.google:
        await connectOAuth();
      case MailSetupMethod.imapPassword:
        await testDetectedServers(saveAfterSuccess: false);
      case MailSetupMethod.manual:
        await testManualServers();
      case MailSetupMethod.exchangeOnPremises:
        break;
    }
  }

  Future<void> save() async {
    final provider = method.oauthProvider;
    if (provider != null) {
      final account = configuration(requirePassword: false);
      if (account == null) return;
      if (oauthTokens != null &&
          testedConfiguration == configurationFingerprint(account)) {
        closeDialog(
          context,
          AccountSetupResult(account: account, oauthTokens: oauthTokens),
        );
        return;
      }
      if (widget.existing?.authentication == 'oauth2' &&
          widget.existing?.oauthProvider == provider.storageName &&
          widget.existing?.provider == account.provider) {
        closeDialog(context, AccountSetupResult(account: account));
        return;
      }
      await connectOAuth(closeAfterSuccess: true);
      return;
    }
    if (method == MailSetupMethod.imapPassword) {
      final configured = configuration(
        requirePassword: true,
        reportErrors: false,
      );
      if (configured != null &&
          testedConfiguration == configurationFingerprint(configured)) {
        closeDialog(
          context,
          AccountSetupResult(account: configured, password: password.text),
        );
        return;
      }
      await testDetectedServers(saveAfterSuccess: true);
      return;
    }
    final account = configuration(
      requirePassword:
          widget.existing == null ||
          widget.existing?.authentication == 'oauth2',
    );
    if (account == null) return;
    closeDialog(
      context,
      AccountSetupResult(account: account, password: password.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final identityStep = step == _AccountSetupStep.identity;
    return AlertDialog(
      title: Text(
        isEditing
            ? context.l10n.accountSetupEditTitle
            : context.l10n.accountSetupAddTitle,
      ),
      content: SizedBox(
        width: 650,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: identityStep ? buildIdentityStep() : buildMethodStep(),
              ),
            ),
            // Progress and status stay visible regardless of scroll position;
            // a hidden result reads as "nothing happened".
            if (busy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(),
            ],
            if (status != null) ...[
              const SizedBox(height: 10),
              Text(
                status!,
                key: const Key('account-status'),
                style: TextStyle(
                  fontSize: 12,
                  color: statusSuccess ? Colors.green.shade700 : null,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: identityStep
          ? [
              TextButton(
                onPressed: busy ? null : () => closeDialog(context),
                child: Text(context.l10n.accountSetupCancel),
              ),
              FilledButton(
                key: const Key('account-continue'),
                onPressed: busy ? null : continueToMethods,
                child: Text(context.l10n.accountSetupContinue),
              ),
            ]
          : [
              TextButton(
                key: const Key('account-cancel'),
                onPressed: waitingForBrowser
                    ? () {
                        cancelBrowserSignIn();
                        closeDialog(context);
                      }
                    : busy
                    ? null
                    : () => closeDialog(context),
                child: Text(context.l10n.accountSetupCancel),
              ),
              if (!isEditing)
                TextButton(
                  key: const Key('account-back'),
                  onPressed: waitingForBrowser
                      ? () {
                          cancelBrowserSignIn();
                          backToIdentity();
                        }
                      : busy
                      ? null
                      : backToIdentity,
                  child: Text(context.l10n.accountSetupBack),
                ),
              if (!method.usesOAuth || isEditing)
                OutlinedButton(
                  key: const Key('account-test'),
                  onPressed: busy ? null : testConnection,
                  child: Text(
                    method.usesOAuth
                        ? context.l10n.accountSetupSignInAndTest
                        : context.l10n.accountSetupTestConnection,
                  ),
                ),
              if (!method.usesOAuth || isEditing)
                FilledButton(
                  key: const Key('account-save'),
                  onPressed: busy ? null : save,
                  child: Text(
                    isEditing
                        ? context.l10n.accountSetupSave
                        : context.l10n.accountSetupAddAccount,
                  ),
                ),
            ],
    );
  }

  Widget buildIdentityStep() {
    return Column(
      key: const Key('account-identity-step'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.accountSetupIdentityIntro,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 14),
        _AccountField(
          key: const Key('account-sender-name'),
          label: context.l10n.accountSetupSenderName,
          controller: senderName,
        ),
        _AccountField(
          key: const Key('account-display-name'),
          label: context.l10n.accountSetupAccountName,
          controller: displayName,
        ),
        _AccountField(
          key: const Key('account-email'),
          label: context.l10n.accountSetupEmailAddress,
          controller: email,
          onChanged: (value) {
            imapUsername.text = value;
            smtpUsername.text = value;
          },
        ),
      ],
    );
  }

  Widget buildMethodStep() {
    final detected = detection;
    final suggestions = detected?.suggestions ?? const <MailSetupSuggestion>[];
    return Column(
      key: const Key('account-method-step'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          email.text.trim(),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (isEditing) ...[
          const SizedBox(height: 10),
          _AccountField(
            key: const Key('account-sender-name'),
            label: context.l10n.accountSetupSenderName,
            controller: senderName,
          ),
        ],
        if (detected != null) ...[
          const SizedBox(height: 2),
          Text(
            detected.summary,
            key: const Key('account-detection-summary'),
            style: const TextStyle(fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        for (final suggestion in suggestions)
          if (suggestion.method.isSupported)
            _MethodChoice(
              key: Key('account-method-${suggestion.method.name}'),
              suggestion: suggestion,
              selected: selected?.method == suggestion.method,
              enabled: !busy,
              onSelected: () => selectSuggestion(suggestion),
            )
          else
            _MethodNotice(
              key: Key('account-method-${suggestion.method.name}'),
              suggestion: suggestion,
            ),
        const SizedBox(height: 10),
        ...buildMethodDetails(),
        const SizedBox(height: 6),
        ExpansionTile(
          key: const Key('account-advanced'),
          title: Text(
            context.l10n.accountSetupAdvanced,
            style: const TextStyle(fontSize: 13),
          ),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          initiallyExpanded: showAdvanced,
          onExpansionChanged: (expanded) =>
              setState(() => showAdvanced = expanded),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                method.technicalSummary,
                key: const Key('account-technical-summary'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            if (method == MailSetupMethod.imapPassword)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('account-edit-servers'),
                  onPressed: busy ? null : editServersManually,
                  child: Text(context.l10n.accountSetupEditServersManually),
                ),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> buildMethodDetails() {
    final provider = method.oauthProvider;
    if (provider != null) {
      final label = provider.usesMicrosoftIdentity
          ? context.l10n.accountSetupSignInWithMicrosoft
          : context.l10n.accountSetupSignInWithGoogle;
      return [
        if (waitingForBrowser)
          OutlinedButton.icon(
            key: const Key('account-oauth-cancel'),
            onPressed: cancelBrowserSignIn,
            icon: const Icon(Icons.close, size: 18),
            label: Text(context.l10n.accountSetupCancelSignIn),
          )
        else
          FilledButton.icon(
            key: const Key('account-oauth-login'),
            // Adding a new account: sign in, verify, and finish in one step.
            // Editing: only refresh the sign-in; Speichern closes the dialog.
            onPressed: busy
                ? null
                : () => connectOAuth(closeAfterSuccess: !isEditing),
            icon: const Icon(Icons.open_in_browser, size: 18),
            label: Text(
              widget.existing?.authentication == 'oauth2'
                  ? context.l10n.accountSetupSignInAgain
                  : label,
            ),
          ),
        const SizedBox(height: 6),
        Text(
          isEditing
              ? context.l10n.accountSetupOAuthEditHint
              : context.l10n.accountSetupOAuthAddHint,
          style: const TextStyle(fontSize: 12),
        ),
      ];
    }
    if (method == MailSetupMethod.imapPassword) {
      final settings = selected?.settings;
      final appPasswordPage = detection?.appPasswordPage;
      return [
        if (appPasswordPage != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: appPasswordPage.toString(),
              child: OutlinedButton.icon(
                key: const Key('account-app-password-page'),
                onPressed: () => launchUrl(
                  appPasswordPage,
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(context.l10n.accountSetupCreateGoogleAppPassword),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        _AccountField(
          key: const Key('account-password'),
          label: context.l10n.accountSetupMailboxPassword,
          controller: password,
          obscureText: true,
        ),
        if (settings != null)
          Text(
            context.l10n.accountSetupDetectedServers(
              settings.imapHost,
              settings.smtpHost,
              settings.source,
            ),
            key: const Key('account-detected-servers'),
            style: const TextStyle(fontSize: 12),
          ),
      ];
    }
    return [
      _AccountField(
        key: const Key('account-password'),
        label: context.l10n.accountSetupPasswordOrAppPassword,
        controller: password,
        obscureText: true,
      ),
      if (isEditing)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            context.l10n.accountSetupKeepPasswordHint,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      Column(
        key: const Key('account-manual-settings'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.accountSetupIncomingImap,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          _ServerRow(
            hostKey: const Key('account-imap-host'),
            host: imapHost,
            port: imapPort,
            security: imapSecurity,
            onSecurityChanged: (value) => setState(() {
              imapSecurity = value;
              imapPort.text = value == 'tls' ? '993' : '143';
              testedConfiguration = null;
            }),
          ),
          _AccountField(
            label: context.l10n.accountSetupImapUsername,
            controller: imapUsername,
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.accountSetupOutgoingSmtp,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          _ServerRow(
            hostKey: const Key('account-smtp-host'),
            host: smtpHost,
            port: smtpPort,
            security: smtpSecurity,
            onSecurityChanged: (value) => setState(() {
              smtpSecurity = value;
              smtpPort.text = value == 'tls' ? '465' : '587';
              testedConfiguration = null;
            }),
          ),
          _AccountField(
            label: context.l10n.accountSetupSmtpUsername,
            controller: smtpUsername,
          ),
        ],
      ),
    ];
  }
}

class _MethodChoice extends StatelessWidget {
  const _MethodChoice({
    super.key,
    required this.suggestion,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final MailSetupSuggestion suggestion;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: enabled ? onSelected : null,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(4),
            color: selected
                ? scheme.primaryContainer.withValues(alpha: 0.35)
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IgnorePointer(
                child: Radio<bool>(
                  value: true,
                  // ignore: deprecated_member_use
                  groupValue: selected,
                  // ignore: deprecated_member_use
                  onChanged: (_) {},
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          suggestion.method.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (suggestion.recommended)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              context.l10n.accountSetupRecommended,
                              style: TextStyle(
                                fontSize: 11,
                                color: scheme.onPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      suggestion.method.description,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MethodNotice extends StatelessWidget {
  const _MethodNotice({super.key, required this.suggestion});

  final MailSetupSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  suggestion.method.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  suggestion.method.description,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountField extends StatelessWidget {
  const _AccountField({
    super.key,
    required this.label,
    required this.controller,
    this.obscureText = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final bool obscureText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

class _ServerRow extends StatelessWidget {
  const _ServerRow({
    required this.hostKey,
    required this.host,
    required this.port,
    required this.security,
    required this.onSecurityChanged,
  });

  final Key hostKey;
  final TextEditingController host;
  final TextEditingController port;
  final String security;
  final ValueChanged<String> onSecurityChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _AccountField(
            key: hostKey,
            label: context.l10n.accountSetupServer,
            controller: host,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 90,
          child: _AccountField(
            label: context.l10n.accountSetupPort,
            controller: port,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 180,
          child: DropdownButtonFormField<String>(
            initialValue: security,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: context.l10n.accountSetupSecurity,
              border: const OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'tls', child: Text('TLS')),
              DropdownMenuItem(value: 'starttls', child: Text('STARTTLS')),
            ],
            onChanged: (value) {
              if (value != null) onSecurityChanged(value);
            },
          ),
        ),
      ],
    );
  }
}

class AppTitleBar extends StatelessWidget {
  const AppTitleBar({
    super.key,
    this.moduleLabel,
    this.spaceSwitcher,
    required this.onSearch,
    this.onSearchSubmitted,
    this.searchController,
    this.onAdvancedSearch,
    required this.searching,
    this.searchScope = SearchScope.allMailboxes,
    this.onSearchScope,
    required this.onSynchronize,
    this.synchronizing = false,
    required this.onNotifications,
    required this.onSettings,
    required this.onAppMenu,
    required this.onProfile,
  });

  /// Name of the active module shown next to the application name; defaults
  /// to the mail module.
  final String? moduleLabel;

  /// Switcher for the active space, shown after the module name.
  final Widget? spaceSwitcher;
  final ValueChanged<String> onSearch;

  /// Searches at once when Enter is pressed in the search field.
  final ValueChanged<String>? onSearchSubmitted;
  final TextEditingController? searchController;

  /// Opens the advanced search; without it the button is hidden.
  final VoidCallback? onAdvancedSearch;
  final bool searching;

  /// Where searches look; the choice is offered when [onSearchScope] is set.
  final SearchScope searchScope;
  final ValueChanged<SearchScope>? onSearchScope;
  final VoidCallback onSynchronize;

  /// Spins the sync icon so a running sync is visible where it is started.
  final bool synchronizing;
  final VoidCallback onNotifications;
  final VoidCallback onSettings;
  final VoidCallback onAppMenu;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      key: const Key('classic-title-bar'),
      height: 43,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          Tooltip(
            message: l10n.mailTitleAppModules,
            child: InkWell(
              key: const Key('app-menu'),
              onTap: onAppMenu,
              child: Container(
                width: 28,
                height: 28,
                padding: const EdgeInsets.all(3),
                child: Image.asset(
                  maicentaSymbolAsset,
                  key: const Key('title-brand-symbol'),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  semanticLabel: l10n.mailTitleLogo,
                ),
              ),
            ),
          ),
          Tooltip(
            message: synchronizing
                ? l10n.workspaceSyncRunning
                : withShortcut(
                    context,
                    l10n.mailSyncAllFolders,
                    WorkspaceShortcut.synchronize,
                  ),
            child: IconButton(
              key: const Key('title-sync'),
              onPressed: onSynchronize,
              visualDensity: VisualDensity.compact,
              icon: SyncIcon(
                spinning: synchronizing,
                size: 18,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'MAICENTA',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '  –  ${moduleLabel ?? l10n.mailModule}',
            style: TextStyle(
              color: MaicentaPalette.of(context).mutedText,
              fontSize: 12,
            ),
          ),
          if (spaceSwitcher != null) ...[
            const SizedBox(width: 12),
            spaceSwitcher!,
          ],
          const SizedBox(width: 18),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    children: [
                      if (onSearchScope case final onScope?)
                        SearchScopeButton(
                          scope: searchScope,
                          onSelected: onScope,
                          // Narrow windows keep the room for the search words.
                          compact: constraints.maxWidth < 440,
                        ),
                      Expanded(
                        // Draws its own frame, as tall as the scope button
                        // beside it: an input border only wraps the text and
                        // ended a few pixels above the button's.
                        child: Focus(
                          canRequestFocus: false,
                          skipTraversal: true,
                          child: Builder(
                            builder: (context) {
                              final palette = MaicentaPalette.of(context);
                              final focused = Focus.of(context).hasFocus;
                              return AnimatedContainer(
                                key: const Key('global-search-frame'),
                                duration: Motion.of(context, Motion.fast),
                                height: 31,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: palette.input,
                                  border: Border.all(
                                    color: focused
                                        ? MaicentaApp.primaryBlue
                                        : palette.border,
                                  ),
                                ),
                                child: TextField(
                                  key: const Key('global-search'),
                                  controller: searchController,
                                  onChanged: onSearch,
                                  onSubmitted: onSearchSubmitted,
                                  textAlignVertical: TextAlignVertical.center,
                                  style: const TextStyle(fontSize: 12),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                    hintText: l10n.mailSearchHint,
                                    prefixIcon: const Icon(
                                      Icons.search,
                                      size: 17,
                                    ),
                                    prefixIconConstraints: const BoxConstraints(
                                      minWidth: 34,
                                    ),
                                    suffixIcon: searching
                                        ? const Padding(
                                            padding: EdgeInsets.all(8),
                                            child: SizedBox.square(
                                              dimension: 13,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      if (onAdvancedSearch case final open?)
                        Tooltip(
                          message: l10n.advancedSearchOpen,
                          child: IconButton(
                            key: const Key('advanced-search'),
                            onPressed: open,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.tune,
                              size: 18,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _TitleIcon(
            icon: Icons.notifications_none,
            label: l10n.mailNotifications,
            onPressed: onNotifications,
          ),
          _TitleIcon(
            icon: Icons.settings_outlined,
            label: l10n.mailSettings,
            onPressed: onSettings,
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: l10n.mailLocalProfile,
            child: InkWell(
              key: const Key('profile-menu'),
              onTap: onProfile,
              borderRadius: BorderRadius.circular(2),
              child: CircleAvatar(
                radius: 13,
                backgroundColor: MaicentaPalette.of(context).selected,
                child: const Text(
                  'MT',
                  style: TextStyle(
                    color: MaicentaApp.primaryBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TitleIcon extends StatelessWidget {
  const _TitleIcon({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: IconButton(
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        icon: Icon(
          icon,
          color: Theme.of(context).colorScheme.onSurface,
          size: 18,
        ),
      ),
    );
  }
}

class Ribbon extends StatefulWidget {
  const Ribbon({
    super.key,
    required this.module,
    required this.commands,
    required this.offlineMode,
    this.synchronizing = false,
    required this.selectedIsDraft,
  });

  final WorkspaceModule module;
  final RibbonCommands commands;
  final bool offlineMode;

  /// Spins the sync buttons while a sync is running.
  final bool synchronizing;
  final bool selectedIsDraft;

  @override
  State<Ribbon> createState() => _RibbonState();
}

class _RibbonState extends State<Ribbon> {
  String selectedTab = 'Start';

  /// Tab ids; they name the widget keys and stay the same in every language.
  static const tabs = [
    'Datei',
    'Start',
    'Senden/Empfangen',
    'Ordner',
    'Ansicht',
  ];

  String tabLabel(AppLocalizations l10n, String tab) => switch (tab) {
    'Datei' => l10n.ribbonTabFile,
    'Start' => l10n.ribbonTabHome,
    'Senden/Empfangen' => l10n.ribbonTabSendReceive,
    'Ordner' => l10n.ribbonTabFolder,
    'Ansicht' => l10n.ribbonTabView,
    _ => tab,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final newLabel = switch (widget.module) {
      WorkspaceModule.mail => l10n.ribbonNewMail,
      WorkspaceModule.calendar => l10n.ribbonNewEvent,
      WorkspaceModule.tasks => l10n.ribbonNewTask,
      WorkspaceModule.contacts => l10n.ribbonNewContact,
    };

    return Container(
      key: const Key('classic-ribbon'),
      height: 106,
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Column(
        children: [
          Container(
            height: 31,
            padding: const EdgeInsets.only(left: 6),
            decoration: BoxDecoration(
              color: MaicentaPalette.of(context).window,
              border: Border(
                bottom: BorderSide(color: MaicentaPalette.of(context).border),
              ),
            ),
            child: Row(
              children: [
                for (final tab in tabs)
                  InkWell(
                    key: Key('ribbon-tab-$tab'),
                    onTap: () => setState(() => selectedTab = tab),
                    child: AnimatedContainer(
                      duration: Motion.of(context, Motion.fast),
                      curve: Curves.easeOut,
                      height: 31,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: selectedTab == tab
                                ? MaicentaApp.primaryBlue
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Text(
                        tabLabel(l10n, tab),
                        style: TextStyle(
                          fontSize: 12,
                          color: tab == 'Datei'
                              ? MaicentaApp.primaryBlue
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: selectedTab == tab
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(7, 3, 7, 2),
              child: ribbonActions(l10n, newLabel),
            ),
          ),
        ],
      ),
    );
  }

  Widget ribbonActions(AppLocalizations l10n, String newLabel) {
    if (widget.module != WorkspaceModule.mail && selectedTab != 'Datei') {
      return Row(
        children: [
          _RibbonGroup(
            label: l10n.ribbonGroupNew,
            children: [_newItemButton(newLabel)],
          ),
          _RibbonGroup(
            label: l10n.ribbonGroupActions,
            children: [
              RibbonAction(
                icon: Icons.refresh,
                id: 'Aktualisieren',
                label: l10n.ribbonRefresh,
                onTap: widget.commands.synchronize,
              ),
              RibbonAction(
                icon: Icons.settings_outlined,
                id: 'Optionen',
                label: l10n.ribbonOptions,
                onTap: widget.commands.options,
              ),
            ],
          ),
        ],
      );
    }
    if (selectedTab == 'Senden/Empfangen') {
      return Row(
        children: [
          _RibbonGroup(
            label: l10n.ribbonGroupSendReceive,
            children: [
              RibbonAction(
                icon: Icons.sync,
                id: 'Alle Ordner',
                spinning: widget.synchronizing,
                label: l10n.ribbonAllFolders,
                tooltip: widget.synchronizing
                    ? l10n.workspaceSyncRunning
                    : withShortcut(
                        context,
                        l10n.ribbonAllFolders,
                        WorkspaceShortcut.synchronize,
                      ),
                onTap: widget.commands.synchronize,
              ),
              RibbonAction(
                icon: Icons.refresh,
                id: 'Ordner aktualisieren',
                spinning: widget.synchronizing,
                label: l10n.ribbonUpdateFolder,
                onTap: widget.commands.synchronize,
              ),
            ],
          ),
          _RibbonGroup(
            label: l10n.ribbonGroupConnection,
            children: [
              RibbonAction(
                icon: widget.offlineMode
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                id: widget.offlineMode ? 'Online arbeiten' : 'Offline arbeiten',
                label: widget.offlineMode
                    ? l10n.ribbonWorkOnline
                    : l10n.ribbonWorkOffline,
                onTap: widget.commands.toggleOffline,
              ),
              RibbonAction(
                icon: Icons.download_outlined,
                id: 'Fortschritt anzeigen',
                label: l10n.ribbonShowProgress,
                onTap: widget.commands.showProgress,
              ),
            ],
          ),
        ],
      );
    }
    if (selectedTab == 'Ordner') {
      return Row(
        children: [
          _RibbonGroup(
            label: l10n.ribbonGroupNew,
            children: [
              RibbonAction(
                icon: Icons.create_new_folder_outlined,
                id: 'Neuer Ordner',
                label: l10n.ribbonNewFolder,
                onTap: widget.commands.newFolder,
              ),
            ],
          ),
          _RibbonGroup(
            label: l10n.ribbonGroupFolderActions,
            children: [
              RibbonAction(
                icon: Icons.drive_file_rename_outline,
                id: 'Umbenennen',
                label: l10n.ribbonRename,
                onTap: widget.commands.renameFolder,
              ),
              RibbonAction(
                icon: Icons.delete_outline,
                id: 'Ordner löschen',
                label: l10n.ribbonDeleteFolder,
                onTap: widget.commands.deleteFolder,
              ),
              RibbonAction(
                icon: Icons.mark_email_read_outlined,
                id: 'Alle als gelesen',
                label: l10n.ribbonMarkAllRead,
                onTap: widget.commands.markAllRead,
              ),
            ],
          ),
        ],
      );
    }
    if (selectedTab == 'Ansicht') {
      return Row(
        children: [
          _RibbonGroup(
            label: l10n.ribbonGroupLayout,
            children: [
              RibbonAction(
                icon: Icons.view_column_outlined,
                id: 'Ordnerbereich',
                label: l10n.ribbonFolderPane,
                onTap: widget.commands.toggleFolderPane,
              ),
              RibbonAction(
                icon: Icons.chrome_reader_mode_outlined,
                id: 'Lesebereich',
                label: l10n.ribbonReadingPane,
                onTap: widget.commands.toggleReadingPane,
              ),
            ],
          ),
          _RibbonGroup(
            label: l10n.ribbonGroupCurrentView,
            children: [
              RibbonAction(
                icon: Icons.sort,
                id: 'Sortieren',
                label: l10n.ribbonSort,
                onTap: widget.commands.cycleSort,
              ),
              RibbonAction(
                icon: Icons.zoom_in,
                id: 'Zoom',
                label: l10n.ribbonZoom,
                onTap: widget.commands.cycleZoom,
              ),
            ],
          ),
          if (widget.commands.toggleDarkMode case final toggleDarkMode?)
            _RibbonGroup(
              label: l10n.ribbonGroupAppearance,
              children: [
                RibbonAction(
                  icon: widget.commands.darkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  id: 'Dunkler Modus',
                  label: widget.commands.darkMode
                      ? l10n.ribbonLightMode
                      : l10n.ribbonDarkMode,
                  onTap: toggleDarkMode,
                ),
              ],
            ),
        ],
      );
    }
    if (selectedTab == 'Datei') {
      return Row(
        children: [
          _RibbonGroup(
            label: l10n.ribbonGroupProfile,
            children: [
              RibbonAction(
                icon: Icons.manage_accounts_outlined,
                id: 'Kontoeinstellungen',
                label: l10n.accountSettings,
                onTap: widget.commands.accountSettings,
              ),
              RibbonAction(
                icon: Icons.archive_outlined,
                id: 'Import/Export',
                label: l10n.ribbonImportExport,
                onTap: widget.commands.importExport,
              ),
            ],
          ),
          _RibbonGroup(
            label: l10n.ribbonGroupApplication,
            children: [
              RibbonAction(
                icon: Icons.settings_outlined,
                id: 'Optionen',
                label: l10n.ribbonOptions,
                onTap: widget.commands.options,
              ),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        _RibbonGroup(
          label: l10n.ribbonGroupNew,
          children: [_newItemButton(newLabel)],
        ),
        _RibbonGroup(
          label: widget.selectedIsDraft
              ? l10n.ribbonGroupDraft
              : l10n.ribbonGroupRespond,
          children: [
            if (widget.selectedIsDraft)
              RibbonAction(
                icon: Icons.edit_outlined,
                id: 'Entwurf bearbeiten',
                label: l10n.messageEditDraft,
                onTap: widget.commands.editDraft,
              )
            else ...[
              RibbonAction(
                icon: Icons.reply,
                id: 'Antworten',
                label: l10n.messageReply,
                tooltip: withShortcut(
                  context,
                  l10n.messageReply,
                  WorkspaceShortcut.reply,
                ),
                onTap: widget.commands.reply,
              ),
              RibbonAction(
                icon: Icons.reply_all,
                id: 'Allen antworten',
                label: l10n.messageReplyAll,
                tooltip: withShortcut(
                  context,
                  l10n.messageReplyAll,
                  WorkspaceShortcut.replyAll,
                ),
                onTap: widget.commands.replyAll,
              ),
              RibbonAction(
                icon: Icons.forward,
                id: 'Weiterleiten',
                label: l10n.messageForward,
                tooltip: withShortcut(
                  context,
                  l10n.messageForward,
                  WorkspaceShortcut.forward,
                ),
                onTap: widget.commands.forward,
              ),
            ],
          ],
        ),
        _RibbonGroup(
          label: l10n.ribbonGroupDelete,
          children: [
            if (!widget.selectedIsDraft)
              RibbonAction(
                icon: Icons.archive_outlined,
                id: 'Archivieren',
                label: l10n.messageArchive,
                onTap: widget.commands.archive,
              ),
            RibbonAction(
              icon: Icons.delete_outline,
              id: 'Löschen',
              label: l10n.messageDelete,
              tooltip: withShortcut(
                context,
                l10n.messageDelete,
                WorkspaceShortcut.delete,
              ),
              onTap: widget.commands.delete,
            ),
          ],
        ),
        if (widget.commands.mailRules case final mailRules?)
          _RibbonGroup(
            label: l10n.ribbonGroupMove,
            children: [
              RibbonAction(
                icon: Icons.rule,
                id: 'Regeln',
                label: l10n.ribbonRules,
                onTap: mailRules,
              ),
            ],
          ),
        if (!widget.selectedIsDraft)
          _RibbonGroup(
            label: l10n.ribbonGroupTags,
            children: [
              RibbonAction(
                icon: Icons.flag_outlined,
                id: 'Nachverfolgen',
                label: l10n.ribbonFollowUp,
                tooltip: withShortcut(
                  context,
                  l10n.ribbonFollowUp,
                  WorkspaceShortcut.toggleFlag,
                ),
                onTap: widget.commands.toggleFlag,
              ),
            ],
          ),
        _RibbonGroup(
          label: l10n.ribbonTabSendReceive,
          children: [
            RibbonAction(
              icon: Icons.sync,
              id: 'Synchronisieren',
              spinning: widget.synchronizing,
              label: l10n.ribbonSynchronize,
              tooltip: widget.synchronizing
                  ? l10n.workspaceSyncRunning
                  : withShortcut(
                      context,
                      l10n.ribbonSynchronize,
                      WorkspaceShortcut.synchronize,
                    ),
              onTap: widget.commands.synchronize,
            ),
          ],
        ),
      ],
    );
  }

  Widget _newItemButton(String label) {
    return RibbonAction(
      key: const Key('new-item-button'),
      icon: switch (widget.module) {
        WorkspaceModule.mail => Icons.mail_outline,
        WorkspaceModule.calendar => Icons.event_outlined,
        WorkspaceModule.tasks => Icons.add_task_outlined,
        WorkspaceModule.contacts => Icons.person_add_outlined,
      },
      label: label,
      tooltip: withShortcut(context, label, WorkspaceShortcut.newItem),
      onTap: widget.commands.newItem,
    );
  }
}

class _RibbonGroup extends StatelessWidget {
  const _RibbonGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 69,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Column(
        children: [
          Expanded(child: Row(children: children)),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              color: MaicentaPalette.of(context).mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon that turns continuously while [spinning], used for sync buttons.
class SyncIcon extends StatefulWidget {
  const SyncIcon({
    super.key,
    this.icon = Icons.sync,
    required this.spinning,
    required this.size,
    this.color,
  });

  final IconData icon;
  final bool spinning;
  final double size;
  final Color? color;

  @override
  State<SyncIcon> createState() => _SyncIconState();
}

class _SyncIconState extends State<SyncIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.spinning) controller.repeat();
  }

  @override
  void didUpdateWidget(SyncIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning && !controller.isAnimating) {
      controller.repeat();
    } else if (!widget.spinning && controller.isAnimating) {
      controller.stop();
      controller.value = 0;
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(widget.icon, size: widget.size, color: widget.color);
    if (!widget.spinning) return icon;
    return RotationTransition(
      key: const Key('sync-icon-spinning'),
      turns: controller.drive(Tween<double>(begin: 0, end: -1)),
      child: icon,
    );
  }
}

class RibbonAction extends StatefulWidget {
  const RibbonAction({
    super.key,
    required this.icon,
    required this.label,
    this.id,
    this.onTap,
    this.spinning = false,
    this.tooltip,
  });

  final IconData icon;
  final String label;

  /// Rotates the icon, e.g. for a sync button while a sync is running.
  final bool spinning;

  /// Names the widget key independently of the shown language; defaults to
  /// [label].
  final String? id;
  final VoidCallback? onTap;

  /// Shown on hover, e.g. the label with its keyboard shortcut.
  final String? tooltip;

  @override
  State<RibbonAction> createState() => _RibbonActionState();
}

class _RibbonActionState extends State<RibbonAction> {
  bool hovered = false;
  bool pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final active = enabled && hovered;
    final color = Theme.of(context).colorScheme.onSurface;
    final duration = Motion.of(context, Motion.fast);
    final button = Opacity(
      opacity: enabled ? 1 : 0.45,
      child: InkWell(
        key: widget.key == null
            ? Key('ribbon-action-${widget.id ?? widget.label}')
            : null,
        onTap: widget.onTap,
        onHover: (value) => setState(() => hovered = value),
        onHighlightChanged: (value) => setState(() => pressed = value),
        hoverColor: Colors.transparent,
        borderRadius: BorderRadius.circular(5),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minWidth: 58, maxWidth: 105),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: active
                ? MaicentaPalette.of(context).subtle
                : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // The icon lifts a little on hover and dips while pressed.
              AnimatedSlide(
                offset: active && !pressed
                    ? const Offset(0, -0.08)
                    : Offset.zero,
                duration: duration,
                curve: Curves.easeOut,
                child: AnimatedScale(
                  scale: pressed
                      ? 0.92
                      : active
                      ? 1.08
                      : 1,
                  duration: duration,
                  curve: Curves.easeOutBack,
                  child: widget.spinning
                      ? SyncIcon(
                          icon: widget.icon,
                          spinning: true,
                          size: 21,
                          color: color,
                        )
                      : Icon(
                          widget.icon,
                          size: 21,
                          color: active
                              ? Theme.of(context).colorScheme.primary
                              : color,
                        ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
    final tooltip = widget.tooltip;
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

class ModuleRail extends StatelessWidget {
  const ModuleRail({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onMoreApps,
  });

  final WorkspaceModule selected;
  final ValueChanged<WorkspaceModule> onSelected;
  final VoidCallback onMoreApps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      key: const Key('classic-module-bar'),
      height: 41,
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          top: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      // The buttons narrow down with a narrow folder pane.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = math.min(43.0, (constraints.maxWidth - 3) / 5);
          return Row(
            children: [
              ModuleButton(
                icon: Icons.mail_outline,
                id: 'E-Mail',
                label: l10n.mailModule,
                selected: selected == WorkspaceModule.mail,
                onTap: () => onSelected(WorkspaceModule.mail),
                width: buttonWidth,
              ),
              ModuleButton(
                icon: Icons.calendar_month_outlined,
                id: 'Kalender',
                label: l10n.mailModuleCalendar,
                selected: selected == WorkspaceModule.calendar,
                onTap: () => onSelected(WorkspaceModule.calendar),
                width: buttonWidth,
              ),
              ModuleButton(
                icon: Icons.check_box_outlined,
                id: 'Aufgaben',
                label: l10n.mailModuleTasks,
                selected: selected == WorkspaceModule.tasks,
                onTap: () => onSelected(WorkspaceModule.tasks),
                width: buttonWidth,
              ),
              ModuleButton(
                icon: Icons.people_outline,
                id: 'Kontakte',
                label: l10n.mailModuleContacts,
                selected: selected == WorkspaceModule.contacts,
                onTap: () => onSelected(WorkspaceModule.contacts),
                width: buttonWidth,
              ),
              const Spacer(),
              ModuleButton(
                icon: Icons.apps_outlined,
                id: 'Weitere Apps',
                label: l10n.mailModuleMoreApps,
                onTap: onMoreApps,
                width: buttonWidth,
              ),
              const SizedBox(width: 3),
            ],
          );
        },
      ),
    );
  }
}

class ModuleButton extends StatelessWidget {
  const ModuleButton({
    super.key,
    required this.icon,
    required this.label,
    this.id,
    this.selected = false,
    this.onTap,
    this.width = 43,
  });

  final IconData icon;
  final String label;

  /// Narrower in a narrow folder pane.
  final double width;

  /// Names the widget key independently of the shown language; defaults to
  /// [label].
  final String? id;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        key: Key('module-${id ?? label}'),
        onTap: onTap,
        // Only the colors animate; the width follows the pane at once.
        child: SizedBox(
          width: width,
          height: 41,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: selected
                  ? MaicentaPalette.of(context).window
                  : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: selected
                      ? MaicentaApp.primaryBlue
                      : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Icon(
              icon,
              size: 19,
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : MaicentaPalette.of(context).mutedText,
            ),
          ),
        ),
      ),
    );
  }
}

class ClassicModuleWorkspace extends StatelessWidget {
  const ClassicModuleWorkspace({
    super.key,
    required this.module,
    required this.onModuleSelected,
    required this.onMoreApps,
    required this.child,
    this.sidebar,
  });

  final WorkspaceModule module;
  final ValueChanged<WorkspaceModule> onModuleSelected;
  final VoidCallback onMoreApps;
  final Widget child;

  /// Replaces the default single entry in the navigation pane.
  final Widget? sidebar;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (title, icon, itemLabel) = switch (module) {
      WorkspaceModule.mail => (
        l10n.mailModule,
        Icons.mail_outline,
        l10n.mailboxInbox,
      ),
      WorkspaceModule.calendar => (
        l10n.mailModuleCalendar,
        Icons.calendar_month_outlined,
        l10n.mailMyCalendar,
      ),
      WorkspaceModule.tasks => (
        l10n.mailModuleTasks,
        Icons.check_box_outlined,
        l10n.mailMyTasks,
      ),
      WorkspaceModule.contacts => (
        l10n.mailModuleContacts,
        Icons.people_outline,
        l10n.mailMyContacts,
      ),
    };
    return Row(
      children: [
        Container(
          width: 244,
          color: MaicentaPalette.of(context).pane,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 45,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: MaicentaPalette.of(context).border,
                    ),
                  ),
                ),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (sidebar case final sidebar?)
                Expanded(child: SingleChildScrollView(child: sidebar))
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 14, 10, 5),
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: MaicentaPalette.of(context).mutedText,
                    ),
                  ),
                ),
                Container(
                  height: 29,
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  color: MaicentaPalette.of(context).selected,
                  child: Row(
                    children: [
                      Icon(icon, size: 16, color: MaicentaApp.primaryBlue),
                      const SizedBox(width: 8),
                      Text(
                        itemLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
              ],
              ModuleRail(
                selected: module,
                onSelected: onModuleSelected,
                onMoreApps: onMoreApps,
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: child),
      ],
    );
  }
}

class MailWorkspace extends StatelessWidget {
  const MailWorkspace({
    super.key,
    required this.messages,
    required this.folders,
    required this.accounts,
    required this.favoriteFolderIds,
    required this.collapsedFolderIds,
    required this.onToggleFolderCollapsed,
    required this.folderOrderIds,
    required this.accountOrderIds,
    required this.onAccountMoved,
    required this.onFolderOrderChanged,
    required this.selectedMessage,
    required this.selectedFolder,
    required this.onMessageSelected,
    required this.onMessageContextSelected,
    required this.onMessageOpened,
    required this.onMessageContextAction,
    required this.onFolderSelected,
    required this.onMessageDropped,
    required this.onFavoriteFolderOrderChanged,
    required this.totalMessageCount,
    this.firstSyncRunning = false,
    this.listNotice,
    this.flaggedMessageCount = 0,
    this.showLocalArea = true,
    this.showMessageOrigin = false,
    this.messageListView,
    required this.hasMoreMessages,
    required this.loadingMoreMessages,
    required this.onLoadMoreMessages,
    required this.onReply,
    required this.onForward,
    required this.onEditDraft,
    required this.onSaveAttachment,
    this.onOpenAttachment,
    required this.onReloadContent,
    this.contentLoads,
    this.loadConversation,
    this.conversationKey,
    this.onOpenConversationMessage,
    this.linkActions,
    required this.onAccountSettings,
    required this.onNewFolder,
    this.onFolderContextAction,
    this.paneWidths = PaneLimits.defaults,
    this.onPaneWidthsChanged,
    this.onPaneResizeEnd,
    this.onPaneWidthsReset,
    required this.filter,
    required this.onFilterChanged,
    this.sort = MailSort.received,
    this.sortChoices = folderSorts,
    this.onSortChanged,
    this.showMessageSizes = false,
    this.onShowLargestMessages,
    required this.showFolderPane,
    required this.showReadingPane,
    required this.readingZoom,
    required this.module,
    required this.onModuleSelected,
    required this.onMoreApps,
  });

  final List<DemoMessage> messages;
  final List<MailFolder> folders;
  final List<MailAccountConfig> accounts;
  final List<String> favoriteFolderIds;
  final Set<String> collapsedFolderIds;
  final ValueChanged<String> onToggleFolderCollapsed;
  final List<String> accountOrderIds;

  /// Moves an account to the place of another one.
  final void Function(String accountId, String targetId) onAccountMoved;
  final List<String> folderOrderIds;
  final ValueChanged<List<String>> onFolderOrderChanged;
  final int selectedMessage;
  final String selectedFolder;
  final ValueChanged<int> onMessageSelected;
  final ValueChanged<int> onMessageContextSelected;
  final ValueChanged<int> onMessageOpened;
  final Future<void> Function(DemoMessage message, MailContextAction action)
  onMessageContextAction;
  final ValueChanged<String> onFolderSelected;
  final void Function(DemoMessage message, MailFolder folder) onMessageDropped;
  final ValueChanged<List<String>> onFavoriteFolderOrderChanged;
  final int totalMessageCount;

  /// Whether a new account is fetching its mail for the first time, so an
  /// empty list means "not loaded yet" rather than "no mail".
  final bool firstSyncRunning;

  /// A strip shown above the messages, such as the server search's state.
  final Widget? listNotice;

  /// Number of flagged mails, shown next to the For Follow Up favorite.
  final int flaggedMessageCount;

  /// Whether the folder pane lists the local area; a space may hide it.
  final bool showLocalArea;

  /// Whether each list row names its account and folder, for lists that
  /// mix folders like searches and All Inboxes.
  final bool showMessageOrigin;

  /// Folder, search and filter of the message list; see
  /// [AnimatedRemovalList.view].
  final Object? messageListView;
  final bool hasMoreMessages;
  final bool loadingMoreMessages;
  final VoidCallback onLoadMoreMessages;
  final VoidCallback onReply;
  final VoidCallback onForward;
  final VoidCallback onEditDraft;
  final ValueChanged<MailAttachmentData> onSaveAttachment;
  final Future<void> Function(MailAttachmentData attachment)? onOpenAttachment;
  final Future<DemoMessage?> Function(DemoMessage message) onReloadContent;

  /// Messages whose text is on its way from the server.
  final ContentLoads? contentLoads;

  /// Loads the conversation of a message for the reading pane.
  final Future<List<DemoMessage>> Function(String messageId)? loadConversation;
  final Key? conversationKey;
  final ValueChanged<DemoMessage>? onOpenConversationMessage;

  /// Opens links in the shown mail; see [ReadingPane.linkActions].
  final MailLinkActions? linkActions;
  final VoidCallback onAccountSettings;
  final VoidCallback onNewFolder;

  /// Runs an entry of a folder's right-click menu; `null` disables the menu.
  final void Function(MailFolder folder, FolderContextAction action)?
  onFolderContextAction;

  /// Widths the user dragged the folder pane and message list to.
  final MailPaneWidths paneWidths;

  /// Receives the new widths while a divider is dragged; `null` keeps the
  /// panes at a fixed width.
  final ValueChanged<MailPaneWidths>? onPaneWidthsChanged;
  final VoidCallback? onPaneResizeEnd;
  final VoidCallback? onPaneWidthsReset;
  final MailListFilter filter;
  final ValueChanged<MailListFilter> onFilterChanged;
  final MailSort sort;
  final List<MailSort> sortChoices;

  /// Changes the sort order; `null` where the order is fixed.
  final ValueChanged<MailSort>? onSortChanged;
  final bool showMessageSizes;
  final ValueChanged<String>? onShowLargestMessages;
  final bool showFolderPane;
  final bool showReadingPane;
  final double readingZoom;
  final WorkspaceModule module;
  final ValueChanged<WorkspaceModule> onModuleSelected;
  final VoidCallback onMoreApps;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 900;
        final folderPaneShown = !compact && showFolderPane;
        final selected = messages.isEmpty
            ? null
            : messages[selectedMessage.clamp(0, messages.length - 1)];

        final fitted = fitPaneWidths(
          paneWidths,
          available: constraints.maxWidth,
          folderPane: folderPaneShown,
          readingPane: showReadingPane,
        );
        Widget divider({required bool folder}) {
          final onChanged = onPaneWidthsChanged;
          if (onChanged == null) return const VerticalDivider(width: 1);
          return PaneResizeHandle(
            key: Key(folder ? 'folder-pane-resize' : 'message-list-resize'),
            size: folder ? fitted.folderPane : fitted.messageList,
            onResize: (size) {
              final next = fitPaneWidths(
                MailPaneWidths(
                  folderPane: folder ? size : fitted.folderPane,
                  messageList: folder ? fitted.messageList : size,
                ),
                available: constraints.maxWidth,
                folderPane: folderPaneShown,
                readingPane: showReadingPane,
              );
              onChanged(
                MailPaneWidths(
                  folderPane: folderPaneShown
                      ? next.folderPane
                      : paneWidths.folderPane,
                  messageList: next.messageList,
                ),
              );
            },
            onDragEnd: onPaneResizeEnd,
            onReset: onPaneWidthsReset,
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (folderPaneShown)
              FolderPane(
                folders: folders,
                accounts: accounts,
                favoriteFolderIds: favoriteFolderIds,
                collapsedFolderIds: collapsedFolderIds,
                onToggleFolderCollapsed: onToggleFolderCollapsed,
                folderOrderIds: folderOrderIds,
                onFolderOrderChanged: onFolderOrderChanged,
                accountOrderIds: accountOrderIds,
                onAccountMoved: onAccountMoved,
                selectedFolder: selectedFolder,
                onSelected: onFolderSelected,
                onMessageDropped: onMessageDropped,
                onFavoriteFolderOrderChanged: onFavoriteFolderOrderChanged,
                onAccountSettings: onAccountSettings,
                onNewFolder: onNewFolder,
                onFolderContextAction: onFolderContextAction,
                onShowLargestMessages: onShowLargestMessages,
                module: module,
                onModuleSelected: onModuleSelected,
                onMoreApps: onMoreApps,
                flaggedMessageCount: flaggedMessageCount,
                showLocalArea: showLocalArea,
                width: fitted.folderPane,
              ),
            if (folderPaneShown) divider(folder: true),
            SizedBox(
              width: showReadingPane
                  ? fitted.messageList
                  : constraints.maxWidth -
                        (folderPaneShown
                            ? fitted.folderPane + PaneResizeHandle.width
                            : 0),
              child: MessageList(
                firstSyncRunning: firstSyncRunning,
                notice: listNotice,
                messages: messages,
                folders: folders,
                selectedIndex: selectedMessage,
                folder: folderDisplayName(
                  context,
                  folders,
                  selectedFolder,
                  accounts: accounts,
                ),
                totalMessageCount: totalMessageCount,
                hasMore: hasMoreMessages,
                loadingMore: loadingMoreMessages,
                onLoadMore: onLoadMoreMessages,
                onSelected: onMessageSelected,
                onContextSelected: onMessageContextSelected,
                onOpened: onMessageOpened,
                onContextAction: onMessageContextAction,
                onMoved: onMessageDropped,
                filter: filter,
                onFilterChanged: onFilterChanged,
                sort: sort,
                sortChoices: sortChoices,
                onSortChanged: onSortChanged,
                showSizes: showMessageSizes,
                showOrigin: showMessageOrigin,
                accountLabels: {
                  'personal': context.l10n.localArea,
                  for (final account in accounts)
                    account.id: account.displayName,
                },
                view: messageListView,
              ),
            ),
            if (showReadingPane) divider(folder: false),
            if (showReadingPane)
              Expanded(
                child: ReadingPane(
                  message: selected,
                  account: accounts
                      .where((account) => account.id == selected?.accountId)
                      .firstOrNull,
                  onReply: onReply,
                  onForward: onForward,
                  onEditDraft: onEditDraft,
                  onSaveAttachment: onSaveAttachment,
                  onOpenAttachment: onOpenAttachment,
                  onReloadContent: onReloadContent,
                  contentLoads: contentLoads,
                  loadConversation: loadConversation,
                  conversationKey: conversationKey,
                  onOpenConversationMessage: onOpenConversationMessage,
                  linkActions: linkActions,
                  folders: folders,
                  zoom: readingZoom,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Payload of a folder drag: the folder and whether the drag started in the
/// favorites list, which adds or reorders favorites but never rearranges the
/// account tree.
class FolderDragData {
  const FolderDragData(this.folder, {required this.fromFavorites});

  final MailFolder folder;
  final bool fromFavorites;
}

/// Payload of an account drag: the account's id, or the local area's.
class AccountDragData {
  const AccountDragData(this.accountId);

  final String accountId;
}

class FolderPane extends StatelessWidget {
  const FolderPane({
    super.key,
    required this.folders,
    required this.accounts,
    required this.favoriteFolderIds,
    this.collapsedFolderIds = const {},
    this.onToggleFolderCollapsed,
    this.folderOrderIds = const [],
    this.accountOrderIds = const [],
    this.onAccountMoved,
    this.onFolderOrderChanged,
    required this.selectedFolder,
    required this.onSelected,
    required this.onMessageDropped,
    required this.onFavoriteFolderOrderChanged,
    required this.onAccountSettings,
    required this.onNewFolder,
    this.onFolderContextAction,
    this.onShowLargestMessages,
    required this.module,
    required this.onModuleSelected,
    required this.onMoreApps,
    this.flaggedMessageCount = 0,
    this.showLocalArea = true,
    this.width = 244,
  });

  /// Width the user dragged the pane to.
  final double width;
  final List<MailFolder> folders;
  final List<MailAccountConfig> accounts;
  final List<String> favoriteFolderIds;

  /// Number of flagged mails, shown next to the For Follow Up favorite.
  final int flaggedMessageCount;

  /// Whether to list the local area; a space may hide it.
  final bool showLocalArea;
  final Set<String> collapsedFolderIds;
  final ValueChanged<String>? onToggleFolderCollapsed;

  /// User-defined sibling order, see [buildFolderTree].
  final List<String> accountOrderIds;

  /// Moves an account to the place of another one.
  final void Function(String accountId, String targetId)? onAccountMoved;
  final List<String> folderOrderIds;

  /// Receives the complete new order after a folder was dropped onto a
  /// sibling; `null` disables rearranging.
  final ValueChanged<List<String>>? onFolderOrderChanged;
  final String selectedFolder;
  final ValueChanged<String> onSelected;
  final void Function(DemoMessage message, MailFolder folder) onMessageDropped;
  final ValueChanged<List<String>> onFavoriteFolderOrderChanged;
  final VoidCallback onAccountSettings;
  final VoidCallback onNewFolder;

  /// Runs an entry of a folder's right-click menu; `null` disables the menu.
  final void Function(MailFolder folder, FolderContextAction action)?
  onFolderContextAction;

  /// Opens the list of an account's largest emails.
  final ValueChanged<String>? onShowLargestMessages;
  final WorkspaceModule module;
  final ValueChanged<WorkspaceModule> onModuleSelected;
  final VoidCallback onMoreApps;

  @override
  Widget build(BuildContext context) {
    final localizations = context.l10n;
    final accountLabels = <String, String>{
      'personal': localizations.localArea,
      for (final account in accounts) account.id: account.displayName,
    };
    final groupIds = orderedAccountIds([
      if (showLocalArea) 'personal',
      for (final account in accounts) account.id,
      for (final folder in folders) folder.accountId,
    ], accountOrderIds);
    final connectionLabel = accounts.isEmpty
        ? localizations.noMailAccountConnected
        : localizations.mailAccountsConnected(accounts.length);
    // Group headers share the collapsed-folder preference under a reserved
    // `group.` prefix so the whole pane state survives a restart together.
    const favoritesGroupId = 'group.favorites';
    final favoritesCollapsed = collapsedFolderIds.contains(favoritesGroupId);
    bool accountCollapsed(String groupId) =>
        collapsedFolderIds.contains('group.$groupId');
    final foldersById = {for (final folder in folders) folder.id: folder};
    final favoriteFolders = favoriteFolderIds
        .map((id) => foldersById[id])
        .whereType<MailFolder>()
        .toList(growable: false);
    final favoriteLabelCounts = <String, int>{};
    for (final folder in favoriteFolders) {
      final label = mailboxDisplayName(context, folder).trim().toLowerCase();
      favoriteLabelCounts[label] = (favoriteLabelCounts[label] ?? 0) + 1;
    }

    return Container(
      key: const Key('classic-folder-pane'),
      width: width,
      color: MaicentaPalette.of(context).pane,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 37,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: MaicentaPalette.of(context).border),
              ),
            ),
            child: Text(
              localizations.mailModule,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 5),
              children: [
                DragTarget<FolderDragData>(
                  key: const Key('favorite-drop-zone'),
                  onWillAcceptWithDetails: (_) => true,
                  onAcceptWithDetails: (details) {
                    final reordered = favoriteFolderIds
                        .where((id) => id != details.data.folder.id)
                        .toList();
                    reordered.add(details.data.folder.id);
                    onFavoriteFolderOrderChanged(reordered);
                  },
                  builder: (context, candidates, _) => DecoratedBox(
                    decoration: BoxDecoration(
                      color: candidates.isEmpty
                          ? Colors.transparent
                          : MaicentaPalette.of(context).selected,
                    ),
                    child: _FolderGroupLabel(
                      label: localizations.favorites,
                      trailing: candidates.isEmpty ? null : Icons.add,
                      collapsed: favoritesCollapsed,
                      toggleKey: const Key('group-toggle-favorites'),
                      onToggle: onToggleFolderCollapsed == null
                          ? null
                          : () => onToggleFolderCollapsed!(favoritesGroupId),
                    ),
                  ),
                ),
                ExpandableSection(
                  expanded: !favoritesCollapsed,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FolderTile(
                        id: allInboxesFolderId,
                        label: localizations.allInboxes,
                        icon: Icons.all_inbox_outlined,
                        count: unreadCountOf(
                          folders.where((folder) => folder.role == 'inbox'),
                        ),
                        selected: selectedFolder == allInboxesFolderId,
                        onTap: onSelected,
                      ),
                      for (final folder in favoriteFolders)
                        _favoriteFolderTile(
                          context,
                          folder: folder,
                          secondaryLabel:
                              favoriteLabelCounts[mailboxDisplayName(
                                    context,
                                    folder,
                                  ).trim().toLowerCase()]! >
                                  1
                              ? _accountQualifier(folder, accountLabels)
                              : null,
                        ),
                      FolderTile(
                        id: 'virtual.unread',
                        label: localizations.unreadEmails,
                        icon: Icons.mark_email_unread_outlined,
                        count: unreadCountOf(folders.where(countsAsUnreadMail)),
                        selected: selectedFolder == 'virtual.unread',
                        onTap: onSelected,
                      ),
                      FolderTile(
                        id: 'virtual.flagged',
                        label: localizations.followUp,
                        icon: Icons.flag_outlined,
                        count: flaggedMessageCount == 0
                            ? null
                            : flaggedMessageCount,
                        selected: selectedFolder == 'virtual.flagged',
                        onTap: onSelected,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 11, indent: 10, endIndent: 10),
                for (final groupId in groupIds)
                  _accountDropTarget(
                    context,
                    groupIds: groupIds,
                    groupId: groupId,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DragTarget<FolderDragData>(
                          key: Key('favorite-remove-account-$groupId'),
                          onWillAcceptWithDetails: (details) =>
                              details.data.folder.accountId == groupId &&
                              favoriteFolderIds.contains(
                                details.data.folder.id,
                              ),
                          onAcceptWithDetails: (details) =>
                              onFavoriteFolderOrderChanged(
                                favoriteFolderIds
                                    .where((id) => id != details.data.folder.id)
                                    .toList(growable: false),
                              ),
                          builder: (context, candidates, _) => Container(
                            height: 31,
                            padding: const EdgeInsets.only(left: 11, right: 3),
                            color: candidates.isEmpty
                                ? Colors.transparent
                                : MaicentaPalette.of(context).dangerTint,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _accountDragHandle(
                                    context,
                                    groupId: groupId,
                                    label: accountLabels[groupId] ?? groupId,
                                    enabled: groupIds.length > 1,
                                    child: InkWell(
                                      key: Key('group-toggle-$groupId'),
                                      onTap: onToggleFolderCollapsed == null
                                          ? null
                                          : () => onToggleFolderCollapsed!(
                                              'group.$groupId',
                                            ),
                                      child: Row(
                                        children: [
                                          if (candidates.isNotEmpty)
                                            const Icon(
                                              Icons.remove_circle_outline,
                                              size: 16,
                                            )
                                          else
                                            AnimatedRotation(
                                              turns: accountCollapsed(groupId)
                                                  ? -0.25
                                                  : 0,
                                              duration: Motion.of(
                                                context,
                                                Motion.medium,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              child: const Icon(
                                                Icons.keyboard_arrow_down,
                                                size: 16,
                                              ),
                                            ),
                                          const SizedBox(width: 2),
                                          Expanded(
                                            child: Text(
                                              accountLabels[groupId] ?? groupId,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox.square(
                                  dimension: 29,
                                  child: PopupMenuButton<String>(
                                    key: Key('account-menu-$groupId'),
                                    tooltip: localizations.accountMenu,
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      Icons.more_horiz,
                                      size: 16,
                                    ),
                                    onSelected: (value) {
                                      final index = groupIds.indexOf(groupId);
                                      if (value == 'up') {
                                        onAccountMoved?.call(
                                          groupId,
                                          groupIds[index - 1],
                                        );
                                      }
                                      if (value == 'down') {
                                        onAccountMoved?.call(
                                          groupId,
                                          groupIds[index + 1],
                                        );
                                      }
                                      if (value == 'settings') {
                                        onAccountSettings();
                                      }
                                      if (value == 'folder') {
                                        onNewFolder();
                                      }
                                      if (value == 'largest') {
                                        onShowLargestMessages?.call(groupId);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: 'settings',
                                        child: Text(
                                          localizations.accountSettings,
                                        ),
                                      ),
                                      if (groupId != 'personal' &&
                                          onShowLargestMessages != null)
                                        PopupMenuItem(
                                          key: Key('account-largest-$groupId'),
                                          value: 'largest',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.data_usage_outlined,
                                                size: 16,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  localizations
                                                      .largestMessagesMenu,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (groupId == 'personal')
                                        PopupMenuItem(
                                          value: 'folder',
                                          child: Text(
                                            localizations.newLocalFolder,
                                          ),
                                        ),
                                      if (onAccountMoved != null &&
                                          groupIds.length > 1) ...[
                                        const PopupMenuDivider(),
                                        _accountMoveItem(
                                          key: Key('account-up-$groupId'),
                                          value: 'up',
                                          icon: Icons.arrow_upward,
                                          label: localizations.accountMoveUp,
                                          enabled: groupId != groupIds.first,
                                        ),
                                        _accountMoveItem(
                                          key: Key('account-down-$groupId'),
                                          value: 'down',
                                          icon: Icons.arrow_downward,
                                          label: localizations.accountMoveDown,
                                          enabled: groupId != groupIds.last,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ExpandableSection(
                          expanded: !accountCollapsed(groupId),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _accountFolderTiles(context, groupId),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            height: 25,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: MaicentaPalette.of(context).chrome,
            child: Row(
              children: [
                Icon(
                  accounts.isEmpty
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_done_outlined,
                  size: 13,
                  color: MaicentaPalette.of(context).mutedText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    connectionLabel,
                    style: TextStyle(
                      fontSize: 10,
                      color: MaicentaPalette.of(context).mutedText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ModuleRail(
            selected: module,
            onSelected: onModuleSelected,
            onMoreApps: onMoreApps,
          ),
        ],
      ),
    );
  }

  Widget _favoriteFolderTile(
    BuildContext context, {
    required MailFolder folder,
    String? secondaryLabel,
  }) {
    return DragTarget<FolderDragData>(
      key: Key('favorite-drop-before-${folder.id}'),
      onWillAcceptWithDetails: (details) => details.data.folder.id != folder.id,
      onAcceptWithDetails: (details) {
        final reordered = favoriteFolderIds
            .where((id) => id != details.data.folder.id)
            .toList();
        final targetIndex = reordered.indexOf(folder.id);
        reordered.insert(
          targetIndex < 0 ? reordered.length : targetIndex,
          details.data.folder.id,
        );
        onFavoriteFolderOrderChanged(reordered);
      },
      builder: (context, candidates, _) => DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: candidates.isEmpty
                  ? Colors.transparent
                  : MaicentaApp.primaryBlue,
              width: 2,
            ),
          ),
        ),
        child: _draggableFolderTile(
          context,
          folder: folder,
          keyPrefix: 'favorite-folder',
          secondaryLabel: secondaryLabel,
          inFavorites: true,
        ),
      ),
    );
  }

  PopupMenuItem<String> _accountMoveItem({
    required Key key,
    required String value,
    required IconData icon,
    required String label,
    required bool enabled,
  }) => PopupMenuItem<String>(
    key: key,
    value: value,
    enabled: enabled,
    child: Row(
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 8),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );

  /// Makes an account's heading draggable to rearrange the accounts.
  Widget _accountDragHandle(
    BuildContext context, {
    required String groupId,
    required String label,
    required bool enabled,
    required Widget child,
  }) {
    if (!enabled || onAccountMoved == null) return child;
    return Draggable<AccountDragData>(
      data: AccountDragData(groupId),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      rootOverlay: true,
      feedback: _FolderDragFeedback(
        label: label,
        icon: groupId == localAreaAccountId
            ? Icons.computer_outlined
            : Icons.mail_outline,
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: child),
      child: Tooltip(
        message: context.l10n.accountReorderHint,
        waitDuration: const Duration(milliseconds: 700),
        child: child,
      ),
    );
  }

  /// Drop zone over an account's heading and folders. A bar at its top or
  /// bottom edge previews where the dragged account will land.
  Widget _accountDropTarget(
    BuildContext context, {
    required List<String> groupIds,
    required String groupId,
    required Widget child,
  }) {
    return DragTarget<AccountDragData>(
      key: Key('account-reorder-$groupId'),
      onWillAcceptWithDetails: (details) =>
          onAccountMoved != null && details.data.accountId != groupId,
      onAcceptWithDetails: (details) =>
          onAccountMoved?.call(details.data.accountId, groupId),
      builder: (context, candidates, _) {
        final dragged = candidates.firstOrNull;
        final movesDown =
            dragged != null &&
            groupIds.indexOf(dragged.accountId) < groupIds.indexOf(groupId);
        final indicator = BorderSide(color: MaicentaApp.primaryBlue, width: 2);
        // The container stays while nothing is dragged, so that the folders
        // below keep their state.
        return Container(
          foregroundDecoration: BoxDecoration(
            border: Border(
              top: dragged != null && !movesDown ? indicator : BorderSide.none,
              bottom: movesDown ? indicator : BorderSide.none,
            ),
          ),
          child: child,
        );
      },
    );
  }

  /// Rows of one account as a collapsible tree whose siblings the user can
  /// rearrange by dropping one folder onto another.
  List<Widget> _accountFolderTiles(BuildContext context, String groupId) {
    final tree = buildFolderTree(
      folders
          .where((folder) => folder.accountId == groupId)
          .toList(growable: false),
      orderIds: folderOrderIds,
    );
    final parents = folderTreeParentIds(tree);
    final rowIndex = <String, int>{
      for (var index = 0; index < tree.length; index += 1)
        tree[index].folder.id: index,
    };
    return [
      for (final entry in visibleFolderTree(tree, collapsedFolderIds))
        _reorderTarget(
          tree: tree,
          rowIndex: rowIndex,
          entry: entry,
          child: _draggableFolderTile(
            context,
            folder: entry.folder,
            depth: entry.depth,
            tooltip: hasFolderPath(entry.folder) ? entry.path : null,
            expandable: parents.contains(entry.folder.id),
            collapsed: collapsedFolderIds.contains(entry.folder.id),
          ),
        ),
    ];
  }

  /// Drop zone that moves a sibling folder above or below [entry].
  ///
  /// A bar at the top or bottom edge previews where the folder will land;
  /// drops from the favorites list or from another level are refused.
  Widget _reorderTarget({
    required List<FolderTreeEntry> tree,
    required Map<String, int> rowIndex,
    required FolderTreeEntry entry,
    required Widget child,
  }) {
    List<String>? orderFor(FolderDragData data) {
      if (data.fromFavorites || onFolderOrderChanged == null) return null;
      return folderOrderAfterMove(
        tree: tree,
        orderIds: folderOrderIds,
        draggedId: data.folder.id,
        targetId: entry.folder.id,
      );
    }

    return DragTarget<FolderDragData>(
      key: Key('folder-reorder-${entry.folder.id}'),
      onWillAcceptWithDetails: (details) => orderFor(details.data) != null,
      onAcceptWithDetails: (details) {
        final reordered = orderFor(details.data);
        if (reordered != null) onFolderOrderChanged!(reordered);
      },
      builder: (context, candidates, _) {
        final dragged = candidates.firstOrNull;
        if (dragged == null) return child;
        final movesDown =
            (rowIndex[dragged.folder.id] ?? -1) <
            (rowIndex[entry.folder.id] ?? 0);
        final indicator = BorderSide(color: MaicentaApp.primaryBlue, width: 2);
        return Container(
          foregroundDecoration: BoxDecoration(
            border: Border(
              top: movesDown ? BorderSide.none : indicator,
              bottom: movesDown ? indicator : BorderSide.none,
            ),
          ),
          child: child,
        );
      },
    );
  }

  Future<void> _showFolderMenu(
    BuildContext context,
    MailFolder folder,
    Offset position,
  ) async {
    final l10n = context.l10n;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final ownFolder = folder.accountId == 'personal' && folder.role == 'custom';
    final emptiable = folder.role == 'trash' || folder.role == 'junk';
    final action = await showMenu<FolderContextAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(position, position),
        Offset.zero & overlay.size,
      ),
      items: [
        if (favoriteFolderIds.contains(folder.id))
          _folderContextItem(
            action: FolderContextAction.removeFavorite,
            icon: Icons.star,
            label: l10n.folderRemoveFavorite,
          )
        else
          _folderContextItem(
            action: FolderContextAction.addFavorite,
            icon: Icons.star_outline,
            label: l10n.folderAddFavorite,
          ),
        const PopupMenuDivider(),
        _folderContextItem(
          action: FolderContextAction.markAllRead,
          icon: Icons.mark_email_read_outlined,
          label: l10n.folderMarkAllRead,
          enabled: folder.unreadCount > 0,
        ),
        if (emptiable)
          _folderContextItem(
            action: FolderContextAction.empty,
            icon: Icons.delete_sweep_outlined,
            label: l10n.folderEmpty,
            destructive: true,
          ),
        const PopupMenuDivider(),
        _folderContextItem(
          action: FolderContextAction.newFolder,
          icon: Icons.create_new_folder_outlined,
          label: l10n.folderNew,
        ),
        if (ownFolder) ...[
          _folderContextItem(
            action: FolderContextAction.rename,
            icon: Icons.drive_file_rename_outline,
            label: l10n.folderRename,
          ),
          _folderContextItem(
            action: FolderContextAction.delete,
            icon: Icons.folder_delete_outlined,
            label: l10n.folderDelete,
            destructive: true,
          ),
        ],
      ],
    );
    if (action != null) onFolderContextAction?.call(folder, action);
  }

  Widget _draggableFolderTile(
    BuildContext context, {
    required MailFolder folder,
    String keyPrefix = 'folder',
    String? secondaryLabel,
    int depth = 0,
    String? tooltip,
    bool? expandable,
    bool collapsed = false,
    bool inFavorites = false,
  }) {
    final label = mailboxDisplayName(context, folder);
    final tile = DragTarget<DemoMessage>(
      key: Key('message-drop-${folder.id}-$keyPrefix'),
      onWillAcceptWithDetails: (details) =>
          details.data.accountId == folder.accountId &&
          details.data.mailboxId != folder.id,
      onAcceptWithDetails: (details) => onMessageDropped(details.data, folder),
      builder: (context, candidates, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: candidates.isEmpty
              ? Colors.transparent
              : MaicentaPalette.of(context).selected,
          border: Border.all(
            color: candidates.isEmpty
                ? Colors.transparent
                : MaicentaApp.primaryBlue,
          ),
        ),
        child: FolderTile(
          id: folder.id,
          keyPrefix: keyPrefix,
          label: label,
          secondaryLabel: secondaryLabel,
          tooltip: tooltip,
          depth: depth,
          expandable: expandable,
          collapsed: collapsed,
          onToggleCollapsed: onToggleFolderCollapsed,
          icon: folderIcon(folder.role),
          count: _folderBadgeCount(folder),
          selected: selectedFolder == folder.id,
          onTap: onSelected,
          onContextMenu: onFolderContextAction == null
              ? null
              : (position) =>
                    unawaited(_showFolderMenu(context, folder, position)),
        ),
      ),
    );
    return Draggable<FolderDragData>(
      data: FolderDragData(folder, fromFavorites: inFavorites),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      rootOverlay: true,
      feedback: _FolderDragFeedback(
        label: label,
        icon: folderIcon(folder.role),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: tile),
      child: tile,
    );
  }

  int? _folderBadgeCount(MailFolder folder) {
    final count = folder.role == 'drafts'
        ? folder.totalCount
        : folder.unreadCount;
    return count == 0 ? null : count;
  }

  String _accountQualifier(
    MailFolder folder,
    Map<String, String> accountLabels,
  ) {
    final account = accounts
        .where((account) => account.id == folder.accountId)
        .firstOrNull;
    if (account == null) {
      return accountLabels[folder.accountId] ?? folder.accountId;
    }
    final email = account.email.trim();
    return email.isNotEmpty ? email : account.displayName;
  }
}

class _FolderGroupLabel extends StatelessWidget {
  const _FolderGroupLabel({
    required this.label,
    this.trailing,
    this.collapsed = false,
    this.onToggle,
    this.toggleKey,
  });

  final String label;
  final IconData? trailing;
  final bool collapsed;
  final VoidCallback? onToggle;
  final Key? toggleKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: toggleKey,
      onTap: onToggle,
      child: Container(
        height: 29,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            AnimatedRotation(
              turns: collapsed ? -0.25 : 0,
              duration: Motion.of(context, Motion.medium),
              curve: Curves.easeOutCubic,
              child: const Icon(Icons.keyboard_arrow_down, size: 16),
            ),
            const SizedBox(width: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            if (trailing != null) Icon(trailing, size: 16),
          ],
        ),
      ),
    );
  }
}

class _FolderDragFeedback extends StatelessWidget {
  const _FolderDragFeedback({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MaicentaPalette.of(context).pane,
      elevation: 6,
      child: Container(
        width: 210,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: MaicentaApp.primaryBlue),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: MaicentaApp.primaryBlue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FolderTile extends StatelessWidget {
  const FolderTile({
    super.key,
    required this.id,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.count,
    this.secondaryLabel,
    this.tooltip,
    this.depth = 0,
    this.expandable,
    this.collapsed = false,
    this.onToggleCollapsed,
    this.keyPrefix = 'folder',
    this.onContextMenu,
  });

  final String id;
  final String label;
  final IconData icon;
  final bool selected;
  final ValueChanged<String> onTap;
  final int? count;
  final String? secondaryLabel;

  /// Full folder path for nested custom folders; defaults to the label.
  final String? tooltip;

  /// Nesting level; each level indents the row like a classic folder tree.
  final int depth;

  /// `true` shows a collapse toggle, `false` reserves its space so sibling
  /// rows stay aligned, `null` renders a plain row without the gutter.
  final bool? expandable;
  final bool collapsed;
  final ValueChanged<String>? onToggleCollapsed;
  final String keyPrefix;

  /// Opens the folder's right-click menu at the given global position.
  final ValueChanged<Offset>? onContextMenu;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('$keyPrefix-$id'),
      onTap: () => onTap(id),
      onSecondaryTapDown: onContextMenu == null
          ? null
          : (details) => onContextMenu!(details.globalPosition),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.fast),
        curve: Curves.easeOut,
        height: 27,
        decoration: BoxDecoration(
          color: selected
              ? MaicentaPalette.of(context).selected
              : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? MaicentaApp.primaryBlue : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        padding: EdgeInsets.only(
          left: (expandable == null ? 27.0 : 9.0) + depth * 14,
          right: 12,
        ),
        child: Row(
          children: [
            if (expandable != null)
              SizedBox(
                width: 18,
                height: 27,
                child: expandable!
                    ? InkWell(
                        key: Key('folder-toggle-$id'),
                        onTap: onToggleCollapsed == null
                            ? null
                            : () => onToggleCollapsed!(id),
                        child: Tooltip(
                          message: collapsed
                              ? context.l10n.folderShowSubfolders
                              : context.l10n.folderHideSubfolders,
                          child: AnimatedRotation(
                            turns: collapsed ? -0.25 : 0,
                            duration: Motion.of(context, Motion.medium),
                            curve: Curves.easeOutCubic,
                            child: const Icon(Icons.expand_more, size: 15),
                          ),
                        ),
                      )
                    : null,
              ),
            Icon(
              icon,
              size: 15,
              color: selected ? MaicentaApp.primaryBlue : null,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Tooltip(
                message: secondaryLabel == null
                    ? (tooltip ?? label)
                    : '${tooltip ?? label} — $secondaryLabel',
                child: Text.rich(
                  TextSpan(
                    text: label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    children: [
                      if (secondaryLabel != null)
                        TextSpan(
                          text: '  ($secondaryLabel)',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.normal,
                            color: MaicentaPalette.of(context).mutedText,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            if (count != null)
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  color: selected
                      ? MaicentaApp.primaryBlue
                      : MaicentaPalette.of(context).mutedText,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class MessageList extends StatelessWidget {
  const MessageList({
    super.key,
    this.firstSyncRunning = false,
    this.notice,
    required this.messages,
    required this.folders,
    required this.selectedIndex,
    required this.folder,
    required this.totalMessageCount,
    required this.hasMore,
    required this.loadingMore,
    required this.onLoadMore,
    required this.onSelected,
    required this.onContextSelected,
    required this.onOpened,
    required this.onContextAction,
    required this.onMoved,
    required this.filter,
    required this.onFilterChanged,
    this.sort = MailSort.received,
    this.sortChoices = folderSorts,
    this.onSortChanged,
    this.showSizes = false,
    this.showOrigin = false,
    this.accountLabels = const {},
    this.view,
  });

  /// Shows a loading hint instead of "no messages" while a new account
  /// fetches its mail for the first time.
  final bool firstSyncRunning;

  /// A strip between the filters and the messages, such as the state of a
  /// server search; it slides in and out.
  final Widget? notice;
  final List<DemoMessage> messages;
  final List<MailFolder> folders;
  final int selectedIndex;
  final String folder;
  final int totalMessageCount;
  final bool hasMore;
  final bool loadingMore;
  final VoidCallback onLoadMore;
  final ValueChanged<int> onSelected;
  final ValueChanged<int> onContextSelected;
  final ValueChanged<int> onOpened;
  final Future<void> Function(DemoMessage message, MailContextAction action)
  onContextAction;
  final void Function(DemoMessage message, MailFolder folder) onMoved;
  final MailListFilter filter;
  final ValueChanged<MailListFilter> onFilterChanged;
  final MailSort sort;
  final List<MailSort> sortChoices;

  /// Changes the sort order; `null` shows the size order as fixed.
  final ValueChanged<MailSort>? onSortChanged;

  /// Shows each message's size, for lists ordered by size.
  final bool showSizes;

  /// Names each message's account and folder, for lists that mix folders.
  final bool showOrigin;

  /// Display names of the accounts by id, for [showOrigin].
  final Map<String, String> accountLabels;

  /// Folder, search and filter of the list; see [AnimatedRemovalList.view].
  final Object? view;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 39,
          padding: const EdgeInsets.only(left: 13, right: 5),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: MaicentaPalette.of(context).border),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  folder,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                totalMessageCount == messages.length
                    ? l10n.messageListCount(messages.length)
                    : l10n.messageListCountOfTotal(
                        messages.length,
                        totalMessageCount,
                      ),
                style: TextStyle(
                  fontSize: 10,
                  color: MaicentaPalette.of(context).mutedText,
                ),
              ),
            ],
          ),
        ),
        Container(
          height: 31,
          padding: const EdgeInsets.only(left: 13, right: 4),
          decoration: BoxDecoration(
            color: MaicentaPalette.of(context).pane,
            border: Border(
              bottom: BorderSide(color: MaicentaPalette.of(context).border),
            ),
          ),
          child: Row(
            children: [
              _MessageFilterTab(
                label: l10n.messageFilterAll,
                selected: filter == MailListFilter.all,
                onTap: () => onFilterChanged(MailListFilter.all),
              ),
              _MessageFilterTab(
                label: l10n.messageFilterUnread,
                selected: filter == MailListFilter.unread,
                onTap: () => onFilterChanged(MailListFilter.unread),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _SortMenu(
                    sort: sort,
                    sortChoices: sortChoices,
                    onChanged: onSortChanged,
                  ),
                ),
              ),
              PopupMenuButton<MailListFilter>(
                key: const Key('mail-filter'),
                tooltip: l10n.messageFilterMenu,
                padding: EdgeInsets.zero,
                // Compact, so a narrow list keeps room for the sort label.
                style: IconButton.styleFrom(
                  minimumSize: const Size(30, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.keyboard_arrow_down, size: 17),
                initialValue: filter,
                onSelected: onFilterChanged,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: MailListFilter.all,
                    child: Text(l10n.messageFilterAllMessages),
                  ),
                  PopupMenuItem(
                    value: MailListFilter.unread,
                    child: Text(l10n.messageFilterUnreadOnly),
                  ),
                  PopupMenuItem(
                    value: MailListFilter.flagged,
                    child: Text(l10n.messageFilterFlaggedOnly),
                  ),
                ],
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            layoutBuilder: Motion.switcherLayout,
            duration: const Duration(milliseconds: 200),
            child: notice ?? const SizedBox(width: double.infinity),
          ),
        ),
        if (messages.isEmpty && firstSyncRunning)
          Expanded(
            child: Center(
              key: const Key('message-list-first-sync'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.messageListFirstSync,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: MaicentaPalette.of(context).mutedText,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (messages.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                l10n.messageListEmpty,
                style: TextStyle(color: MaicentaPalette.of(context).mutedText),
              ),
            ),
          )
        else
          Expanded(
            child: AnimatedRemovalList<DemoMessage>(
              items: messages,
              view: view,
              idOf: (message) => message.id,
              footer: hasMore
                  ? SizedBox(
                      height: 54,
                      child: Center(
                        child: TextButton.icon(
                          key: const Key('load-more-messages'),
                          onPressed: loadingMore ? null : onLoadMore,
                          icon: loadingMore
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.expand_more),
                          label: Text(
                            loadingMore
                                ? l10n.messageLoadingOlder
                                : l10n.messageLoadOlder,
                          ),
                        ),
                      ),
                    )
                  : null,
              itemBuilder: (context, message, index) => MessageTile(
                message: message,
                folders: folders,
                showSize: showSizes,
                origin: showOrigin
                    ? messageOrigin(context, message, folders, accountLabels)
                    : null,
                // Rows that are sliding out get index -1 and never show as
                // selected.
                selected: index >= 0 && index == selectedIndex,
                onTap: () => onSelected(index),
                onContextSelect: () => onContextSelected(index),
                onDoubleTap: () => onOpened(index),
                onContextAction: (action) => onContextAction(message, action),
                onMoved: (folder) => onMoved(message, folder),
              ),
            ),
          ),
      ],
    );
  }
}

class _MessageFilterTab extends StatelessWidget {
  const _MessageFilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 31,
        margin: const EdgeInsets.only(right: 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? MaicentaApp.primaryBlue : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurface,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class MessageTile extends StatefulWidget {
  const MessageTile({
    super.key,
    required this.message,
    required this.folders,
    required this.selected,
    required this.onTap,
    required this.onContextSelect,
    required this.onDoubleTap,
    required this.onContextAction,
    required this.onMoved,
    this.showSize = false,
    this.origin,
  });

  final DemoMessage message;
  final List<MailFolder> folders;
  final bool showSize;

  /// Account and folder of the message, shown beside the date in lists that
  /// mix folders.
  final MessageOrigin? origin;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onContextSelect;
  final VoidCallback onDoubleTap;
  final ValueChanged<MailContextAction> onContextAction;
  final ValueChanged<MailFolder> onMoved;

  @override
  State<MessageTile> createState() => _MessageTileState();
}

class _MessageTileState extends State<MessageTile> {
  DateTime? lastTapAt;
  bool hovered = false;

  MailFolder? get currentFolder => widget.folders
      .where((folder) => folder.id == widget.message.mailboxId)
      .firstOrNull;

  MailFolder? folderForRole(String role) => widget.folders
      .where(
        (folder) =>
            folder.accountId == widget.message.accountId && folder.role == role,
      )
      .firstOrNull;

  List<MailFolder> get moveDestinations => widget.folders
      .where(
        (folder) =>
            folder.accountId == widget.message.accountId &&
            folder.id != widget.message.mailboxId,
      )
      .toList(growable: false);

  void handleTap() {
    final now = DateTime.now();
    final previous = lastTapAt;
    lastTapAt = now;
    widget.onTap();
    if (previous != null &&
        now.difference(previous) < const Duration(milliseconds: 450)) {
      lastTapAt = null;
      widget.onDoubleTap();
    }
  }

  RelativeRect menuPosition(TapDownDetails details) {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    return RelativeRect.fromRect(
      Rect.fromPoints(details.globalPosition, details.globalPosition),
      Offset.zero & overlay.size,
    );
  }

  Future<void> showContextMenu(TapDownDetails details) async {
    widget.onContextSelect();
    final currentRole = currentFolder?.role;
    final archive = folderForRole('archive');
    final trash = folderForRole('trash');
    final junk = folderForRole('junk');
    final destinations = moveDestinations;
    final position = menuPosition(details);
    final l10n = context.l10n;
    final action = await showMenu<MailContextAction>(
      context: context,
      position: position,
      items: [
        _mailContextItem(
          action: MailContextAction.open,
          icon: widget.message.draft
              ? Icons.edit_outlined
              : Icons.open_in_new_outlined,
          label: widget.message.draft
              ? l10n.messageEditDraft
              : l10n.messageOpen,
        ),
        if (!widget.message.draft) ...[
          const PopupMenuDivider(),
          _mailContextItem(
            action: MailContextAction.reply,
            icon: Icons.reply,
            label: l10n.messageReply,
          ),
          _mailContextItem(
            action: MailContextAction.replyAll,
            icon: Icons.reply_all,
            label: l10n.messageReplyAll,
          ),
          _mailContextItem(
            action: MailContextAction.forward,
            icon: Icons.forward,
            label: l10n.messageForward,
          ),
        ],
        const PopupMenuDivider(),
        if (!widget.message.draft)
          _mailContextItem(
            action: MailContextAction.toggleRead,
            icon: widget.message.unread
                ? Icons.mark_email_read_outlined
                : Icons.mark_email_unread_outlined,
            label: widget.message.unread
                ? l10n.messageMarkRead
                : l10n.messageMarkUnread,
          ),
        _mailContextItem(
          action: MailContextAction.toggleFlag,
          icon: widget.message.flagged ? Icons.flag : Icons.outlined_flag,
          label: widget.message.flagged
              ? l10n.messageClearFlag
              : l10n.messageFlagForFollowUp,
        ),
        if (archive != null && currentRole != 'archive')
          _mailContextItem(
            action: MailContextAction.archive,
            icon: Icons.archive_outlined,
            label: l10n.messageArchive,
          ),
        if (destinations.isNotEmpty)
          _mailContextItem(
            action: MailContextAction.move,
            icon: Icons.drive_file_move_outlined,
            label: l10n.messageMove,
            trailing: Icons.chevron_right,
          ),
        if (!widget.message.draft && widget.message.accountId != 'personal')
          _mailContextItem(
            action: MailContextAction.createRule,
            icon: Icons.rule,
            label: l10n.messageCreateRule,
          ),
        if (!widget.message.draft && currentRole == 'junk')
          _mailContextItem(
            action: MailContextAction.notSpam,
            icon: Icons.mark_email_read_outlined,
            label: l10n.messageNotJunk,
            enabled: folderForRole('inbox') != null,
          )
        else if (!widget.message.draft && junk != null)
          _mailContextItem(
            action: MailContextAction.spam,
            icon: Icons.report_gmailerrorred_outlined,
            label: l10n.messageMarkJunk,
          ),
        if (trash != null) ...[
          const PopupMenuDivider(),
          _mailContextItem(
            action: MailContextAction.delete,
            icon: currentRole == 'trash'
                ? Icons.delete_forever_outlined
                : Icons.delete_outline,
            label: currentRole == 'trash'
                ? l10n.messageDeleteForGood
                : l10n.messageDelete,
            destructive: true,
          ),
        ],
      ],
    );
    if (!mounted || action == null) return;
    if (action != MailContextAction.move) {
      widget.onContextAction(action);
      return;
    }
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final mailboxId = await showMenu<String>(
      context: context,
      position: position,
      items: [
        for (final folder in destinations)
          PopupMenuItem<String>(
            key: Key('mail-context-move-${folder.id}'),
            value: folder.id,
            child: Row(
              children: [
                Icon(folderIcon(folder.role), size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    mailboxDisplayName(context, folder),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (!mounted || mailboxId == null) return;
    final destination = destinations
        .where((folder) => folder.id == mailboxId)
        .firstOrNull;
    if (destination != null) widget.onMoved(destination);
  }

  /// Same condition as the context menu's "Löschen".
  bool get canMoveToTrash =>
      folderForRole('trash') != null && currentFolder?.role != 'trash';

  /// A mail in the trash can only be deleted for good.
  bool get inTrash => currentFolder?.role == 'trash';

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final background = widget.selected
        ? palette.selectedStrong
        : widget.message.unread
        ? palette.unread
        : palette.window;
    final tile = InkWell(
      onTap: handleTap,
      onSecondaryTapDown: showContextMenu,
      onHover: (value) => setState(() => hovered = value),
      hoverColor: Colors.transparent,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.fast),
        curve: Curves.easeOut,
        height: 70,
        padding: const EdgeInsets.fromLTRB(11, 7, 9, 6),
        decoration: BoxDecoration(
          color: hovered && !widget.selected
              ? Color.alphaBlend(
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.07),
                  background,
                )
              : background,
          border: Border(
            bottom: BorderSide(color: MaicentaPalette.of(context).border),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.only(top: 6, right: 7),
              decoration: BoxDecoration(
                color: widget.message.unread
                    ? MaicentaApp.primaryBlue
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.message.sender,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: widget.message.unread
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (widget.showSize)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: MessageSizeBadge(
                            sizeBytes: widget.message.sizeBytes,
                          ),
                        ),
                      if (widget.origin case final origin?)
                        Flexible(
                          child: MessageOriginLabel(
                            key: Key('message-origin-${widget.message.id}'),
                            origin: origin,
                          ),
                        ),
                      Text(
                        widget.message.time,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: MaicentaPalette.of(context).mutedText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      ReplyMarks(message: widget.message),
                      Expanded(
                        child: Text(
                          widget.message.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: widget.message.unread
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (canMoveToTrash || inTrash)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: TrashButton(
                            key: Key('message-trash-${widget.message.id}'),
                            tooltip: inTrash
                                ? context.l10n.messageDeleteForGood
                                : context.l10n.messageMoveToTrash,
                            onTap: () => widget.onContextAction(
                              MailContextAction.delete,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.message.preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: MaicentaPalette.of(context).mutedText,
                          ),
                        ),
                      ),
                      if (widget.message.hasAttachment)
                        const Padding(
                          padding: EdgeInsets.only(left: 5),
                          child: Icon(Icons.attach_file, size: 14),
                        ),
                      if (widget.message.flagged)
                        const Padding(
                          padding: EdgeInsets.only(left: 5),
                          child: Icon(
                            Icons.flag,
                            size: 14,
                            color: Color(0xFFC74432),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Draggable<DemoMessage>(
      data: widget.message,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      rootOverlay: true,
      feedback: _MessageDragFeedback(message: widget.message),
      childWhenDragging: Opacity(opacity: 0.45, child: tile),
      child: tile,
    );
  }
}

/// The earlier and later messages of the conversation the shown message
/// belongs to, across folders and accounts in the active area. Hidden while the message stands
/// alone.
class ConversationPanel extends StatefulWidget {
  const ConversationPanel({
    super.key,
    required this.message,
    required this.load,
    this.folders = const [],
    this.onOpen,
  });

  final DemoMessage message;
  final Future<List<DemoMessage>> Function(String messageId) load;
  final List<MailFolder> folders;
  final ValueChanged<DemoMessage>? onOpen;

  @override
  State<ConversationPanel> createState() => _ConversationPanelState();
}

class _ConversationPanelState extends State<ConversationPanel> {
  List<DemoMessage> conversation = const [];
  bool expanded = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(reload());
  }

  @override
  void didUpdateWidget(covariant ConversationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.message;
    final current = widget.message;
    // A reply or forward from here adds a message to the conversation.
    if (previous.id != current.id ||
        previous.answered != current.answered ||
        previous.forwarded != current.forwarded) {
      if (previous.id != current.id) conversation = const [];
      unawaited(reload());
    }
  }

  Future<void> reload() async {
    final requested = ++generation;
    try {
      final loaded = await widget.load(widget.message.id);
      if (!mounted || requested != generation) return;
      setState(() => conversation = loaded);
    } on Object {
      if (!mounted || requested != generation) return;
      setState(() => conversation = const []);
    }
  }

  String? folderName(String mailboxId) => widget.folders
      .where((folder) => folder.id == mailboxId)
      .firstOrNull
      ?.displayName;

  bool isSent(DemoMessage message) => widget.folders.any(
    (folder) => folder.id == message.mailboxId && folder.role == 'sent',
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final visible = conversation.length > 1;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topLeft,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Tooltip(
                      message: expanded
                          ? l10n.conversationHide
                          : l10n.conversationShow,
                      child: TextButton.icon(
                        key: const Key('conversation-toggle'),
                        onPressed: () => setState(() => expanded = !expanded),
                        icon: const Icon(Icons.forum_outlined, size: 16),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                l10n.conversationTitle(conversation.length),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            AnimatedRotation(
                              turns: expanded ? 0.5 : 0,
                              duration: const Duration(milliseconds: 180),
                              child: const Icon(Icons.expand_more, size: 16),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (expanded)
                    Container(
                      key: const Key('conversation-list'),
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: MaicentaPalette.of(context).border,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        children: [
                          for (final entry in conversation)
                            _ConversationRow(
                              message: entry,
                              current: entry.id == widget.message.id,
                              sent: isSent(entry),
                              folderName: folderName(entry.mailboxId),
                              onOpen: widget.onOpen,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    required this.message,
    required this.current,
    required this.sent,
    required this.folderName,
    required this.onOpen,
  });

  final DemoMessage message;
  final bool current;
  final bool sent;
  final String? folderName;
  final ValueChanged<DemoMessage>? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final open = onOpen;
    final row = Container(
      color: current
          ? MaicentaApp.primaryBlue.withValues(alpha: 0.08)
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Icon(
            current
                ? Icons.mail_outline
                : sent
                ? Icons.north_east
                : Icons.south_west,
            size: 14,
            color: current || sent
                ? MaicentaApp.primaryBlue
                : palette.mutedText,
          ),
          const SizedBox(width: 8),
          ReplyMarks(message: message, size: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current
                      ? '${message.sender} · ${l10n.conversationCurrent}'
                      : message.sender,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: message.unread || current
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
                Text(
                  message.preview.isEmpty ? message.subject : message.preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: palette.mutedText),
                ),
              ],
            ),
          ),
          if (folderName case final name?)
            Flexible(
              flex: 0,
              child: Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                constraints: const BoxConstraints(maxWidth: 110),
                decoration: BoxDecoration(
                  color: palette.chrome,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9.5, color: palette.mutedText),
                ),
              ),
            ),
          const SizedBox(width: 8),
          Text(
            message.time,
            style: TextStyle(fontSize: 9.5, color: palette.mutedText),
          ),
        ],
      ),
    );
    if (current || open == null) return row;
    return Tooltip(
      message: l10n.conversationOpen,
      child: InkWell(
        key: Key('conversation-open-${message.id}'),
        onTap: () => open(message),
        hoverColor: MaicentaApp.primaryBlue.withValues(alpha: 0.06),
        child: row,
      ),
    );
  }
}

/// Small blue arrows before the subject of a message the user replied to
/// or forwarded, as mail clients show them.
class ReplyMarks extends StatelessWidget {
  const ReplyMarks({super.key, required this.message, this.size = 13});

  final DemoMessage message;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marks = [
      if (message.answered)
        (
          key: 'message-answered-${message.id}',
          icon: Icons.reply,
          label: l10n.messageAnsweredMark,
        ),
      if (message.forwarded)
        (
          key: 'message-forwarded-${message.id}',
          icon: Icons.forward,
          label: l10n.messageForwardedMark,
        ),
    ];
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mark in marks)
            Tooltip(
              message: mark.label,
              child: Padding(
                padding: const EdgeInsets.only(right: 3),
                child: TweenAnimationBuilder<double>(
                  key: Key(mark.key),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  builder: (context, value, child) =>
                      Transform.scale(scale: value, child: child),
                  child: Icon(
                    mark.icon,
                    size: size,
                    color: MaicentaApp.primaryBlue,
                    semanticLabel: mark.label,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

PopupMenuItem<MailContextAction> _mailContextItem({
  required MailContextAction action,
  required IconData icon,
  required String label,
  IconData? trailing,
  bool enabled = true,
  bool destructive = false,
}) {
  final color = !enabled
      ? const Color(0xFF999999)
      : destructive
      ? const Color(0xFFC42B1C)
      : null;
  return PopupMenuItem<MailContextAction>(
    key: Key('mail-context-${action.name}'),
    value: action,
    enabled: enabled,
    height: 38,
    child: Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 11),
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 12, color: color)),
        ),
        if (trailing != null) Icon(trailing, size: 17, color: color),
      ],
    ),
  );
}

PopupMenuItem<FolderContextAction> _folderContextItem({
  required FolderContextAction action,
  required IconData icon,
  required String label,
  bool enabled = true,
  bool destructive = false,
}) {
  return PopupMenuItem<FolderContextAction>(
    key: Key('folder-context-${action.name}'),
    value: action,
    enabled: enabled,
    height: 38,
    child: Builder(
      builder: (context) {
        final color = !enabled
            ? const Color(0xFF999999)
            : destructive
            ? MaicentaPalette.of(context).danger
            : null;
        return Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 11),
            Expanded(
              child: Text(label, style: TextStyle(fontSize: 12, color: color)),
            ),
          ],
        );
      },
    ),
  );
}

class _MessageDragFeedback extends StatelessWidget {
  const _MessageDragFeedback({required this.message});

  final DemoMessage message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MaicentaPalette.of(context).pane,
      elevation: 8,
      child: Container(
        width: 300,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: MaicentaApp.primaryBlue),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.mail_outline,
              size: 18,
              color: MaicentaApp.primaryBlue,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.sender,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    message.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReadingPane extends StatefulWidget {
  const ReadingPane({
    super.key,
    required this.message,
    required this.onReply,
    required this.onForward,
    required this.onEditDraft,
    required this.onSaveAttachment,
    this.onOpenAttachment,
    this.onReloadContent,
    this.contentLoads,
    this.loadConversation,
    this.conversationKey,
    this.onOpenConversationMessage,
    this.folders = const [],
    required this.zoom,
    this.account,
    this.linkActions,
  });

  final DemoMessage? message;

  /// Opens links of the mail; without it, web links still open outside the
  /// app and `mailto:` links in the system's mail app.
  final MailLinkActions? linkActions;

  /// Loads visible cached messages of a conversation; `null` hides it.
  final Future<List<DemoMessage>> Function(String messageId)? loadConversation;
  final Key? conversationKey;
  final ValueChanged<DemoMessage>? onOpenConversationMessage;

  /// Folders, to name where each message of the conversation lies.
  final List<MailFolder> folders;

  /// The account the message belongs to; recognizes its own addresses
  /// among the recipients.
  final MailAccountConfig? account;
  final VoidCallback onReply;
  final VoidCallback onForward;
  final VoidCallback onEditDraft;
  final ValueChanged<MailAttachmentData> onSaveAttachment;

  /// Opens an attachment for viewing; without it, a click saves.
  final Future<void> Function(MailAttachmentData attachment)? onOpenAttachment;
  final Future<DemoMessage?> Function(DemoMessage message)? onReloadContent;

  /// Messages whose text is on its way from the server; the pane shows a
  /// loading line for them instead of saying there is no text.
  final ContentLoads? contentLoads;
  final double zoom;

  @override
  State<ReadingPane> createState() => _ReadingPaneState();
}

class _ReadingPaneState extends State<ReadingPane> {
  bool externalImagesAllowed = false;
  bool loadingRemoteContent = false;

  /// The target of the link under the mouse.
  final hoveredLink = HoveredLink();

  /// Takes the keyboard focus from the message list on a click into the
  /// pane, so keys meant for the text never act on the selected mail.
  final paneFocus = FocusNode(debugLabel: 'reading pane');

  @override
  void initState() {
    super.initState();
    widget.contentLoads?.addListener(contentLoadsChanged);
  }

  void contentLoadsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.contentLoads?.removeListener(contentLoadsChanged);
    hoveredLink.dispose();
    paneFocus.dispose();
    super.dispose();
  }

  /// The user's light or dark background choice for this message.
  bool? lightBodyChoice;

  @override
  void didUpdateWidget(covariant ReadingPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentLoads != widget.contentLoads) {
      oldWidget.contentLoads?.removeListener(contentLoadsChanged);
      widget.contentLoads?.addListener(contentLoadsChanged);
    }
    if (oldWidget.message?.id != widget.message?.id) {
      externalImagesAllowed = false;
      loadingRemoteContent = false;
      lightBodyChoice = null;
      hoveredLink.value = null;
    }
  }

  Future<void> showExternalContent(DemoMessage current) async {
    if (hasBlockedRemoteImages(current.body)) {
      setState(() => externalImagesAllowed = true);
      return;
    }

    final reload = widget.onReloadContent;
    if (reload == null || loadingRemoteContent) return;
    // Only a reload for images can come back without any to show; a reload
    // for missing text shows its result in the pane.
    final forImages = hasUnresolvedMessageImages(current.body);
    setState(() => loadingRemoteContent = true);
    final refreshed = await reload(current);
    if (!mounted) return;
    setState(() {
      loadingRemoteContent = false;
      externalImagesAllowed =
          refreshed != null && hasBlockedRemoteImages(refreshed.body);
    });
    if (refreshed != null && forImages && !externalImagesAllowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.readingNoDisplayableRemoteImages)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: paneFocus,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          if (!paneFocus.hasFocus) paneFocus.requestFocus();
        },
        child: paneContent(context),
      ),
    );
  }

  Widget paneContent(BuildContext context) {
    final message = widget.message;
    final onReply = widget.onReply;
    final onForward = widget.onForward;
    final onEditDraft = widget.onEditDraft;
    final onSaveAttachment = widget.onSaveAttachment;
    final zoom = widget.zoom;
    final l10n = context.l10n;
    if (message == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 42, color: Color(0xFFAAAAAA)),
            const SizedBox(height: 12),
            Text(l10n.readingNoMessageSelected),
          ],
        ),
      );
    }

    final current = message;
    final blockedRemoteImages = hasBlockedRemoteImages(current.body);
    final lightBody = showMailOnLightBackground(
      darkTheme: Theme.of(context).brightness == Brightness.dark,
      html: current.body,
      choice: lightBodyChoice,
    );
    final unresolvedImages = hasUnresolvedMessageImages(current.body);
    final hasVisibleText = hasDisplayableMessageText(
      current.body,
      current.plainText,
    );
    // A message whose complete text is in and empty has nothing to fetch.
    final withoutText = !hasVisibleText && current.contentComplete;
    final canRequestRemoteContent =
        !current.draft &&
        current.accountId != 'personal' &&
        (blockedRemoteImages ||
            unresolvedImages ||
            (!hasVisibleText && !current.contentComplete));
    final contentLoading =
        loadingRemoteContent ||
        (widget.contentLoads?.contains(current.id) ?? false);
    return Container(
      key: const Key('reading-pane'),
      color: MaicentaPalette.of(context).window,
      child: Stack(
        children: [
          Positioned.fill(
            // Above the scroll view, so that selecting text scrolls along
            // when the pointer reaches the edge or the wheel turns.
            child: SelectionArea(
              child: SingleChildScrollView(
                key: const Key('reading-pane-scroll'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Only the text of the mail is selectable.
                    SelectionContainer.disabled(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 16, 11),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  current.subject,
                                  style: TextStyle(
                                    fontSize: 19 * zoom,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 13),
                                _ReadingMessageHeader(
                                  message: current,
                                  account: widget.account,
                                  onReply: onReply,
                                  onForward: onForward,
                                  onEditDraft: onEditDraft,
                                ),
                                MessageAttachments(
                                  message: current,
                                  onSave: onSaveAttachment,
                                  onOpen: widget.onOpenAttachment,
                                ),
                                if (widget.loadConversation case final load?)
                                  ConversationPanel(
                                    key: widget.conversationKey,
                                    message: current,
                                    folders: widget.folders,
                                    load: load,
                                    onOpen: widget.onOpenConversationMessage,
                                  ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          Container(
                            color: MaicentaPalette.of(context).chrome,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 5,
                            ),
                            constraints: const BoxConstraints(minHeight: 27),
                            child: Row(
                              children: [
                                Icon(
                                  current.draft
                                      ? Icons.edit_note_outlined
                                      : Icons.shield_outlined,
                                  size: 16,
                                  color: MaicentaApp.primaryBlue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    current.draft
                                        ? current.editableDraft
                                              ? current.draftSynchronized
                                                    ? l10n.readingImapDraftSynced
                                                    : l10n.readingLocalDraftPending
                                              : l10n.readingServerDraft
                                        : externalImagesAllowed
                                        ? l10n.readingSafeHtmlImagesLoaded
                                        : blockedRemoteImages
                                        ? l10n.readingSafeHtmlImagesBlocked
                                        : l10n.readingSafeHtmlContentBlocked,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                                if (canRequestRemoteContent) ...[
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    key: const Key(
                                      'reading-load-external-content',
                                    ),
                                    onPressed: contentLoading
                                        ? null
                                        : () => showExternalContent(current),
                                    icon: contentLoading
                                        ? const SizedBox.square(
                                            dimension: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.image_outlined,
                                            size: 16,
                                          ),
                                    label: Text(
                                      blockedRemoteImages || unresolvedImages
                                          ? l10n.readingLoadImages
                                          : l10n.readingReloadContent,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                                MailBodyAppearanceToggle(
                                  light: lightBody,
                                  onChanged: (light) =>
                                      setState(() => lightBodyChoice = light),
                                ),
                              ],
                            ),
                          ),
                          if (!hasVisibleText && !externalImagesAllowed)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(22, 18, 28, 0),
                              child: AnimatedSwitcher(
                                layoutBuilder: Motion.switcherLayout,
                                duration: Motion.of(context, Motion.fast),
                                child: contentLoading && !blockedRemoteImages
                                    ? ContentLoadingLine(
                                        key: const Key(
                                          'reading-content-loading',
                                        ),
                                        label: l10n.readingLoadingContent,
                                      )
                                    : Text(
                                        blockedRemoteImages
                                            ? l10n.readingOnlyRemoteImages
                                            : withoutText
                                            ? l10n.readingMessageWithoutText
                                            : l10n.readingNoLocalText,
                                        key: Key(
                                          withoutText && !blockedRemoteImages
                                              ? 'reading-without-text'
                                              : 'reading-no-local-text',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: MaicentaPalette.of(
                                            context,
                                          ).mutedText,
                                        ),
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    MailBodySurface(
                      light: lightBody,
                      padding: const EdgeInsets.fromLTRB(22, 22, 28, 28),
                      child: HtmlWidget(
                        key: const Key('sanitized-html-body'),
                        linkifyMailText(
                          relaxMailTableSizing(
                            lightBody
                                ? current.body
                                : withoutMailColors(current.body),
                          ),
                        ),
                        factoryBuilder: () => SafeMailWidgetFactory(
                          allowRemoteImages: () => externalImagesAllowed,
                          hoveredLink: hoveredLink,
                          onLinkMenu: (url, position) => showMailLinkMenu(
                            context,
                            url: url,
                            position: position,
                            actions: widget.linkActions,
                          ),
                        ),
                        rebuildTriggers: [
                          externalImagesAllowed,
                          current.body,
                          lightBody,
                        ],
                        textStyle: TextStyle(fontSize: 13 * zoom, height: 1.48),
                        onTapUrl: (url) =>
                            openMailLink(context, url, widget.linkActions),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: LinkTargetBar(hoveredLink: hoveredLink),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingMessageHeader extends StatefulWidget {
  const _ReadingMessageHeader({
    required this.message,
    this.account,
    required this.onReply,
    required this.onForward,
    required this.onEditDraft,
  });

  final DemoMessage message;
  final MailAccountConfig? account;
  final VoidCallback onReply;
  final VoidCallback onForward;
  final VoidCallback onEditDraft;

  @override
  State<_ReadingMessageHeader> createState() => _ReadingMessageHeaderState();
}

class _ReadingMessageHeaderState extends State<_ReadingMessageHeader> {
  bool showRecipients = false;

  @override
  void didUpdateWidget(_ReadingMessageHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.id != widget.message.id) showRecipients = false;
  }

  Widget _avatar(BuildContext context) {
    return CircleAvatar(
      radius: 17,
      backgroundColor: MaicentaPalette.of(context).selected,
      child: Text(
        initials(widget.message.sender),
        style: const TextStyle(
          color: MaicentaApp.primaryBlue,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _senderDetails(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.message.sender,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (widget.message.draft)
          Text(
            context.l10n.readingDraftTo(
              widget.message.draftTo.isEmpty
                  ? context.l10n.readingNoRecipientYet
                  : widget.message.draftTo,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: MaicentaPalette.of(context).mutedText,
            ),
          )
        else
          _recipientLine(context),
      ],
    );
  }

  /// Sender address and a short list of recipients; a click shows them all.
  Widget _recipientLine(BuildContext context) {
    final l10n = context.l10n;
    final muted = MaicentaPalette.of(context).mutedText;
    return Tooltip(
      message: showRecipients
          ? l10n.readingRecipientsHide
          : l10n.readingRecipientsShow,
      child: InkWell(
        key: const Key('reading-recipients-toggle'),
        borderRadius: BorderRadius.circular(4),
        onTap: () => setState(() => showRecipients = !showRecipients),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                l10n.readingSenderTo(
                  widget.message.email,
                  recipientSummary(l10n, widget.message, widget.account),
                ),
                key: const Key('reading-recipients-summary'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ),
            AnimatedRotation(
              turns: showRecipients ? 0.5 : 0,
              duration: Motion.of(context, Motion.medium),
              curve: Curves.easeOutCubic,
              child: Icon(Icons.expand_more, size: 15, color: muted),
            ),
          ],
        ),
      ),
    );
  }

  /// Every header address of the message, selectable for copying.
  Widget _recipientDetails(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final message = widget.message;
    final rows = <(String, String)>[
      (
        l10n.readingAddressFrom,
        message.sender.isEmpty || message.sender == message.email
            ? message.email
            : '${message.sender} <${message.email}>',
      ),
      (l10n.readingAddressTo, message.toRecipients),
      (l10n.readingAddressCc, message.ccRecipients),
      (l10n.readingAddressBcc, message.bccRecipients),
    ].where((row) => row.$2.trim().isNotEmpty);
    return Container(
      key: const Key('reading-recipients-details'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: palette.pane,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 11, color: palette.mutedText),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      parseRecipientList(value).join(', '),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _timestamp(BuildContext context) {
    return Text(
      widget.message.time,
      maxLines: 1,
      style: TextStyle(
        fontSize: 11,
        color: MaicentaPalette.of(context).mutedText,
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final l10n = context.l10n;
    if (widget.message.draft) {
      return FilledButton.icon(
        key: const Key('reading-edit-draft'),
        onPressed: widget.onEditDraft,
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: Text(l10n.messageEditDraft, maxLines: 1, softWrap: false),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const Key('reading-reply'),
          tooltip: l10n.messageReply,
          onPressed: widget.onReply,
          icon: const Icon(Icons.reply, size: 19),
        ),
        PopupMenuButton<String>(
          tooltip: l10n.readingMoreActions,
          icon: const Icon(Icons.more_horiz, size: 19),
          onSelected: (value) {
            if (value == 'forward') widget.onForward();
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'forward', child: Text(l10n.messageForward)),
          ],
        ),
      ],
    );
  }

  Widget _identity(BuildContext context) {
    return Row(
      children: [
        _avatar(context),
        const SizedBox(width: 11),
        Expanded(child: _senderDetails(context)),
        const SizedBox(width: 8),
        _timestamp(context),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headerLayout(context),
        if (!widget.message.draft)
          ExpandableSection(
            expanded: showRecipients,
            child: _recipientDetails(context),
          ),
      ],
    );
  }

  Widget _headerLayout(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 440) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _identity(context),
              const SizedBox(height: 8),
              _actions(context),
            ],
          );
        }
        return Row(
          children: [
            _avatar(context),
            const SizedBox(width: 11),
            Expanded(child: _senderDetails(context)),
            const SizedBox(width: 8),
            _timestamp(context),
            const SizedBox(width: 8),
            _actions(context),
          ],
        );
      },
    );
  }
}

class StatusBar extends StatelessWidget {
  const StatusBar({
    super.key,
    required this.module,
    this.summary = '',
    required this.itemCount,
    required this.unreadCount,
    required this.pendingMailOperations,
    this.synchronizing = false,
    this.catalogMessagesRemaining = 0,
    this.offlineItemsRemaining = 0,
    required this.offlineMode,
    this.serverReach = ServerReach.reachable,
    required this.zoom,
  });

  final WorkspaceModule module;

  /// Text shown for the non-mail modules.
  final String summary;
  final int itemCount;
  final int unreadCount;
  final int pendingMailOperations;

  /// Whether an account synchronization pass is running right now.
  final bool synchronizing;

  /// Catalogue entries the running synchronization still has to fetch.
  final int catalogMessagesRemaining;

  /// Message texts and attachments still to download for offline use.
  final int offlineItemsRemaining;
  final bool offlineMode;

  /// How the accounts' servers can be reached.
  final ServerReach serverReach;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final disconnected = !offlineMode && serverReach != ServerReach.reachable;
    final label = switch (module) {
      WorkspaceModule.mail =>
        pendingMailOperations == 0
            ? l10n.statusMailCounts(itemCount, unreadCount)
            : l10n.statusMailCountsPending(
                itemCount,
                unreadCount,
                pendingMailOperations,
              ),
      WorkspaceModule.calendar ||
      WorkspaceModule.tasks ||
      WorkspaceModule.contacts => summary,
    };
    final syncStatus = synchronizing
        ? catalogMessagesRemaining > 0
              ? l10n.statusSyncRemaining(catalogMessagesRemaining)
              : offlineItemsRemaining > 0
              ? l10n.statusOfflineDownloadRemaining(offlineItemsRemaining)
              : l10n.statusSyncRunning
        : offlineMode || disconnected
        ? l10n.statusOfflineLocalData
        : l10n.statusAllFoldersAvailable;
    final primaryStatus = module == WorkspaceModule.mail
        ? '$label   |   $syncStatus'
        : label;
    return Container(
      key: const Key('classic-status-bar'),
      height: 23,
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).subtle,
        border: Border(
          top: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          if (module == WorkspaceModule.mail && synchronizing) ...[
            SizedBox.square(
              key: const Key('status-sync-indicator'),
              dimension: 10,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: MaicentaPalette.of(context).mutedText,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              primaryStatus,
              key: const Key('status-primary-text'),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: TextStyle(
                fontSize: 10,
                color: MaicentaPalette.of(context).mutedText,
              ),
            ),
          ),
          if (module == WorkspaceModule.mail)
            Text(
              l10n.statusZoom((zoom * 100).round()),
              style: TextStyle(
                fontSize: 10,
                color: MaicentaPalette.of(context).mutedText,
              ),
            ),
          const _StatusDivider(),
          AnimatedSwitcher(
            layoutBuilder: Motion.switcherLayout,
            duration: const Duration(milliseconds: 250),
            child: disconnected
                ? Tooltip(
                    key: const Key('status-disconnected'),
                    message: serverReach == ServerReach.intercepted
                        ? l10n.connectionInterceptedMessage
                        : l10n.connectionMissingMessage,
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: _mode(
                      context,
                      Icons.cloud_off_outlined,
                      l10n.statusDisconnected,
                    ),
                  )
                : KeyedSubtree(
                    key: const Key('status-mode'),
                    child: _mode(
                      context,
                      Icons.lock_outline,
                      offlineMode
                          ? l10n.statusLocalOfflineMode
                          : l10n.statusLocalOnlineMode,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _mode(BuildContext context, IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 12, color: MaicentaPalette.of(context).mutedText),
      const SizedBox(width: 4),
      Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: MaicentaPalette.of(context).mutedText,
        ),
      ),
    ],
  );
}

class _StatusDivider extends StatelessWidget {
  const _StatusDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: VerticalDivider(width: 1, indent: 4, endIndent: 4),
    );
  }
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.take(2).map((part) => part[0].toUpperCase()).join();
}

String prefixedSubject(String subject, String prefix) {
  final normalized = subject.trimLeft();
  if (normalized.toLowerCase().startsWith(prefix.toLowerCase())) {
    return normalized;
  }
  return '$prefix $normalized';
}

List<ComposeSender> composeSenders(List<MailAccountConfig> accounts) {
  if (accounts.isEmpty) {
    return [
      ComposeSender(
        accountId: 'personal',
        address: 'demo@maicenta.local',
        label: appL10n.mailPersonalAccountSender('demo@maicenta.local'),
      ),
    ];
  }
  return [
    for (final account in accounts)
      for (final identity in account.senderIdentities)
        ComposeSender(
          accountId: account.id,
          address: identity.address,
          label: identity.label,
        ),
  ];
}

/// Picks the address a reply should come from: the alias (or primary
/// address) of [account] that the original message was sent to. Returns an
/// empty string when none matches so the composer uses the primary address.
String replySenderAddress(MailAccountConfig? account, DemoMessage message) {
  if (account == null || account.aliases.isEmpty) return '';
  final recipients = [
    ...parseRecipientList(message.toRecipients),
    ...parseRecipientList(message.ccRecipients),
  ].map(recipientAddress);
  for (final recipient in recipients) {
    final identity = account.senderFor(recipient);
    if (identity != null) return identity.address;
  }
  return '';
}

/// A short list of a received message's recipients for its header: the
/// account's own addresses first as "me (address)", then names, at most two
/// and the number of the others.
String recipientSummary(
  AppLocalizations l10n,
  DemoMessage message,
  MailAccountConfig? account,
) {
  final recipients = [
    ...parseRecipientList(message.toRecipients),
    ...parseRecipientList(message.ccRecipients),
  ];
  bool isOwn(String recipient) =>
      account?.senderFor(recipientAddress(recipient)) != null;
  if (recipients.isEmpty) {
    return account == null
        ? l10n.readingRecipientsUnknown
        : l10n.readingRecipientMe(account.email);
  }
  final ordered = [
    ...recipients.where(isOwn),
    ...recipients.where((recipient) => !isOwn(recipient)),
  ];
  String label(String recipient) {
    final address = recipientAddress(recipient);
    if (isOwn(recipient)) return l10n.readingRecipientMe(address);
    final name = recipientName(recipient);
    return name.isEmpty ? address : name;
  }

  final shown = ordered.take(2).map(label).join(', ');
  final others = ordered.length - 2;
  return others > 0 ? '$shown +$others' : shown;
}

/// What a reply or forward says about the original [message] above its text:
/// sender, date, recipients and subject, as far as they are known. Blind
/// copies are left out; they are not for others to see.
List<({String label, String value})> _quoteHeader(DemoMessage message) {
  final l10n = appL10n;
  final sender = message.sender.trim();
  final received = message.receivedAtMs == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(message.receivedAtMs!);
  return [
    (
      label: l10n.readingAddressFrom,
      value: sender.isEmpty || sender == message.email
          ? message.email
          : '$sender <${message.email}>',
    ),
    (
      label: l10n.messageQuoteDate,
      value: received == null
          ? ''
          : '${formatLongDate(received)}, ${formatClock(received)}',
    ),
    (label: l10n.readingAddressTo, value: message.toRecipients.trim()),
    (label: l10n.readingAddressCc, value: message.ccRecipients.trim()),
    (label: l10n.messageQuoteSubject, value: message.subject),
  ].where((line) => line.value.isNotEmpty).toList();
}

/// The formatted text of [message] for the composer; `null` if its plain
/// text serves better. Its images and [attachments] together stay within
/// what a message can carry.
ComposeContent? messageContent(
  DemoMessage message, {
  List<ComposeAttachment> attachments = const [],
}) => htmlToQuillDelta(
  message.body,
  maxImageBytes:
      maxComposeTotalBytes -
      attachments.fold<int>(0, (sum, attachment) => sum + attachment.size),
);

/// Like [quotedMessage], keeping the formatting and images of the message;
/// `null` if it has none.
({String deltaJson, bool simplified})? quotedMessageDelta(
  DemoMessage message, {
  List<ComposeAttachment> attachments = const [],
}) {
  final content = messageContent(message, attachments: attachments);
  if (content == null) return null;
  return (
    deltaJson: jsonEncode([
      {'insert': '\n\n${appL10n.messageQuoteTitle}\n'},
      for (final (:label, :value) in _quoteHeader(message)) ...[
        {
          'insert': '$label:',
          'attributes': {'bold': true},
        },
        {'insert': ' $value\n'},
      ],
      {'insert': '\n'},
      ...content.operations,
    ]),
    simplified: content.simplified,
  );
}

String quotedMessage(DemoMessage message) {
  final header = [
    appL10n.messageQuoteTitle,
    for (final (:label, :value) in _quoteHeader(message)) '$label: $value',
  ].join('\n');
  final text = quoteText(
    plainText: message.plainText,
    html: message.body,
    preview: message.preview,
  );
  return '\n\n$header\n\n$text\n';
}

Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  required String label,
  String initialValue = '',
}) async {
  var value = initialValue;
  return showMaicentaDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        key: const Key('prompt-input'),
        initialValue: initialValue,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onChanged: (updated) => value = updated,
        onFieldSubmitted: (submitted) => closeDialog(dialogContext, submitted),
      ),
      actions: [
        TextButton(
          onPressed: () => closeDialog(dialogContext),
          child: Text(dialogContext.l10n.mailPromptCancel),
        ),
        FilledButton(
          onPressed: () => closeDialog(dialogContext, value),
          child: Text(dialogContext.l10n.mailPromptSave),
        ),
      ],
    ),
  );
}

String folderDisplayName(
  BuildContext context,
  List<MailFolder> folders,
  String selectedId, {
  List<MailAccountConfig> accounts = const [],
}) {
  final localizations = context.l10n;
  if (selectedId.startsWith(largestMessagesFolderPrefix)) {
    final accountId = selectedId.substring(largestMessagesFolderPrefix.length);
    final account = accounts
        .where((entry) => entry.id == accountId)
        .firstOrNull;
    return localizations.largestMessagesTitle(
      account?.displayName ?? accountId,
    );
  }
  if (selectedId == 'virtual.flagged') return localizations.virtualFlagged;
  if (selectedId == 'virtual.unread') return localizations.virtualUnread;
  if (selectedId == allInboxesFolderId) return localizations.allInboxes;
  for (final folder in folders) {
    if (folder.id == selectedId) return mailboxDisplayName(context, folder);
  }
  return localizations.mailboxInbox;
}

/// Account and folder of [message], for lists that mix folders.
MessageOrigin messageOrigin(
  BuildContext context,
  DemoMessage message,
  List<MailFolder> folders,
  Map<String, String> accountLabels,
) {
  final folder = folders
      .where((folder) => folder.id == message.mailboxId)
      .firstOrNull;
  return MessageOrigin(
    account: accountLabels[message.accountId] ?? message.accountId,
    folder: folder == null ? null : mailboxDisplayName(context, folder),
    icon: folderIcon(folder?.role ?? ''),
  );
}

/// Whether unread mail in [folder] waits to be read. Drafts, deleted mail
/// and junk do not; server views like Gmail's All Mail repeat mail that
/// other folders already count.
bool countsAsUnreadMail(MailFolder folder) =>
    !const {'drafts', 'trash', 'junk', 'aggregate'}.contains(folder.role);

/// Unread mails in [folders], for the badge of a view that combines them.
int unreadCountOf(Iterable<MailFolder> folders) =>
    folders.fold(0, (count, folder) => count + folder.unreadCount);

IconData folderIcon(String role) {
  return switch (role) {
    'inbox' => Icons.inbox_outlined,
    'drafts' => Icons.edit_note_outlined,
    'sent' => Icons.send_outlined,
    'archive' => Icons.archive_outlined,
    'trash' => Icons.delete_outline,
    'junk' => Icons.report_gmailerrorred_outlined,
    _ => Icons.folder_outlined,
  };
}

/// Sorts [list] by [compare], keeping the order of equal elements.
void sortStably<T>(List<T> list, int Function(T, T) compare) {
  final positions = Map<T, int>.identity()
    ..addEntries(list.indexed.map((entry) => MapEntry(entry.$2, entry.$1)));
  list.sort((left, right) {
    final order = compare(left, right);
    return order != 0 ? order : positions[left]!.compareTo(positions[right]!);
  });
}

String mailSortLabel(BuildContext context, MailSort sort) {
  final l10n = context.l10n;
  return switch (sort) {
    MailSort.relevance => l10n.shellSortRelevance,
    MailSort.received => l10n.shellSortReceived,
    MailSort.size => l10n.shellSortSize,
    MailSort.sender => l10n.shellSortSender,
    MailSort.subject => l10n.shellSortSubject,
  };
}

/// The current sort order of the message list, opening a menu to change it.
class _SortMenu extends StatelessWidget {
  const _SortMenu({
    required this.sort,
    required this.sortChoices,
    required this.onChanged,
  });

  final MailSort sort;
  final List<MailSort> sortChoices;
  final ValueChanged<MailSort>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = MaicentaPalette.of(context).mutedText;
    final onChanged = this.onChanged;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          sort == MailSort.size ? Icons.data_usage_outlined : Icons.sort,
          size: 13,
          color: muted,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: AnimatedSwitcher(
            layoutBuilder: Motion.switcherLayout,
            duration: Motion.of(context, Motion.medium),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: Text(
              onChanged == null
                  ? l10n.shellSortSize
                  : mailSortLabel(context, sort),
              key: ValueKey(onChanged == null ? MailSort.size : sort),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: muted),
            ),
          ),
        ),
      ],
    );
    if (onChanged == null) return label;
    return PopupMenuButton<MailSort>(
      key: const Key('mail-sort'),
      tooltip: l10n.messageSortMenu,
      initialValue: sort,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final value in sortChoices)
          CheckedPopupMenuItem(
            key: Key('mail-sort-${value.name}'),
            value: value,
            checked: value == sort,
            child: Text(mailSortLabel(context, value)),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: label,
      ),
    );
  }
}

/// A message's size on the server, tinted for the largest ones.
class MessageSizeBadge extends StatelessWidget {
  const MessageSizeBadge({super.key, required this.sizeBytes});

  final int? sizeBytes;

  static const _large = 10 * 1024 * 1024;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final size = sizeBytes;
    final large = size != null && size >= _large;
    final text = size == null ? '–' : formatFileSize(size);
    return Tooltip(
      message: size == null
          ? l10n.messageSizeUnknown
          : l10n.messageSizeTooltip(text),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.medium),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: large ? palette.dangerTint : palette.pane,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: palette.border),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: large ? FontWeight.w600 : FontWeight.normal,
            color: large
                ? Theme.of(context).colorScheme.error
                : palette.mutedText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// The choice of where to search, joined to the left of the search field.
class SearchScopeButton extends StatelessWidget {
  const SearchScopeButton({
    super.key,
    required this.scope,
    required this.onSelected,
    this.compact = false,
  });

  final SearchScope scope;
  final ValueChanged<SearchScope> onSelected;

  /// Shows only the symbol of the scope; its tooltip names it.
  final bool compact;

  static String label(AppLocalizations l10n, SearchScope scope) =>
      switch (scope) {
        SearchScope.currentFolder => l10n.searchScopeCurrentFolder,
        SearchScope.subfolders => l10n.searchScopeSubfolders,
        SearchScope.currentMailbox => l10n.searchScopeCurrentMailbox,
        SearchScope.allMailboxes => l10n.searchScopeAllMailboxes,
      };

  static String description(AppLocalizations l10n, SearchScope scope) =>
      switch (scope) {
        SearchScope.currentFolder => l10n.searchScopeCurrentFolderHint,
        SearchScope.subfolders => l10n.searchScopeSubfoldersHint,
        SearchScope.currentMailbox => l10n.searchScopeCurrentMailboxHint,
        SearchScope.allMailboxes => l10n.searchScopeAllMailboxesHint,
      };

  static IconData icon(SearchScope scope) => switch (scope) {
    SearchScope.currentFolder => Icons.folder_outlined,
    SearchScope.subfolders => Icons.account_tree_outlined,
    SearchScope.currentMailbox => Icons.inbox_outlined,
    SearchScope.allMailboxes => Icons.all_inbox_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final colors = Theme.of(context).colorScheme;
    return PopupMenuButton<SearchScope>(
      key: const Key('search-scope'),
      tooltip: l10n.searchScopeTooltip(label(l10n, scope)),
      initialValue: scope,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final option in SearchScope.values)
          PopupMenuItem(
            key: Key('search-scope-${option.name}'),
            value: option,
            child: Row(
              children: [
                Icon(icon(option), size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label(l10n, option)),
                      Text(
                        description(l10n, option),
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedOpacity(
                  opacity: option == scope ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: const Icon(
                    Icons.check,
                    size: 16,
                    color: MaicentaApp.primaryBlue,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 31,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: palette.input,
          border: Border(
            top: BorderSide(color: palette.border),
            bottom: BorderSide(color: palette.border),
            left: BorderSide(color: palette.border),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon(scope), size: 15, color: colors.onSurface),
            if (!compact) ...[
              const SizedBox(width: 6),
              AnimatedSwitcher(
                layoutBuilder: Motion.switcherLayout,
                duration: const Duration(milliseconds: 150),
                child: Text(
                  label(l10n, scope),
                  key: ValueKey(scope),
                  style: TextStyle(fontSize: 12, color: colors.onSurface),
                ),
              ),
            ],
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 18, color: colors.onSurface),
          ],
        ),
      ),
    );
  }
}
