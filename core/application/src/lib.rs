//! Use-case boundaries connecting the MAICENTA domain to external adapters.

use std::{error::Error, fmt, future::Future};

mod search;

pub use search::{SearchQuery, search_words};

pub mod language {
    //! Language of the texts the core produces for the user, such as
    //! synchronization warnings. The app sets it whenever its own language
    //! changes; German is the default.

    use std::sync::atomic::{AtomicBool, Ordering};

    static ENGLISH: AtomicBool = AtomicBool::new(false);

    /// Switches user-facing texts to English (`true`) or German (`false`).
    pub fn set_english(english: bool) {
        ENGLISH.store(english, Ordering::Relaxed);
    }

    /// Whether user-facing texts are English.
    #[must_use]
    pub fn is_english() -> bool {
        ENGLISH.load(Ordering::Relaxed)
    }

    /// Returns the text for the current language.
    #[must_use]
    pub fn localized<T>(german: T, english: T) -> T {
        if is_english() { english } else { german }
    }

    #[cfg(test)]
    mod tests {
        use super::{localized, set_english};

        #[test]
        fn picks_the_text_for_the_chosen_language() {
            assert_eq!(localized("Entwurf", "Draft"), "Entwurf");
            set_english(true);
            assert_eq!(localized("Entwurf", "Draft"), "Draft");
            set_english(false);
            assert_eq!(localized("Entwurf", "Draft"), "Entwurf");
        }
    }
}

use maicenta_domain::{
    AccountId, AttachmentId, CalendarEvent, CollectionId, Contact, DavAccount, DavCollection,
    MailAccount, MailRule, Mailbox, MailboxId, MessageAttachment, MessageBody, MessageFlag,
    MessageId, MessageRecipients, MessageSummary, MessageThreading, OfflineMailPolicy,
    RemoteDeletion, ReplyMarks, TaskItem, WorkspaceItemId, WorkspaceSpace,
};

/// How search results are ordered.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub enum SearchOrder {
    /// Best matches first. A whole sender or subject outweighs a newer mail
    /// that matches less well; a match in the sender or subject outweighs a
    /// match in the text only; among similar matches, newer mail comes
    /// first.
    #[default]
    Relevance,
    /// Newest mail first; relevance only decides among mail of the same time.
    Newest,
}

/// Provider-side identity of one message inside its remote mailbox.
///
/// IMAP addresses a message by its UID, which is only meaningful together with
/// the mailbox UIDVALIDITY generation. API-based providers such as Microsoft
/// Graph assign an opaque, stable string identifier instead. Storage and
/// synchronization treat both forms as one value so a connector never has to
/// emulate the other's numbering.
#[derive(Clone, Debug, Eq, Hash, PartialEq)]
pub enum RemoteMessageIdentity {
    /// IMAP UID inside one UIDVALIDITY generation.
    ImapUid { uid_validity: u32, uid: u32 },
    /// Opaque provider-assigned identifier (for example a Graph message ID).
    ProviderId(String),
}

impl RemoteMessageIdentity {
    /// Whether the identity carries enough information to address a message.
    #[must_use]
    pub fn is_complete(&self) -> bool {
        match self {
            Self::ImapUid { uid, .. } => *uid != 0,
            Self::ProviderId(id) => !id.trim().is_empty() && id.len() <= 1_024,
        }
    }

    /// Returns the IMAP UID pair when this is an IMAP identity.
    #[must_use]
    pub fn imap_uid(&self) -> Option<(u32, u32)> {
        match self {
            Self::ImapUid { uid_validity, uid } => Some((*uid_validity, *uid)),
            Self::ProviderId(_) => None,
        }
    }

    /// Returns the opaque provider identifier when this is an API identity.
    #[must_use]
    pub fn provider_id(&self) -> Option<&str> {
        match self {
            Self::ProviderId(id) => Some(id),
            Self::ImapUid { .. } => None,
        }
    }
}

/// Stable remote identity attached to one locally cached message.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMessageMetadata {
    pub message_id: MessageId,
    pub account_id: AccountId,
    /// IMAP mailbox name or opaque provider folder ID.
    pub remote_mailbox: String,
    pub identity: RemoteMessageIdentity,
    /// Whether sender, recipients, subject, and attachment metadata were
    /// obtained from a complete bounded header/BODYSTRUCTURE fetch.
    pub catalog_complete: bool,
    /// True when a body download was attempted or explicitly requested. A
    /// header-only catalogue entry keeps this false and is not retried during
    /// every routine synchronization.
    pub body_requested: bool,
    pub body_complete: bool,
}

/// The first part of the work left for offline use, and its full size.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct OfflineBacklog<T> {
    pub items: Vec<T>,
    pub remaining: usize,
}

/// A server folder holding messages whose text is not stored locally, so a
/// search of their text needs the server.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct HeaderOnlyFolder {
    pub mailbox_id: MailboxId,
    pub remote_mailbox: String,
    pub uid_validity: u32,
}

/// Messages of one server folder, by IMAP UID.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteUids {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uids: Vec<u32>,
}

/// An attachment that is only on the server, with the server identity of
/// its message.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct OfflineAttachment {
    pub attachment: MessageAttachment,
    pub remote: RemoteMessageMetadata,
}

/// Persistent incremental state for one remote mailbox.
///
/// IMAP mailboxes use the UIDVALIDITY/UIDNEXT/HIGHESTMODSEQ triple. API-based
/// providers keep an opaque delta cursor instead and leave the IMAP fields at
/// their neutral values.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMailboxSyncState {
    pub account_id: AccountId,
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid_next: Option<u32>,
    pub highest_modseq: Option<u64>,
    /// Opaque provider continuation cursor, for example a Graph `deltaLink`
    /// or the `nextLink` of an unfinished initial delta round.
    pub delta_cursor: Option<String>,
    pub catalog_complete: bool,
    pub last_full_reconcile_at_ms: i64,
}

/// Editable composition state retained for one locally created draft.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct LocalDraftMetadata {
    pub message_id: MessageId,
    pub to: String,
    pub cc: String,
    pub bcc: String,
    /// Serialized Quill Delta used to reopen the rich-text editor losslessly.
    pub editor_delta_json: String,
}

/// Desired remote state compacted from one or more local user actions.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PendingMailMutation {
    pub message_id: MessageId,
    pub account_id: AccountId,
    pub source_mailbox: String,
    pub target_mailbox: Option<String>,
    pub identity: RemoteMessageIdentity,
    pub seen: bool,
    pub flagged: bool,
    /// Reply and forward marks to add on the server.
    pub marks: ReplyMarks,
}

/// How the user answered a message.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum ReplyKind {
    Reply,
    Forward,
}

/// A server folder the user emptied. Its messages are already gone locally;
/// the next synchronization removes them from the server for good.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PendingMailboxPurge {
    pub account_id: AccountId,
    pub remote_mailbox: String,
    /// IMAP: UID validity and highest UID known when the folder was emptied.
    pub uid_validity: Option<u32>,
    pub max_uid: Option<u32>,
    /// Queue revision: completing an older request must not clear a newer one.
    pub revision: i64,
    /// Graph: immutable IDs cached in this folder when the user confirmed.
    pub graph_message_ids: Vec<String>,
}

/// A server message the user deleted for good. It is already gone locally;
/// the next synchronization removes it from the server.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PendingMessageDeletion {
    /// Local id the message had, used to forget the deletion once done.
    pub message_key: String,
    pub remote_mailbox: String,
    pub identity: RemoteMessageIdentity,
}

/// Outcome of deleting messages for good locally.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct DeletedMessages {
    pub removed: usize,
    /// Drafts kept because a change to them still waits for the server.
    pub kept: usize,
    pub removed_attachments: Vec<MessageAttachment>,
}

/// Outcome of emptying a folder locally.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct EmptiedMailbox {
    pub removed: usize,
    /// Messages kept because a change to them still waits for the server.
    pub kept: usize,
    pub removed_attachments: Vec<MessageAttachment>,
}

/// Remote work retained for a locally editable server draft.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PendingDraftAction {
    Upsert,
    Delete,
}

/// One durable draft operation, including the server identity that an edit or
/// send must remove before the current local state is uploaded.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PendingDraftOperation {
    pub message_id: MessageId,
    pub account_id: AccountId,
    pub target_mailbox: String,
    pub action: PendingDraftAction,
    pub previous_remote: Option<RemoteMessageMetadata>,
}

/// Error category shared across application ports.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum ApplicationError {
    AuthenticationRequired,
    ConnectionUnavailable,
    NotFound,
    PermissionDenied,
    Storage(String),
    Provider(String),
    /// The profile was last opened by a newer MAICENTA with a schema this
    /// build cannot read. Nothing was changed; a current build opens it.
    ProfileNewerThanApp {
        profile_schema: u32,
        supported_schema: u32,
    },
}

impl fmt::Display for ApplicationError {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::AuthenticationRequired => formatter.write_str("authentication required"),
            Self::ConnectionUnavailable => formatter.write_str("connection unavailable"),
            Self::NotFound => formatter.write_str("item not found"),
            Self::PermissionDenied => formatter.write_str("permission denied"),
            Self::Storage(message) => write!(formatter, "storage error: {message}"),
            Self::Provider(message) => write!(formatter, "provider error: {message}"),
            // The client recognizes this exact wording (see
            // `NewerProfileFailure` in the Flutter app); keep both in sync.
            Self::ProfileNewerThanApp {
                profile_schema,
                supported_schema,
            } => write!(
                formatter,
                "profile schema {profile_schema} was written by a newer MAICENTA version; \
                 this version supports up to schema {supported_schema}"
            ),
        }
    }
}

impl Error for ApplicationError {}

/// Local persistence contract used by mail use cases.
///
/// Production uses `SQLite`; tests can use an in-memory adapter.
pub trait MailStore: Send + Sync {
    /// Lists locally known mailboxes for an account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn list_mailboxes(&self, account_id: &AccountId) -> Result<Vec<Mailbox>, ApplicationError>;

    /// Lists locally cached message summaries, newest first.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn list_messages(
        &self,
        mailbox_id: &MailboxId,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError>;

    /// Lists one page of locally cached message summaries, newest first.
    ///
    /// Adapters may override this for an efficient database `OFFSET`. The
    /// default keeps existing in-memory adapters source-compatible.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn list_message_page(
        &self,
        mailbox_id: &MailboxId,
        offset: usize,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        let requested = offset
            .checked_add(limit)
            .ok_or_else(|| ApplicationError::Storage("message page range is too large".into()))?;
        Ok(self
            .list_messages(mailbox_id, requested)?
            .into_iter()
            .skip(offset)
            .collect())
    }

    /// Lists the unread or flagged messages of a mailbox that come after its
    /// `skip` newest messages, newest first.
    ///
    /// The workspace shows only the newest messages of each mailbox; these
    /// complete its views of unread and flagged mail.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn list_marked_messages(
        &self,
        mailbox_id: &MailboxId,
        skip: usize,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError> {
        Ok(self
            .list_messages(mailbox_id, usize::MAX)?
            .into_iter()
            .skip(skip)
            .filter(|message| message.is_unread() || message.flags.contains(&MessageFlag::Flagged))
            .take(limit)
            .collect())
    }

    /// Lists one page of locally cached messages, largest first.
    ///
    /// Covers one mailbox when `mailbox_id` is given, otherwise every mailbox
    /// of the account. Messages whose size is not known yet come last.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn list_largest_messages(
        &self,
        account_id: &AccountId,
        mailbox_id: Option<&MailboxId>,
        offset: usize,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError>;

    /// Loads one locally cached message summary.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the message is unknown, or
    /// a storage error when the local data cannot be read.
    fn message_summary(&self, message_id: &MessageId) -> Result<MessageSummary, ApplicationError>;

    /// Searches the encrypted profile catalogue in the given `order`; the
    /// limit keeps the first matches of that order. The words of `query`
    /// match body, preview, and attachment names only when `include_content`
    /// is true; its filters always apply.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the encrypted search index
    /// cannot execute the query.
    fn search_messages(
        &self,
        query: &SearchQuery,
        include_content: bool,
        order: SearchOrder,
        limit: usize,
    ) -> Result<Vec<MessageSummary>, ApplicationError>;

    /// Loads the cached body for one message.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the body is not cached, or
    /// a storage error when local data cannot be read.
    fn message_body(&self, message_id: &MessageId) -> Result<MessageBody, ApplicationError>;

    /// Loads the cached envelope recipients for one message.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when no envelope is cached, or
    /// a storage error when local data cannot be read.
    fn message_recipients(
        &self,
        message_id: &MessageId,
    ) -> Result<MessageRecipients, ApplicationError>;

    /// Lists attachment metadata for one cached message.
    ///
    /// # Errors
    ///
    /// Returns a storage error when attachment metadata cannot be read.
    fn list_attachments(
        &self,
        message_id: &MessageId,
    ) -> Result<Vec<MessageAttachment>, ApplicationError>;

    /// Lists attachment metadata of every message cached for one account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn list_account_attachments(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<MessageAttachment>, ApplicationError>;

    /// Loads one attachment metadata record.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the attachment is unknown.
    fn attachment(
        &self,
        attachment_id: &AttachmentId,
    ) -> Result<MessageAttachment, ApplicationError>;

    /// Persists mailbox metadata atomically.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the transaction cannot be committed.
    fn save_mailboxes(&mut self, mailboxes: &[Mailbox]) -> Result<(), ApplicationError>;

    /// Persists message summaries atomically.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the transaction cannot be committed.
    fn save_summaries(&mut self, messages: &[MessageSummary]) -> Result<(), ApplicationError>;

    /// Persists a sanitized message body.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the body cannot be committed.
    fn save_body(&mut self, body: &MessageBody) -> Result<(), ApplicationError>;

    /// Persists a message summary and sanitized body in one transaction.
    ///
    /// # Errors
    ///
    /// Returns a storage error when either part cannot be committed.
    fn save_message(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
    ) -> Result<(), ApplicationError>;

    /// Persists a summary, sanitized body, and attachment metadata in one
    /// database transaction.
    ///
    /// # Errors
    ///
    /// Returns a storage error when any related record cannot be committed.
    fn save_message_with_attachments(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
        attachments: &[MessageAttachment],
    ) -> Result<(), ApplicationError>;

    /// Updates the mailbox and user-controlled read/flagged state of a message.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the message does not exist,
    /// or a storage error when the transaction cannot be committed.
    fn update_message_state(
        &mut self,
        message_id: &MessageId,
        mailbox_id: &MailboxId,
        unread: bool,
        flagged: bool,
    ) -> Result<u32, ApplicationError>;

    /// Renames one locally stored mailbox.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the mailbox does not exist,
    /// or a storage error when the change cannot be committed.
    fn rename_mailbox(
        &mut self,
        mailbox_id: &MailboxId,
        display_name: &str,
    ) -> Result<(), ApplicationError>;

    /// Deletes a mailbox after moving its messages into `fallback_mailbox_id`.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when either mailbox does not
    /// exist, or a storage error when the transaction cannot be committed.
    fn delete_mailbox(
        &mut self,
        mailbox_id: &MailboxId,
        fallback_mailbox_id: &MailboxId,
    ) -> Result<(), ApplicationError>;
}

/// Persistence contract for locally editable message drafts.
pub trait LocalDraftStore: Send + Sync {
    /// Loads editable metadata for a local draft, if available.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn local_draft_metadata(
        &self,
        message_id: &MessageId,
    ) -> Result<Option<LocalDraftMetadata>, ApplicationError>;

    /// Saves a local message and replaces or removes its editable draft
    /// metadata in the same transaction.
    ///
    /// # Errors
    ///
    /// Returns a storage error when any related record cannot be committed.
    fn save_local_message(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
        recipients: &MessageRecipients,
        attachments: &[MessageAttachment],
        draft: Option<&LocalDraftMetadata>,
    ) -> Result<(), ApplicationError>;

    /// Retains editable metadata for a fully cached server draft without
    /// enqueuing another upload of the unchanged remote message.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the message is not a cached
    /// remote draft or the metadata cannot be committed.
    fn save_synchronized_draft_metadata(
        &mut self,
        draft: &LocalDraftMetadata,
    ) -> Result<(), ApplicationError>;
}

/// Persistence used by the IMAP synchronization adapter.
pub trait MailSyncStore: Send + Sync {
    /// Lists incremental synchronization states for one account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the checkpoint table cannot be read.
    fn remote_mailbox_sync_states(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<RemoteMailboxSyncState>, ApplicationError>;

    /// Creates or replaces one mailbox synchronization state.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the state cannot be saved.
    fn save_remote_mailbox_sync_state(
        &mut self,
        state: &RemoteMailboxSyncState,
    ) -> Result<(), ApplicationError>;

    /// Lists all stable server identities cached for one account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn remote_messages_for_account(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<RemoteMessageMetadata>, ApplicationError>;

    /// Lists the newest messages of one account that were catalogued with
    /// their header only, so their text can be downloaded for offline use.
    ///
    /// Only messages received at or after `received_since_ms` count; `None`
    /// takes every message. At most `limit` are returned, newest first, and
    /// `remaining` counts all of them.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn offline_body_backlog(
        &self,
        account_id: &AccountId,
        received_since_ms: Option<i64>,
        limit: usize,
    ) -> Result<OfflineBacklog<RemoteMessageMetadata>, ApplicationError>;

    /// Lists the attachments whose file name contains `fragment`, for
    /// example names stored before encoded names were decoded.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn attachments_named_like(
        &self,
        fragment: &str,
    ) -> Result<Vec<MessageAttachment>, ApplicationError>;

    /// Gives an attachment a new file name; the search index follows.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn rename_attachment(
        &mut self,
        attachment_id: &AttachmentId,
        file_name: &str,
    ) -> Result<(), ApplicationError>;

    /// Records that the text of these messages was asked for although the
    /// server did not return it, for example because the message is gone.
    /// The regular synchronization retries or removes them.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn mark_bodies_requested(&mut self, message_ids: &[MessageId]) -> Result<(), ApplicationError>;

    /// Lists the folders of one account that hold messages catalogued with
    /// their header only, newest such message first.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn header_only_folders(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<HeaderOnlyFolder>, ApplicationError>;

    /// Picks the messages catalogued with their header only among `found`,
    /// for example the server's hits of a search, newest first. At most
    /// `limit` are returned and `remaining` counts all of them.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn header_only_messages(
        &self,
        account_id: &AccountId,
        found: &[RemoteUids],
        limit: usize,
    ) -> Result<OfflineBacklog<RemoteMessageMetadata>, ApplicationError>;

    /// Whether this account has header-only provider messages in the search
    /// scope. An empty `mailbox_ids` means all mailboxes. Check this before
    /// contacting the provider: a search outside this account must not send
    /// its search terms to it.
    /// # Errors
    /// Returns a storage error when the metadata cannot be read.
    fn has_header_only_provider_messages(
        &self,
        account_id: &AccountId,
        mailbox_ids: &[String],
    ) -> Result<bool, ApplicationError>;

    /// Like [`Self::header_only_messages`], for messages known by the
    /// provider's ID. A `mailbox_ids` that is not empty limits the messages
    /// to these mailboxes.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the metadata cannot be read.
    fn header_only_provider_messages(
        &self,
        account_id: &AccountId,
        provider_ids: &[String],
        mailbox_ids: &[String],
        limit: usize,
    ) -> Result<OfflineBacklog<RemoteMessageMetadata>, ApplicationError>;

    /// Lists attachments of one account that are only on the server, newest
    /// message first, for offline download.
    ///
    /// Only messages received at or after `received_since_ms` count; `None`
    /// takes every message. Attachments larger than `max_size_bytes` and
    /// those in `exclude` are left out. At most `limit` are returned and
    /// `remaining` counts all of them.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the attachments cannot be read.
    fn offline_attachment_backlog(
        &self,
        account_id: &AccountId,
        received_since_ms: Option<i64>,
        max_size_bytes: u64,
        exclude: &[AttachmentId],
        limit: usize,
    ) -> Result<OfflineBacklog<OfflineAttachment>, ApplicationError>;

    /// Records the locally stored copy of an attachment that was only on the
    /// server. Returns `false` when the attachment is gone or already has a
    /// local copy; the caller then removes the object it wrote.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the change cannot be
    /// committed.
    fn store_attachment_object(
        &mut self,
        attachment_id: &AttachmentId,
        object_key: &str,
        size_bytes: u64,
    ) -> Result<bool, ApplicationError>;

    /// Loads the stable server identity recorded for one cached message.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the message has no remote
    /// identity, or a storage error when the metadata cannot be read.
    fn remote_message_metadata(
        &self,
        message_id: &MessageId,
    ) -> Result<RemoteMessageMetadata, ApplicationError>;

    /// Persists a remote summary, safe body, IMAP identity, and any locally
    /// cached attachment metadata atomically.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the transaction cannot be committed.
    fn save_remote_message(
        &mut self,
        summary: &MessageSummary,
        body: &MessageBody,
        recipients: &MessageRecipients,
        metadata: &RemoteMessageMetadata,
        attachments: &[MessageAttachment],
    ) -> Result<(), ApplicationError>;

    /// Removes every message of a folder locally and, for a server folder,
    /// remembers to purge it on the server. Messages with a change still
    /// waiting for the server are kept.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown folder, or a
    /// storage error when the transaction cannot be committed.
    fn empty_mailbox(
        &mut self,
        mailbox_id: &MailboxId,
        now_ms: i64,
    ) -> Result<EmptiedMailbox, ApplicationError>;

    /// Lists the emptied folders of an account that still wait for the
    /// server.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn pending_mailbox_purges(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingMailboxPurge>, ApplicationError>;

    /// Forgets an emptied folder once the server removed its messages.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the update cannot be committed.
    fn complete_mailbox_purge(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        revision: i64,
    ) -> Result<(), ApplicationError>;

    /// Forgets the Graph IDs that were deleted or no longer in the folder.
    ///
    /// # Errors
    ///
    /// Returns a storage error if progress could not be committed.
    fn complete_graph_purge_messages(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        ids: &[String],
    ) -> Result<(), ApplicationError>;

    /// Removes messages for good locally and, for server messages,
    /// remembers to delete them from the server where they currently are.
    /// Drafts with an unsent change are kept; unknown ids are skipped.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the transaction cannot be committed.
    fn delete_messages_permanently(
        &mut self,
        message_ids: &[MessageId],
    ) -> Result<DeletedMessages, ApplicationError>;

    /// Lists the messages of an account that still have to be deleted on
    /// the server.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn pending_message_deletions(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingMessageDeletion>, ApplicationError>;

    /// Forgets deletions once the server removed the messages.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the update cannot be committed.
    fn complete_message_deletions(
        &mut self,
        account_id: &AccountId,
        message_keys: &[String],
    ) -> Result<(), ApplicationError>;

    /// Records the server-reported sizes of cached messages. Unknown
    /// messages are skipped.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the update cannot be committed.
    fn record_message_sizes(&mut self, sizes: &[(MessageId, u64)]) -> Result<(), ApplicationError>;

    /// Lists the cached messages of one account whose size is not known yet.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the local data cannot be read.
    fn messages_without_size(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<MessageId>, ApplicationError>;

    /// Applies a server-originated flag snapshot to one cached message.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the remote identity no
    /// longer exists, or a storage error when the update cannot be committed.
    fn update_remote_message_flags(
        &mut self,
        message_id: &MessageId,
        flags: &[MessageFlag],
    ) -> Result<(), ApplicationError>;

    /// Removes cached remote messages whose identity is no longer present in
    /// the complete mailbox snapshot.
    ///
    /// An IMAP row from another UIDVALIDITY generation never equals an active
    /// identity and is therefore removed as well. Returns attachment metadata
    /// for object cleanup after the transaction.
    ///
    /// # Errors
    ///
    /// Returns a storage error when reconciliation cannot be committed.
    fn reconcile_remote_mailbox(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        active_identities: &[RemoteMessageIdentity],
    ) -> Result<Vec<MessageAttachment>, ApplicationError>;

    /// Removes exact remote identities confirmed as vanished by the provider,
    /// for example through QRESYNC `VANISHED` or a Graph delta removal.
    ///
    /// Returns attachment metadata for object cleanup after the transaction.
    /// Identities from another UIDVALIDITY generation are never matched.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the deletion cannot be
    /// committed.
    fn remove_vanished_remote_messages(
        &mut self,
        account_id: &AccountId,
        remote_mailbox: &str,
        vanished_identities: &[RemoteMessageIdentity],
    ) -> Result<Vec<MessageAttachment>, ApplicationError>;

    /// Lists compacted pending mutations for one account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the queue cannot be read.
    fn pending_mail_mutations(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingMailMutation>, ApplicationError>;

    /// Completes one mutation, optionally removing a locally moved message so
    /// its new server UID can be downloaded cleanly.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when no queued mutation exists.
    fn complete_mail_mutation(
        &mut self,
        message_id: &MessageId,
        remove_local_message: bool,
    ) -> Result<(), ApplicationError>;

    /// Completes a move the server applied under a new identity: the local
    /// copy keeps its text and attachments and now points at `identity`
    /// inside `remote_mailbox`. A change the user queued meanwhile stays
    /// queued against the new identity.
    ///
    /// Returns `false` and changes nothing when another cached message
    /// already has that identity; the caller then removes the local copy
    /// with [`Self::complete_mail_mutation`].
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when no queued mutation exists.
    fn relocate_moved_message(
        &mut self,
        message_id: &MessageId,
        remote_mailbox: &str,
        identity: &RemoteMessageIdentity,
    ) -> Result<bool, ApplicationError>;

    /// Lists queued draft uploads and deletions for one account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the durable queue cannot be read.
    fn pending_draft_operations(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<PendingDraftOperation>, ApplicationError>;

    /// Completes one draft operation. An uploaded draft receives its new
    /// server identity; a deletion removes the obsolete identity.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when no operation is queued, or
    /// a storage error when the transaction cannot be committed.
    fn complete_draft_operation(
        &mut self,
        message_id: &MessageId,
        uploaded_remote: Option<&RemoteMessageMetadata>,
    ) -> Result<(), ApplicationError>;

    /// Counts all pending remote mail mutations and draft operations.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the queue cannot be read.
    fn pending_mail_mutation_count(&self) -> Result<u32, ApplicationError>;
}

/// Widths of the mail panes in logical pixels; the reading pane takes the
/// rest of the window.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PaneWidths {
    pub folder_pane: u16,
    pub message_list: u16,
}

/// The recipients of one sent mail.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SentRecipients {
    /// To, Cc and Bcc recipients, comma separated as stored.
    pub recipients: String,
    /// When the mail was sent, in Unix milliseconds.
    pub sent_at_ms: i64,
}

/// Local persistence contract for the personal workspace modules.
pub trait WorkspaceStore: Send + Sync {
    /// Loads whether the profile explicitly uses the dark color scheme.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn dark_mode_enabled(&self) -> Result<bool, ApplicationError>;

    /// Persists the profile's dark-color-scheme preference.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be committed.
    fn save_dark_mode_enabled(&mut self, enabled: bool) -> Result<(), ApplicationError>;

    /// Loads the offline settings of the mail accounts that have one. An
    /// account without an entry uses [`OfflineMailPolicy::default`].
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn offline_mail_policies(
        &self,
    ) -> Result<Vec<(AccountId, OfflineMailPolicy)>, ApplicationError>;

    /// Persists the offline setting of one mail account.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown account, or a
    /// storage error when the preference cannot be committed.
    fn save_offline_mail_policy(
        &mut self,
        account_id: &AccountId,
        policy: OfflineMailPolicy,
    ) -> Result<(), ApplicationError>;

    /// Loads the widths the user dragged the folder pane and the message
    /// list to; `None` keeps the default layout.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read.
    fn pane_widths(&self) -> Result<Option<PaneWidths>, ApplicationError>;

    /// Persists the dragged pane widths.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be committed.
    fn save_pane_widths(&mut self, widths: PaneWidths) -> Result<(), ApplicationError>;

    /// Loads the user's ordered favorite mailboxes. `None` means the profile
    /// has not initialized this preference yet.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn favorite_mailbox_ids(&self) -> Result<Option<Vec<MailboxId>>, ApplicationError>;

    /// Replaces the complete ordered favorite-mailbox preference.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when an identifier is unknown,
    /// duplicated, or the preference cannot be committed.
    fn save_favorite_mailbox_ids(
        &mut self,
        mailbox_ids: &[MailboxId],
    ) -> Result<(), ApplicationError>;

    /// Loads the mailboxes whose folder subtree the user collapsed.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn collapsed_mailbox_ids(&self) -> Result<Vec<MailboxId>, ApplicationError>;

    /// Replaces the set of collapsed mailboxes.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the set is too large,
    /// contains duplicates, or cannot be committed.
    fn save_collapsed_mailbox_ids(
        &mut self,
        mailbox_ids: &[MailboxId],
    ) -> Result<(), ApplicationError>;

    /// Loads the user-defined folder order. Mailboxes listed here precede
    /// unlisted siblings in the folder pane, in the stored sequence.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn mailbox_order_ids(&self) -> Result<Vec<MailboxId>, ApplicationError>;

    /// Replaces the user-defined folder order.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the list is too large,
    /// contains duplicates, or cannot be committed.
    fn save_mailbox_order_ids(&mut self, mailbox_ids: &[MailboxId])
    -> Result<(), ApplicationError>;

    /// Loads the user-defined order of the accounts, including the local
    /// area. Accounts listed here precede unlisted ones.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn account_order_ids(&self) -> Result<Vec<AccountId>, ApplicationError>;

    /// Replaces the user-defined order of the accounts.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when the list is too large,
    /// contains duplicates, or cannot be committed.
    fn save_account_order_ids(&mut self, account_ids: &[AccountId])
    -> Result<(), ApplicationError>;

    /// Loads the user's spaces in their stored order.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read or decoded.
    fn spaces(&self) -> Result<Vec<WorkspaceSpace>, ApplicationError>;

    /// Replaces the complete ordered list of spaces.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when a space is invalid or the
    /// list cannot be committed.
    fn save_spaces(&mut self, spaces: &[WorkspaceSpace]) -> Result<(), ApplicationError>;

    /// Loads the space the workspace shows; `None` shows everything.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read.
    fn active_space_id(&self) -> Result<Option<String>, ApplicationError>;

    /// Persists the space the workspace shows; `None` shows everything.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be committed.
    fn save_active_space_id(&mut self, space_id: Option<&str>) -> Result<(), ApplicationError>;

    /// Loads the addresses the composer suggests, in the form the client
    /// stored them; `None` until they were saved the first time.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read.
    fn recipient_suggestions(&self) -> Result<Option<String>, ApplicationError>;

    /// Replaces the addresses the composer suggests.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the value is too long or cannot be
    /// committed.
    fn save_recipient_suggestions(&mut self, value: &str) -> Result<(), ApplicationError>;

    /// Loads the settings of the AI access, in the form the bridge stored
    /// them; `None` until they were saved the first time.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read.
    fn ai_access_settings(&self) -> Result<Option<String>, ApplicationError>;

    /// Replaces the settings of the AI access.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the value is too long or cannot be
    /// committed.
    fn save_ai_access_settings(&mut self, value: &str) -> Result<(), ApplicationError>;

    /// Loads the log of what AI clients accessed; `None` while it is empty.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the preference cannot be read.
    fn ai_access_log(&self) -> Result<Option<String>, ApplicationError>;

    /// Replaces the log of what AI clients accessed.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the value is too long or cannot be
    /// committed.
    fn save_ai_access_log(&mut self, value: &str) -> Result<(), ApplicationError>;

    /// The recipients (To, Cc and Bcc) of the newest mail in sent folders,
    /// newest first, with the time each mail was sent.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the messages cannot be read.
    fn sent_recipient_lists(&self, limit: u32) -> Result<Vec<SentRecipients>, ApplicationError>;

    /// Loads calendar events ordered by their start time.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn list_calendar_events(&self) -> Result<Vec<CalendarEvent>, ApplicationError>;

    /// Loads one calendar event, or `None` for an unknown identifier.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn find_calendar_event(
        &self,
        event_id: &WorkspaceItemId,
    ) -> Result<Option<CalendarEvent>, ApplicationError>;

    /// Creates or updates a local calendar event.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn save_calendar_event(&mut self, event: &CalendarEvent) -> Result<(), ApplicationError>;

    /// Removes a local calendar event.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown event, or a
    /// storage error when the change cannot be committed.
    fn delete_calendar_event(&mut self, event_id: &WorkspaceItemId)
    -> Result<(), ApplicationError>;

    /// Loads tasks, with unfinished tasks first.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn list_tasks(&self) -> Result<Vec<TaskItem>, ApplicationError>;

    /// Loads one task, or `None` for an unknown identifier.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn find_task(&self, task_id: &WorkspaceItemId) -> Result<Option<TaskItem>, ApplicationError>;

    /// Creates or updates a local task.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn save_task(&mut self, task: &TaskItem) -> Result<(), ApplicationError>;

    /// Removes a local task.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown task, or a
    /// storage error when the change cannot be committed.
    fn delete_task(&mut self, task_id: &WorkspaceItemId) -> Result<(), ApplicationError>;

    /// Loads contacts with all their details, ordered by display name.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn list_contacts(&self) -> Result<Vec<Contact>, ApplicationError>;

    /// Loads one contact, or `None` for an unknown identifier.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn find_contact(
        &self,
        contact_id: &WorkspaceItemId,
    ) -> Result<Option<Contact>, ApplicationError>;

    /// Creates or updates a local contact together with its email
    /// addresses, phone numbers, and postal addresses.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn save_contact(&mut self, contact: &Contact) -> Result<(), ApplicationError>;

    /// Removes a local contact and all its details.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown contact, or a
    /// storage error when the change cannot be committed.
    fn delete_contact(&mut self, contact_id: &WorkspaceItemId) -> Result<(), ApplicationError>;
}

/// The workspace record whose conditional DAV upload was rejected.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum DavItemKind {
    Event,
    Task,
    Contact,
}

/// Durable conflict notice linking to an editable, local-only recovery copy.
/// The notice remains until the user deletes that copy.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct DavConflict {
    pub recovery_id: WorkspaceItemId,
    pub collection_name: String,
    pub original_title: String,
}

/// Persistence contract for `CalDAV`/`CardDAV` accounts, their collections, and
/// the bookkeeping the synchronization needs.
///
/// Deleting an event, task, or contact that has a server copy records a
/// [`RemoteDeletion`] so the next synchronization removes it there too.
pub trait DavStore: Send + Sync {
    /// Atomically preserves the current local record and conflict notice before
    /// releasing its dirty flag. The recovery copy has no server identity.
    /// Repeated calls on an already released record do nothing. The source's
    /// `ETag` is cleared to force downloading the server version on retry.
    ///
    /// # Errors
    ///
    /// Returns an error without changing the source if preservation fails.
    fn preserve_dav_conflict(
        &mut self,
        collection: &DavCollection,
        item_id: &WorkspaceItemId,
        kind: DavItemKind,
        href: &str,
        uid: &str,
    ) -> Result<(), ApplicationError>;

    /// Lists unresolved conflicts, including after restart or collection removal.
    /// `None` includes every account, including accounts removed locally.
    ///
    /// # Errors
    ///
    /// Returns a storage error if the notices cannot be read.
    fn list_dav_conflicts(
        &self,
        account_id: Option<&AccountId>,
    ) -> Result<Vec<DavConflict>, ApplicationError>;

    /// Deletes recovery copies of events and tasks whose content matches the
    /// server version their original now holds, so nothing of the local
    /// version would be lost. Copies whose original still waits for the
    /// server version, or differs from it, stay. Returns how many were
    /// deleted.
    ///
    /// # Errors
    ///
    /// Returns a storage error if the copies cannot be compared or deleted.
    fn discard_redundant_dav_conflicts(&mut self) -> Result<usize, ApplicationError>;

    /// Lists configured DAV accounts ordered by display name.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the configuration cannot be read.
    fn list_dav_accounts(&self) -> Result<Vec<DavAccount>, ApplicationError>;

    /// Creates or updates one DAV account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the configuration cannot be committed.
    fn save_dav_account(&mut self, account: &DavAccount) -> Result<(), ApplicationError>;

    /// Deletes one DAV account together with its collections, secrets, and
    /// every synchronized record.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the account is missing, or
    /// a storage error when the transaction cannot be committed.
    fn delete_dav_account(&mut self, account_id: &AccountId) -> Result<(), ApplicationError>;

    /// Records the completion time of a successful synchronization.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the account is missing, or
    /// a storage error when the timestamp cannot be committed.
    fn update_dav_account_last_sync(
        &mut self,
        account_id: &AccountId,
        timestamp_ms: i64,
    ) -> Result<(), ApplicationError>;

    /// Reads a secret of a DAV account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the encrypted secret cannot be read.
    fn dav_secret(
        &self,
        account_id: &AccountId,
        key: &str,
    ) -> Result<Option<String>, ApplicationError>;

    /// Creates or replaces a secret of a DAV account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the encrypted secret cannot be written.
    fn set_dav_secret(
        &mut self,
        account_id: &AccountId,
        key: &str,
        value: &str,
    ) -> Result<(), ApplicationError>;

    /// Lists collections of every account, ordered by account, position,
    /// and name.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn list_dav_collections(&self) -> Result<Vec<DavCollection>, ApplicationError>;

    /// Creates or updates one collection.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn save_dav_collection(&mut self, collection: &DavCollection) -> Result<(), ApplicationError>;

    /// Deletes one collection together with its synchronized records.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the collection is missing,
    /// or a storage error when the transaction cannot be committed.
    fn delete_dav_collection(
        &mut self,
        collection_id: &CollectionId,
    ) -> Result<(), ApplicationError>;

    /// Records a server resource that still has to be deleted remotely.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn record_remote_deletion(&mut self, deletion: &RemoteDeletion)
    -> Result<(), ApplicationError>;

    /// Lists pending remote deletions of one collection.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn list_remote_deletions(
        &self,
        collection_id: &CollectionId,
    ) -> Result<Vec<RemoteDeletion>, ApplicationError>;

    /// Forgets a pending remote deletion once the server copy is gone.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the change cannot be committed.
    fn clear_remote_deletion(
        &mut self,
        collection_id: &CollectionId,
        href: &str,
    ) -> Result<(), ApplicationError>;
}

/// Local persistence contract for mail account configuration.
///
/// Secrets remain behind [`SecretStore`] and are never exposed through account
/// snapshots, even when both are backed by the same encrypted profile vault.
pub trait MailAccountStore: Send + Sync {
    /// Lists configured mail accounts.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the configuration cannot be read.
    fn list_mail_accounts(&self) -> Result<Vec<MailAccount>, ApplicationError>;

    /// Creates or updates account settings without changing its secret.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the settings cannot be committed.
    fn save_mail_account(&mut self, account: &MailAccount) -> Result<(), ApplicationError>;

    /// Deletes one account configuration and all of its locally cached mail.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the account is missing, or
    /// a storage error when the transaction cannot be committed.
    fn delete_mail_account(&mut self, account_id: &AccountId) -> Result<(), ApplicationError>;

    /// Records the completion time of a successful synchronization.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] when the account is missing, or
    /// a storage error when the timestamp cannot be committed.
    fn update_account_last_sync(
        &mut self,
        account_id: &AccountId,
        timestamp_ms: i64,
    ) -> Result<(), ApplicationError>;
}

/// Remote mail-provider contract used by synchronization.
///
/// Implementations may use IMAP initially and JMAP or provider-specific APIs
/// later. Provider credentials are supplied by a secret-store adapter, never
/// embedded in this interface or persisted in domain models.
pub trait MailConnector: Send + Sync {
    fn fetch_mailboxes(
        &self,
        account_id: &AccountId,
    ) -> impl Future<Output = Result<Vec<Mailbox>, ApplicationError>> + Send;

    fn fetch_summaries(
        &self,
        mailbox: &Mailbox,
        since_ms: Option<i64>,
    ) -> impl Future<Output = Result<Vec<MessageSummary>, ApplicationError>> + Send;

    fn fetch_body(
        &self,
        message_id: &MessageId,
    ) -> impl Future<Output = Result<MessageBody, ApplicationError>> + Send;

    fn set_flags(
        &self,
        message_id: &MessageId,
        flags: &[MessageFlag],
    ) -> impl Future<Output = Result<(), ApplicationError>> + Send;
}

/// Persistence of mail rules and of the arriving mail they have handled.
pub trait MailRuleStore: Send + Sync {
    /// Loads the rules in the order they run.
    ///
    /// # Errors
    ///
    /// Returns a storage error when a rule cannot be read or decoded.
    fn mail_rules(&self) -> Result<Vec<MailRule>, ApplicationError>;

    /// Replaces the complete ordered rule list.
    ///
    /// # Errors
    ///
    /// Returns a validation or storage error when a rule is invalid, names an
    /// unknown account, or the list cannot be committed.
    fn save_mail_rules(&mut self, rules: &[MailRule]) -> Result<(), ApplicationError>;

    /// Inbox mail of `account_id` received at or after `since_ms` that no
    /// rule pass has handled yet, oldest first, at most `limit` messages.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the messages cannot be listed.
    fn unhandled_inbox_messages(
        &self,
        account_id: &AccountId,
        since_ms: i64,
        limit: u32,
    ) -> Result<Vec<MessageId>, ApplicationError>;

    /// Records that rules have looked at these messages, so they do not run
    /// again when the mail returns to the inbox or rules change.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the record cannot be committed.
    fn mark_handled_by_rules(&mut self, message_ids: &[MessageId]) -> Result<(), ApplicationError>;

    /// Every message in `mailbox_id`, newest first, at most `limit`.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the messages cannot be listed.
    fn mailbox_message_ids(
        &self,
        mailbox_id: &MailboxId,
        limit: u32,
    ) -> Result<Vec<MessageId>, ApplicationError>;
}

/// Threading headers of cached messages and the conversations they form.
pub trait MessageThreadStore: Send + Sync {
    /// Replaces the threading data of a cached message.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown message, or a
    /// storage error when the data cannot be committed.
    fn save_message_threading(
        &mut self,
        message_id: &MessageId,
        threading: &MessageThreading,
    ) -> Result<(), ApplicationError>;

    /// Threading data of a cached message, if any was recorded.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the data cannot be read.
    fn message_threading(
        &self,
        message_id: &MessageId,
    ) -> Result<Option<MessageThreading>, ApplicationError>;

    /// Server messages of `account_id` cached before their threading
    /// headers were recorded, newest first.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the messages cannot be listed.
    fn messages_without_threading(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<MessageId>, ApplicationError>;

    /// Messages of `account_id` that exist only on this device (such as the
    /// copy of a sent message) and carry `internet_message_id`. Drafts are
    /// never listed.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the messages cannot be listed.
    fn local_copies_of(
        &self,
        account_id: &AccountId,
        internet_message_id: &str,
    ) -> Result<Vec<MessageId>, ApplicationError>;

    /// Every cached message of the conversation `message_id` belongs to,
    /// oldest first and including `message_id`, at most `limit` messages.
    /// A provided account scope constrains both the anchor and traversal.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the conversation cannot be read.
    fn conversation_message_ids(
        &self,
        message_id: &MessageId,
        limit: u32,
        account_ids: Option<&[AccountId]>,
    ) -> Result<Vec<MessageId>, ApplicationError>;

    /// Marks a message as answered or forwarded and remembers to tell the
    /// server. Returns the number of changes waiting for the server.
    ///
    /// # Errors
    ///
    /// Returns [`ApplicationError::NotFound`] for an unknown message, or a
    /// storage error when the change cannot be committed.
    fn mark_replied(
        &mut self,
        message_id: &MessageId,
        kind: ReplyKind,
    ) -> Result<u32, ApplicationError>;
}

/// Secret lookup boundary implemented inside the encrypted profile vault.
///
/// The operating-system credential store protects only the profile master key;
/// account passwords and provider tokens remain in portable encrypted storage.
pub trait SecretStore: Send + Sync {
    /// Reads a secret for an account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the encrypted secret cannot be read.
    fn get(&self, account_id: &AccountId, key: &str) -> Result<Option<String>, ApplicationError>;

    /// Creates or replaces a secret for an account.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the encrypted secret cannot be written.
    fn set(
        &mut self,
        account_id: &AccountId,
        key: &str,
        value: &str,
    ) -> Result<(), ApplicationError>;

    /// Removes a secret from the encrypted profile.
    ///
    /// # Errors
    ///
    /// Returns a storage error when the encrypted secret cannot be removed.
    fn remove(&mut self, account_id: &AccountId, key: &str) -> Result<(), ApplicationError>;
}

#[cfg(test)]
mod tests {
    use maicenta_domain::{AccountId, Mailbox, MailboxId, MailboxRole};

    use super::{ApplicationError, MailStore};

    #[derive(Default)]
    struct MemoryMailStore {
        mailboxes: Vec<Mailbox>,
    }

    impl MailStore for MemoryMailStore {
        fn list_mailboxes(&self, account_id: &AccountId) -> Result<Vec<Mailbox>, ApplicationError> {
            Ok(self
                .mailboxes
                .iter()
                .filter(|mailbox| &mailbox.account_id == account_id)
                .cloned()
                .collect())
        }

        fn list_messages(
            &self,
            _mailbox_id: &MailboxId,
            _limit: usize,
        ) -> Result<Vec<maicenta_domain::MessageSummary>, ApplicationError> {
            Ok(Vec::new())
        }

        fn list_largest_messages(
            &self,
            _account_id: &AccountId,
            _mailbox_id: Option<&MailboxId>,
            _offset: usize,
            _limit: usize,
        ) -> Result<Vec<maicenta_domain::MessageSummary>, ApplicationError> {
            Ok(Vec::new())
        }

        fn message_summary(
            &self,
            _message_id: &maicenta_domain::MessageId,
        ) -> Result<maicenta_domain::MessageSummary, ApplicationError> {
            Err(ApplicationError::NotFound)
        }

        fn search_messages(
            &self,
            _query: &super::SearchQuery,
            _include_content: bool,
            _order: super::SearchOrder,
            _limit: usize,
        ) -> Result<Vec<maicenta_domain::MessageSummary>, ApplicationError> {
            Ok(Vec::new())
        }

        fn message_body(
            &self,
            _message_id: &maicenta_domain::MessageId,
        ) -> Result<maicenta_domain::MessageBody, ApplicationError> {
            Err(ApplicationError::NotFound)
        }

        fn message_recipients(
            &self,
            _message_id: &maicenta_domain::MessageId,
        ) -> Result<maicenta_domain::MessageRecipients, ApplicationError> {
            Err(ApplicationError::NotFound)
        }

        fn list_attachments(
            &self,
            _message_id: &maicenta_domain::MessageId,
        ) -> Result<Vec<maicenta_domain::MessageAttachment>, ApplicationError> {
            Ok(Vec::new())
        }

        fn list_account_attachments(
            &self,
            _account_id: &AccountId,
        ) -> Result<Vec<maicenta_domain::MessageAttachment>, ApplicationError> {
            Ok(Vec::new())
        }

        fn attachment(
            &self,
            _attachment_id: &maicenta_domain::AttachmentId,
        ) -> Result<maicenta_domain::MessageAttachment, ApplicationError> {
            Err(ApplicationError::NotFound)
        }

        fn save_mailboxes(&mut self, mailboxes: &[Mailbox]) -> Result<(), ApplicationError> {
            self.mailboxes.extend_from_slice(mailboxes);
            Ok(())
        }

        fn save_summaries(
            &mut self,
            _messages: &[maicenta_domain::MessageSummary],
        ) -> Result<(), ApplicationError> {
            Ok(())
        }

        fn save_body(
            &mut self,
            _body: &maicenta_domain::MessageBody,
        ) -> Result<(), ApplicationError> {
            Ok(())
        }

        fn save_message(
            &mut self,
            _summary: &maicenta_domain::MessageSummary,
            _body: &maicenta_domain::MessageBody,
        ) -> Result<(), ApplicationError> {
            Ok(())
        }

        fn save_message_with_attachments(
            &mut self,
            _summary: &maicenta_domain::MessageSummary,
            _body: &maicenta_domain::MessageBody,
            _attachments: &[maicenta_domain::MessageAttachment],
        ) -> Result<(), ApplicationError> {
            Ok(())
        }

        fn update_message_state(
            &mut self,
            _message_id: &maicenta_domain::MessageId,
            _mailbox_id: &MailboxId,
            _unread: bool,
            _flagged: bool,
        ) -> Result<u32, ApplicationError> {
            Ok(0)
        }

        fn rename_mailbox(
            &mut self,
            _mailbox_id: &MailboxId,
            _display_name: &str,
        ) -> Result<(), ApplicationError> {
            Ok(())
        }

        fn delete_mailbox(
            &mut self,
            _mailbox_id: &MailboxId,
            _fallback_mailbox_id: &MailboxId,
        ) -> Result<(), ApplicationError> {
            Ok(())
        }
    }

    #[test]
    fn mail_store_port_can_be_backed_by_memory() {
        let account = AccountId::parse("personal").expect("valid id");
        let mut store = MemoryMailStore::default();
        store
            .save_mailboxes(&[Mailbox {
                id: MailboxId::parse("inbox").expect("valid id"),
                account_id: account.clone(),
                display_name: "Inbox".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");

        assert_eq!(store.list_mailboxes(&account).expect("list").len(), 1);
    }
}
