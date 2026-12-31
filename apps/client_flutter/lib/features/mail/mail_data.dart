import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable, visibleForTesting;

import '../../l10n/l10n.dart';
import '../../src/rust/api/mail_rules.dart' as rust_rules;
import '../../src/rust/api/workspace.dart' as rust;
import '../compose/compose_images.dart';
import '../compose/recipient_suggestions.dart';
import 'advanced_search.dart';
import 'mail_rules.dart';
import '../workspace/german_dates.dart';
import '../workspace/workspace_items.dart';
import 'oauth_service.dart';
import '../workspace/spaces.dart';

export '../workspace/workspace_items.dart';
export 'mail_rules.dart';

class MailFolder {
  const MailFolder({
    required this.id,
    this.accountId = 'personal',
    required this.displayName,
    required this.role,
    required this.unreadCount,
    required this.totalCount,
  });

  final String id;
  final String accountId;
  final String displayName;
  final String role;
  final int unreadCount;
  final int totalCount;

  MailFolder copyWith({
    String? displayName,
    int? unreadCount,
    int? totalCount,
  }) {
    return MailFolder(
      id: id,
      accountId: accountId,
      displayName: displayName ?? this.displayName,
      role: role,
      unreadCount: unreadCount ?? this.unreadCount,
      totalCount: totalCount ?? this.totalCount,
    );
  }
}

/// Message data required by the current prototype interface.
///
/// This view model deliberately does not contain provider- or database-specific
/// types. `body` contains HTML sanitized by the Rust core. Plain-text messages
/// are escaped and wrapped as safe HTML before crossing the bridge.
class DemoMessage {
  const DemoMessage({
    required this.id,
    this.accountId = 'personal',
    required this.mailboxId,
    required this.sender,
    required this.email,
    required this.subject,
    required this.preview,
    required this.body,
    this.plainText = '',
    required this.time,
    this.unread = false,
    this.flagged = false,
    this.answered = false,
    this.forwarded = false,
    this.hasAttachment = false,
    this.attachments = const [],
    this.draft = false,
    this.editableDraft = false,
    this.draftSynchronized = false,
    this.draftTo = '',
    this.draftCc = '',
    this.draftBcc = '',
    this.toRecipients = '',
    this.ccRecipients = '',
    this.bccRecipients = '',
    this.editorDeltaJson = '',
    this.sizeBytes,
    this.receivedAtMs,
    this.loadedOutOfOrder = false,
    this.contentComplete = false,
  });

  final String id;
  final String accountId;
  final String mailboxId;
  final String sender;
  final String email;
  final String subject;
  final String preview;
  final String body;
  final String plainText;
  final String time;
  final bool unread;
  final bool flagged;

  /// The user replied to this message.
  final bool answered;

  /// The user forwarded this message.
  final bool forwarded;
  final bool hasAttachment;
  final List<MailAttachmentData> attachments;
  final bool draft;
  final bool editableDraft;
  final bool draftSynchronized;
  final String draftTo;
  final String draftCc;
  final String draftBcc;
  final String toRecipients;
  final String ccRecipients;
  final String bccRecipients;
  final String editorDeltaJson;

  /// Size of the complete message on the server; `null` while unknown.
  final int? sizeBytes;

  /// When the message arrived, in milliseconds since 1970; [time] is its
  /// label. `null` for messages without a known time.
  final int? receivedAtMs;

  /// Loaded because it is unread or flagged, ahead of the date-ordered pages
  /// of its folder; paging through the folder must not count it.
  final bool loadedOutOfOrder;

  /// The text is stored as the server has it: a message that still shows
  /// none has no text, and fetching it again does not help.
  final bool contentComplete;

  DemoMessage copyWith({
    String? mailboxId,
    bool? unread,
    bool? flagged,
    bool? answered,
    bool? forwarded,
    bool? editableDraft,
    bool? draftSynchronized,
    bool? loadedOutOfOrder,
  }) {
    return DemoMessage(
      id: id,
      accountId: accountId,
      mailboxId: mailboxId ?? this.mailboxId,
      sender: sender,
      email: email,
      subject: subject,
      preview: preview,
      body: body,
      plainText: plainText,
      time: time,
      unread: unread ?? this.unread,
      flagged: flagged ?? this.flagged,
      answered: answered ?? this.answered,
      forwarded: forwarded ?? this.forwarded,
      hasAttachment: hasAttachment,
      attachments: attachments,
      draft: draft,
      editableDraft: editableDraft ?? this.editableDraft,
      draftSynchronized: draftSynchronized ?? this.draftSynchronized,
      draftTo: draftTo,
      draftCc: draftCc,
      draftBcc: draftBcc,
      toRecipients: toRecipients,
      ccRecipients: ccRecipients,
      bccRecipients: bccRecipients,
      editorDeltaJson: editorDeltaJson,
      sizeBytes: sizeBytes,
      receivedAtMs: receivedAtMs,
      loadedOutOfOrder: loadedOutOfOrder ?? this.loadedOutOfOrder,
      contentComplete: contentComplete,
    );
  }
}

/// The cached message a reply or forward answers.
class MailAnswer {
  const MailAnswer({required this.messageId, required this.forward});

  final String messageId;

  /// `true` for a forward, `false` for a reply.
  final bool forward;
}

/// What a sent message went out with. Saving its local copy with this lets
/// the next synchronization replace it by the server's copy.
class SentMail {
  const SentMail({
    required this.internetMessageId,
    this.inReplyTo,
    this.references = const [],
    this.notice,
  });

  final String internetMessageId;
  final String? inReplyTo;
  final List<String> references;

  /// A note for the user, such as a sent copy that could not be filed.
  final String? notice;
}

/// Orders messages newest first; messages without a known time come last.
int compareByReceived(DemoMessage left, DemoMessage right) {
  final leftTime = left.receivedAtMs;
  final rightTime = right.receivedAtMs;
  if (leftTime == rightTime) return 0;
  if (leftTime == null) return 1;
  if (rightTime == null) return -1;
  return rightTime.compareTo(leftTime);
}

/// Orders messages largest first; messages of unknown size come last.
int compareBySize(DemoMessage left, DemoMessage right) {
  final leftSize = left.sizeBytes;
  final rightSize = right.sizeBytes;
  if (leftSize == rightSize) return 0;
  if (leftSize == null) return 1;
  if (rightSize == null) return -1;
  return rightSize.compareTo(leftSize);
}

class MailAttachmentData {
  const MailAttachmentData({
    required this.id,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    required this.availableLocally,
  });

  final String id;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final bool availableLocally;
}

/// One additional sender address of an account ("send as" alias).
class MailSenderAlias {
  const MailSenderAlias({required this.address, this.displayName});

  final String address;

  /// Name shown to recipients. `null` uses the account name.
  final String? displayName;

  @override
  bool operator ==(Object other) =>
      other is MailSenderAlias &&
      other.address == address &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(address, displayName);
}

/// A selectable sender in the composer: the primary address or an alias.
class MailSenderIdentity {
  const MailSenderIdentity({
    required this.address,
    required this.displayName,
    this.isPrimary = false,
  });

  final String address;
  final String displayName;
  final bool isPrimary;

  /// `Name <address>` for menus and headers.
  String get label =>
      displayName.trim().isEmpty ? address : '$displayName <$address>';
}

/// How far back an account keeps its mail on this device in full, so it can
/// be read without a connection.
enum OfflineMailPeriod {
  oneMonth('1m'),
  threeMonths('3m'),
  twelveMonths('12m'),
  all('all');

  const OfflineMailPeriod(this.key);

  /// The name the profile stores.
  final String key;

  static OfflineMailPeriod fromKey(String key) => values.firstWhere(
    (period) => period.key == key,
    orElse: () => OfflineMailPeriod.threeMonths,
  );
}

class MailAccountConfig {
  const MailAccountConfig({
    required this.id,
    this.provider = 'imap',
    required this.displayName,
    required this.email,
    required this.imapHost,
    required this.imapPort,
    required this.imapSecurity,
    required this.imapUsername,
    required this.smtpHost,
    required this.smtpPort,
    required this.smtpSecurity,
    required this.smtpUsername,
    this.senderName,
    this.authentication = 'password',
    this.oauthProvider,
    this.aliases = const [],
    this.lastSyncAt,
    this.calendarAccessMissing = false,
    this.offlinePeriod = OfflineMailPeriod.threeMonths,
    this.offlineAttachments = false,
  });

  final String id;

  /// `imap` for the IMAP/SMTP connector or `microsoft_graph` for Exchange
  /// Online through the Microsoft Graph API.
  final String provider;
  final String displayName;
  final String email;
  final String imapHost;
  final int imapPort;
  final String imapSecurity;
  final String imapUsername;
  final String smtpHost;
  final int smtpPort;
  final String smtpSecurity;
  final String smtpUsername;

  /// Name recipients see as the sender. Without one, mail goes out with the
  /// bare address; [displayName] is only the account's label in the app.
  final String? senderName;
  final String authentication;
  final String? oauthProvider;

  /// Send-as aliases the provider allows for this account, in display order.
  final List<MailSenderAlias> aliases;
  final DateTime? lastSyncAt;

  /// A Microsoft account signed in before MAICENTA asked for calendar,
  /// contact, and task access. Signing in again grants it.
  final bool calendarAccessMissing;

  /// How far back the text of every message is kept for offline use.
  final OfflineMailPeriod offlinePeriod;

  /// Whether attachments are kept for offline use as well.
  final bool offlineAttachments;

  /// Microsoft accounts bring their calendars, contacts, and To Do lists.
  bool get bringsCalendars => provider == 'microsoft_graph';

  /// The primary address followed by every alias.
  List<MailSenderIdentity> get senderIdentities => [
    MailSenderIdentity(
      address: email,
      displayName: senderName ?? '',
      isPrimary: true,
    ),
    for (final alias in aliases)
      MailSenderIdentity(
        address: alias.address,
        displayName: alias.displayName ?? senderName ?? '',
      ),
  ];

  /// Resolves `address` to one of this account's senders, ignoring case.
  MailSenderIdentity? senderFor(String address) {
    final normalized = address.trim().toLowerCase();
    for (final identity in senderIdentities) {
      if (identity.address.toLowerCase() == normalized) return identity;
    }
    return null;
  }

  MailAccountConfig copyWith({
    List<MailSenderAlias>? aliases,
    OfflineMailPeriod? offlinePeriod,
    bool? offlineAttachments,
  }) {
    return MailAccountConfig(
      id: id,
      provider: provider,
      displayName: displayName,
      email: email,
      imapHost: imapHost,
      imapPort: imapPort,
      imapSecurity: imapSecurity,
      imapUsername: imapUsername,
      smtpHost: smtpHost,
      smtpPort: smtpPort,
      smtpSecurity: smtpSecurity,
      smtpUsername: smtpUsername,
      senderName: senderName,
      authentication: authentication,
      oauthProvider: oauthProvider,
      aliases: aliases ?? this.aliases,
      lastSyncAt: lastSyncAt,
      calendarAccessMissing: calendarAccessMissing,
      offlinePeriod: offlinePeriod ?? this.offlinePeriod,
      offlineAttachments: offlineAttachments ?? this.offlineAttachments,
    );
  }
}

/// Widths the user dragged the folder pane and the message list to.
class MailPaneWidths {
  const MailPaneWidths({required this.folderPane, required this.messageList});

  final double folderPane;
  final double messageList;
}

class WorkspaceDataSnapshot {
  const WorkspaceDataSnapshot({
    required this.folders,
    this.favoriteFolderIds = const [],
    this.collapsedFolderIds = const [],
    this.folderOrderIds = const [],
    this.accountOrderIds = const [],
    this.darkModeEnabled = false,
    this.paneWidths,
    this.spaces = const [],
    this.activeSpaceId,
    required this.messages,
    required this.calendarEvents,
    required this.tasks,
    required this.contacts,
    required this.mailAccounts,
    this.davAccounts = const [],
    this.collections = const [],
    required this.pendingMailOperations,
    this.syncWarnings = const [],
    this.catalogMessagesRemaining = 0,
    this.mailboxesRemaining = 0,
    this.deltaMailboxesSynchronized = 0,
    this.fullMailboxesReconciled = 0,
    this.qresyncMailboxesSynchronized = 0,
    this.offlineItemsRemaining = 0,
  });

  final List<MailFolder> folders;
  final List<String> favoriteFolderIds;

  /// Folders whose subtree is collapsed in the folder pane.
  final List<String> collapsedFolderIds;

  /// User-defined folder order: listed folders precede unlisted siblings.
  final List<String> folderOrderIds;

  /// User-defined account order, including the local area: listed accounts
  /// precede unlisted ones.
  final List<String> accountOrderIds;
  final bool darkModeEnabled;

  /// `null` keeps the default layout.
  final MailPaneWidths? paneWidths;

  /// User-defined views; see [WorkspaceSpace].
  final List<WorkspaceSpace> spaces;

  /// The space the workspace shows; `null` shows every account.
  final String? activeSpaceId;
  final List<DemoMessage> messages;
  final List<LocalCalendarItem> calendarEvents;
  final List<LocalTaskItem> tasks;
  final List<LocalContactItem> contacts;
  final List<MailAccountConfig> mailAccounts;

  /// Configured CalDAV/CardDAV accounts.
  final List<DavAccountConfig> davAccounts;

  /// Calendars, task lists, and address books of every DAV account.
  final List<WorkspaceCollection> collections;
  final int pendingMailOperations;
  final List<String> syncWarnings;
  final int catalogMessagesRemaining;

  /// Mailboxes a synchronization pass did not reach yet, for example after
  /// the quick first pass of a new account; the next pass continues.
  final int mailboxesRemaining;
  final int deltaMailboxesSynchronized;
  final int fullMailboxesReconciled;
  final int qresyncMailboxesSynchronized;

  /// Message texts and attachments still to download for offline use; only
  /// [MailDataSource.downloadOfflineMail] counts them.
  final int offlineItemsRemaining;
}

class DraftSyncOutcome {
  const DraftSyncOutcome({
    required this.synchronized,
    required this.pending,
    this.warnings = const [],
  });

  final int synchronized;
  final int pending;
  final List<String> warnings;
}

/// Result of synchronizing every CalDAV/CardDAV account.
class DavSyncOutcome {
  const DavSyncOutcome({
    required this.uploaded,
    required this.downloaded,
    required this.removed,
    this.warnings = const [],
    required this.snapshot,
  });

  final int uploaded;
  final int downloaded;
  final int removed;
  final List<String> warnings;
  final WorkspaceDataSnapshot snapshot;
}

class MailboxIdleOutcome {
  const MailboxIdleOutcome({
    required this.idleSupported,
    required this.changed,
  });

  final bool idleSupported;
  final bool changed;
}

/// What a check of one account's inbox found.
class NewMailOutcome {
  const NewMailOutcome({
    this.snapshot,
    this.messagesRemaining = 0,
    this.inboxPending = false,
    this.changesQueued = false,
    this.warnings = const [],
  });

  /// The refreshed profile; `null` when nothing changed.
  final WorkspaceDataSnapshot? snapshot;

  /// Inbox messages still to be catalogued; check again while it shrinks.
  final int messagesRemaining;

  /// Only the folders of a new account were listed so far; check again.
  final bool inboxPending;

  /// Mail rules changed mail that a synchronization has to hand on.
  final bool changesQueued;

  /// Why the check failed or was incomplete.
  final List<String> warnings;
}

/// Source of message view models for the workspace.
/// Outcome of [MailDataSource.emptyFolder].
class EmptiedFolder {
  const EmptiedFolder({required this.removed, required this.kept});

  final int removed;

  /// Messages kept because a change to them still waits for the server.
  final int kept;
}

/// What a search on the mail servers added to the local search.
@immutable
class ServerSearchOutcome {
  const ServerSearchOutcome({this.downloaded = 0, this.remaining = 0});

  /// Matches whose text was downloaded; the local search now finds them.
  final int downloaded;

  /// Further matches whose text is still only on the server.
  final int remaining;

  static const none = ServerSearchOutcome();
}

abstract interface class MailDataSource {
  const MailDataSource();

  List<MailFolder> get folders;
  List<String> get favoriteFolderIds;
  List<String> get collapsedFolderIds;
  List<String> get folderOrderIds;
  List<String> get accountOrderIds;
  bool get darkModeEnabled;

  /// Pane widths saved by the user; `null` keeps the default layout.
  MailPaneWidths? get paneWidths;
  List<WorkspaceSpace> get spaces;
  String? get activeSpaceId;
  List<DemoMessage> get messages;
  List<LocalCalendarItem> get calendarEvents;
  List<LocalTaskItem> get tasks;
  List<LocalContactItem> get contacts;
  List<MailAccountConfig> get mailAccounts;
  List<DavAccountConfig> get davAccounts;
  List<WorkspaceCollection> get collections;
  int get pendingMailOperations;
  bool get isPersistent;
  bool get automaticSynchronizationEnabled;
  Future<MailboxIdleOutcome> waitForMailboxChange(
    String mailboxId, {
    Duration timeout = const Duration(seconds: 110),
  });

  Future<DemoMessage> saveMessage(
    DemoMessage message, {
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> retainedAttachmentIds,
    required String draftTo,
    required String draftCc,
    required String draftBcc,
    required String editorDeltaJson,
    required bool draft,
    SentMail? sentAs,
    List<ComposeInlineImage> inlineImages = const [],
  });

  /// Every cached message of the conversation [messageId] belongs to,
  /// oldest first, limited to [accountIds] when provided.
  Future<List<DemoMessage>> loadConversation(
    String messageId, {
    List<String>? accountIds,
  });

  Future<void> exportAttachment(String attachmentId, String destinationPath);
  Future<void> exportProfile(String destinationPath, String password);
  Future<WorkspaceDataSnapshot> importProfile(
    String sourcePath,
    String password,
  );

  /// Searches all mail, or only the folders [mailboxIds] when given, best
  /// match first, or newest first when [newestFirst] is set.
  Future<List<DemoMessage>> searchMessages(
    String query, {
    bool includeContent = false,
    bool newestFirst = false,
    Set<String>? mailboxIds,
  });

  /// Searches the mail servers for mail whose text is not stored locally
  /// and downloads the texts of the newest hits, so that [searchMessages]
  /// finds them afterwards. A new server search stops the running one.
  Future<ServerSearchOutcome> searchServerMessages(
    String query, {
    Set<String>? mailboxIds,
  });

  /// Stops the running server search, for example when the search is cleared.
  Future<void> cancelServerSearch();

  /// Returns `null` when the exact IMAP UID was removed from the server and
  /// the stale local catalogue entry was deleted as part of the request.
  Future<DemoMessage?> loadMessageContent(DemoMessage message);

  /// Downloads what a server draft still lacks (text, attachments) so it
  /// can be edited here. Returns `null` when the draft is no longer on the
  /// server; throws with a readable reason when it stays read-only.
  Future<DemoMessage?> prepareDraftForEditing(DemoMessage message);
  Future<List<DemoMessage>> loadMailboxMessages(
    String mailboxId, {
    required int offset,
    int limit = 100,
  });

  /// Loads cached messages largest first: of one mailbox when [mailboxId] is
  /// given, otherwise of every mailbox of the account.
  Future<List<DemoMessage>> loadLargestMessages(
    String accountId, {
    String? mailboxId,
    required int offset,
    int limit = 100,
  });

  Future<int> updateMessage(DemoMessage message);
  Future<void> createFolder(MailFolder folder);
  Future<void> renameFolder(MailFolder folder);
  Future<void> deleteFolder(String folderId, String fallbackFolderId);

  /// Permanently removes every message of a folder; on a server account the
  /// next synchronization deletes them there too.
  Future<EmptiedFolder> emptyFolder(String folderId);

  /// Deletes messages for good; server messages are removed there with the
  /// next synchronization. `kept` counts drafts still waiting for the server.
  Future<EmptiedFolder> deleteMessagesPermanently(List<String> messageIds);
  Future<void> saveFavoriteFolders(List<String> folderIds);
  Future<void> saveCollapsedFolders(List<String> folderIds);
  Future<void> saveFolderOrder(List<String> folderIds);
  Future<void> saveAccountOrder(List<String> accountIds);
  Future<void> saveDarkMode(bool enabled);
  Future<void> savePaneWidths(MailPaneWidths widths);
  Future<void> saveSpaces(List<WorkspaceSpace> spaces);
  Future<void> saveActiveSpace(String? spaceId);

  /// The addresses mail went to, for the composer's suggestions. A profile
  /// without any yet starts them from the recipients of its sent mail.
  Future<List<RecipientSuggestion>> loadRecipientSuggestions();

  /// Replaces the stored addresses mail went to.
  Future<void> saveRecipientSuggestions(List<RecipientSuggestion> suggestions);

  /// The mail rules in the order they run.
  Future<List<MailRule>> loadMailRules();

  /// Replaces the complete ordered rule list.
  Future<void> saveMailRules(List<MailRule> rules);

  /// Runs the rules [ruleIds] over every mail in [mailboxId]; a [dryRun]
  /// only counts the mails they apply to.
  Future<MailRuleRunResult> runMailRulesNow(
    String mailboxId,
    List<String> ruleIds, {
    required bool dryRun,
  });
  Future<void> saveCalendarEvent(LocalCalendarItem event);
  Future<void> deleteCalendarEvent(String eventId);
  Future<void> saveTask(LocalTaskItem task);
  Future<void> deleteTask(String taskId);
  Future<void> saveContact(LocalContactItem contact);
  Future<void> deleteContact(String contactId);

  /// Lists the collections a CalDAV/CardDAV server offers for the account
  /// without storing anything.
  Future<List<DiscoveredCollection>> testDavAccount(
    DavAccountConfig account,
    String password,
  );

  /// Stores a CalDAV/CardDAV account and its password; an empty password
  /// keeps the stored one when editing.
  Future<void> saveDavAccount(DavAccountConfig account, String password);
  Future<void> deleteDavAccount(String accountId);
  Future<void> saveCollectionEnabled(String collectionId, bool enabled);
  Future<DavSyncOutcome> synchronizeDavAccounts();
  Future<void> testAccount(MailAccountConfig account, String password);
  Future<void> saveAccount(MailAccountConfig account, String password);
  Future<void> testOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  );
  Future<void> saveOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  );
  Future<WorkspaceDataSnapshot> deleteAccount(String accountId);

  /// Replaces the send-as aliases of an account and returns them as stored.
  Future<List<MailSenderAlias>> saveAccountAliases(
    String accountId,
    List<MailSenderAlias> aliases,
  );
  Future<WorkspaceDataSnapshot> synchronizeAccounts();

  /// Synchronizes only the inbox of [accountId]. It does not wait for a
  /// running synchronization or download; [synchronizeAccounts] leaves the
  /// inboxes to it.
  Future<NewMailOutcome> checkNewMail(String accountId);

  /// Reads the workspace from the profile again, without the servers: for
  /// changes made outside the window, such as those of AI clients.
  Future<WorkspaceDataSnapshot> reloadWorkspace();

  /// Stores how much of an account's mail is kept for offline use.
  Future<void> saveOfflineMailPolicy(
    String accountId,
    OfflineMailPeriod period, {
    required bool attachments,
  });

  /// Downloads the next part of the mail the accounts keep for offline use,
  /// newest first. Call it again while
  /// [WorkspaceDataSnapshot.offlineItemsRemaining] shrinks.
  Future<WorkspaceDataSnapshot> downloadOfflineMail();

  /// Asks a running mail, calendar, or contacts synchronization to stop at
  /// its next safe point: before the next account or IMAP folder.
  void requestSynchronizationStop();

  /// Clears an earlier stop request before a synchronization starts.
  void resetSynchronizationStop();
  Future<DraftSyncOutcome> synchronizeDrafts(String accountId);
  Future<SentMail> sendAccountMessage({
    required String accountId,
    String? fromAddress,
    required List<String> to,
    required List<String> cc,
    required List<String> bcc,
    required String subject,
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> storedAttachmentIds,
    required bool highImportance,
    MailAnswer? answers,
    List<ComposeInlineImage> inlineImages = const [],
  });
}

/// Deterministic local data used while storage and synchronization are built.
class DemoMailDataSource implements MailDataSource {
  const DemoMailDataSource();

  @override
  List<MailFolder> get folders => demoFolders;

  @override
  List<String> get favoriteFolderIds => demoFolders
      .where(
        (folder) => const {'inbox', 'drafts', 'sent'}.contains(folder.role),
      )
      .take(3)
      .map((folder) => folder.id)
      .toList(growable: false);

  @override
  List<String> get collapsedFolderIds => const [];

  @override
  List<String> get folderOrderIds => const [];

  @override
  List<String> get accountOrderIds => const [];

  @override
  bool get darkModeEnabled => false;

  @override
  MailPaneWidths? get paneWidths => null;

  @override
  List<WorkspaceSpace> get spaces => const [];

  @override
  String? get activeSpaceId => null;

  @override
  List<DemoMessage> get messages => demoMessages;

  @override
  List<LocalCalendarItem> get calendarEvents => demoCalendarEvents;

  @override
  List<LocalTaskItem> get tasks => demoTasks;

  @override
  List<LocalContactItem> get contacts => demoContacts;

  @override
  List<MailAccountConfig> get mailAccounts => const [];

  @override
  List<DavAccountConfig> get davAccounts => const [];

  @override
  List<WorkspaceCollection> get collections => const [];

  @override
  int get pendingMailOperations => 0;

  @override
  bool get isPersistent => false;

  @override
  bool get automaticSynchronizationEnabled => false;

  @override
  Future<MailboxIdleOutcome> waitForMailboxChange(
    String mailboxId, {
    Duration timeout = const Duration(seconds: 110),
  }) async => const MailboxIdleOutcome(idleSupported: false, changed: false);

  @override
  Future<DemoMessage> saveMessage(
    DemoMessage message, {
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> retainedAttachmentIds,
    required String draftTo,
    required String draftCc,
    required String draftBcc,
    required String editorDeltaJson,
    required bool draft,
    SentMail? sentAs,
    List<ComposeInlineImage> inlineImages = const [],
  }) async => message;

  @override
  Future<List<DemoMessage>> loadConversation(
    String messageId, {
    List<String>? accountIds,
  }) async => const [];

  @override
  Future<void> exportAttachment(
    String attachmentId,
    String destinationPath,
  ) async {}

  @override
  Future<void> exportProfile(String destinationPath, String password) async {}

  @override
  Future<WorkspaceDataSnapshot> importProfile(
    String sourcePath,
    String password,
  ) async {
    return WorkspaceDataSnapshot(
      folders: demoFolders,
      favoriteFolderIds: favoriteFolderIds,
      messages: demoMessages,
      calendarEvents: demoCalendarEvents,
      tasks: demoTasks,
      contacts: demoContacts,
      mailAccounts: const [],
      pendingMailOperations: 0,
    );
  }

  @override
  Future<List<DemoMessage>> searchMessages(
    String query, {
    bool includeContent = false,
    bool newestFirst = false,
    Set<String>? mailboxIds,
  }) async {
    if (query.trim().isEmpty) return const [];
    final search = AdvancedSearch.parse(query);
    return demoMessages
        .where(
          (message) =>
              (mailboxIds == null || mailboxIds.contains(message.mailboxId)) &&
              search.matches(message, includeContent: includeContent),
        )
        .toList(growable: false);
  }

  @override
  Future<ServerSearchOutcome> searchServerMessages(
    String query, {
    Set<String>? mailboxIds,
  }) async => ServerSearchOutcome.none;

  @override
  Future<void> cancelServerSearch() async {}

  @override
  Future<DemoMessage?> loadMessageContent(DemoMessage message) async => message;

  @override
  Future<DemoMessage?> prepareDraftForEditing(DemoMessage message) async =>
      message;

  @override
  Future<List<DemoMessage>> loadMailboxMessages(
    String mailboxId, {
    required int offset,
    int limit = 100,
  }) async {
    return demoMessages
        .where((message) => message.mailboxId == mailboxId)
        .skip(offset)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DemoMessage>> loadLargestMessages(
    String accountId, {
    String? mailboxId,
    required int offset,
    int limit = 100,
  }) async {
    final matching =
        demoMessages
            .where(
              (message) =>
                  message.accountId == accountId &&
                  (mailboxId == null || message.mailboxId == mailboxId),
            )
            .toList()
          ..sort(compareBySize);
    return matching.skip(offset).take(limit).toList(growable: false);
  }

  @override
  Future<int> updateMessage(DemoMessage message) async => 0;

  @override
  Future<void> createFolder(MailFolder folder) async {}

  @override
  Future<void> renameFolder(MailFolder folder) async {}

  @override
  Future<void> deleteFolder(String folderId, String fallbackFolderId) async {}

  @override
  Future<EmptiedFolder> deleteMessagesPermanently(
    List<String> messageIds,
  ) async => EmptiedFolder(removed: messageIds.length, kept: 0);

  @override
  Future<EmptiedFolder> emptyFolder(String folderId) async => EmptiedFolder(
    removed: demoMessages
        .where((message) => message.mailboxId == folderId)
        .length,
    kept: 0,
  );

  @override
  Future<void> saveFavoriteFolders(List<String> folderIds) async {}

  @override
  Future<void> saveCollapsedFolders(List<String> folderIds) async {}

  @override
  Future<void> saveFolderOrder(List<String> folderIds) async {}

  @override
  Future<void> saveAccountOrder(List<String> accountIds) async {}

  @override
  Future<void> saveDarkMode(bool enabled) async {}

  @override
  Future<void> savePaneWidths(MailPaneWidths widths) async {}

  @override
  Future<void> saveSpaces(List<WorkspaceSpace> spaces) async {}

  /// Rules kept for the lifetime of the demo source; the constructor is
  /// const, so they cannot live in a field.
  static final _mailRules = Expando<List<MailRule>>();
  static final _recipientSuggestions = Expando<List<RecipientSuggestion>>();

  @override
  Future<List<RecipientSuggestion>> loadRecipientSuggestions() async => [
    ...?_recipientSuggestions[this],
  ];

  @override
  Future<void> saveRecipientSuggestions(
    List<RecipientSuggestion> suggestions,
  ) async {
    _recipientSuggestions[this] = [...suggestions];
  }

  @override
  Future<List<MailRule>> loadMailRules() async => [...?_mailRules[this]];

  @override
  Future<void> saveMailRules(List<MailRule> rules) async {
    _mailRules[this] = [...rules];
  }

  @override
  Future<MailRuleRunResult> runMailRulesNow(
    String mailboxId,
    List<String> ruleIds, {
    required bool dryRun,
  }) async => const MailRuleRunResult();

  @override
  Future<void> saveActiveSpace(String? spaceId) async {}

  @override
  Future<void> saveCalendarEvent(LocalCalendarItem event) async {}

  @override
  Future<void> deleteCalendarEvent(String eventId) async {}

  @override
  Future<void> saveTask(LocalTaskItem task) async {}

  @override
  Future<void> deleteTask(String taskId) async {}

  @override
  Future<void> saveContact(LocalContactItem contact) async {}

  @override
  Future<void> deleteContact(String contactId) async {}

  @override
  Future<List<DiscoveredCollection>> testDavAccount(
    DavAccountConfig account,
    String password,
  ) async => const [];

  @override
  Future<void> saveDavAccount(
    DavAccountConfig account,
    String password,
  ) async {}

  @override
  Future<void> deleteDavAccount(String accountId) async {}

  @override
  Future<void> saveCollectionEnabled(String collectionId, bool enabled) async {}

  @override
  Future<DavSyncOutcome> synchronizeDavAccounts() async => DavSyncOutcome(
    uploaded: 0,
    downloaded: 0,
    removed: 0,
    snapshot: WorkspaceDataSnapshot(
      folders: folders,
      favoriteFolderIds: favoriteFolderIds,
      messages: messages,
      calendarEvents: calendarEvents,
      tasks: tasks,
      contacts: contacts,
      mailAccounts: mailAccounts,
      pendingMailOperations: 0,
    ),
  );

  @override
  Future<void> testAccount(MailAccountConfig account, String password) async {}

  @override
  Future<void> saveAccount(MailAccountConfig account, String password) async {}

  @override
  Future<void> testOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  ) async {}

  @override
  Future<void> saveOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  ) async {}

  @override
  Future<List<MailSenderAlias>> saveAccountAliases(
    String accountId,
    List<MailSenderAlias> aliases,
  ) async => List.unmodifiable(aliases);

  @override
  Future<WorkspaceDataSnapshot> deleteAccount(String accountId) async {
    return WorkspaceDataSnapshot(
      folders: demoFolders,
      favoriteFolderIds: favoriteFolderIds,
      messages: demoMessages,
      calendarEvents: demoCalendarEvents,
      tasks: demoTasks,
      contacts: demoContacts,
      mailAccounts: const [],
      pendingMailOperations: 0,
      syncWarnings: const [],
    );
  }

  @override
  void requestSynchronizationStop() {}

  @override
  void resetSynchronizationStop() {}

  @override
  Future<void> saveOfflineMailPolicy(
    String accountId,
    OfflineMailPeriod period, {
    required bool attachments,
  }) async {}

  @override
  Future<WorkspaceDataSnapshot> downloadOfflineMail() => synchronizeAccounts();

  @override
  Future<WorkspaceDataSnapshot> reloadWorkspace() => synchronizeAccounts();

  @override
  Future<NewMailOutcome> checkNewMail(String accountId) async =>
      const NewMailOutcome();

  @override
  Future<WorkspaceDataSnapshot> synchronizeAccounts() async {
    return WorkspaceDataSnapshot(
      folders: demoFolders,
      favoriteFolderIds: favoriteFolderIds,
      messages: demoMessages,
      calendarEvents: demoCalendarEvents,
      tasks: demoTasks,
      contacts: demoContacts,
      mailAccounts: const [],
      pendingMailOperations: 0,
      syncWarnings: const [],
    );
  }

  @override
  Future<DraftSyncOutcome> synchronizeDrafts(String accountId) async {
    return const DraftSyncOutcome(synchronized: 0, pending: 0);
  }

  @override
  Future<SentMail> sendAccountMessage({
    required String accountId,
    String? fromAddress,
    required List<String> to,
    required List<String> cc,
    required List<String> bcc,
    required String subject,
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> storedAttachmentIds,
    required bool highImportance,
    MailAnswer? answers,
    List<ComposeInlineImage> inlineImages = const [],
  }) async => SentMail(
    internetMessageId:
        '<demo.${DateTime.now().microsecondsSinceEpoch}@maicenta.local>',
  );
}

class RustMailDataSource implements MailDataSource {
  const RustMailDataSource._({
    required this.databasePath,
    required this.folders,
    required this.favoriteFolderIds,
    required this.collapsedFolderIds,
    required this.folderOrderIds,
    required this.accountOrderIds,
    required this.darkModeEnabled,
    required this.paneWidths,
    required this.spaces,
    required this.activeSpaceId,
    required this.messages,
    required this.calendarEvents,
    required this.tasks,
    required this.contacts,
    required this.mailAccounts,
    required this.davAccounts,
    required this.collections,
    required this.pendingMailOperations,
  });

  static Future<RustMailDataSource> open(String databasePath) async {
    final snapshot = await rust.openWorkspace(databasePath: databasePath);
    final data = _workspaceData(snapshot);
    return RustMailDataSource._(
      databasePath: databasePath,
      folders: data.folders,
      favoriteFolderIds: data.favoriteFolderIds,
      collapsedFolderIds: data.collapsedFolderIds,
      folderOrderIds: data.folderOrderIds,
      accountOrderIds: data.accountOrderIds,
      darkModeEnabled: data.darkModeEnabled,
      paneWidths: data.paneWidths,
      spaces: data.spaces,
      activeSpaceId: data.activeSpaceId,
      messages: data.messages,
      calendarEvents: data.calendarEvents,
      tasks: data.tasks,
      contacts: data.contacts,
      mailAccounts: data.mailAccounts,
      davAccounts: data.davAccounts,
      collections: data.collections,
      pendingMailOperations: data.pendingMailOperations,
    );
  }

  @override
  final List<MailFolder> folders;

  @override
  final List<String> favoriteFolderIds;

  @override
  final List<String> collapsedFolderIds;

  @override
  final List<String> folderOrderIds;

  @override
  final List<String> accountOrderIds;

  @override
  final bool darkModeEnabled;

  @override
  final MailPaneWidths? paneWidths;

  @override
  final List<WorkspaceSpace> spaces;

  @override
  final String? activeSpaceId;

  @override
  final List<DemoMessage> messages;

  @override
  final List<LocalCalendarItem> calendarEvents;

  @override
  final List<LocalTaskItem> tasks;

  @override
  final List<LocalContactItem> contacts;

  @override
  final List<MailAccountConfig> mailAccounts;

  @override
  final List<DavAccountConfig> davAccounts;

  @override
  final List<WorkspaceCollection> collections;

  @override
  final int pendingMailOperations;

  final String databasePath;

  @override
  bool get isPersistent => true;

  @override
  bool get automaticSynchronizationEnabled => true;

  @override
  Future<MailboxIdleOutcome> waitForMailboxChange(
    String mailboxId, {
    Duration timeout = const Duration(seconds: 110),
  }) async {
    final result = await rust.waitForMailboxIdleChange(
      databasePath: databasePath,
      mailboxId: mailboxId,
      timeoutSeconds: timeout.inSeconds,
    );
    return MailboxIdleOutcome(
      idleSupported: result.idleSupported,
      changed: result.changed,
    );
  }

  @override
  Future<DemoMessage> saveMessage(
    DemoMessage message, {
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> retainedAttachmentIds,
    required String draftTo,
    required String draftCc,
    required String draftBcc,
    required String editorDeltaJson,
    required bool draft,
    SentMail? sentAs,
    List<ComposeInlineImage> inlineImages = const [],
  }) async {
    final saved = await rust.saveLocalMessage(
      databasePath: databasePath,
      input: rust.LocalMessageInput(
        id: message.id,
        accountId: message.accountId,
        mailboxId: message.mailboxId,
        sender: message.sender,
        email: message.email,
        subject: message.subject,
        preview: message.preview,
        plainText: plainText,
        htmlText: htmlText,
        attachmentPaths: attachmentPaths,
        retainedAttachmentIds: retainedAttachmentIds,
        draftTo: draftTo,
        draftCc: draftCc,
        draftBcc: draftBcc,
        editorDeltaJson: editorDeltaJson,
        receivedAtMs: DateTime.now().millisecondsSinceEpoch,
        unread: message.unread,
        flagged: message.flagged,
        draft: draft,
        hasAttachment: message.hasAttachment,
        sentAs: sentAs == null
            ? null
            : rust.SentMessageDto(
                internetMessageId: sentAs.internetMessageId,
                inReplyTo: sentAs.inReplyTo,
                references: sentAs.references,
                notice: sentAs.notice,
              ),
        inlineImages: [
          for (final image in inlineImages)
            rust.InlineImageInput(
              contentId: image.contentId,
              contentType: image.contentType,
              data: image.bytes,
            ),
        ],
      ),
    );
    return _messageData(saved);
  }

  @override
  Future<List<DemoMessage>> loadConversation(
    String messageId, {
    List<String>? accountIds,
  }) async {
    final messages = await rust.loadConversation(
      databasePath: databasePath,
      messageId: messageId,
      accountIds: accountIds,
    );
    return messages.map(_messageData).toList(growable: false);
  }

  @override
  Future<void> exportAttachment(String attachmentId, String destinationPath) {
    return rust.exportAttachment(
      databasePath: databasePath,
      attachmentId: attachmentId,
      destinationPath: destinationPath,
    );
  }

  @override
  Future<void> exportProfile(String destinationPath, String password) {
    return rust.exportProfile(
      databasePath: databasePath,
      destinationPath: destinationPath,
      password: password,
    );
  }

  @override
  Future<WorkspaceDataSnapshot> importProfile(
    String sourcePath,
    String password,
  ) async {
    final snapshot = await rust.importProfile(
      databasePath: databasePath,
      sourcePath: sourcePath,
      password: password,
    );
    return _workspaceData(snapshot);
  }

  @override
  Future<List<DemoMessage>> searchMessages(
    String query, {
    bool includeContent = false,
    bool newestFirst = false,
    Set<String>? mailboxIds,
  }) async {
    // The Rust bridge uses an empty vector for an unrestricted search. An
    // explicitly empty selection (e.g. a space without mail folders) must
    // never turn into a profile-wide query.
    if (mailboxIds?.isEmpty ?? false) return const [];
    final results = await rust.searchProfileMessages(
      databasePath: databasePath,
      query: query,
      includeContent: includeContent,
      newestFirst: newestFirst,
      utcOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
      limit: 100,
      mailboxIds: mailboxIds?.toList() ?? const [],
    );
    return results.map(_messageData).toList(growable: false);
  }

  @override
  Future<ServerSearchOutcome> searchServerMessages(
    String query, {
    Set<String>? mailboxIds,
  }) async {
    if (mailboxIds?.isEmpty ?? false) return ServerSearchOutcome.none;
    final report = await rust.searchServerMessages(
      databasePath: databasePath,
      query: query,
      utcOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
      mailboxIds: mailboxIds?.toList() ?? const [],
    );
    return ServerSearchOutcome(
      downloaded: report.downloaded,
      remaining: report.remaining,
    );
  }

  @override
  Future<void> cancelServerSearch() => rust.cancelServerSearch();

  @override
  Future<DemoMessage?> loadMessageContent(DemoMessage message) async {
    final loaded = await rust.loadRemoteMessageContent(
      databasePath: databasePath,
      messageId: message.id,
    );
    return loaded == null ? null : _messageData(loaded);
  }

  @override
  Future<DemoMessage?> prepareDraftForEditing(DemoMessage message) async {
    final prepared = await rust.prepareDraftForEditing(
      databasePath: databasePath,
      messageId: message.id,
    );
    return prepared == null ? null : _messageData(prepared);
  }

  @override
  Future<List<DemoMessage>> loadMailboxMessages(
    String mailboxId, {
    required int offset,
    int limit = 100,
  }) async {
    final page = await rust.loadMailboxMessages(
      databasePath: databasePath,
      mailboxId: mailboxId,
      offset: offset,
      limit: limit,
    );
    return page.map(_messageData).toList(growable: false);
  }

  @override
  Future<List<DemoMessage>> loadLargestMessages(
    String accountId, {
    String? mailboxId,
    required int offset,
    int limit = 100,
  }) async {
    final page = await rust.loadLargestMessages(
      databasePath: databasePath,
      accountId: accountId,
      mailboxId: mailboxId,
      offset: offset,
      limit: limit,
    );
    return page.map(_messageData).toList(growable: false);
  }

  @override
  Future<int> updateMessage(DemoMessage message) {
    return rust.updateLocalMessage(
      databasePath: databasePath,
      messageId: message.id,
      mailboxId: message.mailboxId,
      unread: message.unread,
      flagged: message.flagged,
    );
  }

  @override
  Future<void> createFolder(MailFolder folder) {
    return rust.createLocalMailbox(
      databasePath: databasePath,
      mailboxId: folder.id,
      displayName: folder.displayName,
    );
  }

  @override
  Future<void> renameFolder(MailFolder folder) {
    return rust.renameLocalMailbox(
      databasePath: databasePath,
      mailboxId: folder.id,
      displayName: folder.displayName,
    );
  }

  @override
  Future<void> deleteFolder(String folderId, String fallbackFolderId) {
    return rust.deleteLocalMailbox(
      databasePath: databasePath,
      mailboxId: folderId,
      fallbackMailboxId: fallbackFolderId,
    );
  }

  @override
  Future<EmptiedFolder> emptyFolder(String folderId) async {
    final emptied = await rust.emptyMailbox(
      databasePath: databasePath,
      mailboxId: folderId,
    );
    return EmptiedFolder(removed: emptied.removed, kept: emptied.kept);
  }

  @override
  Future<EmptiedFolder> deleteMessagesPermanently(
    List<String> messageIds,
  ) async {
    final deleted = await rust.deleteMessagesPermanently(
      databasePath: databasePath,
      messageIds: messageIds,
    );
    return EmptiedFolder(removed: deleted.removed, kept: deleted.kept);
  }

  @override
  Future<void> saveSpaces(List<WorkspaceSpace> spaces) {
    return rust.saveSpaces(
      databasePath: databasePath,
      spaces: [
        for (final space in spaces)
          rust.SpaceDto(
            id: space.id,
            name: space.name,
            color: space.color,
            accountIds: space.accountIds,
          ),
      ],
    );
  }

  @override
  Future<void> saveActiveSpace(String? spaceId) {
    return rust.saveActiveSpace(databasePath: databasePath, spaceId: spaceId);
  }

  @override
  Future<List<RecipientSuggestion>> loadRecipientSuggestions() async {
    final stored = await rust.loadRecipientSuggestions(
      databasePath: databasePath,
    );
    if (stored != null) return decodeRecipientSuggestions(stored);
    final sent = await rust.loadSentRecipients(
      databasePath: databasePath,
      limit: sentMailsForRecipientSuggestions,
    );
    final suggestions = rememberSentRecipients([
      for (final mail in sent)
        (recipients: mail.recipients, sentAtMs: mail.sentAtMs.toInt()),
    ]);
    await saveRecipientSuggestions(suggestions);
    return suggestions;
  }

  @override
  Future<void> saveRecipientSuggestions(List<RecipientSuggestion> suggestions) {
    return rust.saveRecipientSuggestions(
      databasePath: databasePath,
      value: encodeRecipientSuggestions(suggestions),
    );
  }

  @override
  Future<List<MailRule>> loadMailRules() async {
    final rules = await rust_rules.loadMailRules(databasePath: databasePath);
    return [for (final rule in rules) _ruleFromDto(rule)];
  }

  @override
  Future<void> saveMailRules(List<MailRule> rules) {
    return rust_rules.saveMailRules(
      databasePath: databasePath,
      rules: [for (final rule in rules) _ruleToDto(rule)],
    );
  }

  @override
  Future<MailRuleRunResult> runMailRulesNow(
    String mailboxId,
    List<String> ruleIds, {
    required bool dryRun,
  }) async {
    final run = await rust_rules.runMailRulesNow(
      databasePath: databasePath,
      mailboxId: mailboxId,
      ruleIds: ruleIds,
      dryRun: dryRun,
    );
    return MailRuleRunResult(
      matched: run.matched,
      changed: run.changed,
      forwarded: run.forwarded,
      warnings: run.warnings,
    );
  }

  @override
  Future<void> saveFavoriteFolders(List<String> folderIds) {
    return rust.saveFavoriteMailboxes(
      databasePath: databasePath,
      mailboxIds: folderIds,
    );
  }

  @override
  Future<void> saveCollapsedFolders(List<String> folderIds) {
    return rust.saveCollapsedMailboxes(
      databasePath: databasePath,
      mailboxIds: folderIds,
    );
  }

  @override
  Future<void> saveFolderOrder(List<String> folderIds) {
    return rust.saveMailboxOrder(
      databasePath: databasePath,
      mailboxIds: folderIds,
    );
  }

  @override
  Future<void> saveAccountOrder(List<String> accountIds) {
    return rust.saveAccountOrder(
      databasePath: databasePath,
      accountIds: accountIds,
    );
  }

  @override
  Future<void> saveDarkMode(bool enabled) {
    return rust.saveDarkMode(databasePath: databasePath, enabled: enabled);
  }

  @override
  Future<void> savePaneWidths(MailPaneWidths widths) {
    return rust.savePaneWidths(
      databasePath: databasePath,
      folderPane: widths.folderPane.round(),
      messageList: widths.messageList.round(),
    );
  }

  @override
  Future<void> saveCalendarEvent(LocalCalendarItem event) {
    return rust.saveLocalCalendarEvent(
      databasePath: databasePath,
      input: rust.LocalCalendarEventInput(
        id: event.id,
        title: event.title,
        startsAtMs: event.startsAt.millisecondsSinceEpoch,
        endsAtMs: event.endsAt.millisecondsSinceEpoch,
        allDay: event.allDay,
        location: event.location,
        description: event.description,
        reminderMinutesBefore: event.reminderMinutesBefore,
        reminderDismissedThroughMs:
            event.reminderDismissedThrough?.millisecondsSinceEpoch,
        recurrence: event.recurrence == null
            ? null
            : rust.RecurrenceDto(
                frequency: event.recurrence!.frequency.key,
                interval: event.recurrence!.interval,
                weekdays: Uint8List.fromList(event.recurrence!.weekdays),
                untilMs: event.recurrence!.until?.millisecondsSinceEpoch,
                count: event.recurrence!.count,
              ),
        exceptionDates: event.exceptionDates,
        collectionId: event.collectionId,
      ),
    );
  }

  @override
  Future<void> deleteCalendarEvent(String eventId) {
    return rust.deleteLocalCalendarEvent(
      databasePath: databasePath,
      eventId: eventId,
    );
  }

  @override
  Future<void> saveTask(LocalTaskItem task) {
    return rust.saveLocalTask(
      databasePath: databasePath,
      input: rust.LocalTaskInput(
        id: task.id,
        title: task.title,
        description: task.description,
        startsAtMs: task.startsAt?.millisecondsSinceEpoch,
        dueAtMs: task.dueAt?.millisecondsSinceEpoch,
        status: task.status.key,
        priority: task.priority.key,
        reminderAtMs: task.reminderAt?.millisecondsSinceEpoch,
        reminderDismissed: task.reminderDismissed,
        completedAtMs: task.completedAt?.millisecondsSinceEpoch,
        categories: task.categories,
        collectionId: task.collectionId,
      ),
    );
  }

  @override
  Future<void> deleteTask(String taskId) {
    return rust.deleteLocalTask(databasePath: databasePath, taskId: taskId);
  }

  @override
  Future<void> saveContact(LocalContactItem contact) {
    return rust.saveLocalContact(
      databasePath: databasePath,
      input: rust.LocalContactInput(
        id: contact.id,
        name: contact.name,
        company: contact.company,
        jobTitle: contact.jobTitle,
        emails: [
          for (final email in contact.emails)
            rust.ContactEmailDto(
              label: email.label.key,
              address: email.address,
            ),
        ],
        phones: [
          for (final phone in contact.phones)
            rust.ContactPhoneDto(label: phone.label.key, number: phone.number),
        ],
        addresses: [
          for (final address in contact.addresses)
            rust.ContactAddressDto(
              label: address.label.key,
              street: address.street,
              postalCode: address.postalCode,
              city: address.city,
              country: address.country,
            ),
        ],
        birthday: contact.birthday == null
            ? null
            : formatIsoDate(contact.birthday!),
        website: contact.website,
        notes: contact.notes,
        collectionId: contact.collectionId,
      ),
    );
  }

  @override
  Future<void> deleteContact(String contactId) {
    return rust.deleteLocalContact(
      databasePath: databasePath,
      contactId: contactId,
    );
  }

  rust.DavAccountInput _davAccountInput(DavAccountConfig account) =>
      rust.DavAccountInput(
        id: account.id,
        displayName: account.displayName,
        serverUrl: account.serverUrl,
        username: account.username,
      );

  @override
  Future<List<DiscoveredCollection>> testDavAccount(
    DavAccountConfig account,
    String password,
  ) async {
    final found = await rust.testDavAccountConnection(
      input: _davAccountInput(account),
      password: password,
    );
    return found
        .map(
          (collection) => DiscoveredCollection(
            kind: CollectionKind.fromKey(collection.kind),
            href: collection.href,
            name: collection.displayName,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> saveDavAccount(DavAccountConfig account, String password) {
    return rust.saveDavAccount(
      databasePath: databasePath,
      input: _davAccountInput(account),
      password: password,
    );
  }

  @override
  Future<void> deleteDavAccount(String accountId) {
    return rust.deleteDavAccount(
      databasePath: databasePath,
      accountId: accountId,
    );
  }

  @override
  Future<void> saveCollectionEnabled(String collectionId, bool enabled) {
    return rust.saveCollectionEnabled(
      databasePath: databasePath,
      collectionId: collectionId,
      enabled: enabled,
    );
  }

  @override
  Future<DavSyncOutcome> synchronizeDavAccounts() async {
    final result = await rust.synchronizeDavAccounts(
      databasePath: databasePath,
    );
    return DavSyncOutcome(
      uploaded: result.uploaded,
      downloaded: result.downloaded,
      removed: result.removed,
      warnings: result.warnings,
      snapshot: _workspaceData(result.snapshot),
    );
  }

  @override
  Future<void> testAccount(MailAccountConfig account, String password) {
    return rust.testMailAccountConnection(
      input: _mailAccountInput(account),
      password: password,
    );
  }

  @override
  Future<void> saveAccount(MailAccountConfig account, String password) {
    return rust.saveMailAccount(
      databasePath: databasePath,
      input: _mailAccountInput(account),
      password: password,
    );
  }

  @override
  Future<void> testOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  ) {
    return rust.testOauthMailAccountConnection(
      input: _mailAccountInput(account),
      accessToken: tokens.accessToken,
    );
  }

  @override
  Future<void> saveOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  ) {
    return rust.saveOauthMailAccount(
      databasePath: databasePath,
      input: _mailAccountInput(account),
      tokens: rust.OAuthTokenInput(
        provider: tokens.provider.storageName,
        clientId: tokens.clientId,
        clientSecret: tokens.clientSecret,
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
        expiresAtMs: tokens.expiresAt.millisecondsSinceEpoch,
        tokenEndpoint: tokens.tokenEndpoint,
        scopes: tokens.scopes,
      ),
    );
  }

  @override
  Future<List<MailSenderAlias>> saveAccountAliases(
    String accountId,
    List<MailSenderAlias> aliases,
  ) async {
    final stored = await rust.saveMailAccountAliases(
      databasePath: databasePath,
      accountId: accountId,
      aliases: aliases
          .map(
            (alias) => rust.SenderAliasDto(
              address: alias.address,
              displayName: alias.displayName,
            ),
          )
          .toList(growable: false),
    );
    return stored
        .map(
          (alias) => MailSenderAlias(
            address: alias.address,
            displayName: alias.displayName,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<WorkspaceDataSnapshot> deleteAccount(String accountId) async {
    final snapshot = await rust.deleteMailAccount(
      databasePath: databasePath,
      accountId: accountId,
    );
    return _workspaceData(snapshot);
  }

  @override
  Future<NewMailOutcome> checkNewMail(String accountId) async {
    final result = await rust.checkNewMail(
      databasePath: databasePath,
      accountId: accountId,
    );
    final snapshot = result.snapshot;
    return NewMailOutcome(
      snapshot: snapshot == null ? null : _workspaceData(snapshot),
      messagesRemaining: result.messagesRemaining,
      inboxPending: result.inboxPending,
      changesQueued: result.changesQueued,
      warnings: result.warnings,
    );
  }

  @override
  Future<WorkspaceDataSnapshot> synchronizeAccounts() async {
    final snapshot = await rust.synchronizeMailAccounts(
      databasePath: databasePath,
    );
    return _workspaceData(snapshot);
  }

  @override
  Future<WorkspaceDataSnapshot> reloadWorkspace() async =>
      _workspaceData(await rust.openWorkspace(databasePath: databasePath));

  @override
  Future<void> saveOfflineMailPolicy(
    String accountId,
    OfflineMailPeriod period, {
    required bool attachments,
  }) {
    return rust.saveOfflineMailPolicy(
      databasePath: databasePath,
      accountId: accountId,
      period: period.key,
      attachments: attachments,
    );
  }

  @override
  Future<WorkspaceDataSnapshot> downloadOfflineMail() async {
    final snapshot = await rust.downloadOfflineMail(databasePath: databasePath);
    return _workspaceData(snapshot);
  }

  @override
  void requestSynchronizationStop() => rust.requestSynchronizationStop();

  @override
  void resetSynchronizationStop() => rust.resetSynchronizationStop();

  @override
  Future<DraftSyncOutcome> synchronizeDrafts(String accountId) async {
    final result = await rust.synchronizeMailAccountDrafts(
      databasePath: databasePath,
      accountId: accountId,
    );
    return DraftSyncOutcome(
      synchronized: result.synchronized,
      pending: result.pending,
      warnings: result.warnings,
    );
  }

  @override
  Future<SentMail> sendAccountMessage({
    required String accountId,
    String? fromAddress,
    required List<String> to,
    required List<String> cc,
    required List<String> bcc,
    required String subject,
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> storedAttachmentIds,
    required bool highImportance,
    MailAnswer? answers,
    List<ComposeInlineImage> inlineImages = const [],
  }) async {
    final sent = await rust.sendAccountMessage(
      databasePath: databasePath,
      input: rust.OutgoingMessageInput(
        accountId: accountId,
        fromAddress: fromAddress,
        to: to,
        cc: cc,
        bcc: bcc,
        subject: subject,
        plainText: plainText,
        htmlText: htmlText,
        attachmentPaths: attachmentPaths,
        storedAttachmentIds: storedAttachmentIds,
        highImportance: highImportance,
        inlineImages: [
          for (final image in inlineImages)
            rust.InlineImageInput(
              contentId: image.contentId,
              contentType: image.contentType,
              data: image.bytes,
            ),
        ],
        answers: answers == null
            ? null
            : rust.AnsweredMessageInput(
                messageId: answers.messageId,
                forward: answers.forward,
              ),
      ),
    );
    return SentMail(
      internetMessageId: sent.internetMessageId,
      inReplyTo: sent.inReplyTo,
      references: sent.references,
      notice: sent.notice,
    );
  }
}

WorkspaceDataSnapshot _workspaceData(rust.WorkspaceSnapshot snapshot) {
  return WorkspaceDataSnapshot(
    folders: snapshot.mailboxes
        .map(
          (folder) => MailFolder(
            id: folder.id,
            accountId: folder.accountId,
            displayName: folder.displayName,
            role: folder.role,
            unreadCount: folder.unreadCount,
            totalCount: folder.totalCount,
          ),
        )
        .toList(growable: false),
    favoriteFolderIds: snapshot.favoriteMailboxIds,
    collapsedFolderIds: snapshot.collapsedMailboxIds,
    folderOrderIds: snapshot.mailboxOrderIds,
    accountOrderIds: snapshot.accountOrderIds,
    darkModeEnabled: snapshot.darkModeEnabled,
    paneWidths: switch ((snapshot.folderPaneWidth, snapshot.messageListWidth)) {
      (final folder?, final list?) => MailPaneWidths(
        folderPane: folder.toDouble(),
        messageList: list.toDouble(),
      ),
      _ => null,
    },
    spaces: [
      for (final space in snapshot.spaces)
        WorkspaceSpace(
          id: space.id,
          name: space.name,
          color: space.color,
          accountIds: space.accountIds,
        ),
    ],
    activeSpaceId: snapshot.activeSpaceId,
    messages: [
      ...snapshot.messages.map(_messageData),
      for (final message in snapshot.markedMessages)
        _messageData(message).copyWith(loadedOutOfOrder: true),
    ],
    calendarEvents: snapshot.calendarEvents
        .map(
          (event) => LocalCalendarItem(
            id: event.id,
            title: event.title,
            startsAt: _localTime(event.startsAtMs),
            endsAt: _localTime(event.endsAtMs),
            allDay: event.allDay,
            location: event.location,
            description: event.description,
            reminderMinutesBefore: event.reminderMinutesBefore,
            reminderDismissedThrough: _optionalLocalTime(
              event.reminderDismissedThroughMs,
            ),
            recurrence: event.recurrence == null
                ? null
                : Recurrence(
                    frequency: RecurrenceFrequency.fromKey(
                      event.recurrence!.frequency,
                    ),
                    interval: event.recurrence!.interval,
                    weekdays: event.recurrence!.weekdays.toList(),
                    until: _optionalLocalTime(event.recurrence!.untilMs),
                    count: event.recurrence!.count,
                  ),
            exceptionDates: event.exceptionDates,
            collectionId: event.collectionId,
          ),
        )
        .toList(growable: false),
    tasks: snapshot.tasks
        .map(
          (task) => LocalTaskItem(
            id: task.id,
            title: task.title,
            description: task.description,
            startsAt: _optionalLocalTime(task.startsAtMs),
            dueAt: _optionalLocalTime(task.dueAtMs),
            status: TaskStatus.fromKey(task.status),
            priority: TaskPriority.fromKey(task.priority),
            reminderAt: _optionalLocalTime(task.reminderAtMs),
            reminderDismissed: task.reminderDismissed,
            completedAt: _optionalLocalTime(task.completedAtMs),
            categories: task.categories,
            collectionId: task.collectionId,
          ),
        )
        .toList(growable: false),
    contacts: snapshot.contacts
        .map(
          (contact) => LocalContactItem(
            id: contact.id,
            name: contact.name,
            company: contact.company,
            jobTitle: contact.jobTitle,
            emails: [
              for (final email in contact.emails)
                ContactEmail(
                  label: ContactLabel.fromKey(email.label),
                  address: email.address,
                ),
            ],
            phones: [
              for (final phone in contact.phones)
                ContactPhone(
                  label: ContactLabel.fromKey(phone.label),
                  number: phone.number,
                ),
            ],
            addresses: [
              for (final address in contact.addresses)
                ContactAddress(
                  label: ContactLabel.fromKey(address.label),
                  street: address.street,
                  postalCode: address.postalCode,
                  city: address.city,
                  country: address.country,
                ),
            ],
            birthday: parseIsoDate(contact.birthday),
            website: contact.website,
            notes: contact.notes,
            collectionId: contact.collectionId,
          ),
        )
        .toList(growable: false),
    davAccounts: snapshot.davAccounts
        .map(
          (account) => DavAccountConfig(
            id: account.id,
            displayName: account.displayName,
            serverUrl: account.serverUrl,
            username: account.username,
            lastSyncAt: _optionalLocalTime(account.lastSyncAtMs),
          ),
        )
        .toList(growable: false),
    collections: snapshot.collections
        .map(
          (collection) => WorkspaceCollection(
            id: collection.id,
            accountId: collection.accountId,
            kind: CollectionKind.fromKey(collection.kind),
            name: collection.displayName,
            color: collection.color,
            enabled: collection.enabled,
          ),
        )
        .toList(growable: false),
    mailAccounts: snapshot.mailAccounts
        .map(
          (account) => MailAccountConfig(
            id: account.id,
            provider: account.provider,
            displayName: account.displayName,
            email: account.email,
            imapHost: account.imapHost,
            imapPort: account.imapPort,
            imapSecurity: account.imapSecurity,
            imapUsername: account.imapUsername,
            smtpHost: account.smtpHost,
            smtpPort: account.smtpPort,
            smtpSecurity: account.smtpSecurity,
            smtpUsername: account.smtpUsername,
            authentication: account.authentication,
            oauthProvider: account.oauthProvider,
            senderName: account.senderName,
            aliases: account.aliases
                .map(
                  (alias) => MailSenderAlias(
                    address: alias.address,
                    displayName: alias.displayName,
                  ),
                )
                .toList(growable: false),
            calendarAccessMissing: account.calendarAccessMissing,
            offlinePeriod: OfflineMailPeriod.fromKey(account.offlinePeriod),
            offlineAttachments: account.offlineAttachments,
            lastSyncAt: account.lastSyncAtMs == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(
                    account.lastSyncAtMs!,
                  ).toLocal(),
          ),
        )
        .toList(growable: false),
    pendingMailOperations: snapshot.pendingMailOperations,
    syncWarnings: snapshot.syncWarnings,
    catalogMessagesRemaining: snapshot.catalogMessagesRemaining,
    mailboxesRemaining: snapshot.mailboxesRemaining,
    deltaMailboxesSynchronized: snapshot.deltaMailboxesSynchronized,
    fullMailboxesReconciled: snapshot.fullMailboxesReconciled,
    qresyncMailboxesSynchronized: snapshot.qresyncMailboxesSynchronized,
    offlineItemsRemaining: snapshot.offlineItemsRemaining,
  );
}

DemoMessage _messageData(rust.MessageDto message) {
  return DemoMessage(
    id: message.id,
    accountId: message.accountId,
    mailboxId: message.mailboxId,
    sender: message.sender,
    email: message.email,
    subject: message.subject,
    preview: message.preview,
    body: message.body,
    plainText: message.plainText,
    time: _formatTimestamp(message.receivedAtMs),
    receivedAtMs: message.receivedAtMs,
    unread: message.unread,
    flagged: message.flagged,
    answered: message.answered,
    forwarded: message.forwarded,
    draft: message.draft,
    editableDraft: message.editableDraft,
    draftSynchronized: message.draftSynchronized,
    draftTo: message.draftTo,
    draftCc: message.draftCc,
    draftBcc: message.draftBcc,
    toRecipients: message.toRecipients,
    ccRecipients: message.ccRecipients,
    bccRecipients: message.bccRecipients,
    editorDeltaJson: message.editorDeltaJson,
    hasAttachment: message.hasAttachment,
    sizeBytes: message.sizeBytes,
    contentComplete: message.contentComplete,
    attachments: message.attachments
        .map(
          (attachment) => MailAttachmentData(
            id: attachment.id,
            fileName: attachment.fileName,
            contentType: attachment.contentType,
            sizeBytes: attachment.sizeBytes,
            availableLocally: attachment.availableLocally,
          ),
        )
        .toList(growable: false),
  );
}

rust.MailAccountInput _mailAccountInput(MailAccountConfig account) {
  return rust.MailAccountInput(
    id: account.id,
    provider: account.provider,
    displayName: account.displayName,
    email: account.email,
    imapHost: account.imapHost,
    imapPort: account.imapPort,
    imapSecurity: account.imapSecurity,
    imapUsername: account.imapUsername,
    smtpHost: account.smtpHost,
    smtpPort: account.smtpPort,
    smtpSecurity: account.smtpSecurity,
    smtpUsername: account.smtpUsername,
    senderName: account.senderName,
    aliases: account.aliases
        .map(
          (alias) => rust.SenderAliasDto(
            address: alias.address,
            displayName: alias.displayName,
          ),
        )
        .toList(growable: false),
  );
}

/// Time for today, "Yesterday", otherwise the full date including the year
/// because mail lists span many years.
String _formatTimestamp(int milliseconds) =>
    formatMailTimestamp(DateTime.fromMillisecondsSinceEpoch(milliseconds));

@visibleForTesting
String formatMailTimestamp(DateTime received, {DateTime? now}) {
  final value = received.toLocal();
  now ??= DateTime.now();
  final valueDay = DateTime(value.year, value.month, value.day);
  final today = DateTime(now.year, now.month, now.day);
  final difference = today.difference(valueDay).inDays;
  if (difference == 0) {
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }
  if (difference == 1) return appL10n.mailDataYesterday;
  return appL10n.mailDataShortDate(
    value.day.toString().padLeft(2, '0'),
    value.month.toString().padLeft(2, '0'),
    '${value.year}',
  );
}

const demoFolders = <MailFolder>[
  MailFolder(
    id: 'personal.inbox',
    displayName: 'Posteingang',
    role: 'inbox',
    unreadCount: 2,
    totalCount: 5,
  ),
  MailFolder(
    id: 'personal.drafts',
    displayName: 'Entwürfe',
    role: 'drafts',
    unreadCount: 0,
    totalCount: 1,
  ),
  MailFolder(
    id: 'personal.sent',
    displayName: 'Gesendet',
    role: 'sent',
    unreadCount: 0,
    totalCount: 0,
  ),
  MailFolder(
    id: 'personal.archive',
    displayName: 'Archiv',
    role: 'archive',
    unreadCount: 0,
    totalCount: 0,
  ),
  MailFolder(
    id: 'personal.trash',
    displayName: 'Papierkorb',
    role: 'trash',
    unreadCount: 0,
    totalCount: 0,
  ),
  MailFolder(
    id: 'personal.junk',
    displayName: 'Spam',
    role: 'junk',
    unreadCount: 0,
    totalCount: 0,
  ),
];

const demoMessages = <DemoMessage>[
  DemoMessage(
    id: 'demo.welcome',
    mailboxId: 'personal.inbox',
    sender: 'MAICENTA Team',
    email: 'hello@maicenta.local',
    subject: 'Willkommen bei MAICENTA',
    preview: 'Dein lokaler Workspace ist bereit für den ersten Rundgang.',
    body:
        '<p>Hallo,</p><p>willkommen beim ersten MAICENTA-Prototypen. Diese '
        'Oberfläche zeigt die geplante Arbeitsweise für E-Mail, Kalender, '
        'Aufgaben und Kontakte.</p><p>Der Prototyp verwendet ausschließlich '
        'Beispieldaten. Konten und Synchronisierung folgen in den nächsten '
        'Entwicklungsschritten.</p><p>Viele Grüße<br>Das MAICENTA Team</p>',
    time: '10:42',
    unread: true,
  ),
  DemoMessage(
    id: 'demo.planning',
    mailboxId: 'personal.inbox',
    sender: 'Anna Schneider',
    email: 'anna@example.org',
    subject: 'Projektplanung für diese Woche',
    preview: 'Ich habe die offenen Punkte für unseren Termin zusammengefasst.',
    body:
        '<p>Hallo,</p><p>ich habe die offenen Punkte für unseren Termin am '
        'Donnerstag zusammengefasst. Im Anhang findest du die aktuelle '
        'Übersicht.</p><p>Viele Grüße<br>Anna</p>',
    time: '09:18',
    unread: true,
    flagged: true,
    hasAttachment: true,
  ),
  DemoMessage(
    id: 'demo.calendar-reminder',
    mailboxId: 'personal.inbox',
    sender: 'Kalender',
    email: 'calendar@maicenta.local',
    subject: 'Erinnerung: Team-Stand-up',
    preview: 'Der Termin beginnt morgen um 09:30 Uhr.',
    body:
        '<h3>Erinnerung</h3><p><strong>Team-Stand-up</strong><br>Morgen, '
        '09:30–10:00<br>Besprechungsraum Nord</p>',
    time: 'Gestern',
  ),
  DemoMessage(
    id: 'demo.design',
    mailboxId: 'personal.inbox',
    sender: 'Jonas Weber',
    email: 'jonas@example.org',
    subject: 'Re: Design-Entwurf',
    preview:
        'Die klare Navigation gefällt mir. Zwei Anmerkungen habe ich noch.',
    body:
        '<p>Hallo,</p><p>die klare Navigation gefällt mir. Zwei kleine '
        'Anmerkungen habe ich noch direkt im Dokument ergänzt.</p><p>Beste '
        'Grüße<br>Jonas</p>',
    time: 'Gestern',
    hasAttachment: true,
  ),
  DemoMessage(
    id: 'demo.open-source-weekly',
    mailboxId: 'personal.inbox',
    sender: 'Open Source Weekly',
    email: 'newsletter@example.org',
    subject: 'Local-first software in practice',
    preview: 'This week: resilient sync, portable data and open protocols.',
    body:
        '<div style="max-width:640px;font-family:Arial;color:#242424">'
        '<div style="background-color:#0f5fae;color:#ffffff;padding:18px">'
        '<strong style="font-size:20px">Open Source Weekly</strong></div>'
        '<div style="padding:20px;border:1px solid #d5d9de">'
        '<h2 style="color:#0f5fae">Local-first software in practice</h2>'
        '<p>This week we look at <strong>resilient synchronization</strong>, '
        'portable user data, and open protocols.</p>'
        '<table width="100%" cellpadding="8" style="border-collapse:collapse">'
        '<tr><td style="background-color:#eef5fb">Offline-first</td>'
        '<td style="background-color:#f7f7f7">Open standards</td></tr>'
        '</table><p><a href="https://example.org/article">Read the article</a>'
        '</p></div></div>',
    time: 'Mo',
  ),
];

final DateTime _demoToday = dateOnly(DateTime.now());

final demoCalendarEvents = <LocalCalendarItem>[
  LocalCalendarItem(
    id: 'demo.calendar.standup',
    title: 'Team-Stand-up',
    startsAt: _demoToday.add(const Duration(hours: 9, minutes: 30)),
    endsAt: _demoToday.add(const Duration(hours: 10)),
    location: 'Besprechungsraum Nord',
    description: 'Kurzer Abgleich zum Tagesstand.',
  ),
  LocalCalendarItem(
    id: 'demo.calendar.planning',
    title: 'Projektplanung',
    startsAt: _demoToday.add(const Duration(days: 2, hours: 14)),
    endsAt: _demoToday.add(const Duration(days: 2, hours: 15)),
  ),
];

final demoTasks = <LocalTaskItem>[
  LocalTaskItem(
    id: 'demo.task.imap',
    title: 'IMAP-Testkonto vorbereiten',
    dueAt: _demoToday,
    priority: TaskPriority.high,
    description: 'Zugangsdaten im Vault ablegen und Ordnerstruktur prüfen.',
    categories: const ['Technik'],
  ),
  LocalTaskItem(
    id: 'demo.task.architecture',
    title: 'Architekturfeedback einarbeiten',
    dueAt: _demoToday.add(const Duration(days: 1)),
    status: TaskStatus.inProgress,
    categories: const ['Technik', 'Design'],
  ),
  LocalTaskItem(
    id: 'demo.task.prototype',
    title: 'Desktop-Prototyp prüfen',
    status: TaskStatus.completed,
    completedAt: _demoToday.subtract(const Duration(days: 1, hours: 8)),
  ),
];

const demoContacts = <LocalContactItem>[
  LocalContactItem(
    id: 'demo.contact.anna',
    name: 'Anna Schneider',
    company: 'Schneider Consulting',
    jobTitle: 'Projektleitung',
    emails: [
      ContactEmail(label: ContactLabel.work, address: 'anna@example.org'),
    ],
    phones: [
      ContactPhone(label: ContactLabel.mobile, number: '+49 170 1234567'),
    ],
    addresses: [
      ContactAddress(
        label: ContactLabel.work,
        street: 'Musterstraße 1',
        postalCode: '10115',
        city: 'Berlin',
        country: 'Deutschland',
      ),
    ],
  ),
  LocalContactItem(
    id: 'demo.contact.jonas',
    name: 'Jonas Weber',
    emails: [
      ContactEmail(label: ContactLabel.home, address: 'jonas@example.org'),
    ],
  ),
  LocalContactItem(
    id: 'demo.contact.team',
    name: 'MAICENTA Team',
    emails: [
      ContactEmail(label: ContactLabel.other, address: 'hello@maicenta.local'),
    ],
    website: 'https://maicenta.com',
  ),
];

DateTime _localTime(int milliseconds) =>
    DateTime.fromMillisecondsSinceEpoch(milliseconds).toLocal();

DateTime? _optionalLocalTime(int? milliseconds) =>
    milliseconds == null ? null : _localTime(milliseconds);

MailRule _ruleFromDto(rust_rules.MailRuleDto dto) {
  RuleCondition condition(rust_rules.MailRuleConditionDto dto) {
    final kind = RuleConditionKind.fromWire(dto.kind);
    return RuleCondition(
      kind: kind,
      field: kind == RuleConditionKind.text
          ? RuleField.fromWire(dto.field)
          : RuleField.subject,
      matching: kind == RuleConditionKind.text
          ? TextMatch.fromWire(dto.matching)
          : TextMatch.contains,
      values: dto.values,
      kilobytes: kind == RuleConditionKind.largerThan ? dto.kilobytes : 1024,
    );
  }

  return MailRule(
    id: dto.id,
    name: dto.name,
    enabled: dto.enabled,
    accountId: dto.accountId,
    conditions: [for (final entry in dto.conditions) condition(entry)],
    exceptions: [for (final entry in dto.exceptions) condition(entry)],
    actions: [
      for (final action in dto.actions)
        RuleAction(
          kind: RuleActionKind.fromWire(action.kind),
          mailboxId: action.mailboxId,
          addresses: action.addresses,
        ),
    ],
    stopProcessing: dto.stopProcessing,
    createdAtMs: dto.createdAtMs,
  );
}

rust_rules.MailRuleDto _ruleToDto(MailRule rule) {
  rust_rules.MailRuleConditionDto condition(RuleCondition condition) {
    final text = condition.kind == RuleConditionKind.text;
    return rust_rules.MailRuleConditionDto(
      kind: condition.kind.wire,
      field: text ? condition.field.wire : '',
      matching: text ? condition.matching.wire : '',
      values: text
          ? [
              for (final value in condition.values)
                if (value.trim().isNotEmpty) value.trim(),
            ]
          : const [],
      kilobytes: condition.kind == RuleConditionKind.largerThan
          ? condition.kilobytes
          : 0,
    );
  }

  return rust_rules.MailRuleDto(
    id: rule.id,
    name: rule.name.trim(),
    enabled: rule.enabled,
    accountId: rule.accountId,
    conditions: [for (final entry in rule.conditions) condition(entry)],
    exceptions: [for (final entry in rule.exceptions) condition(entry)],
    actions: [
      for (final action in rule.actions)
        rust_rules.MailRuleActionDto(
          kind: action.kind.wire,
          mailboxId: action.kind == RuleActionKind.move ? action.mailboxId : '',
          addresses: action.kind == RuleActionKind.forward
              ? [for (final address in action.addresses) address.trim()]
              : const [],
        ),
    ],
    stopProcessing: rule.stopProcessing,
    createdAtMs: rule.createdAtMs,
  );
}
