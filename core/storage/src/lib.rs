//! SQLite-backed local persistence for MAICENTA.

mod dav_conflicts;
mod mail_rules;
mod threading;

use std::{
    collections::{BTreeSet, HashMap, HashSet},
    fs::{self, File},
    io::Read,
    ops::{Deref, DerefMut},
    path::{Component, Path, PathBuf},
    sync::{Arc, Mutex, MutexGuard, OnceLock, Weak},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

use maicenta_application::{
    ApplicationError, DavConflict, DavItemKind, DavStore, DeletedMessages, EmptiedMailbox,
    HeaderOnlyFolder, LocalDraftMetadata, LocalDraftStore, MailAccountStore, MailStore,
    MailSyncStore, OfflineAttachment, OfflineBacklog, PaneWidths, PendingDraftAction,
    PendingDraftOperation, PendingMailMutation, PendingMailboxPurge, PendingMessageDeletion,
    RemoteMailboxSyncState, RemoteMessageIdentity, RemoteMessageMetadata, RemoteUids, SearchOrder,
    SearchQuery, SecretStore, SentRecipients, WorkspaceStore, search_words,
};
use maicenta_domain::{
    AccountId, AttachmentId, CalendarEvent, CollectionId, CollectionKind, Contact, ContactEmail,
    ContactLabel, ContactPhone, DavAccount, DavCollection, MailAccount, MailAddress, MailProvider,
    Mailbox, MailboxId, MailboxRole, MessageAttachment, MessageBody, MessageFlag, MessageId,
    MessageRecipients, MessageSummary, OfflineMailPeriod, OfflineMailPolicy, PostalAddress,
    Recurrence, RecurrenceFrequency, RemoteDeletion, ReplyMarks, SyncMetadata, TaskItem,
    TaskPriority, TaskStatus, TransportSecurity, WorkspaceItemId, WorkspaceSpace, validate_spaces,
};
use rusqlite::{Connection, OptionalExtension, TransactionBehavior, params};

const CURRENT_SCHEMA_VERSION: u32 = 30;
const SQLITE_HEADER: &[u8; 16] = b"SQLite format 3\0";
const FAVORITE_MAILBOXES_KEY: &str = "favorite_mailbox_ids";
const COLLAPSED_MAILBOXES_KEY: &str = "collapsed_mailbox_ids";
const MAILBOX_ORDER_KEY: &str = "mailbox_order_ids";
const ACCOUNT_ORDER_KEY: &str = "account_order_ids";
const DARK_MODE_KEY: &str = "dark_mode_enabled";
const PANE_WIDTHS_KEY: &str = "pane_widths";
const SPACES_KEY: &str = "spaces";
const ACTIVE_SPACE_KEY: &str = "active_space_id";
const OFFLINE_MAIL_KEY: &str = "offline_mail_policies";
const RECIPIENT_SUGGESTIONS_KEY: &str = "recipient_suggestions";
const AI_ACCESS_SETTINGS_KEY: &str = "ai_access";
const AI_ACCESS_LOG_KEY: &str = "ai_access_log";
/// The longest value `workspace_preferences` accepts.
const MAX_PREFERENCE_CHARS: usize = 20_000;

/// Saves a preference the client or bridge composes, refusing values the
/// table would not take.
fn save_bounded_preference(
    store: &SqliteMailStore,
    key: &str,
    value: &str,
    what: &str,
) -> Result<(), ApplicationError> {
    if value.chars().count() > MAX_PREFERENCE_CHARS || value.contains('\0') {
        return Err(ApplicationError::Storage(format!("{what} is too long")));
    }
    store.save_workspace_preference(key, value)
}

static DATABASE_OPERATION_LOCKS: OnceLock<Mutex<HashMap<PathBuf, Weak<Mutex<()>>>>> =
    OnceLock::new();

/// Thread-safe `SQLite` implementation of [`MailStore`].
pub struct SqliteMailStore {
    connection: Mutex<Connection>,
    operation_lock: Arc<Mutex<()>>,
}

struct StoreConnectionGuard<'a> {
    _operation_guard: MutexGuard<'a, ()>,
    connection_guard: MutexGuard<'a, Connection>,
}

impl Deref for StoreConnectionGuard<'_> {
    type Target = Connection;

    fn deref(&self) -> &Self::Target {
        &self.connection_guard
    }
}

impl DerefMut for StoreConnectionGuard<'_> {
    fn deref_mut(&mut self) -> &mut Self::Target {
        &mut self.connection_guard
    }
}

impl SqliteMailStore {
    /// Opens or creates a database and applies all pending migrations.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the database cannot be opened, configured,
    /// or migrated.
    pub fn open(path: impl AsRef<Path>) -> Result<Self, ApplicationError> {
        let path = path.as_ref();
        let operation_lock = database_operation_lock(path);
        let _operation_guard = lock_operation(&operation_lock)?;
        let connection = Connection::open(path).map_err(storage_error)?;
        Self::from_connection_with_lock(connection, operation_lock.clone(), Some(path))
    }

    /// Opens an encrypted profile database, migrating a legacy plaintext
    /// database atomically before the first encrypted use.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the key is wrong, migration fails, or the
    /// encrypted database cannot be configured.
    pub fn open_encrypted(
        path: impl AsRef<Path>,
        key: &[u8; 32],
    ) -> Result<Self, ApplicationError> {
        let path = path.as_ref();
        let operation_lock = database_operation_lock(path);
        let _operation_guard = lock_operation(&operation_lock)?;
        migrate_plaintext_database(path, key)?;
        let connection = open_keyed_connection(path, key)?;
        #[cfg(unix)]
        restrict_database_permissions(path)?;
        Self::from_connection_with_lock(connection, operation_lock.clone(), Some(path))
    }

    /// Creates an initialized in-memory database.
    ///
    /// # Errors
    ///
    /// Returns a storage error when configuration or migration fails.
    pub fn open_in_memory() -> Result<Self, ApplicationError> {
        let connection = Connection::open_in_memory().map_err(storage_error)?;
        Self::from_connection(connection)
    }

    fn from_connection(connection: Connection) -> Result<Self, ApplicationError> {
        Self::from_connection_with_lock(connection, Arc::new(Mutex::new(())), None)
    }

    /// `database_path` is the file behind `connection`; when set, an existing
    /// profile is backed up before its schema is migrated.
    fn from_connection_with_lock(
        mut connection: Connection,
        operation_lock: Arc<Mutex<()>>,
        database_path: Option<&Path>,
    ) -> Result<Self, ApplicationError> {
        connection
            .busy_timeout(Duration::from_secs(5))
            .map_err(storage_error)?;
        connection
            .execute_batch(
                "
                PRAGMA foreign_keys = ON;
                PRAGMA synchronous = NORMAL;
                ",
            )
            .map_err(storage_error)?;
        let journal_mode: String = connection
            .query_row("PRAGMA journal_mode", [], |row| row.get(0))
            .map_err(storage_error)?;
        if !matches!(journal_mode.as_str(), "wal" | "memory") {
            connection
                .execute_batch("PRAGMA journal_mode = WAL;")
                .map_err(storage_error)?;
        }
        migrate(&mut connection, database_path)?;
        // Several synchronizations write at the same time. A transaction
        // that starts by reading could not wait for another writer once it
        // writes; it would fail at once.
        connection.set_transaction_behavior(TransactionBehavior::Immediate);

        Ok(Self {
            connection: Mutex::new(connection),
            operation_lock,
        })
    }

    /// Returns the schema version currently stored by `SQLite`.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the database cannot be read.
    pub fn schema_version(&self) -> Result<u32, ApplicationError> {
        self.connection()?
            .query_row("PRAGMA user_version", [], |row| row.get(0))
            .map_err(storage_error)
    }

    /// How many rows this connection changed so far.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the connection is unusable.
    pub fn total_changes(&self) -> Result<u64, ApplicationError> {
        Ok(self.connection()?.total_changes())
    }

    /// Folds the encrypted WAL into the main database before a portable copy.
    ///
    /// # Errors
    ///
    /// Returns a storage error when `SQLite` cannot checkpoint the profile.
    pub fn checkpoint(&self) -> Result<(), ApplicationError> {
        self.connection()?
            .execute_batch("PRAGMA wal_checkpoint(TRUNCATE);")
            .map_err(storage_error)
    }

    /// Authenticates every encrypted database page and verifies the logical
    /// `SQLite` structure.
    ///
    /// # Errors
    ///
    /// Returns a storage error when ciphertext authentication or the database
    /// structure check reports corruption.
    pub fn integrity_check(&self) -> Result<(), ApplicationError> {
        let connection = self.connection()?;
        let mut cipher_statement = connection
            .prepare("PRAGMA cipher_integrity_check")
            .map_err(storage_error)?;
        let cipher_errors = cipher_statement
            .query_map([], |row| row.get::<_, String>(0))
            .map_err(storage_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage_error)?;
        if !cipher_errors.is_empty() {
            return Err(ApplicationError::Storage(format!(
                "encrypted profile integrity check failed: {}",
                cipher_errors.join("; ")
            )));
        }
        let logical_result: String = connection
            .query_row("PRAGMA integrity_check", [], |row| row.get(0))
            .map_err(storage_error)?;
        if logical_result != "ok" {
            return Err(ApplicationError::Storage(format!(
                "profile database integrity check failed: {logical_result}"
            )));
        }
        Ok(())
    }

    fn connection(&self) -> Result<StoreConnectionGuard<'_>, ApplicationError> {
        let operation_guard = lock_operation(&self.operation_lock)?;
        let connection_guard = self.connection.lock().map_err(|_| {
            ApplicationError::Storage("database connection lock was poisoned".into())
        })?;
        Ok(StoreConnectionGuard {
            _operation_guard: operation_guard,
            connection_guard,
        })
    }

    fn workspace_preference(&self, key: &str) -> Result<Option<String>, ApplicationError> {
        self.connection()?
            .query_row(
                "SELECT value FROM workspace_preferences WHERE key = ?1",
                [key],
                |row| row.get::<_, String>(0),
            )
            .optional()
            .map_err(storage_error)
    }

    fn save_workspace_preference(&self, key: &str, value: &str) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "INSERT INTO workspace_preferences (key, value)
                 VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![key, value],
            )
            .map_err(storage_error)?;
        Ok(())
    }
}

fn lock_operation(lock: &Mutex<()>) -> Result<MutexGuard<'_, ()>, ApplicationError> {
    lock.lock()
        .map_err(|_| ApplicationError::Storage("database operation lock was poisoned".into()))
}

fn database_operation_lock(path: &Path) -> Arc<Mutex<()>> {
    let key = fs::canonicalize(path).unwrap_or_else(|_| {
        path.parent()
            .and_then(|parent| fs::canonicalize(parent).ok())
            .and_then(|parent| path.file_name().map(|name| parent.join(name)))
            .unwrap_or_else(|| path.to_path_buf())
    });
    let registry = DATABASE_OPERATION_LOCKS.get_or_init(|| Mutex::new(HashMap::new()));
    let mut locks = registry
        .lock()
        .unwrap_or_else(std::sync::PoisonError::into_inner);
    if let Some(lock) = locks.get(&key).and_then(Weak::upgrade) {
        return lock;
    }
    locks.retain(|_, lock| lock.strong_count() > 0);
    let lock = Arc::new(Mutex::new(()));
    locks.insert(key, Arc::downgrade(&lock));
    lock
}

impl MailStore for SqliteMailStore {
    fn list_mailboxes(&self, account_id: &AccountId) -> Result<Vec<Mailbox>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "
                SELECT id, account_id, display_name, remote_name, role, unread_count,
                       total_count
                FROM mailboxes
                WHERE account_id = ?1
                ORDER BY
                    CASE role
                        WHEN 'inbox' THEN 0
                        WHEN 'drafts' THEN 1
                        WHEN 'sent' THEN 2
                        WHEN 'archive' THEN 3
                        WHEN 'trash' THEN 4
                        WHEN 'junk' THEN 5
                        ELSE 6
                    END,
                    display_name COLLATE NOCASE
                ",
            )
            .map_err(storage_error)?;

        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok(RawMailbox {
                    id: row.get(0)?,
                    account_id: row.get(1)?,
                    display_name: row.get(2)?,
                    remote_name: row.get(3)?,
                    role: row.get(4)?,
                    unread_count: row.get(5)?,
                    total_count: row.get(6)?,
                })
            })
            .map_err(storage_error)?;

        rows.map(|row| row.map_err(storage_error).and_then(RawMailbox::into_domain))
            .collect()
    }

    fn list_messages(
        &self,
        mailbox_id: &MailboxId,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        self.list_message_page(mailbox_id, 0, limit)
    }

    fn list_message_page(
        &self,
        mailbox_id: &MailboxId,
        offset: usize,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        let offset =
            i64::try_from(offset).map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let limit =
            i64::try_from(limit).map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "
                SELECT
                    id,
                    account_id,
                    mailbox_id,
                    from_address,
                    from_display_name,
                    subject,
                    preview,
                    received_at_ms,
                    flags,
                    has_attachments,
                    size_bytes
                FROM messages
                WHERE mailbox_id = ?1
                ORDER BY received_at_ms DESC, id
                LIMIT ?2
                OFFSET ?3
                ",
            )
            .map_err(storage_error)?;

        let rows = statement
            .query_map(params![mailbox_id.as_str(), limit, offset], |row| {
                Ok(RawMessageSummary {
                    id: row.get(0)?,
                    account_id: row.get(1)?,
                    mailbox_id: row.get(2)?,
                    from_address: row.get(3)?,
                    from_display_name: row.get(4)?,
                    subject: row.get(5)?,
                    preview: row.get(6)?,
                    received_at_ms: row.get(7)?,
                    flags: row.get(8)?,
                    has_attachments: row.get(9)?,
                    size_bytes: row.get(10)?,
                })
            })
            .map_err(storage_error)?;

        rows.map(|row| {
            row.map_err(storage_error)
                .and_then(RawMessageSummary::into_domain)
        })
        .collect()
    }

    fn list_largest_messages(
        &self,
        account_id: &AccountId,
        mailbox_id: Option<&MailboxId>,
        offset: usize,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        let offset =
            i64::try_from(offset).map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let limit =
            i64::try_from(limit).map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "
                SELECT
                    id,
                    account_id,
                    mailbox_id,
                    from_address,
                    from_display_name,
                    subject,
                    preview,
                    received_at_ms,
                    flags,
                    has_attachments,
                    size_bytes
                FROM messages
                WHERE account_id = ?1
                  AND (?2 IS NULL OR mailbox_id = ?2)
                ORDER BY size_bytes IS NULL, size_bytes DESC, received_at_ms DESC, id
                LIMIT ?3
                OFFSET ?4
                ",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map(
                params![
                    account_id.as_str(),
                    mailbox_id.map(MailboxId::as_str),
                    limit,
                    offset
                ],
                |row| {
                    Ok(RawMessageSummary {
                        id: row.get(0)?,
                        account_id: row.get(1)?,
                        mailbox_id: row.get(2)?,
                        from_address: row.get(3)?,
                        from_display_name: row.get(4)?,
                        subject: row.get(5)?,
                        preview: row.get(6)?,
                        received_at_ms: row.get(7)?,
                        flags: row.get(8)?,
                        has_attachments: row.get(9)?,
                        size_bytes: row.get(10)?,
                    })
                },
            )
            .map_err(storage_error)?;
        rows.map(|row| {
            row.map_err(storage_error)
                .and_then(RawMessageSummary::into_domain)
        })
        .collect()
    }

    fn list_marked_messages(
        &self,
        mailbox_id: &MailboxId,
        skip: usize,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        let skip =
            i64::try_from(skip).map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let limit =
            i64::try_from(limit).map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "
                SELECT
                    id,
                    account_id,
                    mailbox_id,
                    from_address,
                    from_display_name,
                    subject,
                    preview,
                    received_at_ms,
                    flags,
                    has_attachments,
                    size_bytes
                FROM (
                    SELECT * FROM messages
                    WHERE mailbox_id = ?1
                    ORDER BY received_at_ms DESC, id
                    LIMIT -1
                    OFFSET ?2
                )
                WHERE (flags & ?3) = 0 OR (flags & ?4) != 0
                ORDER BY received_at_ms DESC, id
                LIMIT ?5
                ",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map(
                params![
                    mailbox_id.as_str(),
                    skip,
                    flag_bit(MessageFlag::Seen),
                    flag_bit(MessageFlag::Flagged),
                    limit
                ],
                |row| {
                    Ok(RawMessageSummary {
                        id: row.get(0)?,
                        account_id: row.get(1)?,
                        mailbox_id: row.get(2)?,
                        from_address: row.get(3)?,
                        from_display_name: row.get(4)?,
                        subject: row.get(5)?,
                        preview: row.get(6)?,
                        received_at_ms: row.get(7)?,
                        flags: row.get(8)?,
                        has_attachments: row.get(9)?,
                        size_bytes: row.get(10)?,
                    })
                },
            )
            .map_err(storage_error)?;
        rows.map(|row| {
            row.map_err(storage_error)
                .and_then(RawMessageSummary::into_domain)
        })
        .collect()
    }

    fn message_summary(&self, message_id: &MessageId) -> Result<MessageSummary, ApplicationError> {
        let connection = self.connection()?;
        let raw = connection
            .query_row(
                "SELECT id, account_id, mailbox_id, from_address,
                        from_display_name, subject, preview, received_at_ms,
                        flags, has_attachments, size_bytes
                 FROM messages
                 WHERE id = ?1",
                [message_id.as_str()],
                |row| {
                    Ok(RawMessageSummary {
                        id: row.get(0)?,
                        account_id: row.get(1)?,
                        mailbox_id: row.get(2)?,
                        from_address: row.get(3)?,
                        from_display_name: row.get(4)?,
                        subject: row.get(5)?,
                        preview: row.get(6)?,
                        received_at_ms: row.get(7)?,
                        flags: row.get(8)?,
                        has_attachments: row.get(9)?,
                        size_bytes: row.get(10)?,
                    })
                },
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?;
        raw.into_domain()
    }

    fn search_messages(
        &self,
        query: &SearchQuery,
        include_content: bool,
        order: SearchOrder,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        let limit = i64::try_from(limit.min(200))
            .map_err(|error| ApplicationError::Storage(error.to_string()))?;
        let Some(plan) = SearchPlan::new(query, include_content, order, limit)? else {
            return Ok(Vec::new());
        };
        let connection = self.connection()?;
        let mut statement = connection.prepare(&plan.sql).map_err(storage_error)?;
        let parameters = plan
            .parameters
            .iter()
            .map(|(name, value)| (name.as_str(), value as &dyn rusqlite::ToSql))
            .collect::<Vec<_>>();
        let rows = statement
            .query_map(parameters.as_slice(), |row| {
                Ok(RawMessageSummary {
                    id: row.get(0)?,
                    account_id: row.get(1)?,
                    mailbox_id: row.get(2)?,
                    from_address: row.get(3)?,
                    from_display_name: row.get(4)?,
                    subject: row.get(5)?,
                    preview: row.get(6)?,
                    received_at_ms: row.get(7)?,
                    flags: row.get(8)?,
                    has_attachments: row.get(9)?,
                    size_bytes: row.get(10)?,
                })
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            row.map_err(storage_error)
                .and_then(RawMessageSummary::into_domain)
        })
        .collect()
    }

    fn message_body(&self, message_id: &MessageId) -> Result<MessageBody, ApplicationError> {
        let connection = self.connection()?;
        let raw = connection
            .query_row(
                "
                SELECT message_id, plain_text, sanitized_html
                FROM message_bodies
                WHERE message_id = ?1
                ",
                [message_id.as_str()],
                |row| {
                    Ok(RawMessageBody {
                        message_id: row.get(0)?,
                        plain_text: row.get(1)?,
                        sanitized_html: row.get(2)?,
                    })
                },
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?;

        raw.into_domain()
    }

    fn message_recipients(
        &self,
        message_id: &MessageId,
    ) -> Result<MessageRecipients, ApplicationError> {
        Ok(self
            .connection()?
            .query_row(
                "SELECT to_recipients, cc_recipients, bcc_recipients
                 FROM message_recipients
                 WHERE message_id = ?1",
                [message_id.as_str()],
                |row| {
                    Ok(MessageRecipients {
                        message_id: message_id.clone(),
                        to: row.get(0)?,
                        cc: row.get(1)?,
                        bcc: row.get(2)?,
                    })
                },
            )
            .optional()
            .map_err(storage_error)?
            .unwrap_or_else(|| MessageRecipients {
                message_id: message_id.clone(),
                to: String::new(),
                cc: String::new(),
                bcc: String::new(),
            }))
    }

    fn list_attachments(
        &self,
        message_id: &MessageId,
    ) -> Result<Vec<MessageAttachment>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, message_id, file_name, content_type, size_bytes, object_key,
                        remote_section, transfer_encoding
                 FROM message_attachments
                 WHERE message_id = ?1
                 ORDER BY id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([message_id.as_str()], raw_attachment)
            .map_err(storage_error)?;
        rows.map(|row| row.map_err(storage_error).and_then(attachment_from_raw))
            .collect()
    }

    fn list_account_attachments(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<MessageAttachment>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT a.id, a.message_id, a.file_name, a.content_type, a.size_bytes,
                        a.object_key, a.remote_section, a.transfer_encoding
                 FROM message_attachments a
                 JOIN messages m ON m.id = a.message_id
                 WHERE m.account_id = ?1
                 ORDER BY a.message_id, a.id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], raw_attachment)
            .map_err(storage_error)?;
        rows.map(|row| row.map_err(storage_error).and_then(attachment_from_raw))
            .collect()
    }

    fn attachment(
        &self,
        attachment_id: &AttachmentId,
    ) -> Result<MessageAttachment, ApplicationError> {
        let connection = self.connection()?;
        let raw = connection
            .query_row(
                "SELECT id, message_id, file_name, content_type, size_bytes, object_key,
                        remote_section, transfer_encoding
                 FROM message_attachments WHERE id = ?1",
                [attachment_id.as_str()],
                raw_attachment,
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?;
        attachment_from_raw(raw)
    }

    fn save_mailboxes(&mut self, mailboxes: &[Mailbox]) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;

        for mailbox in mailboxes {
            transaction
                .execute(
                    "
                    INSERT INTO mailboxes (
                        id, account_id, display_name, remote_name, role, unread_count,
                        total_count
                    )
                    VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
                    ON CONFLICT(id) DO UPDATE SET
                        account_id = excluded.account_id,
                        display_name = excluded.display_name,
                        remote_name = excluded.remote_name,
                        role = excluded.role,
                        unread_count = excluded.unread_count,
                        total_count = excluded.total_count
                    ",
                    params![
                        mailbox.id.as_str(),
                        mailbox.account_id.as_str(),
                        mailbox.display_name,
                        mailbox.remote_name,
                        mailbox_role_to_str(mailbox.role),
                        mailbox.unread_count,
                        mailbox.total_count,
                    ],
                )
                .map_err(storage_error)?;
        }

        transaction.commit().map_err(storage_error)
    }

    fn save_summaries(&mut self, messages: &[MessageSummary]) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;

        for message in messages {
            save_summary(&transaction, message)?;
        }

        refresh_mailbox_counts(&transaction)?;

        transaction.commit().map_err(storage_error)
    }

    fn save_body(&mut self, body: &MessageBody) -> Result<(), ApplicationError> {
        let connection = self.connection()?;
        save_message_body(&connection, body)
    }

    fn save_message(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
    ) -> Result<(), ApplicationError> {
        if summary.id != body.message_id {
            return Err(ApplicationError::Storage(
                "message summary and body identifiers differ".into(),
            ));
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        save_summary(&transaction, summary)?;
        save_message_body(&transaction, body)?;
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)
    }

    fn save_message_with_attachments(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
        attachments: &[MessageAttachment],
    ) -> Result<(), ApplicationError> {
        if summary.id != body.message_id
            || attachments
                .iter()
                .any(|attachment| attachment.message_id != summary.id)
        {
            return Err(ApplicationError::Storage(
                "message and attachment identifiers differ".into(),
            ));
        }
        if summary.has_attachments == attachments.is_empty() {
            return Err(ApplicationError::Storage(
                "message attachment flag does not match metadata".into(),
            ));
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        save_summary(&transaction, summary)?;
        save_message_body(&transaction, body)?;
        transaction
            .execute(
                "DELETE FROM message_attachments WHERE message_id = ?1",
                [summary.id.as_str()],
            )
            .map_err(storage_error)?;
        for attachment in attachments {
            save_attachment(&transaction, attachment)?;
        }
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)
    }

    fn update_message_state(
        &mut self,
        message_id: &MessageId,
        mailbox_id: &MailboxId,
        unread: bool,
        flagged: bool,
    ) -> Result<u32, ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let message: Option<(u32, String)> = transaction
            .query_row(
                "SELECT flags, account_id FROM messages WHERE id = ?1",
                [message_id.as_str()],
                |row| Ok((row.get(0)?, row.get(1)?)),
            )
            .optional()
            .map_err(storage_error)?;
        let (encoded, message_account_id) = message.ok_or(ApplicationError::NotFound)?;
        let target_mailbox: Option<(String, String)> = transaction
            .query_row(
                "SELECT account_id, COALESCE(remote_name, display_name)
                 FROM mailboxes WHERE id = ?1",
                [mailbox_id.as_str()],
                |row| Ok((row.get(0)?, row.get(1)?)),
            )
            .optional()
            .map_err(storage_error)?;
        let (target_account_id, target_remote_name) =
            target_mailbox.ok_or(ApplicationError::NotFound)?;
        if target_account_id != message_account_id {
            return Err(ApplicationError::Storage(
                "cannot move a message into another account".into(),
            ));
        }

        let mut flags = decode_flags(encoded);
        flags.retain(|flag| !matches!(flag, MessageFlag::Seen | MessageFlag::Flagged));
        if !unread {
            flags.push(MessageFlag::Seen);
        }
        if flagged {
            flags.push(MessageFlag::Flagged);
        }

        transaction
            .execute(
                "UPDATE messages SET mailbox_id = ?1, flags = ?2 WHERE id = ?3",
                params![
                    mailbox_id.as_str(),
                    encode_flags(&flags),
                    message_id.as_str()
                ],
            )
            .map_err(storage_error)?;

        let remote = query_remote_identity(&transaction, message_id)?;
        if let Some((source_mailbox, identity)) = remote {
            let target_mailbox =
                (target_remote_name != source_mailbox).then_some(target_remote_name);
            let (uid_validity, remote_uid, provider_id) = identity_columns(&identity);
            transaction
                .execute(
                    "INSERT INTO pending_mail_mutations (
                        message_id, account_id, source_mailbox, target_mailbox,
                        uid_validity, remote_uid, remote_id, seen, flagged, updated_at_ms
                     ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9,
                        CAST(strftime('%s', 'now') AS INTEGER) * 1000)
                     ON CONFLICT(message_id) DO UPDATE SET
                        account_id = excluded.account_id,
                        target_mailbox = excluded.target_mailbox,
                        seen = excluded.seen,
                        flagged = excluded.flagged,
                        updated_at_ms = excluded.updated_at_ms",
                    params![
                        message_id.as_str(),
                        message_account_id,
                        source_mailbox,
                        target_mailbox,
                        uid_validity,
                        remote_uid,
                        provider_id,
                        !unread,
                        flagged,
                    ],
                )
                .map_err(storage_error)?;
        }
        refresh_mailbox_counts(&transaction)?;
        let pending_count = transaction
            .query_row("SELECT COUNT(*) FROM pending_mail_mutations", [], |row| {
                row.get::<_, u32>(0)
            })
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)?;
        Ok(pending_count)
    }

    fn rename_mailbox(
        &mut self,
        mailbox_id: &MailboxId,
        display_name: &str,
    ) -> Result<(), ApplicationError> {
        let changed = self
            .connection()?
            .execute(
                "UPDATE mailboxes SET display_name = ?1 WHERE id = ?2",
                params![display_name, mailbox_id.as_str()],
            )
            .map_err(storage_error)?;
        if changed == 0 {
            Err(ApplicationError::NotFound)
        } else {
            Ok(())
        }
    }

    fn delete_mailbox(
        &mut self,
        mailbox_id: &MailboxId,
        fallback_mailbox_id: &MailboxId,
    ) -> Result<(), ApplicationError> {
        if mailbox_id == fallback_mailbox_id {
            return Err(ApplicationError::Storage(
                "cannot delete a mailbox into itself".into(),
            ));
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let fallback_exists: bool = transaction
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM mailboxes WHERE id = ?1)",
                [fallback_mailbox_id.as_str()],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if !fallback_exists {
            return Err(ApplicationError::NotFound);
        }
        transaction
            .execute(
                "UPDATE messages SET mailbox_id = ?1 WHERE mailbox_id = ?2",
                params![fallback_mailbox_id.as_str(), mailbox_id.as_str()],
            )
            .map_err(storage_error)?;
        let deleted = transaction
            .execute("DELETE FROM mailboxes WHERE id = ?1", [mailbox_id.as_str()])
            .map_err(storage_error)?;
        if deleted == 0 {
            return Err(ApplicationError::NotFound);
        }
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)
    }
}

impl LocalDraftStore for SqliteMailStore {
    fn local_draft_metadata(
        &self,
        message_id: &MessageId,
    ) -> Result<Option<LocalDraftMetadata>, ApplicationError> {
        let connection = self.connection()?;
        connection
            .query_row(
                "SELECT to_recipients, cc_recipients, bcc_recipients, editor_delta_json
                 FROM local_drafts
                 WHERE message_id = ?1",
                [message_id.as_str()],
                |row| {
                    Ok(LocalDraftMetadata {
                        message_id: message_id.clone(),
                        to: row.get(0)?,
                        cc: row.get(1)?,
                        bcc: row.get(2)?,
                        editor_delta_json: row.get(3)?,
                    })
                },
            )
            .optional()
            .map_err(storage_error)
    }

    fn save_local_message(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
        recipients: &MessageRecipients,
        attachments: &[MessageAttachment],
        draft: Option<&LocalDraftMetadata>,
    ) -> Result<(), ApplicationError> {
        validate_local_message(summary, body, recipients, attachments, draft)?;

        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let draft_context = draft_operation_context(&transaction, summary)?;
        save_summary(&transaction, summary)?;
        save_message_body(&transaction, body)?;
        save_message_recipients(&transaction, recipients)?;
        transaction
            .execute(
                "DELETE FROM message_attachments WHERE message_id = ?1",
                [summary.id.as_str()],
            )
            .map_err(storage_error)?;
        for attachment in attachments {
            save_attachment(&transaction, attachment)?;
        }
        save_local_draft_metadata(&transaction, &summary.id, draft)?;
        queue_local_draft_operation(&transaction, summary, draft, &draft_context)?;
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)
    }

    fn save_synchronized_draft_metadata(
        &mut self,
        draft: &LocalDraftMetadata,
    ) -> Result<(), ApplicationError> {
        let connection = self.connection()?;
        let is_remote_draft: bool = connection
            .query_row(
                "SELECT EXISTS(
                    SELECT 1
                    FROM messages
                    JOIN remote_messages ON remote_messages.message_id = messages.id
                    WHERE messages.id = ?1 AND (messages.flags & ?2) != 0
                 )",
                params![draft.message_id.as_str(), flag_bit(MessageFlag::Draft)],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if !is_remote_draft {
            return Err(ApplicationError::Storage(
                "editable server draft metadata requires a cached remote draft".into(),
            ));
        }
        connection
            .execute(
                "INSERT INTO local_drafts (
                    message_id, to_recipients, cc_recipients, bcc_recipients,
                    editor_delta_json
                 ) VALUES (?1, ?2, ?3, ?4, ?5)
                 ON CONFLICT(message_id) DO UPDATE SET
                    to_recipients = excluded.to_recipients,
                    cc_recipients = excluded.cc_recipients,
                    bcc_recipients = excluded.bcc_recipients,
                    editor_delta_json = excluded.editor_delta_json",
                params![
                    draft.message_id.as_str(),
                    draft.to,
                    draft.cc,
                    draft.bcc,
                    draft.editor_delta_json,
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }
}

impl MailSyncStore for SqliteMailStore {
    fn remote_mailbox_sync_states(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<RemoteMailboxSyncState>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT account_id, remote_mailbox, uid_validity, uid_next,
                        highest_modseq, delta_cursor, catalog_complete,
                        last_full_reconcile_at_ms
                 FROM remote_mailbox_sync_states
                 WHERE account_id = ?1
                 ORDER BY remote_mailbox",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, u32>(2)?,
                    row.get::<_, Option<u32>>(3)?,
                    row.get::<_, Option<String>>(4)?,
                    row.get::<_, Option<String>>(5)?,
                    row.get::<_, bool>(6)?,
                    row.get::<_, i64>(7)?,
                ))
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let raw = row.map_err(storage_error)?;
            Ok(RemoteMailboxSyncState {
                account_id: AccountId::parse(raw.0).map_err(invalid_data)?,
                remote_mailbox: raw.1,
                uid_validity: raw.2,
                uid_next: raw.3,
                highest_modseq: raw
                    .4
                    .map(|value| value.parse::<u64>().map_err(invalid_data))
                    .transpose()?,
                delta_cursor: raw.5,
                catalog_complete: raw.6,
                last_full_reconcile_at_ms: raw.7,
            })
        })
        .collect()
    }

    fn save_remote_mailbox_sync_state(
        &mut self,
        state: &RemoteMailboxSyncState,
    ) -> Result<(), ApplicationError> {
        if state.remote_mailbox.is_empty()
            || state.uid_next == Some(0)
            || state.last_full_reconcile_at_ms < 0
            || state
                .delta_cursor
                .as_ref()
                .is_some_and(|cursor| cursor.is_empty() || cursor.len() > 8_192)
        {
            return Err(ApplicationError::Storage(
                "remote mailbox synchronization state is invalid".into(),
            ));
        }
        self.connection()?
            .execute(
                "INSERT INTO remote_mailbox_sync_states (
                    account_id, remote_mailbox, uid_validity, uid_next,
                    highest_modseq, delta_cursor, catalog_complete,
                    last_full_reconcile_at_ms
                 ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)
                 ON CONFLICT(account_id, remote_mailbox) DO UPDATE SET
                    uid_validity = excluded.uid_validity,
                    uid_next = excluded.uid_next,
                    highest_modseq = excluded.highest_modseq,
                    delta_cursor = excluded.delta_cursor,
                    catalog_complete = excluded.catalog_complete,
                    last_full_reconcile_at_ms = excluded.last_full_reconcile_at_ms",
                params![
                    state.account_id.as_str(),
                    state.remote_mailbox,
                    state.uid_validity,
                    state.uid_next,
                    state.highest_modseq.map(|value| value.to_string()),
                    state.delta_cursor,
                    state.catalog_complete,
                    state.last_full_reconcile_at_ms,
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn remote_messages_for_account(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<RemoteMessageMetadata>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT message_id, account_id, remote_mailbox, uid_validity, remote_uid,
                        remote_id, catalog_complete, body_requested, body_complete
                 FROM remote_messages
                 WHERE account_id = ?1
                 ORDER BY remote_mailbox, uid_validity, remote_uid, remote_id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], remote_metadata_row)
            .map_err(storage_error)?;
        rows.map(|row| {
            row.map_err(storage_error)
                .and_then(RawRemoteMetadata::into_domain)
        })
        .collect()
    }

    fn remote_message_metadata(
        &self,
        message_id: &MessageId,
    ) -> Result<RemoteMessageMetadata, ApplicationError> {
        let connection = self.connection()?;
        connection
            .query_row(
                "SELECT message_id, account_id, remote_mailbox, uid_validity, remote_uid,
                        remote_id, catalog_complete, body_requested, body_complete
                 FROM remote_messages WHERE message_id = ?1",
                [message_id.as_str()],
                remote_metadata_row,
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?
            .into_domain()
    }

    fn save_remote_message(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
        recipients: &MessageRecipients,
        metadata: &RemoteMessageMetadata,
        attachments: &[MessageAttachment],
    ) -> Result<(), ApplicationError> {
        if summary.id != body.message_id
            || summary.id != recipients.message_id
            || summary.id != metadata.message_id
            || summary.account_id != metadata.account_id
            || attachments
                .iter()
                .any(|attachment| attachment.message_id != summary.id)
        {
            return Err(ApplicationError::Storage(
                "remote message identifiers differ".into(),
            ));
        }
        if metadata.remote_mailbox.is_empty() || !metadata.identity.is_complete() {
            return Err(ApplicationError::Storage(
                "remote message identity is incomplete".into(),
            ));
        }
        if !summary.has_attachments && !attachments.is_empty() {
            return Err(ApplicationError::Storage(
                "remote attachment metadata contradicts the message summary".into(),
            ));
        }

        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        // A message the server moved leaves its old mailbox.
        let mut affected = vec![summary.mailbox_id.as_str().to_owned()];
        affected.extend(message_mailbox(&transaction, &summary.id)?);
        if metadata.body_requested {
            save_summary(&transaction, summary)?;
            save_message_body(&transaction, body)?;
        } else {
            let existing_preview = transaction
                .query_row(
                    "SELECT preview FROM messages WHERE id = ?1",
                    [summary.id.as_str()],
                    |row| row.get::<_, String>(0),
                )
                .optional()
                .map_err(storage_error)?;
            let mut catalog_summary = summary.clone();
            if let Some(existing_preview) = existing_preview {
                catalog_summary.preview = existing_preview;
            }
            save_summary(&transaction, &catalog_summary)?;
            transaction
                .execute(
                    "INSERT INTO message_bodies (message_id, plain_text, sanitized_html)
                     VALUES (?1, '', NULL)
                     ON CONFLICT(message_id) DO NOTHING",
                    [summary.id.as_str()],
                )
                .map_err(storage_error)?;
        }
        save_message_recipients(&transaction, recipients)?;
        let (uid_validity, remote_uid, provider_id) = identity_columns(&metadata.identity);
        transaction
            .execute(
                "INSERT INTO remote_messages (
                    message_id, account_id, remote_mailbox, uid_validity, remote_uid,
                    remote_id, catalog_complete, body_requested, body_complete
                 ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
                 ON CONFLICT(message_id) DO UPDATE SET
                    account_id = excluded.account_id,
                    remote_mailbox = excluded.remote_mailbox,
                    uid_validity = excluded.uid_validity,
                    remote_uid = excluded.remote_uid,
                    remote_id = excluded.remote_id,
                    catalog_complete = excluded.catalog_complete,
                    body_requested = CASE
                        WHEN excluded.body_requested THEN 1
                        ELSE remote_messages.body_requested
                    END,
                    body_complete = CASE
                        WHEN excluded.body_requested THEN excluded.body_complete
                        ELSE remote_messages.body_complete
                    END",
                params![
                    metadata.message_id.as_str(),
                    metadata.account_id.as_str(),
                    metadata.remote_mailbox,
                    uid_validity,
                    remote_uid,
                    provider_id,
                    metadata.catalog_complete,
                    metadata.body_requested,
                    metadata.body_complete,
                ],
            )
            .map_err(storage_error)?;
        transaction
            .execute(
                "DELETE FROM message_attachments WHERE message_id = ?1",
                [summary.id.as_str()],
            )
            .map_err(storage_error)?;
        for attachment in attachments {
            save_attachment(&transaction, attachment)?;
        }
        refresh_counts_of(&transaction, affected)?;
        transaction.commit().map_err(storage_error)
    }

    fn empty_mailbox(
        &mut self,
        mailbox_id: &MailboxId,
        now_ms: i64,
    ) -> Result<EmptiedMailbox, ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let (account_id, remote_name) = transaction
            .query_row(
                "SELECT account_id, remote_name FROM mailboxes WHERE id = ?1",
                [mailbox_id.as_str()],
                |row| Ok((row.get::<_, String>(0)?, row.get::<_, Option<String>>(1)?)),
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?;
        let total: i64 = transaction
            .query_row(
                "SELECT count(*) FROM messages WHERE mailbox_id = ?1",
                [mailbox_id.as_str()],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        let total = usize::try_from(total).unwrap_or_default();
        let removable = {
            let mut statement = transaction
                .prepare(
                    "SELECT id FROM messages
                     WHERE mailbox_id = ?1
                       AND id NOT IN (SELECT message_id FROM pending_mail_mutations)
                       AND id NOT IN (SELECT message_id FROM pending_draft_operations)",
                )
                .map_err(storage_error)?;
            let rows = statement
                .query_map([mailbox_id.as_str()], |row| row.get::<_, String>(0))
                .map_err(storage_error)?;
            rows.collect::<Result<Vec<_>, _>>().map_err(storage_error)?
        };
        let provider = transaction
            .query_row(
                "SELECT provider FROM mail_accounts WHERE id = ?1",
                [&account_id],
                |row| row.get::<_, String>(0),
            )
            .optional()
            .map_err(storage_error)?;
        if let (Some(provider), Some(remote_mailbox)) = (provider, remote_name) {
            let graph = provider == "microsoft_graph";
            let (uid_validity, max_uid) = if graph {
                (None, None)
            } else {
                known_mailbox_uids(&transaction, &account_id, &remote_mailbox)?
            };
            transaction
                .execute(
                    "INSERT INTO pending_mailbox_purges (
                        account_id, remote_mailbox, uid_validity, max_uid, received_before_ms
                     )
                     VALUES (?1, ?2, ?3, ?4, ?5)
                     ON CONFLICT(account_id, remote_mailbox) DO UPDATE SET
                        uid_validity = excluded.uid_validity,
                        max_uid = excluded.max_uid,
                        received_before_ms = max(pending_mailbox_purges.received_before_ms + 1,
                                                 excluded.received_before_ms)",
                    params![account_id, remote_mailbox, uid_validity, max_uid, now_ms],
                )
                .map_err(storage_error)?;
            if graph {
                // Capture before the local rows (and their remote identities) are removed.
                // Do not infer server membership from the time a message was received.
                transaction
                    .execute(
                        "INSERT OR IGNORE INTO pending_graph_purge_messages
                            (account_id, remote_mailbox, remote_id)
                         SELECT r.account_id, r.remote_mailbox, r.remote_id
                         FROM remote_messages r JOIN messages m ON m.id = r.message_id
                         WHERE r.account_id = ?1 AND r.remote_mailbox = ?2
                           AND m.mailbox_id = ?3 AND r.remote_id IS NOT NULL
                           AND m.id NOT IN (SELECT message_id FROM pending_mail_mutations)
                           AND m.id NOT IN (SELECT message_id FROM pending_draft_operations)",
                        params![account_id, remote_mailbox, mailbox_id.as_str()],
                    )
                    .map_err(storage_error)?;
            }
        }
        let removed_attachments = delete_remote_message_ids(&transaction, &removable)?;
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)?;
        Ok(EmptiedMailbox {
            removed: removable.len(),
            kept: total.saturating_sub(removable.len()),
            removed_attachments,
        })
    }

    fn pending_mailbox_purges(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingMailboxPurge>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT remote_mailbox, uid_validity, max_uid, received_before_ms
                 FROM pending_mailbox_purges
                 WHERE account_id = ?1
                 ORDER BY remote_mailbox",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok(PendingMailboxPurge {
                    account_id: account_id.clone(),
                    remote_mailbox: row.get(0)?,
                    uid_validity: row.get(1)?,
                    max_uid: row.get(2)?,
                    revision: row.get(3)?,
                    graph_message_ids: Vec::new(),
                })
            })
            .map_err(storage_error)?;
        let mut purges = rows.collect::<Result<Vec<_>, _>>().map_err(storage_error)?;
        let mut ids = connection
            .prepare(
                "SELECT remote_id FROM pending_graph_purge_messages
                 WHERE account_id = ?1 AND remote_mailbox = ?2 ORDER BY remote_id",
            )
            .map_err(storage_error)?;
        for purge in &mut purges {
            purge.graph_message_ids = ids
                .query_map(params![account_id.as_str(), purge.remote_mailbox], |row| {
                    row.get(0)
                })
                .map_err(storage_error)?
                .collect::<Result<Vec<_>, _>>()
                .map_err(storage_error)?;
        }
        Ok(purges)
    }

    fn complete_mailbox_purge(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        revision: i64,
    ) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "DELETE FROM pending_mailbox_purges
                 WHERE account_id = ?1 AND remote_mailbox = ?2 AND received_before_ms = ?3",
                params![account_id.as_str(), remote_mailbox, revision],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn complete_graph_purge_messages(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        ids: &[String],
    ) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        {
            let mut statement = transaction
                .prepare(
                    "DELETE FROM pending_graph_purge_messages
                     WHERE account_id = ?1 AND remote_mailbox = ?2 AND remote_id = ?3",
                )
                .map_err(storage_error)?;
            for id in ids {
                statement
                    .execute(params![account_id.as_str(), remote_mailbox, id])
                    .map_err(storage_error)?;
            }
        }
        transaction.commit().map_err(storage_error)
    }

    fn delete_messages_permanently(
        &mut self,
        message_ids: &[MessageId],
    ) -> Result<DeletedMessages, ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let mut removable = Vec::new();
        let mut kept = 0;
        for message_id in message_ids {
            let Some(account_id) = transaction
                .query_row(
                    "SELECT account_id FROM messages WHERE id = ?1",
                    [message_id.as_str()],
                    |row| row.get::<_, String>(0),
                )
                .optional()
                .map_err(storage_error)?
            else {
                continue;
            };
            let draft_pending = transaction
                .query_row(
                    "SELECT EXISTS(
                        SELECT 1 FROM pending_draft_operations WHERE message_id = ?1
                     )",
                    [message_id.as_str()],
                    |row| row.get::<_, bool>(0),
                )
                .map_err(storage_error)?;
            if draft_pending {
                kept += 1;
                continue;
            }
            // The server still has the message where it was last seen there,
            // even when a local move has not reached the server yet; that
            // move is dropped together with the message.
            if let Some((remote_mailbox, identity)) =
                query_remote_identity(&transaction, message_id)?
            {
                let (uid_validity, remote_uid, provider_id) = identity_columns(&identity);
                transaction
                    .execute(
                        "INSERT OR REPLACE INTO pending_message_deletions (
                            message_key, account_id, remote_mailbox,
                            uid_validity, remote_uid, remote_id
                         ) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                        params![
                            message_id.as_str(),
                            account_id,
                            remote_mailbox,
                            uid_validity,
                            remote_uid,
                            provider_id,
                        ],
                    )
                    .map_err(storage_error)?;
            }
            removable.push(message_id.as_str().to_owned());
        }
        let removed_attachments = delete_remote_message_ids(&transaction, &removable)?;
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)?;
        Ok(DeletedMessages {
            removed: removable.len(),
            kept,
            removed_attachments,
        })
    }

    fn pending_message_deletions(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingMessageDeletion>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT message_key, remote_mailbox, uid_validity, remote_uid, remote_id
                 FROM pending_message_deletions
                 WHERE account_id = ?1
                 ORDER BY remote_mailbox, remote_uid, remote_id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, Option<u32>>(2)?,
                    row.get::<_, Option<u32>>(3)?,
                    row.get::<_, Option<String>>(4)?,
                ))
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let (message_key, remote_mailbox, uid_validity, remote_uid, provider_id) =
                row.map_err(storage_error)?;
            Ok(PendingMessageDeletion {
                message_key,
                remote_mailbox,
                identity: identity_from_columns(uid_validity, remote_uid, provider_id)?,
            })
        })
        .collect()
    }

    fn complete_message_deletions(
        &mut self,
        account_id: &AccountId,
        message_keys: &[String],
    ) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        for message_key in message_keys {
            transaction
                .execute(
                    "DELETE FROM pending_message_deletions
                     WHERE account_id = ?1 AND message_key = ?2",
                    params![account_id.as_str(), message_key],
                )
                .map_err(storage_error)?;
        }
        transaction.commit().map_err(storage_error)
    }

    fn record_message_sizes(&mut self, sizes: &[(MessageId, u64)]) -> Result<(), ApplicationError> {
        if sizes.is_empty() {
            return Ok(());
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        {
            let mut statement = transaction
                .prepare("UPDATE messages SET size_bytes = ?1 WHERE id = ?2")
                .map_err(storage_error)?;
            for (message_id, size) in sizes {
                let Ok(size) = i64::try_from(*size) else {
                    continue;
                };
                statement
                    .execute(params![size, message_id.as_str()])
                    .map_err(storage_error)?;
            }
        }
        transaction.commit().map_err(storage_error)
    }

    fn offline_body_backlog(
        &self,
        account_id: &AccountId,
        received_since_ms: Option<i64>,
        limit: usize,
    ) -> Result<OfflineBacklog<RemoteMessageMetadata>, ApplicationError> {
        // Messages with a local change still on its way keep their old
        // server identity until the change is applied; they wait.
        const BACKLOG: &str = "FROM remote_messages r
             JOIN messages m ON m.id = r.message_id
             WHERE r.account_id = ?1
               AND r.body_requested = 0
               AND (r.remote_uid IS NOT NULL OR r.remote_id IS NOT NULL)
               AND (?2 IS NULL OR m.received_at_ms >= ?2)
               AND NOT EXISTS (
                   SELECT 1 FROM pending_mail_mutations p
                   WHERE p.message_id = r.message_id
               )";
        let connection = self.connection()?;
        let remaining: i64 = connection
            .query_row(
                &format!("SELECT COUNT(*) {BACKLOG}"),
                params![account_id.as_str(), received_since_ms],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        let mut statement = connection
            .prepare(&format!(
                "SELECT r.message_id, r.account_id, r.remote_mailbox, r.uid_validity,
                        r.remote_uid, r.remote_id, r.catalog_complete, r.body_requested,
                        r.body_complete
                 {BACKLOG}
                 ORDER BY m.received_at_ms DESC, r.message_id
                 LIMIT ?3"
            ))
            .map_err(storage_error)?;
        let rows = statement
            .query_map(
                params![
                    account_id.as_str(),
                    received_since_ms,
                    i64::try_from(limit).unwrap_or(i64::MAX)
                ],
                remote_metadata_row,
            )
            .map_err(storage_error)?;
        let items = rows
            .map(|row| {
                row.map_err(storage_error)
                    .and_then(RawRemoteMetadata::into_domain)
            })
            .collect::<Result<Vec<_>, _>>()?;
        Ok(OfflineBacklog {
            items,
            remaining: usize::try_from(remaining).unwrap_or_default(),
        })
    }

    fn attachments_named_like(
        &self,
        fragment: &str,
    ) -> Result<Vec<MessageAttachment>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, message_id, file_name, content_type, size_bytes, object_key,
                        remote_section, transfer_encoding
                 FROM message_attachments
                 WHERE instr(file_name, ?1) > 0
                 ORDER BY id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([fragment], raw_attachment)
            .map_err(storage_error)?;
        rows.map(|row| row.map_err(storage_error).and_then(attachment_from_raw))
            .collect()
    }

    fn rename_attachment(
        &mut self,
        attachment_id: &AttachmentId,
        file_name: &str,
    ) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "UPDATE message_attachments SET file_name = ?2 WHERE id = ?1",
                params![attachment_id.as_str(), file_name],
            )
            .map_err(storage_error)?;
        Ok(())
    }

    fn header_only_folders(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<HeaderOnlyFolder>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT m.mailbox_id, r.remote_mailbox, r.uid_validity
                 FROM remote_messages r
                 JOIN messages m ON m.id = r.message_id
                 WHERE r.account_id = ?1
                   AND r.body_requested = 0
                   AND r.remote_uid IS NOT NULL
                 GROUP BY m.mailbox_id, r.remote_mailbox, r.uid_validity
                 ORDER BY MAX(m.received_at_ms) DESC",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, u32>(2)?,
                ))
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let (mailbox_id, remote_mailbox, uid_validity) = row.map_err(storage_error)?;
            Ok(HeaderOnlyFolder {
                mailbox_id: MailboxId::parse(mailbox_id).map_err(invalid_data)?,
                remote_mailbox,
                uid_validity,
            })
        })
        .collect()
    }

    fn header_only_messages(
        &self,
        account_id: &AccountId,
        found: &[RemoteUids],
        limit: usize,
    ) -> Result<OfflineBacklog<RemoteMessageMetadata>, ApplicationError> {
        // Same rules as the offline backlog: a message with a local change
        // on its way keeps its old server identity until it is applied.
        const MATCHES: &str = "SELECT m.received_at_ms, r.message_id, r.account_id,
                    r.remote_mailbox, r.uid_validity, r.remote_uid, r.remote_id,
                    r.catalog_complete, r.body_requested, r.body_complete
             FROM remote_messages r
             JOIN messages m ON m.id = r.message_id
             WHERE r.account_id = ?1
               AND r.remote_mailbox = ?2
               AND r.uid_validity = ?3
               AND r.body_requested = 0
               AND r.remote_uid IN (SELECT value FROM json_each(?4))
               AND NOT EXISTS (
                   SELECT 1 FROM pending_mail_mutations p
                   WHERE p.message_id = r.message_id
               )";
        let connection = self.connection()?;
        let mut statement = connection.prepare(MATCHES).map_err(storage_error)?;
        let mut matches = Vec::new();
        for folder in found {
            if folder.uids.is_empty() {
                continue;
            }
            let uids = format!(
                "[{}]",
                folder
                    .uids
                    .iter()
                    .map(u32::to_string)
                    .collect::<Vec<_>>()
                    .join(",")
            );
            let rows = statement
                .query_map(
                    params![
                        account_id.as_str(),
                        folder.remote_mailbox,
                        folder.uid_validity,
                        uids
                    ],
                    |row| {
                        let received: i64 = row.get(0)?;
                        Ok((
                            received,
                            RawRemoteMetadata {
                                message_id: row.get(1)?,
                                account_id: row.get(2)?,
                                remote_mailbox: row.get(3)?,
                                uid_validity: row.get(4)?,
                                remote_uid: row.get(5)?,
                                provider_id: row.get(6)?,
                                catalog_complete: row.get(7)?,
                                body_requested: row.get(8)?,
                                body_complete: row.get(9)?,
                            },
                        ))
                    },
                )
                .map_err(storage_error)?;
            for row in rows {
                let (received, raw) = row.map_err(storage_error)?;
                matches.push((received, raw.into_domain()?));
            }
        }
        matches.sort_by(|left, right| {
            right
                .0
                .cmp(&left.0)
                .then_with(|| left.1.message_id.as_str().cmp(right.1.message_id.as_str()))
        });
        let remaining = matches.len();
        Ok(OfflineBacklog {
            items: matches
                .into_iter()
                .take(limit)
                .map(|(_, metadata)| metadata)
                .collect(),
            remaining,
        })
    }

    fn has_header_only_provider_messages(
        &self,
        account_id: &AccountId,
        mailbox_ids: &[String],
    ) -> Result<bool, ApplicationError> {
        let mailbox_ids = serde_json::to_string(mailbox_ids).map_err(invalid_data)?;
        self.connection()?
            .query_row(
                "SELECT EXISTS (
                    SELECT 1 FROM remote_messages r
                    JOIN messages m ON m.id = r.message_id
                    WHERE r.account_id = ?1
                      AND r.body_requested = 0
                      AND r.remote_id IS NOT NULL
                      AND (json_array_length(?2) = 0
                           OR m.mailbox_id IN (SELECT value FROM json_each(?2)))
                      AND NOT EXISTS (
                          SELECT 1 FROM pending_mail_mutations p
                          WHERE p.message_id = r.message_id
                      )
                )",
                params![account_id.as_str(), mailbox_ids],
                |row| row.get(0),
            )
            .map_err(storage_error)
    }

    fn header_only_provider_messages(
        &self,
        account_id: &AccountId,
        provider_ids: &[String],
        mailbox_ids: &[String],
        limit: usize,
    ) -> Result<OfflineBacklog<RemoteMessageMetadata>, ApplicationError> {
        // Same rules as `header_only_messages`.
        const MATCHES: &str = "FROM remote_messages r
             JOIN messages m ON m.id = r.message_id
             WHERE r.account_id = ?1
               AND r.body_requested = 0
               AND r.remote_id IN (SELECT value FROM json_each(?2))
               AND (json_array_length(?3) = 0
                    OR m.mailbox_id IN (SELECT value FROM json_each(?3)))
               AND NOT EXISTS (
                   SELECT 1 FROM pending_mail_mutations p
                   WHERE p.message_id = r.message_id
               )";
        let provider_ids = serde_json::to_string(provider_ids).map_err(invalid_data)?;
        let mailbox_ids = serde_json::to_string(mailbox_ids).map_err(invalid_data)?;
        let connection = self.connection()?;
        let remaining: i64 = connection
            .query_row(
                &format!("SELECT COUNT(*) {MATCHES}"),
                params![account_id.as_str(), provider_ids, mailbox_ids],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        let mut statement = connection
            .prepare(&format!(
                "SELECT r.message_id, r.account_id, r.remote_mailbox, r.uid_validity,
                        r.remote_uid, r.remote_id, r.catalog_complete, r.body_requested,
                        r.body_complete
                 {MATCHES}
                 ORDER BY m.received_at_ms DESC, r.message_id
                 LIMIT ?4"
            ))
            .map_err(storage_error)?;
        let items = statement
            .query_map(
                params![
                    account_id.as_str(),
                    provider_ids,
                    mailbox_ids,
                    i64::try_from(limit).unwrap_or(i64::MAX)
                ],
                remote_metadata_row,
            )
            .map_err(storage_error)?
            .map(|row| {
                row.map_err(storage_error)
                    .and_then(RawRemoteMetadata::into_domain)
            })
            .collect::<Result<Vec<_>, _>>()?;
        Ok(OfflineBacklog {
            items,
            remaining: usize::try_from(remaining).unwrap_or_default(),
        })
    }

    fn mark_bodies_requested(&mut self, message_ids: &[MessageId]) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        for message_id in message_ids {
            transaction
                .execute(
                    "UPDATE remote_messages SET body_requested = 1, body_complete = 0
                     WHERE message_id = ?1 AND body_requested = 0",
                    [message_id.as_str()],
                )
                .map_err(storage_error)?;
        }
        transaction.commit().map_err(storage_error)
    }

    fn offline_attachment_backlog(
        &self,
        account_id: &AccountId,
        received_since_ms: Option<i64>,
        max_size_bytes: u64,
        exclude: &[AttachmentId],
        limit: usize,
    ) -> Result<OfflineBacklog<OfflineAttachment>, ApplicationError> {
        // Only messages whose text is in: caching the text later replaces
        // the attachment rows and would drop a copy saved before.
        const BACKLOG: &str = "FROM message_attachments a
             JOIN messages m ON m.id = a.message_id
             JOIN remote_messages r ON r.message_id = a.message_id
             WHERE r.account_id = ?1
               AND r.body_requested = 1
               AND a.object_key IS NULL
               AND a.remote_section IS NOT NULL
               AND a.transfer_encoding IS NOT NULL
               AND a.size_bytes <= ?3
               AND (?2 IS NULL OR m.received_at_ms >= ?2)
               AND NOT EXISTS (
                   SELECT 1 FROM pending_mail_mutations p
                   WHERE p.message_id = a.message_id
               )";
        let max_size = i64::try_from(max_size_bytes).unwrap_or(i64::MAX);
        let connection = self.connection()?;
        let total: i64 = connection
            .query_row(
                &format!("SELECT COUNT(*) {BACKLOG}"),
                params![account_id.as_str(), received_since_ms, max_size],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        let mut statement = connection
            .prepare(&format!(
                "SELECT a.id, a.message_id, a.file_name, a.content_type, a.size_bytes,
                        a.object_key, a.remote_section, a.transfer_encoding,
                        r.message_id, r.account_id, r.remote_mailbox, r.uid_validity,
                        r.remote_uid, r.remote_id, r.catalog_complete, r.body_requested,
                        r.body_complete
                 {BACKLOG}
                 ORDER BY m.received_at_ms DESC, a.id
                 LIMIT ?4"
            ))
            .map_err(storage_error)?;
        let fetch = limit.saturating_add(exclude.len());
        let rows = statement
            .query_map(
                params![
                    account_id.as_str(),
                    received_since_ms,
                    max_size,
                    i64::try_from(fetch).unwrap_or(i64::MAX)
                ],
                |row| {
                    Ok((
                        raw_attachment(row)?,
                        RawRemoteMetadata {
                            message_id: row.get(8)?,
                            account_id: row.get(9)?,
                            remote_mailbox: row.get(10)?,
                            uid_validity: row.get(11)?,
                            remote_uid: row.get(12)?,
                            provider_id: row.get(13)?,
                            catalog_complete: row.get(14)?,
                            body_requested: row.get(15)?,
                            body_complete: row.get(16)?,
                        },
                    ))
                },
            )
            .map_err(storage_error)?;
        let mut items = Vec::new();
        for row in rows {
            let (attachment, remote) = row.map_err(storage_error)?;
            let attachment = attachment_from_raw(attachment)?;
            if exclude.contains(&attachment.id) {
                continue;
            }
            if items.len() < limit {
                items.push(OfflineAttachment {
                    attachment,
                    remote: remote.into_domain()?,
                });
            }
        }
        Ok(OfflineBacklog {
            items,
            remaining: usize::try_from(total)
                .unwrap_or_default()
                .saturating_sub(exclude.len()),
        })
    }

    fn store_attachment_object(
        &mut self,
        attachment_id: &AttachmentId,
        object_key: &str,
        size_bytes: u64,
    ) -> Result<bool, ApplicationError> {
        let mut components = Path::new(object_key).components();
        let valid = matches!(components.next(), Some(Component::Normal(value)) if value == "attachments")
            && components.all(|component| matches!(component, Component::Normal(_)));
        if !valid {
            return Err(ApplicationError::Storage(
                "attachment object key is unsafe".into(),
            ));
        }
        let changed = self
            .connection()?
            .execute(
                "UPDATE message_attachments SET object_key = ?2, size_bytes = ?3
                 WHERE id = ?1 AND object_key IS NULL",
                params![
                    attachment_id.as_str(),
                    object_key,
                    i64::try_from(size_bytes).map_err(invalid_data)?
                ],
            )
            .map_err(storage_error)?;
        Ok(changed == 1)
    }

    fn messages_without_size(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<MessageId>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id FROM messages
                 WHERE account_id = ?1 AND size_bytes IS NULL
                 ORDER BY received_at_ms DESC",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| row.get::<_, String>(0))
            .map_err(storage_error)?;
        rows.map(|row| {
            row.map_err(storage_error)
                .and_then(|id| MessageId::parse(id).map_err(invalid_data))
        })
        .collect()
    }

    fn update_remote_message_flags(
        &mut self,
        message_id: &MessageId,
        flags: &[MessageFlag],
    ) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let (mailbox_id, stored): (String, u32) = transaction
            .query_row(
                "SELECT mailbox_id, flags FROM messages
                 WHERE id = ?1
                   AND EXISTS (
                       SELECT 1 FROM remote_messages
                       WHERE remote_messages.message_id = messages.id
                   )",
                [message_id.as_str()],
                |row| Ok((row.get(0)?, row.get(1)?)),
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?;
        let encoded = encode_flags(flags) | (stored & threading::STICKY_FLAG_BITS);
        // A full flag pass reports every message; most are unchanged.
        if stored == encoded {
            return Ok(());
        }
        transaction
            .execute(
                "UPDATE messages SET flags = ?1 WHERE id = ?2",
                params![encoded, message_id.as_str()],
            )
            .map_err(storage_error)?;
        refresh_counts_of(&transaction, [mailbox_id])?;
        transaction.commit().map_err(storage_error)
    }

    fn reconcile_remote_mailbox(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        active_identities: &[RemoteMessageIdentity],
    ) -> Result<Vec<MessageAttachment>, ApplicationError> {
        if remote_mailbox.is_empty()
            || active_identities
                .iter()
                .any(|identity| !identity.is_complete())
        {
            return Err(ApplicationError::Storage(
                "remote mailbox snapshot is invalid".into(),
            ));
        }
        let active_identities = active_identities.iter().collect::<HashSet<_>>();
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let stale_message_ids =
            mailbox_remote_identities(&transaction, account_id, remote_mailbox)?
                .into_iter()
                .filter(|(_, identity)| !active_identities.contains(identity))
                .map(|(message_id, _)| message_id)
                .collect::<Vec<_>>();

        let removed_attachments = delete_remote_message_ids(&transaction, &stale_message_ids)?;
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)?;
        Ok(removed_attachments)
    }

    fn remove_vanished_remote_messages(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        vanished_identities: &[RemoteMessageIdentity],
    ) -> Result<Vec<MessageAttachment>, ApplicationError> {
        if remote_mailbox.is_empty()
            || vanished_identities
                .iter()
                .any(|identity| !identity.is_complete())
        {
            return Err(ApplicationError::Storage(
                "vanished remote identity set is invalid".into(),
            ));
        }
        if vanished_identities.is_empty() {
            return Ok(Vec::new());
        }
        let vanished_identities = vanished_identities.iter().collect::<HashSet<_>>();
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let vanished_message_ids =
            mailbox_remote_identities(&transaction, account_id, remote_mailbox)?
                .into_iter()
                .filter(|(_, identity)| vanished_identities.contains(identity))
                .map(|(message_id, _)| message_id)
                .collect::<Vec<_>>();
        let removed_attachments = delete_remote_message_ids(&transaction, &vanished_message_ids)?;
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)?;
        Ok(removed_attachments)
    }

    fn pending_mail_mutations(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingMailMutation>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT message_id, account_id, source_mailbox, target_mailbox,
                        uid_validity, remote_uid, remote_id, seen, flagged,
                        answered, forwarded
                 FROM pending_mail_mutations
                 WHERE account_id = ?1
                 ORDER BY updated_at_ms, message_id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, String>(2)?,
                    row.get::<_, Option<String>>(3)?,
                    row.get::<_, Option<u32>>(4)?,
                    row.get::<_, Option<u32>>(5)?,
                    row.get::<_, Option<String>>(6)?,
                    row.get::<_, bool>(7)?,
                    row.get::<_, bool>(8)?,
                    row.get::<_, bool>(9)?,
                    row.get::<_, bool>(10)?,
                ))
            })
            .map_err(storage_error)?;

        rows.map(|row| {
            let (
                message_id,
                account_id,
                source_mailbox,
                target_mailbox,
                uid_validity,
                remote_uid,
                provider_id,
                seen,
                flagged,
                answered,
                forwarded,
            ) = row.map_err(storage_error)?;
            Ok(PendingMailMutation {
                message_id: MessageId::parse(message_id).map_err(invalid_data)?,
                account_id: AccountId::parse(account_id).map_err(invalid_data)?,
                source_mailbox,
                target_mailbox,
                identity: identity_from_columns(uid_validity, remote_uid, provider_id)?,
                seen,
                flagged,
                marks: ReplyMarks {
                    answered,
                    forwarded,
                },
            })
        })
        .collect()
    }

    fn complete_mail_mutation(
        &mut self,
        message_id: &MessageId,
        remove_local_message: bool,
    ) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let pending_exists: bool = transaction
            .query_row(
                "SELECT EXISTS(
                    SELECT 1 FROM pending_mail_mutations WHERE message_id = ?1
                 )",
                [message_id.as_str()],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if !pending_exists {
            return Err(ApplicationError::NotFound);
        }

        if remove_local_message {
            transaction
                .execute("DELETE FROM messages WHERE id = ?1", [message_id.as_str()])
                .map_err(storage_error)?;
        } else {
            transaction
                .execute(
                    "DELETE FROM pending_mail_mutations WHERE message_id = ?1",
                    [message_id.as_str()],
                )
                .map_err(storage_error)?;
        }
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)
    }

    fn relocate_moved_message(
        &mut self,
        message_id: &MessageId,
        remote_mailbox: &str,
        identity: &RemoteMessageIdentity,
    ) -> Result<bool, ApplicationError> {
        if remote_mailbox.is_empty() || !identity.is_complete() {
            return Err(ApplicationError::Storage(
                "moved message identity is incomplete".into(),
            ));
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let pending = transaction
            .query_row(
                "SELECT account_id, source_mailbox, target_mailbox
                 FROM pending_mail_mutations WHERE message_id = ?1",
                [message_id.as_str()],
                |row| {
                    Ok((
                        row.get::<_, String>(0)?,
                        row.get::<_, String>(1)?,
                        row.get::<_, Option<String>>(2)?,
                    ))
                },
            )
            .optional()
            .map_err(storage_error)?;
        let Some((account_id, source_mailbox, target_mailbox)) = pending else {
            return Err(ApplicationError::NotFound);
        };
        let (uid_validity, remote_uid, provider_id) = identity_columns(identity);
        let taken: bool = transaction
            .query_row(
                "SELECT EXISTS(
                    SELECT 1 FROM remote_messages
                    WHERE account_id = ?1 AND remote_mailbox = ?2
                      AND uid_validity IS ?3 AND remote_uid IS ?4 AND remote_id IS ?5
                      AND message_id <> ?6
                 )",
                params![
                    account_id,
                    remote_mailbox,
                    uid_validity,
                    remote_uid,
                    provider_id,
                    message_id.as_str()
                ],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if taken {
            return Ok(false);
        }
        let relocated = transaction
            .execute(
                "UPDATE remote_messages
                 SET remote_mailbox = ?2, uid_validity = ?3, remote_uid = ?4, remote_id = ?5
                 WHERE message_id = ?1",
                params![
                    message_id.as_str(),
                    remote_mailbox,
                    uid_validity,
                    remote_uid,
                    provider_id
                ],
            )
            .map_err(storage_error)?;
        if relocated == 0 {
            return Ok(false);
        }
        // The user may have moved the message again while it was on its way.
        let wanted_mailbox = target_mailbox.unwrap_or(source_mailbox);
        if wanted_mailbox == remote_mailbox {
            transaction
                .execute(
                    "DELETE FROM pending_mail_mutations WHERE message_id = ?1",
                    [message_id.as_str()],
                )
                .map_err(storage_error)?;
        } else {
            transaction
                .execute(
                    "UPDATE pending_mail_mutations
                     SET source_mailbox = ?2, target_mailbox = ?3,
                         uid_validity = ?4, remote_uid = ?5, remote_id = ?6
                     WHERE message_id = ?1",
                    params![
                        message_id.as_str(),
                        remote_mailbox,
                        wanted_mailbox,
                        uid_validity,
                        remote_uid,
                        provider_id
                    ],
                )
                .map_err(storage_error)?;
        }
        refresh_mailbox_counts(&transaction)?;
        transaction.commit().map_err(storage_error)?;
        Ok(true)
    }

    fn pending_draft_operations(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingDraftOperation>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT message_id, account_id, target_mailbox, operation,
                        previous_remote_mailbox, previous_uid_validity,
                        previous_remote_uid, previous_remote_id
                 FROM pending_draft_operations
                 WHERE account_id = ?1
                 ORDER BY updated_at_ms, message_id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([account_id.as_str()], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, String>(2)?,
                    row.get::<_, String>(3)?,
                    row.get::<_, Option<String>>(4)?,
                    row.get::<_, Option<u32>>(5)?,
                    row.get::<_, Option<u32>>(6)?,
                    row.get::<_, Option<String>>(7)?,
                ))
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let (message_id, account_id, target_mailbox, action, mailbox, validity, uid, id) =
                row.map_err(storage_error)?;
            let previous_remote = match (mailbox, validity, uid, id) {
                (Some(remote_mailbox), validity, uid, id)
                    if validity.is_some() || uid.is_some() || id.is_some() =>
                {
                    Some(RemoteMessageMetadata {
                        message_id: MessageId::parse(&message_id).map_err(invalid_data)?,
                        account_id: AccountId::parse(&account_id).map_err(invalid_data)?,
                        remote_mailbox,
                        identity: identity_from_columns(validity, uid, id)?,
                        catalog_complete: true,
                        body_requested: true,
                        body_complete: true,
                    })
                }
                (None, None, None, None) => None,
                _ => {
                    return Err(ApplicationError::Storage(
                        "pending draft has a partial remote identity".into(),
                    ));
                }
            };
            let action = match action.as_str() {
                "upsert" => PendingDraftAction::Upsert,
                "delete" => PendingDraftAction::Delete,
                other => {
                    return Err(ApplicationError::Storage(format!(
                        "unknown pending draft action: {other}"
                    )));
                }
            };
            Ok(PendingDraftOperation {
                message_id: MessageId::parse(message_id).map_err(invalid_data)?,
                account_id: AccountId::parse(account_id).map_err(invalid_data)?,
                target_mailbox,
                action,
                previous_remote,
            })
        })
        .collect()
    }

    fn complete_draft_operation(
        &mut self,
        message_id: &MessageId,
        uploaded_remote: Option<&RemoteMessageMetadata>,
    ) -> Result<(), ApplicationError> {
        if uploaded_remote.is_some_and(|remote| remote.message_id != *message_id) {
            return Err(ApplicationError::Storage(
                "uploaded draft identity belongs to another message".into(),
            ));
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let pending_exists: bool = transaction
            .query_row(
                "SELECT EXISTS(
                    SELECT 1 FROM pending_draft_operations WHERE message_id = ?1
                 )",
                [message_id.as_str()],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if !pending_exists {
            return Err(ApplicationError::NotFound);
        }
        if let Some(remote) = uploaded_remote {
            if remote.remote_mailbox.is_empty() || !remote.identity.is_complete() {
                return Err(ApplicationError::Storage(
                    "uploaded draft identity is incomplete".into(),
                ));
            }
            let (uid_validity, remote_uid, provider_id) = identity_columns(&remote.identity);
            transaction
                .execute(
                    "INSERT INTO remote_messages (
                        message_id, account_id, remote_mailbox, uid_validity,
                        remote_uid, remote_id, catalog_complete, body_requested,
                        body_complete
                     ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, 1, 1, 1)
                     ON CONFLICT(message_id) DO UPDATE SET
                        account_id = excluded.account_id,
                        remote_mailbox = excluded.remote_mailbox,
                        uid_validity = excluded.uid_validity,
                        remote_uid = excluded.remote_uid,
                        remote_id = excluded.remote_id,
                        catalog_complete = 1,
                        body_requested = 1,
                        body_complete = 1",
                    params![
                        message_id.as_str(),
                        remote.account_id.as_str(),
                        remote.remote_mailbox,
                        uid_validity,
                        remote_uid,
                        provider_id,
                    ],
                )
                .map_err(storage_error)?;
        } else {
            transaction
                .execute(
                    "DELETE FROM remote_messages WHERE message_id = ?1",
                    [message_id.as_str()],
                )
                .map_err(storage_error)?;
        }
        transaction
            .execute(
                "DELETE FROM pending_draft_operations WHERE message_id = ?1",
                [message_id.as_str()],
            )
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)
    }

    fn pending_mail_mutation_count(&self) -> Result<u32, ApplicationError> {
        self.connection()?
            .query_row(
                "SELECT
                    (SELECT COUNT(*) FROM pending_mail_mutations) +
                    (SELECT COUNT(*) FROM pending_draft_operations)",
                [],
                |row| row.get(0),
            )
            .map_err(storage_error)
    }
}

impl WorkspaceStore for SqliteMailStore {
    fn dark_mode_enabled(&self) -> Result<bool, ApplicationError> {
        let connection = self.connection()?;
        let value = connection
            .query_row(
                "SELECT value FROM workspace_preferences WHERE key = ?1",
                [DARK_MODE_KEY],
                |row| row.get::<_, String>(0),
            )
            .optional()
            .map_err(storage_error)?;
        match value.as_deref() {
            None | Some("0") => Ok(false),
            Some("1") => Ok(true),
            Some(_) => Err(ApplicationError::Storage(
                "dark-mode preference contains an invalid value".into(),
            )),
        }
    }

    fn offline_mail_policies(
        &self,
    ) -> Result<Vec<(AccountId, OfflineMailPolicy)>, ApplicationError> {
        let value = self
            .workspace_preference(OFFLINE_MAIL_KEY)?
            .unwrap_or_default();
        value
            .lines()
            .filter(|line| !line.is_empty())
            .map(decode_offline_mail_policy)
            .collect()
    }

    fn save_offline_mail_policy(
        &mut self,
        account_id: &AccountId,
        policy: OfflineMailPolicy,
    ) -> Result<(), ApplicationError> {
        let accounts = self
            .list_mail_accounts()?
            .into_iter()
            .map(|account| account.id)
            .collect::<HashSet<_>>();
        if !accounts.contains(account_id) {
            return Err(ApplicationError::NotFound);
        }
        // Entries of removed accounts are dropped on the way.
        let mut policies = self
            .offline_mail_policies()?
            .into_iter()
            .filter(|(id, _)| id != account_id && accounts.contains(id))
            .collect::<Vec<_>>();
        policies.push((account_id.clone(), policy));
        let value = policies
            .iter()
            .map(|(id, policy)| {
                format!(
                    "{id}\t{}\t{}",
                    policy.period.as_str(),
                    u8::from(policy.attachments)
                )
            })
            .collect::<Vec<_>>()
            .join("\n");
        self.save_workspace_preference(OFFLINE_MAIL_KEY, &value)
    }

    fn save_dark_mode_enabled(&mut self, enabled: bool) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "INSERT INTO workspace_preferences (key, value)
                 VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![DARK_MODE_KEY, if enabled { "1" } else { "0" }],
            )
            .map_err(storage_error)?;
        Ok(())
    }

    fn pane_widths(&self) -> Result<Option<PaneWidths>, ApplicationError> {
        // Stored as "folder,list"; anything unreadable falls back to the
        // default layout instead of failing the workspace.
        Ok(self
            .workspace_preference(PANE_WIDTHS_KEY)?
            .and_then(|value| {
                let (folder, list) = value.split_once(',')?;
                Some(PaneWidths {
                    folder_pane: folder.trim().parse().ok()?,
                    message_list: list.trim().parse().ok()?,
                })
            }))
    }

    fn save_pane_widths(&mut self, widths: PaneWidths) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "INSERT INTO workspace_preferences (key, value)
                 VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![
                    PANE_WIDTHS_KEY,
                    format!("{},{}", widths.folder_pane, widths.message_list)
                ],
            )
            .map_err(storage_error)?;
        Ok(())
    }

    fn spaces(&self) -> Result<Vec<WorkspaceSpace>, ApplicationError> {
        let value = self.workspace_preference(SPACES_KEY)?.unwrap_or_default();
        value
            .lines()
            .filter(|line| !line.is_empty())
            .map(decode_space)
            .collect()
    }

    fn save_spaces(&mut self, spaces: &[WorkspaceSpace]) -> Result<(), ApplicationError> {
        validate_spaces(spaces).map_err(ApplicationError::Storage)?;
        let value = spaces
            .iter()
            .map(encode_space)
            .collect::<Vec<_>>()
            .join("\n");
        self.save_workspace_preference(SPACES_KEY, &value)
    }

    fn active_space_id(&self) -> Result<Option<String>, ApplicationError> {
        Ok(self
            .workspace_preference(ACTIVE_SPACE_KEY)?
            .filter(|value| !value.is_empty()))
    }

    fn save_active_space_id(&mut self, space_id: Option<&str>) -> Result<(), ApplicationError> {
        if let Some(id) = space_id
            && (id.is_empty() || id.len() > 64 || id.chars().any(char::is_control))
        {
            return Err(ApplicationError::Storage("invalid space id".into()));
        }
        self.save_workspace_preference(ACTIVE_SPACE_KEY, space_id.unwrap_or_default())
    }

    fn recipient_suggestions(&self) -> Result<Option<String>, ApplicationError> {
        self.workspace_preference(RECIPIENT_SUGGESTIONS_KEY)
    }

    fn save_recipient_suggestions(&mut self, value: &str) -> Result<(), ApplicationError> {
        save_bounded_preference(
            self,
            RECIPIENT_SUGGESTIONS_KEY,
            value,
            "the list of recipient suggestions",
        )
    }

    fn ai_access_settings(&self) -> Result<Option<String>, ApplicationError> {
        self.workspace_preference(AI_ACCESS_SETTINGS_KEY)
    }

    fn save_ai_access_settings(&mut self, value: &str) -> Result<(), ApplicationError> {
        save_bounded_preference(self, AI_ACCESS_SETTINGS_KEY, value, "AI access settings")
    }

    fn ai_access_log(&self) -> Result<Option<String>, ApplicationError> {
        self.workspace_preference(AI_ACCESS_LOG_KEY)
    }

    fn save_ai_access_log(&mut self, value: &str) -> Result<(), ApplicationError> {
        save_bounded_preference(self, AI_ACCESS_LOG_KEY, value, "the AI access log")
    }

    fn sent_recipient_lists(&self, limit: u32) -> Result<Vec<SentRecipients>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT
                    message_recipients.to_recipients || ', ' ||
                    message_recipients.cc_recipients || ', ' ||
                    message_recipients.bcc_recipients,
                    messages.received_at_ms
                 FROM messages
                 JOIN mailboxes ON mailboxes.id = messages.mailbox_id
                 JOIN message_recipients ON message_recipients.message_id = messages.id
                 WHERE mailboxes.role = 'sent'
                 ORDER BY messages.received_at_ms DESC, messages.id
                 LIMIT ?1",
            )
            .map_err(storage_error)?;
        statement
            .query_map([limit], |row| {
                Ok(SentRecipients {
                    recipients: row.get(0)?,
                    sent_at_ms: row.get(1)?,
                })
            })
            .map_err(storage_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage_error)
    }

    fn favorite_mailbox_ids(&self) -> Result<Option<Vec<MailboxId>>, ApplicationError> {
        let connection = self.connection()?;
        let value = connection
            .query_row(
                "SELECT value FROM workspace_preferences WHERE key = ?1",
                [FAVORITE_MAILBOXES_KEY],
                |row| row.get::<_, String>(0),
            )
            .optional()
            .map_err(storage_error)?;
        value
            .map(|value| {
                if value.is_empty() {
                    return Ok(Vec::new());
                }
                value
                    .lines()
                    .map(|id| MailboxId::parse(id).map_err(invalid_data))
                    .collect()
            })
            .transpose()
    }

    fn save_favorite_mailbox_ids(
        &mut self,
        mailbox_ids: &[MailboxId],
    ) -> Result<(), ApplicationError> {
        if mailbox_ids.len() > 100 {
            return Err(ApplicationError::Storage(
                "favorite mailbox count exceeds 100".into(),
            ));
        }
        let unique = mailbox_ids
            .iter()
            .map(MailboxId::as_str)
            .collect::<HashSet<_>>();
        if unique.len() != mailbox_ids.len() {
            return Err(ApplicationError::Storage(
                "favorite mailboxes contain a duplicate".into(),
            ));
        }
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        for mailbox_id in mailbox_ids {
            let exists: bool = transaction
                .query_row(
                    "SELECT EXISTS(SELECT 1 FROM mailboxes WHERE id = ?1)",
                    [mailbox_id.as_str()],
                    |row| row.get(0),
                )
                .map_err(storage_error)?;
            if !exists {
                return Err(ApplicationError::NotFound);
            }
        }
        let value = mailbox_ids
            .iter()
            .map(MailboxId::as_str)
            .collect::<Vec<_>>()
            .join("\n");
        transaction
            .execute(
                "INSERT INTO workspace_preferences (key, value)
                 VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![FAVORITE_MAILBOXES_KEY, value],
            )
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)
    }

    fn collapsed_mailbox_ids(&self) -> Result<Vec<MailboxId>, ApplicationError> {
        let connection = self.connection()?;
        let value = connection
            .query_row(
                "SELECT value FROM workspace_preferences WHERE key = ?1",
                [COLLAPSED_MAILBOXES_KEY],
                |row| row.get::<_, String>(0),
            )
            .optional()
            .map_err(storage_error)?;
        value
            .unwrap_or_default()
            .lines()
            .filter(|line| !line.is_empty())
            .map(|id| MailboxId::parse(id).map_err(invalid_data))
            .collect()
    }

    fn save_collapsed_mailbox_ids(
        &mut self,
        mailbox_ids: &[MailboxId],
    ) -> Result<(), ApplicationError> {
        if mailbox_ids.len() > 1_000 {
            return Err(ApplicationError::Storage(
                "collapsed mailbox count exceeds 1000".into(),
            ));
        }
        let unique = mailbox_ids
            .iter()
            .map(MailboxId::as_str)
            .collect::<HashSet<_>>();
        if unique.len() != mailbox_ids.len() {
            return Err(ApplicationError::Storage(
                "collapsed mailboxes contain a duplicate".into(),
            ));
        }
        // Unknown identifiers are tolerated: a folder may disappear from the
        // server while its collapsed state is still stored. The bridge filters
        // the set against the current mailbox list when loading a snapshot.
        let value = mailbox_ids
            .iter()
            .map(MailboxId::as_str)
            .collect::<Vec<_>>()
            .join("\n");
        self.connection()?
            .execute(
                "INSERT INTO workspace_preferences (key, value)
                 VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![COLLAPSED_MAILBOXES_KEY, value],
            )
            .map_err(storage_error)?;
        Ok(())
    }

    fn mailbox_order_ids(&self) -> Result<Vec<MailboxId>, ApplicationError> {
        let connection = self.connection()?;
        let value = connection
            .query_row(
                "SELECT value FROM workspace_preferences WHERE key = ?1",
                [MAILBOX_ORDER_KEY],
                |row| row.get::<_, String>(0),
            )
            .optional()
            .map_err(storage_error)?;
        value
            .unwrap_or_default()
            .lines()
            .filter(|line| !line.is_empty())
            .map(|id| MailboxId::parse(id).map_err(invalid_data))
            .collect()
    }

    fn save_mailbox_order_ids(
        &mut self,
        mailbox_ids: &[MailboxId],
    ) -> Result<(), ApplicationError> {
        if mailbox_ids.len() > 2_000 {
            return Err(ApplicationError::Storage(
                "ordered mailbox count exceeds 2000".into(),
            ));
        }
        let unique = mailbox_ids
            .iter()
            .map(MailboxId::as_str)
            .collect::<HashSet<_>>();
        if unique.len() != mailbox_ids.len() {
            return Err(ApplicationError::Storage(
                "ordered mailboxes contain a duplicate".into(),
            ));
        }
        // Unknown identifiers are tolerated for the same reason as collapsed
        // folders: the bridge filters them against the current mailbox list.
        let value = mailbox_ids
            .iter()
            .map(MailboxId::as_str)
            .collect::<Vec<_>>()
            .join("\n");
        self.connection()?
            .execute(
                "INSERT INTO workspace_preferences (key, value)
                 VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![MAILBOX_ORDER_KEY, value],
            )
            .map_err(storage_error)?;
        Ok(())
    }

    fn account_order_ids(&self) -> Result<Vec<AccountId>, ApplicationError> {
        self.workspace_preference(ACCOUNT_ORDER_KEY)?
            .unwrap_or_default()
            .lines()
            .filter(|line| !line.is_empty())
            .map(|id| AccountId::parse(id).map_err(invalid_data))
            .collect()
    }

    fn save_account_order_ids(
        &mut self,
        account_ids: &[AccountId],
    ) -> Result<(), ApplicationError> {
        if account_ids.len() > 1_000 {
            return Err(ApplicationError::Storage(
                "ordered account count exceeds 1000".into(),
            ));
        }
        let ids = account_ids
            .iter()
            .map(AccountId::as_str)
            .collect::<Vec<_>>();
        if ids.iter().collect::<HashSet<_>>().len() != ids.len() {
            return Err(ApplicationError::Storage(
                "ordered accounts contain a duplicate".into(),
            ));
        }
        // Unknown identifiers are tolerated: they only rank accounts that
        // exist, so one of a removed account has no effect.
        self.save_workspace_preference(ACCOUNT_ORDER_KEY, &ids.join("\n"))
    }

    fn list_calendar_events(&self) -> Result<Vec<CalendarEvent>, ApplicationError> {
        self.query_calendar_events(None)
    }

    fn find_calendar_event(
        &self,
        event_id: &WorkspaceItemId,
    ) -> Result<Option<CalendarEvent>, ApplicationError> {
        Ok(self.query_calendar_events(Some(event_id))?.pop())
    }

    fn save_calendar_event(&mut self, event: &CalendarEvent) -> Result<(), ApplicationError> {
        if event.ends_at_ms <= event.starts_at_ms {
            return Err(ApplicationError::Storage(
                "calendar event must end after it starts".into(),
            ));
        }
        if event
            .recurrence
            .as_ref()
            .is_some_and(|recurrence| recurrence.interval == 0)
        {
            return Err(ApplicationError::Storage(
                "recurrence interval must be at least 1".into(),
            ));
        }
        let recurrence = event.recurrence.as_ref();
        self.connection()?
            .execute(
                "INSERT INTO calendar_events (
                    id, title, starts_at_ms, ends_at_ms, all_day, location, description,
                    reminder_minutes_before, reminder_dismissed_through_ms,
                    recurrence_frequency, recurrence_interval, recurrence_weekdays,
                    recurrence_until_ms, recurrence_count, exception_dates,
                    collection_id, uid, remote_href, etag, dirty
                 )
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15,
                         ?16, ?17, ?18, ?19, ?20)
                 ON CONFLICT(id) DO UPDATE SET
                    title = excluded.title,
                    starts_at_ms = excluded.starts_at_ms,
                    ends_at_ms = excluded.ends_at_ms,
                    all_day = excluded.all_day,
                    location = excluded.location,
                    description = excluded.description,
                    reminder_minutes_before = excluded.reminder_minutes_before,
                    reminder_dismissed_through_ms = excluded.reminder_dismissed_through_ms,
                    recurrence_frequency = excluded.recurrence_frequency,
                    recurrence_interval = excluded.recurrence_interval,
                    recurrence_weekdays = excluded.recurrence_weekdays,
                    recurrence_until_ms = excluded.recurrence_until_ms,
                    recurrence_count = excluded.recurrence_count,
                    exception_dates = excluded.exception_dates,
                    collection_id = excluded.collection_id,
                    uid = excluded.uid,
                    remote_href = excluded.remote_href,
                    etag = excluded.etag,
                    dirty = excluded.dirty",
                params![
                    event.id.as_str(),
                    event.title,
                    event.starts_at_ms,
                    event.ends_at_ms,
                    event.all_day,
                    event.location,
                    event.description,
                    event.reminder_minutes_before,
                    event.reminder_dismissed_through_ms,
                    recurrence.map(|recurrence| recurrence_frequency_key(recurrence.frequency)),
                    recurrence.map_or(1, |recurrence| recurrence.interval),
                    recurrence.map_or_else(String::new, |recurrence| {
                        recurrence
                            .weekdays
                            .iter()
                            .map(ToString::to_string)
                            .collect::<Vec<_>>()
                            .join(",")
                    }),
                    recurrence.and_then(|recurrence| recurrence.until_ms),
                    recurrence.and_then(|recurrence| recurrence.count),
                    event.exception_dates.join("\n"),
                    event.sync.collection_id.as_ref().map(CollectionId::as_str),
                    event.sync.uid,
                    event.sync.remote_href,
                    event.sync.etag,
                    event.sync.dirty,
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn delete_calendar_event(
        &mut self,
        event_id: &WorkspaceItemId,
    ) -> Result<(), ApplicationError> {
        self.delete_workspace_item("calendar_events", event_id)
    }

    fn list_tasks(&self) -> Result<Vec<TaskItem>, ApplicationError> {
        self.query_tasks(None)
    }

    fn find_task(&self, task_id: &WorkspaceItemId) -> Result<Option<TaskItem>, ApplicationError> {
        Ok(self.query_tasks(Some(task_id))?.pop())
    }

    fn save_task(&mut self, task: &TaskItem) -> Result<(), ApplicationError> {
        let categories = task
            .categories
            .as_ref()
            .map(serde_json::to_string)
            .transpose()
            .map_err(invalid_data)?;
        self.connection()?
            .execute(
                "INSERT INTO tasks (
                    id, title, description, starts_at_ms, due_at_ms, status, priority,
                    reminder_at_ms, reminder_dismissed, completed_at_ms,
                    collection_id, uid, remote_href, etag, dirty, categories
                 )
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16)
                 ON CONFLICT(id) DO UPDATE SET
                    title = excluded.title,
                    description = excluded.description,
                    starts_at_ms = excluded.starts_at_ms,
                    due_at_ms = excluded.due_at_ms,
                    status = excluded.status,
                    priority = excluded.priority,
                    reminder_at_ms = excluded.reminder_at_ms,
                    reminder_dismissed = excluded.reminder_dismissed,
                    completed_at_ms = excluded.completed_at_ms,
                    collection_id = excluded.collection_id,
                    uid = excluded.uid,
                    remote_href = excluded.remote_href,
                    etag = excluded.etag,
                    dirty = excluded.dirty,
                    categories = excluded.categories",
                params![
                    task.id.as_str(),
                    task.title,
                    task.description,
                    task.starts_at_ms,
                    task.due_at_ms,
                    task_status_key(task.status),
                    task_priority_key(task.priority),
                    task.reminder_at_ms,
                    task.reminder_dismissed,
                    task.completed_at_ms,
                    task.sync.collection_id.as_ref().map(CollectionId::as_str),
                    task.sync.uid,
                    task.sync.remote_href,
                    task.sync.etag,
                    task.sync.dirty,
                    categories,
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn delete_task(&mut self, task_id: &WorkspaceItemId) -> Result<(), ApplicationError> {
        self.delete_workspace_item("tasks", task_id)
    }

    fn list_contacts(&self) -> Result<Vec<Contact>, ApplicationError> {
        self.query_contacts(None)
    }

    fn find_contact(
        &self,
        contact_id: &WorkspaceItemId,
    ) -> Result<Option<Contact>, ApplicationError> {
        Ok(self.query_contacts(Some(contact_id))?.pop())
    }

    fn save_contact(&mut self, contact: &Contact) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        transaction
            .execute(
                "INSERT INTO contacts (
                    id, display_name, company, job_title, birthday, website, notes,
                    collection_id, uid, remote_href, etag, dirty
                 )
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)
                 ON CONFLICT(id) DO UPDATE SET
                    display_name = excluded.display_name,
                    company = excluded.company,
                    job_title = excluded.job_title,
                    birthday = excluded.birthday,
                    website = excluded.website,
                    notes = excluded.notes,
                    collection_id = excluded.collection_id,
                    uid = excluded.uid,
                    remote_href = excluded.remote_href,
                    etag = excluded.etag,
                    dirty = excluded.dirty",
                params![
                    contact.id.as_str(),
                    contact.name,
                    contact.company,
                    contact.job_title,
                    contact.birthday,
                    contact.website,
                    contact.notes,
                    contact
                        .sync
                        .collection_id
                        .as_ref()
                        .map(CollectionId::as_str),
                    contact.sync.uid,
                    contact.sync.remote_href,
                    contact.sync.etag,
                    contact.sync.dirty,
                ],
            )
            .map_err(storage_error)?;
        for table in ["contact_emails", "contact_phones", "contact_addresses"] {
            transaction
                .execute(
                    &format!("DELETE FROM {table} WHERE contact_id = ?1"),
                    [contact.id.as_str()],
                )
                .map_err(storage_error)?;
        }
        for (email, position) in contact.emails.iter().zip(0_i64..) {
            transaction
                .execute(
                    "INSERT INTO contact_emails (contact_id, position, label, address)
                     VALUES (?1, ?2, ?3, ?4)",
                    params![
                        contact.id.as_str(),
                        position,
                        contact_label_key(email.label),
                        email.address.address(),
                    ],
                )
                .map_err(storage_error)?;
        }
        for (phone, position) in contact.phones.iter().zip(0_i64..) {
            transaction
                .execute(
                    "INSERT INTO contact_phones (contact_id, position, label, number)
                     VALUES (?1, ?2, ?3, ?4)",
                    params![
                        contact.id.as_str(),
                        position,
                        contact_label_key(phone.label),
                        phone.number,
                    ],
                )
                .map_err(storage_error)?;
        }
        for (address, position) in contact.addresses.iter().zip(0_i64..) {
            transaction
                .execute(
                    "INSERT INTO contact_addresses (
                        contact_id, position, label, street, postal_code, city, country
                     )
                     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)",
                    params![
                        contact.id.as_str(),
                        position,
                        contact_label_key(address.label),
                        address.street,
                        address.postal_code,
                        address.city,
                        address.country,
                    ],
                )
                .map_err(storage_error)?;
        }
        transaction.commit().map_err(storage_error)
    }

    fn delete_contact(&mut self, contact_id: &WorkspaceItemId) -> Result<(), ApplicationError> {
        self.delete_workspace_item("contacts", contact_id)
    }
}

impl SqliteMailStore {
    /// Deletes one event, task, or contact. A record with a server copy
    /// leaves a pending remote deletion behind so the next synchronization
    /// removes it there as well.
    fn delete_workspace_item(
        &mut self,
        table: &str,
        item_id: &WorkspaceItemId,
    ) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let remote: Option<(Option<String>, Option<String>, Option<String>)> = transaction
            .query_row(
                &format!("SELECT collection_id, remote_href, etag FROM {table} WHERE id = ?1"),
                [item_id.as_str()],
                |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
            )
            .optional()
            .map_err(storage_error)?;
        let Some((collection_id, remote_href, etag)) = remote else {
            return Err(ApplicationError::NotFound);
        };
        if let (Some(collection_id), Some(href)) = (collection_id, remote_href) {
            transaction
                .execute(
                    "INSERT INTO dav_deleted_items (collection_id, href, etag)
                     VALUES (?1, ?2, ?3)
                     ON CONFLICT(collection_id, href) DO UPDATE SET etag = excluded.etag",
                    params![collection_id, href, etag],
                )
                .map_err(storage_error)?;
        }
        transaction
            .execute(
                &format!("DELETE FROM {table} WHERE id = ?1"),
                [item_id.as_str()],
            )
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)
    }

    fn query_calendar_events(
        &self,
        only: Option<&WorkspaceItemId>,
    ) -> Result<Vec<CalendarEvent>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, title, starts_at_ms, ends_at_ms, all_day, location, description,
                        reminder_minutes_before, reminder_dismissed_through_ms,
                        recurrence_frequency, recurrence_interval, recurrence_weekdays,
                        recurrence_until_ms, recurrence_count, exception_dates,
                        collection_id, uid, remote_href, etag, dirty
                 FROM calendar_events
                 WHERE ?1 IS NULL OR id = ?1
                 ORDER BY starts_at_ms, id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([only.map(WorkspaceItemId::as_str)], |row| {
                Ok(CalendarEventRow {
                    id: row.get(0)?,
                    title: row.get(1)?,
                    starts_at_ms: row.get(2)?,
                    ends_at_ms: row.get(3)?,
                    all_day: row.get(4)?,
                    location: row.get(5)?,
                    description: row.get(6)?,
                    reminder_minutes_before: row.get(7)?,
                    reminder_dismissed_through_ms: row.get(8)?,
                    recurrence_frequency: row.get(9)?,
                    recurrence_interval: row.get(10)?,
                    recurrence_weekdays: row.get(11)?,
                    recurrence_until_ms: row.get(12)?,
                    recurrence_count: row.get(13)?,
                    exception_dates: row.get(14)?,
                    sync: sync_metadata_from_row(row, 15)?,
                })
            })
            .map_err(storage_error)?;

        rows.map(|row| {
            let row = row.map_err(storage_error)?;
            let recurrence = match row.recurrence_frequency {
                Some(frequency) => Some(Recurrence {
                    frequency: parse_recurrence_frequency(&frequency)?,
                    interval: row.recurrence_interval,
                    weekdays: row
                        .recurrence_weekdays
                        .split(',')
                        .filter(|part| !part.is_empty())
                        .map(|part| part.parse::<u8>().map_err(invalid_data))
                        .collect::<Result<Vec<_>, _>>()?,
                    until_ms: row.recurrence_until_ms,
                    count: row.recurrence_count,
                }),
                None => None,
            };
            Ok(CalendarEvent {
                id: WorkspaceItemId::parse(row.id).map_err(invalid_data)?,
                title: row.title,
                starts_at_ms: row.starts_at_ms,
                ends_at_ms: row.ends_at_ms,
                all_day: row.all_day,
                location: row.location,
                description: row.description,
                reminder_minutes_before: row.reminder_minutes_before,
                reminder_dismissed_through_ms: row.reminder_dismissed_through_ms,
                recurrence,
                exception_dates: row
                    .exception_dates
                    .lines()
                    .filter(|line| !line.is_empty())
                    .map(str::to_owned)
                    .collect(),
                sync: sync_metadata_from_columns(row.sync)?,
            })
        })
        .collect()
    }

    fn query_tasks(
        &self,
        only: Option<&WorkspaceItemId>,
    ) -> Result<Vec<TaskItem>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, title, description, starts_at_ms, due_at_ms, status, priority,
                        reminder_at_ms, reminder_dismissed, completed_at_ms,
                        collection_id, uid, remote_href, etag, dirty, categories
                 FROM tasks
                 WHERE ?1 IS NULL OR id = ?1
                 ORDER BY status = 'completed', due_at_ms IS NULL, due_at_ms, id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([only.map(WorkspaceItemId::as_str)], |row| {
                Ok(TaskRow {
                    id: row.get(0)?,
                    title: row.get(1)?,
                    description: row.get(2)?,
                    starts_at_ms: row.get(3)?,
                    due_at_ms: row.get(4)?,
                    status: row.get(5)?,
                    priority: row.get(6)?,
                    reminder_at_ms: row.get(7)?,
                    reminder_dismissed: row.get(8)?,
                    completed_at_ms: row.get(9)?,
                    sync: sync_metadata_from_row(row, 10)?,
                    categories: row.get(15)?,
                })
            })
            .map_err(storage_error)?;

        rows.map(|row| {
            let row = row.map_err(storage_error)?;
            Ok(TaskItem {
                id: WorkspaceItemId::parse(row.id).map_err(invalid_data)?,
                title: row.title,
                description: row.description,
                starts_at_ms: row.starts_at_ms,
                due_at_ms: row.due_at_ms,
                status: parse_task_status(&row.status)?,
                priority: parse_task_priority(&row.priority)?,
                reminder_at_ms: row.reminder_at_ms,
                reminder_dismissed: row.reminder_dismissed,
                completed_at_ms: row.completed_at_ms,
                categories: row
                    .categories
                    .map(|names| serde_json::from_str(&names))
                    .transpose()
                    .map_err(invalid_data)?,
                sync: sync_metadata_from_columns(row.sync)?,
            })
        })
        .collect()
    }

    fn query_contacts(
        &self,
        only: Option<&WorkspaceItemId>,
    ) -> Result<Vec<Contact>, ApplicationError> {
        let connection = self.connection()?;
        let mut emails = load_contact_details(
            &connection,
            "SELECT contact_id, label, address
             FROM contact_emails
             ORDER BY contact_id, position",
            |row| {
                Ok(ContactEmail {
                    label: parse_contact_label(&row.get::<_, String>(1).map_err(storage_error)?)?,
                    address: MailAddress::new(
                        row.get::<_, String>(2).map_err(storage_error)?,
                        None,
                    )
                    .map_err(invalid_data)?,
                })
            },
        )?;
        let mut phones = load_contact_details(
            &connection,
            "SELECT contact_id, label, number
             FROM contact_phones
             ORDER BY contact_id, position",
            |row| {
                Ok(ContactPhone {
                    label: parse_contact_label(&row.get::<_, String>(1).map_err(storage_error)?)?,
                    number: row.get(2).map_err(storage_error)?,
                })
            },
        )?;
        let mut addresses = load_contact_details(
            &connection,
            "SELECT contact_id, label, street, postal_code, city, country
             FROM contact_addresses
             ORDER BY contact_id, position",
            |row| {
                Ok(PostalAddress {
                    label: parse_contact_label(&row.get::<_, String>(1).map_err(storage_error)?)?,
                    street: row.get(2).map_err(storage_error)?,
                    postal_code: row.get(3).map_err(storage_error)?,
                    city: row.get(4).map_err(storage_error)?,
                    country: row.get(5).map_err(storage_error)?,
                })
            },
        )?;

        let mut statement = connection
            .prepare(
                "SELECT id, display_name, company, job_title, birthday, website, notes,
                        collection_id, uid, remote_href, etag, dirty
                 FROM contacts
                 WHERE ?1 IS NULL OR id = ?1
                 ORDER BY display_name COLLATE NOCASE, id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([only.map(WorkspaceItemId::as_str)], |row| {
                Ok(ContactRow {
                    id: row.get(0)?,
                    name: row.get(1)?,
                    company: row.get(2)?,
                    job_title: row.get(3)?,
                    birthday: row.get(4)?,
                    website: row.get(5)?,
                    notes: row.get(6)?,
                    sync: sync_metadata_from_row(row, 7)?,
                })
            })
            .map_err(storage_error)?;

        rows.map(|row| {
            let row = row.map_err(storage_error)?;
            Ok(Contact {
                emails: emails.remove(&row.id).unwrap_or_default(),
                phones: phones.remove(&row.id).unwrap_or_default(),
                addresses: addresses.remove(&row.id).unwrap_or_default(),
                id: WorkspaceItemId::parse(row.id).map_err(invalid_data)?,
                name: row.name,
                company: row.company,
                job_title: row.job_title,
                birthday: row.birthday,
                website: row.website,
                notes: row.notes,
                sync: sync_metadata_from_columns(row.sync)?,
            })
        })
        .collect()
    }
}

impl DavStore for SqliteMailStore {
    fn preserve_dav_conflict(
        &mut self,
        collection: &DavCollection,
        item_id: &WorkspaceItemId,
        kind: DavItemKind,
        href: &str,
        uid: &str,
    ) -> Result<(), ApplicationError> {
        self.preserve_conflict(collection, item_id, kind, href, uid)
    }

    fn list_dav_conflicts(
        &self,
        account_id: Option<&AccountId>,
    ) -> Result<Vec<DavConflict>, ApplicationError> {
        self.conflicts(account_id)
    }

    fn discard_redundant_dav_conflicts(&mut self) -> Result<usize, ApplicationError> {
        self.discard_redundant_conflicts()
    }

    fn list_dav_accounts(&self) -> Result<Vec<DavAccount>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, display_name, server_url, username, last_sync_at_ms
                 FROM dav_accounts
                 ORDER BY display_name COLLATE NOCASE, id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, String>(2)?,
                    row.get::<_, String>(3)?,
                    row.get::<_, Option<i64>>(4)?,
                ))
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let (id, display_name, server_url, username, last_sync_at_ms) =
                row.map_err(storage_error)?;
            Ok(DavAccount {
                id: AccountId::parse(id).map_err(invalid_data)?,
                display_name,
                server_url,
                username,
                last_sync_at_ms,
            })
        })
        .collect()
    }

    fn save_dav_account(&mut self, account: &DavAccount) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "INSERT INTO dav_accounts (id, display_name, server_url, username, last_sync_at_ms)
                 VALUES (?1, ?2, ?3, ?4, ?5)
                 ON CONFLICT(id) DO UPDATE SET
                    display_name = excluded.display_name,
                    server_url = excluded.server_url,
                    username = excluded.username,
                    last_sync_at_ms = excluded.last_sync_at_ms",
                params![
                    account.id.as_str(),
                    account.display_name,
                    account.server_url,
                    account.username,
                    account.last_sync_at_ms,
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn delete_dav_account(&mut self, account_id: &AccountId) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let deleted = transaction
            .execute(
                "DELETE FROM dav_accounts WHERE id = ?1",
                [account_id.as_str()],
            )
            .map_err(storage_error)?;
        if deleted == 0 {
            return Err(ApplicationError::NotFound);
        }
        // Collections have no foreign key to their account (see v22); their
        // records follow them through the collection foreign keys.
        transaction
            .execute(
                "DELETE FROM dav_collections WHERE account_id = ?1",
                [account_id.as_str()],
            )
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)
    }

    fn update_dav_account_last_sync(
        &mut self,
        account_id: &AccountId,
        timestamp_ms: i64,
    ) -> Result<(), ApplicationError> {
        let updated = self
            .connection()?
            .execute(
                "UPDATE dav_accounts SET last_sync_at_ms = ?2 WHERE id = ?1",
                params![account_id.as_str(), timestamp_ms],
            )
            .map_err(storage_error)?;
        if updated == 0 {
            return Err(ApplicationError::NotFound);
        }
        Ok(())
    }

    fn dav_secret(
        &self,
        account_id: &AccountId,
        key: &str,
    ) -> Result<Option<String>, ApplicationError> {
        validate_secret_key(key)?;
        self.connection()?
            .query_row(
                "SELECT value FROM dav_account_secrets WHERE account_id = ?1 AND key = ?2",
                params![account_id.as_str(), key],
                |row| row.get(0),
            )
            .optional()
            .map_err(storage_error)
    }

    fn set_dav_secret(
        &mut self,
        account_id: &AccountId,
        key: &str,
        value: &str,
    ) -> Result<(), ApplicationError> {
        validate_secret_key(key)?;
        if value.is_empty() {
            return Err(ApplicationError::Storage(
                "account secret must not be empty".into(),
            ));
        }
        self.connection()?
            .execute(
                "INSERT INTO dav_account_secrets (account_id, key, value)
                 VALUES (?1, ?2, ?3)
                 ON CONFLICT(account_id, key) DO UPDATE SET value = excluded.value",
                params![account_id.as_str(), key, value],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn list_dav_collections(&self) -> Result<Vec<DavCollection>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, account_id, kind, href, display_name, color, ctag, enabled, position
                 FROM dav_collections
                 ORDER BY account_id, position, display_name COLLATE NOCASE, id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([], |row| {
                Ok(DavCollectionRow {
                    id: row.get(0)?,
                    account_id: row.get(1)?,
                    kind: row.get(2)?,
                    href: row.get(3)?,
                    display_name: row.get(4)?,
                    color: row.get(5)?,
                    ctag: row.get(6)?,
                    enabled: row.get(7)?,
                    position: row.get(8)?,
                })
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let row = row.map_err(storage_error)?;
            Ok(DavCollection {
                id: CollectionId::parse(row.id).map_err(invalid_data)?,
                account_id: AccountId::parse(row.account_id).map_err(invalid_data)?,
                kind: parse_collection_kind(&row.kind)?,
                href: row.href,
                display_name: row.display_name,
                color: row.color,
                ctag: row.ctag,
                enabled: row.enabled,
                position: row.position,
            })
        })
        .collect()
    }

    fn save_dav_collection(&mut self, collection: &DavCollection) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "INSERT INTO dav_collections (
                    id, account_id, kind, href, display_name, color, ctag, enabled, position
                 )
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
                 ON CONFLICT(id) DO UPDATE SET
                    account_id = excluded.account_id,
                    kind = excluded.kind,
                    href = excluded.href,
                    display_name = excluded.display_name,
                    color = excluded.color,
                    ctag = excluded.ctag,
                    enabled = excluded.enabled,
                    position = excluded.position",
                params![
                    collection.id.as_str(),
                    collection.account_id.as_str(),
                    collection_kind_key(collection.kind),
                    collection.href,
                    collection.display_name,
                    collection.color,
                    collection.ctag,
                    collection.enabled,
                    collection.position,
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn delete_dav_collection(
        &mut self,
        collection_id: &CollectionId,
    ) -> Result<(), ApplicationError> {
        let deleted = self
            .connection()?
            .execute(
                "DELETE FROM dav_collections WHERE id = ?1",
                [collection_id.as_str()],
            )
            .map_err(storage_error)?;
        if deleted == 0 {
            return Err(ApplicationError::NotFound);
        }
        Ok(())
    }

    fn record_remote_deletion(
        &mut self,
        deletion: &RemoteDeletion,
    ) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "INSERT INTO dav_deleted_items (collection_id, href, etag)
                 VALUES (?1, ?2, ?3)
                 ON CONFLICT(collection_id, href) DO UPDATE SET etag = excluded.etag",
                params![
                    deletion.collection_id.as_str(),
                    deletion.href,
                    deletion.etag
                ],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn list_remote_deletions(
        &self,
        collection_id: &CollectionId,
    ) -> Result<Vec<RemoteDeletion>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT href, etag FROM dav_deleted_items
                 WHERE collection_id = ?1
                 ORDER BY href",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([collection_id.as_str()], |row| {
                Ok((row.get::<_, String>(0)?, row.get::<_, Option<String>>(1)?))
            })
            .map_err(storage_error)?;
        rows.map(|row| {
            let (href, etag) = row.map_err(storage_error)?;
            Ok(RemoteDeletion {
                collection_id: collection_id.clone(),
                href,
                etag,
            })
        })
        .collect()
    }

    fn clear_remote_deletion(
        &mut self,
        collection_id: &CollectionId,
        href: &str,
    ) -> Result<(), ApplicationError> {
        self.connection()?
            .execute(
                "DELETE FROM dav_deleted_items WHERE collection_id = ?1 AND href = ?2",
                params![collection_id.as_str(), href],
            )
            .map(|_| ())
            .map_err(storage_error)
    }
}

/// Loads one kind of contact detail for every contact, keyed by contact
/// identifier and in stored position order. Column 0 of `sql` is the
/// contact identifier; `map` reads the remaining columns.
fn load_contact_details<T>(
    connection: &Connection,
    sql: &str,
    map: impl Fn(&rusqlite::Row<'_>) -> Result<T, ApplicationError>,
) -> Result<HashMap<String, Vec<T>>, ApplicationError> {
    let mut statement = connection.prepare(sql).map_err(storage_error)?;
    let mut rows = statement.query([]).map_err(storage_error)?;
    let mut details: HashMap<String, Vec<T>> = HashMap::new();
    while let Some(row) = rows.next().map_err(storage_error)? {
        let contact_id: String = row.get(0).map_err(storage_error)?;
        details.entry(contact_id).or_default().push(map(row)?);
    }
    Ok(details)
}

/// Raw synchronization columns of a record, in the order `collection_id`,
/// `uid`, `remote_href`, `etag`, `dirty`.
type SyncColumns = (
    Option<String>,
    Option<String>,
    Option<String>,
    Option<String>,
    bool,
);

fn sync_metadata_from_row(row: &rusqlite::Row<'_>, first: usize) -> rusqlite::Result<SyncColumns> {
    Ok((
        row.get(first)?,
        row.get(first + 1)?,
        row.get(first + 2)?,
        row.get(first + 3)?,
        row.get(first + 4)?,
    ))
}

fn sync_metadata_from_columns(columns: SyncColumns) -> Result<SyncMetadata, ApplicationError> {
    let (collection_id, uid, remote_href, etag, dirty) = columns;
    Ok(SyncMetadata {
        collection_id: collection_id
            .map(CollectionId::parse)
            .transpose()
            .map_err(invalid_data)?,
        uid,
        remote_href,
        etag,
        dirty,
    })
}

struct CalendarEventRow {
    id: String,
    title: String,
    starts_at_ms: i64,
    ends_at_ms: i64,
    all_day: bool,
    location: Option<String>,
    description: Option<String>,
    reminder_minutes_before: Option<u32>,
    reminder_dismissed_through_ms: Option<i64>,
    recurrence_frequency: Option<String>,
    recurrence_interval: u32,
    recurrence_weekdays: String,
    recurrence_until_ms: Option<i64>,
    recurrence_count: Option<u32>,
    exception_dates: String,
    sync: SyncColumns,
}

struct TaskRow {
    id: String,
    title: String,
    description: Option<String>,
    starts_at_ms: Option<i64>,
    due_at_ms: Option<i64>,
    status: String,
    priority: String,
    reminder_at_ms: Option<i64>,
    reminder_dismissed: bool,
    completed_at_ms: Option<i64>,
    /// JSON list of names.
    categories: Option<String>,
    sync: SyncColumns,
}

struct ContactRow {
    id: String,
    name: String,
    company: Option<String>,
    job_title: Option<String>,
    birthday: Option<String>,
    website: Option<String>,
    notes: Option<String>,
    sync: SyncColumns,
}

struct DavCollectionRow {
    id: String,
    account_id: String,
    kind: String,
    href: String,
    display_name: String,
    color: Option<String>,
    ctag: Option<String>,
    enabled: bool,
    position: u32,
}

fn recurrence_frequency_key(frequency: RecurrenceFrequency) -> &'static str {
    match frequency {
        RecurrenceFrequency::Daily => "daily",
        RecurrenceFrequency::Weekly => "weekly",
        RecurrenceFrequency::Monthly => "monthly",
        RecurrenceFrequency::Yearly => "yearly",
    }
}

fn parse_recurrence_frequency(value: &str) -> Result<RecurrenceFrequency, ApplicationError> {
    match value {
        "daily" => Ok(RecurrenceFrequency::Daily),
        "weekly" => Ok(RecurrenceFrequency::Weekly),
        "monthly" => Ok(RecurrenceFrequency::Monthly),
        "yearly" => Ok(RecurrenceFrequency::Yearly),
        other => Err(invalid_data(format!(
            "unknown recurrence frequency {other}"
        ))),
    }
}

fn collection_kind_key(kind: CollectionKind) -> &'static str {
    match kind {
        CollectionKind::Calendar => "calendar",
        CollectionKind::TaskList => "task_list",
        CollectionKind::AddressBook => "address_book",
    }
}

fn parse_collection_kind(value: &str) -> Result<CollectionKind, ApplicationError> {
    match value {
        "calendar" => Ok(CollectionKind::Calendar),
        "task_list" => Ok(CollectionKind::TaskList),
        "address_book" => Ok(CollectionKind::AddressBook),
        other => Err(invalid_data(format!("unknown collection kind {other}"))),
    }
}

fn task_status_key(status: TaskStatus) -> &'static str {
    match status {
        TaskStatus::NotStarted => "not_started",
        TaskStatus::InProgress => "in_progress",
        TaskStatus::Waiting => "waiting",
        TaskStatus::Deferred => "deferred",
        TaskStatus::Completed => "completed",
    }
}

fn parse_task_status(value: &str) -> Result<TaskStatus, ApplicationError> {
    match value {
        "not_started" => Ok(TaskStatus::NotStarted),
        "in_progress" => Ok(TaskStatus::InProgress),
        "waiting" => Ok(TaskStatus::Waiting),
        "deferred" => Ok(TaskStatus::Deferred),
        "completed" => Ok(TaskStatus::Completed),
        other => Err(invalid_data(format!("unknown task status {other}"))),
    }
}

fn task_priority_key(priority: TaskPriority) -> &'static str {
    match priority {
        TaskPriority::Low => "low",
        TaskPriority::Normal => "normal",
        TaskPriority::High => "high",
    }
}

fn parse_task_priority(value: &str) -> Result<TaskPriority, ApplicationError> {
    match value {
        "low" => Ok(TaskPriority::Low),
        "normal" => Ok(TaskPriority::Normal),
        "high" => Ok(TaskPriority::High),
        other => Err(invalid_data(format!("unknown task priority {other}"))),
    }
}

fn contact_label_key(label: ContactLabel) -> &'static str {
    match label {
        ContactLabel::Work => "work",
        ContactLabel::Home => "home",
        ContactLabel::Mobile => "mobile",
        ContactLabel::Fax => "fax",
        ContactLabel::Other => "other",
    }
}

fn parse_contact_label(value: &str) -> Result<ContactLabel, ApplicationError> {
    match value {
        "work" => Ok(ContactLabel::Work),
        "home" => Ok(ContactLabel::Home),
        "mobile" => Ok(ContactLabel::Mobile),
        "fax" => Ok(ContactLabel::Fax),
        "other" => Ok(ContactLabel::Other),
        other => Err(invalid_data(format!("unknown contact label {other}"))),
    }
}

impl MailAccountStore for SqliteMailStore {
    fn list_mail_accounts(&self) -> Result<Vec<MailAccount>, ApplicationError> {
        // Read first: the connection cannot be borrowed twice.
        let order = self.account_order_ids()?;
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, display_name, email,
                        imap_host, imap_port, imap_security, imap_username,
                        smtp_host, smtp_port, smtp_security, smtp_username,
                        last_sync_at_ms, provider, sender_name
                 FROM mail_accounts
                 ORDER BY display_name COLLATE NOCASE, id",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([], |row| {
                Ok(RawMailAccount {
                    id: row.get(0)?,
                    display_name: row.get(1)?,
                    email: row.get(2)?,
                    imap_host: row.get(3)?,
                    imap_port: row.get(4)?,
                    imap_security: row.get(5)?,
                    imap_username: row.get(6)?,
                    smtp_host: row.get(7)?,
                    smtp_port: row.get(8)?,
                    smtp_security: row.get(9)?,
                    smtp_username: row.get(10)?,
                    last_sync_at_ms: row.get(11)?,
                    provider: row.get(12)?,
                    sender_name: row.get(13)?,
                })
            })
            .map_err(storage_error)?;

        let mut accounts = rows
            .map(|row| {
                row.map_err(storage_error)
                    .and_then(RawMailAccount::into_domain)
            })
            .collect::<Result<Vec<_>, _>>()?;
        drop(statement);

        let mut aliases = connection
            .prepare(
                "SELECT account_id, address, display_name
                 FROM mail_account_aliases
                 ORDER BY account_id, position",
            )
            .map_err(storage_error)?;
        let alias_rows = aliases
            .query_map([], |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, Option<String>>(2)?,
                ))
            })
            .map_err(storage_error)?;
        for row in alias_rows {
            let (account_id, address, display_name) = row.map_err(storage_error)?;
            let alias = MailAddress::new(address, display_name).map_err(invalid_data)?;
            if let Some(account) = accounts
                .iter_mut()
                .find(|account| account.id.as_str() == account_id)
            {
                account.aliases.push(alias);
            }
        }
        // The sort is stable, so accounts without a position stay sorted by
        // name behind the ones the user arranged.
        accounts.sort_by_key(|account| {
            order
                .iter()
                .position(|id| *id == account.id)
                .unwrap_or(usize::MAX)
        });
        Ok(accounts)
    }

    fn save_mail_account(&mut self, account: &MailAccount) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        transaction
            .execute(
                "INSERT INTO mail_accounts (
                    id, display_name, email,
                    imap_host, imap_port, imap_security, imap_username,
                    smtp_host, smtp_port, smtp_security, smtp_username,
                    last_sync_at_ms, provider, sender_name
                 ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14)
                 ON CONFLICT(id) DO UPDATE SET
                    provider = excluded.provider,
                    display_name = excluded.display_name,
                    sender_name = excluded.sender_name,
                    email = excluded.email,
                    imap_host = excluded.imap_host,
                    imap_port = excluded.imap_port,
                    imap_security = excluded.imap_security,
                    imap_username = excluded.imap_username,
                    smtp_host = excluded.smtp_host,
                    smtp_port = excluded.smtp_port,
                    smtp_security = excluded.smtp_security,
                    smtp_username = excluded.smtp_username,
                    last_sync_at_ms = excluded.last_sync_at_ms",
                params![
                    account.id.as_str(),
                    account.display_name,
                    account.email.address(),
                    account.imap_host,
                    account.imap_port,
                    transport_security_to_str(account.imap_security),
                    account.imap_username,
                    account.smtp_host,
                    account.smtp_port,
                    transport_security_to_str(account.smtp_security),
                    account.smtp_username,
                    account.last_sync_at_ms,
                    mail_provider_to_str(account.provider),
                    account
                        .email
                        .display_name()
                        .map(str::trim)
                        .filter(|name| !name.is_empty()),
                ],
            )
            .map_err(storage_error)?;
        transaction
            .execute(
                "DELETE FROM mail_account_aliases WHERE account_id = ?1",
                [account.id.as_str()],
            )
            .map_err(storage_error)?;
        for (position, alias) in account
            .aliases
            .iter()
            .filter(|alias| {
                !alias
                    .address()
                    .eq_ignore_ascii_case(account.email.address())
            })
            .enumerate()
        {
            transaction
                .execute(
                    "INSERT INTO mail_account_aliases (account_id, position, address, display_name)
                     VALUES (?1, ?2, ?3, ?4)
                     ON CONFLICT(account_id, address) DO NOTHING",
                    params![
                        account.id.as_str(),
                        i64::try_from(position).map_err(invalid_data)?,
                        alias.address(),
                        alias.display_name(),
                    ],
                )
                .map_err(storage_error)?;
        }
        transaction.commit().map_err(storage_error)
    }

    fn delete_mail_account(&mut self, account_id: &AccountId) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let exists: bool = transaction
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM mail_accounts WHERE id = ?1)",
                [account_id.as_str()],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if !exists {
            return Err(ApplicationError::NotFound);
        }
        transaction
            .execute(
                "DELETE FROM mailboxes WHERE account_id = ?1",
                [account_id.as_str()],
            )
            .map_err(storage_error)?;
        transaction
            .execute(
                "DELETE FROM pending_mailbox_purges WHERE account_id = ?1",
                [account_id.as_str()],
            )
            .map_err(storage_error)?;
        // Calendars, address books, and task lists a Microsoft account brought
        // along, with their records.
        transaction
            .execute(
                "DELETE FROM dav_collections WHERE account_id = ?1",
                [account_id.as_str()],
            )
            .map_err(storage_error)?;
        // Server work for the account can no longer be done.
        for table in ["pending_mailbox_purges", "pending_message_deletions"] {
            transaction
                .execute(
                    &format!("DELETE FROM {table} WHERE account_id = ?1"),
                    [account_id.as_str()],
                )
                .map_err(storage_error)?;
        }
        transaction
            .execute(
                "DELETE FROM mail_accounts WHERE id = ?1",
                [account_id.as_str()],
            )
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)
    }

    fn update_account_last_sync(
        &mut self,
        account_id: &AccountId,
        timestamp_ms: i64,
    ) -> Result<(), ApplicationError> {
        let changed = self
            .connection()?
            .execute(
                "UPDATE mail_accounts SET last_sync_at_ms = ?1 WHERE id = ?2",
                params![timestamp_ms, account_id.as_str()],
            )
            .map_err(storage_error)?;
        if changed == 0 {
            Err(ApplicationError::NotFound)
        } else {
            Ok(())
        }
    }
}

impl SecretStore for SqliteMailStore {
    fn get(&self, account_id: &AccountId, key: &str) -> Result<Option<String>, ApplicationError> {
        validate_secret_key(key)?;
        self.connection()?
            .query_row(
                "SELECT value FROM account_secrets WHERE account_id = ?1 AND key = ?2",
                params![account_id.as_str(), key],
                |row| row.get(0),
            )
            .optional()
            .map_err(storage_error)
    }

    fn set(
        &mut self,
        account_id: &AccountId,
        key: &str,
        value: &str,
    ) -> Result<(), ApplicationError> {
        validate_secret_key(key)?;
        if value.is_empty() {
            return Err(ApplicationError::Storage(
                "account secret must not be empty".into(),
            ));
        }
        self.connection()?
            .execute(
                "INSERT INTO account_secrets (account_id, key, value)
                 VALUES (?1, ?2, ?3)
                 ON CONFLICT(account_id, key) DO UPDATE SET value = excluded.value",
                params![account_id.as_str(), key, value],
            )
            .map(|_| ())
            .map_err(storage_error)
    }

    fn remove(&mut self, account_id: &AccountId, key: &str) -> Result<(), ApplicationError> {
        validate_secret_key(key)?;
        self.connection()?
            .execute(
                "DELETE FROM account_secrets WHERE account_id = ?1 AND key = ?2",
                params![account_id.as_str(), key],
            )
            .map(|_| ())
            .map_err(storage_error)
    }
}

fn validate_secret_key(key: &str) -> Result<(), ApplicationError> {
    if key.is_empty()
        || key.len() > 64
        || !key
            .bytes()
            .all(|value| value.is_ascii_alphanumeric() || matches!(value, b'.' | b'_' | b'-'))
    {
        return Err(ApplicationError::Storage(
            "account secret key is invalid".into(),
        ));
    }
    Ok(())
}

fn open_keyed_connection(path: &Path, key: &[u8; 32]) -> Result<Connection, ApplicationError> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).map_err(storage_error)?;
    }
    let connection = Connection::open(path).map_err(storage_error)?;
    apply_sqlcipher_key(&connection, key)?;
    connection
        .query_row("SELECT COUNT(*) FROM sqlite_master", [], |row| {
            row.get::<_, i64>(0)
        })
        .map_err(|error| {
            ApplicationError::Storage(format!("encrypted profile could not be unlocked: {error}"))
        })?;
    Ok(connection)
}

fn apply_sqlcipher_key(connection: &Connection, key: &[u8; 32]) -> Result<(), ApplicationError> {
    let encoded = encode_hex(key);
    connection
        .execute_batch(&format!(
            "PRAGMA key = \"x'{encoded}'\";
             PRAGMA cipher_memory_security = {CIPHER_MEMORY_SECURITY};"
        ))
        .map_err(storage_error)
}

/// `SQLCipher`'s memory security locks every allocation with `VirtualLock` on
/// Windows. Once the small default working-set quota is used up, each failed
/// lock logs a warning to stderr, and that logger allocates through the same
/// locked allocator, recursing until the thread's stack overflows on the
/// first profile open.
const CIPHER_MEMORY_SECURITY: &str = if cfg!(windows) { "OFF" } else { "ON" };

fn encode_hex(bytes: &[u8]) -> String {
    use std::fmt::Write as _;

    bytes.iter().fold(
        String::with_capacity(bytes.len() * 2),
        |mut encoded, byte| {
            let _ = write!(encoded, "{byte:02x}");
            encoded
        },
    )
}

fn migrate_plaintext_database(path: &Path, key: &[u8; 32]) -> Result<(), ApplicationError> {
    if !path.exists() || path.metadata().map_err(storage_error)?.len() == 0 {
        return Ok(());
    }
    let mut header = [0_u8; SQLITE_HEADER.len()];
    File::open(path)
        .and_then(|mut file| file.read_exact(&mut header))
        .map_err(storage_error)?;
    if header != *SQLITE_HEADER {
        return Ok(());
    }

    // Consolidate a possible plaintext WAL before exporting into SQLCipher.
    {
        let connection = Connection::open(path).map_err(storage_error)?;
        connection
            .execute_batch("PRAGMA wal_checkpoint(TRUNCATE); PRAGMA journal_mode = DELETE;")
            .map_err(storage_error)?;
    }

    let encrypted_path = migration_sibling(path, "encrypted");
    let backup_path = migration_sibling(path, "plaintext-backup");
    remove_if_exists(&encrypted_path)?;
    remove_if_exists(&backup_path)?;

    let export_result = (|| -> Result<(), ApplicationError> {
        let connection = Connection::open(path).map_err(storage_error)?;
        let encoded = encode_hex(key);
        connection
            .execute(
                &format!("ATTACH DATABASE ?1 AS encrypted KEY \"x'{encoded}'\""),
                [encrypted_path.to_string_lossy().as_ref()],
            )
            .map_err(storage_error)?;
        connection
            .query_row("SELECT sqlcipher_export('encrypted')", [], |_| Ok(()))
            .map_err(storage_error)?;
        let version: u32 = connection
            .query_row("PRAGMA user_version", [], |row| row.get(0))
            .map_err(storage_error)?;
        connection
            .execute_batch(&format!(
                "PRAGMA encrypted.user_version = {version}; DETACH DATABASE encrypted;"
            ))
            .map_err(storage_error)?;
        drop(connection);

        let migrated =
            SqliteMailStore::from_connection(open_keyed_connection(&encrypted_path, key)?)?;
        migrated.integrity_check()?;
        drop(migrated);

        fs::rename(path, &backup_path).map_err(storage_error)?;
        if let Err(error) = fs::rename(&encrypted_path, path) {
            let _ = fs::rename(&backup_path, path);
            return Err(storage_error(error));
        }
        remove_if_exists(&backup_path)?;
        for suffix in ["-wal", "-shm"] {
            remove_if_exists(&path_with_suffix(path, suffix))?;
        }
        Ok(())
    })();
    if export_result.is_err() {
        let _ = remove_if_exists(&encrypted_path);
    }
    export_result
}

/// Pre-migration snapshots kept next to a profile, by descending schema.
const PRE_MIGRATION_BACKUPS_KEPT: usize = 2;

/// `maicenta.sqlite` → `maicenta.sqlite.schema-16.bak`.
fn pre_migration_backup_path(database_path: &Path, schema: u32) -> PathBuf {
    path_with_suffix(database_path, &format!(".schema-{schema}.bak"))
}

/// Writes a consistent snapshot of the profile at `schema` before it is
/// migrated. `VACUUM INTO` includes committed WAL content and, under
/// `SQLCipher`, encrypts the copy with the profile's key, so the backup is as
/// protected as the profile itself. Migration does not start when the
/// snapshot cannot be written.
fn back_up_before_migration(
    connection: &Connection,
    database_path: &Path,
    schema: u32,
) -> Result<(), ApplicationError> {
    let target = pre_migration_backup_path(database_path, schema);
    let temporary = path_with_suffix(&target, ".tmp");
    remove_if_exists(&temporary)?;
    let written = connection
        .execute("VACUUM INTO ?1", [temporary.to_string_lossy().as_ref()])
        .map_err(|error| {
            ApplicationError::Storage(format!(
                "profile could not be backed up before migrating schema {schema}: {error}"
            ))
        })
        .and_then(|_| {
            #[cfg(unix)]
            restrict_database_permissions(&temporary)?;
            fs::rename(&temporary, &target).map_err(storage_error)
        });
    if let Err(error) = written {
        let _ = remove_if_exists(&temporary);
        return Err(error);
    }
    prune_pre_migration_backups(database_path)
}

/// Keeps the [`PRE_MIGRATION_BACKUPS_KEPT`] snapshots with the highest
/// schema and removes older ones.
fn prune_pre_migration_backups(database_path: &Path) -> Result<(), ApplicationError> {
    let (Some(directory), Some(file_name)) = (
        database_path.parent(),
        database_path.file_name().and_then(|name| name.to_str()),
    ) else {
        return Ok(());
    };
    let prefix = format!("{file_name}.schema-");
    let mut backups = fs::read_dir(directory)
        .map_err(storage_error)?
        .filter_map(Result::ok)
        .filter_map(|entry| {
            let name = entry.file_name().into_string().ok()?;
            let schema = name
                .strip_prefix(&prefix)?
                .strip_suffix(".bak")?
                .parse::<u32>()
                .ok()?;
            Some((schema, entry.path()))
        })
        .collect::<Vec<_>>();
    backups.sort_unstable_by(|(left, _), (right, _)| right.cmp(left));
    for (_, path) in backups.into_iter().skip(PRE_MIGRATION_BACKUPS_KEPT) {
        remove_if_exists(&path)?;
    }
    Ok(())
}

fn migration_sibling(path: &Path, suffix: &str) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(format!(".{suffix}"));
    PathBuf::from(name)
}

fn path_with_suffix(path: &Path, suffix: &str) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(suffix);
    PathBuf::from(name)
}

fn remove_if_exists(path: &Path) -> Result<(), ApplicationError> {
    match fs::remove_file(path) {
        Ok(()) => Ok(()),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(()),
        Err(error) => Err(storage_error(error)),
    }
}

#[cfg(unix)]
fn restrict_database_permissions(path: &Path) -> Result<(), ApplicationError> {
    use std::os::unix::fs::PermissionsExt as _;

    fs::set_permissions(path, fs::Permissions::from_mode(0o600)).map_err(storage_error)
}

fn validate_local_message(
    summary: &MessageSummary,
    body: &MessageBody,
    recipients: &MessageRecipients,
    attachments: &[MessageAttachment],
    draft: Option<&LocalDraftMetadata>,
) -> Result<(), ApplicationError> {
    if summary.id != body.message_id
        || summary.id != recipients.message_id
        || attachments
            .iter()
            .any(|attachment| attachment.message_id != summary.id)
        || draft.is_some_and(|metadata| metadata.message_id != summary.id)
    {
        return Err(ApplicationError::Storage(
            "local message identifiers differ".into(),
        ));
    }
    if summary.has_attachments == attachments.is_empty() {
        return Err(ApplicationError::Storage(
            "message attachment flag does not match metadata".into(),
        ));
    }
    if summary.flags.contains(&MessageFlag::Draft) != draft.is_some() {
        return Err(ApplicationError::Storage(
            "draft flag does not match editable draft metadata".into(),
        ));
    }
    Ok(())
}

struct DraftOperationContext {
    account_is_configured: bool,
    was_editable_draft: bool,
    previous_remote: Option<(String, RemoteMessageIdentity)>,
    target_mailbox: Option<String>,
}

fn draft_operation_context(
    connection: &Connection,
    summary: &MessageSummary,
) -> Result<DraftOperationContext, ApplicationError> {
    let account_is_configured = connection
        .query_row(
            "SELECT EXISTS(SELECT 1 FROM mail_accounts WHERE id = ?1)",
            [summary.account_id.as_str()],
            |row| row.get(0),
        )
        .map_err(storage_error)?;
    let was_editable_draft = connection
        .query_row(
            "SELECT EXISTS(SELECT 1 FROM local_drafts WHERE message_id = ?1)",
            [summary.id.as_str()],
            |row| row.get(0),
        )
        .map_err(storage_error)?;
    let previous_remote = query_remote_identity(connection, &summary.id)?;
    let target_mailbox = connection
        .query_row(
            "SELECT COALESCE(remote_name, display_name) FROM mailboxes WHERE id = ?1",
            [summary.mailbox_id.as_str()],
            |row| row.get(0),
        )
        .optional()
        .map_err(storage_error)?;
    Ok(DraftOperationContext {
        account_is_configured,
        was_editable_draft,
        previous_remote,
        target_mailbox,
    })
}

fn save_local_draft_metadata(
    connection: &Connection,
    message_id: &MessageId,
    draft: Option<&LocalDraftMetadata>,
) -> Result<(), ApplicationError> {
    if let Some(draft) = draft {
        connection
            .execute(
                "INSERT INTO local_drafts (
                    message_id, to_recipients, cc_recipients, bcc_recipients,
                    editor_delta_json
                 ) VALUES (?1, ?2, ?3, ?4, ?5)
                 ON CONFLICT(message_id) DO UPDATE SET
                    to_recipients = excluded.to_recipients,
                    cc_recipients = excluded.cc_recipients,
                    bcc_recipients = excluded.bcc_recipients,
                    editor_delta_json = excluded.editor_delta_json",
                params![
                    draft.message_id.as_str(),
                    draft.to,
                    draft.cc,
                    draft.bcc,
                    draft.editor_delta_json,
                ],
            )
            .map_err(storage_error)?;
    } else {
        connection
            .execute(
                "DELETE FROM local_drafts WHERE message_id = ?1",
                [message_id.as_str()],
            )
            .map_err(storage_error)?;
    }
    Ok(())
}

fn queue_local_draft_operation(
    connection: &Connection,
    summary: &MessageSummary,
    draft: Option<&LocalDraftMetadata>,
    context: &DraftOperationContext,
) -> Result<(), ApplicationError> {
    if !context.account_is_configured {
        return Ok(());
    }
    match (
        draft,
        context.target_mailbox.as_deref(),
        context.previous_remote.as_ref(),
    ) {
        (Some(_), Some(target_mailbox), previous) => {
            let (uid_validity, remote_uid, provider_id) =
                previous.map_or((None, None, None), |remote| identity_columns(&remote.1));
            connection
                .execute(
                    "INSERT INTO pending_draft_operations (
                        message_id, account_id, target_mailbox, operation,
                        previous_remote_mailbox, previous_uid_validity,
                        previous_remote_uid, previous_remote_id, updated_at_ms
                     ) VALUES (?1, ?2, ?3, 'upsert', ?4, ?5, ?6, ?7,
                        CAST(strftime('%s', 'now') AS INTEGER) * 1000)
                     ON CONFLICT(message_id) DO UPDATE SET
                        account_id = excluded.account_id,
                        target_mailbox = excluded.target_mailbox,
                        operation = excluded.operation,
                        previous_remote_mailbox = excluded.previous_remote_mailbox,
                        previous_uid_validity = excluded.previous_uid_validity,
                        previous_remote_uid = excluded.previous_remote_uid,
                        previous_remote_id = excluded.previous_remote_id,
                        updated_at_ms = excluded.updated_at_ms",
                    params![
                        summary.id.as_str(),
                        summary.account_id.as_str(),
                        target_mailbox,
                        previous.map(|remote| remote.0.as_str()),
                        uid_validity,
                        remote_uid,
                        provider_id,
                    ],
                )
                .map_err(storage_error)?;
        }
        (None, _, Some(previous)) if context.was_editable_draft => {
            let (uid_validity, remote_uid, provider_id) = identity_columns(&previous.1);
            connection
                .execute(
                    "INSERT INTO pending_draft_operations (
                        message_id, account_id, target_mailbox, operation,
                        previous_remote_mailbox, previous_uid_validity,
                        previous_remote_uid, previous_remote_id, updated_at_ms
                     ) VALUES (?1, ?2, ?3, 'delete', ?3, ?4, ?5, ?6,
                        CAST(strftime('%s', 'now') AS INTEGER) * 1000)
                     ON CONFLICT(message_id) DO UPDATE SET
                        account_id = excluded.account_id,
                        target_mailbox = excluded.target_mailbox,
                        operation = excluded.operation,
                        previous_remote_mailbox = excluded.previous_remote_mailbox,
                        previous_uid_validity = excluded.previous_uid_validity,
                        previous_remote_uid = excluded.previous_remote_uid,
                        previous_remote_id = excluded.previous_remote_id,
                        updated_at_ms = excluded.updated_at_ms",
                    params![
                        summary.id.as_str(),
                        summary.account_id.as_str(),
                        previous.0.as_str(),
                        uid_validity,
                        remote_uid,
                        provider_id,
                    ],
                )
                .map_err(storage_error)?;
        }
        (None, _, _) if context.was_editable_draft => {
            connection
                .execute(
                    "DELETE FROM pending_draft_operations WHERE message_id = ?1",
                    [summary.id.as_str()],
                )
                .map_err(storage_error)?;
        }
        _ => {}
    }
    Ok(())
}

fn save_summary(connection: &Connection, message: &MessageSummary) -> Result<(), ApplicationError> {
    connection
        .execute(
            "
            INSERT INTO messages (
                id,
                account_id,
                mailbox_id,
                from_address,
                from_display_name,
                subject,
                preview,
                received_at_ms,
                flags,
                has_attachments,
                size_bytes
            )
            VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11)
            ON CONFLICT(id) DO UPDATE SET
                account_id = excluded.account_id,
                mailbox_id = excluded.mailbox_id,
                from_address = excluded.from_address,
                from_display_name = excluded.from_display_name,
                subject = excluded.subject,
                preview = excluded.preview,
                received_at_ms = excluded.received_at_ms,
                flags = excluded.flags | (messages.flags & ?12),
                has_attachments = excluded.has_attachments,
                size_bytes = COALESCE(excluded.size_bytes, messages.size_bytes)
            ",
            params![
                message.id.as_str(),
                message.account_id.as_str(),
                message.mailbox_id.as_str(),
                message.from.address(),
                message.from.display_name(),
                message.subject,
                message.preview,
                message.received_at_ms,
                encode_flags(&message.flags),
                message.has_attachments,
                message.size_bytes.and_then(|size| i64::try_from(size).ok()),
                threading::STICKY_FLAG_BITS,
            ],
        )
        .map(|_| ())
        .map_err(storage_error)
}

fn save_message_body(connection: &Connection, body: &MessageBody) -> Result<(), ApplicationError> {
    connection
        .execute(
            "
            INSERT INTO message_bodies (message_id, plain_text, sanitized_html)
            VALUES (?1, ?2, ?3)
            ON CONFLICT(message_id) DO UPDATE SET
                plain_text = excluded.plain_text,
                sanitized_html = excluded.sanitized_html
            ",
            params![
                body.message_id.as_str(),
                body.plain_text,
                body.sanitized_html
            ],
        )
        .map(|_| ())
        .map_err(storage_error)
}

fn save_message_recipients(
    connection: &Connection,
    recipients: &MessageRecipients,
) -> Result<(), ApplicationError> {
    let valid = [&recipients.to, &recipients.cc, &recipients.bcc]
        .into_iter()
        .all(|value| value.chars().count() <= 64_000 && !value.contains('\0'));
    if !valid {
        return Err(ApplicationError::Storage(
            "message recipient metadata is invalid".into(),
        ));
    }
    connection
        .execute(
            "INSERT INTO message_recipients (
                message_id, to_recipients, cc_recipients, bcc_recipients
             ) VALUES (?1, ?2, ?3, ?4)
             ON CONFLICT(message_id) DO UPDATE SET
                to_recipients = excluded.to_recipients,
                cc_recipients = excluded.cc_recipients,
                bcc_recipients = excluded.bcc_recipients",
            params![
                recipients.message_id.as_str(),
                recipients.to,
                recipients.cc,
                recipients.bcc,
            ],
        )
        .map(|_| ())
        .map_err(storage_error)
}

type RawAttachment = (
    String,
    String,
    String,
    String,
    i64,
    Option<String>,
    Option<String>,
    Option<String>,
);

fn raw_attachment(row: &rusqlite::Row<'_>) -> rusqlite::Result<RawAttachment> {
    Ok((
        row.get(0)?,
        row.get(1)?,
        row.get(2)?,
        row.get(3)?,
        row.get(4)?,
        row.get(5)?,
        row.get(6)?,
        row.get(7)?,
    ))
}

/// UID validity and the highest UID of an IMAP mailbox known locally: the
/// last `UIDNEXT` covers messages that were never catalogued, the cached
/// UIDs those catalogued since. `None` for Graph folders and folders never
/// synchronized.
fn known_mailbox_uids(
    transaction: &rusqlite::Transaction<'_>,
    account_id: &str,
    remote_mailbox: &str,
) -> Result<(Option<u32>, Option<u32>), ApplicationError> {
    let state = transaction
        .query_row(
            "SELECT uid_validity, uid_next FROM remote_mailbox_sync_states
             WHERE account_id = ?1 AND remote_mailbox = ?2",
            params![account_id, remote_mailbox],
            |row| Ok((row.get::<_, u32>(0)?, row.get::<_, Option<u32>>(1)?)),
        )
        .optional()
        .map_err(storage_error)?;
    let cached = transaction
        .query_row(
            "SELECT uid_validity, max(remote_uid) FROM remote_messages
             WHERE account_id = ?1 AND remote_mailbox = ?2 AND remote_uid IS NOT NULL
             GROUP BY uid_validity
             ORDER BY max(remote_uid) DESC
             LIMIT 1",
            params![account_id, remote_mailbox],
            |row| Ok((row.get::<_, u32>(0)?, row.get::<_, u32>(1)?)),
        )
        .optional()
        .map_err(storage_error)?;
    Ok(match (state, cached) {
        (Some((validity, Some(uid_next))), cached) => {
            let cached_max = cached
                .filter(|(cached_validity, _)| *cached_validity == validity)
                .map_or(0, |(_, uid)| uid);
            (
                Some(validity),
                Some(uid_next.saturating_sub(1).max(cached_max)),
            )
        }
        (_, Some((validity, uid))) => (Some(validity), Some(uid)),
        _ => (None, None),
    })
}

fn delete_remote_message_ids(
    transaction: &rusqlite::Transaction<'_>,
    message_ids: &[String],
) -> Result<Vec<MessageAttachment>, ApplicationError> {
    let mut removed_attachments = Vec::new();
    for message_id in message_ids {
        let mut statement = transaction
            .prepare(
                "SELECT id, message_id, file_name, content_type, size_bytes, object_key,
                        remote_section, transfer_encoding
                 FROM message_attachments
                 WHERE message_id = ?1",
            )
            .map_err(storage_error)?;
        let rows = statement
            .query_map([message_id], raw_attachment)
            .map_err(storage_error)?;
        removed_attachments.extend(
            rows.map(|row| row.map_err(storage_error).and_then(attachment_from_raw))
                .collect::<Result<Vec<_>, ApplicationError>>()?,
        );
        transaction
            .execute("DELETE FROM messages WHERE id = ?1", [message_id])
            .map_err(storage_error)?;
    }
    Ok(removed_attachments)
}

fn attachment_from_raw(raw: RawAttachment) -> Result<MessageAttachment, ApplicationError> {
    Ok(MessageAttachment {
        id: AttachmentId::parse(raw.0).map_err(invalid_data)?,
        message_id: MessageId::parse(raw.1).map_err(invalid_data)?,
        file_name: raw.2,
        content_type: raw.3,
        size_bytes: u64::try_from(raw.4).map_err(invalid_data)?,
        object_key: raw.5,
        remote_section: raw.6,
        transfer_encoding: raw.7,
    })
}

fn save_attachment(
    connection: &Connection,
    attachment: &MessageAttachment,
) -> Result<(), ApplicationError> {
    let valid_object_key = attachment.object_key.as_deref().is_none_or(|object_key| {
        let mut components = Path::new(object_key).components();
        matches!(components.next(), Some(Component::Normal(value)) if value == "attachments")
            && components.all(|component| matches!(component, Component::Normal(_)))
    });
    let valid_remote_section = attachment
        .remote_section
        .as_deref()
        .is_none_or(valid_attachment_section);
    let valid_transfer_encoding = attachment.transfer_encoding.as_deref().is_none_or(|value| {
        !value.is_empty()
            && value.len() <= 64
            && value
                .bytes()
                .all(|byte| byte.is_ascii_alphanumeric() || byte == b'-')
    });
    if attachment.file_name.is_empty()
        || attachment.file_name.chars().any(char::is_control)
        || attachment.content_type.is_empty()
        || attachment.content_type.chars().any(char::is_control)
        || !attachment.content_type.contains('/')
        || !valid_object_key
        || !valid_remote_section
        || !valid_transfer_encoding
        || attachment.object_key.is_none() && attachment.remote_section.is_none()
        || attachment.remote_section.is_some() != attachment.transfer_encoding.is_some()
    {
        return Err(ApplicationError::Storage(
            "invalid attachment metadata".into(),
        ));
    }
    let size_bytes = i64::try_from(attachment.size_bytes).map_err(storage_error)?;
    connection
        .execute(
            "INSERT INTO message_attachments (
                id, message_id, file_name, content_type, size_bytes, object_key,
                remote_section, transfer_encoding
             ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
            params![
                attachment.id.as_str(),
                attachment.message_id.as_str(),
                attachment.file_name,
                attachment.content_type,
                size_bytes,
                attachment.object_key,
                attachment.remote_section,
                attachment.transfer_encoding,
            ],
        )
        .map(|_| ())
        .map_err(storage_error)
}

/// Accepts an IMAP MIME section (`TEXT`, `1`, `2.3`) or an opaque provider
/// attachment identifier such as a Graph attachment ID.
fn valid_attachment_section(value: &str) -> bool {
    let imap_section = value == "TEXT"
        || !value.is_empty()
            && value.len() <= 128
            && value
                .split('.')
                .all(|component| component.parse::<u32>().is_ok_and(|section| section > 0));
    let provider_id = !value.is_empty()
        && value.len() <= 1_024
        && value.bytes().all(|byte| {
            byte.is_ascii_alphanumeric() || matches!(byte, b'-' | b'_' | b'=' | b'+' | b'/')
        });
    imap_section || provider_id
}

/// Recounts every mailbox. A draft is not unread mail, even without the
/// seen flag: the app neither lists it as unread nor counts it when it
/// changes a counter itself.
fn refresh_mailbox_counts(transaction: &rusqlite::Transaction<'_>) -> Result<(), ApplicationError> {
    transaction
        .execute(
            "
            UPDATE mailboxes
            SET
                total_count = (
                    SELECT COUNT(*) FROM messages
                    WHERE messages.mailbox_id = mailboxes.id
                ),
                unread_count = (
                    SELECT COUNT(*) FROM messages
                    WHERE messages.mailbox_id = mailboxes.id
                      AND (messages.flags & ?1) = 0
                )
            ",
            [flag_bit(MessageFlag::Seen) | flag_bit(MessageFlag::Draft)],
        )
        .map(|_| ())
        .map_err(storage_error)
}

/// The mailbox a cached message is in, if it is cached.
fn message_mailbox(
    transaction: &rusqlite::Transaction<'_>,
    message_id: &MessageId,
) -> Result<Option<String>, ApplicationError> {
    transaction
        .query_row(
            "SELECT mailbox_id FROM messages WHERE id = ?1",
            [message_id.as_str()],
            |row| row.get(0),
        )
        .optional()
        .map_err(storage_error)
}

/// Recounts only the given mailboxes. Changes to single messages use this:
/// recounting every mailbox of the profile for each message made a large
/// synchronization take many minutes.
fn refresh_counts_of(
    transaction: &rusqlite::Transaction<'_>,
    mailbox_ids: impl IntoIterator<Item = String>,
) -> Result<(), ApplicationError> {
    let mailbox_ids: BTreeSet<String> = mailbox_ids.into_iter().collect();
    let mut statement = transaction
        .prepare_cached(
            "UPDATE mailboxes
             SET
                 total_count = (
                     SELECT COUNT(*) FROM messages WHERE messages.mailbox_id = ?2
                 ),
                 unread_count = (
                     SELECT COUNT(*) FROM messages
                     WHERE messages.mailbox_id = ?2
                       AND (messages.flags & ?1) = 0
                 )
             WHERE id = ?2",
        )
        .map_err(storage_error)?;
    // Like refresh_mailbox_counts: neither seen mail nor drafts are unread.
    let not_unread = flag_bit(MessageFlag::Seen) | flag_bit(MessageFlag::Draft);
    for mailbox_id in mailbox_ids {
        statement
            .execute(params![not_unread, mailbox_id])
            .map_err(storage_error)?;
    }
    Ok(())
}

/// One space per line: `id`, color, name and comma-separated account ids,
/// separated by tabs. Validation keeps tabs, commas and line breaks out of
/// every field.
fn encode_space(space: &WorkspaceSpace) -> String {
    format!(
        "{}\t{}\t{}\t{}",
        space.id,
        space.color,
        space.name.trim(),
        space.account_ids.join(",")
    )
}

fn decode_offline_mail_policy(
    line: &str,
) -> Result<(AccountId, OfflineMailPolicy), ApplicationError> {
    let mut fields = line.split('\t');
    let (Some(id), Some(period), Some(attachments), None) =
        (fields.next(), fields.next(), fields.next(), fields.next())
    else {
        return Err(ApplicationError::Storage(
            "offline mail setting is malformed".into(),
        ));
    };
    let period = OfflineMailPeriod::parse(period)
        .ok_or_else(|| ApplicationError::Storage("offline mail period is unknown".into()))?;
    let attachments = match attachments {
        "0" => false,
        "1" => true,
        _ => {
            return Err(ApplicationError::Storage(
                "offline mail setting is malformed".into(),
            ));
        }
    };
    Ok((
        AccountId::parse(id).map_err(invalid_data)?,
        OfflineMailPolicy {
            period,
            attachments,
        },
    ))
}

fn decode_space(line: &str) -> Result<WorkspaceSpace, ApplicationError> {
    let mut fields = line.splitn(4, '\t');
    let (Some(id), Some(color), Some(name), Some(accounts)) =
        (fields.next(), fields.next(), fields.next(), fields.next())
    else {
        return Err(ApplicationError::Storage(
            "stored space is incomplete".into(),
        ));
    };
    let space = WorkspaceSpace {
        id: id.to_owned(),
        name: name.to_owned(),
        color: color
            .parse()
            .map_err(|_| ApplicationError::Storage("stored space color is invalid".into()))?,
        account_ids: accounts
            .split(',')
            .filter(|id| !id.is_empty())
            .map(str::to_owned)
            .collect(),
    };
    space.validate().map_err(ApplicationError::Storage)?;
    Ok(space)
}

fn migrate(
    connection: &mut Connection,
    database_path: Option<&Path>,
) -> Result<(), ApplicationError> {
    let version: u32 = connection
        .query_row("PRAGMA user_version", [], |row| row.get(0))
        .map_err(storage_error)?;

    if version > CURRENT_SCHEMA_VERSION {
        return Err(ApplicationError::ProfileNewerThanApp {
            profile_schema: version,
            supported_schema: CURRENT_SCHEMA_VERSION,
        });
    }

    // Updates migrate profiles in place without the user exporting first.
    // Keep a snapshot of the old schema so a failed or unwanted upgrade can
    // be undone by hand. A fresh profile (version 0) has nothing to keep.
    if let Some(database_path) = database_path
        && (1..CURRENT_SCHEMA_VERSION).contains(&version)
    {
        back_up_before_migration(connection, database_path, version)?;
    }

    if version < 1 {
        apply_migration_v1(connection)?;
    }

    if version < 2 {
        apply_migration_v2(connection)?;
    }

    if version < 3 {
        apply_migration_v3(connection)?;
    }

    if version < 4 {
        apply_migration_v4(connection)?;
    }

    if version < 5 {
        apply_migration_v5(connection)?;
    }

    if version < 6 {
        apply_migration_v6(connection)?;
    }

    if version < 7 {
        apply_migration_v7(connection)?;
    }

    if version < 8 {
        apply_migration_v8(connection)?;
    }

    if version < 9 {
        apply_migration_v9(connection)?;
    }

    if version < 10 {
        apply_migration_v10(connection)?;
    }

    if version < 11 {
        apply_migration_v11(connection)?;
    }

    if version < 12 {
        apply_migration_v12(connection)?;
    }

    if version < 13 {
        apply_migration_v13(connection)?;
    }

    if version < 14 {
        apply_migration_v14(connection)?;
    }

    if version < 15 {
        apply_migration_v15(connection)?;
    }

    if version < 16 {
        apply_migration_v16(connection)?;
    }

    if version < 17 {
        apply_migration_v17(connection)?;
    }

    if version < 18 {
        apply_migration_v18(connection)?;
    }

    if version < 19 {
        apply_migration_v19(connection)?;
    }

    if version < 20 {
        apply_migration_v20(connection)?;
    }

    if version < 21 {
        apply_migration_v21(connection)?;
    }

    if version < 22 {
        apply_migration_v22(connection)?;
    }

    if version < 23 {
        apply_migration_v23(connection)?;
    }

    if version < 24 {
        apply_migration_v24(connection)?;
    }

    if version < 25 {
        apply_migration_v25(connection)?;
    }

    if version < 26 {
        apply_migration_v26(connection)?;
    }

    apply_mail_migrations(connection, version)
}

/// Schema versions 27 and later: mail rules, conversations and task
/// categories.
fn apply_mail_migrations(
    connection: &mut Connection,
    version: u32,
) -> Result<(), ApplicationError> {
    if version < 27 {
        let transaction = connection.transaction().map_err(storage_error)?;
        transaction
            .execute_batch(mail_rules::MIGRATION_V27)
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)?;
    }
    if version < 28 {
        let transaction = connection.transaction().map_err(storage_error)?;
        threading::migrate_v28(&transaction)?;
        transaction.commit().map_err(storage_error)?;
    }
    if version < 29 {
        // Unread counters stop counting drafts; recount what was stored.
        let transaction = connection.transaction().map_err(storage_error)?;
        refresh_mailbox_counts(&transaction)?;
        transaction
            .execute_batch("PRAGMA user_version = 29;")
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)?;
    }
    if version < 30 {
        // Tasks get categories. Those of server copies stay unknown (NULL)
        // until the next synchronization reads them.
        let transaction = connection.transaction().map_err(storage_error)?;
        let exists: bool = transaction
            .query_row(
                "SELECT EXISTS(
                    SELECT 1 FROM pragma_table_info('tasks') WHERE name = 'categories'
                 )",
                [],
                |row| row.get(0),
            )
            .map_err(storage_error)?;
        if !exists {
            transaction
                .execute_batch(
                    "ALTER TABLE tasks ADD COLUMN categories TEXT;
                     UPDATE tasks SET categories = '[]' WHERE remote_href IS NULL;",
                )
                .map_err(storage_error)?;
        }
        transaction
            .execute_batch("PRAGMA user_version = 30;")
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)?;
    }
    Ok(())
}

fn apply_migration_v1(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE mailboxes (
                    id TEXT PRIMARY KEY NOT NULL,
                    account_id TEXT NOT NULL,
                    display_name TEXT NOT NULL,
                    role TEXT NOT NULL,
                    unread_count INTEGER NOT NULL DEFAULT 0
                        CHECK (unread_count >= 0),
                    total_count INTEGER NOT NULL DEFAULT 0
                        CHECK (total_count >= 0)
                ) STRICT;

                CREATE INDEX mailboxes_account_id
                    ON mailboxes (account_id);

                CREATE TABLE messages (
                    id TEXT PRIMARY KEY NOT NULL,
                    account_id TEXT NOT NULL,
                    mailbox_id TEXT NOT NULL
                        REFERENCES mailboxes(id) ON DELETE CASCADE,
                    from_address TEXT NOT NULL,
                    from_display_name TEXT,
                    subject TEXT NOT NULL,
                    preview TEXT NOT NULL,
                    received_at_ms INTEGER NOT NULL,
                    flags INTEGER NOT NULL DEFAULT 0,
                    has_attachments INTEGER NOT NULL DEFAULT 0
                        CHECK (has_attachments IN (0, 1))
                ) STRICT;

                CREATE INDEX messages_mailbox_received
                    ON messages (mailbox_id, received_at_ms DESC);

                CREATE TABLE message_bodies (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    plain_text TEXT,
                    sanitized_html TEXT,
                    CHECK (plain_text IS NOT NULL OR sanitized_html IS NOT NULL)
                ) STRICT;

                PRAGMA user_version = 1;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v2(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE mail_accounts (
                    id TEXT PRIMARY KEY NOT NULL,
                    display_name TEXT NOT NULL,
                    email TEXT NOT NULL,
                    imap_host TEXT NOT NULL,
                    imap_port INTEGER NOT NULL CHECK (imap_port BETWEEN 1 AND 65535),
                    imap_security TEXT NOT NULL CHECK (imap_security IN ('tls', 'starttls')),
                    imap_username TEXT NOT NULL,
                    smtp_host TEXT NOT NULL,
                    smtp_port INTEGER NOT NULL CHECK (smtp_port BETWEEN 1 AND 65535),
                    smtp_security TEXT NOT NULL CHECK (smtp_security IN ('tls', 'starttls')),
                    smtp_username TEXT NOT NULL,
                    last_sync_at_ms INTEGER
                ) STRICT;

                CREATE TABLE calendar_events (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    starts_at_ms INTEGER NOT NULL,
                    ends_at_ms INTEGER NOT NULL,
                    location TEXT,
                    CHECK (ends_at_ms > starts_at_ms)
                ) STRICT;

                CREATE INDEX calendar_events_start
                    ON calendar_events (starts_at_ms);

                CREATE TABLE tasks (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    due_at_ms INTEGER,
                    completed INTEGER NOT NULL DEFAULT 0
                        CHECK (completed IN (0, 1))
                ) STRICT;

                CREATE INDEX tasks_state_due
                    ON tasks (completed, due_at_ms);

                CREATE TABLE contacts (
                    id TEXT PRIMARY KEY NOT NULL,
                    display_name TEXT NOT NULL,
                    email TEXT NOT NULL
                ) STRICT;

                CREATE INDEX contacts_display_name
                    ON contacts (display_name COLLATE NOCASE);

                PRAGMA user_version = 2;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v3(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE remote_messages (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL,
                    remote_mailbox TEXT NOT NULL,
                    uid_validity INTEGER NOT NULL
                        CHECK (uid_validity BETWEEN 0 AND 4294967295),
                    remote_uid INTEGER NOT NULL
                        CHECK (remote_uid BETWEEN 1 AND 4294967295)
                ) STRICT;

                CREATE INDEX remote_messages_account
                    ON remote_messages (account_id);

                CREATE TABLE pending_mail_mutations (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL,
                    source_mailbox TEXT NOT NULL,
                    target_mailbox TEXT,
                    uid_validity INTEGER NOT NULL
                        CHECK (uid_validity BETWEEN 0 AND 4294967295),
                    remote_uid INTEGER NOT NULL
                        CHECK (remote_uid BETWEEN 1 AND 4294967295),
                    seen INTEGER NOT NULL CHECK (seen IN (0, 1)),
                    flagged INTEGER NOT NULL CHECK (flagged IN (0, 1)),
                    updated_at_ms INTEGER NOT NULL
                ) STRICT;

                CREATE INDEX pending_mail_mutations_account
                    ON pending_mail_mutations (account_id, updated_at_ms);

                PRAGMA user_version = 3;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v4(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE message_attachments (
                    id TEXT PRIMARY KEY NOT NULL,
                    message_id TEXT NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    file_name TEXT NOT NULL,
                    content_type TEXT NOT NULL,
                    size_bytes INTEGER NOT NULL CHECK (size_bytes >= 0),
                    object_key TEXT NOT NULL UNIQUE
                ) STRICT;

                CREATE INDEX message_attachments_message
                    ON message_attachments (message_id, id);

                PRAGMA user_version = 4;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v5(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                ALTER TABLE message_attachments RENAME TO message_attachments_v4;
                DROP INDEX message_attachments_message;

                CREATE TABLE message_attachments (
                    id TEXT PRIMARY KEY NOT NULL,
                    message_id TEXT NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    file_name TEXT NOT NULL,
                    content_type TEXT NOT NULL,
                    size_bytes INTEGER NOT NULL CHECK (size_bytes >= 0),
                    object_key TEXT UNIQUE,
                    remote_section TEXT,
                    transfer_encoding TEXT,
                    CHECK (object_key IS NOT NULL OR remote_section IS NOT NULL),
                    CHECK (
                        (remote_section IS NULL AND transfer_encoding IS NULL)
                        OR
                        (remote_section IS NOT NULL AND transfer_encoding IS NOT NULL)
                    )
                ) STRICT;

                INSERT INTO message_attachments (
                    id, message_id, file_name, content_type, size_bytes, object_key,
                    remote_section, transfer_encoding
                )
                SELECT id, message_id, file_name, content_type, size_bytes, object_key,
                       NULL, NULL
                FROM message_attachments_v4;

                DROP TABLE message_attachments_v4;

                CREATE INDEX message_attachments_message
                    ON message_attachments (message_id, id);

                PRAGMA user_version = 5;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v6(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                ALTER TABLE remote_messages
                ADD COLUMN body_complete INTEGER NOT NULL DEFAULT 1
                    CHECK (body_complete IN (0, 1));

                PRAGMA user_version = 6;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v7(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE local_drafts (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    to_recipients TEXT NOT NULL,
                    cc_recipients TEXT NOT NULL,
                    bcc_recipients TEXT NOT NULL,
                    editor_delta_json TEXT NOT NULL
                ) STRICT;

                INSERT INTO local_drafts (
                    message_id, to_recipients, cc_recipients, bcc_recipients,
                    editor_delta_json
                )
                SELECT id, '', '', '', ''
                FROM messages
                WHERE (flags & 8) != 0 AND id LIKE 'local.%';

                PRAGMA user_version = 7;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v8(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE account_secrets (
                    account_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    password TEXT NOT NULL CHECK (length(password) > 0)
                ) STRICT;

                PRAGMA user_version = 8;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v14(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                ALTER TABLE account_secrets RENAME TO account_passwords_legacy;

                CREATE TABLE account_secrets (
                    account_id TEXT NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    key TEXT NOT NULL CHECK (length(key) BETWEEN 1 AND 64),
                    value TEXT NOT NULL CHECK (length(value) > 0),
                    PRIMARY KEY (account_id, key)
                ) STRICT;

                INSERT INTO account_secrets (account_id, key, value)
                SELECT account_id, 'password', password
                FROM account_passwords_legacy;

                DROP TABLE account_passwords_legacy;
                PRAGMA user_version = 14;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v9(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE VIRTUAL TABLE message_search USING fts5(
                    message_id UNINDEXED,
                    sender,
                    email,
                    subject,
                    preview,
                    body,
                    recipients,
                    tokenize = 'unicode61 remove_diacritics 2'
                );

                INSERT INTO message_search (
                    message_id, sender, email, subject, preview, body, recipients
                )
                SELECT
                    messages.id,
                    COALESCE(messages.from_display_name, ''),
                    messages.from_address,
                    messages.subject,
                    messages.preview,
                    COALESCE(message_bodies.plain_text, message_bodies.sanitized_html, ''),
                    COALESCE(local_drafts.to_recipients, '') || ' ' ||
                    COALESCE(local_drafts.cc_recipients, '') || ' ' ||
                    COALESCE(local_drafts.bcc_recipients, '')
                FROM messages
                LEFT JOIN message_bodies ON message_bodies.message_id = messages.id
                LEFT JOIN local_drafts ON local_drafts.message_id = messages.id;

                CREATE TRIGGER messages_search_insert
                AFTER INSERT ON messages BEGIN
                    INSERT INTO message_search (
                        message_id, sender, email, subject, preview, body, recipients
                    ) VALUES (
                        new.id,
                        COALESCE(new.from_display_name, ''),
                        new.from_address,
                        new.subject,
                        new.preview,
                        '',
                        ''
                    );
                END;

                CREATE TRIGGER messages_search_update
                AFTER UPDATE OF from_address, from_display_name, subject, preview ON messages BEGIN
                    UPDATE message_search SET
                        sender = COALESCE(new.from_display_name, ''),
                        email = new.from_address,
                        subject = new.subject,
                        preview = new.preview
                    WHERE message_id = old.id;
                END;

                CREATE TRIGGER messages_search_delete
                AFTER DELETE ON messages BEGIN
                    DELETE FROM message_search WHERE message_id = old.id;
                END;

                CREATE TRIGGER message_bodies_search_insert
                AFTER INSERT ON message_bodies BEGIN
                    UPDATE message_search
                    SET body = COALESCE(new.plain_text, new.sanitized_html, '')
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_bodies_search_update
                AFTER UPDATE OF plain_text, sanitized_html ON message_bodies BEGIN
                    UPDATE message_search
                    SET body = COALESCE(new.plain_text, new.sanitized_html, '')
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER local_drafts_search_insert
                AFTER INSERT ON local_drafts BEGIN
                    UPDATE message_search SET recipients =
                        new.to_recipients || ' ' ||
                        new.cc_recipients || ' ' ||
                        new.bcc_recipients
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER local_drafts_search_update
                AFTER UPDATE OF to_recipients, cc_recipients, bcc_recipients ON local_drafts BEGIN
                    UPDATE message_search SET recipients =
                        new.to_recipients || ' ' ||
                        new.cc_recipients || ' ' ||
                        new.bcc_recipients
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER local_drafts_search_delete
                AFTER DELETE ON local_drafts BEGIN
                    UPDATE message_search SET recipients = ''
                    WHERE message_id = old.message_id;
                END;

                PRAGMA user_version = 9;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

// The declarative SQL is intentionally kept together so the rebuilt FTS table
// and every trigger are reviewed and committed as one atomic migration.
#[allow(clippy::too_many_lines)]
fn apply_migration_v10(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                ALTER TABLE remote_messages
                ADD COLUMN catalog_complete INTEGER NOT NULL DEFAULT 0
                    CHECK (catalog_complete IN (0, 1));

                ALTER TABLE remote_messages
                ADD COLUMN body_requested INTEGER NOT NULL DEFAULT 1
                    CHECK (body_requested IN (0, 1));

                CREATE TABLE message_recipients (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    to_recipients TEXT NOT NULL DEFAULT '',
                    cc_recipients TEXT NOT NULL DEFAULT '',
                    bcc_recipients TEXT NOT NULL DEFAULT ''
                ) STRICT;

                INSERT INTO message_recipients (
                    message_id, to_recipients, cc_recipients, bcc_recipients
                )
                SELECT
                    message_id, to_recipients, cc_recipients, bcc_recipients
                FROM local_drafts;

                DROP TRIGGER messages_search_insert;
                DROP TRIGGER messages_search_update;
                DROP TRIGGER messages_search_delete;
                DROP TRIGGER message_bodies_search_insert;
                DROP TRIGGER message_bodies_search_update;
                DROP TRIGGER local_drafts_search_insert;
                DROP TRIGGER local_drafts_search_update;
                DROP TRIGGER local_drafts_search_delete;
                DROP TABLE message_search;

                CREATE VIRTUAL TABLE message_search USING fts5(
                    message_id UNINDEXED,
                    subject,
                    sender,
                    email,
                    recipients,
                    attachment_names,
                    preview,
                    body,
                    prefix = '2 3 4',
                    tokenize = 'unicode61 remove_diacritics 2'
                );

                INSERT INTO message_search (
                    message_id, subject, sender, email, recipients,
                    attachment_names, preview, body
                )
                SELECT
                    messages.id,
                    messages.subject,
                    COALESCE(messages.from_display_name, ''),
                    messages.from_address,
                    COALESCE(message_recipients.to_recipients, '') || ' ' ||
                    COALESCE(message_recipients.cc_recipients, '') || ' ' ||
                    COALESCE(message_recipients.bcc_recipients, ''),
                    COALESCE((
                        SELECT group_concat(file_name, ' ')
                        FROM message_attachments
                        WHERE message_attachments.message_id = messages.id
                    ), ''),
                    messages.preview,
                    COALESCE(message_bodies.plain_text, message_bodies.sanitized_html, '')
                FROM messages
                LEFT JOIN message_bodies ON message_bodies.message_id = messages.id
                LEFT JOIN message_recipients
                    ON message_recipients.message_id = messages.id;

                CREATE TRIGGER messages_search_insert
                AFTER INSERT ON messages BEGIN
                    INSERT INTO message_search (
                        message_id, subject, sender, email, recipients,
                        attachment_names, preview, body
                    ) VALUES (
                        new.id,
                        new.subject,
                        COALESCE(new.from_display_name, ''),
                        new.from_address,
                        '',
                        '',
                        new.preview,
                        ''
                    );
                END;

                CREATE TRIGGER messages_search_update
                AFTER UPDATE OF from_address, from_display_name, subject, preview ON messages BEGIN
                    UPDATE message_search SET
                        subject = new.subject,
                        sender = COALESCE(new.from_display_name, ''),
                        email = new.from_address,
                        preview = new.preview
                    WHERE message_id = old.id;
                END;

                CREATE TRIGGER messages_search_delete
                AFTER DELETE ON messages BEGIN
                    DELETE FROM message_search WHERE message_id = old.id;
                END;

                CREATE TRIGGER message_bodies_search_insert
                AFTER INSERT ON message_bodies BEGIN
                    UPDATE message_search
                    SET body = COALESCE(new.plain_text, new.sanitized_html, '')
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_bodies_search_update
                AFTER UPDATE OF plain_text, sanitized_html ON message_bodies BEGIN
                    UPDATE message_search
                    SET body = COALESCE(new.plain_text, new.sanitized_html, '')
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_bodies_search_delete
                AFTER DELETE ON message_bodies BEGIN
                    UPDATE message_search SET body = ''
                    WHERE message_id = old.message_id;
                END;

                CREATE TRIGGER message_recipients_search_insert
                AFTER INSERT ON message_recipients BEGIN
                    UPDATE message_search SET recipients =
                        new.to_recipients || ' ' ||
                        new.cc_recipients || ' ' ||
                        new.bcc_recipients
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_recipients_search_update
                AFTER UPDATE OF to_recipients, cc_recipients, bcc_recipients
                ON message_recipients BEGIN
                    UPDATE message_search SET recipients =
                        new.to_recipients || ' ' ||
                        new.cc_recipients || ' ' ||
                        new.bcc_recipients
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_recipients_search_delete
                AFTER DELETE ON message_recipients BEGIN
                    UPDATE message_search SET recipients = ''
                    WHERE message_id = old.message_id;
                END;

                CREATE TRIGGER message_attachments_search_insert
                AFTER INSERT ON message_attachments BEGIN
                    UPDATE message_search SET attachment_names = COALESCE((
                        SELECT group_concat(file_name, ' ')
                        FROM message_attachments
                        WHERE message_id = new.message_id
                    ), '')
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_attachments_search_update
                AFTER UPDATE OF message_id, file_name ON message_attachments BEGIN
                    UPDATE message_search SET attachment_names = COALESCE((
                        SELECT group_concat(file_name, ' ')
                        FROM message_attachments
                        WHERE message_id = old.message_id
                    ), '')
                    WHERE message_id = old.message_id;
                    UPDATE message_search SET attachment_names = COALESCE((
                        SELECT group_concat(file_name, ' ')
                        FROM message_attachments
                        WHERE message_id = new.message_id
                    ), '')
                    WHERE message_id = new.message_id;
                END;

                CREATE TRIGGER message_attachments_search_delete
                AFTER DELETE ON message_attachments BEGIN
                    UPDATE message_search SET attachment_names = COALESCE((
                        SELECT group_concat(file_name, ' ')
                        FROM message_attachments
                        WHERE message_id = old.message_id
                    ), '')
                    WHERE message_id = old.message_id;
                END;

                PRAGMA user_version = 10;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v11(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE remote_mailbox_sync_states (
                    account_id TEXT NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    remote_mailbox TEXT NOT NULL CHECK (length(remote_mailbox) > 0),
                    uid_validity INTEGER NOT NULL
                        CHECK (uid_validity BETWEEN 0 AND 4294967295),
                    uid_next INTEGER
                        CHECK (uid_next BETWEEN 1 AND 4294967295),
                    highest_modseq TEXT,
                    catalog_complete INTEGER NOT NULL DEFAULT 0
                        CHECK (catalog_complete IN (0, 1)),
                    last_full_reconcile_at_ms INTEGER NOT NULL
                        CHECK (last_full_reconcile_at_ms >= 0),
                    PRIMARY KEY (account_id, remote_mailbox)
                ) STRICT;

                PRAGMA user_version = 11;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v12(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE pending_draft_operations (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    target_mailbox TEXT NOT NULL CHECK (length(target_mailbox) > 0),
                    operation TEXT NOT NULL
                        CHECK (operation IN ('upsert', 'delete')),
                    previous_remote_mailbox TEXT,
                    previous_uid_validity INTEGER
                        CHECK (previous_uid_validity BETWEEN 0 AND 4294967295),
                    previous_remote_uid INTEGER
                        CHECK (previous_remote_uid BETWEEN 1 AND 4294967295),
                    updated_at_ms INTEGER NOT NULL,
                    CHECK (
                        (previous_remote_mailbox IS NULL
                            AND previous_uid_validity IS NULL
                            AND previous_remote_uid IS NULL)
                        OR
                        (previous_remote_mailbox IS NOT NULL
                            AND length(previous_remote_mailbox) > 0
                            AND previous_uid_validity IS NOT NULL
                            AND previous_remote_uid IS NOT NULL)
                    ),
                    CHECK (operation != 'delete' OR previous_remote_uid IS NOT NULL)
                ) STRICT;

                CREATE INDEX pending_draft_operations_account
                    ON pending_draft_operations (account_id, updated_at_ms);

                PRAGMA user_version = 12;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v13(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE workspace_preferences (
                    key TEXT PRIMARY KEY NOT NULL CHECK (length(key) BETWEEN 1 AND 100),
                    value TEXT NOT NULL CHECK (length(value) <= 20000)
                ) STRICT;

                PRAGMA user_version = 13;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Generalizes remote message identity from IMAP UIDs to provider IDs.
///
/// Every row keeps exactly one identity form: the IMAP `uid_validity`/`remote_uid`
/// pair or an opaque `remote_id`. Mailboxes gain a provider-side `remote_name`
/// so a folder can carry a display name that differs from its stable remote
/// identifier, accounts record their protocol family, and mailbox sync states
/// can hold an opaque delta cursor.
#[allow(clippy::too_many_lines)]
fn apply_migration_v15(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                ALTER TABLE mail_accounts
                ADD COLUMN provider TEXT NOT NULL DEFAULT 'imap'
                    CHECK (provider IN ('imap', 'microsoft_graph'));

                ALTER TABLE mailboxes ADD COLUMN remote_name TEXT
                    CHECK (remote_name IS NULL OR length(remote_name) BETWEEN 1 AND 1024);

                UPDATE mailboxes SET remote_name = display_name
                WHERE account_id IN (SELECT id FROM mail_accounts);

                ALTER TABLE remote_mailbox_sync_states ADD COLUMN delta_cursor TEXT
                    CHECK (delta_cursor IS NULL OR length(delta_cursor) BETWEEN 1 AND 8192);

                CREATE TABLE remote_messages_v15 (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL,
                    remote_mailbox TEXT NOT NULL,
                    uid_validity INTEGER
                        CHECK (uid_validity BETWEEN 0 AND 4294967295),
                    remote_uid INTEGER
                        CHECK (remote_uid BETWEEN 1 AND 4294967295),
                    remote_id TEXT
                        CHECK (length(remote_id) BETWEEN 1 AND 1024),
                    catalog_complete INTEGER NOT NULL DEFAULT 0
                        CHECK (catalog_complete IN (0, 1)),
                    body_requested INTEGER NOT NULL DEFAULT 1
                        CHECK (body_requested IN (0, 1)),
                    body_complete INTEGER NOT NULL DEFAULT 1
                        CHECK (body_complete IN (0, 1)),
                    CHECK (
                        (uid_validity IS NOT NULL AND remote_uid IS NOT NULL
                            AND remote_id IS NULL)
                        OR
                        (uid_validity IS NULL AND remote_uid IS NULL
                            AND remote_id IS NOT NULL)
                    )
                ) STRICT;

                INSERT INTO remote_messages_v15 (
                    message_id, account_id, remote_mailbox, uid_validity, remote_uid,
                    remote_id, catalog_complete, body_requested, body_complete
                )
                SELECT message_id, account_id, remote_mailbox, uid_validity, remote_uid,
                       NULL, catalog_complete, body_requested, body_complete
                FROM remote_messages;

                DROP TABLE remote_messages;
                ALTER TABLE remote_messages_v15 RENAME TO remote_messages;
                CREATE INDEX remote_messages_account
                    ON remote_messages (account_id);
                CREATE INDEX remote_messages_mailbox
                    ON remote_messages (account_id, remote_mailbox);

                CREATE TABLE pending_mail_mutations_v15 (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL,
                    source_mailbox TEXT NOT NULL,
                    target_mailbox TEXT,
                    uid_validity INTEGER
                        CHECK (uid_validity BETWEEN 0 AND 4294967295),
                    remote_uid INTEGER
                        CHECK (remote_uid BETWEEN 1 AND 4294967295),
                    remote_id TEXT
                        CHECK (length(remote_id) BETWEEN 1 AND 1024),
                    seen INTEGER NOT NULL CHECK (seen IN (0, 1)),
                    flagged INTEGER NOT NULL CHECK (flagged IN (0, 1)),
                    updated_at_ms INTEGER NOT NULL,
                    CHECK (
                        (uid_validity IS NOT NULL AND remote_uid IS NOT NULL
                            AND remote_id IS NULL)
                        OR
                        (uid_validity IS NULL AND remote_uid IS NULL
                            AND remote_id IS NOT NULL)
                    )
                ) STRICT;

                INSERT INTO pending_mail_mutations_v15 (
                    message_id, account_id, source_mailbox, target_mailbox,
                    uid_validity, remote_uid, remote_id, seen, flagged, updated_at_ms
                )
                SELECT message_id, account_id, source_mailbox, target_mailbox,
                       uid_validity, remote_uid, NULL, seen, flagged, updated_at_ms
                FROM pending_mail_mutations;

                DROP TABLE pending_mail_mutations;
                ALTER TABLE pending_mail_mutations_v15 RENAME TO pending_mail_mutations;
                CREATE INDEX pending_mail_mutations_account
                    ON pending_mail_mutations (account_id, updated_at_ms);

                CREATE TABLE pending_draft_operations_v15 (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    target_mailbox TEXT NOT NULL CHECK (length(target_mailbox) > 0),
                    operation TEXT NOT NULL
                        CHECK (operation IN ('upsert', 'delete')),
                    previous_remote_mailbox TEXT
                        CHECK (previous_remote_mailbox IS NULL
                            OR length(previous_remote_mailbox) > 0),
                    previous_uid_validity INTEGER
                        CHECK (previous_uid_validity BETWEEN 0 AND 4294967295),
                    previous_remote_uid INTEGER
                        CHECK (previous_remote_uid BETWEEN 1 AND 4294967295),
                    previous_remote_id TEXT
                        CHECK (length(previous_remote_id) BETWEEN 1 AND 1024),
                    updated_at_ms INTEGER NOT NULL,
                    CHECK (
                        (previous_remote_mailbox IS NULL
                            AND previous_uid_validity IS NULL
                            AND previous_remote_uid IS NULL
                            AND previous_remote_id IS NULL)
                        OR
                        (previous_remote_mailbox IS NOT NULL
                            AND previous_uid_validity IS NOT NULL
                            AND previous_remote_uid IS NOT NULL
                            AND previous_remote_id IS NULL)
                        OR
                        (previous_remote_mailbox IS NOT NULL
                            AND previous_uid_validity IS NULL
                            AND previous_remote_uid IS NULL
                            AND previous_remote_id IS NOT NULL)
                    ),
                    CHECK (operation != 'delete' OR previous_remote_mailbox IS NOT NULL)
                ) STRICT;

                INSERT INTO pending_draft_operations_v15 (
                    message_id, account_id, target_mailbox, operation,
                    previous_remote_mailbox, previous_uid_validity,
                    previous_remote_uid, previous_remote_id, updated_at_ms
                )
                SELECT message_id, account_id, target_mailbox, operation,
                       previous_remote_mailbox, previous_uid_validity,
                       previous_remote_uid, NULL, updated_at_ms
                FROM pending_draft_operations;

                DROP TABLE pending_draft_operations;
                ALTER TABLE pending_draft_operations_v15
                    RENAME TO pending_draft_operations;
                CREATE INDEX pending_draft_operations_account
                    ON pending_draft_operations (account_id, updated_at_ms);

                PRAGMA user_version = 15;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Stores send-as aliases per account. Aliases are configuration, not secret
/// material, and disappear together with their account.
fn apply_migration_v16(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE mail_account_aliases (
                    account_id TEXT NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    position INTEGER NOT NULL CHECK (position >= 0),
                    address TEXT NOT NULL COLLATE NOCASE,
                    display_name TEXT,
                    PRIMARY KEY (account_id, address)
                ) STRICT;

                PRAGMA user_version = 16;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Gives calendar events, tasks, and contacts the details of a full
/// personal information manager: all-day events with descriptions and
/// reminders, tasks with status, priority, dates, notes, and reminders, and
/// contacts with several email addresses, phone numbers, and postal
/// addresses. Existing rows are carried over; the single contact email
/// becomes the first entry of the new email list.
#[allow(clippy::too_many_lines)]
fn apply_migration_v17(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE calendar_events_v17 (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    starts_at_ms INTEGER NOT NULL,
                    ends_at_ms INTEGER NOT NULL,
                    all_day INTEGER NOT NULL DEFAULT 0 CHECK (all_day IN (0, 1)),
                    location TEXT,
                    description TEXT,
                    reminder_minutes_before INTEGER
                        CHECK (reminder_minutes_before IS NULL
                            OR reminder_minutes_before >= 0),
                    reminder_dismissed INTEGER NOT NULL DEFAULT 0
                        CHECK (reminder_dismissed IN (0, 1)),
                    CHECK (ends_at_ms > starts_at_ms)
                ) STRICT;

                INSERT INTO calendar_events_v17 (
                    id, title, starts_at_ms, ends_at_ms, location
                )
                SELECT id, title, starts_at_ms, ends_at_ms, location
                FROM calendar_events;

                DROP TABLE calendar_events;
                ALTER TABLE calendar_events_v17 RENAME TO calendar_events;
                CREATE INDEX calendar_events_start
                    ON calendar_events (starts_at_ms);

                CREATE TABLE tasks_v17 (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    description TEXT,
                    starts_at_ms INTEGER,
                    due_at_ms INTEGER,
                    status TEXT NOT NULL DEFAULT 'not_started'
                        CHECK (status IN (
                            'not_started', 'in_progress', 'waiting',
                            'deferred', 'completed'
                        )),
                    priority TEXT NOT NULL DEFAULT 'normal'
                        CHECK (priority IN ('low', 'normal', 'high')),
                    reminder_at_ms INTEGER,
                    reminder_dismissed INTEGER NOT NULL DEFAULT 0
                        CHECK (reminder_dismissed IN (0, 1)),
                    completed_at_ms INTEGER
                ) STRICT;

                INSERT INTO tasks_v17 (id, title, due_at_ms, status)
                SELECT id, title, due_at_ms,
                       CASE completed WHEN 1 THEN 'completed' ELSE 'not_started' END
                FROM tasks;

                DROP TABLE tasks;
                ALTER TABLE tasks_v17 RENAME TO tasks;
                CREATE INDEX tasks_state_due
                    ON tasks (status, due_at_ms);

                DROP INDEX contacts_display_name;
                ALTER TABLE contacts RENAME TO contacts_v2;

                CREATE TABLE contacts (
                    id TEXT PRIMARY KEY NOT NULL,
                    display_name TEXT NOT NULL,
                    company TEXT,
                    job_title TEXT,
                    birthday TEXT,
                    website TEXT,
                    notes TEXT
                ) STRICT;

                CREATE INDEX contacts_display_name
                    ON contacts (display_name COLLATE NOCASE);

                CREATE TABLE contact_emails (
                    contact_id TEXT NOT NULL
                        REFERENCES contacts(id) ON DELETE CASCADE,
                    position INTEGER NOT NULL CHECK (position >= 0),
                    label TEXT NOT NULL
                        CHECK (label IN ('work', 'home', 'mobile', 'fax', 'other')),
                    address TEXT NOT NULL,
                    PRIMARY KEY (contact_id, position)
                ) STRICT;

                CREATE TABLE contact_phones (
                    contact_id TEXT NOT NULL
                        REFERENCES contacts(id) ON DELETE CASCADE,
                    position INTEGER NOT NULL CHECK (position >= 0),
                    label TEXT NOT NULL
                        CHECK (label IN ('work', 'home', 'mobile', 'fax', 'other')),
                    number TEXT NOT NULL,
                    PRIMARY KEY (contact_id, position)
                ) STRICT;

                CREATE TABLE contact_addresses (
                    contact_id TEXT NOT NULL
                        REFERENCES contacts(id) ON DELETE CASCADE,
                    position INTEGER NOT NULL CHECK (position >= 0),
                    label TEXT NOT NULL
                        CHECK (label IN ('work', 'home', 'mobile', 'fax', 'other')),
                    street TEXT NOT NULL,
                    postal_code TEXT NOT NULL,
                    city TEXT NOT NULL,
                    country TEXT NOT NULL,
                    PRIMARY KEY (contact_id, position)
                ) STRICT;

                INSERT INTO contacts (id, display_name)
                SELECT id, display_name FROM contacts_v2;

                INSERT INTO contact_emails (contact_id, position, label, address)
                SELECT id, 0, 'other', email
                FROM contacts_v2
                WHERE email != '';

                DROP TABLE contacts_v2;

                PRAGMA user_version = 17;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Adds recurrence to calendar events and prepares every personal record for
/// CalDAV/CardDAV synchronization: accounts, their collections and secrets,
/// per-record collection membership with UID, resource path, entity tag and
/// a dirty flag, and a list of deletions still to be sent to the server. The
/// boolean "reminder closed" of events becomes "closed through this
/// occurrence" so recurring events can close one occurrence at a time.
#[allow(clippy::too_many_lines)]
fn apply_migration_v18(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
                CREATE TABLE dav_accounts (
                    id TEXT PRIMARY KEY NOT NULL,
                    display_name TEXT NOT NULL,
                    server_url TEXT NOT NULL,
                    username TEXT NOT NULL,
                    last_sync_at_ms INTEGER
                ) STRICT;

                CREATE TABLE dav_account_secrets (
                    account_id TEXT NOT NULL
                        REFERENCES dav_accounts(id) ON DELETE CASCADE,
                    key TEXT NOT NULL CHECK (length(key) BETWEEN 1 AND 64),
                    value TEXT NOT NULL CHECK (length(value) > 0),
                    PRIMARY KEY (account_id, key)
                ) STRICT;

                CREATE TABLE dav_collections (
                    id TEXT PRIMARY KEY NOT NULL,
                    account_id TEXT NOT NULL
                        REFERENCES dav_accounts(id) ON DELETE CASCADE,
                    kind TEXT NOT NULL
                        CHECK (kind IN ('calendar', 'task_list', 'address_book')),
                    href TEXT NOT NULL,
                    display_name TEXT NOT NULL,
                    color TEXT,
                    ctag TEXT,
                    enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
                    position INTEGER NOT NULL DEFAULT 0 CHECK (position >= 0),
                    UNIQUE (account_id, href)
                ) STRICT;

                CREATE TABLE dav_deleted_items (
                    collection_id TEXT NOT NULL
                        REFERENCES dav_collections(id) ON DELETE CASCADE,
                    href TEXT NOT NULL,
                    etag TEXT,
                    PRIMARY KEY (collection_id, href)
                ) STRICT;

                CREATE TABLE calendar_events_v18 (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    starts_at_ms INTEGER NOT NULL,
                    ends_at_ms INTEGER NOT NULL,
                    all_day INTEGER NOT NULL DEFAULT 0 CHECK (all_day IN (0, 1)),
                    location TEXT,
                    description TEXT,
                    reminder_minutes_before INTEGER
                        CHECK (reminder_minutes_before IS NULL
                            OR reminder_minutes_before >= 0),
                    reminder_dismissed_through_ms INTEGER,
                    recurrence_frequency TEXT
                        CHECK (recurrence_frequency IS NULL
                            OR recurrence_frequency IN (
                                'daily', 'weekly', 'monthly', 'yearly'
                            )),
                    recurrence_interval INTEGER NOT NULL DEFAULT 1
                        CHECK (recurrence_interval >= 1),
                    recurrence_weekdays TEXT NOT NULL DEFAULT '',
                    recurrence_until_ms INTEGER,
                    recurrence_count INTEGER
                        CHECK (recurrence_count IS NULL OR recurrence_count >= 1),
                    exception_dates TEXT NOT NULL DEFAULT '',
                    collection_id TEXT
                        REFERENCES dav_collections(id) ON DELETE CASCADE,
                    uid TEXT,
                    remote_href TEXT,
                    etag TEXT,
                    dirty INTEGER NOT NULL DEFAULT 0 CHECK (dirty IN (0, 1)),
                    CHECK (ends_at_ms > starts_at_ms)
                ) STRICT;

                INSERT INTO calendar_events_v18 (
                    id, title, starts_at_ms, ends_at_ms, all_day, location, description,
                    reminder_minutes_before, reminder_dismissed_through_ms
                )
                SELECT id, title, starts_at_ms, ends_at_ms, all_day, location, description,
                       reminder_minutes_before,
                       CASE reminder_dismissed WHEN 1 THEN starts_at_ms ELSE NULL END
                FROM calendar_events;

                DROP TABLE calendar_events;
                ALTER TABLE calendar_events_v18 RENAME TO calendar_events;
                CREATE INDEX calendar_events_start
                    ON calendar_events (starts_at_ms);
                CREATE INDEX calendar_events_collection
                    ON calendar_events (collection_id, remote_href);

                ALTER TABLE tasks ADD COLUMN collection_id TEXT
                    REFERENCES dav_collections(id) ON DELETE CASCADE;
                ALTER TABLE tasks ADD COLUMN uid TEXT;
                ALTER TABLE tasks ADD COLUMN remote_href TEXT;
                ALTER TABLE tasks ADD COLUMN etag TEXT;
                ALTER TABLE tasks ADD COLUMN dirty INTEGER NOT NULL DEFAULT 0
                    CHECK (dirty IN (0, 1));
                CREATE INDEX tasks_collection
                    ON tasks (collection_id, remote_href);

                ALTER TABLE contacts ADD COLUMN collection_id TEXT
                    REFERENCES dav_collections(id) ON DELETE CASCADE;
                ALTER TABLE contacts ADD COLUMN uid TEXT;
                ALTER TABLE contacts ADD COLUMN remote_href TEXT;
                ALTER TABLE contacts ADD COLUMN etag TEXT;
                ALTER TABLE contacts ADD COLUMN dirty INTEGER NOT NULL DEFAULT 0
                    CHECK (dirty IN (0, 1));
                CREATE INDEX contacts_collection
                    ON contacts (collection_id, remote_href);

                PRAGMA user_version = 18;
                ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Recovery copies are ordinary local records. Provenance deliberately has no
/// foreign key to accounts/collections: remote removal must not erase recovery.
fn apply_migration_v19(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "CREATE TABLE dav_conflicts (
            recovery_id TEXT PRIMARY KEY NOT NULL,
            item_kind TEXT NOT NULL CHECK (item_kind IN ('calendar_events', 'tasks', 'contacts')),
            original_id TEXT NOT NULL,
            account_id TEXT NOT NULL,
            collection_id TEXT NOT NULL,
            collection_name TEXT NOT NULL,
            original_title TEXT NOT NULL,
            uid TEXT NOT NULL,
            href TEXT NOT NULL,
            etag TEXT,
            created_at_ms INTEGER NOT NULL DEFAULT (CAST(unixepoch('subsec') * 1000 AS INTEGER))
        ) STRICT;
        CREATE INDEX dav_conflicts_account ON dav_conflicts (account_id);
        CREATE TRIGGER calendar_conflict_removed AFTER DELETE ON calendar_events BEGIN
            DELETE FROM dav_conflicts WHERE recovery_id = OLD.id AND item_kind = 'calendar_events';
        END;
        CREATE TRIGGER task_conflict_removed AFTER DELETE ON tasks BEGIN
            DELETE FROM dav_conflicts WHERE recovery_id = OLD.id AND item_kind = 'tasks';
        END;
        CREATE TRIGGER contact_conflict_removed AFTER DELETE ON contacts BEGIN
            DELETE FROM dav_conflicts WHERE recovery_id = OLD.id AND item_kind = 'contacts';
        END;
        PRAGMA user_version = 19;",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Keys the search index by an indexed row ID.
///
/// `message_search.message_id` is an UNINDEXED FTS5 column, so every trigger
/// that looked a row up by it scanned the whole index. Saving or deleting one
/// message therefore cost time proportional to the whole mailbox cache, and
/// removing an account or caching a large mailbox grew quadratically.
/// `message_search_keys` maps each message to the FTS row ID; its INTEGER
/// PRIMARY KEY stays stable across `VACUUM`, unlike the implicit row IDs of
/// `messages`. The existing index is kept: its row IDs are adopted as keys.
#[allow(clippy::too_many_lines)]
fn apply_migration_v20(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
            CREATE TABLE IF NOT EXISTS message_search_keys (
                search_rowid INTEGER PRIMARY KEY,
                message_id TEXT NOT NULL UNIQUE
            ) STRICT;

            INSERT OR IGNORE INTO message_search_keys (search_rowid, message_id)
            SELECT rowid, message_id FROM message_search ORDER BY rowid;

            DROP TRIGGER IF EXISTS messages_search_insert;
            DROP TRIGGER IF EXISTS messages_search_update;
            DROP TRIGGER IF EXISTS messages_search_delete;
            DROP TRIGGER IF EXISTS message_bodies_search_insert;
            DROP TRIGGER IF EXISTS message_bodies_search_update;
            DROP TRIGGER IF EXISTS message_bodies_search_delete;
            DROP TRIGGER IF EXISTS message_recipients_search_insert;
            DROP TRIGGER IF EXISTS message_recipients_search_update;
            DROP TRIGGER IF EXISTS message_recipients_search_delete;
            DROP TRIGGER IF EXISTS message_attachments_search_insert;
            DROP TRIGGER IF EXISTS message_attachments_search_update;
            DROP TRIGGER IF EXISTS message_attachments_search_delete;

            CREATE TRIGGER messages_search_insert
            AFTER INSERT ON messages BEGIN
                INSERT OR IGNORE INTO message_search_keys (message_id) VALUES (new.id);
                DELETE FROM message_search WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys WHERE message_id = new.id
                );
                INSERT INTO message_search (
                    rowid, message_id, subject, sender, email, recipients,
                    attachment_names, preview, body
                ) VALUES (
                    (SELECT search_rowid FROM message_search_keys WHERE message_id = new.id),
                    new.id,
                    new.subject,
                    COALESCE(new.from_display_name, ''),
                    new.from_address,
                    '',
                    '',
                    new.preview,
                    ''
                );
            END;

            CREATE TRIGGER messages_search_update
            AFTER UPDATE OF from_address, from_display_name, subject, preview ON messages BEGIN
                UPDATE message_search SET
                    subject = new.subject,
                    sender = COALESCE(new.from_display_name, ''),
                    email = new.from_address,
                    preview = new.preview
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys WHERE message_id = old.id
                );
            END;

            CREATE TRIGGER messages_search_delete
            AFTER DELETE ON messages BEGIN
                DELETE FROM message_search WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys WHERE message_id = old.id
                );
                DELETE FROM message_search_keys WHERE message_id = old.id;
            END;

            CREATE TRIGGER message_bodies_search_insert
            AFTER INSERT ON message_bodies BEGIN
                UPDATE message_search
                SET body = COALESCE(new.plain_text, new.sanitized_html, '')
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = new.message_id
                );
            END;

            CREATE TRIGGER message_bodies_search_update
            AFTER UPDATE OF plain_text, sanitized_html ON message_bodies BEGIN
                UPDATE message_search
                SET body = COALESCE(new.plain_text, new.sanitized_html, '')
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = new.message_id
                );
            END;

            CREATE TRIGGER message_bodies_search_delete
            AFTER DELETE ON message_bodies BEGIN
                UPDATE message_search SET body = ''
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = old.message_id
                );
            END;

            CREATE TRIGGER message_recipients_search_insert
            AFTER INSERT ON message_recipients BEGIN
                UPDATE message_search SET recipients =
                    new.to_recipients || ' ' ||
                    new.cc_recipients || ' ' ||
                    new.bcc_recipients
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = new.message_id
                );
            END;

            CREATE TRIGGER message_recipients_search_update
            AFTER UPDATE OF to_recipients, cc_recipients, bcc_recipients
            ON message_recipients BEGIN
                UPDATE message_search SET recipients =
                    new.to_recipients || ' ' ||
                    new.cc_recipients || ' ' ||
                    new.bcc_recipients
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = new.message_id
                );
            END;

            CREATE TRIGGER message_recipients_search_delete
            AFTER DELETE ON message_recipients BEGIN
                UPDATE message_search SET recipients = ''
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = old.message_id
                );
            END;

            CREATE TRIGGER message_attachments_search_insert
            AFTER INSERT ON message_attachments BEGIN
                UPDATE message_search SET attachment_names = COALESCE((
                    SELECT group_concat(file_name, ' ')
                    FROM message_attachments
                    WHERE message_id = new.message_id
                ), '')
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = new.message_id
                );
            END;

            CREATE TRIGGER message_attachments_search_update
            AFTER UPDATE OF message_id, file_name ON message_attachments BEGIN
                UPDATE message_search SET attachment_names = COALESCE((
                    SELECT group_concat(file_name, ' ')
                    FROM message_attachments
                    WHERE message_id = old.message_id
                ), '')
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = old.message_id
                );
                UPDATE message_search SET attachment_names = COALESCE((
                    SELECT group_concat(file_name, ' ')
                    FROM message_attachments
                    WHERE message_id = new.message_id
                ), '')
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = new.message_id
                );
            END;

            CREATE TRIGGER message_attachments_search_delete
            AFTER DELETE ON message_attachments BEGIN
                UPDATE message_search SET attachment_names = COALESCE((
                    SELECT group_concat(file_name, ' ')
                    FROM message_attachments
                    WHERE message_id = old.message_id
                ), '')
                WHERE rowid = (
                    SELECT search_rowid FROM message_search_keys
                    WHERE message_id = old.message_id
                );
            END;

            PRAGMA user_version = 20;
            ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Stores the name recipients see as the sender, separate from the account
/// label. Until now the label, such as "Gmail" or "Work", was sent as the
/// sender name. Existing accounts start without a sender name, so they send
/// the bare address until the user enters one.
fn apply_migration_v21(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    let has_sender_name: bool = transaction
        .query_row(
            "SELECT EXISTS(
                SELECT 1 FROM pragma_table_info('mail_accounts') WHERE name = 'sender_name'
            )",
            [],
            |row| row.get(0),
        )
        .map_err(storage_error)?;
    if !has_sender_name {
        transaction
            .execute_batch(
                "ALTER TABLE mail_accounts ADD COLUMN sender_name TEXT
                    CHECK (sender_name IS NULL OR length(sender_name) BETWEEN 1 AND 255);",
            )
            .map_err(storage_error)?;
    }
    transaction
        .execute_batch("PRAGMA user_version = 21;")
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Lets a collection belong to a mail account as well as a DAV account:
/// Microsoft accounts bring their calendars, address books, and task lists
/// through Microsoft Graph. `SQLite` cannot reference two parent tables, so
/// the foreign key to `dav_accounts` goes; deleting either kind of account
/// removes its collections explicitly.
///
/// The table is rebuilt following the `SQLite` procedure for schema changes:
/// foreign keys are switched off so dropping the old table does not cascade
/// into the records that reference it by name.
fn apply_migration_v22(connection: &mut Connection) -> Result<(), ApplicationError> {
    // `legacy_alter_table` keeps the rename from re-checking unrelated
    // triggers and views; none of them refers to this table.
    connection
        .execute_batch("PRAGMA foreign_keys = OFF; PRAGMA legacy_alter_table = ON;")
        .map_err(storage_error)?;
    let result = rebuild_dav_collections(connection);
    let restored = connection
        .execute_batch("PRAGMA legacy_alter_table = OFF; PRAGMA foreign_keys = ON;")
        .map_err(storage_error);
    result.and(restored)
}

/// Keeps the server-reported size of every message so the largest ones can
/// be found. Synchronization fills in the sizes of messages cached before.
fn apply_migration_v23(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    let has_column = |table: &str, name: &str| -> Result<bool, ApplicationError> {
        transaction
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM pragma_table_info(?1) WHERE name = ?2)",
                [table, name],
                |row| row.get(0),
            )
            .map_err(storage_error)
    };
    if !has_column("messages", "size_bytes")? {
        transaction
            .execute_batch(
                "ALTER TABLE messages ADD COLUMN size_bytes INTEGER
                    CHECK (size_bytes IS NULL OR size_bytes >= 0);",
            )
            .map_err(storage_error)?;
    }
    if has_column("messages", "mailbox_id")? && has_column("messages", "account_id")? {
        transaction
            .execute_batch(
                "CREATE INDEX IF NOT EXISTS messages_mailbox_size
                    ON messages (mailbox_id, size_bytes DESC);
                 CREATE INDEX IF NOT EXISTS messages_account_size
                    ON messages (account_id, size_bytes DESC);",
            )
            .map_err(storage_error)?;
    }
    transaction
        .execute_batch("PRAGMA user_version = 23;")
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Remembers folders the user emptied until the server removed their
/// messages too.
fn apply_migration_v24(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
            CREATE TABLE IF NOT EXISTS pending_mailbox_purges (
                account_id TEXT NOT NULL,
                remote_mailbox TEXT NOT NULL CHECK (length(remote_mailbox) > 0),
                uid_validity INTEGER
                    CHECK (uid_validity BETWEEN 0 AND 4294967295),
                max_uid INTEGER
                    CHECK (max_uid BETWEEN 0 AND 4294967295),
                received_before_ms INTEGER NOT NULL,
                PRIMARY KEY (account_id, remote_mailbox)
            ) STRICT;
            PRAGMA user_version = 24;
            ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

/// Stores exactly the cached Graph identities approved by the user.
fn apply_migration_v25(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
            CREATE TABLE IF NOT EXISTS pending_graph_purge_messages (
                account_id TEXT NOT NULL,
                remote_mailbox TEXT NOT NULL,
                remote_id TEXT NOT NULL CHECK (length(remote_id) > 0),
                PRIMARY KEY (account_id, remote_mailbox, remote_id),
                FOREIGN KEY (account_id, remote_mailbox)
                    REFERENCES pending_mailbox_purges (account_id, remote_mailbox) ON DELETE CASCADE
            ) STRICT;

            -- A timestamp-only Graph job cannot establish which messages were approved.
            DELETE FROM pending_mailbox_purges WHERE account_id IN (
                SELECT id FROM mail_accounts WHERE provider = 'microsoft_graph'
            );
            PRAGMA user_version = 25;
            ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn apply_migration_v26(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
            CREATE TABLE IF NOT EXISTS pending_message_deletions (
                message_key TEXT PRIMARY KEY NOT NULL,
                account_id TEXT NOT NULL,
                remote_mailbox TEXT NOT NULL CHECK (length(remote_mailbox) > 0),
                uid_validity INTEGER
                    CHECK (uid_validity BETWEEN 0 AND 4294967295),
                remote_uid INTEGER
                    CHECK (remote_uid BETWEEN 1 AND 4294967295),
                remote_id TEXT,
                CHECK ((remote_uid IS NULL) = (uid_validity IS NULL)),
                CHECK ((remote_uid IS NULL) <> (remote_id IS NULL))
            ) STRICT;
            CREATE INDEX IF NOT EXISTS pending_message_deletions_account
                ON pending_message_deletions (account_id, remote_mailbox);
            PRAGMA user_version = 26;
            ",
        )
        .map_err(storage_error)?;
    transaction.commit().map_err(storage_error)
}

fn rebuild_dav_collections(connection: &mut Connection) -> Result<(), ApplicationError> {
    let transaction = connection.transaction().map_err(storage_error)?;
    transaction
        .execute_batch(
            "
            CREATE TABLE dav_collections_v22 (
                id TEXT PRIMARY KEY NOT NULL,
                account_id TEXT NOT NULL,
                kind TEXT NOT NULL
                    CHECK (kind IN ('calendar', 'task_list', 'address_book')),
                href TEXT NOT NULL,
                display_name TEXT NOT NULL,
                color TEXT,
                ctag TEXT,
                enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
                position INTEGER NOT NULL DEFAULT 0 CHECK (position >= 0),
                UNIQUE (account_id, href)
            ) STRICT;

            INSERT INTO dav_collections_v22 (
                id, account_id, kind, href, display_name, color, ctag, enabled, position
            )
            SELECT id, account_id, kind, href, display_name, color, ctag, enabled, position
            FROM dav_collections;

            DROP TABLE dav_collections;
            ALTER TABLE dav_collections_v22 RENAME TO dav_collections;
            CREATE INDEX dav_collections_account ON dav_collections (account_id);

            PRAGMA user_version = 22;
            ",
        )
        .map_err(storage_error)?;
    let violations: i64 = transaction
        .query_row("SELECT count(*) FROM pragma_foreign_key_check", [], |row| {
            row.get(0)
        })
        .map_err(storage_error)?;
    if violations > 0 {
        return Err(ApplicationError::Storage(
            "collections lost their references during the upgrade".into(),
        ));
    }
    transaction.commit().map_err(storage_error)
}

/// The relevance score of a search with words. It follows how people judge
/// a match:
///
/// - The whole sender or subject (100, or 60 as whole words) beats a newer
///   mail that matches less well.
/// - A match in the sender or subject (40 each) beats one in the recipients
///   (20), attachment names (10) or text only.
/// - Recency adds up to 30 and halves after three months, so that among
///   similar matches the newer mail comes first.
///
/// Each field check is one full-text subquery, evaluated once per search.
const SEARCH_SCORE_SQL: &str = "
    CASE
        WHEN messages.subject = :query COLLATE NOCASE
            OR messages.from_address = :query COLLATE NOCASE
            OR messages.from_display_name = :query COLLATE NOCASE
            THEN 100
        WHEN messages.id IN (
            SELECT message_id FROM message_search
            WHERE message_search MATCH :whole_words
        ) THEN 60
        ELSE 0
    END
    + CASE WHEN messages.id IN (
        SELECT message_id FROM message_search WHERE message_search MATCH :in_sender
    ) THEN 40 ELSE 0 END
    + CASE WHEN messages.id IN (
        SELECT message_id FROM message_search WHERE message_search MATCH :in_subject
    ) THEN 40 ELSE 0 END
    + CASE WHEN messages.id IN (
        SELECT message_id FROM message_search WHERE message_search MATCH :in_recipients
    ) THEN 20 ELSE 0 END
    + CASE WHEN :content AND messages.id IN (
        SELECT message_id FROM message_search WHERE message_search MATCH :in_attachments
    ) THEN 10 ELSE 0 END
    + 30.0 / (1.0 + MAX(0, :now - messages.received_at_ms) / 7776000000.0)
";

/// The statement of one search: its words, its filters, and its order.
struct SearchPlan {
    sql: String,
    parameters: Vec<(String, rusqlite::types::Value)>,
}

impl SearchPlan {
    /// Builds the statement, or `None` when nothing is searched for.
    fn new(
        query: &SearchQuery,
        include_content: bool,
        order: SearchOrder,
        limit: i64,
    ) -> Result<Option<Self>, ApplicationError> {
        if query.text.chars().count() > 256 {
            return Err(ApplicationError::Storage(
                "search query exceeds 256 characters".into(),
            ));
        }
        let mut plan = Self {
            sql: String::new(),
            parameters: Vec::new(),
        };
        let words = search_words(&query.text);
        let mut matches = Vec::new();
        if !words.is_empty() {
            let columns = if include_content {
                "{subject sender email recipients attachment_names preview body}"
            } else {
                "{subject sender email recipients}"
            };
            matches.push(format!("{columns} : ({})", search_terms(&words)));
        }
        let mut conditions = plan.filter_conditions(query, &mut matches);
        if !matches.is_empty() {
            plan.bind("all", matches.join(" AND "));
            conditions.insert(
                0,
                "messages.id IN (
                    SELECT message_id FROM message_search WHERE message_search MATCH :all
                )"
                .to_owned(),
            );
        }
        if conditions.is_empty() {
            return Ok(None);
        }
        if !query.mailbox_ids.is_empty() {
            let names = query
                .mailbox_ids
                .iter()
                .enumerate()
                .map(|(index, mailbox_id)| {
                    let name = format!("mailbox_{index}");
                    plan.bind(&name, mailbox_id.clone());
                    format!(":{name}")
                })
                .collect::<Vec<_>>();
            conditions.push(format!("messages.mailbox_id IN ({})", names.join(", ")));
        }
        let ranking = if words.is_empty() || order == SearchOrder::Newest {
            "messages.received_at_ms DESC".to_owned()
        } else {
            plan.bind_score(query, &words, include_content);
            format!("{SEARCH_SCORE_SQL} DESC, messages.received_at_ms DESC")
        };
        plan.bind("limit", limit);
        plan.sql = format!(
            "
            SELECT
                messages.id,
                messages.account_id,
                messages.mailbox_id,
                messages.from_address,
                messages.from_display_name,
                messages.subject,
                messages.preview,
                messages.received_at_ms,
                messages.flags,
                messages.has_attachments,
                messages.size_bytes
            FROM messages
            WHERE {}
            ORDER BY {ranking}
            LIMIT :limit
            ",
            conditions.join(" AND ")
        );
        Ok(Some(plan))
    }

    /// Conditions of the filters; full-text ones go into `matches`.
    fn filter_conditions(&mut self, query: &SearchQuery, matches: &mut Vec<String>) -> Vec<String> {
        let mut conditions = Vec::new();
        for (index, sender) in query.from.iter().enumerate() {
            let name = format!("from_{index}");
            if let Some(domain) = sender.strip_prefix('@') {
                let escaped = domain
                    .replace('\\', "\\\\")
                    .replace('%', "\\%")
                    .replace('_', "\\_");
                self.bind(&name, format!("%@{escaped}"));
                conditions.push(format!("messages.from_address LIKE :{name} ESCAPE '\\'"));
            } else if sender.contains('@') {
                self.bind(&name, sender.clone());
                conditions.push(format!("messages.from_address = :{name} COLLATE NOCASE"));
            } else if let Some(terms) = column_match("{sender email}", sender, false) {
                matches.push(terms);
            }
        }
        for recipient in &query.to {
            let exact = recipient.contains('@');
            matches.extend(column_match("{recipients}", recipient, exact));
        }
        for words in &query.subject {
            matches.extend(column_match("{subject}", words, false));
        }
        for words in &query.body {
            matches.extend(column_match("{preview body}", words, false));
        }
        if query.has_attachments {
            conditions.push("messages.has_attachments != 0".to_owned());
        }
        if let Some(since) = query.since_ms {
            self.bind("since", since);
            conditions.push("messages.received_at_ms >= :since".to_owned());
        }
        if let Some(until) = query.until_ms {
            self.bind("until", until);
            conditions.push("messages.received_at_ms < :until".to_owned());
        }
        conditions
    }

    fn bind_score(&mut self, query: &SearchQuery, words: &[String], include_content: bool) {
        let terms = search_terms(words);
        let now_ms = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .ok()
            .and_then(|elapsed| i64::try_from(elapsed.as_millis()).ok())
            .unwrap_or(i64::MAX);
        self.bind("query", query.text.trim().to_owned());
        self.bind(
            "whole_words",
            format!("{{subject sender email}} : \"{}\"", words.join(" ")),
        );
        self.bind("in_sender", format!("{{sender email}} : ({terms})"));
        self.bind("in_subject", format!("{{subject}} : ({terms})"));
        self.bind("in_recipients", format!("{{recipients}} : ({terms})"));
        self.bind(
            "in_attachments",
            format!("{{attachment_names}} : ({terms})"),
        );
        self.bind("content", include_content);
        self.bind("now", now_ms);
    }

    fn bind(&mut self, name: &str, value: impl Into<rusqlite::types::Value>) {
        self.parameters.push((format!(":{name}"), value.into()));
    }
}

/// All `words`, each also as the start of a longer word.
fn search_terms(words: &[String]) -> String {
    words
        .iter()
        .map(|word| format!("\"{word}\"*"))
        .collect::<Vec<_>>()
        .join(" AND ")
}

/// A full-text match of `value` in `columns`: as one phrase when `exact`,
/// such as an address, otherwise word by word.
fn column_match(columns: &str, value: &str, exact: bool) -> Option<String> {
    let words = search_words(value);
    if words.is_empty() {
        return None;
    }
    Some(if exact {
        format!("{columns} : \"{}\"", words.join(" "))
    } else {
        format!("{columns} : ({})", search_terms(&words))
    })
}

struct RawMailbox {
    id: String,
    account_id: String,
    display_name: String,
    remote_name: Option<String>,
    role: String,
    unread_count: u32,
    total_count: u32,
}

struct RawMailAccount {
    id: String,
    provider: String,
    display_name: String,
    email: String,
    imap_host: String,
    imap_port: u16,
    imap_security: String,
    imap_username: String,
    smtp_host: String,
    smtp_port: u16,
    smtp_security: String,
    smtp_username: String,
    last_sync_at_ms: Option<i64>,
    sender_name: Option<String>,
}

impl RawMailAccount {
    fn into_domain(self) -> Result<MailAccount, ApplicationError> {
        Ok(MailAccount {
            id: AccountId::parse(self.id).map_err(invalid_data)?,
            provider: mail_provider_from_str(&self.provider)?,
            email: MailAddress::new(self.email, self.sender_name).map_err(invalid_data)?,
            display_name: self.display_name,
            imap_host: self.imap_host,
            imap_port: self.imap_port,
            imap_security: transport_security_from_str(&self.imap_security)?,
            imap_username: self.imap_username,
            smtp_host: self.smtp_host,
            smtp_port: self.smtp_port,
            smtp_security: transport_security_from_str(&self.smtp_security)?,
            smtp_username: self.smtp_username,
            aliases: Vec::new(),
            last_sync_at_ms: self.last_sync_at_ms,
        })
    }
}

impl RawMailbox {
    fn into_domain(self) -> Result<Mailbox, ApplicationError> {
        Ok(Mailbox {
            id: MailboxId::parse(self.id).map_err(invalid_data)?,
            account_id: AccountId::parse(self.account_id).map_err(invalid_data)?,
            display_name: self.display_name,
            remote_name: self.remote_name,
            role: mailbox_role_from_str(&self.role)?,
            unread_count: self.unread_count,
            total_count: self.total_count,
        })
    }
}

struct RawMessageSummary {
    id: String,
    account_id: String,
    mailbox_id: String,
    from_address: String,
    from_display_name: Option<String>,
    subject: String,
    preview: String,
    received_at_ms: i64,
    flags: u32,
    has_attachments: bool,
    size_bytes: Option<i64>,
}

impl RawMessageSummary {
    fn into_domain(self) -> Result<MessageSummary, ApplicationError> {
        Ok(MessageSummary {
            id: MessageId::parse(self.id).map_err(invalid_data)?,
            account_id: AccountId::parse(self.account_id).map_err(invalid_data)?,
            mailbox_id: MailboxId::parse(self.mailbox_id).map_err(invalid_data)?,
            from: MailAddress::new(self.from_address, self.from_display_name)
                .map_err(invalid_data)?,
            subject: self.subject,
            preview: self.preview,
            received_at_ms: self.received_at_ms,
            flags: decode_flags(self.flags),
            has_attachments: self.has_attachments,
            size_bytes: self.size_bytes.and_then(|size| u64::try_from(size).ok()),
        })
    }
}

struct RawMessageBody {
    message_id: String,
    plain_text: Option<String>,
    sanitized_html: Option<String>,
}

impl RawMessageBody {
    fn into_domain(self) -> Result<MessageBody, ApplicationError> {
        Ok(MessageBody {
            message_id: MessageId::parse(self.message_id).map_err(invalid_data)?,
            plain_text: self.plain_text,
            sanitized_html: self.sanitized_html,
        })
    }
}

const fn mailbox_role_to_str(role: MailboxRole) -> &'static str {
    match role {
        MailboxRole::Inbox => "inbox",
        MailboxRole::Drafts => "drafts",
        MailboxRole::Sent => "sent",
        MailboxRole::Archive => "archive",
        MailboxRole::Trash => "trash",
        MailboxRole::Junk => "junk",
        MailboxRole::Aggregate => "aggregate",
        MailboxRole::Custom => "custom",
    }
}

fn mailbox_role_from_str(value: &str) -> Result<MailboxRole, ApplicationError> {
    match value {
        "inbox" => Ok(MailboxRole::Inbox),
        "drafts" => Ok(MailboxRole::Drafts),
        "sent" => Ok(MailboxRole::Sent),
        "archive" => Ok(MailboxRole::Archive),
        "trash" => Ok(MailboxRole::Trash),
        "junk" => Ok(MailboxRole::Junk),
        "aggregate" => Ok(MailboxRole::Aggregate),
        "custom" => Ok(MailboxRole::Custom),
        other => Err(ApplicationError::Storage(format!(
            "unknown mailbox role: {other}"
        ))),
    }
}

const fn transport_security_to_str(value: TransportSecurity) -> &'static str {
    match value {
        TransportSecurity::Tls => "tls",
        TransportSecurity::StartTls => "starttls",
    }
}

const fn mail_provider_to_str(value: MailProvider) -> &'static str {
    match value {
        MailProvider::ImapSmtp => "imap",
        MailProvider::MicrosoftGraph => "microsoft_graph",
    }
}

fn mail_provider_from_str(value: &str) -> Result<MailProvider, ApplicationError> {
    match value {
        "imap" => Ok(MailProvider::ImapSmtp),
        "microsoft_graph" => Ok(MailProvider::MicrosoftGraph),
        other => Err(ApplicationError::Storage(format!(
            "unknown mail provider: {other}"
        ))),
    }
}

/// Splits one remote identity into the three nullable identity columns.
fn identity_columns(identity: &RemoteMessageIdentity) -> (Option<u32>, Option<u32>, Option<&str>) {
    match identity {
        RemoteMessageIdentity::ImapUid { uid_validity, uid } => {
            (Some(*uid_validity), Some(*uid), None)
        }
        RemoteMessageIdentity::ProviderId(id) => (None, None, Some(id.as_str())),
    }
}

fn identity_from_columns(
    uid_validity: Option<u32>,
    remote_uid: Option<u32>,
    provider_id: Option<String>,
) -> Result<RemoteMessageIdentity, ApplicationError> {
    match (uid_validity, remote_uid, provider_id) {
        (Some(uid_validity), Some(uid), None) => {
            Ok(RemoteMessageIdentity::ImapUid { uid_validity, uid })
        }
        (None, None, Some(id)) => Ok(RemoteMessageIdentity::ProviderId(id)),
        _ => Err(ApplicationError::Storage(
            "remote message row has an inconsistent identity".into(),
        )),
    }
}

struct RawRemoteMetadata {
    message_id: String,
    account_id: String,
    remote_mailbox: String,
    uid_validity: Option<u32>,
    remote_uid: Option<u32>,
    provider_id: Option<String>,
    catalog_complete: bool,
    body_requested: bool,
    body_complete: bool,
}

impl RawRemoteMetadata {
    fn into_domain(self) -> Result<RemoteMessageMetadata, ApplicationError> {
        Ok(RemoteMessageMetadata {
            message_id: MessageId::parse(self.message_id).map_err(invalid_data)?,
            account_id: AccountId::parse(self.account_id).map_err(invalid_data)?,
            remote_mailbox: self.remote_mailbox,
            identity: identity_from_columns(self.uid_validity, self.remote_uid, self.provider_id)?,
            catalog_complete: self.catalog_complete,
            body_requested: self.body_requested,
            body_complete: self.body_complete,
        })
    }
}

fn remote_metadata_row(row: &rusqlite::Row<'_>) -> rusqlite::Result<RawRemoteMetadata> {
    Ok(RawRemoteMetadata {
        message_id: row.get(0)?,
        account_id: row.get(1)?,
        remote_mailbox: row.get(2)?,
        uid_validity: row.get(3)?,
        remote_uid: row.get(4)?,
        provider_id: row.get(5)?,
        catalog_complete: row.get(6)?,
        body_requested: row.get(7)?,
        body_complete: row.get(8)?,
    })
}

/// Loads the remote mailbox and identity of one cached message, if any.
fn query_remote_identity(
    connection: &Connection,
    message_id: &MessageId,
) -> Result<Option<(String, RemoteMessageIdentity)>, ApplicationError> {
    let row = connection
        .query_row(
            "SELECT remote_mailbox, uid_validity, remote_uid, remote_id
             FROM remote_messages WHERE message_id = ?1",
            [message_id.as_str()],
            |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    row.get::<_, Option<u32>>(1)?,
                    row.get::<_, Option<u32>>(2)?,
                    row.get::<_, Option<String>>(3)?,
                ))
            },
        )
        .optional()
        .map_err(storage_error)?;
    row.map(|(remote_mailbox, uid_validity, remote_uid, provider_id)| {
        Ok((
            remote_mailbox,
            identity_from_columns(uid_validity, remote_uid, provider_id)?,
        ))
    })
    .transpose()
}

/// Lists every cached remote identity inside one remote mailbox.
fn mailbox_remote_identities(
    connection: &Connection,
    account_id: &AccountId,
    remote_mailbox: &str,
) -> Result<Vec<(String, RemoteMessageIdentity)>, ApplicationError> {
    let mut statement = connection
        .prepare(
            "SELECT message_id, uid_validity, remote_uid, remote_id
             FROM remote_messages
             WHERE account_id = ?1 AND remote_mailbox = ?2",
        )
        .map_err(storage_error)?;
    let rows = statement
        .query_map(params![account_id.as_str(), remote_mailbox], |row| {
            Ok((
                row.get::<_, String>(0)?,
                row.get::<_, Option<u32>>(1)?,
                row.get::<_, Option<u32>>(2)?,
                row.get::<_, Option<String>>(3)?,
            ))
        })
        .map_err(storage_error)?;
    rows.map(|row| {
        let (message_id, uid_validity, remote_uid, provider_id) = row.map_err(storage_error)?;
        Ok((
            message_id,
            identity_from_columns(uid_validity, remote_uid, provider_id)?,
        ))
    })
    .collect()
}

fn transport_security_from_str(value: &str) -> Result<TransportSecurity, ApplicationError> {
    match value {
        "tls" => Ok(TransportSecurity::Tls),
        "starttls" => Ok(TransportSecurity::StartTls),
        other => Err(ApplicationError::Storage(format!(
            "unknown transport security mode: {other}"
        ))),
    }
}

const fn flag_bit(flag: MessageFlag) -> u32 {
    match flag {
        MessageFlag::Seen => 1 << 0,
        MessageFlag::Answered => 1 << 1,
        MessageFlag::Flagged => 1 << 2,
        MessageFlag::Draft => 1 << 3,
        MessageFlag::Deleted => 1 << 4,
        MessageFlag::Forwarded => 1 << 5,
    }
}

fn encode_flags(flags: &[MessageFlag]) -> u32 {
    flags
        .iter()
        .fold(0, |encoded, flag| encoded | flag_bit(*flag))
}

fn decode_flags(encoded: u32) -> Vec<MessageFlag> {
    [
        MessageFlag::Seen,
        MessageFlag::Answered,
        MessageFlag::Flagged,
        MessageFlag::Draft,
        MessageFlag::Deleted,
        MessageFlag::Forwarded,
    ]
    .into_iter()
    .filter(|flag| encoded & flag_bit(*flag) != 0)
    .collect()
}

fn storage_error(error: impl std::fmt::Display) -> ApplicationError {
    ApplicationError::Storage(error.to_string())
}

fn invalid_data(error: impl std::fmt::Display) -> ApplicationError {
    ApplicationError::Storage(format!("invalid data in local database: {error}"))
}

#[cfg(test)]
mod tests {
    use std::{
        fs::{self, File},
        io::Read as _,
        path::{Path, PathBuf},
        sync::{
            atomic::{AtomicU64, Ordering},
            mpsc,
        },
        thread,
        time::{Duration, Instant, SystemTime, UNIX_EPOCH},
    };

    use maicenta_application::{
        ApplicationError, DavStore, HeaderOnlyFolder, LocalDraftMetadata, LocalDraftStore,
        MailAccountStore, MailStore, MailSyncStore, PaneWidths, PendingDraftAction,
        PendingMailboxPurge, PendingMessageDeletion, RemoteMailboxSyncState, RemoteMessageIdentity,
        RemoteMessageMetadata, RemoteUids, SearchOrder, SearchQuery, SecretStore, SentRecipients,
        WorkspaceStore,
    };
    use maicenta_domain::{
        AccountId, AttachmentId, CalendarEvent, CollectionId, CollectionKind, Contact,
        ContactEmail, ContactLabel, ContactPhone, DavAccount, DavCollection, MailAccount,
        MailAddress, MailProvider, Mailbox, MailboxId, MailboxRole, MessageAttachment, MessageBody,
        MessageFlag, MessageId, MessageRecipients, MessageSummary, PostalAddress, Recurrence,
        RecurrenceFrequency, RemoteDeletion, SyncMetadata, TaskItem, TaskPriority, TaskStatus,
        TransportSecurity, WorkspaceItemId, WorkspaceSpace,
    };

    use rusqlite::Connection;

    use super::{
        CURRENT_SCHEMA_VERSION, MAX_PREFERENCE_CHARS, SQLITE_HEADER, SqliteMailStore,
        apply_migration_v1, apply_migration_v2, apply_migration_v3, apply_migration_v4,
        apply_migration_v5, apply_migration_v6, apply_migration_v7, apply_migration_v8,
        apply_migration_v9, apply_migration_v10, apply_migration_v11, apply_migration_v12,
        apply_migration_v13, apply_migration_v14, apply_migration_v15, apply_migration_v16,
        open_keyed_connection, path_with_suffix, pre_migration_backup_path,
        prune_pre_migration_backups, valid_attachment_section,
    };

    static NEXT_DATABASE_ID: AtomicU64 = AtomicU64::new(0);

    pub(super) struct TemporaryDatabase {
        pub(super) path: PathBuf,
    }

    impl TemporaryDatabase {
        pub(super) fn new() -> Self {
            let unique = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .expect("system clock")
                .as_nanos();
            let serial = NEXT_DATABASE_ID.fetch_add(1, Ordering::Relaxed);
            Self {
                path: std::env::temp_dir().join(format!(
                    "maicenta-storage-{}-{unique}-{serial}.sqlite",
                    std::process::id()
                )),
            }
        }
    }

    impl Drop for TemporaryDatabase {
        fn drop(&mut self) {
            for suffix in ["", "-shm", "-wal"] {
                let mut path = self.path.as_os_str().to_owned();
                path.push(suffix);
                let _ = fs::remove_file(PathBuf::from(path));
            }
            // Pre-migration snapshots (`<db>.schema-N.bak[.tmp]`).
            let (Some(directory), Some(name)) = (
                self.path.parent(),
                self.path.file_name().and_then(|name| name.to_str()),
            ) else {
                return;
            };
            let prefix = format!("{name}.schema-");
            for entry in fs::read_dir(directory).into_iter().flatten().flatten() {
                if entry.file_name().to_string_lossy().starts_with(&prefix) {
                    let path = entry.path();
                    if path.is_dir() {
                        let _ = fs::remove_dir_all(path);
                    } else {
                        let _ = fs::remove_file(path);
                    }
                }
            }
        }
    }

    fn mailbox() -> Mailbox {
        Mailbox {
            id: MailboxId::parse("inbox").expect("valid id"),
            account_id: AccountId::parse("personal").expect("valid id"),
            display_name: "Posteingang".into(),
            remote_name: Some("Posteingang".into()),
            role: MailboxRole::Inbox,
            unread_count: 1,
            total_count: 1,
        }
    }

    fn summary() -> MessageSummary {
        MessageSummary {
            id: MessageId::parse("message-1").expect("valid id"),
            account_id: AccountId::parse("personal").expect("valid id"),
            mailbox_id: MailboxId::parse("inbox").expect("valid id"),
            from: MailAddress::new("anna@example.org", Some("Anna".into())).expect("valid address"),
            subject: "Projektplanung".into(),
            preview: "Die aktuellen Punkte".into(),
            received_at_ms: 1_785_312_000_000,
            flags: vec![MessageFlag::Flagged],
            has_attachments: true,
            size_bytes: None,
        }
    }

    fn remote_metadata(message_id: MessageId) -> RemoteMessageMetadata {
        RemoteMessageMetadata {
            message_id,
            account_id: AccountId::parse("personal").expect("valid id"),
            remote_mailbox: "Posteingang".into(),
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: 42,
                uid: 7,
            },
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
        }
    }

    fn attachment(message_id: MessageId) -> MessageAttachment {
        MessageAttachment {
            id: AttachmentId::parse("attachment.test.1").expect("attachment id"),
            message_id,
            file_name: "Projektübersicht.pdf".into(),
            content_type: "application/pdf".into(),
            size_bytes: 245_000,
            object_key: Some("attachments/attachment.test.1.bin".into()),
            remote_section: None,
            transfer_encoding: None,
        }
    }

    fn recipients(message_id: MessageId) -> MessageRecipients {
        MessageRecipients {
            message_id,
            to: "Tim Test <tim@example.org>".into(),
            cc: "Projektgruppe <projekt@example.org>".into(),
            bcc: String::new(),
        }
    }

    fn assert_remote_reconciliation(
        store: &mut SqliteMailStore,
        message: &MessageSummary,
        metadata: &RemoteMessageMetadata,
        remote_attachment: MessageAttachment,
    ) {
        assert_eq!(
            store
                .remote_messages_for_account(&message.account_id)
                .expect("account remote identities"),
            vec![metadata.clone()]
        );
        store
            .update_remote_message_flags(&message.id, &[MessageFlag::Seen, MessageFlag::Answered])
            .expect("apply server flags");
        let updated = store
            .list_messages(&message.mailbox_id, 20)
            .expect("updated message");
        assert!(updated[0].flags.contains(&MessageFlag::Seen));
        assert!(updated[0].flags.contains(&MessageFlag::Answered));
        assert!(
            store
                .reconcile_remote_mailbox(
                    &metadata.account_id,
                    &metadata.remote_mailbox,
                    std::slice::from_ref(&metadata.identity),
                )
                .expect("matching mailbox snapshot")
                .is_empty(),
            "reconciling a matching snapshot removes nothing"
        );
        assert_eq!(
            store
                .reconcile_remote_mailbox(
                    &metadata.account_id,
                    &metadata.remote_mailbox,
                    &[RemoteMessageIdentity::ImapUid {
                        uid_validity: 43,
                        uid: 7,
                    }],
                )
                .expect("changed UIDVALIDITY"),
            vec![remote_attachment]
        );
        assert_eq!(
            store.remote_message_metadata(&message.id),
            Err(ApplicationError::NotFound)
        );
    }

    fn archive_mailbox() -> Mailbox {
        Mailbox {
            id: MailboxId::parse("archive").expect("valid id"),
            account_id: AccountId::parse("personal").expect("valid id"),
            display_name: "Archiv".into(),
            remote_name: None,
            role: MailboxRole::Archive,
            unread_count: 0,
            total_count: 0,
        }
    }

    fn mail_account() -> MailAccount {
        MailAccount {
            id: AccountId::parse("work-account").expect("account id"),
            provider: MailProvider::ImapSmtp,
            display_name: "Arbeit".into(),
            email: MailAddress::new("user@example.org", Some("Arbeit".into()))
                .expect("account address"),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: TransportSecurity::Tls,
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: TransportSecurity::StartTls,
            smtp_username: "user@example.org".into(),
            aliases: Vec::new(),
            last_sync_at_ms: None,
        }
    }

    #[test]
    fn stores_the_sender_name_apart_from_the_account_label() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mut account = mail_account();
        account.email = MailAddress::new("user@example.org", Some("Timm Beckmann".into()))
            .expect("named address");
        store.save_mail_account(&account).expect("save account");
        let stored = &store.list_mail_accounts().expect("accounts")[0];
        assert_eq!(stored.display_name, "Arbeit");
        assert_eq!(stored.email.display_name(), Some("Timm Beckmann"));

        // Without a sender name the label is not used in its place.
        account.email = MailAddress::new("user@example.org", None).expect("bare address");
        store.save_mail_account(&account).expect("save account");
        let stored = &store.list_mail_accounts().expect("accounts")[0];
        assert_eq!(stored.email.display_name(), None);
        assert_eq!(
            stored.sender_identity("user@example.org"),
            MailAddress::new("user@example.org", None).ok()
        );
    }

    #[test]
    fn persists_replaces_and_cascades_sender_aliases() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mut account = mail_account();
        account.aliases = vec![
            MailAddress::new("kontakt@example.org", Some("Support".into())).expect("alias"),
            MailAddress::new("info@example.org", None).expect("alias"),
            // Duplicates of the primary address and of another alias are
            // dropped instead of failing the whole save.
            MailAddress::new("USER@example.org", None).expect("primary duplicate"),
            MailAddress::new("Info@example.org", None).expect("alias duplicate"),
        ];
        store.save_mail_account(&account).expect("save account");

        let stored = store.list_mail_accounts().expect("accounts");
        assert_eq!(
            stored[0].aliases,
            vec![
                MailAddress::new("kontakt@example.org", Some("Support".into())).expect("alias"),
                MailAddress::new("info@example.org", None).expect("alias"),
            ]
        );

        account.aliases = vec![MailAddress::new("billing@example.org", None).expect("replacement")];
        store.save_mail_account(&account).expect("update account");
        assert_eq!(
            store.list_mail_accounts().expect("accounts")[0].aliases,
            account.aliases
        );

        store
            .delete_mail_account(&account.id)
            .expect("delete account");
        let remaining: i64 = store
            .connection()
            .expect("connection")
            .query_row("SELECT COUNT(*) FROM mail_account_aliases", [], |row| {
                row.get(0)
            })
            .expect("alias count");
        assert_eq!(remaining, 0, "aliases are removed with their account");
    }

    #[test]
    #[allow(clippy::too_many_lines)]
    fn queues_and_completes_the_full_remote_draft_lifecycle() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("account");
        let drafts = Mailbox {
            id: MailboxId::parse("work.drafts").expect("draft mailbox id"),
            account_id: account.id.clone(),
            display_name: "Drafts".into(),
            remote_name: None,
            role: MailboxRole::Drafts,
            unread_count: 0,
            total_count: 0,
        };
        let sent = Mailbox {
            id: MailboxId::parse("work.sent").expect("sent mailbox id"),
            account_id: account.id.clone(),
            display_name: "Sent".into(),
            remote_name: None,
            role: MailboxRole::Sent,
            unread_count: 0,
            total_count: 0,
        };
        store
            .save_mailboxes(&[drafts.clone(), sent.clone()])
            .expect("mailboxes");
        let mut message = summary();
        message.id = MessageId::parse("local.work.draft").expect("message id");
        message.account_id = account.id.clone();
        message.mailbox_id = drafts.id;
        message.flags = vec![MessageFlag::Seen, MessageFlag::Draft];
        message.has_attachments = false;
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Entwurfstext".into()),
            sanitized_html: Some("<p>Entwurfstext</p>".into()),
        };
        let recipients = MessageRecipients {
            message_id: message.id.clone(),
            to: "anna@example.org".into(),
            cc: String::new(),
            bcc: String::new(),
        };
        let draft = LocalDraftMetadata {
            message_id: message.id.clone(),
            to: recipients.to.clone(),
            cc: String::new(),
            bcc: String::new(),
            editor_delta_json: "[]".into(),
        };
        store
            .save_local_message(&message, &body, &recipients, &[], Some(&draft))
            .expect("local draft");
        let queued = store
            .pending_draft_operations(&account.id)
            .expect("draft queue");
        assert_eq!(queued.len(), 1);
        assert_eq!(queued[0].action, PendingDraftAction::Upsert);
        assert_eq!(queued[0].target_mailbox, "Drafts");
        assert!(queued[0].previous_remote.is_none());
        assert_eq!(store.pending_mail_mutation_count(), Ok(1));

        let remote = RemoteMessageMetadata {
            message_id: message.id.clone(),
            account_id: account.id.clone(),
            remote_mailbox: "Drafts".into(),
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: 91,
                uid: 14,
            },
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
        };
        store
            .complete_draft_operation(&message.id, Some(&remote))
            .expect("complete upload");
        assert_eq!(store.pending_mail_mutation_count(), Ok(0));
        assert_eq!(
            store
                .remote_message_metadata(&message.id)
                .expect("uploaded identity"),
            remote
        );

        message.subject = "Bearbeiteter Entwurf".into();
        store
            .save_local_message(&message, &body, &recipients, &[], Some(&draft))
            .expect("edited draft");
        let replacement = store
            .pending_draft_operations(&account.id)
            .expect("replacement queue");
        assert_eq!(replacement[0].action, PendingDraftAction::Upsert);
        assert_eq!(replacement[0].previous_remote.as_ref(), Some(&remote));

        message.mailbox_id = sent.id;
        message.flags.retain(|flag| *flag != MessageFlag::Draft);
        store
            .save_local_message(&message, &body, &recipients, &[], None)
            .expect("sent local draft");
        let deletion = store
            .pending_draft_operations(&account.id)
            .expect("deletion queue");
        assert_eq!(deletion.len(), 1);
        assert_eq!(deletion[0].action, PendingDraftAction::Delete);
        assert_eq!(deletion[0].previous_remote.as_ref(), Some(&remote));
        store
            .complete_draft_operation(&message.id, None)
            .expect("complete deletion");
        assert_eq!(
            store.remote_message_metadata(&message.id),
            Err(ApplicationError::NotFound)
        );
        assert_eq!(store.pending_mail_mutation_count(), Ok(0));
    }

    #[test]
    fn retaining_an_editable_server_draft_does_not_queue_an_upload() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("account");
        let drafts = Mailbox {
            id: MailboxId::parse("work.remote-drafts").expect("draft mailbox id"),
            account_id: account.id.clone(),
            display_name: "Drafts".into(),
            remote_name: None,
            role: MailboxRole::Drafts,
            unread_count: 0,
            total_count: 0,
        };
        store
            .save_mailboxes(std::slice::from_ref(&drafts))
            .expect("draft mailbox");
        let mut message = summary();
        message.id = MessageId::parse("work.remote.draft").expect("message id");
        message.account_id = account.id.clone();
        message.mailbox_id = drafts.id;
        message.flags = vec![MessageFlag::Seen, MessageFlag::Draft];
        message.has_attachments = false;
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Serverentwurf".into()),
            sanitized_html: Some("<p>Serverentwurf</p>".into()),
        };
        let recipients = MessageRecipients {
            message_id: message.id.clone(),
            to: "anna@example.org".into(),
            cc: String::new(),
            bcc: String::new(),
        };
        let remote = RemoteMessageMetadata {
            message_id: message.id.clone(),
            account_id: account.id.clone(),
            remote_mailbox: "Drafts".into(),
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: 77,
                uid: 9,
            },
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
        };
        store
            .save_remote_message(&message, &body, &recipients, &remote, &[])
            .expect("remote draft");
        let editable = LocalDraftMetadata {
            message_id: message.id.clone(),
            to: recipients.to,
            cc: recipients.cc,
            bcc: recipients.bcc,
            editor_delta_json: String::new(),
        };
        store
            .save_synchronized_draft_metadata(&editable)
            .expect("editable remote draft");

        assert_eq!(
            store
                .local_draft_metadata(&message.id)
                .expect("draft metadata"),
            Some(editable)
        );
        assert!(
            store
                .pending_draft_operations(&account.id)
                .expect("draft queue")
                .is_empty(),
            "draft queue should be empty"
        );
    }

    #[test]
    fn accepts_imap_sections_and_provider_attachment_identifiers() {
        assert!(valid_attachment_section("TEXT"));
        assert!(valid_attachment_section("2.1"));
        assert!(valid_attachment_section("AAMkAGI2THVSAAA=_x-y/z+"));
        assert!(!valid_attachment_section(""));
        assert!(!valid_attachment_section("../secret"));
        assert!(!valid_attachment_section("has space"));
    }

    #[test]
    fn initializes_current_schema() {
        let store = SqliteMailStore::open_in_memory().expect("open database");
        assert_eq!(
            store.schema_version().expect("schema version"),
            CURRENT_SCHEMA_VERSION
        );
    }

    #[test]
    fn lists_older_unread_and_flagged_messages_beyond_the_newest() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        store.save_mailboxes(&[mailbox()]).expect("save mailbox");
        // message-5 is the newest; even indexes are unread, 1 is flagged.
        let messages = (0..6)
            .map(|index| {
                let mut message = summary();
                message.id = MessageId::parse(format!("message-{index}")).expect("message id");
                message.received_at_ms += i64::from(index);
                message.flags = match index {
                    1 => vec![MessageFlag::Seen, MessageFlag::Flagged],
                    _ if index % 2 == 0 => Vec::new(),
                    _ => vec![MessageFlag::Seen],
                };
                message
            })
            .collect::<Vec<_>>();
        store.save_summaries(&messages).expect("save summaries");
        let ids = |skip, limit| {
            store
                .list_marked_messages(&mailbox().id, skip, limit)
                .expect("marked messages")
                .into_iter()
                .map(|message| message.id.to_string())
                .collect::<Vec<_>>()
        };

        assert_eq!(ids(2, 10), ["message-2", "message-1", "message-0"]);
        assert_eq!(ids(2, 2), ["message-2", "message-1"]);
        assert_eq!(ids(0, 10)[0], "message-4");
        assert_eq!(ids(6, 10), Vec::<String>::new());
    }

    #[test]
    fn pages_message_summaries_without_loading_the_whole_mailbox() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        store.save_mailboxes(&[mailbox()]).expect("save mailbox");
        let messages = (0..5)
            .map(|index| {
                let mut message = summary();
                message.id = MessageId::parse(format!("message-{index}")).expect("message id");
                message.received_at_ms += i64::from(index);
                message
            })
            .collect::<Vec<_>>();
        store.save_summaries(&messages).expect("save summaries");

        let page = store
            .list_message_page(&mailbox().id, 1, 2)
            .expect("second page");

        assert_eq!(
            page.into_iter()
                .map(|message| message.id.to_string())
                .collect::<Vec<_>>(),
            ["message-3", "message-2"]
        );
    }

    #[test]
    fn creates_and_reopens_an_encrypted_profile_database() {
        let database = TemporaryDatabase::new();
        let key = [0x31; 32];
        let wrong_key = [0x32; 32];
        let store = SqliteMailStore::open_encrypted(&database.path, &key)
            .expect("create encrypted database");
        assert_eq!(
            store.schema_version().expect("schema version"),
            CURRENT_SCHEMA_VERSION
        );
        store.integrity_check().expect("encrypted integrity");
        drop(store);

        let bytes = fs::read(&database.path).expect("database bytes");
        assert_ne!(&bytes[..16], SQLITE_HEADER);
        assert!(SqliteMailStore::open_encrypted(&database.path, &wrong_key).is_err());
        SqliteMailStore::open_encrypted(&database.path, &key).expect("reopen with profile key");
    }

    /// Builds an encrypted profile at schema 16 (the 0.1.0-beta.1 release)
    /// whose task row is still in the WAL when the connection closes.
    fn encrypted_schema_16_profile(path: &Path, key: &[u8; 32]) {
        let mut connection = open_keyed_connection(path, key).expect("keyed database");
        connection
            .execute_batch("PRAGMA journal_mode = WAL;")
            .expect("wal");
        for migration in [
            apply_migration_v1,
            apply_migration_v2,
            apply_migration_v3,
            apply_migration_v4,
            apply_migration_v5,
            apply_migration_v6,
            apply_migration_v7,
            apply_migration_v8,
            apply_migration_v9,
            apply_migration_v10,
            apply_migration_v11,
            apply_migration_v12,
            apply_migration_v13,
            apply_migration_v14,
            apply_migration_v15,
            apply_migration_v16,
        ] {
            migration(&mut connection).expect("historic migration");
        }
        connection
            .execute_batch("PRAGMA wal_autocheckpoint = 0;")
            .expect("keep the wal");
        connection
            .execute(
                "INSERT INTO tasks (id, title, due_at_ms, completed) \
                 VALUES ('beta1.task', 'Aufgabe aus beta.1', NULL, 0)",
                [],
            )
            .expect("beta.1 task");
    }

    fn pre_migration_backups(path: &Path) -> Vec<String> {
        let name = path
            .file_name()
            .and_then(|name| name.to_str())
            .expect("name");
        let mut found = fs::read_dir(path.parent().expect("parent"))
            .expect("read dir")
            .filter_map(Result::ok)
            .map(|entry| entry.file_name().to_string_lossy().into_owned())
            .filter_map(|file| file.strip_prefix(&format!("{name}.")).map(str::to_owned))
            .filter(|suffix| suffix.starts_with("schema-"))
            .collect::<Vec<_>>();
        found.sort();
        found
    }

    #[test]
    fn backs_up_an_encrypted_profile_before_migrating_it() {
        let database = TemporaryDatabase::new();
        let key = [0x52; 32];
        encrypted_schema_16_profile(&database.path, &key);

        let store = SqliteMailStore::open_encrypted(&database.path, &key).expect("upgrade");
        assert_eq!(store.schema_version(), Ok(CURRENT_SCHEMA_VERSION));
        drop(store);
        assert_eq!(pre_migration_backups(&database.path), ["schema-16.bak"]);

        let backup = pre_migration_backup_path(&database.path, 16);
        let mut header = [0_u8; SQLITE_HEADER.len()];
        File::open(&backup)
            .and_then(|mut file| file.read_exact(&mut header))
            .expect("backup header");
        assert_ne!(header, *SQLITE_HEADER, "the backup must not be plaintext");
        assert!(
            Connection::open(&backup)
                .and_then(|plain| plain.query_row(
                    "SELECT COUNT(*) FROM sqlite_master",
                    [],
                    |row| { row.get::<_, i64>(0) }
                ))
                .is_err(),
            "the backup must not open without the key"
        );

        let snapshot = open_keyed_connection(&backup, &key).expect("backup opens with the key");
        let version: u32 = snapshot
            .query_row("PRAGMA user_version", [], |row| row.get(0))
            .expect("backup version");
        assert_eq!(version, 16);
        let title: String = snapshot
            .query_row(
                "SELECT title FROM tasks WHERE id = 'beta1.task'",
                [],
                |row| row.get(0),
            )
            .expect("the WAL row is in the backup");
        assert_eq!(title, "Aufgabe aus beta.1");
    }

    #[test]
    fn categories_of_older_server_tasks_stay_unknown() {
        let database = TemporaryDatabase::new();
        let store = SqliteMailStore::open(&database.path).expect("create");
        store
            .connection()
            .expect("connection")
            .execute_batch(
                "ALTER TABLE tasks DROP COLUMN categories;
                 INSERT INTO tasks (id, title) VALUES ('local', 'Local');
                 INSERT INTO tasks (id, title, remote_href, etag)
                     VALUES ('remote', 'Remote', '/tasks/1', 'tag');
                 PRAGMA user_version = 29;",
            )
            .expect("profile of schema 29");
        drop(store);
        let store = SqliteMailStore::open(&database.path).expect("migrate");
        let task = |id: &str| {
            store
                .find_task(&WorkspaceItemId::parse(id).expect("id"))
                .expect("load")
                .expect("task")
        };
        assert_eq!(task("local").categories, Some(Vec::new()));
        let remote = task("remote");
        assert_eq!(remote.categories, None);
        assert_eq!(remote.sync.etag.as_deref(), Some("tag"));
    }

    #[test]
    fn fresh_and_current_profiles_are_not_backed_up() {
        let database = TemporaryDatabase::new();
        drop(SqliteMailStore::open(&database.path).expect("create"));
        drop(SqliteMailStore::open(&database.path).expect("reopen"));
        assert_eq!(pre_migration_backups(&database.path), Vec::<String>::new());
    }

    #[test]
    fn keeps_only_the_two_newest_pre_migration_backups() {
        let database = TemporaryDatabase::new();
        for schema in [3, 15, 16] {
            fs::write(pre_migration_backup_path(&database.path, schema), b"old")
                .expect("old backup");
        }
        let unrelated = path_with_suffix(&database.path, ".schema-notes.txt");
        fs::write(&unrelated, b"keep").expect("unrelated file");

        prune_pre_migration_backups(&database.path).expect("prune");

        assert_eq!(
            pre_migration_backups(&database.path),
            ["schema-15.bak", "schema-16.bak", "schema-notes.txt"]
        );
    }

    #[test]
    fn does_not_migrate_when_the_backup_cannot_be_written() {
        let database = TemporaryDatabase::new();
        let key = [0x63; 32];
        encrypted_schema_16_profile(&database.path, &key);
        // A directory where the snapshot belongs makes the final rename fail.
        fs::create_dir(pre_migration_backup_path(&database.path, 16)).expect("blocker");

        let error = SqliteMailStore::open_encrypted(&database.path, &key)
            .err()
            .expect("migration is refused");
        assert!(error.to_string().contains("storage error"), "{error}");

        let connection = open_keyed_connection(&database.path, &key).expect("profile opens");
        let version: u32 = connection
            .query_row("PRAGMA user_version", [], |row| row.get(0))
            .expect("version");
        assert_eq!(version, 16, "the profile stays on its old schema");
        assert!(
            !path_with_suffix(&pre_migration_backup_path(&database.path, 16), ".tmp").exists(),
            "no half-written snapshot is left behind"
        );
    }

    #[test]
    fn migrates_a_plaintext_profile_without_losing_data() {
        let database = TemporaryDatabase::new();
        let mut plaintext = SqliteMailStore::open(&database.path).expect("plaintext profile");
        plaintext
            .save_mailboxes(&[mailbox()])
            .expect("save plaintext mailbox");
        drop(plaintext);

        let key = [0x44; 32];
        let encrypted = SqliteMailStore::open_encrypted(&database.path, &key)
            .expect("migrate plaintext profile");
        assert_eq!(
            encrypted
                .list_mailboxes(&mailbox().account_id)
                .expect("migrated mailboxes"),
            vec![mailbox()]
        );
        drop(encrypted);
        let bytes = fs::read(&database.path).expect("database bytes");
        assert_ne!(&bytes[..16], SQLITE_HEADER);
    }

    #[test]
    fn stores_independent_account_secrets_inside_the_encrypted_profile() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("save account");
        store
            .set(&account.id, "password", "app-password")
            .expect("save password");
        store
            .set(&account.id, "oauth.refresh_token", "refresh-token")
            .expect("save refresh token");
        assert_eq!(
            store.get(&account.id, "password").expect("load password"),
            Some("app-password".into())
        );
        assert_eq!(
            store
                .get(&account.id, "oauth.refresh_token")
                .expect("load refresh token"),
            Some("refresh-token".into())
        );
        store
            .remove(&account.id, "password")
            .expect("remove password");
        assert_eq!(
            store
                .get(&account.id, "password")
                .expect("removed password"),
            None
        );
        assert_eq!(
            store
                .get(&account.id, "oauth.refresh_token")
                .expect("refresh token retained"),
            Some("refresh-token".into())
        );
        store
            .delete_mail_account(&account.id)
            .expect("delete account");
        assert_eq!(
            store
                .get(&account.id, "oauth.refresh_token")
                .expect("deleted secret"),
            None
        );
    }

    #[test]
    #[allow(clippy::too_many_lines)]
    fn migrates_existing_password_rows_to_named_secrets() {
        let connection = Connection::open_in_memory().expect("database");
        connection
            .execute_batch(
                "
                PRAGMA foreign_keys = ON;
                CREATE TABLE mail_accounts (
                    id TEXT PRIMARY KEY NOT NULL
                ) STRICT;
                CREATE TABLE account_secrets (
                    account_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES mail_accounts(id) ON DELETE CASCADE,
                    password TEXT NOT NULL CHECK (length(password) > 0)
                ) STRICT;
                -- Minimal v13 shapes of the tables that later migrations rebuild.
                CREATE TABLE mailboxes (
                    id TEXT PRIMARY KEY NOT NULL,
                    account_id TEXT NOT NULL,
                    display_name TEXT NOT NULL,
                    unread_count INTEGER NOT NULL DEFAULT 0,
                    total_count INTEGER NOT NULL DEFAULT 0
                ) STRICT;
                CREATE TABLE messages (
                    id TEXT PRIMARY KEY NOT NULL,
                    mailbox_id TEXT NOT NULL,
                    flags INTEGER NOT NULL DEFAULT 0
                ) STRICT;
                CREATE TABLE message_bodies (
                    message_id TEXT PRIMARY KEY NOT NULL,
                    plain_text TEXT,
                    sanitized_html TEXT
                ) STRICT;
                CREATE TABLE message_recipients (
                    message_id TEXT PRIMARY KEY NOT NULL,
                    to_recipients TEXT NOT NULL DEFAULT '',
                    cc_recipients TEXT NOT NULL DEFAULT '',
                    bcc_recipients TEXT NOT NULL DEFAULT ''
                ) STRICT;
                CREATE TABLE message_attachments (
                    id TEXT PRIMARY KEY NOT NULL,
                    message_id TEXT NOT NULL,
                    file_name TEXT NOT NULL
                ) STRICT;
                CREATE VIRTUAL TABLE message_search USING fts5(
                    message_id UNINDEXED, subject, sender, email, recipients,
                    attachment_names, preview, body
                );
                CREATE TABLE remote_messages (
                    message_id TEXT PRIMARY KEY NOT NULL
                        REFERENCES messages(id) ON DELETE CASCADE,
                    account_id TEXT NOT NULL,
                    remote_mailbox TEXT NOT NULL,
                    uid_validity INTEGER NOT NULL,
                    remote_uid INTEGER NOT NULL,
                    body_complete INTEGER NOT NULL DEFAULT 1,
                    catalog_complete INTEGER NOT NULL DEFAULT 0,
                    body_requested INTEGER NOT NULL DEFAULT 1
                ) STRICT;
                CREATE TABLE pending_mail_mutations (
                    message_id TEXT PRIMARY KEY NOT NULL,
                    account_id TEXT NOT NULL,
                    source_mailbox TEXT NOT NULL,
                    target_mailbox TEXT,
                    uid_validity INTEGER NOT NULL,
                    remote_uid INTEGER NOT NULL,
                    seen INTEGER NOT NULL,
                    flagged INTEGER NOT NULL,
                    updated_at_ms INTEGER NOT NULL
                ) STRICT;
                CREATE TABLE remote_mailbox_sync_states (
                    account_id TEXT NOT NULL,
                    remote_mailbox TEXT NOT NULL,
                    uid_validity INTEGER NOT NULL,
                    PRIMARY KEY (account_id, remote_mailbox)
                ) STRICT;
                CREATE TABLE pending_draft_operations (
                    message_id TEXT PRIMARY KEY NOT NULL,
                    account_id TEXT NOT NULL,
                    target_mailbox TEXT NOT NULL,
                    operation TEXT NOT NULL,
                    previous_remote_mailbox TEXT,
                    previous_uid_validity INTEGER,
                    previous_remote_uid INTEGER,
                    updated_at_ms INTEGER NOT NULL
                ) STRICT;
                CREATE TABLE calendar_events (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    starts_at_ms INTEGER NOT NULL,
                    ends_at_ms INTEGER NOT NULL,
                    location TEXT
                ) STRICT;
                CREATE TABLE tasks (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    due_at_ms INTEGER,
                    completed INTEGER NOT NULL DEFAULT 0
                ) STRICT;
                CREATE TABLE contacts (
                    id TEXT PRIMARY KEY NOT NULL,
                    display_name TEXT NOT NULL,
                    email TEXT NOT NULL
                ) STRICT;
                CREATE INDEX contacts_display_name
                    ON contacts (display_name COLLATE NOCASE);
                INSERT INTO mail_accounts (id) VALUES ('work');
                INSERT INTO account_secrets (account_id, password)
                VALUES ('work', 'existing-password');
                PRAGMA user_version = 13;
                ",
            )
            .expect("legacy schema");

        let store = SqliteMailStore::from_connection(connection).expect("migrated store");
        let account_id = AccountId::parse("work").expect("account id");
        assert_eq!(
            store
                .get(&account_id, "password")
                .expect("migrated password"),
            Some("existing-password".into())
        );
        assert_eq!(
            store.schema_version().expect("schema version"),
            CURRENT_SCHEMA_VERSION
        );
    }

    #[test]
    fn graph_purge_keeps_the_confirmed_ids_across_restart_and_new_confirmations() {
        let path = TemporaryDatabase::new();
        let mut store = SqliteMailStore::open(&path.path).expect("profile");
        let account = MailAccount {
            provider: MailProvider::MicrosoftGraph,
            ..mail_account()
        };
        store.save_mail_account(&account).expect("save account");
        let trash = Mailbox {
            id: MailboxId::parse("work-account.graph-trash").expect("valid id"),
            account_id: account.id.clone(),
            display_name: "Trash".into(),
            remote_name: Some("GraphTrash".into()),
            role: MailboxRole::Trash,
            unread_count: 0,
            total_count: 2,
        };
        store
            .save_mailboxes(std::slice::from_ref(&trash))
            .expect("folder");
        let save = |store: &mut SqliteMailStore, id: &str, provider_id: &str, folder: &str| {
            let summary = MessageSummary {
                id: MessageId::parse(id).expect("valid id"),
                account_id: account.id.clone(),
                mailbox_id: trash.id.clone(),
                ..summary()
            };
            let body = MessageBody {
                message_id: summary.id.clone(),
                plain_text: Some("Cached mail".into()),
                sanitized_html: None,
            };
            let recipients = MessageRecipients {
                message_id: summary.id.clone(),
                to: String::new(),
                cc: String::new(),
                bcc: String::new(),
            };
            let metadata = RemoteMessageMetadata {
                account_id: account.id.clone(),
                remote_mailbox: folder.into(),
                identity: RemoteMessageIdentity::ProviderId(provider_id.into()),
                ..remote_metadata(summary.id.clone())
            };
            store
                .save_remote_message(&summary, &body, &recipients, &metadata, &[])
                .expect("remote message");
        };
        save(&mut store, "cached-a", "A", "GraphTrash");
        save(&mut store, "pending-move", "M", "GraphInbox");
        store
            .update_message_state(
                &MessageId::parse("pending-move").expect("valid id"),
                &trash.id,
                false,
                true,
            )
            .expect("pending move");

        let emptied = store
            .empty_mailbox(&trash.id, 100)
            .expect("first confirmation");
        assert_eq!((emptied.removed, emptied.kept), (1, 1));
        // B can be arbitrarily old, but did not enter the cached folder until later.
        save(&mut store, "cached-b", "B", "GraphTrash");
        drop(store);
        let mut store = SqliteMailStore::open(&path.path).expect("reopen");
        let first = store
            .pending_mailbox_purges(&account.id)
            .expect("first queue")
            .remove(0);
        assert_eq!(first.graph_message_ids, ["A"]);

        // An explicit second confirmation adds B, even within the same clock tick.
        store
            .empty_mailbox(&trash.id, 100)
            .expect("second confirmation");
        store
            .complete_graph_purge_messages(&account.id, "GraphTrash", &first.graph_message_ids)
            .expect("record the first request's progress");
        store
            .complete_mailbox_purge(&account.id, "GraphTrash", first.revision)
            .expect("an older sync must not remove the newer queue");
        let second = store
            .pending_mailbox_purges(&account.id)
            .expect("second queue")
            .remove(0);
        assert_eq!(second.graph_message_ids, ["B"]);
        assert!(second.revision > first.revision);
        store
            .complete_mailbox_purge(&account.id, "GraphTrash", second.revision)
            .expect("complete");
        assert_eq!(store.pending_mailbox_purges(&account.id), Ok(Vec::new()));
    }

    #[test]
    fn upgrading_to_schema_25_drops_only_unsafe_graph_purges() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let imap = mail_account();
        let graph = MailAccount {
            id: AccountId::parse("graph-account").expect("id"),
            provider: MailProvider::MicrosoftGraph,
            ..mail_account()
        };
        store.save_mail_account(&imap).expect("imap");
        store.save_mail_account(&graph).expect("graph");
        {
            let mut connection = store.connection().expect("connection");
            connection
                .execute_batch(
                    "DROP TABLE pending_graph_purge_messages;
                 PRAGMA user_version = 24;
                 INSERT INTO pending_mailbox_purges VALUES
                    ('work-account', 'Trash', 42, 89, 100),
                    ('graph-account', 'GraphTrash', NULL, NULL, 100);",
                )
                .expect("legacy queues");
            super::migrate(&mut connection, None).expect("upgrade to 25");
        }
        assert_eq!(store.pending_mailbox_purges(&graph.id), Ok(Vec::new()));
        let imap_purge = store
            .pending_mailbox_purges(&imap.id)
            .expect("imap kept")
            .remove(0);
        assert_eq!(imap_purge.max_uid, Some(89));
        assert_eq!(imap_purge.graph_message_ids, Vec::<String>::new());
    }

    #[test]
    fn emptying_a_folder_removes_its_mail_and_remembers_the_server_purge() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("save account");
        let trash = Mailbox {
            id: MailboxId::parse("work-account.trash").expect("valid id"),
            account_id: account.id.clone(),
            display_name: "Papierkorb".into(),
            remote_name: Some("Trash".into()),
            role: MailboxRole::Trash,
            unread_count: 0,
            total_count: 2,
        };
        store
            .save_mailboxes(std::slice::from_ref(&trash))
            .expect("mailbox");
        store
            .save_remote_mailbox_sync_state(&RemoteMailboxSyncState {
                account_id: account.id.clone(),
                remote_mailbox: "Trash".into(),
                uid_validity: 42,
                uid_next: Some(90),
                highest_modseq: None,
                delta_cursor: None,
                catalog_complete: true,
                last_full_reconcile_at_ms: 0,
            })
            .expect("state");
        for (id, uid) in [("old", 7), ("moving", 8)] {
            let summary = MessageSummary {
                id: MessageId::parse(id).expect("valid id"),
                account_id: account.id.clone(),
                mailbox_id: trash.id.clone(),
                ..summary()
            };
            let body = MessageBody {
                message_id: summary.id.clone(),
                plain_text: Some("Text".into()),
                sanitized_html: None,
            };
            let recipients = MessageRecipients {
                message_id: summary.id.clone(),
                to: String::new(),
                cc: String::new(),
                bcc: String::new(),
            };
            let metadata = RemoteMessageMetadata {
                account_id: account.id.clone(),
                remote_mailbox: "Trash".into(),
                identity: RemoteMessageIdentity::ImapUid {
                    uid_validity: 42,
                    uid,
                },
                ..remote_metadata(summary.id.clone())
            };
            store
                .save_remote_message(&summary, &body, &recipients, &metadata, &[])
                .expect("remote message");
        }
        // A change that still waits for the server keeps its message.
        store
            .update_message_state(
                &MessageId::parse("moving").expect("valid id"),
                &trash.id,
                false,
                true,
            )
            .expect("pending change");

        let emptied = store
            .empty_mailbox(&trash.id, 1_796_647_505_900)
            .expect("empty");

        assert_eq!((emptied.removed, emptied.kept), (1, 1));
        assert_eq!(
            store
                .message_summary(&MessageId::parse("old").expect("valid id"))
                .map(|_| ()),
            Err(ApplicationError::NotFound)
        );
        let purges = store.pending_mailbox_purges(&account.id).expect("purges");
        assert_eq!(
            purges,
            [PendingMailboxPurge {
                account_id: account.id.clone(),
                remote_mailbox: "Trash".into(),
                uid_validity: Some(42),
                max_uid: Some(89),
                revision: 1_796_647_505_900,
                graph_message_ids: Vec::new(),
            }]
        );
        store
            .complete_mailbox_purge(&account.id, "Trash", 1_796_647_505_900)
            .expect("complete");
        assert_eq!(store.pending_mailbox_purges(&account.id), Ok(Vec::new()));
        assert_eq!(
            store
                .empty_mailbox(&MailboxId::parse("missing").expect("valid id"), 0)
                .map(|_| ()),
            Err(ApplicationError::NotFound)
        );
    }

    fn save_imap_message(
        store: &mut SqliteMailStore,
        id: &str,
        mailbox: &Mailbox,
        remote_mailbox: &str,
        uid: u32,
    ) {
        let summary = MessageSummary {
            id: MessageId::parse(id).expect("valid id"),
            account_id: mailbox.account_id.clone(),
            mailbox_id: mailbox.id.clone(),
            ..summary()
        };
        let body = MessageBody {
            message_id: summary.id.clone(),
            plain_text: Some("Text".into()),
            sanitized_html: None,
        };
        let recipients = MessageRecipients {
            message_id: summary.id.clone(),
            to: String::new(),
            cc: String::new(),
            bcc: String::new(),
        };
        let metadata = RemoteMessageMetadata {
            account_id: mailbox.account_id.clone(),
            remote_mailbox: remote_mailbox.into(),
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: 42,
                uid,
            },
            ..remote_metadata(summary.id.clone())
        };
        store
            .save_remote_message(&summary, &body, &recipients, &metadata, &[])
            .expect("remote message");
    }

    #[test]
    fn counts_unseen_drafts_as_not_unread() {
        let database = TemporaryDatabase::new();
        let mailbox_id = mailbox().id;
        {
            let mut store = SqliteMailStore::open(&database.path).expect("profile");
            store.save_mailboxes(&[mailbox()]).expect("mailbox");
            let mut unread = summary();
            unread.id = MessageId::parse("unread").expect("id");
            unread.flags = Vec::new();
            let mut draft = summary();
            draft.id = MessageId::parse("draft").expect("id");
            draft.flags = vec![MessageFlag::Draft];
            store.save_summaries(&[unread, draft]).expect("messages");
            let stored = store
                .list_mailboxes(&mailbox().account_id)
                .expect("mailboxes")
                .into_iter()
                .find(|mailbox| mailbox.id == mailbox_id)
                .expect("mailbox");
            assert_eq!((stored.total_count, stored.unread_count), (2, 1));

            // A profile counted before drafts were left out is recounted.
            let connection = store.connection().expect("connection");
            connection
                .execute(
                    "UPDATE mailboxes SET unread_count = 2 WHERE id = ?1",
                    [mailbox_id.as_str()],
                )
                .expect("old counter");
            connection
                .execute_batch("PRAGMA user_version = 28;")
                .expect("old schema");
        }
        let reopened = SqliteMailStore::open(&database.path).expect("reopen");
        let stored = reopened
            .list_mailboxes(&mailbox().account_id)
            .expect("mailboxes")
            .into_iter()
            .find(|mailbox| mailbox.id == mailbox_id)
            .expect("mailbox");
        assert_eq!(stored.unread_count, 1);
    }

    #[test]
    fn remembers_the_dragged_pane_widths() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        assert_eq!(store.pane_widths(), Ok(None));
        let widths = PaneWidths {
            folder_pane: 300,
            message_list: 520,
        };
        store.save_pane_widths(widths).expect("save");
        assert_eq!(store.pane_widths(), Ok(Some(widths)));
        store
            .connection()
            .expect("connection")
            .execute(
                "UPDATE workspace_preferences SET value = 'kaputt' WHERE key = ?1",
                [super::PANE_WIDTHS_KEY],
            )
            .expect("corrupt");
        assert_eq!(store.pane_widths(), Ok(None), "unreadable keeps defaults");
    }

    #[test]
    fn deleting_messages_for_good_remembers_where_the_server_has_them() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("save account");
        let mailbox = |id: &str, remote: &str, role| Mailbox {
            id: MailboxId::parse(id).expect("valid id"),
            account_id: account.id.clone(),
            display_name: remote.into(),
            remote_name: Some(remote.into()),
            role,
            unread_count: 0,
            total_count: 0,
        };
        let inbox = mailbox("work-account.inbox", "INBOX", MailboxRole::Inbox);
        let trash = mailbox("work-account.trash", "Trash", MailboxRole::Trash);
        store
            .save_mailboxes(&[inbox.clone(), trash.clone()])
            .expect("mailboxes");
        for (id, mailbox, remote, uid) in [
            ("old", &trash, "Trash", 7),
            ("fresh", &inbox, "INBOX", 3),
            ("kept", &trash, "Trash", 9),
        ] {
            save_imap_message(&mut store, id, mailbox, remote, uid);
        }
        // Moved to the trash locally, but the server still has it in INBOX.
        let fresh = MessageId::parse("fresh").expect("valid id");
        store
            .update_message_state(&fresh, &trash.id, false, false)
            .expect("local move");

        let deleted = store
            .delete_messages_permanently(&[
                MessageId::parse("old").expect("valid id"),
                fresh.clone(),
                MessageId::parse("unknown").expect("valid id"),
            ])
            .expect("delete");

        assert_eq!((deleted.removed, deleted.kept), (2, 0));
        assert_eq!(
            store.message_summary(&fresh).map(|_| ()),
            Err(ApplicationError::NotFound)
        );
        assert!(
            store
                .message_summary(&MessageId::parse("kept").expect("valid id"))
                .is_ok()
        );
        assert_eq!(
            store
                .pending_mail_mutations(&account.id)
                .expect("mutations"),
            Vec::new(),
            "the local move is dropped with the message"
        );
        let pending = store
            .pending_message_deletions(&account.id)
            .expect("deletions");
        assert_eq!(
            pending,
            vec![
                PendingMessageDeletion {
                    message_key: "fresh".into(),
                    remote_mailbox: "INBOX".into(),
                    identity: RemoteMessageIdentity::ImapUid {
                        uid_validity: 42,
                        uid: 3,
                    },
                },
                PendingMessageDeletion {
                    message_key: "old".into(),
                    remote_mailbox: "Trash".into(),
                    identity: RemoteMessageIdentity::ImapUid {
                        uid_validity: 42,
                        uid: 7,
                    },
                },
            ]
        );

        store
            .complete_message_deletions(&account.id, &["old".into()])
            .expect("complete");
        assert_eq!(
            store
                .pending_message_deletions(&account.id)
                .expect("deletions")
                .len(),
            1
        );
        store.delete_mail_account(&account.id).expect("remove");
        assert_eq!(store.pending_message_deletions(&account.id), Ok(Vec::new()));
    }

    #[test]
    fn persists_incremental_remote_mailbox_state() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("save account");
        let state = RemoteMailboxSyncState {
            account_id: account.id.clone(),
            remote_mailbox: "INBOX".into(),
            uid_validity: 42,
            uid_next: Some(8_192),
            highest_modseq: Some(u64::MAX - 7),
            delta_cursor: Some(
                "https://graph.microsoft.com/v1.0/me/mailFolders/x/messages/delta?$deltatoken=abc"
                    .into(),
            ),
            catalog_complete: true,
            last_full_reconcile_at_ms: 1_785_830_400_000,
        };

        store
            .save_remote_mailbox_sync_state(&state)
            .expect("save mailbox state");

        assert_eq!(
            store
                .remote_mailbox_sync_states(&account.id)
                .expect("load mailbox states"),
            [state]
        );
        store
            .delete_mail_account(&account.id)
            .expect("delete account");
        assert!(
            store
                .remote_mailbox_sync_states(&account.id)
                .expect("states after account deletion")
                .is_empty(),
            "sync states are removed with the account"
        );
    }

    #[test]
    fn removes_only_generation_matched_vanished_remote_messages() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mailbox = mailbox();
        let message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Nachricht mit späterer Serverlöschung".into()),
            sanitized_html: None,
        };
        let metadata = remote_metadata(message.id.clone());
        let stored_attachment = attachment(message.id.clone());
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("mailbox");
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message.id.clone()),
                &metadata,
                std::slice::from_ref(&stored_attachment),
            )
            .expect("remote message");

        assert!(
            store
                .remove_vanished_remote_messages(
                    &metadata.account_id,
                    &metadata.remote_mailbox,
                    &[RemoteMessageIdentity::ImapUid {
                        uid_validity: 43,
                        uid: 7,
                    }],
                )
                .expect("different UIDVALIDITY")
                .is_empty(),
            "a different UIDVALIDITY removes nothing"
        );
        assert!(
            store
                .remove_vanished_remote_messages(
                    &metadata.account_id,
                    &metadata.remote_mailbox,
                    &[RemoteMessageIdentity::ImapUid {
                        uid_validity: 42,
                        uid: 8,
                    }],
                )
                .expect("different UID")
                .is_empty(),
            "a different UID removes nothing"
        );
        assert_eq!(
            store
                .remove_vanished_remote_messages(
                    &metadata.account_id,
                    &metadata.remote_mailbox,
                    std::slice::from_ref(&metadata.identity),
                )
                .expect("matching VANISHED UID"),
            [stored_attachment]
        );
        assert!(
            store
                .list_messages(&mailbox.id, 20)
                .expect("mailbox after deletion")
                .is_empty(),
            "mailbox should be empty after deletion"
        );
    }

    #[test]
    fn lists_the_largest_messages_and_keeps_known_sizes() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let inbox = mailbox();
        let archive = Mailbox {
            id: MailboxId::parse("archive").expect("valid id"),
            display_name: "Archiv".into(),
            remote_name: Some("Archiv".into()),
            role: MailboxRole::Archive,
            ..mailbox()
        };
        store
            .save_mailboxes(&[inbox.clone(), archive.clone()])
            .expect("mailboxes");
        let message = |id: &str, mailbox: &Mailbox, size: Option<u64>| {
            let summary = MessageSummary {
                id: MessageId::parse(id).expect("valid id"),
                mailbox_id: mailbox.id.clone(),
                size_bytes: size,
                ..summary()
            };
            let body = MessageBody {
                message_id: summary.id.clone(),
                plain_text: Some("Text".into()),
                sanitized_html: None,
            };
            (summary, body)
        };
        for (summary, body) in [
            message("small", &inbox, Some(2_000)),
            message("unknown", &inbox, None),
            message("huge", &archive, Some(9_000_000)),
            message("medium", &inbox, Some(300_000)),
        ] {
            store.save_message(&summary, &body).expect("message");
        }
        let account = AccountId::parse("personal").expect("valid id");
        let ids = |messages: Vec<MessageSummary>| {
            messages
                .into_iter()
                .map(|message| message.id.to_string())
                .collect::<Vec<_>>()
        };

        assert_eq!(
            ids(store
                .list_largest_messages(&account, None, 0, 10)
                .expect("account")),
            ["huge", "medium", "small", "unknown"]
        );
        assert_eq!(
            ids(store
                .list_largest_messages(&account, Some(&inbox.id), 1, 10)
                .expect("inbox page")),
            ["small", "unknown"]
        );

        // A later save without a size keeps the known one; a reported size
        // fills in the unknown one.
        let (resaved, body) = message("huge", &archive, None);
        store.save_message(&resaved, &body).expect("resave");
        store
            .record_message_sizes(&[(MessageId::parse("unknown").expect("valid id"), 12)])
            .expect("sizes");
        assert_eq!(
            store.message_summary(&resaved.id).expect("huge").size_bytes,
            Some(9_000_000)
        );
        assert_eq!(store.messages_without_size(&account), Ok(Vec::new()));
    }

    #[test]
    fn searches_message_content_and_keeps_the_index_current() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mailbox = mailbox();
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("mailbox");
        let mut message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Der vertrauliche Verschlüsselungsbericht ist fertig.".into()),
            sanitized_html: None,
        };
        store.save_message(&message, &body).expect("message");

        let results = search_text(&store, "verschlusselungsbericht", true);
        assert_eq!(results, vec![message.clone()]);
        assert!(
            search_text(&store, "verschlusselungsbericht", false).is_empty(),
            "metadata-only search must not match body text"
        );

        message.subject = "Roadmap".into();
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message.id.clone()),
                &remote_metadata(message.id.clone()),
                std::slice::from_ref(&attachment(message.id.clone())),
            )
            .expect("updated searchable metadata");
        assert_eq!(search_text(&store, "roadm", false), vec![message.clone()]);
        assert_eq!(
            search_text(&store, "projekt@example", false),
            vec![message.clone()]
        );
        assert!(
            search_text(&store, "projektubersicht", false).is_empty(),
            "metadata-only search must not match attachment names"
        );
        assert_eq!(
            search_text(&store, "projektubersicht", true),
            vec![message.clone()]
        );

        let mut body_only_message = summary();
        body_only_message.id = MessageId::parse("message-2").expect("message id");
        body_only_message.subject = "Interne Notiz".into();
        body_only_message.has_attachments = false;
        let body_only = MessageBody {
            message_id: body_only_message.id.clone(),
            plain_text: Some("Roadmap steht ausschließlich im Inhalt.".into()),
            sanitized_html: None,
        };
        store
            .save_message(&body_only_message, &body_only)
            .expect("body-only match");
        let ranked = search_text(&store, "Roadmap", true);
        assert_eq!(ranked.len(), 2);
        assert_eq!(ranked[0], message);
        assert!(
            search_text(&store, "***", false).is_empty(),
            "an empty query yields no results"
        );
    }

    fn search_text(
        store: &SqliteMailStore,
        query: &str,
        include_content: bool,
    ) -> Vec<MessageSummary> {
        store
            .search_messages(
                &SearchQuery::parse(query, 0),
                include_content,
                SearchOrder::Relevance,
                20,
            )
            .expect("search")
    }

    /// Mail of two senders of one portal and a text-only match of `bayern`,
    /// from 400 days to one day old.
    fn ranked_search_store() -> (SqliteMailStore, i64) {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mailbox = mailbox();
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("mailbox");
        let now_ms = i64::try_from(
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .expect("clock")
                .as_millis(),
        )
        .expect("time");
        let day_ms = 86_400_000;
        let mail = |id: &str, sender: (&str, &str), subject: &str, text: &str, days: i64| {
            let mut message = summary();
            message.id = MessageId::parse(id).expect("message id");
            message.from = MailAddress::new(sender.0, Some(sender.1.into())).expect("sender");
            message.subject = subject.into();
            message.received_at_ms = now_ms - days * day_ms;
            message.has_attachments = id != "text-only";
            let body = MessageBody {
                message_id: message.id.clone(),
                plain_text: Some(text.into()),
                sanitized_html: None,
            };
            (message, body)
        };
        let portal = ("noreply@bayernportal.de", "Bayernportal");
        for (message, body) in [
            mail("portal-2025", portal, "Ihr Bescheid", "Hallo", 400),
            mail("portal-2026", portal, "Neue Nachricht", "Hallo", 10),
            mail(
                "newsletter",
                ("news@bayernportal.de", "Bayernportal Newsletter"),
                "Neuigkeiten",
                "Hallo",
                2,
            ),
            mail(
                "text-only",
                ("anna@example.org", "Anna"),
                "Wochenende",
                "Wir fahren nach Bayern.",
                1,
            ),
        ] {
            store.save_message(&message, &body).expect("message");
        }
        (store, now_ms)
    }

    #[test]
    fn ranks_search_results_by_where_they_match_and_how_recent_they_are() {
        let (store, _) = ranked_search_store();
        let ids = |query: &str, order: SearchOrder, limit: usize| {
            store
                .search_messages(&SearchQuery::parse(query, 0), true, order, limit)
                .expect("search")
                .into_iter()
                .map(|message| message.id.to_string())
                .collect::<Vec<_>>()
        };

        // A match in the sender outweighs one in the text only, even a
        // newer one; among sender matches, the newer mail comes first.
        assert_eq!(
            ids("bayern", SearchOrder::Relevance, 20),
            ["newsletter", "portal-2026", "portal-2025", "text-only"]
        );
        // The exact sender outweighs a newer mail of a similar sender.
        assert_eq!(
            ids("Bayernportal", SearchOrder::Relevance, 20),
            ["portal-2026", "portal-2025", "newsletter"]
        );
        assert_eq!(
            ids("bayern", SearchOrder::Newest, 20),
            ["text-only", "newsletter", "portal-2026", "portal-2025"]
        );
        assert_eq!(ids("bayern", SearchOrder::Newest, 1), ["text-only"]);
        assert_eq!(ids("bayern", SearchOrder::Relevance, 1), ["newsletter"]);
    }

    #[test]
    fn filters_search_results_by_sender_subject_text_attachments_and_time() {
        let (store, now_ms) = ranked_search_store();
        let filtered = |query: SearchQuery| {
            store
                .search_messages(&query, false, SearchOrder::Relevance, 20)
                .expect("search")
                .into_iter()
                .map(|message| message.id.to_string())
                .collect::<Vec<_>>()
        };
        let parsed = |query: &str| filtered(SearchQuery::parse(query, 0));

        // Without words, the newest mail comes first.
        assert_eq!(
            parsed("von:bayernportal"),
            ["newsletter", "portal-2026", "portal-2025"]
        );
        assert_eq!(
            parsed("von:NoReply@bayernportal.de"),
            ["portal-2026", "portal-2025"],
            "an address must match exactly"
        );
        assert_eq!(
            parsed("von:@bayernportal.de"),
            ["newsletter", "portal-2026", "portal-2025"]
        );
        assert_eq!(parsed("betreff:bescheid"), ["portal-2025"]);
        assert_eq!(
            parsed("text:fahren"),
            ["text-only"],
            "a text filter searches the text even without content search"
        );
        assert_eq!(
            parsed("von:anna bayern"),
            Vec::<String>::new(),
            "words without content search skip the text"
        );
        assert_eq!(parsed("anhang:ja Hallo"), Vec::<String>::new());
        assert_eq!(
            parsed("anhang:ja"),
            ["newsletter", "portal-2026", "portal-2025"]
        );
        assert_eq!(
            filtered(SearchQuery {
                text: "bayern".into(),
                since_ms: Some(now_ms - 30 * 86_400_000),
                ..SearchQuery::default()
            }),
            ["newsletter", "portal-2026"]
        );
        assert_eq!(
            filtered(SearchQuery {
                until_ms: Some(now_ms - 30 * 86_400_000),
                ..SearchQuery::default()
            }),
            ["portal-2025"]
        );
        assert!(parsed("von:@@").is_empty(), "an empty filter finds nothing");
    }

    #[test]
    fn searches_only_the_chosen_mailboxes() {
        let (mut store, _) = ranked_search_store();
        let mut archive = mailbox();
        archive.id = MailboxId::parse("archive").expect("mailbox id");
        archive.display_name = "Archiv".into();
        archive.role = MailboxRole::Archive;
        store
            .save_mailboxes(&[mailbox(), archive.clone()])
            .expect("mailboxes");
        let mut archived = summary();
        archived.id = MessageId::parse("archived").expect("message id");
        archived.mailbox_id = archive.id.clone();
        archived.subject = "Bayern im Archiv".into();
        store
            .save_message(
                &archived,
                &MessageBody {
                    message_id: archived.id.clone(),
                    plain_text: Some("Hallo".into()),
                    sanitized_html: None,
                },
            )
            .expect("message");
        let found = |mailbox_ids: &[&str], text: &str| {
            let query = SearchQuery {
                mailbox_ids: mailbox_ids.iter().map(|id| (*id).to_owned()).collect(),
                ..SearchQuery::parse(text, 0)
            };
            let mut ids = store
                .search_messages(&query, false, SearchOrder::Newest, 20)
                .expect("search")
                .into_iter()
                .map(|message| message.id.to_string())
                .collect::<Vec<_>>();
            ids.sort();
            ids
        };

        assert_eq!(
            found(&[], "bayern"),
            ["archived", "newsletter", "portal-2025", "portal-2026"]
        );
        assert_eq!(found(&["archive"], "bayern"), ["archived"]);
        assert_eq!(
            found(&["inbox", "archive"], "bayernportal"),
            ["newsletter", "portal-2025", "portal-2026"]
        );
        assert!(
            found(&["archive"], "").is_empty(),
            "a mailbox alone is no search"
        );
    }

    #[test]
    fn catalog_refresh_preserves_an_existing_cached_body_and_preview() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mailbox = mailbox();
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("mailbox");
        let message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Bereits vollständig geladener Inhalt".into()),
            sanitized_html: None,
        };
        let participants = recipients(message.id.clone());
        let metadata = remote_metadata(message.id.clone());
        let stored_attachment = attachment(message.id.clone());
        store
            .save_remote_message(
                &message,
                &body,
                &participants,
                &metadata,
                std::slice::from_ref(&stored_attachment),
            )
            .expect("cached message");

        let mut catalog_summary = message.clone();
        catalog_summary.preview.clear();
        let empty_body = MessageBody {
            message_id: message.id.clone(),
            plain_text: None,
            sanitized_html: None,
        };
        let catalog_metadata = RemoteMessageMetadata {
            catalog_complete: true,
            body_requested: false,
            body_complete: false,
            ..metadata.clone()
        };
        store
            .save_remote_message(
                &catalog_summary,
                &empty_body,
                &participants,
                &catalog_metadata,
                std::slice::from_ref(&stored_attachment),
            )
            .expect("catalog refresh");

        assert_eq!(store.message_body(&message.id).expect("body"), body);
        assert_eq!(
            store.list_messages(&mailbox.id, 20).expect("messages")[0].preview,
            message.preview
        );
        assert_eq!(
            store
                .remote_message_metadata(&message.id)
                .expect("metadata"),
            metadata
        );
        assert_eq!(
            store.list_attachments(&message.id).expect("attachments"),
            vec![stored_attachment]
        );
    }

    fn save_header_only(
        store: &mut SqliteMailStore,
        id: &str,
        uid: u32,
        received_at_ms: i64,
        attachments: &[MessageAttachment],
    ) -> MessageId {
        let message_id = MessageId::parse(id).expect("message id");
        let mut message = summary();
        message.id = message_id.clone();
        message.received_at_ms = received_at_ms;
        let metadata = RemoteMessageMetadata {
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: 42,
                uid,
            },
            body_requested: false,
            body_complete: false,
            ..remote_metadata(message_id.clone())
        };
        let body = MessageBody {
            message_id: message_id.clone(),
            plain_text: None,
            sanitized_html: None,
        };
        let attachments = attachments
            .iter()
            .cloned()
            .map(|mut attachment| {
                attachment.message_id = message_id.clone();
                attachment
            })
            .collect::<Vec<_>>();
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message_id.clone()),
                &metadata,
                &attachments,
            )
            .expect("header-only message");
        message_id
    }

    #[test]
    fn lists_header_only_mail_for_offline_use_newest_first() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        store
            .save_mailboxes(std::slice::from_ref(&mailbox()))
            .expect("mailbox");
        let account = AccountId::parse("personal").expect("account id");
        let old = save_header_only(&mut store, "message-old", 1, 1_000, &[]);
        let newest = save_header_only(&mut store, "message-newest", 3, 3_000, &[]);
        let middle = save_header_only(&mut store, "message-middle", 2, 2_000, &[]);

        let backlog = store
            .offline_body_backlog(&account, None, 2)
            .expect("backlog");
        assert_eq!(backlog.remaining, 3);
        assert_eq!(
            backlog
                .items
                .iter()
                .map(|item| item.message_id.clone())
                .collect::<Vec<_>>(),
            vec![newest.clone(), middle.clone()]
        );

        // The period leaves older mail out.
        let recent = store
            .offline_body_backlog(&account, Some(2_000), 10)
            .expect("recent backlog");
        assert_eq!(recent.remaining, 2);
        assert!(recent.items.iter().all(|item| item.message_id != old));

        store
            .mark_bodies_requested(std::slice::from_ref(&newest))
            .expect("mark requested");
        let metadata = store.remote_message_metadata(&newest).expect("metadata");
        assert!(metadata.body_requested && !metadata.body_complete);
        let backlog = store
            .offline_body_backlog(&account, None, 10)
            .expect("backlog");
        assert_eq!(backlog.remaining, 2);
        assert_eq!(backlog.items[0].message_id, middle);
    }

    #[test]
    fn picks_the_server_hits_whose_text_is_not_stored_yet() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        store
            .save_mailboxes(std::slice::from_ref(&mailbox()))
            .expect("mailbox");
        let account = AccountId::parse("personal").expect("account id");
        assert_eq!(store.header_only_folders(&account).expect("folders"), []);
        save_header_only(&mut store, "message-old", 1, 1_000, &[]);
        let newest = save_header_only(&mut store, "message-newest", 3, 3_000, &[]);
        let middle = save_header_only(&mut store, "message-middle", 2, 2_000, &[]);
        store
            .mark_bodies_requested(std::slice::from_ref(&middle))
            .expect("text requested");

        let folders = store.header_only_folders(&account).expect("folders");
        assert_eq!(
            folders,
            vec![HeaderOnlyFolder {
                mailbox_id: mailbox().id,
                remote_mailbox: "Posteingang".into(),
                uid_validity: 42,
            }]
        );

        let found = |uid_validity, uids: &[u32]| RemoteUids {
            remote_mailbox: "Posteingang".into(),
            uid_validity,
            uids: uids.to_vec(),
        };
        let matches = store
            .header_only_messages(&account, &[found(42, &[1, 2, 3, 99])], 1)
            .expect("matches");
        assert_eq!(matches.remaining, 2, "the text of uid 2 is already stored");
        assert_eq!(
            matches
                .items
                .iter()
                .map(|item| item.message_id.clone())
                .collect::<Vec<_>>(),
            vec![newest]
        );
        assert_eq!(
            store
                .header_only_messages(&account, &[found(7, &[1, 3])], 10)
                .expect("other generation")
                .remaining,
            0,
            "a changed UIDVALIDITY names other messages"
        );
    }

    #[test]
    fn picks_header_only_mail_by_the_ids_of_the_provider() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        store
            .save_mailboxes(std::slice::from_ref(&mailbox()))
            .expect("mailbox");
        let account = AccountId::parse("personal").expect("account id");
        for (id, received_at_ms, body_requested) in [
            ("old", 1_000, false),
            ("new", 2_000, false),
            ("read", 3_000, true),
        ] {
            let message_id = MessageId::parse(format!("message-{id}")).expect("message id");
            let mut message = summary();
            message.id = message_id.clone();
            message.received_at_ms = received_at_ms;
            store
                .save_remote_message(
                    &message,
                    &MessageBody {
                        message_id: message_id.clone(),
                        plain_text: body_requested.then(|| "Text".to_owned()),
                        sanitized_html: None,
                    },
                    &recipients(message_id.clone()),
                    &RemoteMessageMetadata {
                        identity: RemoteMessageIdentity::ProviderId(format!("AAMk-{id}")),
                        body_requested,
                        body_complete: body_requested,
                        ..remote_metadata(message_id)
                    },
                    &[],
                )
                .expect("message");
        }
        let hits = ["AAMk-old", "AAMk-new", "AAMk-read", "AAMk-unknown"].map(str::to_owned);
        let inbox = mailbox().id.to_string();
        let found = |mailbox_ids: &[String], limit| {
            let matches = store
                .header_only_provider_messages(&account, &hits, mailbox_ids, limit)
                .expect("matches");
            let ids = matches
                .items
                .iter()
                .map(|item| item.message_id.to_string())
                .collect::<Vec<_>>();
            (ids, matches.remaining)
        };
        assert_eq!(found(&[], 1), (vec!["message-new".to_owned()], 2));
        assert_eq!(found(&[inbox], 10).1, 2);
        assert_eq!(found(&["elsewhere".to_owned()], 10), (Vec::new(), 0));
        assert!(
            store
                .has_header_only_provider_messages(&account, &[])
                .expect("all")
        );
        assert!(
            store
                .has_header_only_provider_messages(&account, &[mailbox().id.to_string()])
                .expect("inbox")
        );
        assert!(
            !store
                .has_header_only_provider_messages(&account, &["elsewhere".to_owned()])
                .expect("excluded")
        );
        assert!(
            !store
                .has_header_only_provider_messages(&AccountId::parse("other").unwrap(), &[])
                .expect("other account")
        );
        assert_eq!(
            store
                .offline_body_backlog(&account, None, 10)
                .expect("backlog")
                .remaining,
            2,
            "the offline period covers these accounts too"
        );
    }

    #[test]
    fn keeps_a_downloaded_attachment_as_a_local_copy() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        store
            .save_mailboxes(std::slice::from_ref(&mailbox()))
            .expect("mailbox");
        let account = AccountId::parse("personal").expect("account id");
        let remote_attachment = |id: &str, size_bytes| MessageAttachment {
            id: AttachmentId::parse(id).expect("attachment id"),
            message_id: MessageId::parse("placeholder").expect("message id"),
            file_name: "Bericht.pdf".into(),
            content_type: "application/pdf".into(),
            size_bytes,
            object_key: None,
            remote_section: Some("2".into()),
            transfer_encoding: Some("base64".into()),
        };
        save_header_only(
            &mut store,
            "message-old",
            1,
            1_000,
            &[remote_attachment("attachment.old", 10)],
        );
        save_header_only(
            &mut store,
            "message-new",
            2,
            2_000,
            &[
                remote_attachment("attachment.new", 10),
                remote_attachment("attachment.huge", 900),
            ],
        );

        assert_eq!(
            store
                .offline_attachment_backlog(&account, None, 100, &[], 10)
                .expect("backlog")
                .remaining,
            0,
            "attachments wait for the text of their message"
        );
        store
            .mark_bodies_requested(&[
                MessageId::parse("message-old").expect("message id"),
                MessageId::parse("message-new").expect("message id"),
            ])
            .expect("texts requested");
        let backlog = store
            .offline_attachment_backlog(&account, None, 100, &[], 10)
            .expect("backlog");
        assert_eq!(
            backlog.remaining, 2,
            "the huge attachment stays on the server"
        );
        assert_eq!(backlog.items[0].attachment.id.as_str(), "attachment.new");
        assert_eq!(backlog.items[0].remote.remote_mailbox, "Posteingang");

        let skipped = [AttachmentId::parse("attachment.new").expect("attachment id")];
        let backlog = store
            .offline_attachment_backlog(&account, None, 100, &skipped, 10)
            .expect("backlog without the skipped attachment");
        assert_eq!(backlog.remaining, 1);
        assert_eq!(backlog.items[0].attachment.id.as_str(), "attachment.old");

        assert_eq!(
            store.store_attachment_object(&skipped[0], "attachments/new.bin", 12),
            Ok(true)
        );
        assert_eq!(
            store.store_attachment_object(&skipped[0], "attachments/other.bin", 12),
            Ok(false),
            "a second copy is not recorded"
        );
        assert!(
            store
                .store_attachment_object(&skipped[0], "../outside.bin", 12)
                .is_err()
        );
        let stored = store.attachment(&skipped[0]).expect("attachment");
        assert_eq!(stored.object_key.as_deref(), Some("attachments/new.bin"));
        assert_eq!(stored.size_bytes, 12);
        assert_eq!(
            store
                .offline_attachment_backlog(&account, Some(2_000), 100, &[], 10)
                .expect("backlog")
                .remaining,
            0
        );
    }

    #[test]
    fn persists_the_offline_setting_of_each_account() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("account");
        assert_eq!(store.offline_mail_policies(), Ok(Vec::new()));

        let policy = maicenta_domain::OfflineMailPolicy {
            period: maicenta_domain::OfflineMailPeriod::All,
            attachments: true,
        };
        store
            .save_offline_mail_policy(&account.id, policy)
            .expect("save setting");
        store
            .save_offline_mail_policy(&account.id, policy)
            .expect("save again");
        assert_eq!(
            store.offline_mail_policies(),
            Ok(vec![(account.id.clone(), policy)])
        );
        assert_eq!(
            store.save_offline_mail_policy(
                &AccountId::parse("unknown").expect("account id"),
                policy
            ),
            Err(ApplicationError::NotFound)
        );
    }

    #[test]
    #[ignore = "manual encrypted full-text search benchmark"]
    fn benchmarks_encrypted_full_text_search() {
        const MESSAGE_COUNT: u32 = 5_000;
        const SEARCH_COUNT: u32 = 100;

        let database = TemporaryDatabase::new();
        let mut store =
            SqliteMailStore::open_encrypted(&database.path, &[42; 32]).expect("encrypted profile");
        let mailbox = mailbox();
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("mailbox");

        let indexing_started = Instant::now();
        for index in 0..MESSAGE_COUNT {
            let id = MessageId::parse(format!("benchmark.message.{index}"))
                .expect("benchmark message id");
            let summary = MessageSummary {
                id: id.clone(),
                account_id: mailbox.account_id.clone(),
                mailbox_id: mailbox.id.clone(),
                from: MailAddress::new(
                    format!("sender{index}@example.test"),
                    Some(format!("Benchmark Sender {index}")),
                )
                .expect("sender"),
                subject: format!("Projektbericht Nummer {index}"),
                preview: "Indizierbarer Vorschautext fuer die Leistungsmessung".into(),
                received_at_ms: i64::from(index),
                flags: Vec::new(),
                has_attachments: false,
                size_bytes: None,
            };
            let marker = if index % 100 == 0 {
                " quantennotiz"
            } else {
                ""
            };
            let body = MessageBody {
                message_id: id,
                plain_text: Some(format!(
                    "Verschluesselter Nachrichteninhalt {index}{marker}"
                )),
                sanitized_html: None,
            };
            store.save_message(&summary, &body).expect("message");
        }
        let indexing_elapsed = indexing_started.elapsed();

        let searching_started = Instant::now();
        for _ in 0..SEARCH_COUNT {
            let results = store
                .search_messages(
                    &SearchQuery::parse("quantennot", 0),
                    true,
                    SearchOrder::Relevance,
                    100,
                )
                .expect("full-text search");
            assert_eq!(results.len(), 50);
        }
        let searching_elapsed = searching_started.elapsed();
        eprintln!(
            "encrypted FTS benchmark: indexed {MESSAGE_COUNT} messages in {indexing_elapsed:?}; \
             {SEARCH_COUNT} searches in {searching_elapsed:?} ({:?} average)",
            searching_elapsed / SEARCH_COUNT
        );
    }

    #[test]
    fn upgrades_an_existing_v2_profile_without_losing_workspace_data() {
        let database = TemporaryDatabase::new();
        {
            let mut connection = Connection::open(&database.path).expect("open v2 database");
            apply_migration_v1(&mut connection).expect("migration v1");
            apply_migration_v2(&mut connection).expect("migration v2");
            connection
                .execute(
                    "INSERT INTO tasks (id, title, due_at_ms, completed) \
                     VALUES ('v2.task', 'Aufgabe aus Version 2', NULL, 1)",
                    [],
                )
                .expect("v2 task");
            connection
                .execute(
                    "INSERT INTO contacts (id, display_name, email) \
                     VALUES ('v2.contact', 'Kontakt aus Version 2', 'v2@example.org')",
                    [],
                )
                .expect("v2 contact");
            connection
                .execute(
                    "INSERT INTO calendar_events (id, title, starts_at_ms, ends_at_ms, location) \
                     VALUES ('v2.event', 'Termin aus Version 2', 1785830400000, \
                             1785834000000, 'Besprechungsraum')",
                    [],
                )
                .expect("v2 event");
        }

        let mut store = SqliteMailStore::open(&database.path).expect("upgrade database");
        assert_eq!(
            store.schema_version().expect("schema version"),
            CURRENT_SCHEMA_VERSION
        );
        assert_eq!(
            store.list_calendar_events().expect("v2 events"),
            vec![CalendarEvent {
                id: WorkspaceItemId::parse("v2.event").expect("event id"),
                title: "Termin aus Version 2".into(),
                starts_at_ms: 1_785_830_400_000,
                ends_at_ms: 1_785_834_000_000,
                all_day: false,
                location: Some("Besprechungsraum".into()),
                description: None,
                reminder_minutes_before: None,
                reminder_dismissed_through_ms: None,
                recurrence: None,
                exception_dates: Vec::new(),
                sync: SyncMetadata::local(),
            }]
        );
        let tasks = store.list_tasks().expect("v2 tasks");
        assert_eq!(tasks.len(), 1);
        assert_eq!(tasks[0].status, TaskStatus::Completed);
        assert_eq!(tasks[0].priority, TaskPriority::Normal);
        let contacts = store.list_contacts().expect("v2 contacts");
        assert_eq!(contacts.len(), 1);
        assert_eq!(contacts[0].name, "Kontakt aus Version 2");
        assert_eq!(contacts[0].emails.len(), 1);
        assert_eq!(contacts[0].emails[0].address.address(), "v2@example.org");
        assert_eq!(
            contacts[0].primary_email().expect("primary").display_name(),
            Some("Kontakt aus Version 2")
        );
        store
            .delete_contact(&contacts[0].id)
            .expect("delete migrated contact");
        assert_eq!(store.list_contacts().expect("contacts"), Vec::new());
        assert_eq!(
            store.delete_contact(&contacts[0].id),
            Err(ApplicationError::NotFound)
        );
        assert_eq!(store.pending_mail_mutation_count(), Ok(0));
    }

    #[test]
    fn upgrades_v4_attachment_objects_to_optional_remote_metadata() {
        let database = TemporaryDatabase::new();
        {
            let mut connection = Connection::open(&database.path).expect("open v4 database");
            apply_migration_v1(&mut connection).expect("migration v1");
            apply_migration_v2(&mut connection).expect("migration v2");
            apply_migration_v3(&mut connection).expect("migration v3");
            apply_migration_v4(&mut connection).expect("migration v4");
            connection
                .execute_batch(
                    "
                    INSERT INTO mailboxes (
                        id, account_id, display_name, role, unread_count, total_count
                    ) VALUES ('v4.inbox', 'personal', 'Posteingang', 'inbox', 0, 1);
                    INSERT INTO mailboxes (
                        id, account_id, display_name, role, unread_count, total_count
                    ) VALUES ('v4.drafts', 'personal', 'Entwürfe', 'drafts', 0, 1);
                    INSERT INTO messages (
                        id, account_id, mailbox_id, from_address, subject, preview,
                        received_at_ms, flags, has_attachments
                    ) VALUES (
                        'v4.message', 'personal', 'v4.inbox', 'sender@example.org',
                        'Altbestand', 'Anhang', 1, 0, 1
                    );
                    INSERT INTO messages (
                        id, account_id, mailbox_id, from_address, subject, preview,
                        received_at_ms, flags, has_attachments
                    ) VALUES (
                        'local.v4-draft', 'personal', 'v4.drafts', 'sender@example.org',
                        'Alter Entwurf', 'Entwurf', 2, 8, 0
                    );
                    INSERT INTO message_attachments (
                        id, message_id, file_name, content_type, size_bytes, object_key
                    ) VALUES (
                        'attachment.v4', 'v4.message', 'alt.pdf', 'application/pdf',
                        123, 'attachments/attachment.v4.bin'
                    );
                    INSERT INTO remote_messages (
                        message_id, account_id, remote_mailbox, uid_validity, remote_uid
                    ) VALUES (
                        'v4.message', 'personal', 'Posteingang', 42, 7
                    );
                    ",
                )
                .expect("insert v4 attachment");
        }

        let store = SqliteMailStore::open(&database.path).expect("upgrade database");
        let stored = store
            .attachment(&AttachmentId::parse("attachment.v4").expect("attachment id"))
            .expect("migrated attachment");
        assert_eq!(
            stored.object_key.as_deref(),
            Some("attachments/attachment.v4.bin")
        );
        assert_eq!(stored.remote_section, None);
        assert_eq!(stored.transfer_encoding, None);
        assert!(
            store
                .remote_message_metadata(&MessageId::parse("v4.message").expect("message id"))
                .expect("migrated remote identity")
                .body_complete
        );
        let migrated_draft = store
            .local_draft_metadata(
                &MessageId::parse("local.v4-draft").expect("local draft message id"),
            )
            .expect("migrated local draft")
            .expect("editable metadata");
        assert!(
            migrated_draft.to.is_empty(),
            "migrated draft has no recipients"
        );
        assert!(
            migrated_draft.editor_delta_json.is_empty(),
            "migrated draft has no editor delta"
        );
    }

    #[test]
    fn persists_and_loads_complete_mail_data() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let mailbox = mailbox();
        let summary = summary();
        let body = MessageBody {
            message_id: summary.id.clone(),
            plain_text: Some("Hallo Anna".into()),
            sanitized_html: None,
        };

        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("save mailbox");
        store
            .save_summaries(std::slice::from_ref(&summary))
            .expect("save summary");
        store.save_body(&body).expect("save body");

        assert_eq!(
            store
                .list_mailboxes(&mailbox.account_id)
                .expect("load mailboxes"),
            vec![mailbox]
        );
        assert_eq!(
            store
                .list_messages(&summary.mailbox_id, 20)
                .expect("load summaries"),
            vec![summary.clone()]
        );
        assert_eq!(store.message_body(&summary.id).expect("load body"), body);
    }

    #[test]
    fn data_survives_closing_and_reopening_database_file() {
        let database = TemporaryDatabase::new();
        let mailbox = mailbox();

        {
            let mut store = SqliteMailStore::open(&database.path).expect("open database");
            store
                .save_mailboxes(std::slice::from_ref(&mailbox))
                .expect("save mailbox");
        }

        let reopened = SqliteMailStore::open(&database.path).expect("reopen database");
        assert_eq!(
            reopened
                .list_mailboxes(&mailbox.account_id)
                .expect("load mailboxes"),
            vec![mailbox]
        );
    }

    #[test]
    fn coordinates_operations_across_connections_to_the_same_profile() {
        let database = TemporaryDatabase::new();
        let first = SqliteMailStore::open(&database.path).expect("first connection");
        let second = SqliteMailStore::open(&database.path).expect("second connection");
        let first_operation = first.connection().expect("first operation");
        let (sender, receiver) = mpsc::channel();

        let worker = thread::spawn(move || {
            let result = second.schema_version();
            sender.send(result).expect("send result");
        });
        assert!(matches!(
            receiver.recv_timeout(Duration::from_millis(100)),
            Err(mpsc::RecvTimeoutError::Timeout)
        ));

        drop(first_operation);
        assert_eq!(
            receiver
                .recv_timeout(Duration::from_secs(1))
                .expect("coordinated operation"),
            Ok(CURRENT_SCHEMA_VERSION)
        );
        worker.join().expect("worker");
    }

    #[test]
    fn upsert_replaces_mutable_message_fields() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        store.save_mailboxes(&[mailbox()]).expect("save mailbox");

        let mut message = summary();
        store
            .save_summaries(&[message.clone()])
            .expect("save summary");
        message.subject = "Aktualisierte Planung".into();
        message.flags.push(MessageFlag::Seen);
        store
            .save_summaries(&[message.clone()])
            .expect("update summary");

        let loaded = store
            .list_messages(&message.mailbox_id, 20)
            .expect("load summary");
        assert_eq!(loaded.len(), 1);
        assert_eq!(loaded[0].subject, message.subject);
        assert!(loaded[0].flags.contains(&MessageFlag::Seen));
        assert!(loaded[0].flags.contains(&MessageFlag::Flagged));
    }

    #[test]
    fn reports_missing_message_body() {
        let store = SqliteMailStore::open_in_memory().expect("open database");
        let missing = MessageId::parse("missing").expect("valid id");

        assert_eq!(
            store.message_body(&missing),
            Err(ApplicationError::NotFound)
        );
    }

    #[test]
    fn persists_message_and_mailbox_mutations_transactionally() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let inbox = mailbox();
        let archive = archive_mailbox();
        let message = summary();
        store
            .save_mailboxes(&[inbox.clone(), archive.clone()])
            .expect("save mailboxes");
        store
            .save_summaries(std::slice::from_ref(&message))
            .expect("save message");

        store
            .update_message_state(&message.id, &archive.id, false, false)
            .expect("move and update flags");
        let archived = store.list_messages(&archive.id, 20).expect("load archive");
        assert_eq!(archived.len(), 1);
        assert!(archived[0].flags.contains(&MessageFlag::Seen));
        assert!(!archived[0].flags.contains(&MessageFlag::Flagged));

        let mailboxes = store
            .list_mailboxes(&inbox.account_id)
            .expect("load counts");
        let stored_inbox = mailboxes
            .iter()
            .find(|mailbox| mailbox.id == inbox.id)
            .expect("inbox");
        let stored_archive = mailboxes
            .iter()
            .find(|mailbox| mailbox.id == archive.id)
            .expect("archive");
        assert_eq!(
            (stored_inbox.total_count, stored_inbox.unread_count),
            (0, 0)
        );
        assert_eq!(
            (stored_archive.total_count, stored_archive.unread_count),
            (1, 0)
        );

        store
            .rename_mailbox(&archive.id, "Später")
            .expect("rename archive");
        store
            .delete_mailbox(&archive.id, &inbox.id)
            .expect("delete archive");
        assert_eq!(
            store
                .list_messages(&inbox.id, 20)
                .expect("load inbox")
                .len(),
            1
        );
        assert!(
            store
                .list_mailboxes(&inbox.account_id)
                .expect("load mailboxes")
                .iter()
                .all(|mailbox| mailbox.id != archive.id)
        );
    }

    #[test]
    fn stores_mail_rules_and_the_mail_they_handled() {
        use maicenta_application::MailRuleStore;
        use maicenta_domain::{MailRule, RuleAction, RuleCondition, RuleField, TextMatch};

        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let account = mail_account();
        store.save_mail_account(&account).expect("save account");
        let rules = vec![
            MailRule {
                id: "rule.invoices".into(),
                name: "Rechnungen".into(),
                enabled: true,
                account_id: Some(account.id.as_str().to_owned()),
                conditions: vec![
                    RuleCondition::Text {
                        field: RuleField::Subject,
                        matching: TextMatch::Word,
                        values: vec!["Rechnung".into(), "Beleg".into()],
                    },
                    RuleCondition::HasAttachment,
                ],
                exceptions: vec![RuleCondition::LargerThanKb(5_000)],
                actions: vec![
                    RuleAction::MoveTo("work.invoices".into()),
                    RuleAction::MarkRead,
                ],
                stop_processing: true,
                created_at_ms: 1_785_000_000_000,
            },
            MailRule {
                id: "rule.newsletter".into(),
                name: "Newsletter".into(),
                enabled: false,
                account_id: None,
                conditions: vec![RuleCondition::Text {
                    field: RuleField::Sender,
                    matching: TextMatch::Contains,
                    values: vec!["newsletter@".into()],
                }],
                exceptions: vec![RuleCondition::SentOnlyToMe],
                actions: vec![
                    RuleAction::ForwardTo(vec!["archiv@example.org".into()]),
                    RuleAction::Delete,
                ],
                stop_processing: false,
                created_at_ms: 1_785_000_000_001,
            },
        ];
        store.save_mail_rules(&rules).expect("save rules");
        assert_eq!(store.mail_rules().expect("load rules"), rules);

        let reordered = vec![rules[1].clone(), rules[0].clone()];
        store.save_mail_rules(&reordered).expect("reorder rules");
        assert_eq!(store.mail_rules().expect("load rules"), reordered);

        let mut invalid = rules[0].clone();
        invalid.actions.clear();
        assert!(store.save_mail_rules(&[invalid]).is_err());
        assert_eq!(store.mail_rules().expect("unchanged"), reordered);

        let inbox = mailbox();
        let archive = archive_mailbox();
        store
            .save_mailboxes(&[inbox.clone(), archive.clone()])
            .expect("save mailboxes");
        let mut old = summary();
        old.id = MessageId::parse("message-old").expect("id");
        old.received_at_ms = 1_000;
        let mut filed = summary();
        filed.id = MessageId::parse("message-filed").expect("id");
        filed.mailbox_id = archive.id.clone();
        let fresh = summary();
        for message in [&old, &filed, &fresh] {
            let body = MessageBody {
                message_id: message.id.clone(),
                plain_text: Some("Text".into()),
                sanitized_html: None,
            };
            store.save_message(message, &body).expect("save message");
        }
        let unhandled = |store: &SqliteMailStore| {
            store
                .unhandled_inbox_messages(&inbox.account_id, 2_000, 10)
                .expect("list unhandled")
        };
        assert_eq!(unhandled(&store), vec![fresh.id.clone()]);
        assert_eq!(
            store
                .mailbox_message_ids(&inbox.id, 10)
                .expect("list mailbox"),
            vec![fresh.id.clone(), old.id.clone()]
        );
        store
            .mark_handled_by_rules(&[fresh.id.clone(), MessageId::parse("gone").expect("id")])
            .expect("mark handled");
        assert_eq!(unhandled(&store), Vec::<MessageId>::new());

        store
            .delete_mail_account(&account.id)
            .expect("delete account");
        assert_eq!(
            store.mail_rules().expect("load rules"),
            vec![rules[1].clone()],
            "rules of a removed account go with it"
        );
    }

    #[test]
    fn server_changes_to_single_messages_keep_folder_counts() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let inbox = mailbox();
        let archive = archive_mailbox();
        store
            .save_mailboxes(&[inbox.clone(), archive.clone()])
            .expect("save mailboxes");
        let counts = |store: &SqliteMailStore| {
            store
                .list_mailboxes(&inbox.account_id)
                .expect("mailboxes")
                .into_iter()
                .map(|mailbox| {
                    (
                        mailbox.id.as_str().to_owned(),
                        mailbox.unread_count,
                        mailbox.total_count,
                    )
                })
                .collect::<Vec<_>>()
        };
        let mut message = summary();
        message.has_attachments = false;
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Synthetic body".into()),
            sanitized_html: None,
        };
        let save = |store: &mut SqliteMailStore, message: &MessageSummary| {
            store
                .save_remote_message(
                    message,
                    &body,
                    &recipients(message.id.clone()),
                    &remote_metadata(message.id.clone()),
                    &[],
                )
                .expect("save server message");
        };
        save(&mut store, &message);
        assert_eq!(
            counts(&store),
            vec![("inbox".into(), 1, 1), ("archive".into(), 0, 0)]
        );

        store
            .update_remote_message_flags(&message.id, &[MessageFlag::Seen])
            .expect("read on the server");
        assert_eq!(
            counts(&store),
            vec![("inbox".into(), 0, 1), ("archive".into(), 0, 0)]
        );
        // The same flags again change nothing.
        store
            .update_remote_message_flags(&message.id, &[MessageFlag::Seen])
            .expect("unchanged flags");
        assert_eq!(
            counts(&store),
            vec![("inbox".into(), 0, 1), ("archive".into(), 0, 0)]
        );

        // Moved on the server: both folders are recounted.
        message.mailbox_id = archive.id.clone();
        message.flags = Vec::new();
        save(&mut store, &message);
        assert_eq!(
            counts(&store),
            vec![("inbox".into(), 0, 0), ("archive".into(), 1, 1)]
        );

        assert_eq!(
            store.update_remote_message_flags(
                &MessageId::parse("unknown").expect("message id"),
                &[MessageFlag::Seen]
            ),
            Err(ApplicationError::NotFound)
        );
    }

    #[test]
    fn persists_and_replaces_attachment_metadata_transactionally() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let inbox = mailbox();
        let mut message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Attachment body".into()),
            sanitized_html: None,
        };
        let attachment = attachment(message.id.clone());
        store
            .save_mailboxes(std::slice::from_ref(&inbox))
            .expect("save mailbox");
        store
            .save_message_with_attachments(&message, &body, std::slice::from_ref(&attachment))
            .expect("save attachment metadata");

        assert_eq!(
            store.list_attachments(&message.id).expect("attachments"),
            vec![attachment.clone()]
        );
        assert_eq!(
            store.attachment(&attachment.id).expect("attachment"),
            attachment
        );

        message.has_attachments = false;
        store
            .save_message_with_attachments(&message, &body, &[])
            .expect("remove attachment metadata");
        assert!(
            store
                .list_attachments(&message.id)
                .expect("attachments")
                .is_empty(),
            "attachment metadata should be removed"
        );

        message.has_attachments = true;
        let remote_attachment = MessageAttachment {
            id: AttachmentId::parse("attachment.remote.test").expect("attachment id"),
            message_id: message.id.clone(),
            file_name: "server.pdf".into(),
            content_type: "application/pdf".into(),
            size_bytes: 123,
            object_key: None,
            remote_section: Some("TEXT".into()),
            transfer_encoding: Some("base64".into()),
        };
        let metadata = remote_metadata(message.id.clone());
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message.id.clone()),
                &metadata,
                std::slice::from_ref(&remote_attachment),
            )
            .expect("save server attachment metadata");
        assert_eq!(
            store.list_attachments(&message.id).expect("attachments"),
            vec![remote_attachment.clone()]
        );
        assert_eq!(
            store
                .remote_message_metadata(&message.id)
                .expect("remote identity"),
            metadata
        );
        assert_remote_reconciliation(&mut store, &message, &metadata, remote_attachment);
    }

    #[test]
    fn remote_mutations_are_compacted_and_survive_reopening() {
        let database = TemporaryDatabase::new();
        let inbox = mailbox();
        let archive = archive_mailbox();
        let message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Persisted remote message".into()),
            sanitized_html: None,
        };

        {
            let mut store = SqliteMailStore::open(&database.path).expect("open database");
            store
                .save_mailboxes(&[inbox.clone(), archive.clone()])
                .expect("save mailboxes");
            store
                .save_remote_message(
                    &message,
                    &body,
                    &recipients(message.id.clone()),
                    &remote_metadata(message.id.clone()),
                    &[],
                )
                .expect("save remote message");
            assert_eq!(
                store
                    .update_message_state(&message.id, &archive.id, false, false)
                    .expect("queue first mutation"),
                1
            );
            assert_eq!(
                store
                    .update_message_state(&message.id, &inbox.id, true, true)
                    .expect("compact mutation"),
                1
            );
        }

        let mut reopened = SqliteMailStore::open(&database.path).expect("reopen database");
        let pending = reopened
            .pending_mail_mutations(&inbox.account_id)
            .expect("pending mutations");
        assert_eq!(pending.len(), 1);
        assert_eq!(pending[0].message_id, message.id);
        assert_eq!(pending[0].source_mailbox, "Posteingang");
        assert_eq!(pending[0].target_mailbox, None);
        assert!(!pending[0].seen);
        assert!(pending[0].flagged);

        reopened
            .complete_mail_mutation(&message.id, false)
            .expect("complete mutation");
        assert_eq!(reopened.pending_mail_mutation_count(), Ok(0));
        assert_eq!(
            reopened.message_body(&message.id).expect("message remains"),
            body
        );
    }

    #[test]
    fn completing_a_remote_move_removes_the_stale_local_identity() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let inbox = mailbox();
        let archive = archive_mailbox();
        let message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Moved message".into()),
            sanitized_html: None,
        };
        store
            .save_mailboxes(&[inbox.clone(), archive.clone()])
            .expect("save mailboxes");
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message.id.clone()),
                &remote_metadata(message.id.clone()),
                &[],
            )
            .expect("save remote message");
        store
            .update_message_state(&message.id, &archive.id, false, false)
            .expect("queue move");

        store
            .complete_mail_mutation(&message.id, true)
            .expect("complete move");

        assert_eq!(store.pending_mail_mutation_count(), Ok(0));
        assert_eq!(
            store.message_body(&message.id),
            Err(ApplicationError::NotFound)
        );
        assert!(
            store
                .list_messages(&archive.id, 20)
                .expect("archive")
                .is_empty(),
            "archive should be empty"
        );
    }

    /// Saves one inbox message and queues its move into the archive.
    fn queued_move(store: &mut SqliteMailStore) -> (MessageSummary, MessageBody, Mailbox) {
        let inbox = mailbox();
        let archive = archive_mailbox();
        let message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Moved message".into()),
            sanitized_html: None,
        };
        store
            .save_mailboxes(&[inbox, archive.clone()])
            .expect("save mailboxes");
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message.id.clone()),
                &remote_metadata(message.id.clone()),
                &[],
            )
            .expect("save remote message");
        store
            .update_message_state(&message.id, &archive.id, false, false)
            .expect("queue move");
        (message, body, archive)
    }

    #[test]
    fn a_relocated_move_keeps_the_local_copy() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let (message, body, archive) = queued_move(&mut store);
        let moved = RemoteMessageIdentity::ImapUid {
            uid_validity: 9,
            uid: 31,
        };

        assert_eq!(
            store.relocate_moved_message(&message.id, "Archiv", &moved),
            Ok(true)
        );

        assert_eq!(store.pending_mail_mutation_count(), Ok(0));
        assert_eq!(store.message_body(&message.id), Ok(body));
        let metadata = store
            .remote_message_metadata(&message.id)
            .expect("remote identity");
        assert_eq!(metadata.remote_mailbox, "Archiv");
        assert_eq!(metadata.identity, moved);
        assert_eq!(
            store.list_messages(&archive.id, 20).expect("archive").len(),
            1
        );
    }

    #[test]
    fn a_move_queued_during_relocation_stays_queued() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let (message, _, _) = queued_move(&mut store);
        let inbox = mailbox();
        // The user moved the message back while the first move was applied.
        store
            .update_message_state(&message.id, &inbox.id, false, false)
            .expect("queue move back");
        let moved = RemoteMessageIdentity::ImapUid {
            uid_validity: 9,
            uid: 31,
        };

        assert_eq!(
            store.relocate_moved_message(&message.id, "Archiv", &moved),
            Ok(true)
        );

        let pending = store
            .pending_mail_mutations(&inbox.account_id)
            .expect("pending mutations");
        assert_eq!(pending.len(), 1);
        assert_eq!(pending[0].source_mailbox, "Archiv");
        assert_eq!(pending[0].target_mailbox.as_deref(), Some("Posteingang"));
        assert_eq!(pending[0].identity, moved);
    }

    #[test]
    fn relocation_refuses_an_identity_another_message_has() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let (message, _, _) = queued_move(&mut store);
        let mut other = summary();
        other.id = MessageId::parse("personal.archived").expect("valid id");
        other.mailbox_id = archive_mailbox().id;
        let mut other_metadata = remote_metadata(other.id.clone());
        other_metadata.remote_mailbox = "Archiv".into();
        other_metadata.identity = RemoteMessageIdentity::ImapUid {
            uid_validity: 9,
            uid: 31,
        };
        store
            .save_remote_message(
                &other,
                &MessageBody {
                    message_id: other.id.clone(),
                    plain_text: Some("Already synchronized".into()),
                    sanitized_html: None,
                },
                &recipients(other.id.clone()),
                &other_metadata,
                &[],
            )
            .expect("save synchronized copy");

        assert_eq!(
            store.relocate_moved_message(&message.id, "Archiv", &other_metadata.identity),
            Ok(false)
        );
        assert_eq!(store.pending_mail_mutation_count(), Ok(1));
    }

    #[test]
    fn moving_a_message_between_accounts_is_rejected() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let inbox = mailbox();
        let other_mailbox = Mailbox {
            id: MailboxId::parse("other.archive").expect("mailbox id"),
            account_id: AccountId::parse("other").expect("account id"),
            display_name: "Archive".into(),
            remote_name: None,
            role: MailboxRole::Archive,
            unread_count: 0,
            total_count: 0,
        };
        let message = summary();
        store
            .save_mailboxes(&[inbox.clone(), other_mailbox.clone()])
            .expect("save mailboxes");
        store
            .save_summaries(std::slice::from_ref(&message))
            .expect("save message");

        let result = store.update_message_state(&message.id, &other_mailbox.id, false, false);
        assert!(matches!(result, Err(ApplicationError::Storage(_))));
        assert_eq!(store.list_messages(&inbox.id, 20).expect("inbox").len(), 1);
    }

    #[test]
    fn persists_spaces_and_the_active_space() {
        let database = TemporaryDatabase::new();
        let work = WorkspaceSpace {
            id: "space.work".into(),
            name: " Arbeit ".into(),
            color: 2,
            account_ids: vec!["account.work".into(), "dav.work".into()],
        };
        let private = WorkspaceSpace {
            id: "space.private".into(),
            name: "Privat & Wohnungen".into(),
            color: 0,
            account_ids: vec!["personal".into()],
        };
        {
            let mut store = SqliteMailStore::open(&database.path).expect("database");
            assert_eq!(store.spaces(), Ok(Vec::new()));
            assert_eq!(store.active_space_id(), Ok(None));
            store
                .save_spaces(&[work.clone(), private.clone()])
                .expect("spaces");
            store
                .save_active_space_id(Some("space.work"))
                .expect("active space");
        }

        let mut reopened = SqliteMailStore::open(&database.path).expect("reopen database");
        let stored = reopened.spaces().expect("stored spaces");
        assert_eq!(stored.len(), 2);
        assert_eq!(stored[0].name, "Arbeit", "names are stored trimmed");
        assert_eq!(stored[0].account_ids, work.account_ids);
        assert_eq!(stored[1], private);
        assert_eq!(reopened.active_space_id(), Ok(Some("space.work".into())));

        let mut broken = private.clone();
        broken.name = "Zeile\numbruch".into();
        assert!(reopened.save_spaces(&[broken]).is_err());
        reopened.save_active_space_id(None).expect("show all");
        assert_eq!(reopened.active_space_id(), Ok(None));
        reopened.save_spaces(&[]).expect("remove all spaces");
        assert_eq!(reopened.spaces(), Ok(Vec::new()));
    }

    #[test]
    fn persists_ordered_and_explicitly_empty_favorite_mailboxes() {
        let database = TemporaryDatabase::new();
        let inbox = mailbox();
        let archive = archive_mailbox();
        {
            let mut store = SqliteMailStore::open(&database.path).expect("database");
            store
                .save_mailboxes(&[inbox.clone(), archive.clone()])
                .expect("mailboxes");
            assert_eq!(store.favorite_mailbox_ids(), Ok(None));
            store
                .save_favorite_mailbox_ids(&[archive.id.clone(), inbox.id.clone()])
                .expect("favorites");
        }

        let mut reopened = SqliteMailStore::open(&database.path).expect("reopen database");
        assert_eq!(
            reopened.favorite_mailbox_ids(),
            Ok(Some(vec![archive.id, inbox.id]))
        );
        reopened
            .save_favorite_mailbox_ids(&[])
            .expect("empty favorites");
        assert_eq!(reopened.favorite_mailbox_ids(), Ok(Some(Vec::new())));
        assert_eq!(
            reopened.save_favorite_mailbox_ids(&[
                MailboxId::parse("missing.folder").expect("mailbox id")
            ]),
            Err(ApplicationError::NotFound)
        );
    }

    #[test]
    fn persists_collapsed_mailboxes_inside_workspace_preferences() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        assert_eq!(store.collapsed_mailbox_ids(), Ok(Vec::new()));
        let inbox = MailboxId::parse("work.inbox").expect("id");
        let sync = MailboxId::parse("work.sync").expect("id");
        store
            .save_collapsed_mailbox_ids(&[inbox.clone(), sync.clone()])
            .expect("save collapsed");
        assert_eq!(
            store.collapsed_mailbox_ids(),
            Ok(vec![inbox.clone(), sync.clone()])
        );
        assert!(
            store
                .save_collapsed_mailbox_ids(&[inbox.clone(), inbox.clone()])
                .is_err()
        );
        store
            .save_collapsed_mailbox_ids(&[])
            .expect("clear collapsed");
        assert_eq!(store.collapsed_mailbox_ids(), Ok(Vec::new()));
    }

    #[test]
    fn persists_the_folder_order_inside_workspace_preferences() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        assert_eq!(store.mailbox_order_ids(), Ok(Vec::new()));
        let sent = MailboxId::parse("work.sent").expect("id");
        let projects = MailboxId::parse("work.projects").expect("id");
        store
            .save_mailbox_order_ids(&[projects.clone(), sent.clone()])
            .expect("save order");
        assert_eq!(
            store.mailbox_order_ids(),
            Ok(vec![projects.clone(), sent.clone()])
        );
        assert!(
            store
                .save_mailbox_order_ids(&[sent.clone(), sent.clone()])
                .is_err()
        );
        store.save_mailbox_order_ids(&[]).expect("clear order");
        assert_eq!(store.mailbox_order_ids(), Ok(Vec::new()));
    }

    #[test]
    fn lists_accounts_in_the_order_the_user_chose() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        for name in ["Anna", "Bert", "Cora", "Dora"] {
            let mut account = mail_account();
            account.id = AccountId::parse(name.to_lowercase()).expect("id");
            account.display_name = name.into();
            store.save_mail_account(&account).expect("account");
        }
        let names = |store: &SqliteMailStore| {
            store
                .list_mail_accounts()
                .expect("accounts")
                .into_iter()
                .map(|account| account.display_name)
                .collect::<Vec<_>>()
        };
        assert_eq!(store.account_order_ids(), Ok(Vec::new()));
        assert_eq!(names(&store), ["Anna", "Bert", "Cora", "Dora"]);

        let id = |value: &str| AccountId::parse(value).expect("id");
        let order = [id("dora"), id("personal"), id("removed"), id("bert")];
        store.save_account_order_ids(&order).expect("save order");
        assert_eq!(store.account_order_ids(), Ok(order.to_vec()));
        assert_eq!(names(&store), ["Dora", "Bert", "Anna", "Cora"]);

        assert!(
            store
                .save_account_order_ids(&[id("bert"), id("bert")])
                .is_err()
        );
        store.save_account_order_ids(&[]).expect("clear order");
        assert_eq!(names(&store), ["Anna", "Bert", "Cora", "Dora"]);
    }

    #[test]
    fn lists_cached_attachments_of_one_account_at_once() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mailbox = mailbox();
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("mailbox");
        let message = summary();
        let body = MessageBody {
            message_id: message.id.clone(),
            plain_text: Some("Anhang im Test".into()),
            sanitized_html: None,
        };
        let stored_attachment = attachment(message.id.clone());
        store
            .save_remote_message(
                &message,
                &body,
                &recipients(message.id.clone()),
                &remote_metadata(message.id.clone()),
                std::slice::from_ref(&stored_attachment),
            )
            .expect("cached message");

        assert_eq!(
            store
                .list_account_attachments(&mailbox.account_id)
                .expect("account attachments"),
            vec![stored_attachment]
        );
        assert!(
            store
                .list_account_attachments(&AccountId::parse("other").expect("id"))
                .expect("other account")
                .is_empty(),
            "other account has no attachments"
        );
    }

    #[test]
    fn refuses_a_profile_from_a_newer_version_without_changing_it() {
        let database = TemporaryDatabase::new();
        let newer = CURRENT_SCHEMA_VERSION + 1;
        {
            let connection = Connection::open(&database.path).expect("open database");
            connection
                .execute_batch(&format!("PRAGMA user_version = {newer};"))
                .expect("mark as newer");
        }

        let error = SqliteMailStore::open(&database.path)
            .err()
            .expect("newer profile is refused");
        assert_eq!(
            error,
            ApplicationError::ProfileNewerThanApp {
                profile_schema: newer,
                supported_schema: CURRENT_SCHEMA_VERSION,
            }
        );
        assert_eq!(
            error.to_string(),
            format!(
                "profile schema {newer} was written by a newer MAICENTA version; \
                 this version supports up to schema {CURRENT_SCHEMA_VERSION}"
            )
        );

        let connection = Connection::open(&database.path).expect("reopen database");
        let version: u32 = connection
            .query_row("PRAGMA user_version", [], |row| row.get(0))
            .expect("user version");
        assert_eq!(version, newer);
    }

    #[test]
    fn keeps_the_ai_access_settings_and_log_apart() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        assert_eq!(store.ai_access_settings(), Ok(None));
        assert_eq!(store.ai_access_log(), Ok(None));
        store
            .save_ai_access_settings(r#"{"enabled":true}"#)
            .expect("settings");
        store.save_ai_access_log("[]").expect("log");
        assert_eq!(
            store.ai_access_settings(),
            Ok(Some(r#"{"enabled":true}"#.into()))
        );
        assert_eq!(store.ai_access_log(), Ok(Some("[]".into())));
        assert!(
            store
                .save_ai_access_log(&"x".repeat(MAX_PREFERENCE_CHARS + 1))
                .is_err()
        );
    }

    #[test]
    fn keeps_recipient_suggestions_and_lists_the_recipients_of_sent_mail() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        assert_eq!(store.recipient_suggestions(), Ok(None));
        store
            .save_recipient_suggestions("anna@example.org")
            .expect("suggestions");
        assert_eq!(
            store.recipient_suggestions(),
            Ok(Some("anna@example.org".into()))
        );
        assert!(
            store
                .save_recipient_suggestions(&"x".repeat(MAX_PREFERENCE_CHARS + 1))
                .is_err()
        );

        let account = mail_account();
        store.save_mail_account(&account).expect("account");
        let mailbox = |id: &str, role| Mailbox {
            id: MailboxId::parse(id).expect("mailbox id"),
            account_id: account.id.clone(),
            display_name: id.into(),
            remote_name: None,
            role,
            unread_count: 0,
            total_count: 0,
        };
        store
            .save_mailboxes(&[
                mailbox("work.inbox", MailboxRole::Inbox),
                mailbox("work.sent", MailboxRole::Sent),
            ])
            .expect("mailboxes");
        for (id, mailbox_id, received_at_ms, to) in [
            ("sent-old", "work.sent", 1_000, "Anna <anna@example.org>"),
            ("sent-new", "work.sent", 2_000, "ben@example.org"),
            ("received", "work.inbox", 3_000, "me@example.org"),
        ] {
            let mut message = summary();
            message.id = MessageId::parse(id).expect("message id");
            message.account_id = account.id.clone();
            message.mailbox_id = MailboxId::parse(mailbox_id).expect("mailbox id");
            message.received_at_ms = received_at_ms;
            message.has_attachments = false;
            let body = MessageBody {
                message_id: message.id.clone(),
                plain_text: Some("Text".into()),
                sanitized_html: None,
            };
            let recipients = MessageRecipients {
                message_id: message.id.clone(),
                to: to.into(),
                cc: if id == "sent-new" {
                    "cara@example.org".into()
                } else {
                    String::new()
                },
                bcc: String::new(),
            };
            store
                .save_local_message(&message, &body, &recipients, &[], None)
                .expect("message");
        }

        let sent = store.sent_recipient_lists(10).expect("sent recipients");
        assert_eq!(
            sent,
            vec![
                SentRecipients {
                    recipients: "ben@example.org, cara@example.org, ".into(),
                    sent_at_ms: 2_000,
                },
                SentRecipients {
                    recipients: "Anna <anna@example.org>, , ".into(),
                    sent_at_ms: 1_000,
                },
            ]
        );
        assert_eq!(store.sent_recipient_lists(1).expect("newest").len(), 1);
    }

    #[test]
    fn persists_dark_mode_inside_workspace_preferences() {
        let database = TemporaryDatabase::new();
        {
            let mut store = SqliteMailStore::open(&database.path).expect("database");
            assert_eq!(store.dark_mode_enabled(), Ok(false));
            store.save_dark_mode_enabled(true).expect("dark mode");
        }

        let mut reopened = SqliteMailStore::open(&database.path).expect("reopen database");
        assert_eq!(reopened.dark_mode_enabled(), Ok(true));
        reopened.save_dark_mode_enabled(false).expect("light mode");
        assert_eq!(reopened.dark_mode_enabled(), Ok(false));
    }

    #[test]
    #[allow(clippy::too_many_lines)]
    fn persists_workspace_items_and_account_configuration_across_restarts() {
        let database = TemporaryDatabase::new();
        let event = CalendarEvent {
            id: WorkspaceItemId::parse("local.event.persisted").expect("event id"),
            title: "Persistenter Termin".into(),
            starts_at_ms: 1_785_830_400_000,
            ends_at_ms: 1_785_834_000_000,
            all_day: false,
            location: Some("Lokal".into()),
            description: Some("Agenda folgt".into()),
            reminder_minutes_before: Some(15),
            reminder_dismissed_through_ms: Some(1_785_830_400_000),
            recurrence: Some(Recurrence {
                frequency: RecurrenceFrequency::Weekly,
                interval: 2,
                weekdays: vec![1, 3],
                until_ms: Some(1_800_000_000_000),
                count: None,
            }),
            exception_dates: vec!["2026-08-17".into()],
            sync: SyncMetadata::local(),
        };
        let task = TaskItem {
            id: WorkspaceItemId::parse("local.task.persisted").expect("task id"),
            title: "Persistente Aufgabe".into(),
            description: Some("Mit Notizen".into()),
            starts_at_ms: Some(1_785_830_400_000),
            due_at_ms: Some(1_785_916_800_000),
            status: TaskStatus::Completed,
            priority: TaskPriority::High,
            reminder_at_ms: Some(1_785_900_000_000),
            reminder_dismissed: false,
            completed_at_ms: Some(1_785_910_000_000),
            categories: Some(vec!["Haus, Hof".into(), "Größeres".into()]),
            sync: SyncMetadata::local(),
        };
        let contact = Contact {
            id: WorkspaceItemId::parse("local.contact.persisted").expect("contact id"),
            name: "Testkontakt".into(),
            company: Some("Beispiel GmbH".into()),
            job_title: Some("Leitung".into()),
            emails: vec![
                ContactEmail {
                    label: ContactLabel::Work,
                    address: MailAddress::new("contact@example.org", None).expect("work"),
                },
                ContactEmail {
                    label: ContactLabel::Home,
                    address: MailAddress::new("privat@example.org", None).expect("home"),
                },
            ],
            phones: vec![ContactPhone {
                label: ContactLabel::Mobile,
                number: "+49 170 1234567".into(),
            }],
            addresses: vec![PostalAddress {
                label: ContactLabel::Work,
                street: "Musterstraße 1".into(),
                postal_code: "12345".into(),
                city: "Berlin".into(),
                country: "Deutschland".into(),
            }],
            birthday: Some("1980-05-17".into()),
            website: Some("https://example.org".into()),
            notes: Some("Kennt das Projekt".into()),
            sync: SyncMetadata::local(),
        };
        let account = mail_account();

        {
            let mut store = SqliteMailStore::open(&database.path).expect("open database");
            store.save_calendar_event(&event).expect("save event");
            store.save_task(&task).expect("save task");
            store.save_contact(&contact).expect("save contact");
            store
                .save_mail_account(&account)
                .expect("save mail account");
            store
                .update_account_last_sync(&account.id, 1_785_830_400_000)
                .expect("update sync time");
        }

        let reopened = SqliteMailStore::open(&database.path).expect("reopen database");
        assert!(
            reopened
                .list_calendar_events()
                .expect("events")
                .contains(&event)
        );
        assert!(reopened.list_tasks().expect("tasks").contains(&task));
        assert!(
            reopened
                .list_contacts()
                .expect("contacts")
                .contains(&contact)
        );
        let stored_account = reopened
            .list_mail_accounts()
            .expect("accounts")
            .into_iter()
            .find(|stored| stored.id == account.id)
            .expect("stored account");
        assert_eq!(stored_account.display_name, account.display_name);
        assert_eq!(stored_account.last_sync_at_ms, Some(1_785_830_400_000));
    }

    #[test]
    fn keyed_search_index_survives_the_migration_and_deletions() {
        let path = TemporaryDatabase::new();
        let mut store = SqliteMailStore::open(&path.path).expect("open database");
        let account = mail_account();
        let mailbox = Mailbox {
            id: MailboxId::parse("work-account.inbox").expect("mailbox id"),
            account_id: account.id.clone(),
            display_name: "Posteingang".into(),
            remote_name: None,
            role: MailboxRole::Inbox,
            unread_count: 0,
            total_count: 0,
        };
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(std::slice::from_ref(&mailbox))
            .expect("save mailbox");
        let mut ids = Vec::new();
        for (index, word) in ["alpha", "bravo"].into_iter().enumerate() {
            let id = MessageId::parse(format!("work-account.message.{index}")).expect("id");
            store
                .save_message(
                    &MessageSummary {
                        id: id.clone(),
                        account_id: account.id.clone(),
                        mailbox_id: mailbox.id.clone(),
                        from: MailAddress::new("sender@example.org", Some("Sender".into()))
                            .expect("sender"),
                        subject: format!("Subject {index}"),
                        preview: "Preview".into(),
                        received_at_ms: 1_785_830_400_000,
                        flags: Vec::new(),
                        has_attachments: false,
                        size_bytes: None,
                    },
                    &MessageBody {
                        message_id: id.clone(),
                        plain_text: Some(format!("{word} content")),
                        sanitized_html: None,
                    },
                )
                .expect("save message");
            ids.push(id);
        }
        // A schema 19 profile has the search index but no key table.
        store
            .connection()
            .expect("connection")
            .execute_batch("DROP TABLE message_search_keys; PRAGMA user_version = 19;")
            .expect("simulate schema 19");
        drop(store);

        let store = SqliteMailStore::open(&path.path).expect("migrated store");
        let found = |word: &str| -> Vec<MessageId> {
            store
                .search_messages(
                    &SearchQuery::parse(word, 0),
                    true,
                    SearchOrder::Relevance,
                    10,
                )
                .expect("search")
                .into_iter()
                .map(|message| message.id)
                .collect()
        };
        assert_eq!(found("alpha"), vec![ids[0].clone()]);
        assert_eq!(found("bravo"), vec![ids[1].clone()]);
        let mut store = store;
        store
            .delete_mail_account(&account.id)
            .expect("delete account");
        let connection = store.connection().expect("connection");
        let count = |table: &str| -> i64 {
            connection
                .query_row(&format!("SELECT COUNT(*) FROM {table}"), [], |row| {
                    row.get(0)
                })
                .expect("count")
        };
        assert_eq!(count("message_search"), 0);
        assert_eq!(count("message_search_keys"), 0);
        assert_eq!(
            connection
                .query_row("PRAGMA user_version", [], |row| row.get::<_, u32>(0))
                .expect("version"),
            CURRENT_SCHEMA_VERSION
        );
    }

    #[test]
    fn deleting_an_account_removes_its_cached_mail() {
        let mut store = SqliteMailStore::open_in_memory().expect("open database");
        let account = mail_account();
        let account_mailbox = Mailbox {
            id: MailboxId::parse("work-account.inbox").expect("mailbox id"),
            account_id: account.id.clone(),
            display_name: "Posteingang".into(),
            remote_name: None,
            role: MailboxRole::Inbox,
            unread_count: 0,
            total_count: 0,
        };
        let account_message_id = MessageId::parse("work-account.message.1").expect("message id");
        let account_message = MessageSummary {
            id: account_message_id.clone(),
            account_id: account.id.clone(),
            mailbox_id: account_mailbox.id.clone(),
            from: MailAddress::new("sender@example.org", Some("Sender".into())).expect("sender"),
            subject: "Cached message".into(),
            preview: "Cached".into(),
            received_at_ms: 1_785_830_400_000,
            flags: Vec::new(),
            has_attachments: false,
            size_bytes: None,
        };
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[account_mailbox])
            .expect("save account mailbox");
        store
            .save_message(
                &account_message,
                &MessageBody {
                    message_id: account_message_id.clone(),
                    plain_text: Some("Cached".into()),
                    sanitized_html: None,
                },
            )
            .expect("save cached account message");

        store
            .delete_mail_account(&account.id)
            .expect("delete account");

        assert!(
            store.list_mail_accounts().expect("accounts").is_empty(),
            "accounts should be empty after deletion"
        );
        assert!(
            store
                .list_mailboxes(&account.id)
                .expect("account mailboxes")
                .is_empty(),
            "mailboxes are removed with the account"
        );
        assert_eq!(
            store.message_body(&account_message_id),
            Err(ApplicationError::NotFound)
        );
    }

    #[test]
    #[allow(clippy::too_many_lines)]
    fn upgrades_collections_without_losing_their_records() {
        type Migration = fn(&mut Connection) -> Result<(), ApplicationError>;

        let mut connection = Connection::open_in_memory().expect("connection");
        connection
            .execute_batch("PRAGMA foreign_keys = ON;")
            .expect("foreign keys");
        let steps: [Migration; 21] = [
            super::apply_migration_v1,
            super::apply_migration_v2,
            super::apply_migration_v3,
            super::apply_migration_v4,
            super::apply_migration_v5,
            super::apply_migration_v6,
            super::apply_migration_v7,
            super::apply_migration_v8,
            super::apply_migration_v9,
            super::apply_migration_v10,
            super::apply_migration_v11,
            super::apply_migration_v12,
            super::apply_migration_v13,
            super::apply_migration_v14,
            super::apply_migration_v15,
            super::apply_migration_v16,
            super::apply_migration_v17,
            super::apply_migration_v18,
            super::apply_migration_v19,
            super::apply_migration_v20,
            super::apply_migration_v21,
        ];
        for step in steps {
            step(&mut connection).expect("older migration");
        }
        connection
            .execute_batch(
                "
                INSERT INTO dav_accounts (id, display_name, server_url, username)
                VALUES ('dav.home', 'Nextcloud', 'https://cloud.example.org/', 'timm');
                INSERT INTO dav_collections (id, account_id, kind, href, display_name)
                VALUES ('dav.home.cal', 'dav.home', 'calendar', '/cal/', 'Privat');
                INSERT INTO calendar_events (id, title, starts_at_ms, ends_at_ms, collection_id)
                VALUES ('dav.home.cal.ev', 'Termin', 1000, 2000, 'dav.home.cal');
                INSERT INTO dav_deleted_items (collection_id, href)
                VALUES ('dav.home.cal', '/cal/old.ics');
                ",
            )
            .expect("v21 data");

        super::migrate(&mut connection, None).expect("upgrade");

        let count = |sql: &str| -> i64 {
            connection
                .query_row(sql, [], |row| row.get(0))
                .expect("count")
        };
        assert_eq!(
            count("PRAGMA user_version"),
            i64::from(CURRENT_SCHEMA_VERSION)
        );
        assert_eq!(count("SELECT count(*) FROM calendar_events"), 1);
        assert_eq!(count("SELECT count(*) FROM dav_deleted_items"), 1);
        assert_eq!(count("SELECT count(*) FROM dav_collections"), 1);
        // The records still cascade with their collection.
        connection
            .execute("DELETE FROM dav_collections WHERE id = 'dav.home.cal'", [])
            .expect("delete collection");
        assert_eq!(count("SELECT count(*) FROM calendar_events"), 0);
        assert_eq!(count("SELECT count(*) FROM dav_deleted_items"), 0);
    }

    #[test]
    fn a_mail_account_owns_collections_until_it_is_removed() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let account = mail_account();
        store.save_mail_account(&account).expect("save account");
        let calendar = DavCollection {
            id: CollectionId::parse("work-account.calendar").expect("collection id"),
            account_id: account.id.clone(),
            kind: CollectionKind::Calendar,
            href: "AAMkAGI2".into(),
            display_name: "Kalender".into(),
            color: None,
            ctag: None,
            enabled: true,
            position: 0,
        };
        store
            .save_dav_collection(&calendar)
            .expect("a mail account may own a collection");
        let event = CalendarEvent {
            id: WorkspaceItemId::parse("work-account.calendar.ev1").expect("event id"),
            title: "Teamrunde".into(),
            starts_at_ms: 1_785_830_400_000,
            ends_at_ms: 1_785_834_000_000,
            all_day: false,
            location: None,
            description: None,
            reminder_minutes_before: None,
            reminder_dismissed_through_ms: None,
            recurrence: None,
            exception_dates: Vec::new(),
            sync: SyncMetadata {
                collection_id: Some(calendar.id.clone()),
                uid: None,
                remote_href: Some("AAMkAGI2-event".into()),
                etag: Some("W/\"1\"".into()),
                dirty: false,
            },
        };
        store.save_calendar_event(&event).expect("save event");

        store
            .delete_mail_account(&account.id)
            .expect("delete account");
        assert_eq!(
            store.list_dav_collections().expect("collections"),
            Vec::new()
        );
        assert_eq!(store.find_calendar_event(&event.id), Ok(None));
    }

    #[test]
    fn keeps_dav_accounts_collections_and_pending_deletions() {
        let database = TemporaryDatabase::new();
        let mut store = SqliteMailStore::open(&database.path).expect("open database");
        let account = DavAccount {
            id: AccountId::parse("dav.home").expect("account id"),
            display_name: "Nextcloud".into(),
            server_url: "https://cloud.example.org/remote.php/dav/".into(),
            username: "timm".into(),
            last_sync_at_ms: None,
        };
        store.save_dav_account(&account).expect("save account");
        store
            .set_dav_secret(&account.id, "password", "secret")
            .expect("store password");
        let calendar = DavCollection {
            id: CollectionId::parse("dav.home.cal1").expect("collection id"),
            account_id: account.id.clone(),
            kind: CollectionKind::Calendar,
            href: "/remote.php/dav/calendars/timm/personal/".into(),
            display_name: "Privat".into(),
            color: Some("#0F6CBD".into()),
            ctag: None,
            enabled: true,
            position: 0,
        };
        store
            .save_dav_collection(&calendar)
            .expect("save collection");

        let event = CalendarEvent {
            id: WorkspaceItemId::parse("dav.home.cal1.ev1").expect("event id"),
            title: "Synchronisierter Termin".into(),
            starts_at_ms: 1_785_830_400_000,
            ends_at_ms: 1_785_834_000_000,
            all_day: false,
            location: None,
            description: None,
            reminder_minutes_before: None,
            reminder_dismissed_through_ms: None,
            recurrence: None,
            exception_dates: Vec::new(),
            sync: SyncMetadata {
                collection_id: Some(calendar.id.clone()),
                uid: Some("abc@example.org".into()),
                remote_href: Some("/remote.php/dav/calendars/timm/personal/abc.ics".into()),
                etag: Some("\"1\"".into()),
                dirty: false,
            },
        };
        store.save_calendar_event(&event).expect("save event");
        assert_eq!(
            store.find_calendar_event(&event.id).expect("find event"),
            Some(event.clone())
        );
        assert_eq!(
            store.dav_secret(&account.id, "password"),
            Ok(Some("secret".into()))
        );
        assert_eq!(
            store.list_dav_collections().expect("collections"),
            vec![calendar.clone()]
        );

        // Deleting a synchronized record leaves a pending remote deletion.
        store
            .delete_calendar_event(&event.id)
            .expect("delete event");
        assert_eq!(
            store
                .list_remote_deletions(&calendar.id)
                .expect("deletions"),
            vec![RemoteDeletion {
                collection_id: calendar.id.clone(),
                href: "/remote.php/dav/calendars/timm/personal/abc.ics".into(),
                etag: Some("\"1\"".into()),
            }]
        );
        store
            .clear_remote_deletion(
                &calendar.id,
                "/remote.php/dav/calendars/timm/personal/abc.ics",
            )
            .expect("clear deletion");
        assert_eq!(
            store
                .list_remote_deletions(&calendar.id)
                .expect("deletions"),
            Vec::new()
        );

        // Removing the account removes its collections, records, and secrets.
        store.save_calendar_event(&event).expect("save event again");
        store
            .delete_dav_account(&account.id)
            .expect("delete account");
        assert_eq!(store.list_dav_accounts().expect("accounts"), Vec::new());
        assert_eq!(
            store.list_dav_collections().expect("collections"),
            Vec::new()
        );
        assert_eq!(store.find_calendar_event(&event.id), Ok(None));
        assert_eq!(store.dav_secret(&account.id, "password"), Ok(None));
        assert_eq!(
            store.delete_dav_account(&account.id),
            Err(ApplicationError::NotFound)
        );
    }
}
