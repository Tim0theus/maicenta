//! Real IMAP/SMTP connectivity and legacy credential migration support.

mod stall;

use std::{
    collections::{HashMap, HashSet},
    fmt::{Debug, Write as _},
    sync::atomic::{AtomicBool, Ordering},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

use async_imap::{
    Client, Session,
    extensions::idle::IdleResponse,
    imap_proto::{
        BodyContentCommon, BodyContentSinglePart, BodyStructure, ContentEncoding,
        Response as ImapResponse, SectionPath,
    },
    types::{Capability, NameAttribute, UnsolicitedResponse},
};
use async_native_tls::TlsConnector;
use futures::TryStreamExt;
use keyring::Entry;
use lettre::{
    AsyncSmtpTransport, AsyncTransport, Message, Tokio1Executor,
    address::{Address as LettreAddress, Envelope},
    message::{
        Attachment, Mailbox as LettreMailbox, MultiPart, SinglePart,
        header::{ContentType, HeaderName, HeaderValue},
    },
    transport::smtp::{
        authentication::{Credentials, Mechanism},
        response::Response,
    },
};
use maicenta_domain::{
    MailAccount, MailAddress, MailboxRole, MailboxScope, MessageFlag, ReplyMarks, TransportSecurity,
};
use stall::StallGuard;
use tokio::{io::AsyncRead, io::AsyncWrite, net::TcpStream};

const KEYRING_SERVICE: &str = "org.maicenta.desktop.mail";
/// Keyword most clients (Thunderbird, Apple Mail, Dovecot sieve) use for a
/// forwarded message.
const FORWARDED_KEYWORD: &str = "$Forwarded";
const NETWORK_TIMEOUT: Duration = Duration::from_secs(30);
/// How long a server may fall silent before its connection counts as dead.
/// Searching a large mailbox takes some servers a while.
const SILENCE_LIMIT: Duration = Duration::from_secs(60);
const OPERATION_TIMEOUT: Duration = Duration::from_secs(120);
const SYNC_OPERATION_TIMEOUT: Duration = Duration::from_secs(10 * 60);
const MAX_CATALOG_MESSAGES_PER_MAILBOX: usize = 250;
const MAX_FLAG_REFRESH_PER_MAILBOX: usize = 500;
/// Cached messages whose size is looked up per mailbox and pass.
const MAX_SIZE_BACKFILL_PER_MAILBOX: usize = 2_000;
/// Cached messages per folder and pass whose threading headers are fetched.
const MAX_THREADING_BACKFILL_PER_MAILBOX: usize = 500;
const MAX_SELECTIVE_ATTACHMENT_BYTES: usize = 128 * 1024 * 1024;
const MAX_SYNC_HEADER_BYTES: usize = 256 * 1024;
const MAX_SYNC_TEXT_PARTS: usize = 4;
const MAX_SYNC_TEXT_PART_BYTES: usize = 5 * 1024 * 1024;
const MAX_SYNC_TEXT_TOTAL_BYTES: usize = 10 * 1024 * 1024;
const MAX_SYNC_INLINE_PARTS: usize = 20;
const MAX_SYNC_INLINE_PART_BYTES: usize = 3 * 1024 * 1024;
const MAX_SYNC_INLINE_TOTAL_BYTES: usize = 7 * 1024 * 1024;

/// Error returned by a mail server or the legacy native credential store.
#[derive(Debug, thiserror::Error)]
pub enum ConnectorError {
    #[error("invalid mail account configuration: {0}")]
    InvalidConfiguration(String),
    #[error("mail server connection failed: {0}")]
    Connection(String),
    #[error("mail server authentication failed: {0}")]
    Authentication(String),
    #[error("mail protocol operation failed: {0}")]
    Protocol(String),
    /// The selected mailbox is still reachable, but the exact catalogued UID
    /// has been removed from the server in the meantime.
    #[error("remote message no longer exists: {0}")]
    RemoteMessageMissing(String),
    #[error("message could not be created: {0}")]
    Message(String),
    #[error("legacy operating-system credential store failed: {0}")]
    CredentialStore(String),
}

/// A protocol error of the IMAP client, short enough to show. A response
/// the client cannot read comes with the whole response, which can hold a
/// complete mail header; only the reason is kept.
fn protocol_error(error: impl std::fmt::Display) -> ConnectorError {
    const MAX_CHARS: usize = 300;
    let text = error.to_string();
    let text = match text.split_once(" during parsing of ") {
        Some((reason, _)) => {
            let reason = reason
                .split_once("input: [")
                .map_or(reason, |(start, _)| start.trim_end_matches(['(', ' ']));
            format!("the server sent a response that could not be read ({reason})")
        }
        None => text,
    };
    let mut short = text.chars().take(MAX_CHARS).collect::<String>();
    if short.len() < text.len() {
        short.push('…');
    }
    ConnectorError::Protocol(short)
}

/// Authentication material supplied by the encrypted profile vault.
///
/// OAuth access tokens are deliberately handled like passwords: they are
/// borrowed only for the duration of a connector operation and never logged.
#[derive(Clone, Copy)]
pub enum MailCredential<'a> {
    Password(&'a str),
    OAuth2AccessToken(&'a str),
}

impl Debug for MailCredential<'_> {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        formatter
            .debug_tuple(match self {
                Self::Password(_) => "Password",
                Self::OAuth2AccessToken(_) => "OAuth2AccessToken",
            })
            .field(&"[REDACTED]")
            .finish()
    }
}

impl MailCredential<'_> {
    fn secret(self) -> String {
        match self {
            Self::Password(value) | Self::OAuth2AccessToken(value) => value.to_owned(),
        }
    }
}

struct XOAuth2Authenticator<'a> {
    username: &'a str,
    access_token: &'a str,
}

impl async_imap::Authenticator for XOAuth2Authenticator<'_> {
    type Response = Vec<u8>;

    fn process(&mut self, _challenge: &[u8]) -> Self::Response {
        format!(
            "user={}\u{1}auth=Bearer {}\u{1}\u{1}",
            self.username, self.access_token
        )
        .into_bytes()
    }
}

/// One provider mailbox discovered through IMAP.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMailbox {
    pub remote_name: String,
    pub role: MailboxRole,
}

/// One message whose displayable MIME parts were selectively downloaded.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMessage {
    pub remote_mailbox: String,
    pub mailbox_role: MailboxRole,
    pub uid_validity: u32,
    pub uid: u32,
    pub flags: Vec<MessageFlag>,
    /// Complete or selectively reconstructed MIME input for the safe renderer.
    pub renderable_message: Vec<u8>,
    pub attachments: Vec<RemoteAttachmentPart>,
    pub catalog_complete: bool,
    /// Whether this synchronization pass attempted to fetch displayable body
    /// parts instead of cataloguing headers only.
    pub body_requested: bool,
    /// False when a declared display part was omitted or not returned by the
    /// server. Attachments are intentionally excluded and do not affect this.
    pub body_complete: bool,
    /// `RFC822.SIZE` of the complete message on the server.
    pub size_bytes: Option<u64>,
}

/// Result of one bounded IMAP IDLE wait on a selected mailbox.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct IdleWaitResult {
    /// Whether the server advertises RFC 2177 IDLE.
    pub idle_supported: bool,
    /// Whether the server advertises QRESYNC for the subsequent delta sync.
    pub qresync_supported: bool,
    /// True when the server sent a mailbox change notification.
    pub changed: bool,
}

/// Metadata needed to fetch one non-inline MIME part without transferring the
/// complete message again.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteAttachmentPart {
    pub section: String,
    pub file_name: String,
    pub content_type: String,
    pub decoded_size_hint: u64,
    pub transfer_encoding: String,
}

/// Cached server identity used to avoid downloading an unchanged message.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct KnownRemoteMessage {
    pub local_key: String,
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid: u32,
    pub needs_catalog_refresh: bool,
    pub needs_body_refresh: bool,
    /// Details cached copies from older versions still lack.
    pub missing: MissingDetails,
}

/// Details of a cached message that a sync pass fills in later.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct MissingDetails {
    /// The message was cached before its `RFC822.SIZE` was recorded.
    pub size: bool,
    /// The message was cached before its threading headers were recorded.
    pub threading: bool,
}

/// The `Message-ID`, `In-Reply-To` and `References` header lines of a
/// message cached before they were recorded.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteThreadingHeader {
    pub local_key: String,
    pub header: Vec<u8>,
}

/// Persisted mailbox state used to select a cheap incremental IMAP path.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMailboxCheckpoint {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid_next: Option<u32>,
    pub highest_modseq: Option<u64>,
    pub catalog_complete: bool,
    pub force_full_reconcile: bool,
}

/// Server flag snapshot for a message whose body is already cached.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteFlagUpdate {
    pub local_key: String,
    pub flags: Vec<MessageFlag>,
    /// Size of the complete message on the server, when it was reported.
    pub size_bytes: Option<u64>,
}

/// Complete UID snapshot for one mailbox selected during this pass.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMailboxState {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid_next: Option<u32>,
    pub highest_modseq: Option<u64>,
    pub active_uids: Vec<u32>,
    /// True only when `active_uids` is a complete mailbox snapshot that may be
    /// used to remove stale local rows.
    pub full_reconcile: bool,
    /// UIDs confirmed as deleted by a successful QRESYNC VANISHED response.
    pub vanished_uids: Vec<u32>,
    pub qresync_used: bool,
    /// Messages whose compact headers still need to be added to the local
    /// search catalogue during a later synchronization pass.
    pub catalog_remaining: usize,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum RenderablePartRole {
    Text,
    InlineImage,
}

#[derive(Clone, Debug, Eq, PartialEq)]
struct RenderablePart {
    section: String,
    path: Vec<u32>,
    mime_headers: Vec<u8>,
    role: RenderablePartRole,
    maximum_bytes: usize,
}

#[derive(Clone, Debug, Eq, PartialEq)]
enum ValidatedSectionPath {
    Text,
    Part(Vec<u32>),
}

#[derive(Debug)]
struct PendingRemoteMessage {
    uid: u32,
    flags: Vec<MessageFlag>,
    size_bytes: Option<u64>,
    header: Vec<u8>,
    attachments: Vec<RemoteAttachmentPart>,
    renderable_parts: Vec<RenderablePart>,
    body_complete: bool,
}

/// Result of one bounded incoming-mail synchronization.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ImapSyncResult {
    pub mailboxes: Vec<RemoteMailbox>,
    pub messages: Vec<RemoteMessage>,
    pub flag_updates: Vec<RemoteFlagUpdate>,
    pub mailbox_states: Vec<RemoteMailboxState>,
    pub threading_headers: Vec<RemoteThreadingHeader>,
}

#[derive(Debug)]
struct MailboxFetchResult {
    messages: Vec<RemoteMessage>,
    flag_updates: Vec<RemoteFlagUpdate>,
    state: RemoteMailboxState,
    threading_headers: Vec<RemoteThreadingHeader>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
struct SyncCapabilities {
    condstore: bool,
    qresync: bool,
}

/// One compacted local change that should be applied to an IMAP message.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMutation {
    pub local_key: String,
    pub source_mailbox: String,
    pub target_mailbox: Option<String>,
    pub uid_validity: u32,
    pub remote_uid: u32,
    pub seen: bool,
    pub flagged: bool,
    /// Adds `\Answered` and the `$Forwarded` keyword.
    pub marks: ReplyMarks,
    /// The message's `Message-ID` header. A move uses it to find the
    /// message's new UID in the target mailbox.
    pub internet_message_id: Option<String>,
}

/// One successfully applied mutation.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppliedMutation {
    pub local_key: String,
    pub moved: bool,
    /// Where a moved message now lives on the server, when that is known.
    /// The caller can then keep its local copy instead of downloading the
    /// message again.
    pub moved_to: Option<MovedMessage>,
}

/// The server identity of a message after a move.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum MovedMessage {
    /// The new UID inside the target IMAP mailbox.
    Imap {
        remote_mailbox: String,
        uid_validity: u32,
        uid: u32,
    },
    /// The provider ID inside the target folder.
    Provider { remote_mailbox: String, id: String },
}

/// One mutation retained for a later retry.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct FailedMutation {
    pub local_key: String,
    pub error: String,
}

/// A mailbox the user emptied: every message up to `max_uid` is removed
/// from the server. Messages that arrived later have higher UIDs and stay.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMailboxPurge {
    pub remote_mailbox: String,
    /// UID validity and highest UID known when the mailbox was emptied;
    /// `None` when the mailbox was never synchronized, so nothing of it was
    /// shown or can be purged.
    pub uid_validity: Option<u32>,
    pub max_uid: Option<u32>,
}

/// Per-mailbox outcome of purging emptied mailboxes.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct PurgeReport {
    pub purged: Vec<String>,
    pub failed: Vec<FailedMutation>,
}

/// One message the user deleted for good, addressed where the server has it.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteMessageDeletion {
    pub local_key: String,
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid: u32,
}

/// Per-message outcome of deleting messages for good.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct DeletionReport {
    pub deleted: Vec<String>,
    pub failed: Vec<FailedMutation>,
    /// No server changes were made; keep the requests pending.
    pub scoped_expunge_unavailable: bool,
}

/// Per-message outcome of applying a persistent mutation queue.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MutationReport {
    pub applied: Vec<AppliedMutation>,
    pub failed: Vec<FailedMutation>,
}

/// Stable IMAP identity of one uploaded draft.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteDraftIdentity {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub remote_uid: u32,
}

/// One durable local draft action to apply through IMAP.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteDraftOperation {
    pub local_key: String,
    pub target_mailbox: String,
    pub previous_remote: Option<RemoteDraftIdentity>,
    /// `None` removes the previous server draft without uploading a successor.
    pub message: Option<OutgoingMessage>,
}

/// One successfully applied draft action.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AppliedDraftOperation {
    pub local_key: String,
    pub uploaded_remote: Option<RemoteDraftIdentity>,
}

/// Per-draft outcome of applying the persistent draft queue.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct DraftOperationReport {
    pub applied: Vec<AppliedDraftOperation>,
    pub failed: Vec<FailedMutation>,
}

/// One validated attachment ready for MIME encoding.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct OutgoingAttachment {
    pub file_name: String,
    pub content_type: String,
    pub body: Vec<u8>,
    /// Set for an image shown inside the HTML body, which refers to it as
    /// `cid:<content_id>`. Such parts travel with the HTML in a
    /// `multipart/related` part instead of being listed as attachments.
    pub content_id: Option<String>,
}

/// Complete provider-independent message passed to SMTP submission.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct OutgoingMessage {
    /// Sender address chosen in the composer: the account's primary address
    /// or one of its configured aliases. `None` sends from the primary
    /// address. Any other address is rejected before submission.
    pub from_address: Option<String>,
    pub to: Vec<String>,
    pub cc: Vec<String>,
    pub bcc: Vec<String>,
    pub subject: String,
    pub plain_text: String,
    pub sanitized_html: String,
    pub attachments: Vec<OutgoingAttachment>,
    pub high_importance: bool,
    /// `Message-ID` of the message this one answers.
    pub in_reply_to: Option<String>,
    /// `Message-ID`s of the earlier messages of the conversation, oldest
    /// first.
    pub references: Vec<String>,
}

/// Whether `value` looks like one `<local@domain>` message identifier that
/// can be written into a header unchanged.
#[must_use]
pub fn is_message_id(value: &str) -> bool {
    value.len() <= 998
        && value.starts_with('<')
        && value.ends_with('>')
        && value.contains('@')
        && value
            .bytes()
            .all(|byte| byte.is_ascii_graphic() && !matches!(byte, b'"' | b'\\'))
}

/// Loads an account password from the legacy per-account keychain layout.
///
/// New and migrated credentials live inside the encrypted profile vault. This
/// adapter remains temporarily so existing alpha profiles can be upgraded.
///
/// # Errors
///
/// Returns [`ConnectorError::CredentialStore`] when no credential is present
/// or the native store cannot be accessed.
pub fn load_legacy_password(account: &MailAccount) -> Result<String, ConnectorError> {
    password_entry(account)?
        .get_password()
        .map_err(|error| ConnectorError::CredentialStore(error.to_string()))
}

/// Removes an account password from the legacy per-account keychain layout.
///
/// A missing credential is treated as already deleted.
///
/// # Errors
///
/// Returns [`ConnectorError::CredentialStore`] when the native store cannot
/// be accessed or rejects the deletion.
pub fn delete_legacy_password(account: &MailAccount) -> Result<(), ConnectorError> {
    match password_entry(account)?.delete_credential() {
        Ok(()) | Err(keyring::Error::NoEntry) => Ok(()),
        Err(error) => Err(ConnectorError::CredentialStore(error.to_string())),
    }
}

/// Verifies both IMAP authentication and the SMTP connection without sending.
///
/// # Errors
///
/// Returns a categorized connection, authentication, or protocol error.
pub async fn test_account(
    account: &MailAccount,
    credential: MailCredential<'_>,
) -> Result<(), ConnectorError> {
    tokio::time::timeout(OPERATION_TIMEOUT, test_account_inner(account, credential))
        .await
        .map_err(|_| ConnectorError::Connection("account test timed out".into()))?
}

async fn test_account_inner(
    account: &MailAccount,
    credential: MailCredential<'_>,
) -> Result<(), ConnectorError> {
    validate_account(account)?;
    match account.imap_security {
        TransportSecurity::Tls => {
            let mut session = login_imap_tls(account, credential).await?;
            session.logout().await.map_err(protocol_error)?;
        }
        TransportSecurity::StartTls => {
            let mut session = login_imap_starttls(account, credential).await?;
            session.logout().await.map_err(protocol_error)?;
        }
    }

    let smtp = smtp_transport(account, credential)?;
    let connected = smtp
        .test_connection()
        .await
        .map_err(|error| ConnectorError::Connection(error.to_string()))?;
    if connected {
        Ok(())
    } else {
        Err(ConnectorError::Connection(
            "SMTP server rejected the connection test".into(),
        ))
    }
}

/// Lists subscribed provider folders, progressively catalogues compact
/// metadata from every selectable mailbox, and downloads recent message
/// bodies while prioritizing the standard folders.
///
/// `message_limit_per_mailbox` is bounded to 50 to prevent an accidental body
/// download of an entire account. Independently, up to 250 unknown headers and
/// attachment metadata records per mailbox are catalogued during each pass;
/// the caller can immediately continue while `catalog_remaining` is non-zero.
///
/// `scope` picks the mailboxes, so the inbox can be checked for new mail
/// while the other mailboxes are still being synchronized. Once `stop` is
/// set, the pass ends before the next mailbox. The result carries states and
/// messages only for the mailboxes synchronized so far, so the caller can
/// save it as usual.
///
/// # Errors
///
/// Returns a categorized connection, authentication, or protocol error.
pub async fn synchronize_mailboxes(
    account: &MailAccount,
    credential: MailCredential<'_>,
    known_messages: &[KnownRemoteMessage],
    mailbox_checkpoints: &[RemoteMailboxCheckpoint],
    message_limit_per_mailbox: usize,
    scope: MailboxScope,
    stop: &AtomicBool,
) -> Result<ImapSyncResult, ConnectorError> {
    tokio::time::timeout(
        SYNC_OPERATION_TIMEOUT,
        synchronize_mailboxes_inner(
            account,
            credential,
            known_messages,
            mailbox_checkpoints,
            message_limit_per_mailbox,
            scope,
            stop,
        ),
    )
    .await
    .map_err(|_| ConnectorError::Connection("IMAP synchronization timed out".into()))?
}

/// Downloads one validated MIME section through `BODY.PEEK` without changing
/// the message's read state.
///
/// The caller must verify and decode the recorded transfer encoding. The
/// connector verifies mailbox UIDVALIDITY and the exact UID before returning
/// no more than 128 MiB of encoded section data.
///
/// # Errors
///
/// Returns a categorized validation, authentication, connection, or protocol
/// error when the recorded remote identity is stale or the server response is
/// incomplete.
pub async fn download_attachment_part(
    account: &MailAccount,
    credential: MailCredential<'_>,
    remote_mailbox: &str,
    uid_validity: u32,
    uid: u32,
    section: &str,
) -> Result<Vec<u8>, ConnectorError> {
    let section_path = validated_section_path(section)?;
    tokio::time::timeout(
        OPERATION_TIMEOUT,
        download_attachment_part_inner(
            account,
            credential,
            remote_mailbox,
            uid_validity,
            uid,
            section,
            section_path,
        ),
    )
    .await
    .map_err(|_| ConnectorError::Connection("attachment download timed out".into()))?
}

/// Downloads the displayable parts of one previously catalogued message.
///
/// The exact UID and UIDVALIDITY are verified before bounded `BODY.PEEK`
/// requests are issued, so opening an old header-only search result does not
/// require downloading neighbouring messages or attachment bodies.
///
/// # Errors
///
/// Returns a categorized validation, authentication, connection, or protocol
/// error when the remote identity is stale or the message cannot be fetched.
pub async fn download_message_content(
    account: &MailAccount,
    credential: MailCredential<'_>,
    remote_mailbox: &str,
    uid_validity: u32,
    uid: u32,
) -> Result<RemoteMessage, ConnectorError> {
    validate_account(account)?;
    if remote_mailbox.is_empty() || uid == 0 {
        return Err(ConnectorError::InvalidConfiguration(
            "remote message identity is incomplete".into(),
        ));
    }
    tokio::time::timeout(OPERATION_TIMEOUT, async {
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let result = download_message_content_in_session(
                    &mut session,
                    remote_mailbox,
                    uid_validity,
                    uid,
                )
                .await;
                let _ = session.logout().await;
                result
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let result = download_message_content_in_session(
                    &mut session,
                    remote_mailbox,
                    uid_validity,
                    uid,
                )
                .await;
                let _ = session.logout().await;
                result
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("message download timed out".into()))?
}

/// Messages of one folder whose displayable parts are wanted, newest first.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteBodyRequest {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uids: Vec<u32>,
}

/// One server copy of a message that the server no longer returned.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MissingRemoteMessage {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid: u32,
}

/// Result of a bounded batch download of message texts.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct DownloadedBodies {
    pub messages: Vec<RemoteMessage>,
    /// Requested messages the server did not return, usually because they
    /// were deleted there in the meantime.
    pub missing: Vec<MissingRemoteMessage>,
}

/// How many messages one `UID FETCH` of a batch download asks for.
const BODY_DOWNLOAD_CHUNK: usize = 25;

/// Downloads the displayable parts of many catalogued messages through one
/// IMAP connection, for example to keep mail readable offline.
///
/// The requests are worked through in order until `stop` is set or
/// `time_budget` is used up; what was downloaded until then is returned.
/// A folder that cannot be selected, or whose UIDVALIDITY changed, is
/// skipped: the regular synchronization takes care of it.
///
/// # Errors
///
/// Returns a categorized connection, authentication, or protocol error when
/// nothing could be downloaded.
pub async fn download_message_bodies(
    account: &MailAccount,
    credential: MailCredential<'_>,
    requests: &[RemoteBodyRequest],
    stop: &AtomicBool,
    time_budget: Duration,
) -> Result<DownloadedBodies, ConnectorError> {
    validate_account(account)?;
    if requests.iter().all(|request| request.uids.is_empty()) {
        return Ok(DownloadedBodies::default());
    }
    let deadline = tokio::time::Instant::now() + time_budget;
    tokio::time::timeout(time_budget.saturating_add(OPERATION_TIMEOUT), async {
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let result =
                    download_bodies_in_session(&mut session, requests, stop, deadline).await;
                let _ = session.logout().await;
                result
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let result =
                    download_bodies_in_session(&mut session, requests, stop, deadline).await;
                let _ = session.logout().await;
                result
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("message download timed out".into()))?
}

async fn download_bodies_in_session<T>(
    session: &mut Session<T>,
    requests: &[RemoteBodyRequest],
    stop: &AtomicBool,
    deadline: tokio::time::Instant,
) -> Result<DownloadedBodies, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let mut downloaded = DownloadedBodies::default();
    let out_of_time = || stop.load(Ordering::Relaxed) || tokio::time::Instant::now() >= deadline;
    'requests: for request in requests {
        if out_of_time() {
            break;
        }
        if request.uids.is_empty() {
            continue;
        }
        let Ok(selected) = session.select(&request.remote_mailbox).await else {
            continue;
        };
        if selected.uid_validity.unwrap_or_default() != request.uid_validity {
            continue;
        }
        let mailbox = RemoteMailbox {
            remote_name: request.remote_mailbox.clone(),
            role: MailboxRole::Custom,
        };
        for chunk in request.uids.chunks(BODY_DOWNLOAD_CHUNK) {
            if out_of_time() {
                break 'requests;
            }
            let pending = match fetch_pending_message_metadata(session, chunk).await {
                Ok(pending) => pending,
                // Keep what arrived so far; the next call continues.
                Err(_) if !downloaded.messages.is_empty() => break 'requests,
                Err(error) => return Err(error),
            };
            let returned = pending
                .iter()
                .map(|message| message.uid)
                .collect::<HashSet<_>>();
            downloaded
                .missing
                .extend(
                    chunk
                        .iter()
                        .filter(|uid| !returned.contains(uid))
                        .map(|uid| MissingRemoteMessage {
                            remote_mailbox: request.remote_mailbox.clone(),
                            uid_validity: request.uid_validity,
                            uid: *uid,
                        }),
                );
            for message in pending {
                downloaded.messages.push(
                    fetch_selective_message_parts(session, &mailbox, request.uid_validity, message)
                        .await,
                );
            }
        }
    }
    Ok(downloaded)
}

/// What a server search looks for. Every part must match; each value is
/// searched as a substring, as IMAP `SEARCH` does.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct RemoteSearchCriteria {
    /// Words searched in the header and the text of a message.
    pub words: Vec<String>,
    pub from: Vec<String>,
    /// Searched among the recipients and the copies.
    pub to: Vec<String>,
    pub subject: Vec<String>,
    /// Searched in the text of a message only.
    pub body: Vec<String>,
    /// Only messages received at or after this time, rounded down to its day.
    pub since_ms: Option<i64>,
    /// Only messages received before this time, rounded up to the next day.
    pub before_ms: Option<i64>,
}

impl RemoteSearchCriteria {
    /// Whether the search looks at the text of messages, which only the
    /// server has for mail that was catalogued with its header only.
    #[must_use]
    pub fn searches_text(&self) -> bool {
        !self.words.is_empty() || !self.body.is_empty()
    }
}

/// One folder to search on the server, as it was catalogued.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteSearchFolder {
    pub remote_mailbox: String,
    pub uid_validity: u32,
}

/// The messages of one folder that match a server search.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteSearchHits {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uids: Vec<u32>,
}

/// Searches `folders` on the server through one IMAP connection, in order,
/// until `stop` is set or `time_budget` is used up.
///
/// Values the server cannot search for, such as words with umlauts on a
/// server without UTF-8 search, are left out of that folder's search, so
/// the hits may include more than asked for but never less. A folder that
/// cannot be opened, or whose UIDVALIDITY changed, is skipped.
///
/// # Errors
///
/// Returns a categorized connection, authentication, or protocol error when
/// no folder could be searched.
pub async fn search_remote_messages(
    account: &MailAccount,
    credential: MailCredential<'_>,
    folders: &[RemoteSearchFolder],
    criteria: &RemoteSearchCriteria,
    stop: &AtomicBool,
    time_budget: Duration,
) -> Result<Vec<RemoteSearchHits>, ConnectorError> {
    validate_account(account)?;
    let Some(query) = imap_search_query(criteria, false) else {
        return Ok(Vec::new());
    };
    let ascii_query = imap_search_query(criteria, true);
    if folders.is_empty() {
        return Ok(Vec::new());
    }
    let deadline = tokio::time::Instant::now() + time_budget;
    tokio::time::timeout(time_budget.saturating_add(OPERATION_TIMEOUT), async {
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let result = search_in_session(
                    &mut session,
                    folders,
                    &query,
                    ascii_query.as_deref(),
                    stop,
                    deadline,
                )
                .await;
                let _ = session.logout().await;
                result
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let result = search_in_session(
                    &mut session,
                    folders,
                    &query,
                    ascii_query.as_deref(),
                    stop,
                    deadline,
                )
                .await;
                let _ = session.logout().await;
                result
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("server search timed out".into()))?
}

async fn search_in_session<T>(
    session: &mut Session<T>,
    folders: &[RemoteSearchFolder],
    query: &str,
    ascii_query: Option<&str>,
    stop: &AtomicBool,
    deadline: tokio::time::Instant,
) -> Result<Vec<RemoteSearchHits>, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let mut hits = Vec::new();
    let mut last_error = None;
    // Once a server rejected UTF-8, its other folders use the fallback too.
    let mut query = Some(query);
    for folder in folders {
        if stop.load(Ordering::Relaxed) || tokio::time::Instant::now() >= deadline {
            break;
        }
        let Ok(selected) = session.examine(&folder.remote_mailbox).await else {
            continue;
        };
        if selected.uid_validity.unwrap_or_default() != folder.uid_validity {
            continue;
        }
        let mut found = None;
        for attempt in [query, ascii_query].into_iter().flatten() {
            match session.uid_search(attempt).await {
                Ok(uids) => {
                    found = Some(uids);
                    break;
                }
                Err(error) => {
                    last_error = Some(protocol_error(error));
                    if query == Some(attempt) && ascii_query.is_some_and(|ascii| ascii != attempt) {
                        query = ascii_query;
                    } else {
                        break;
                    }
                }
            }
        }
        if let Some(uids) = found {
            let mut uids = uids.into_iter().collect::<Vec<_>>();
            uids.sort_unstable_by(|left, right| right.cmp(left));
            hits.push(RemoteSearchHits {
                remote_mailbox: folder.remote_mailbox.clone(),
                uid_validity: folder.uid_validity,
                uids,
            });
        }
    }
    match last_error {
        Some(error) if hits.is_empty() => Err(error),
        _ => Ok(hits),
    }
}

/// The IMAP `SEARCH` criteria for `criteria`, or `None` when nothing is
/// searched for. Values with other than ASCII letters ask for UTF-8; with
/// `ascii_only` they are left out instead, for servers that refuse it.
fn imap_search_query(criteria: &RemoteSearchCriteria, ascii_only: bool) -> Option<String> {
    let mut parts = Vec::new();
    let mut utf8 = false;
    let mut add = |key: &str, values: &[String]| {
        for value in values {
            let Some(quoted) = imap_search_string(value) else {
                continue;
            };
            if !value.is_ascii() {
                if ascii_only {
                    continue;
                }
                utf8 = true;
            }
            parts.push(match key {
                "TO" => format!("OR TO {quoted} CC {quoted}"),
                key => format!("{key} {quoted}"),
            });
        }
    };
    add("TEXT", &criteria.words);
    add("FROM", &criteria.from);
    add("TO", &criteria.to);
    add("SUBJECT", &criteria.subject);
    add("BODY", &criteria.body);
    if parts.is_empty() {
        return None;
    }
    if let Some(since) = criteria.since_ms {
        parts.push(format!(
            "SINCE {}",
            imap_search_date(since.div_euclid(DAY_MS))
        ));
    }
    if let Some(before) = criteria.before_ms {
        // A day later, so a message late on the last day in another time
        // zone is still found; the local search narrows it down exactly.
        let day = before.div_euclid(DAY_MS) + i64::from(before.rem_euclid(DAY_MS) != 0) + 1;
        parts.push(format!("BEFORE {}", imap_search_date(day)));
    }
    let charset = if utf8 { "CHARSET UTF-8 " } else { "" };
    Some(format!("{charset}{}", parts.join(" ")))
}

const DAY_MS: i64 = 86_400_000;

/// `value` as an IMAP quoted string, or `None` when it has nothing to search
/// for. Line breaks and other control characters cannot be quoted.
fn imap_search_string(value: &str) -> Option<String> {
    let cleaned = value
        .chars()
        .map(|character| {
            if character.is_control() {
                ' '
            } else {
                character
            }
        })
        .collect::<String>();
    let cleaned = cleaned.trim();
    if cleaned.is_empty() {
        return None;
    }
    Some(format!(
        "\"{}\"",
        cleaned.replace('\\', "\\\\").replace('"', "\\\"")
    ))
}

/// The IMAP date, such as `1-Mar-2025`, of a day counted from 1970-01-01.
fn imap_search_date(days: i64) -> String {
    const MONTHS: [&str; 12] = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ];
    // Howard Hinnant's civil_from_days.
    let shifted = days + 719_468;
    let era = shifted.div_euclid(146_097);
    let day_of_era = shifted - era * 146_097;
    let year_of_era =
        (day_of_era - day_of_era / 1_460 + day_of_era / 36_524 - day_of_era / 146_096) / 365;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_index = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_index + 2) / 5 + 1;
    let month = if month_index < 10 {
        month_index + 3
    } else {
        month_index - 9
    };
    let year = year_of_era + era * 400 + i64::from(month <= 2);
    let month_name = usize::try_from(month - 1)
        .ok()
        .and_then(|index| MONTHS.get(index))
        .copied()
        .unwrap_or("Jan");
    format!("{day}-{month_name}-{year}")
}

/// One attachment section of a catalogued message.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RemoteAttachmentRequest {
    pub remote_mailbox: String,
    pub uid_validity: u32,
    pub uid: u32,
    pub section: String,
}

/// Downloads several attachment sections through one IMAP connection, in
/// order, until `stop` is set or `time_budget` is used up.
///
/// Each finished request is returned with its index into `requests` and its
/// own result, so one broken attachment does not hold up the others. The
/// caller must decode the recorded transfer encoding.
///
/// # Errors
///
/// Returns a categorized connection or authentication error when no
/// connection can be established.
pub async fn download_attachment_parts(
    account: &MailAccount,
    credential: MailCredential<'_>,
    requests: &[RemoteAttachmentRequest],
    stop: &AtomicBool,
    time_budget: Duration,
) -> Result<Vec<(usize, Result<Vec<u8>, ConnectorError>)>, ConnectorError> {
    validate_account(account)?;
    if requests.is_empty() {
        return Ok(Vec::new());
    }
    let deadline = tokio::time::Instant::now() + time_budget;
    tokio::time::timeout(time_budget.saturating_add(OPERATION_TIMEOUT), async {
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let results =
                    download_attachments_in_session(&mut session, requests, stop, deadline).await;
                let _ = session.logout().await;
                Ok(results)
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let results =
                    download_attachments_in_session(&mut session, requests, stop, deadline).await;
                let _ = session.logout().await;
                Ok(results)
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("attachment download timed out".into()))?
}

async fn download_attachments_in_session<T>(
    session: &mut Session<T>,
    requests: &[RemoteAttachmentRequest],
    stop: &AtomicBool,
    deadline: tokio::time::Instant,
) -> Vec<(usize, Result<Vec<u8>, ConnectorError>)>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let mut results = Vec::with_capacity(requests.len());
    for (index, request) in requests.iter().enumerate() {
        if stop.load(Ordering::Relaxed) || tokio::time::Instant::now() >= deadline {
            break;
        }
        let result = match validated_section_path(&request.section) {
            Ok(section_path) => {
                download_attachment_in_session(
                    session,
                    &request.remote_mailbox,
                    request.uid_validity,
                    request.uid,
                    &request.section,
                    section_path,
                )
                .await
            }
            Err(error) => Err(error),
        };
        let connection_lost = matches!(result, Err(ConnectorError::Connection(_)));
        results.push((index, result));
        if connection_lost {
            break;
        }
    }
    results
}

/// Waits for an RFC 2177 IDLE notification on one selected mailbox.
///
/// The connection is deliberately bounded and closed after each result. The
/// caller can reissue the wait, switch folders, or stop cleanly when the app is
/// suspended. Servers without IDLE return an unsupported result so callers can
/// retain polling as a fallback.
///
/// # Errors
///
/// Returns a categorized connection, authentication, or protocol error when
/// the account cannot enter or leave IDLE cleanly.
pub async fn wait_for_mailbox_change(
    account: &MailAccount,
    credential: MailCredential<'_>,
    remote_mailbox: &str,
    known: Option<(u32, u32)>,
    timeout: Duration,
) -> Result<IdleWaitResult, ConnectorError> {
    validate_account(account)?;
    if remote_mailbox.is_empty() {
        return Err(ConnectorError::InvalidConfiguration(
            "remote mailbox is required for IDLE".into(),
        ));
    }
    let timeout = timeout.clamp(Duration::from_secs(15), Duration::from_secs(120));
    // Silence is normal while waiting for new mail.
    let silence = timeout + SILENCE_LIMIT;
    match account.imap_security {
        TransportSecurity::Tls => {
            let session = login_imap_tls_waiting(account, credential, silence).await?;
            wait_for_mailbox_change_in_session(session, remote_mailbox, known, timeout).await
        }
        TransportSecurity::StartTls => {
            let session = login_imap_starttls_waiting(account, credential, silence).await?;
            wait_for_mailbox_change_in_session(session, remote_mailbox, known, timeout).await
        }
    }
}

/// Whether the mailbox got mail since the profile saw it with the `known`
/// UIDVALIDITY and UIDNEXT: IDLE announces only what arrives from now on, not
/// what came between two waits.
fn has_unseen_arrivals(
    known: Option<(u32, u32)>,
    uid_validity: Option<u32>,
    uid_next: Option<u32>,
) -> bool {
    let (Some((known_validity, known_next)), Some(uid_validity), Some(uid_next)) =
        (known, uid_validity, uid_next)
    else {
        return false;
    };
    uid_validity == known_validity && uid_next > known_next
}

async fn wait_for_mailbox_change_in_session<T>(
    mut session: Session<T>,
    remote_mailbox: &str,
    known: Option<(u32, u32)>,
    timeout: Duration,
) -> Result<IdleWaitResult, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let capabilities = session.capabilities().await.map_err(protocol_error)?;
    let idle_supported = capabilities.has_str("IDLE");
    let qresync_advertised = capabilities.has_str("QRESYNC");
    let qresync_supported = qresync_advertised
        && session
            .run_command_and_check_ok("ENABLE QRESYNC")
            .await
            .is_ok();
    if !idle_supported {
        let _ = session.logout().await;
        return Ok(IdleWaitResult {
            idle_supported: false,
            qresync_supported,
            changed: false,
        });
    }
    let selected = session
        .select(remote_mailbox)
        .await
        .map_err(protocol_error)?;
    if has_unseen_arrivals(known, selected.uid_validity, selected.uid_next) {
        let _ = session.logout().await;
        return Ok(IdleWaitResult {
            idle_supported,
            qresync_supported,
            changed: true,
        });
    }
    let mut idle = session.idle();
    idle.init().await.map_err(protocol_error)?;
    let response = {
        let (wait, _interrupt) = idle.wait_with_timeout(timeout);
        wait.await
            .map_err(|error| ConnectorError::Connection(error.to_string()))?
    };
    let mut session = idle.done().await.map_err(protocol_error)?;
    let _ = session.logout().await;
    Ok(IdleWaitResult {
        idle_supported,
        qresync_supported,
        changed: matches!(response, IdleResponse::NewData(_)),
    })
}

async fn download_message_content_in_session<T>(
    session: &mut Session<T>,
    remote_mailbox: &str,
    uid_validity: u32,
    uid: u32,
) -> Result<RemoteMessage, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(remote_mailbox)
        .await
        .map_err(protocol_error)?;
    if selected.uid_validity.unwrap_or_default() != uid_validity {
        return Err(ConnectorError::Protocol(
            "UIDVALIDITY changed; the catalogued message is stale".into(),
        ));
    }
    let mut pending = fetch_pending_message_metadata(session, &[uid]).await?;
    let pending = pending
        .pop()
        .filter(|message| message.uid == uid)
        .ok_or_else(|| {
            ConnectorError::RemoteMessageMissing("message UID no longer exists".into())
        })?;
    let mailbox = RemoteMailbox {
        remote_name: remote_mailbox.to_owned(),
        role: MailboxRole::Custom,
    };
    Ok(fetch_selective_message_parts(session, &mailbox, uid_validity, pending).await)
}

async fn download_attachment_part_inner(
    account: &MailAccount,
    credential: MailCredential<'_>,
    remote_mailbox: &str,
    uid_validity: u32,
    uid: u32,
    section: &str,
    section_path: ValidatedSectionPath,
) -> Result<Vec<u8>, ConnectorError> {
    validate_account(account)?;
    match account.imap_security {
        TransportSecurity::Tls => {
            let mut session = login_imap_tls(account, credential).await?;
            let result = download_attachment_in_session(
                &mut session,
                remote_mailbox,
                uid_validity,
                uid,
                section,
                section_path,
            )
            .await;
            let _ = session.logout().await;
            result
        }
        TransportSecurity::StartTls => {
            let mut session = login_imap_starttls(account, credential).await?;
            let result = download_attachment_in_session(
                &mut session,
                remote_mailbox,
                uid_validity,
                uid,
                section,
                section_path,
            )
            .await;
            let _ = session.logout().await;
            result
        }
    }
}

async fn download_attachment_in_session<T>(
    session: &mut Session<T>,
    remote_mailbox: &str,
    uid_validity: u32,
    uid: u32,
    section: &str,
    section_path: ValidatedSectionPath,
) -> Result<Vec<u8>, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(remote_mailbox)
        .await
        .map_err(protocol_error)?;
    if selected.uid_validity.unwrap_or_default() != uid_validity {
        return Err(ConnectorError::Protocol(
            "mailbox UIDVALIDITY changed; synchronize before downloading the attachment".into(),
        ));
    }
    let stream = session
        .uid_fetch(
            uid.to_string(),
            format!(
                "(UID BODY.PEEK[{section}]<0.{}>)",
                MAX_SELECTIVE_ATTACHMENT_BYTES + 1
            ),
        )
        .await
        .map_err(protocol_error)?;
    let fetched = stream
        .try_collect::<Vec<_>>()
        .await
        .map_err(protocol_error)?;
    let bytes = fetched
        .iter()
        .find(|message| message.uid == Some(uid))
        .and_then(|message| match &section_path {
            ValidatedSectionPath::Text => message.text(),
            ValidatedSectionPath::Part(path) => {
                message.section(&SectionPath::Part(path.clone(), None))
            }
        })
        .ok_or_else(|| ConnectorError::Protocol("attachment section was not returned".into()))?;
    if bytes.len() > MAX_SELECTIVE_ATTACHMENT_BYTES {
        return Err(ConnectorError::Protocol(
            "attachment section exceeds the 128 MiB download limit".into(),
        ));
    }
    Ok(bytes.to_vec())
}

fn validated_section_path(section: &str) -> Result<ValidatedSectionPath, ConnectorError> {
    if section == "TEXT" {
        return Ok(ValidatedSectionPath::Text);
    }
    if section.is_empty() || section.len() > 128 {
        return Err(ConnectorError::InvalidConfiguration(
            "attachment section is invalid".into(),
        ));
    }
    section
        .split('.')
        .map(|component| {
            component
                .parse::<u32>()
                .ok()
                .filter(|value| *value > 0)
                .ok_or_else(|| {
                    ConnectorError::InvalidConfiguration("attachment section is invalid".into())
                })
        })
        .collect::<Result<Vec<_>, _>>()
        .map(ValidatedSectionPath::Part)
}

/// Applies queued flags and moves without ever issuing an unsafe global
/// `EXPUNGE`. Failed items are reported individually and can be retried.
///
/// # Errors
///
/// Returns a connection or authentication error when an IMAP session cannot
/// be established. Protocol failures for individual messages are returned in
/// [`MutationReport::failed`].
pub async fn apply_mailbox_mutations(
    account: &MailAccount,
    credential: MailCredential<'_>,
    mutations: &[RemoteMutation],
) -> Result<MutationReport, ConnectorError> {
    tokio::time::timeout(
        OPERATION_TIMEOUT,
        apply_mailbox_mutations_inner(account, credential, mutations),
    )
    .await
    .map_err(|_| ConnectorError::Connection("IMAP mutation synchronization timed out".into()))?
}

/// Permanently removes the messages of emptied mailboxes from the server.
///
/// Each mailbox is purged up to the highest UID known when it was emptied,
/// with `UID EXPUNGE` where the server supports UIDPLUS. A mailbox whose UID
/// validity changed is left alone: its old UIDs no longer identify the
/// messages the user saw.
///
/// # Errors
///
/// Returns a connection or authentication error when an IMAP session cannot
/// be established. Per-mailbox failures are returned in
/// [`PurgeReport::failed`].
pub async fn purge_mailboxes(
    account: &MailAccount,
    credential: MailCredential<'_>,
    purges: &[RemoteMailboxPurge],
) -> Result<PurgeReport, ConnectorError> {
    if purges.is_empty() {
        return Ok(PurgeReport::default());
    }
    tokio::time::timeout(OPERATION_TIMEOUT, async {
        validate_account(account)?;
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let result = purge_in_session(&mut session, purges).await;
                let _ = session.logout().await;
                result
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let result = purge_in_session(&mut session, purges).await;
                let _ = session.logout().await;
                result
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("IMAP mailbox purge timed out".into()))?
}

async fn purge_in_session<T>(
    session: &mut Session<T>,
    purges: &[RemoteMailboxPurge],
) -> Result<PurgeReport, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let has_uid_plus = session
        .capabilities()
        .await
        .map_err(protocol_error)?
        .has_str("UIDPLUS");
    let mut report = PurgeReport::default();
    for purge in purges {
        match purge_one_mailbox(session, purge, has_uid_plus).await {
            Ok(()) => report.purged.push(purge.remote_mailbox.clone()),
            Err(error) => report.failed.push(FailedMutation {
                local_key: purge.remote_mailbox.clone(),
                error,
            }),
        }
    }
    Ok(report)
}

async fn purge_one_mailbox<T>(
    session: &mut Session<T>,
    purge: &RemoteMailboxPurge,
    has_uid_plus: bool,
) -> Result<(), String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let (Some(uid_validity), Some(max_uid)) = (purge.uid_validity, purge.max_uid) else {
        return Ok(());
    };
    if max_uid == 0 {
        return Ok(());
    }
    let selected = session
        .select(&purge.remote_mailbox)
        .await
        .map_err(|error| error.to_string())?;
    if selected.uid_validity != Some(uid_validity) {
        return Ok(());
    }
    let set = format!("1:{max_uid}");
    if has_uid_plus {
        return remove_uids_scoped(session, &set).await;
    }
    // Preserve the existing whole-folder behavior. Single-message deletion
    // must never use a plain EXPUNGE, which also removes other deleted mail.
    flag_uids_deleted(session, &set).await?;
    session
        .expunge()
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map_err(|error| error.to_string())?;
    Ok(())
}

async fn flag_uids_deleted<T>(session: &mut Session<T>, set: &str) -> Result<(), String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    session
        .uid_store(set, "+FLAGS.SILENT (\\Deleted)")
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map_err(|error| error.to_string())?;
    Ok(())
}

async fn remove_uids_scoped<T>(session: &mut Session<T>, set: &str) -> Result<(), String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    flag_uids_deleted(session, set).await?;
    session
        .uid_expunge(set)
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map_err(|error| error.to_string())?;
    Ok(())
}

/// Permanently removes single messages from the server.
///
/// Requires `UID EXPUNGE` (`UIDPLUS` or `IMAP4rev2` alongside `IMAP4rev1`).
/// Otherwise requests are deferred without changing any message flags.
/// A message whose mailbox changed its UID validity can no longer be addressed.
/// # Errors
///
/// Returns a connection or authentication error when an IMAP session cannot
/// be established. Per-mailbox failures are returned in
/// [`DeletionReport::failed`].
pub async fn delete_messages(
    account: &MailAccount,
    credential: MailCredential<'_>,
    deletions: &[RemoteMessageDeletion],
) -> Result<DeletionReport, ConnectorError> {
    if deletions.is_empty() {
        return Ok(DeletionReport::default());
    }
    tokio::time::timeout(OPERATION_TIMEOUT, async {
        validate_account(account)?;
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let result = delete_in_session(&mut session, deletions).await;
                let _ = session.logout().await;
                result
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let result = delete_in_session(&mut session, deletions).await;
                let _ = session.logout().await;
                result
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("IMAP message deletion timed out".into()))?
}

/// UIDs per STORE/EXPUNGE command, keeping command lines short.
const DELETION_CHUNK: usize = 200;

async fn delete_in_session<T>(
    session: &mut Session<T>,
    deletions: &[RemoteMessageDeletion],
) -> Result<DeletionReport, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let capabilities = session.capabilities().await.map_err(protocol_error)?;
    if !capabilities.iter().any(|capability| {
        matches!(capability, Capability::Atom(name)
            if name.eq_ignore_ascii_case("UIDPLUS") || name.eq_ignore_ascii_case("IMAP4rev2"))
    }) {
        return Ok(DeletionReport {
            scoped_expunge_unavailable: true,
            ..DeletionReport::default()
        });
    }
    let mut by_mailbox: Vec<(&str, Vec<&RemoteMessageDeletion>)> = Vec::new();
    for deletion in deletions {
        match by_mailbox
            .iter_mut()
            .find(|(mailbox, _)| *mailbox == deletion.remote_mailbox)
        {
            Some((_, group)) => group.push(deletion),
            None => by_mailbox.push((&deletion.remote_mailbox, vec![deletion])),
        }
    }
    let mut report = DeletionReport::default();
    for (mailbox, group) in by_mailbox {
        let keys = || group.iter().map(|deletion| deletion.local_key.clone());
        match delete_in_mailbox(session, mailbox, &group).await {
            Ok(()) => report.deleted.extend(keys()),
            Err(error) => report.failed.extend(keys().map(|local_key| FailedMutation {
                local_key,
                error: error.clone(),
            })),
        }
    }
    Ok(report)
}

async fn delete_in_mailbox<T>(
    session: &mut Session<T>,
    mailbox: &str,
    deletions: &[&RemoteMessageDeletion],
) -> Result<(), String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(mailbox)
        .await
        .map_err(|error| error.to_string())?;
    let uids = deletions
        .iter()
        .filter(|deletion| selected.uid_validity == Some(deletion.uid_validity))
        .map(|deletion| deletion.uid)
        .collect::<Vec<_>>();
    for chunk in uids.chunks(DELETION_CHUNK) {
        let set = uid_set(chunk);
        remove_uids_scoped(session, &set).await?;
    }
    Ok(())
}

fn uid_set(uids: &[u32]) -> String {
    uids.iter()
        .map(u32::to_string)
        .collect::<Vec<_>>()
        .join(",")
}

/// Uploads, replaces, or removes locally editable drafts through IMAP. A
/// stable Message-ID makes retries idempotent if APPEND succeeded but the
/// connection ended before the local UID could be persisted.
///
/// Existing drafts are removed only with UID EXPUNGE. This deliberately
/// refuses a global EXPUNGE on servers without UIDPLUS.
///
/// # Errors
///
/// Returns a connection or authentication error when an IMAP session cannot
/// be established. Per-draft protocol failures remain in the returned report
/// for a later retry.
pub async fn apply_draft_operations(
    account: &MailAccount,
    credential: MailCredential<'_>,
    operations: &[RemoteDraftOperation],
) -> Result<DraftOperationReport, ConnectorError> {
    tokio::time::timeout(
        OPERATION_TIMEOUT,
        apply_draft_operations_inner(account, credential, operations),
    )
    .await
    .map_err(|_| ConnectorError::Connection("IMAP draft synchronization timed out".into()))?
}

async fn apply_draft_operations_inner(
    account: &MailAccount,
    credential: MailCredential<'_>,
    operations: &[RemoteDraftOperation],
) -> Result<DraftOperationReport, ConnectorError> {
    validate_account(account)?;
    match account.imap_security {
        TransportSecurity::Tls => {
            let mut session = login_imap_tls(account, credential).await?;
            let result = apply_drafts_in_session(&mut session, account, operations).await;
            let _ = session.logout().await;
            result
        }
        TransportSecurity::StartTls => {
            let mut session = login_imap_starttls(account, credential).await?;
            let result = apply_drafts_in_session(&mut session, account, operations).await;
            let _ = session.logout().await;
            result
        }
    }
}

async fn apply_mailbox_mutations_inner(
    account: &MailAccount,
    credential: MailCredential<'_>,
    mutations: &[RemoteMutation],
) -> Result<MutationReport, ConnectorError> {
    validate_account(account)?;
    match account.imap_security {
        TransportSecurity::Tls => {
            let mut session = login_imap_tls(account, credential).await?;
            let result = apply_mutations_in_session(&mut session, mutations).await;
            let _ = session.logout().await;
            result
        }
        TransportSecurity::StartTls => {
            let mut session = login_imap_starttls(account, credential).await?;
            let result = apply_mutations_in_session(&mut session, mutations).await;
            let _ = session.logout().await;
            result
        }
    }
}

async fn synchronize_mailboxes_inner(
    account: &MailAccount,
    credential: MailCredential<'_>,
    known_messages: &[KnownRemoteMessage],
    mailbox_checkpoints: &[RemoteMailboxCheckpoint],
    message_limit_per_mailbox: usize,
    scope: MailboxScope,
    stop: &AtomicBool,
) -> Result<ImapSyncResult, ConnectorError> {
    validate_account(account)?;
    let message_limit_per_mailbox = message_limit_per_mailbox.clamp(1, 50);
    match account.imap_security {
        TransportSecurity::Tls => {
            let mut session = login_imap_tls(account, credential).await?;
            let result = synchronize_session(
                &mut session,
                known_messages,
                mailbox_checkpoints,
                message_limit_per_mailbox,
                scope,
                stop,
            )
            .await;
            let _ = session.logout().await;
            result
        }
        TransportSecurity::StartTls => {
            let mut session = login_imap_starttls(account, credential).await?;
            let result = synchronize_session(
                &mut session,
                known_messages,
                mailbox_checkpoints,
                message_limit_per_mailbox,
                scope,
                stop,
            )
            .await;
            let _ = session.logout().await;
            result
        }
    }
}

/// Sends one standards-oriented HTML message with a plain-text alternative and
/// optional attachments through the configured SMTP submission server.
///
/// `message_id` becomes the `Message-ID` header, so the copy filed in the
/// sent folder and the delivered message can be matched later.
///
/// # Errors
///
/// Returns an error when addresses are invalid or the SMTP server rejects the
/// message.
pub async fn send_message(
    account: &MailAccount,
    credential: MailCredential<'_>,
    outgoing: &OutgoingMessage,
    message_id: &str,
) -> Result<Response, ConnectorError> {
    validate_account(account)?;
    let message = build_content_message(account, outgoing, Some(message_id), true, false)?;

    tokio::time::timeout(
        OPERATION_TIMEOUT,
        smtp_transport(account, credential)?.send(message),
    )
    .await
    .map_err(|_| ConnectorError::Connection("SMTP delivery timed out".into()))?
    .map_err(protocol_error)
}

/// Whether the provider files a copy of every SMTP submission in the sent
/// folder by itself. Appending another copy would show the message twice.
#[must_use]
pub fn server_files_sent_copies(account: &MailAccount) -> bool {
    let host = account.imap_host.trim().to_ascii_lowercase();
    [
        "imap.gmail.com",
        "imap.googlemail.com",
        "outlook.office365.com",
        "imap-mail.outlook.com",
    ]
    .contains(&host.as_str())
}

/// Files the copy of a sent message in `sent_mailbox` with IMAP APPEND,
/// marked as read. A copy with the same `Message-ID` that the server already
/// filed is kept and nothing is added.
///
/// # Errors
///
/// Returns an error when the IMAP session fails or the server refuses the
/// message.
pub async fn append_sent_copy(
    account: &MailAccount,
    credential: MailCredential<'_>,
    outgoing: &OutgoingMessage,
    message_id: &str,
    sent_mailbox: &str,
) -> Result<(), ConnectorError> {
    validate_account(account)?;
    if sent_mailbox.is_empty() {
        return Err(ConnectorError::InvalidConfiguration(
            "the sent folder has no server name".into(),
        ));
    }
    // Bcc stays in the filed copy, as every mail client shows it there.
    let message = build_content_message(account, outgoing, Some(message_id), true, true)?;
    let bytes = message.formatted();
    tokio::time::timeout(OPERATION_TIMEOUT, async {
        match account.imap_security {
            TransportSecurity::Tls => {
                let mut session = login_imap_tls(account, credential).await?;
                let result =
                    append_unless_present(&mut session, sent_mailbox, message_id, bytes).await;
                let _ = session.logout().await;
                result
            }
            TransportSecurity::StartTls => {
                let mut session = login_imap_starttls(account, credential).await?;
                let result =
                    append_unless_present(&mut session, sent_mailbox, message_id, bytes).await;
                let _ = session.logout().await;
                result
            }
        }
    })
    .await
    .map_err(|_| ConnectorError::Connection("filing the sent copy timed out".into()))?
}

async fn append_unless_present<T>(
    session: &mut Session<T>,
    mailbox: &str,
    message_id: &str,
    message: Vec<u8>,
) -> Result<(), ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    if find_draft_by_message_id(session, mailbox, message_id)
        .await
        .map_err(ConnectorError::Protocol)?
        .is_some()
    {
        return Ok(());
    }
    session
        .append(mailbox, Some(r"(\Seen)"), None, message)
        .await
        .map_err(protocol_error)
}

/// Creates a globally unique `Message-ID` in the sender's domain.
#[must_use]
pub fn new_message_id(sender_address: &str) -> String {
    use std::hash::{BuildHasher, Hasher};
    use std::sync::atomic::{AtomicU64, Ordering};
    static COUNTER: AtomicU64 = AtomicU64::new(0);
    let domain = sender_address
        .rsplit_once('@')
        .map(|(_, domain)| domain.trim())
        .filter(|domain| {
            !domain.is_empty()
                && domain
                    .bytes()
                    .all(|byte| byte.is_ascii_alphanumeric() || matches!(byte, b'.' | b'-'))
        })
        .unwrap_or("maicenta.local");
    let nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |elapsed| elapsed.as_nanos());
    let mut hasher = std::collections::hash_map::RandomState::new().build_hasher();
    hasher.write_u128(nanos);
    hasher.write_u64(COUNTER.fetch_add(1, Ordering::Relaxed));
    format!("<{:016x}.{nanos:x}@{domain}>", hasher.finish())
}

/// Serializes one outgoing message to RFC 5322 bytes without submitting it.
///
/// API-based connectors reuse the exact MIME structure produced for SMTP and
/// IMAP so drafts and sent messages look identical regardless of transport.
/// A draft may omit recipients; a message intended for delivery must name at
/// least one `To` recipient. Bcc recipients stay in the bytes, so the
/// receiving API can deliver to them.
///
/// # Errors
///
/// Returns [`ConnectorError::InvalidConfiguration`] or
/// [`ConnectorError::Message`] when an address or MIME part is invalid.
pub fn render_outgoing_message(
    account: &MailAccount,
    outgoing: &OutgoingMessage,
    message_id: Option<&str>,
    require_to_recipient: bool,
) -> Result<Vec<u8>, ConnectorError> {
    build_content_message(account, outgoing, message_id, require_to_recipient, true)
        .map(|message| message.formatted())
}

#[cfg(test)]
fn build_message(
    account: &MailAccount,
    outgoing: &OutgoingMessage,
) -> Result<Message, ConnectorError> {
    build_content_message(account, outgoing, None, true, false)
}

fn build_draft_message(
    account: &MailAccount,
    outgoing: &OutgoingMessage,
    message_id: &str,
) -> Result<Message, ConnectorError> {
    build_content_message(account, outgoing, Some(message_id), false, true)
}

fn build_content_message(
    account: &MailAccount,
    outgoing: &OutgoingMessage,
    message_id: Option<&str>,
    require_to_recipient: bool,
    keep_bcc: bool,
) -> Result<Message, ConnectorError> {
    if require_to_recipient && outgoing.to.is_empty() {
        return Err(ConnectorError::InvalidConfiguration(
            "at least one To recipient is required".into(),
        ));
    }
    let sender = resolve_sender(account, outgoing.from_address.as_deref())?;
    let from_address: LettreAddress =
        sender
            .address()
            .parse()
            .map_err(|error: lettre::address::AddressError| {
                ConnectorError::Message(error.to_string())
            })?;
    // Without an explicit envelope lettre derives `MAIL FROM` from this
    // header, so the SMTP envelope follows the chosen alias as providers
    // such as Strato require.
    let envelope_address = from_address.clone();
    let from = LettreMailbox::new(sender.display_name().map(str::to_owned), from_address);
    let mut builder = Message::builder().from(from).subject(&outgoing.subject);
    if let Some(message_id) = message_id {
        builder = builder.message_id(Some(message_id.to_owned()));
    }
    if keep_bcc {
        builder = builder.keep_bcc();
    }
    if let Some(in_reply_to) = outgoing
        .in_reply_to
        .as_deref()
        .filter(|id| is_message_id(id))
    {
        builder = builder.in_reply_to(in_reply_to.to_owned());
    }
    let references = outgoing
        .references
        .iter()
        .filter(|id| is_message_id(id))
        .map(String::as_str)
        .collect::<Vec<_>>();
    if !references.is_empty() {
        builder = builder.references(references.join(" "));
    }
    for recipient in parse_mailboxes(&outgoing.to)? {
        builder = builder.to(recipient);
    }
    for recipient in parse_mailboxes(&outgoing.cc)? {
        builder = builder.cc(recipient);
    }
    for recipient in parse_mailboxes(&outgoing.bcc)? {
        builder = builder.bcc(recipient);
    }
    if !require_to_recipient
        && outgoing.to.is_empty()
        && outgoing.cc.is_empty()
        && outgoing.bcc.is_empty()
    {
        // Lettre requires a non-empty transport envelope even though RFC 5322
        // permits a draft without destination headers. IMAP APPEND serializes
        // only the message, so use a harmless internal self-envelope while
        // keeping To/Cc/Bcc absent from the stored draft.
        let envelope = Envelope::new(Some(envelope_address.clone()), vec![envelope_address])
            .map_err(|error| ConnectorError::Message(error.to_string()))?;
        builder = builder.envelope(envelope);
    }
    let content = message_body(outgoing)?;
    let mut message = builder
        .multipart(content)
        .map_err(|error| ConnectorError::Message(error.to_string()))?;
    if outgoing.high_importance {
        message.headers_mut().insert_raw(HeaderValue::new(
            HeaderName::new_from_ascii_str("Importance"),
            "high".into(),
        ));
        message.headers_mut().insert_raw(HeaderValue::new(
            HeaderName::new_from_ascii_str("X-Priority"),
            "1".into(),
        ));
    }

    Ok(message)
}

/// The text, the images it shows and the attached files: an alternative of
/// plain text and HTML, the HTML related to its inline images, all of it
/// mixed with the attachments.
fn message_body(outgoing: &OutgoingMessage) -> Result<MultiPart, ConnectorError> {
    let (inline, attached): (Vec<_>, Vec<_>) = outgoing
        .attachments
        .iter()
        .partition(|attachment| attachment.content_id.is_some());
    let html = SinglePart::html(outgoing.sanitized_html.clone());
    let alternative =
        MultiPart::alternative().singlepart(SinglePart::plain(outgoing.plain_text.clone()));
    let alternative = if inline.is_empty() {
        alternative.singlepart(html)
    } else {
        let mut related = MultiPart::related().singlepart(html);
        for image in inline {
            let content_type = ContentType::parse(&image.content_type)
                .map_err(|error| ConnectorError::Message(error.to_string()))?;
            let content_id = image.content_id.clone().unwrap_or_default();
            related = related.singlepart(
                Attachment::new_inline_with_name(content_id, image.file_name.clone())
                    .body(image.body.clone(), content_type),
            );
        }
        alternative.multipart(related)
    };
    if attached.is_empty() {
        return Ok(alternative);
    }
    let mut mixed = MultiPart::mixed().multipart(alternative);
    for attachment in attached {
        let content_type = ContentType::parse(&attachment.content_type)
            .map_err(|error| ConnectorError::Message(error.to_string()))?;
        mixed = mixed.singlepart(
            Attachment::new(attachment.file_name.clone())
                .body(attachment.body.clone(), content_type),
        );
    }
    Ok(mixed)
}

fn resolve_sender(
    account: &MailAccount,
    requested: Option<&str>,
) -> Result<MailAddress, ConnectorError> {
    let requested = requested
        .map(str::trim)
        .filter(|address| !address.is_empty())
        .unwrap_or_else(|| account.email.address());
    account.sender_identity(requested).ok_or_else(|| {
        ConnectorError::InvalidConfiguration(format!(
            "{requested} is not configured as a sender address for this account"
        ))
    })
}

fn parse_mailboxes(recipients: &[String]) -> Result<Vec<LettreMailbox>, ConnectorError> {
    recipients
        .iter()
        .map(|recipient| {
            recipient
                .parse::<LettreMailbox>()
                .map_err(|error| ConnectorError::Message(error.to_string()))
        })
        .collect()
}

/// Produces a stable provider-independent suffix for a remote identifier.
#[must_use]
pub fn stable_remote_key(value: &str) -> String {
    let hash = value
        .as_bytes()
        .iter()
        .fold(0xcbf2_9ce4_8422_2325_u64, |hash, byte| {
            (hash ^ u64::from(*byte)).wrapping_mul(0x0000_0100_0000_01b3)
        });
    format!("{hash:016x}")
}

fn password_entry(account: &MailAccount) -> Result<Entry, ConnectorError> {
    Entry::new(KEYRING_SERVICE, account.id.as_str())
        .map_err(|error| ConnectorError::CredentialStore(error.to_string()))
}

fn validate_account(account: &MailAccount) -> Result<(), ConnectorError> {
    if account.imap_host.trim().is_empty()
        || account.smtp_host.trim().is_empty()
        || account.imap_username.trim().is_empty()
        || account.smtp_username.trim().is_empty()
    {
        Err(ConnectorError::InvalidConfiguration(
            "server names and usernames must not be empty".into(),
        ))
    } else {
        Ok(())
    }
}

/// Signs in over implicit TLS. Connection problems and a server that turns
/// the sign-in away for now are retried after a short pause, and a rejected
/// sign-in is tried once more, so a passing hiccup is not mistaken for a
/// wrong password.
async fn login_imap_tls(
    account: &MailAccount,
    credential: MailCredential<'_>,
) -> Result<Session<async_native_tls::TlsStream<StallGuard<TcpStream>>>, ConnectorError> {
    login_imap_tls_waiting(account, credential, SILENCE_LIMIT).await
}

/// Like [`login_imap_tls`], with the time the server may stay silent.
async fn login_imap_tls_waiting(
    account: &MailAccount,
    credential: MailCredential<'_>,
    silence: Duration,
) -> Result<Session<async_native_tls::TlsStream<StallGuard<TcpStream>>>, ConnectorError> {
    with_login_retries(&LOGIN_RETRY_DELAYS, || {
        login_imap_tls_once(account, credential, silence)
    })
    .await
}

async fn login_imap_tls_once(
    account: &MailAccount,
    credential: MailCredential<'_>,
    silence: Duration,
) -> Result<Session<async_native_tls::TlsStream<StallGuard<TcpStream>>>, ConnectorError> {
    let stream = connect_tcp(&account.imap_host, account.imap_port, silence).await?;
    let tls = TlsConnector::new()
        .connect(&account.imap_host, stream)
        .await
        .map_err(|error| ConnectorError::Connection(error.to_string()))?;
    let mut client = Client::new(tls);
    client
        .read_response()
        .await
        .map_err(|error| ConnectorError::Connection(error.to_string()))?
        .ok_or_else(|| ConnectorError::Connection("IMAP greeting was missing".into()))?;
    authenticate_imap(client, &account.imap_username, credential).await
}

/// Signs in with STARTTLS, retrying like [`login_imap_tls`].
async fn login_imap_starttls(
    account: &MailAccount,
    credential: MailCredential<'_>,
) -> Result<Session<async_native_tls::TlsStream<StallGuard<TcpStream>>>, ConnectorError> {
    login_imap_starttls_waiting(account, credential, SILENCE_LIMIT).await
}

/// Like [`login_imap_starttls`], with the time the server may stay silent.
async fn login_imap_starttls_waiting(
    account: &MailAccount,
    credential: MailCredential<'_>,
    silence: Duration,
) -> Result<Session<async_native_tls::TlsStream<StallGuard<TcpStream>>>, ConnectorError> {
    with_login_retries(&LOGIN_RETRY_DELAYS, || {
        login_imap_starttls_once(account, credential, silence)
    })
    .await
}

async fn login_imap_starttls_once(
    account: &MailAccount,
    credential: MailCredential<'_>,
    silence: Duration,
) -> Result<Session<async_native_tls::TlsStream<StallGuard<TcpStream>>>, ConnectorError> {
    let stream = connect_tcp(&account.imap_host, account.imap_port, silence).await?;
    let mut client = Client::new(stream);
    client
        .read_response()
        .await
        .map_err(|error| ConnectorError::Connection(error.to_string()))?
        .ok_or_else(|| ConnectorError::Connection("IMAP greeting was missing".into()))?;
    client
        .run_command_and_check_ok("STARTTLS", None)
        .await
        .map_err(protocol_error)?;
    let stream = client.into_inner();
    let tls = TlsConnector::new()
        .connect(&account.imap_host, stream)
        .await
        .map_err(|error| ConnectorError::Connection(error.to_string()))?;
    authenticate_imap(Client::new(tls), &account.imap_username, credential).await
}

async fn authenticate_imap<T>(
    client: Client<T>,
    username: &str,
    credential: MailCredential<'_>,
) -> Result<Session<T>, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    match credential {
        MailCredential::Password(password) => client
            .login(username, password)
            .await
            .map_err(|(error, _)| sign_in_error(error)),
        MailCredential::OAuth2AccessToken(access_token) => client
            .authenticate(
                "XOAUTH2",
                XOAuth2Authenticator {
                    username,
                    access_token,
                },
            )
            .await
            .map_err(|(error, _)| sign_in_error(error)),
    }
}

/// Pauses before the second and third sign-in attempt.
const LOGIN_RETRY_DELAYS: [Duration; 2] = [Duration::from_secs(1), Duration::from_secs(3)];

/// Runs `attempt` until it signs in. A connection problem, including a server
/// that turns the sign-in away for now, is retried after each of `delays`; a
/// rejected sign-in only once, so a wrong password is not sent over and over.
async fn with_login_retries<S, F, Fut>(
    delays: &[Duration],
    mut attempt: F,
) -> Result<S, ConnectorError>
where
    F: FnMut() -> Fut,
    Fut: std::future::Future<Output = Result<S, ConnectorError>>,
{
    let mut delays = delays.iter();
    let mut rejected_before = false;
    loop {
        let error = match attempt().await {
            Ok(session) => return Ok(session),
            Err(error) => error,
        };
        let retry = match error {
            ConnectorError::Connection(_) => true,
            ConnectorError::Authentication(_) => !std::mem::replace(&mut rejected_before, true),
            _ => false,
        };
        match delays.next() {
            Some(delay) if retry => tokio::time::sleep(*delay).await,
            _ => return Err(error),
        }
    }
}

/// Sorts a failed IMAP sign-in. Only a `NO` that is no temporary refusal
/// means the server rejected the credentials; everything else, a dropped
/// connection or a server that is busy, is a connection problem that passes.
fn sign_in_error(error: async_imap::error::Error) -> ConnectorError {
    match error {
        async_imap::error::Error::No(detail) if is_temporary_refusal(&detail) => {
            ConnectorError::Connection(format!(
                "the server turned the sign-in away for now: {detail}"
            ))
        }
        async_imap::error::Error::No(detail) => ConnectorError::Authentication(detail),
        other => ConnectorError::Connection(format!("sign-in was interrupted: {other}")),
    }
}

/// Whether a `NO` to a sign-in says to try again later instead of rejecting
/// the credentials: the RFC 5530 codes `UNAVAILABLE`, `LIMIT`, `INUSE` and
/// `SERVERBUG`, or wording such as "temporarily" and "too many connections".
fn is_temporary_refusal(detail: &str) -> bool {
    const HINTS: [&str; 10] = [
        "unavailable",
        "limit",
        "inuse",
        "serverbug",
        "temporar",
        "try again",
        "too many",
        "later",
        "maintenance",
        "vorübergehend",
    ];
    let detail = detail.to_lowercase();
    !detail.contains("authenticationfailed") && HINTS.iter().any(|hint| detail.contains(hint))
}

async fn connect_tcp(
    host: &str,
    port: u16,
    silence: Duration,
) -> Result<StallGuard<TcpStream>, ConnectorError> {
    tokio::time::timeout(NETWORK_TIMEOUT, TcpStream::connect((host, port)))
        .await
        .map_err(|_| ConnectorError::Connection("connection timed out".into()))?
        .map(|stream| StallGuard::new(stream, silence))
        .map_err(|error| ConnectorError::Connection(error.to_string()))
}

async fn synchronize_session<T>(
    session: &mut Session<T>,
    known_messages: &[KnownRemoteMessage],
    mailbox_checkpoints: &[RemoteMailboxCheckpoint],
    message_limit_per_mailbox: usize,
    scope: MailboxScope,
    stop: &AtomicBool,
) -> Result<ImapSyncResult, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let advertised = session.capabilities().await.ok();
    let condstore = advertised
        .as_ref()
        .is_some_and(|capabilities| capabilities.has_str("CONDSTORE"));
    let qresync_advertised = advertised
        .as_ref()
        .is_some_and(|capabilities| capabilities.has_str("QRESYNC"));
    let qresync = qresync_advertised
        && session
            .run_command_and_check_ok("ENABLE QRESYNC")
            .await
            .is_ok();
    let capabilities = SyncCapabilities {
        condstore: condstore || qresync,
        qresync,
    };
    // A known inbox needs no folder list; a check for new mail stays short.
    let known_inbox = mailbox_checkpoints
        .iter()
        .find(|checkpoint| checkpoint.remote_mailbox.eq_ignore_ascii_case("INBOX"));
    let mailboxes = match known_inbox {
        Some(inbox) if scope == MailboxScope::Inbox => vec![RemoteMailbox {
            remote_name: inbox.remote_mailbox.clone(),
            role: MailboxRole::Inbox,
        }],
        _ => list_mailboxes(session).await?,
    };
    let selected_mailboxes = ordered_mailboxes_for_sync(
        mailboxes
            .iter()
            .filter(|mailbox| scope.includes(mailbox.role))
            .cloned()
            .collect(),
    );

    let mut messages = Vec::new();
    let mut flag_updates = Vec::new();
    let mut mailbox_states = Vec::new();
    let mut threading_headers = Vec::new();
    for mailbox in selected_mailboxes {
        if stop.load(Ordering::Relaxed) {
            break;
        }
        let checkpoint = mailbox_checkpoints
            .iter()
            .find(|checkpoint| checkpoint.remote_mailbox == mailbox.remote_name);
        let fetched = fetch_mailbox_messages(
            session,
            &mailbox,
            known_messages,
            checkpoint,
            message_limit_per_mailbox,
            capabilities,
        )
        .await?;
        messages.extend(fetched.messages);
        flag_updates.extend(fetched.flag_updates);
        threading_headers.extend(fetched.threading_headers);
        mailbox_states.push(fetched.state);
    }

    Ok(ImapSyncResult {
        mailboxes,
        messages,
        flag_updates,
        mailbox_states,
        threading_headers,
    })
}

/// The selectable mailboxes the user subscribed to, or all of them when the
/// server knows no subscriptions.
async fn list_mailboxes<T>(session: &mut Session<T>) -> Result<Vec<RemoteMailbox>, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let mailbox_stream = session
        .list(None, Some("*"))
        .await
        .map_err(protocol_error)?;
    let names = mailbox_stream
        .try_collect::<Vec<_>>()
        .await
        .map_err(protocol_error)?;
    let subscribed_names = match session.lsub(None, Some("*")).await {
        Ok(stream) => match stream.try_collect::<Vec<_>>().await {
            Ok(names) => names
                .into_iter()
                .filter(|name| {
                    !name
                        .attributes()
                        .iter()
                        .any(|attribute| matches!(attribute, NameAttribute::NoSelect))
                })
                .map(|name| name.name().to_owned())
                .collect::<HashSet<_>>(),
            Err(_) => HashSet::new(),
        },
        Err(_) => HashSet::new(),
    };
    let filter_subscriptions = !subscribed_names.is_empty();
    let mailboxes = names
        .iter()
        .filter(|name| {
            !name
                .attributes()
                .iter()
                .any(|attribute| matches!(attribute, NameAttribute::NoSelect))
                && (!filter_subscriptions
                    || name.name().eq_ignore_ascii_case("INBOX")
                    || subscribed_names.contains(name.name()))
        })
        .map(|name| RemoteMailbox {
            remote_name: name.name().to_owned(),
            role: mailbox_role(name.name(), name.attributes()),
        })
        .collect::<Vec<_>>();
    Ok(mailboxes)
}

fn ordered_mailboxes_for_sync(mut mailboxes: Vec<RemoteMailbox>) -> Vec<RemoteMailbox> {
    mailboxes.sort_by(|left, right| {
        mailbox_sync_priority(left.role)
            .cmp(&mailbox_sync_priority(right.role))
            .then_with(|| left.remote_name.cmp(&right.remote_name))
    });
    mailboxes
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum MoveStrategy {
    Move,
    CopyUidExpunge,
    Unavailable,
}

const fn safe_move_strategy(has_move: bool, has_uid_plus: bool) -> MoveStrategy {
    if has_move {
        MoveStrategy::Move
    } else if has_uid_plus {
        MoveStrategy::CopyUidExpunge
    } else {
        MoveStrategy::Unavailable
    }
}

async fn apply_drafts_in_session<T>(
    session: &mut Session<T>,
    account: &MailAccount,
    operations: &[RemoteDraftOperation],
) -> Result<DraftOperationReport, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let capabilities = session.capabilities().await.map_err(protocol_error)?;
    let has_uid_plus = capabilities.has_str("UIDPLUS");
    let mut report = DraftOperationReport {
        applied: Vec::new(),
        failed: Vec::new(),
    };
    for operation in operations {
        match apply_one_draft_operation(session, account, operation, has_uid_plus).await {
            Ok(uploaded_remote) => report.applied.push(AppliedDraftOperation {
                local_key: operation.local_key.clone(),
                uploaded_remote,
            }),
            Err(error) => report.failed.push(FailedMutation {
                local_key: operation.local_key.clone(),
                error,
            }),
        }
    }
    Ok(report)
}

async fn apply_one_draft_operation<T>(
    session: &mut Session<T>,
    account: &MailAccount,
    operation: &RemoteDraftOperation,
    has_uid_plus: bool,
) -> Result<Option<RemoteDraftIdentity>, String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    if operation.target_mailbox.is_empty() {
        return Err("draft mailbox name is empty".into());
    }
    if let Some(previous) = &operation.previous_remote {
        delete_previous_draft(session, previous, has_uid_plus).await?;
    }
    let Some(outgoing) = &operation.message else {
        return Ok(None);
    };
    let message_id = draft_message_id(&operation.local_key);
    if let Some(existing) =
        find_draft_by_message_id(session, &operation.target_mailbox, &message_id).await?
    {
        return Ok(Some(existing));
    }
    let message =
        build_draft_message(account, outgoing, &message_id).map_err(|error| error.to_string())?;
    session
        .append(
            &operation.target_mailbox,
            Some(r"(\Draft)"),
            None,
            message.formatted(),
        )
        .await
        .map_err(|error| error.to_string())?;
    find_draft_by_message_id(session, &operation.target_mailbox, &message_id)
        .await?
        .ok_or_else(|| "uploaded draft UID could not be resolved".into())
        .map(Some)
}

async fn delete_previous_draft<T>(
    session: &mut Session<T>,
    previous: &RemoteDraftIdentity,
    has_uid_plus: bool,
) -> Result<(), String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(&previous.remote_mailbox)
        .await
        .map_err(|error| error.to_string())?;
    if selected.uid_validity.unwrap_or_default() != previous.uid_validity {
        return Err("UIDVALIDITY changed; the previous server draft was not removed".into());
    }
    let uid = previous.remote_uid.to_string();
    let exists = session
        .uid_fetch(&uid, "UID")
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map_err(|error| error.to_string())?
        .iter()
        .any(|message| message.uid == Some(previous.remote_uid));
    if !exists {
        return Ok(());
    }
    if !has_uid_plus {
        return Err("server does not support UIDPLUS; draft replacement was kept local".into());
    }
    set_flag(session, &uid, r"\Deleted", true).await?;
    session
        .uid_expunge(&uid)
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map(|_| ())
        .map_err(|error| error.to_string())
}

async fn find_draft_by_message_id<T>(
    session: &mut Session<T>,
    mailbox: &str,
    message_id: &str,
) -> Result<Option<RemoteDraftIdentity>, String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(mailbox)
        .await
        .map_err(|error| error.to_string())?;
    let uid_validity = selected.uid_validity.unwrap_or_default();
    let query = format!("HEADER Message-ID \"{message_id}\"");
    let remote_uid = session
        .uid_search(query)
        .await
        .map_err(|error| error.to_string())?
        .into_iter()
        .max();
    Ok(remote_uid.map(|remote_uid| RemoteDraftIdentity {
        remote_mailbox: mailbox.to_owned(),
        uid_validity,
        remote_uid,
    }))
}

fn draft_message_id(local_key: &str) -> String {
    format!("<{}@draft.maicenta.local>", stable_remote_key(local_key))
}

async fn apply_mutations_in_session<T>(
    session: &mut Session<T>,
    mutations: &[RemoteMutation],
) -> Result<MutationReport, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let capabilities = session.capabilities().await.map_err(protocol_error)?;
    let move_strategy = safe_move_strategy(
        capabilities.has_str("MOVE"),
        capabilities.has_str("UIDPLUS"),
    );
    let mut report = MutationReport {
        applied: Vec::new(),
        failed: Vec::new(),
    };

    for mutation in mutations {
        match apply_one_mutation(session, mutation, move_strategy).await {
            Ok(moved_to) => report.applied.push(AppliedMutation {
                local_key: mutation.local_key.clone(),
                moved: mutation.target_mailbox.is_some(),
                moved_to,
            }),
            Err(error) => report.failed.push(FailedMutation {
                local_key: mutation.local_key.clone(),
                error,
            }),
        }
    }

    Ok(report)
}

async fn apply_one_mutation<T>(
    session: &mut Session<T>,
    mutation: &RemoteMutation,
    move_strategy: MoveStrategy,
) -> Result<Option<MovedMessage>, String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(&mutation.source_mailbox)
        .await
        .map_err(|error| error.to_string())?;
    if selected.uid_validity.unwrap_or_default() != mutation.uid_validity {
        return Err("UIDVALIDITY changed; local operation was not applied".into());
    }

    let uid = mutation.remote_uid.to_string();
    let fetched = session
        .uid_fetch(&uid, "UID")
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map_err(|error| error.to_string())?;
    if !fetched
        .iter()
        .any(|message| message.uid == Some(mutation.remote_uid))
    {
        return Err("message UID no longer exists in the source mailbox".into());
    }

    set_flag(session, &uid, "\\Seen", mutation.seen).await?;
    set_flag(session, &uid, "\\Flagged", mutation.flagged).await?;
    if mutation.marks.answered {
        set_flag(session, &uid, "\\Answered", true).await?;
    }
    if mutation.marks.forwarded {
        // A server without custom keywords refuses `$Forwarded`. The mark
        // then stays local instead of blocking the other changes forever.
        let _ = set_flag(session, &uid, FORWARDED_KEYWORD, true).await;
    }

    let Some(target_mailbox) = &mutation.target_mailbox else {
        return Ok(None);
    };
    // The target's next UID before the move bounds the search for the
    // moved message afterwards, so an older copy is never mistaken for it.
    let header_id = mutation
        .internet_message_id
        .as_deref()
        .filter(|id| is_message_id(id));
    let target_before = match header_id {
        Some(_) => session
            .status(target_mailbox, "(UIDNEXT UIDVALIDITY)")
            .await
            .ok()
            .and_then(|status| Some((status.uid_validity?, status.uid_next?))),
        None => None,
    };
    match move_strategy {
        MoveStrategy::Move => session
            .uid_mv(&uid, target_mailbox)
            .await
            .map_err(|error| error.to_string())?,
        MoveStrategy::CopyUidExpunge => {
            session
                .uid_copy(&uid, target_mailbox)
                .await
                .map_err(|error| error.to_string())?;
            set_flag(session, &uid, "\\Deleted", true).await?;
            session
                .uid_expunge(&uid)
                .await
                .map_err(|error| error.to_string())?
                .try_collect::<Vec<_>>()
                .await
                .map_err(|error| error.to_string())?;
        }
        MoveStrategy::Unavailable => {
            return Err("server supports neither MOVE nor the safe UIDPLUS fallback".into());
        }
    }

    let (Some(message_id), Some((uid_validity, uid_next))) = (header_id, target_before) else {
        return Ok(None);
    };
    // The move itself succeeded; failing to find the copy only means the
    // caller downloads it again.
    Ok(
        find_moved_message(session, target_mailbox, message_id, uid_validity, uid_next)
            .await
            .unwrap_or(None),
    )
}

/// Finds the UID a message received in `mailbox` after a move.
async fn find_moved_message<T>(
    session: &mut Session<T>,
    mailbox: &str,
    message_id: &str,
    uid_validity: u32,
    uid_next: u32,
) -> Result<Option<MovedMessage>, String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected = session
        .select(mailbox)
        .await
        .map_err(|error| error.to_string())?;
    if selected.uid_validity != Some(uid_validity) {
        return Ok(None);
    }
    let query = format!("UID {uid_next}:* HEADER Message-ID \"{message_id}\"");
    let found = session
        .uid_search(query)
        .await
        .map_err(|error| error.to_string())?
        .into_iter()
        // `n:*` also matches the highest UID when it is below `n`.
        .filter(|uid| *uid >= uid_next)
        .collect::<Vec<_>>();
    // Two new matches cannot be told apart.
    Ok(match found.as_slice() {
        [uid] => Some(MovedMessage::Imap {
            remote_mailbox: mailbox.to_owned(),
            uid_validity,
            uid: *uid,
        }),
        _ => None,
    })
}

async fn set_flag<T>(
    session: &mut Session<T>,
    uid: &str,
    flag: &str,
    enabled: bool,
) -> Result<(), String>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let operation = if enabled {
        format!("+FLAGS.SILENT ({flag})")
    } else {
        format!("-FLAGS.SILENT ({flag})")
    };
    session
        .uid_store(uid, operation)
        .await
        .map_err(|error| error.to_string())?
        .try_collect::<Vec<_>>()
        .await
        .map(|_| ())
        .map_err(|error| error.to_string())
}

async fn fetch_known_flag_updates<T>(
    session: &mut Session<T>,
    known_messages: &[&KnownRemoteMessage],
) -> Result<Vec<RemoteFlagUpdate>, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let mut updates = Vec::new();
    for chunk in known_messages.chunks(200) {
        let sequence = chunk
            .iter()
            .map(|known| known.uid.to_string())
            .collect::<Vec<_>>()
            .join(",");
        let fetched = session
            .uid_fetch(sequence, "(UID FLAGS RFC822.SIZE)")
            .await
            .map_err(protocol_error)?
            .try_collect::<Vec<_>>()
            .await
            .map_err(protocol_error)?;
        for message in fetched {
            let Some(uid) = message.uid else {
                continue;
            };
            let Some(known) = chunk.iter().find(|known| known.uid == uid) else {
                continue;
            };
            updates.push(RemoteFlagUpdate {
                local_key: known.local_key.clone(),
                flags: message_flags(&message),
                size_bytes: message.size.map(u64::from),
            });
        }
    }
    Ok(updates)
}

struct IncrementalMailboxWork<'a> {
    known_active: Vec<&'a KnownRemoteMessage>,
    body_uids: Vec<u32>,
    catalog_uids: Vec<u32>,
    catalog_remaining: usize,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum MailboxSyncPlan {
    Full,
    Delta { first_uid: u32, last_uid: u32 },
}

fn mailbox_sync_plan(
    checkpoint: Option<&RemoteMailboxCheckpoint>,
    uid_validity: u32,
    current_uid_next: Option<u32>,
) -> MailboxSyncPlan {
    let Some(checkpoint) = checkpoint else {
        return MailboxSyncPlan::Full;
    };
    if checkpoint.uid_validity != uid_validity
        || !checkpoint.catalog_complete
        || checkpoint.force_full_reconcile
    {
        return MailboxSyncPlan::Full;
    }
    let (Some(previous_uid_next), Some(current_uid_next)) = (checkpoint.uid_next, current_uid_next)
    else {
        return MailboxSyncPlan::Full;
    };
    if current_uid_next < previous_uid_next {
        return MailboxSyncPlan::Full;
    }
    MailboxSyncPlan::Delta {
        first_uid: previous_uid_next,
        last_uid: current_uid_next.saturating_sub(1),
    }
}

fn known_messages_for_mailbox<'a>(
    mailbox_name: &str,
    uid_validity: u32,
    known_messages: &'a [KnownRemoteMessage],
) -> Vec<&'a KnownRemoteMessage> {
    let mut known = known_messages
        .iter()
        .filter(|message| {
            message.remote_mailbox == mailbox_name && message.uid_validity == uid_validity
        })
        .collect::<Vec<_>>();
    known.sort_unstable_by_key(|message| std::cmp::Reverse(message.uid));
    known
}

struct ChangedFlagResult {
    updates: Vec<RemoteFlagUpdate>,
    vanished_uids: Vec<u32>,
    qresync_used: bool,
}

fn filter_known_vanished_uids(
    known_uids: &HashSet<u32>,
    vanished_ranges: &[std::ops::RangeInclusive<u32>],
) -> Vec<u32> {
    let mut vanished = known_uids
        .iter()
        .copied()
        .filter(|known_uid| {
            vanished_ranges
                .iter()
                .any(|range| range.contains(known_uid))
        })
        .collect::<Vec<_>>();
    vanished.sort_unstable();
    vanished
}

fn drain_vanished_uids<T>(session: &Session<T>, known_uids: &HashSet<u32>) -> Vec<u32>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug,
{
    let mut vanished = HashSet::new();
    while let Ok(response) = session.unsolicited_responses.try_recv() {
        let UnsolicitedResponse::Other(data) = response else {
            continue;
        };
        let ImapResponse::Vanished { uids, .. } = data.parsed() else {
            continue;
        };
        vanished.extend(filter_known_vanished_uids(known_uids, uids));
    }
    let mut vanished = vanished.into_iter().collect::<Vec<_>>();
    vanished.sort_unstable();
    vanished
}

async fn fetch_changed_flag_updates<T>(
    session: &mut Session<T>,
    known_messages: &[&KnownRemoteMessage],
    changed_since: u64,
    request_vanished: bool,
) -> Result<ChangedFlagResult, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    if known_messages.is_empty() {
        return Ok(ChangedFlagResult {
            updates: Vec::new(),
            vanished_uids: Vec::new(),
            qresync_used: request_vanished,
        });
    }
    let known_by_uid = known_messages
        .iter()
        .map(|known| (known.uid, *known))
        .collect::<HashMap<_, _>>();
    let modifier = if request_vanished {
        format!("(CHANGEDSINCE {changed_since} VANISHED)")
    } else {
        format!("(CHANGEDSINCE {changed_since})")
    };
    let fetched = session
        .uid_fetch("1:*", format!("(UID FLAGS MODSEQ) {modifier}"))
        .await
        .map_err(protocol_error)?
        .try_collect::<Vec<_>>()
        .await
        .map_err(protocol_error)?;
    let updates = fetched
        .into_iter()
        .filter_map(|message| {
            let known = known_by_uid.get(&message.uid?)?;
            Some(RemoteFlagUpdate {
                local_key: known.local_key.clone(),
                flags: message_flags(&message),
                size_bytes: message.size.map(u64::from),
            })
        })
        .collect();
    let known_uids = known_by_uid.keys().copied().collect::<HashSet<_>>();
    let vanished_uids = if request_vanished {
        drain_vanished_uids(session, &known_uids)
    } else {
        Vec::new()
    };
    Ok(ChangedFlagResult {
        updates,
        vanished_uids,
        qresync_used: request_vanished,
    })
}

fn plan_incremental_mailbox_work<'a>(
    mailbox_name: &str,
    uid_validity: u32,
    sorted_uids: &[u32],
    known_messages: &'a [KnownRemoteMessage],
    message_limit: usize,
) -> IncrementalMailboxWork<'a> {
    let active_uids = sorted_uids.iter().copied().collect::<HashSet<_>>();
    let matching_known = known_messages
        .iter()
        .filter(|known| known.remote_mailbox == mailbox_name && known.uid_validity == uid_validity)
        .collect::<Vec<_>>();
    let known_catalog_uids = matching_known
        .iter()
        .map(|known| known.uid)
        .collect::<HashSet<_>>();
    let highest_known_uid = matching_known.iter().map(|known| known.uid).max();
    let retry_uids = matching_known
        .iter()
        .copied()
        .filter(|known| known.needs_body_refresh && active_uids.contains(&known.uid))
        .map(|known| known.uid)
        .collect::<Vec<_>>();
    let mut known_active = matching_known
        .iter()
        .copied()
        .filter(|known| active_uids.contains(&known.uid))
        .collect::<Vec<_>>();
    known_active.sort_unstable_by_key(|known| std::cmp::Reverse(known.uid));
    known_active.truncate(MAX_FLAG_REFRESH_PER_MAILBOX);
    let body_uids =
        select_incremental_uids(sorted_uids, highest_known_uid, &retry_uids, message_limit);
    let mut missing_catalog_uids = sorted_uids
        .iter()
        .rev()
        .copied()
        .filter(|uid| !known_catalog_uids.contains(uid))
        .collect::<Vec<_>>();
    let mut catalog_retry_uids = matching_known
        .iter()
        .filter(|known| known.needs_catalog_refresh && active_uids.contains(&known.uid))
        .map(|known| known.uid)
        .collect::<Vec<_>>();
    catalog_retry_uids.sort_unstable_by(|left, right| right.cmp(left));
    // A malformed legacy header must not starve genuinely unknown older mail.
    // Refreshes are therefore attempted after the newest unknown UIDs.
    missing_catalog_uids.extend(catalog_retry_uids);
    let catalog_remaining = missing_catalog_uids
        .len()
        .saturating_sub(MAX_CATALOG_MESSAGES_PER_MAILBOX);
    let mut catalog_uids = missing_catalog_uids
        .into_iter()
        .take(MAX_CATALOG_MESSAGES_PER_MAILBOX)
        .collect::<Vec<_>>();
    catalog_uids.sort_unstable();
    IncrementalMailboxWork {
        known_active,
        body_uids,
        catalog_uids,
        catalog_remaining,
    }
}

async fn select_mailbox_for_sync<T>(
    session: &mut Session<T>,
    mailbox_name: &str,
    supports_condstore: bool,
) -> Result<async_imap::types::Mailbox, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    if supports_condstore {
        if let Ok(selected) = session.select_condstore(mailbox_name).await {
            return Ok(selected);
        }
    }
    session.select(mailbox_name).await.map_err(protocol_error)
}

async fn fetch_sync_uids<T>(
    session: &mut Session<T>,
    plan: MailboxSyncPlan,
) -> Result<(Vec<u32>, bool), ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let (searched, full_reconcile) = match plan {
        MailboxSyncPlan::Full => (
            session.uid_search("ALL").await.map_err(protocol_error)?,
            true,
        ),
        MailboxSyncPlan::Delta {
            first_uid,
            last_uid,
        } if first_uid <= last_uid => (
            session
                .uid_search(format!("UID {first_uid}:{last_uid}"))
                .await
                .map_err(protocol_error)?,
            false,
        ),
        MailboxSyncPlan::Delta { .. } => return Ok((Vec::new(), false)),
    };
    let mut uids = searched.into_iter().collect::<Vec<_>>();
    uids.sort_unstable();
    Ok((uids, full_reconcile))
}

struct FlagSyncContext<'a> {
    mailbox_name: &'a str,
    uid_validity: u32,
    known_messages: &'a [KnownRemoteMessage],
    active_known: Vec<&'a KnownRemoteMessage>,
    checkpoint: Option<&'a RemoteMailboxCheckpoint>,
    highest_modseq: Option<u64>,
    capabilities: SyncCapabilities,
    full_reconcile: bool,
    catalog_will_complete: bool,
}

struct FlagSyncResult {
    updates: Vec<RemoteFlagUpdate>,
    vanished_uids: Vec<u32>,
    highest_modseq: Option<u64>,
    qresync_used: bool,
}

async fn fetch_mailbox_flag_updates<T>(
    session: &mut Session<T>,
    context: FlagSyncContext<'_>,
) -> Result<FlagSyncResult, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let (mailbox_name, uid_validity, known_messages) = (
        context.mailbox_name,
        context.uid_validity,
        context.known_messages,
    );
    let mut result = fetch_changed_or_known_flags(session, context).await?;
    backfill_message_sizes(
        session,
        mailbox_name,
        uid_validity,
        known_messages,
        &mut result.updates,
    )
    .await;
    Ok(result)
}

async fn fetch_changed_or_known_flags<T>(
    session: &mut Session<T>,
    context: FlagSyncContext<'_>,
) -> Result<FlagSyncResult, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let known_in_mailbox = known_messages_for_mailbox(
        context.mailbox_name,
        context.uid_validity,
        context.known_messages,
    );
    let full_known_refresh = context.full_reconcile
        && (context.catalog_will_complete
            || context
                .checkpoint
                .is_some_and(|checkpoint| checkpoint.catalog_complete));
    let fallback_known = if full_known_refresh {
        known_in_mailbox.clone()
    } else if context.full_reconcile {
        context.active_known
    } else {
        known_in_mailbox
            .iter()
            .copied()
            .take(MAX_FLAG_REFRESH_PER_MAILBOX)
            .collect::<Vec<_>>()
    };
    let previous_modseq = context
        .checkpoint
        .filter(|checkpoint| checkpoint.uid_validity == context.uid_validity)
        .and_then(|checkpoint| checkpoint.highest_modseq);
    if !context.capabilities.condstore {
        return Ok(FlagSyncResult {
            updates: fetch_known_flag_updates(session, &fallback_known).await?,
            vanished_uids: Vec::new(),
            highest_modseq: previous_modseq,
            qresync_used: false,
        });
    }
    let modseq_pair = previous_modseq.zip(context.highest_modseq);
    match modseq_pair {
        Some((previous, current)) if current > previous => {
            let changed = if context.capabilities.qresync {
                match fetch_changed_flag_updates(session, &known_in_mailbox, previous, true).await {
                    Ok(changed) => Ok(changed),
                    Err(_) => {
                        fetch_changed_flag_updates(session, &known_in_mailbox, previous, false)
                            .await
                    }
                }
            } else {
                fetch_changed_flag_updates(session, &known_in_mailbox, previous, false).await
            };
            match changed {
                Ok(changed) => Ok(FlagSyncResult {
                    updates: changed.updates,
                    vanished_uids: changed.vanished_uids,
                    highest_modseq: Some(current),
                    qresync_used: changed.qresync_used,
                }),
                Err(_) => Ok(FlagSyncResult {
                    updates: fetch_known_flag_updates(session, &fallback_known).await?,
                    vanished_uids: Vec::new(),
                    highest_modseq: full_known_refresh.then_some(current).or(previous_modseq),
                    qresync_used: false,
                }),
            }
        }
        Some((previous, current)) if current == previous => Ok(FlagSyncResult {
            updates: Vec::new(),
            vanished_uids: Vec::new(),
            highest_modseq: Some(current),
            qresync_used: false,
        }),
        _ => Ok(FlagSyncResult {
            updates: fetch_known_flag_updates(session, &fallback_known).await?,
            vanished_uids: Vec::new(),
            highest_modseq: full_known_refresh
                .then_some(context.highest_modseq)
                .flatten()
                .or(previous_modseq),
            qresync_used: false,
        }),
    }
}

/// Adds the sizes of messages cached before sizes were recorded. CONDSTORE
/// only reports changed messages, so these are fetched explicitly, newest
/// first. The lookup is best effort; missing sizes are retried next pass.
async fn backfill_message_sizes<T>(
    session: &mut Session<T>,
    mailbox_name: &str,
    uid_validity: u32,
    known_messages: &[KnownRemoteMessage],
    updates: &mut Vec<RemoteFlagUpdate>,
) where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let reported = updates
        .iter()
        .filter(|update| update.size_bytes.is_some())
        .map(|update| update.local_key.as_str())
        .collect::<HashSet<_>>();
    let missing = known_messages_for_mailbox(mailbox_name, uid_validity, known_messages)
        .into_iter()
        .filter(|known| known.missing.size && !reported.contains(known.local_key.as_str()))
        .take(MAX_SIZE_BACKFILL_PER_MAILBOX)
        .collect::<Vec<_>>();
    if missing.is_empty() {
        return;
    }
    if let Ok(fetched) = fetch_known_flag_updates(session, &missing).await {
        updates.extend(fetched);
    }
}

/// Fetches the threading header lines of messages cached before they were
/// recorded, newest UIDs first. Best effort: what fails is retried next pass.
async fn backfill_threading_headers<T>(
    session: &mut Session<T>,
    mailbox_name: &str,
    uid_validity: u32,
    known_messages: &[KnownRemoteMessage],
) -> Vec<RemoteThreadingHeader>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let mut missing = known_messages_for_mailbox(mailbox_name, uid_validity, known_messages)
        .into_iter()
        .filter(|known| known.missing.threading)
        .collect::<Vec<_>>();
    missing.sort_unstable_by_key(|known| std::cmp::Reverse(known.uid));
    missing.truncate(MAX_THREADING_BACKFILL_PER_MAILBOX);
    let mut headers = Vec::new();
    for chunk in missing.chunks(100) {
        let sequence = chunk
            .iter()
            .map(|known| known.uid.to_string())
            .collect::<Vec<_>>()
            .join(",");
        let Ok(stream) = session
            .uid_fetch(
                sequence,
                "(UID BODY.PEEK[HEADER.FIELDS (MESSAGE-ID IN-REPLY-TO REFERENCES)])",
            )
            .await
        else {
            break;
        };
        let Ok(fetched) = stream.try_collect::<Vec<_>>().await else {
            break;
        };
        for message in fetched {
            let Some(known) = message
                .uid
                .and_then(|uid| chunk.iter().find(|known| known.uid == uid))
            else {
                continue;
            };
            headers.push(RemoteThreadingHeader {
                local_key: known.local_key.clone(),
                header: message.header().unwrap_or_default().to_vec(),
            });
        }
    }
    headers
}

async fn fetch_mailbox_messages<T>(
    session: &mut Session<T>,
    mailbox: &RemoteMailbox,
    known_messages: &[KnownRemoteMessage],
    checkpoint: Option<&RemoteMailboxCheckpoint>,
    message_limit: usize,
    capabilities: SyncCapabilities,
) -> Result<MailboxFetchResult, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let selected =
        select_mailbox_for_sync(session, &mailbox.remote_name, capabilities.condstore).await?;
    let uid_validity = selected.uid_validity.unwrap_or_default();
    let plan = mailbox_sync_plan(checkpoint, uid_validity, selected.uid_next);
    let (mut uids, full_reconcile) = fetch_sync_uids(session, plan).await?;
    let active_uids = uids.clone();
    if !full_reconcile {
        uids.extend(
            known_messages
                .iter()
                .filter(|known| {
                    known.remote_mailbox == mailbox.remote_name
                        && known.uid_validity == uid_validity
                        && (known.needs_catalog_refresh || known.needs_body_refresh)
                })
                .map(|known| known.uid),
        );
        uids.sort_unstable();
        uids.dedup();
    }

    let mut work = plan_incremental_mailbox_work(
        &mailbox.remote_name,
        uid_validity,
        &uids,
        known_messages,
        message_limit,
    );
    let flag_sync = fetch_mailbox_flag_updates(
        session,
        FlagSyncContext {
            mailbox_name: &mailbox.remote_name,
            uid_validity,
            known_messages,
            active_known: work.known_active.clone(),
            checkpoint,
            highest_modseq: selected.highest_modseq,
            capabilities,
            full_reconcile,
            catalog_will_complete: work.catalog_remaining == 0,
        },
    )
    .await?;
    let threading_headers =
        backfill_threading_headers(session, &mailbox.remote_name, uid_validity, known_messages)
            .await;
    let body_uids = work.body_uids;
    let body_uid_set = body_uids.iter().copied().collect::<HashSet<_>>();
    let mut selected_uids = work.catalog_uids;
    selected_uids.extend(body_uids);
    selected_uids.sort_unstable();
    selected_uids.dedup();
    let mut messages = Vec::new();
    if !selected_uids.is_empty() {
        let pending = fetch_pending_message_metadata(session, &selected_uids).await?;
        messages.reserve(pending.len());
        for pending_message in pending {
            if body_uid_set.contains(&pending_message.uid) {
                messages.push(
                    fetch_selective_message_parts(session, mailbox, uid_validity, pending_message)
                        .await,
                );
            } else {
                messages.push(catalog_message(mailbox, uid_validity, pending_message));
            }
        }
        work.catalog_remaining = work.catalog_remaining.saturating_add(
            messages
                .iter()
                .filter(|message| !message.catalog_complete)
                .count(),
        );
    }

    Ok(MailboxFetchResult {
        messages,
        flag_updates: flag_sync.updates,
        threading_headers,
        state: RemoteMailboxState {
            remote_mailbox: mailbox.remote_name.clone(),
            uid_validity,
            uid_next: selected.uid_next,
            highest_modseq: flag_sync.highest_modseq,
            active_uids,
            full_reconcile,
            vanished_uids: flag_sync.vanished_uids,
            qresync_used: flag_sync.qresync_used,
            catalog_remaining: work.catalog_remaining,
        },
    })
}

async fn fetch_pending_message_metadata<T>(
    session: &mut Session<T>,
    selected_uids: &[u32],
) -> Result<Vec<PendingRemoteMessage>, ConnectorError>
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let sequence = selected_uids
        .iter()
        .map(u32::to_string)
        .collect::<Vec<_>>()
        .join(",");
    let fetched = session
        .uid_fetch(
            sequence,
            format!(
                "(UID FLAGS RFC822.SIZE BODY.PEEK[HEADER]<0.{}> BODYSTRUCTURE)",
                MAX_SYNC_HEADER_BYTES + 1
            ),
        )
        .await
        .map_err(protocol_error)?
        .try_collect::<Vec<_>>()
        .await
        .map_err(protocol_error)?;
    Ok(fetched
        .into_iter()
        .filter_map(|message| {
            let uid = message.uid?;
            let header = message.header().unwrap_or_default().to_vec();
            let (attachments, renderable_parts, structure_complete) =
                message.bodystructure().map_or_else(
                    || (Vec::new(), Vec::new(), false),
                    |structure| {
                        let (renderable_parts, renderable_complete) =
                            renderable_parts_from_bodystructure(structure);
                        (
                            remote_attachments_from_bodystructure(structure),
                            renderable_parts,
                            renderable_complete,
                        )
                    },
                );
            Some(PendingRemoteMessage {
                uid,
                flags: message_flags(&message),
                size_bytes: message.size.map(u64::from),
                body_complete: structure_complete
                    && !header.is_empty()
                    && header.len() <= MAX_SYNC_HEADER_BYTES,
                header,
                attachments,
                renderable_parts,
            })
        })
        .collect())
}

fn select_incremental_uids(
    sorted_uids: &[u32],
    highest_known_uid: Option<u32>,
    retry_uids: &[u32],
    message_limit: usize,
) -> Vec<u32> {
    if let Some(highest_known_uid) = highest_known_uid {
        // Newest first: when more mail arrived than one pass downloads, the
        // latest gets its text now and the rest follows as header-only
        // entries that later passes fill in.
        let mut selected = sorted_uids
            .iter()
            .rev()
            .copied()
            .filter(|uid| *uid > highest_known_uid)
            .collect::<Vec<_>>();
        let mut retries = retry_uids.to_vec();
        retries.sort_unstable_by(|left, right| right.cmp(left));
        retries.dedup();
        let selected_set = selected.iter().copied().collect::<HashSet<_>>();
        selected.extend(
            retries
                .into_iter()
                .filter(|uid| !selected_set.contains(uid)),
        );
        selected.truncate(message_limit);
        selected
    } else {
        sorted_uids[sorted_uids.len().saturating_sub(message_limit)..].to_vec()
    }
}

fn catalog_message(
    mailbox: &RemoteMailbox,
    uid_validity: u32,
    mut pending: PendingRemoteMessage,
) -> RemoteMessage {
    let catalog_complete =
        !pending.header.is_empty() && pending.header.len() <= MAX_SYNC_HEADER_BYTES;
    if pending.header.len() > MAX_SYNC_HEADER_BYTES {
        pending.header.clear();
    }
    RemoteMessage {
        remote_mailbox: mailbox.remote_name.clone(),
        mailbox_role: mailbox.role,
        uid_validity,
        uid: pending.uid,
        flags: pending.flags,
        renderable_message: assemble_selective_message(&pending.header, pending.uid, &[], false),
        attachments: pending.attachments,
        catalog_complete,
        body_requested: false,
        body_complete: false,
        size_bytes: pending.size_bytes,
    }
}

fn message_flags(message: &async_imap::types::Fetch) -> Vec<MessageFlag> {
    message
        .flags()
        .filter_map(|flag| match flag {
            async_imap::types::Flag::Seen => Some(MessageFlag::Seen),
            async_imap::types::Flag::Answered => Some(MessageFlag::Answered),
            async_imap::types::Flag::Flagged => Some(MessageFlag::Flagged),
            async_imap::types::Flag::Draft => Some(MessageFlag::Draft),
            async_imap::types::Flag::Deleted => Some(MessageFlag::Deleted),
            async_imap::types::Flag::Custom(keyword)
                if keyword.eq_ignore_ascii_case(FORWARDED_KEYWORD) =>
            {
                Some(MessageFlag::Forwarded)
            }
            _ => None,
        })
        .collect()
}

async fn fetch_selective_message_parts<T>(
    session: &mut Session<T>,
    mailbox: &RemoteMailbox,
    uid_validity: u32,
    mut pending: PendingRemoteMessage,
) -> RemoteMessage
where
    T: AsyncRead + AsyncWrite + Unpin + Debug + Send,
{
    let catalog_complete =
        !pending.header.is_empty() && pending.header.len() <= MAX_SYNC_HEADER_BYTES;
    let mut fetched_parts = Vec::new();
    if !pending.renderable_parts.is_empty() {
        let query = pending
            .renderable_parts
            .iter()
            .map(|part| {
                format!(
                    "BODY.PEEK[{}]<0.{}>",
                    part.section,
                    part.maximum_bytes.saturating_add(1)
                )
            })
            .collect::<Vec<_>>()
            .join(" ");
        let response = match session
            .uid_fetch(pending.uid.to_string(), format!("(UID {query})"))
            .await
        {
            Ok(stream) => stream.try_collect::<Vec<_>>().await.ok(),
            Err(_) => None,
        };
        if response.is_none() {
            pending.body_complete = false;
        }
        let fetched = response.as_ref().and_then(|response| {
            response
                .iter()
                .find(|message| message.uid == Some(pending.uid))
        });
        let mut text_total = 0_usize;
        let mut inline_total = 0_usize;
        for part in &pending.renderable_parts {
            let bytes = fetched.and_then(|message| {
                if part.path.is_empty() {
                    message.text()
                } else {
                    message.section(&SectionPath::Part(part.path.clone(), None))
                }
            });
            let total = match part.role {
                RenderablePartRole::Text => &mut text_total,
                RenderablePartRole::InlineImage => &mut inline_total,
            };
            let total_limit = match part.role {
                RenderablePartRole::Text => MAX_SYNC_TEXT_TOTAL_BYTES,
                RenderablePartRole::InlineImage => MAX_SYNC_INLINE_TOTAL_BYTES,
            };
            match bytes {
                Some(bytes)
                    if bytes.len() <= part.maximum_bytes
                        && bytes.len() <= total_limit.saturating_sub(*total) =>
                {
                    *total += bytes.len();
                    fetched_parts.push((part.clone(), bytes.to_vec()));
                }
                _ => pending.body_complete = false,
            }
        }
    }
    if pending.header.len() > MAX_SYNC_HEADER_BYTES {
        pending.header.clear();
    }
    let renderable_message = assemble_selective_message(
        &pending.header,
        pending.uid,
        &fetched_parts,
        pending.body_complete,
    );
    RemoteMessage {
        remote_mailbox: mailbox.remote_name.clone(),
        mailbox_role: mailbox.role,
        uid_validity,
        uid: pending.uid,
        flags: pending.flags,
        renderable_message,
        attachments: pending.attachments,
        catalog_complete,
        body_requested: true,
        body_complete: pending.body_complete,
        size_bytes: pending.size_bytes,
    }
}

fn remote_attachments_from_bodystructure(root: &BodyStructure<'_>) -> Vec<RemoteAttachmentPart> {
    let mut attachments = Vec::new();
    collect_remote_attachments(root, &mut Vec::new(), &mut attachments);
    attachments
}

fn renderable_parts_from_bodystructure(root: &BodyStructure<'_>) -> (Vec<RenderablePart>, bool) {
    let mut text_parts = Vec::new();
    let mut text_total = 0_usize;
    let mut complete = true;
    collect_primary_text_parts(
        root,
        &mut Vec::new(),
        &mut text_parts,
        &mut text_total,
        &mut complete,
    );

    let mut inline_parts = Vec::new();
    let mut inline_total = 0_usize;
    collect_inline_image_parts(
        root,
        &mut Vec::new(),
        &mut inline_parts,
        &mut inline_total,
        &mut complete,
    );
    text_parts.extend(inline_parts);
    (text_parts, complete)
}

fn collect_primary_text_parts(
    node: &BodyStructure<'_>,
    section_path: &mut Vec<u32>,
    parts: &mut Vec<RenderablePart>,
    total_bytes: &mut usize,
    complete: &mut bool,
) -> bool {
    match node {
        BodyStructure::Multipart { common, bodies, .. } => {
            let alternative = common.ty.subtype.eq_ignore_ascii_case("alternative");
            let mut found = false;
            for (index, child) in bodies.iter().enumerate() {
                let Ok(section) = u32::try_from(index + 1) else {
                    *complete = false;
                    continue;
                };
                section_path.push(section);
                let child_found =
                    collect_primary_text_parts(child, section_path, parts, total_bytes, complete);
                section_path.pop();
                found |= child_found;
                if child_found && !alternative {
                    break;
                }
            }
            found
        }
        BodyStructure::Text { common, other, .. } => {
            if bodystructure_attachment_name(common).is_some()
                || !common.ty.ty.eq_ignore_ascii_case("text")
                || !(common.ty.subtype.eq_ignore_ascii_case("plain")
                    || common.ty.subtype.eq_ignore_ascii_case("html"))
            {
                return false;
            }
            let size = other.octets as usize;
            if parts.len() >= MAX_SYNC_TEXT_PARTS
                || size > MAX_SYNC_TEXT_PART_BYTES
                || size > MAX_SYNC_TEXT_TOTAL_BYTES.saturating_sub(*total_bytes)
            {
                *complete = false;
                return true;
            }
            let Some(part) = renderable_part(common, other, section_path, RenderablePartRole::Text)
            else {
                *complete = false;
                return true;
            };
            *total_bytes += size;
            parts.push(part);
            true
        }
        BodyStructure::Message { common, .. } => {
            if bodystructure_attachment_name(common).is_none() {
                *complete = false;
                true
            } else {
                false
            }
        }
        BodyStructure::Basic { .. } => false,
    }
}

fn collect_inline_image_parts(
    node: &BodyStructure<'_>,
    section_path: &mut Vec<u32>,
    parts: &mut Vec<RenderablePart>,
    total_bytes: &mut usize,
    complete: &mut bool,
) {
    if let BodyStructure::Multipart { bodies, .. } = node {
        for (index, child) in bodies.iter().enumerate() {
            let Ok(section) = u32::try_from(index + 1) else {
                *complete = false;
                continue;
            };
            section_path.push(section);
            collect_inline_image_parts(child, section_path, parts, total_bytes, complete);
            section_path.pop();
        }
        return;
    }

    let (common, other) = match node {
        BodyStructure::Basic { common, other, .. } | BodyStructure::Text { common, other, .. } => {
            (common, other)
        }
        BodyStructure::Message { .. } | BodyStructure::Multipart { .. } => return,
    };
    let is_supported_raster = common.ty.ty.eq_ignore_ascii_case("image")
        && matches!(
            common.ty.subtype.to_ascii_lowercase().as_str(),
            "png" | "jpeg" | "jpg" | "gif"
        );
    let is_inline = common
        .disposition
        .as_ref()
        .is_some_and(|value| value.ty.eq_ignore_ascii_case("inline"))
        || other.id.is_some();
    if !is_supported_raster || !is_inline {
        return;
    }
    let size = other.octets as usize;
    if parts.len() >= MAX_SYNC_INLINE_PARTS
        || size > MAX_SYNC_INLINE_PART_BYTES
        || size > MAX_SYNC_INLINE_TOTAL_BYTES.saturating_sub(*total_bytes)
    {
        *complete = false;
        return;
    }
    let Some(part) = renderable_part(common, other, section_path, RenderablePartRole::InlineImage)
    else {
        *complete = false;
        return;
    };
    *total_bytes += size;
    parts.push(part);
}

fn renderable_part(
    common: &BodyContentCommon<'_>,
    other: &BodyContentSinglePart<'_>,
    section_path: &[u32],
    role: RenderablePartRole,
) -> Option<RenderablePart> {
    let path = section_path.to_vec();
    let section = section_name(section_path);
    let content_type = format!(
        "{}/{}",
        validated_mime_token(&common.ty.ty)?,
        validated_mime_token(&common.ty.subtype)?
    );
    let mut headers = format!("Content-Type: {content_type}");
    if let Some(parameters) = common.ty.params.as_deref() {
        for (name, value) in parameters.iter().take(8) {
            let Some(name) = validated_mime_token(name) else {
                continue;
            };
            let Some(value) = safe_mime_header_value(value, 512) else {
                continue;
            };
            write!(headers, "; {name}=\"{}\"", escape_mime_parameter(value))
                .expect("writing to a String cannot fail");
        }
    }
    headers.push_str("\r\nContent-Transfer-Encoding: ");
    let transfer_encoding = transfer_encoding_name(&other.transfer_encoding);
    headers.push_str(validated_mime_token(&transfer_encoding)?);
    headers.push_str("\r\n");
    if let Some(content_id) = other
        .id
        .as_deref()
        .and_then(|value| safe_mime_header_value(value, 998))
    {
        headers.push_str("Content-ID: ");
        headers.push_str(content_id);
        headers.push_str("\r\n");
    }
    if role == RenderablePartRole::InlineImage {
        headers.push_str("Content-Disposition: inline\r\n");
    }
    Some(RenderablePart {
        section,
        path,
        mime_headers: headers.into_bytes(),
        role,
        maximum_bytes: other.octets as usize,
    })
}

fn validated_mime_token(value: &str) -> Option<&str> {
    (!value.is_empty()
        && value.bytes().all(|byte| {
            byte.is_ascii_alphanumeric()
                || matches!(
                    byte,
                    b'!' | b'#' | b'$' | b'&' | b'^' | b'_' | b'.' | b'+' | b'-'
                )
        }))
    .then_some(value)
}

fn safe_mime_header_value(value: &str, maximum_length: usize) -> Option<&str> {
    (value.len() <= maximum_length && !value.chars().any(char::is_control)).then_some(value)
}

fn escape_mime_parameter(value: &str) -> String {
    value.replace('\\', "\\\\").replace('"', "\\\"")
}

fn assemble_selective_message(
    original_header: &[u8],
    uid: u32,
    fetched_parts: &[(RenderablePart, Vec<u8>)],
    body_complete: bool,
) -> Vec<u8> {
    let serial = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |duration| duration.as_nanos());
    let outer_boundary = format!("maicenta-related-{uid}-{serial:x}");
    let alternative_boundary = format!("maicenta-alternative-{uid}-{serial:x}");
    let mut message = filtered_message_headers(original_header);
    message.extend_from_slice(b"MIME-Version: 1.0\r\n");
    message.extend_from_slice(
        format!("Content-Type: multipart/related; boundary=\"{outer_boundary}\"\r\n\r\n")
            .as_bytes(),
    );

    let text_parts = fetched_parts
        .iter()
        .filter(|(part, _)| part.role == RenderablePartRole::Text)
        .collect::<Vec<_>>();
    let inline_parts = fetched_parts
        .iter()
        .filter(|(part, _)| part.role == RenderablePartRole::InlineImage)
        .collect::<Vec<_>>();

    message.extend_from_slice(format!("--{outer_boundary}\r\n").as_bytes());
    if text_parts.len() > 1 {
        message.extend_from_slice(
            format!(
                "Content-Type: multipart/alternative; boundary=\"{alternative_boundary}\"\r\n\r\n"
            )
            .as_bytes(),
        );
        for (part, body) in text_parts {
            message.extend_from_slice(format!("--{alternative_boundary}\r\n").as_bytes());
            append_mime_part(&mut message, part, body);
        }
        message.extend_from_slice(format!("--{alternative_boundary}--\r\n").as_bytes());
    } else if let Some((part, body)) = text_parts.first() {
        append_mime_part(&mut message, part, body);
    } else {
        message.extend_from_slice(b"Content-Type: text/plain; charset=utf-8\r\n\r\n");
        if body_complete {
            message.extend_from_slice(b"Message without a displayable text body.\r\n");
        } else {
            message.extend_from_slice(
                b"The displayable message body could not be downloaded completely.\r\n",
            );
        }
    }

    for (part, body) in inline_parts {
        message.extend_from_slice(format!("--{outer_boundary}\r\n").as_bytes());
        append_mime_part(&mut message, part, body);
    }
    message.extend_from_slice(format!("--{outer_boundary}--\r\n").as_bytes());
    message
}

fn append_mime_part(message: &mut Vec<u8>, part: &RenderablePart, body: &[u8]) {
    message.extend_from_slice(&part.mime_headers);
    message.extend_from_slice(b"\r\n");
    message.extend_from_slice(body);
    if !body.ends_with(b"\n") {
        message.extend_from_slice(b"\r\n");
    }
}

fn filtered_message_headers(original: &[u8]) -> Vec<u8> {
    let mut filtered = Vec::new();
    let mut skip_continuation = false;
    for raw_line in original.split(|byte| *byte == b'\n') {
        let line = raw_line.strip_suffix(b"\r").unwrap_or(raw_line);
        if line.is_empty() {
            break;
        }
        let continuation = matches!(line.first(), Some(b' ' | b'\t'));
        if continuation {
            if !skip_continuation {
                filtered.extend_from_slice(line);
                filtered.extend_from_slice(b"\r\n");
            }
            continue;
        }
        let name = line.split(|byte| *byte == b':').next().unwrap_or_default();
        skip_continuation = [
            b"content-type".as_slice(),
            b"content-transfer-encoding".as_slice(),
            b"content-disposition".as_slice(),
            b"mime-version".as_slice(),
        ]
        .iter()
        .any(|blocked| name.eq_ignore_ascii_case(blocked));
        if !skip_continuation {
            filtered.extend_from_slice(line);
            filtered.extend_from_slice(b"\r\n");
        }
    }
    filtered
}

fn collect_remote_attachments(
    node: &BodyStructure<'_>,
    section_path: &mut Vec<u32>,
    attachments: &mut Vec<RemoteAttachmentPart>,
) {
    if let BodyStructure::Multipart { bodies, .. } = node {
        for (index, child) in bodies.iter().enumerate() {
            let Ok(section) = u32::try_from(index + 1) else {
                continue;
            };
            section_path.push(section);
            collect_remote_attachments(child, section_path, attachments);
            section_path.pop();
        }
        return;
    }

    let (common, single_part) = match node {
        BodyStructure::Basic { common, other, .. }
        | BodyStructure::Text { common, other, .. }
        | BodyStructure::Message { common, other, .. } => (common, other),
        BodyStructure::Multipart { .. } => return,
    };
    let Some(file_name) = bodystructure_attachment_name(common) else {
        return;
    };
    let section = section_name(section_path);
    let content_type = format!(
        "{}/{}",
        common.ty.ty.to_ascii_lowercase(),
        common.ty.subtype.to_ascii_lowercase()
    );
    attachments.push(RemoteAttachmentPart {
        section,
        file_name,
        content_type,
        decoded_size_hint: decoded_size_hint(single_part),
        transfer_encoding: transfer_encoding_name(&single_part.transfer_encoding),
    });
}

fn section_name(section_path: &[u32]) -> String {
    if section_path.is_empty() {
        "TEXT".into()
    } else {
        section_path
            .iter()
            .map(u32::to_string)
            .collect::<Vec<_>>()
            .join(".")
    }
}

fn bodystructure_attachment_name(common: &BodyContentCommon<'_>) -> Option<String> {
    let disposition = common.disposition.as_ref();
    if disposition.is_some_and(|value| value.ty.eq_ignore_ascii_case("inline")) {
        return None;
    }
    let disposition_parameters =
        parameter_pairs(disposition.and_then(|value| value.params.as_deref()));
    let type_parameters = parameter_pairs(common.ty.params.as_deref());
    let names = |parameters: &[(&str, &str)], name: &str| {
        parameters.iter().any(|(key, _)| {
            let key = key.to_ascii_lowercase();
            key == name || key.starts_with(&format!("{name}*"))
        })
    };
    let is_attachment =
        disposition.is_some_and(|value| value.ty.eq_ignore_ascii_case("attachment"));
    if !is_attachment
        && !names(&disposition_parameters, "filename")
        && !names(&type_parameters, "name")
    {
        return None;
    }
    // Names are listed as the sender encoded them, as RFC 2047 words or
    // RFC 2231 pieces; decoded, they keep their extension.
    let decoded = maicenta_rendering::decode_attachment_name(
        &type_parameters,
        disposition.map(|value| (value.ty.as_ref(), disposition_parameters.as_slice())),
    );
    decoded.or_else(|| Some("attachment.bin".into()))
}

fn parameter_pairs<'a>(
    parameters: Option<&'a [(std::borrow::Cow<'a, str>, std::borrow::Cow<'a, str>)]>,
) -> Vec<(&'a str, &'a str)> {
    parameters
        .unwrap_or_default()
        .iter()
        .map(|(key, value)| (key.as_ref(), value.as_ref()))
        .collect()
}

fn decoded_size_hint(part: &BodyContentSinglePart<'_>) -> u64 {
    let octets = u64::from(part.octets);
    match part.transfer_encoding {
        ContentEncoding::Base64 => octets.saturating_mul(3).saturating_div(4),
        _ => octets,
    }
}

fn transfer_encoding_name(encoding: &ContentEncoding<'_>) -> String {
    match encoding {
        ContentEncoding::SevenBit => "7bit".into(),
        ContentEncoding::EightBit => "8bit".into(),
        ContentEncoding::Binary => "binary".into(),
        ContentEncoding::Base64 => "base64".into(),
        ContentEncoding::QuotedPrintable => "quoted-printable".into(),
        ContentEncoding::Other(value) => value.to_ascii_lowercase(),
    }
}

const fn mailbox_sync_priority(role: MailboxRole) -> u8 {
    match role {
        MailboxRole::Inbox => 0,
        MailboxRole::Drafts => 1,
        MailboxRole::Sent => 2,
        MailboxRole::Archive => 3,
        MailboxRole::Trash => 4,
        MailboxRole::Junk => 5,
        MailboxRole::Custom => 6,
        MailboxRole::Aggregate => 7,
    }
}

/// Decodes an IMAP mailbox name from modified UTF-7 (RFC 3501, section
/// 5.1.3) for display, such as `Entw&APw-rfe` to `Entwürfe`. The server name
/// itself stays encoded, as the server expects it. A name that is not valid
/// modified UTF-7 is shown as the server sent it.
#[must_use]
pub fn decode_mailbox_name(name: &str) -> String {
    let mut decoded = String::with_capacity(name.len());
    let mut rest = name;
    while let Some(start) = rest.find('&') {
        decoded.push_str(&rest[..start]);
        let shifted = &rest[start + 1..];
        let Some(end) = shifted.find('-') else {
            return name.to_owned();
        };
        let encoded = &shifted[..end];
        if encoded.is_empty() {
            decoded.push('&');
        } else {
            let Some(text) = decode_modified_base64(encoded) else {
                return name.to_owned();
            };
            decoded.push_str(&text);
        }
        rest = &shifted[end + 1..];
    }
    decoded.push_str(rest);
    decoded
}

/// Decodes the UTF-16 text of one `&…-` section, written in base64 with `,`
/// in place of `/` and without padding.
fn decode_modified_base64(encoded: &str) -> Option<String> {
    let mut bits = 0_u32;
    let mut bit_count = 0_u32;
    let mut units = Vec::with_capacity(encoded.len() * 6 / 16);
    for byte in encoded.bytes() {
        let value = match byte {
            b'A'..=b'Z' => byte - b'A',
            b'a'..=b'z' => byte - b'a' + 26,
            b'0'..=b'9' => byte - b'0' + 52,
            b'+' => 62,
            b',' => 63,
            _ => return None,
        };
        bits = (bits << 6) | u32::from(value);
        bit_count += 6;
        if bit_count >= 16 {
            bit_count -= 16;
            units.push(u16::try_from(bits >> bit_count).ok()?);
            bits &= (1 << bit_count) - 1;
        }
    }
    // What is left are fewer than six zero bits that fill the last character.
    if bit_count >= 6 || bits != 0 {
        return None;
    }
    String::from_utf16(&units).ok()
}

fn mailbox_role(name: &str, attributes: &[NameAttribute<'_>]) -> MailboxRole {
    for attribute in attributes {
        match attribute {
            NameAttribute::Drafts => return MailboxRole::Drafts,
            NameAttribute::Sent => return MailboxRole::Sent,
            NameAttribute::Archive => return MailboxRole::Archive,
            NameAttribute::Trash => return MailboxRole::Trash,
            NameAttribute::Junk => return MailboxRole::Junk,
            NameAttribute::All | NameAttribute::Flagged => return MailboxRole::Aggregate,
            // Gmail's Important label (RFC 8457).
            NameAttribute::Extension(name) if name.eq_ignore_ascii_case("\\Important") => {
                return MailboxRole::Aggregate;
            }
            _ => {}
        }
    }
    let leaf_name = name
        .rsplit(['.', '/', '\\'])
        .next()
        .unwrap_or(name)
        .trim()
        .to_ascii_lowercase();
    match leaf_name.as_str() {
        "inbox" => MailboxRole::Inbox,
        "draft" | "drafts" | "entwurf" | "entwürfe" => MailboxRole::Drafts,
        "sent" | "sent items" | "sent messages" | "gesendet" => MailboxRole::Sent,
        "archive" | "archiv" => MailboxRole::Archive,
        "trash" | "deleted items" | "deleted messages" | "papierkorb" => MailboxRole::Trash,
        "junk" | "junk email" | "spam" | "spambucket" => MailboxRole::Junk,
        _ => MailboxRole::Custom,
    }
}

fn smtp_transport(
    account: &MailAccount,
    credential: MailCredential<'_>,
) -> Result<AsyncSmtpTransport<Tokio1Executor>, ConnectorError> {
    let builder = match account.smtp_security {
        TransportSecurity::Tls => AsyncSmtpTransport::<Tokio1Executor>::relay(&account.smtp_host),
        TransportSecurity::StartTls => {
            AsyncSmtpTransport::<Tokio1Executor>::starttls_relay(&account.smtp_host)
        }
    }
    .map_err(|error| ConnectorError::InvalidConfiguration(error.to_string()))?;
    let builder = builder
        .port(account.smtp_port)
        .credentials(Credentials::new(
            account.smtp_username.clone(),
            credential.secret(),
        ));
    let builder = match credential {
        MailCredential::Password(_) => builder,
        MailCredential::OAuth2AccessToken(_) => builder.authentication(vec![Mechanism::Xoauth2]),
    };
    Ok(builder.timeout(Some(NETWORK_TIMEOUT)).build())
}

#[cfg(test)]
mod tests {
    use std::collections::HashSet;

    use async_imap::{
        Client,
        imap_proto::{AttributeValue, NameAttribute, Response},
    };
    use maicenta_domain::{
        AccountId, MailAccount, MailAddress, MailProvider, MailboxRole, TransportSecurity,
    };
    use maicenta_rendering::{MessageRenderer, RenderPolicy};

    use super::{
        ConnectorError, KnownRemoteMessage, MailboxSyncPlan, MissingDetails, MoveStrategy,
        OutgoingAttachment, OutgoingMessage, RemoteMailbox, RemoteMailboxCheckpoint,
        RemoteMessageDeletion, RenderablePartRole, ValidatedSectionPath, XOAuth2Authenticator,
        assemble_selective_message, build_content_message, build_draft_message, build_message,
        decode_mailbox_name, delete_in_session, draft_message_id, filter_known_vanished_uids,
        is_message_id, mailbox_role, mailbox_sync_plan, mailbox_sync_priority, new_message_id,
        ordered_mailboxes_for_sync, plan_incremental_mailbox_work, protocol_error,
        remote_attachments_from_bodystructure, renderable_parts_from_bodystructure,
        safe_move_strategy, select_incremental_uids, sign_in_error, stable_remote_key,
        validated_section_path, with_login_retries,
    };
    use super::{RemoteSearchCriteria, imap_search_date, imap_search_query};

    fn mail_account() -> MailAccount {
        MailAccount {
            id: AccountId::parse("work").expect("account id"),
            provider: MailProvider::ImapSmtp,
            display_name: "MAICENTA User".into(),
            email: MailAddress::new("user@example.org", Some("MAICENTA User".into()))
                .expect("mail address"),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: TransportSecurity::Tls,
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: TransportSecurity::StartTls,
            smtp_username: "user@example.org".into(),
            aliases: vec![
                MailAddress::new("kontakt@example.org", Some("MAICENTA Support".into()))
                    .expect("alias"),
            ],
            last_sync_at_ms: None,
        }
    }

    /// Signs in to a server that knows an empty inbox with UIDNEXT 101 and
    /// an archive, and records the commands it gets.
    async fn scripted_session() -> (
        super::Session<tokio::io::DuplexStream>,
        std::sync::Arc<std::sync::Mutex<Vec<String>>>,
    ) {
        use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};

        let (client, server) = tokio::io::duplex(8 * 1024);
        let commands = std::sync::Arc::new(std::sync::Mutex::new(Vec::new()));
        let seen = commands.clone();
        tokio::spawn(async move {
            let mut server = BufReader::new(server);
            let mut line = String::new();
            while server.read_line(&mut line).await.is_ok_and(|read| read > 0) {
                let (tag, command) = line.trim_end().split_once(' ').expect("tagged command");
                let answer = if command.starts_with("CAPABILITY") {
                    "* CAPABILITY IMAP4rev1 IDLE\r\n"
                } else if command.starts_with("LIST") {
                    "* LIST () \"/\" INBOX\r\n* LIST () \"/\" Archiv\r\n"
                } else if command.starts_with("SELECT") {
                    "* 0 EXISTS\r\n* OK [UIDVALIDITY 7] ok\r\n* OK [UIDNEXT 101] ok\r\n"
                } else {
                    ""
                };
                let reply = format!("{answer}{tag} OK done\r\n");
                seen.lock().expect("commands").push(command.to_owned());
                line.clear();
                if server.get_mut().write_all(reply.as_bytes()).await.is_err() {
                    break;
                }
            }
        });
        let session = super::authenticate_imap(
            super::Client::new(client),
            "user",
            super::MailCredential::Password("secret"),
        )
        .await
        .expect("session");
        (session, commands)
    }

    #[tokio::test]
    async fn checks_the_inbox_without_touching_other_folders() {
        use std::sync::atomic::AtomicBool;

        use maicenta_domain::MailboxScope;

        let checkpoint = super::RemoteMailboxCheckpoint {
            remote_mailbox: "INBOX".into(),
            uid_validity: 7,
            uid_next: Some(101),
            highest_modseq: None,
            catalog_complete: true,
            force_full_reconcile: false,
        };
        for (scope, selected) in [
            (MailboxScope::Inbox, "INBOX"),
            (MailboxScope::Others, "Archiv"),
        ] {
            let (mut session, commands) = scripted_session().await;
            let result = super::synchronize_session(
                &mut session,
                &[],
                std::slice::from_ref(&checkpoint),
                25,
                scope,
                &AtomicBool::new(false),
            )
            .await
            .expect("pass");
            assert_eq!(result.mailbox_states.len(), 1);
            assert_eq!(result.mailbox_states[0].remote_mailbox, selected);
            let listed = commands
                .lock()
                .expect("commands")
                .iter()
                .any(|command| command.starts_with("LIST"));
            assert_eq!(listed, scope == MailboxScope::Others);
        }
    }

    #[tokio::test]
    async fn waiting_reports_mail_that_is_already_there() {
        let (session, commands) = scripted_session().await;
        let result = super::wait_for_mailbox_change_in_session(
            session,
            "INBOX",
            Some((7, 100)),
            std::time::Duration::from_secs(15),
        )
        .await
        .expect("wait");
        assert!(result.idle_supported && result.changed);
        assert!(!commands.lock().expect("commands").contains(&"IDLE".into()));
    }

    #[test]
    fn notices_mail_that_came_between_two_waits() {
        use super::has_unseen_arrivals;

        let known = Some((7, 100));
        assert!(has_unseen_arrivals(known, Some(7), Some(101)));
        assert!(!has_unseen_arrivals(known, Some(7), Some(100)));
        // Unknown or renumbered mailboxes are left to the synchronization.
        assert!(!has_unseen_arrivals(known, Some(8), Some(500)));
        assert!(!has_unseen_arrivals(known, Some(7), None));
        assert!(!has_unseen_arrivals(None, Some(7), Some(101)));
    }

    #[test]
    fn decodes_mailbox_names_written_in_modified_utf7() {
        assert_eq!(decode_mailbox_name("Entw&APw-rfe"), "Entwürfe");
        assert_eq!(decode_mailbox_name("H&APY-ller"), "Höller");
        assert_eq!(decode_mailbox_name("INBOX/Gel&APY-scht"), "INBOX/Gelöscht");
        assert_eq!(
            decode_mailbox_name("~peter/mail/&U,BTFw-/&ZeVnLIqe-"),
            "~peter/mail/台北/日本語"
        );
        assert_eq!(decode_mailbox_name("Tom &- Jerry"), "Tom & Jerry");
        assert_eq!(decode_mailbox_name("&2D3eAA-"), "😀");
        assert_eq!(decode_mailbox_name("Archiv"), "Archiv");
        // Names that are not modified UTF-7 are shown as they are.
        for raw in ["Foo&bar", "&APw", "&AP-", "&A!w-", "&2D0-"] {
            assert_eq!(decode_mailbox_name(raw), raw);
        }
    }

    #[test]
    fn remote_keys_are_stable_and_portable() {
        assert_eq!(stable_remote_key("INBOX"), stable_remote_key("INBOX"));
        assert_ne!(stable_remote_key("INBOX"), stable_remote_key("Archive"));
        assert!(
            stable_remote_key("Ordner/Unterordner")
                .bytes()
                .all(|value| value.is_ascii_hexdigit())
        );
    }

    #[test]
    fn incremental_selection_catches_up_without_redownloading_known_uids() {
        let uids = [1, 2, 3, 4, 5, 6];
        assert_eq!(select_incremental_uids(&uids, None, &[], 3), [4, 5, 6]);
        assert_eq!(select_incremental_uids(&uids, Some(3), &[], 2), [6, 5]);
        assert_eq!(select_incremental_uids(&uids, Some(5), &[2], 2), [6, 2]);
        assert_eq!(select_incremental_uids(&uids, Some(6), &[4], 2), [4]);
    }

    #[test]
    fn uidnext_checkpoint_selects_delta_only_when_it_is_safe() {
        let checkpoint = RemoteMailboxCheckpoint {
            remote_mailbox: "INBOX".into(),
            uid_validity: 42,
            uid_next: Some(100),
            highest_modseq: Some(900),
            catalog_complete: true,
            force_full_reconcile: false,
        };

        assert_eq!(
            mailbox_sync_plan(Some(&checkpoint), 42, Some(105)),
            MailboxSyncPlan::Delta {
                first_uid: 100,
                last_uid: 104,
            }
        );
        assert_eq!(
            mailbox_sync_plan(Some(&checkpoint), 42, Some(100)),
            MailboxSyncPlan::Delta {
                first_uid: 100,
                last_uid: 99,
            }
        );
        assert_eq!(
            mailbox_sync_plan(Some(&checkpoint), 43, Some(105)),
            MailboxSyncPlan::Full
        );
        assert_eq!(
            mailbox_sync_plan(Some(&checkpoint), 42, Some(99)),
            MailboxSyncPlan::Full
        );
        let mut incomplete = checkpoint.clone();
        incomplete.catalog_complete = false;
        assert_eq!(
            mailbox_sync_plan(Some(&incomplete), 42, Some(105)),
            MailboxSyncPlan::Full
        );
        let mut forced = checkpoint;
        forced.force_full_reconcile = true;
        assert_eq!(
            mailbox_sync_plan(Some(&forced), 42, Some(105)),
            MailboxSyncPlan::Full
        );
    }

    #[test]
    fn vanished_ranges_only_remove_uids_present_in_the_local_catalogue() {
        let known_uids = [2, 4, 9, 25].into_iter().collect::<HashSet<_>>();

        assert_eq!(
            filter_known_vanished_uids(&known_uids, &[1..=3, 8..=20]),
            [2, 9]
        );
    }

    #[test]
    fn catalog_selection_includes_older_unknown_headers_without_body_downloads() {
        let known = [KnownRemoteMessage {
            local_key: "message.6".into(),
            remote_mailbox: "INBOX".into(),
            uid_validity: 42,
            uid: 6,
            needs_catalog_refresh: true,
            needs_body_refresh: false,
            missing: MissingDetails::default(),
        }];
        let work = plan_incremental_mailbox_work("INBOX", 42, &[1, 2, 3, 4, 5, 6], &known, 2);
        assert_eq!(work.catalog_uids, [1, 2, 3, 4, 5, 6]);
        assert!(work.body_uids.is_empty(), "no body UIDs should be planned");
        assert_eq!(work.catalog_remaining, 0);
    }

    #[test]
    fn catalog_retries_cannot_starve_an_unknown_old_message() {
        let known = (2..=252)
            .map(|uid| KnownRemoteMessage {
                local_key: format!("message.{uid}"),
                remote_mailbox: "INBOX".into(),
                uid_validity: 42,
                uid,
                needs_catalog_refresh: true,
                needs_body_refresh: false,
                missing: MissingDetails::default(),
            })
            .collect::<Vec<_>>();
        let uids = (1..=252).collect::<Vec<_>>();

        let work = plan_incremental_mailbox_work("INBOX", 42, &uids, &known, 2);

        assert_eq!(work.catalog_uids.len(), 250);
        assert!(work.catalog_uids.contains(&1));
        assert_eq!(work.catalog_remaining, 2);
    }

    #[test]
    fn extracts_downloadable_parts_and_section_paths_from_bodystructure() {
        let response = b"* 1 FETCH (BODYSTRUCTURE (((\"TEXT\" \"PLAIN\" (\"CHARSET\" \"UTF-8\") NIL NIL \"7BIT\" 20 1 NIL NIL NIL NIL)(\"IMAGE\" \"PNG\" (\"NAME\" \"logo.png\") \"<logo@example.org>\" NIL \"BASE64\" 100 NIL (\"INLINE\" (\"FILENAME\" \"logo.png\")) NIL) \"RELATED\" (\"BOUNDARY\" \"related\") NIL NIL)(\"APPLICATION\" \"PDF\" (\"NAME\" \"report.pdf\") NIL NIL \"BASE64\" 400 NIL (\"ATTACHMENT\" (\"FILENAME\" \"report.pdf\")) NIL) \"MIXED\" (\"BOUNDARY\" \"mixed\") NIL NIL))\r\n";
        let (_, parsed) = Response::parse(response).expect("BODYSTRUCTURE response");
        let Response::Fetch(_, attributes) = parsed else {
            panic!("expected FETCH response");
        };
        let bodystructure = attributes
            .iter()
            .find_map(|attribute| match attribute {
                AttributeValue::BodyStructure(value) => Some(value),
                _ => None,
            })
            .expect("BODYSTRUCTURE");

        let attachments = remote_attachments_from_bodystructure(bodystructure);

        assert_eq!(attachments.len(), 1);
        assert_eq!(attachments[0].section, "2");
        assert_eq!(attachments[0].file_name, "report.pdf");
        assert_eq!(attachments[0].content_type, "application/pdf");
        assert_eq!(attachments[0].decoded_size_hint, 300);
        assert_eq!(attachments[0].transfer_encoding, "base64");

        let (renderable, complete) = renderable_parts_from_bodystructure(bodystructure);
        assert!(complete);
        assert_eq!(renderable.len(), 2);
        assert_eq!(renderable[0].section, "1.1");
        assert_eq!(renderable[0].role, RenderablePartRole::Text);
        assert_eq!(renderable[1].section, "1.2");
        assert_eq!(renderable[1].role, RenderablePartRole::InlineImage);

        let synthesized = assemble_selective_message(
            b"From: Anna <anna@example.org>\r\nSubject: Selective\r\nMIME-Version: 1.0\r\nContent-Type: multipart/mixed; boundary=sender\r\n\r\n",
            7,
            &[
                (renderable[0].clone(), b"Hello selective".to_vec()),
                (renderable[1].clone(), b"aW1hZ2U=".to_vec()),
            ],
            true,
        );
        let rendered = MessageRenderer
            .render(&synthesized, RenderPolicy::default())
            .expect("render selective MIME");
        assert_eq!(rendered.subject.as_deref(), Some("Selective"));
        assert_eq!(rendered.plain_text.as_deref(), Some("Hello selective"));
        assert_eq!(rendered.attachment_count, 0);
        let synthesized = String::from_utf8(synthesized).expect("synthetic MIME");
        assert!(synthesized.contains("Content-ID: <logo@example.org>"));
        assert!(!synthesized.contains("boundary=sender"));
        assert!(!synthesized.contains("report.pdf"));
    }

    #[test]
    fn keeps_unreadable_server_responses_out_of_error_messages() {
        let header = "X-Envelope-From: <geld-info@gmx.de>\r\n".repeat(200);
        let error = protocol_error(format!(
            "io: Error(Error {{ input: [42, 32, 50], code: Char }}) during parsing of \"* 2092 FETCH {header}\""
        ));

        let message = error.to_string();
        assert!(message.contains("could not be read"), "{message}");
        assert!(!message.contains("geld-info"), "{message}");
        assert!(!message.contains("[42"), "{message}");
        assert!(message.chars().count() < 400, "{message}");
        assert!(
            protocol_error("x".repeat(1000)).to_string().ends_with('…'),
            "other long errors are cut short"
        );
    }

    #[test]
    fn reads_bodystructures_with_unencoded_umlauts_in_file_names() {
        // Servers pass file names on as the sender wrote them; older mail
        // holds raw UTF-8 or Latin-1 there instead of encoded words.
        for (file_name, expected) in [
            ("Küche.pdf".as_bytes(), "Küche.pdf"),
            (b"K\xfcche.pdf".as_slice(), "K\u{fffd}che.pdf"),
        ] {
            let mut response = b"* 2092 FETCH (UID 12701 RFC822.SIZE 219288 BODY[HEADER]<0> {11}\r\nSubject: x\n BODYSTRUCTURE ((\"TEXT\" \"PLAIN\" (\"CHARSET\" \"UTF-8\") NIL NIL \"7BIT\" 20 1 NIL NIL NIL NIL)(\"APPLICATION\" \"PDF\" (\"NAME\" \"".to_vec();
            response.extend_from_slice(file_name);
            response.extend_from_slice(
                b"\") NIL NIL \"BASE64\" 400 NIL (\"ATTACHMENT\" (\"FILENAME\" \"",
            );
            response.extend_from_slice(file_name);
            response
                .extend_from_slice(b"\")) NIL) \"MIXED\" (\"BOUNDARY\" \"mixed\") NIL NIL))\r\n");
            let (_, parsed) = Response::parse(&response).expect("FETCH with 8-bit file name");
            let Response::Fetch(_, attributes) = parsed else {
                panic!("expected FETCH response");
            };
            let bodystructure = attributes
                .iter()
                .find_map(|attribute| match attribute {
                    AttributeValue::BodyStructure(value) => Some(value),
                    _ => None,
                })
                .expect("BODYSTRUCTURE");

            let attachments = remote_attachments_from_bodystructure(bodystructure);
            assert_eq!(attachments.len(), 1);
            assert_eq!(attachments[0].file_name, expected);
        }
    }

    #[test]
    fn decodes_encoded_file_names_of_bodystructures() {
        // As Outlook sends long names: split into encoded words, or as
        // RFC 2231 pieces.
        for (parameters, expected) in [
            (
                br#""NAME" "=?utf-8?B?TGFuZHdlaHJzdHJhw59lIFs=?= =?utf-8?Q?6].pdf?=""#.as_slice(),
                "Landwehrstraße [6].pdf",
            ),
            (
                br#""NAME*0*" "utf-8''Gr%C3%BC%C3%9Fe%20" "NAME*1*" "aus%20Augsburg.pdf""#
                    .as_slice(),
                "Grüße aus Augsburg.pdf",
            ),
        ] {
            let mut response = b"* 2092 FETCH (UID 12701 RFC822.SIZE 219288 BODY[HEADER]<0> {11}\r\nSubject: x\n BODYSTRUCTURE ((\"TEXT\" \"PLAIN\" (\"CHARSET\" \"UTF-8\") NIL NIL \"7BIT\" 20 1 NIL NIL NIL NIL)(\"APPLICATION\" \"PDF\" (".to_vec();
            response.extend_from_slice(parameters);
            response.extend_from_slice(
                b") NIL NIL \"BASE64\" 400 NIL (\"ATTACHMENT\" NIL) NIL) \"MIXED\" (\"BOUNDARY\" \"mixed\") NIL NIL))\r\n",
            );
            let (_, parsed) = Response::parse(&response).expect("FETCH with encoded name");
            let Response::Fetch(_, attributes) = parsed else {
                panic!("expected FETCH response");
            };
            let bodystructure = attributes
                .iter()
                .find_map(|attribute| match attribute {
                    AttributeValue::BodyStructure(value) => Some(value),
                    _ => None,
                })
                .expect("BODYSTRUCTURE");

            let attachments = remote_attachments_from_bodystructure(bodystructure);
            assert_eq!(attachments.len(), 1);
            assert_eq!(attachments[0].file_name, expected);
        }
    }

    #[test]
    fn rejects_unsafe_imap_section_values() {
        assert_eq!(
            validated_section_path("2.1").expect("section"),
            ValidatedSectionPath::Part(vec![2, 1])
        );
        assert_eq!(
            validated_section_path("TEXT").expect("root section"),
            ValidatedSectionPath::Text
        );
        for unsafe_value in ["", "text", "0", "1..2", "1] BODY.PEEK[1", "../2"] {
            assert!(validated_section_path(unsafe_value).is_err());
        }
    }

    #[test]
    fn uses_text_section_for_a_single_part_root_attachment() {
        let response = b"* 1 FETCH (BODYSTRUCTURE (\"APPLICATION\" \"PDF\" (\"NAME\" \"root.pdf\") NIL NIL \"BASE64\" 100 NIL (\"ATTACHMENT\" (\"FILENAME\" \"root.pdf\")) NIL))\r\n";
        let (_, parsed) = Response::parse(response).expect("BODYSTRUCTURE response");
        let Response::Fetch(_, attributes) = parsed else {
            panic!("expected FETCH response");
        };
        let bodystructure = attributes
            .iter()
            .find_map(|attribute| match attribute {
                AttributeValue::BodyStructure(value) => Some(value),
                _ => None,
            })
            .expect("BODYSTRUCTURE");

        let attachments = remote_attachments_from_bodystructure(bodystructure);
        assert_eq!(attachments.len(), 1);
        assert_eq!(attachments[0].section, "TEXT");
    }

    #[test]
    fn standard_mailboxes_are_synchronized_before_custom_folders() {
        assert!(
            mailbox_sync_priority(MailboxRole::Inbox) < mailbox_sync_priority(MailboxRole::Sent)
        );
        assert!(
            mailbox_sync_priority(MailboxRole::Junk) < mailbox_sync_priority(MailboxRole::Custom)
        );
    }

    #[test]
    fn recognizes_standard_roles_below_an_inbox_namespace() {
        assert_eq!(mailbox_role("INBOX.Drafts", &[]), MailboxRole::Drafts);
        assert_eq!(mailbox_role("INBOX/Sent", &[]), MailboxRole::Sent);
        assert_eq!(mailbox_role(r"INBOX\Trash", &[]), MailboxRole::Trash);
        assert_eq!(mailbox_role("INBOX.spambucket", &[]), MailboxRole::Junk);
        assert_eq!(mailbox_role("INBOX.Templates", &[]), MailboxRole::Custom);
    }

    #[test]
    fn recognizes_gmail_views_of_other_folders() {
        assert_eq!(
            mailbox_role("[Gmail]/All Mail", &[NameAttribute::All]),
            MailboxRole::Aggregate
        );
        assert_eq!(
            mailbox_role("[Gmail]/Starred", &[NameAttribute::Flagged]),
            MailboxRole::Aggregate
        );
        assert_eq!(
            mailbox_role(
                "[Gmail]/Important",
                &[NameAttribute::Extension("\\Important".into())]
            ),
            MailboxRole::Aggregate
        );
        assert_eq!(mailbox_role("[Gmail]/Important", &[]), MailboxRole::Custom);
    }

    #[test]
    fn synchronization_order_keeps_every_selectable_mailbox() {
        let mailboxes = (0..20)
            .map(|index| RemoteMailbox {
                remote_name: format!("Folder {index:02}"),
                role: MailboxRole::Custom,
            })
            .chain([RemoteMailbox {
                remote_name: "INBOX".into(),
                role: MailboxRole::Inbox,
            }])
            .collect::<Vec<_>>();

        let ordered = ordered_mailboxes_for_sync(mailboxes);

        assert_eq!(ordered.len(), 21);
        assert_eq!(ordered[0].role, MailboxRole::Inbox);
        assert_eq!(ordered[20].remote_name, "Folder 19");
    }

    #[test]
    fn only_a_plain_refusal_counts_as_rejected_credentials() {
        use async_imap::error::Error;
        let rejected = |error| matches!(sign_in_error(error), ConnectorError::Authentication(_));
        assert!(rejected(Error::No(
            "code: None, info: Some(\"[AUTHENTICATIONFAILED] Invalid credentials\")".into()
        )));
        assert!(rejected(Error::No(
            "code: None, info: Some(\"Login failed\")".into()
        )));
        for passing in [
            "code: None, info: Some(\"[UNAVAILABLE] Temporary authentication failure\")",
            "code: None, info: Some(\"[LIMIT] Too many connections\")",
            "code: None, info: Some(\"[INUSE] Mailbox in use\")",
            "code: None, info: Some(\"Server busy, try again later\")",
        ] {
            assert!(
                matches!(
                    sign_in_error(Error::No(passing.into())),
                    ConnectorError::Connection(_)
                ),
                "{passing}"
            );
        }
        assert!(matches!(
            sign_in_error(Error::ConnectionLost),
            ConnectorError::Connection(_)
        ));
        assert!(matches!(
            sign_in_error(Error::Io(std::io::Error::from(
                std::io::ErrorKind::ConnectionReset
            ))),
            ConnectorError::Connection(_)
        ));
    }

    #[test]
    fn retries_a_sign_in_that_failed_in_passing() {
        let delays = [std::time::Duration::ZERO; 2];
        let run = |outcomes: Vec<Result<u8, ConnectorError>>| {
            let outcomes = std::cell::RefCell::new(outcomes.into_iter());
            let attempts = std::cell::Cell::new(0);
            let result = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .build()
                .expect("test runtime")
                .block_on(with_login_retries(&delays, || {
                    attempts.set(attempts.get() + 1);
                    let next = outcomes.borrow_mut().next().expect("an outcome");
                    async move { next }
                }));
            (result, attempts.get())
        };
        let connection = || Err(ConnectorError::Connection("reset".into()));
        let rejected = || Err(ConnectorError::Authentication("Login failed".into()));

        let (result, attempts) = run(vec![connection(), connection(), Ok(1)]);
        assert_eq!((result.ok(), attempts), (Some(1), 3));

        let (result, attempts) = run(vec![rejected(), Ok(2)]);
        assert_eq!((result.ok(), attempts), (Some(2), 2));

        // A wrong password is sent twice at most.
        let (result, attempts) = run(vec![rejected(), rejected(), Ok(3)]);
        assert!(matches!(result, Err(ConnectorError::Authentication(_))));
        assert_eq!(attempts, 2);

        let (result, attempts) = run(vec![connection(), connection(), connection()]);
        assert!(matches!(result, Err(ConnectorError::Connection(_))));
        assert_eq!(attempts, 3);

        let (result, attempts) = run(vec![Err(ConnectorError::Protocol("bad".into()))]);
        assert!(matches!(result, Err(ConnectorError::Protocol(_))));
        assert_eq!(attempts, 1);
    }

    #[test]
    fn permanent_delete_never_touches_other_mail() {
        tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("test runtime")
            .block_on(async {
                for (capabilities, can_delete, validity) in [
                    ("IMAP4rev1", false, 9),
                    ("IMAP4rev1 UIDPLUS", true, 9),
                    ("IMAP4rev1 IMAP4REV2", true, 9),
                    ("IMAP4rev1 UIDPLUS", true, 10),
                ] {
                    tokio::time::timeout(
                        std::time::Duration::from_secs(3),
                        check_delete_scope(capabilities, can_delete, validity),
                    )
                    .await
                    .expect("synthetic IMAP session timed out");
                }
            });
    }

    async fn check_delete_scope(capabilities: &str, can_delete: bool, validity: u32) {
        use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, duplex};

        let (client, server) = duplex(4096);
        let fixture = async {
            let mut server = BufReader::new(server);
            // UID 8 was already marked Deleted by a different client.
            let mut messages = [(3, false, true), (8, true, true)];
            loop {
                let mut line = String::new();
                if server.read_line(&mut line).await.expect("read command") == 0 {
                    break;
                }
                let (tag, command) = line.trim_end().split_once(' ').expect("tag and command");
                let response = if command.starts_with("LOGIN ") {
                    String::new()
                } else {
                    match command {
                        "CAPABILITY" => format!("* CAPABILITY {capabilities}\r\n"),
                        "SELECT \"INBOX\"" if can_delete => {
                            format!("* 2 EXISTS\r\n* OK [UIDVALIDITY {validity}] UIDs valid\r\n")
                        }
                        "UID STORE 3 +FLAGS.SILENT (\\Deleted)" if can_delete && validity == 9 => {
                            messages[0].1 = true;
                            String::new()
                        }
                        "UID EXPUNGE 3" if can_delete && validity == 9 => {
                            assert!(messages[0].1, "target must first be flagged");
                            messages[0].2 = false;
                            "* 1 EXPUNGE\r\n".into()
                        }
                        "NOOP" => String::new(),
                        _ => panic!("unexpected IMAP command: {command}"),
                    }
                };
                server
                    .write_all(format!("{response}{tag} OK completed\r\n").as_bytes())
                    .await
                    .expect("write response");
            }
            assert_eq!(messages[1], (8, true, true), "unrelated mail survived");
            let removed = can_delete && validity == 9;
            assert_eq!(messages[0], (3, removed, !removed));
        };
        let request = async {
            let mut session = Client::new(client)
                .login("synthetic", "synthetic")
                .await
                .expect("synthetic login");
            let report = delete_in_session(
                &mut session,
                &[RemoteMessageDeletion {
                    local_key: "queued-v26-message".into(),
                    remote_mailbox: "INBOX".into(),
                    uid_validity: 9,
                    uid: 3,
                }],
            )
            .await
            .expect("single deletion report");
            assert_eq!(report.scoped_expunge_unavailable, !can_delete);
            assert_eq!(report.failed, [] as [super::FailedMutation; 0]);
            if can_delete {
                assert_eq!(report.deleted, ["queued-v26-message"]);
            } else {
                assert_eq!(report.deleted, [] as [String; 0]);
            }
            session.noop().await.expect("session remains usable");
        };
        futures::join!(fixture, request);
    }

    #[test]
    fn a_moved_message_is_found_again_in_its_new_mailbox() {
        tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("test runtime")
            .block_on(async {
                for (matches, expected) in [
                    ("40", Some(40)),
                    // `40:*` returns the highest UID when nothing is newer.
                    ("12", None),
                    // Two new copies cannot be told apart.
                    ("40 41", None),
                ] {
                    tokio::time::timeout(
                        std::time::Duration::from_secs(3),
                        check_moved_message(matches, expected),
                    )
                    .await
                    .expect("synthetic IMAP session timed out");
                }
            });
    }

    async fn check_moved_message(matches: &str, expected: Option<u32>) {
        use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, duplex};

        let (client, server) = duplex(4096);
        let fixture = async {
            let mut server = BufReader::new(server);
            let mut moved = false;
            loop {
                let mut line = String::new();
                if server.read_line(&mut line).await.expect("read command") == 0 {
                    break;
                }
                let (tag, command) = line.trim_end().split_once(' ').expect("tag and command");
                let response = if command.starts_with("LOGIN ") || command.starts_with("UID STORE ")
                {
                    String::new()
                } else {
                    match command {
                        "CAPABILITY" => "* CAPABILITY IMAP4rev1 MOVE\r\n".into(),
                        "SELECT \"INBOX\"" => {
                            "* 1 EXISTS\r\n* OK [UIDVALIDITY 9] UIDs valid\r\n".into()
                        }
                        "UID FETCH 3 UID" => "* 1 FETCH (UID 3)\r\n".into(),
                        "STATUS \"Archiv\" (UIDNEXT UIDVALIDITY)" => {
                            assert!(!moved, "the next UID is read before the move");
                            "* STATUS \"Archiv\" (UIDNEXT 40 UIDVALIDITY 5)\r\n".into()
                        }
                        "UID MOVE 3 \"Archiv\"" => {
                            moved = true;
                            "* 1 EXPUNGE\r\n".into()
                        }
                        "SELECT \"Archiv\"" => {
                            "* 2 EXISTS\r\n* OK [UIDVALIDITY 5] UIDs valid\r\n".into()
                        }
                        "UID SEARCH UID 40:* HEADER Message-ID \"<moved@example.org>\"" => {
                            format!("* SEARCH {matches}\r\n")
                        }
                        _ => panic!("unexpected IMAP command: {command}"),
                    }
                };
                server
                    .write_all(format!("{response}{tag} OK completed\r\n").as_bytes())
                    .await
                    .expect("write response");
            }
            assert!(moved, "the message was moved");
        };
        let request = async {
            let mut session = Client::new(client)
                .login("synthetic", "synthetic")
                .await
                .expect("synthetic login");
            let report = super::apply_mutations_in_session(
                &mut session,
                &[super::RemoteMutation {
                    local_key: "moved".into(),
                    source_mailbox: "INBOX".into(),
                    target_mailbox: Some("Archiv".into()),
                    uid_validity: 9,
                    remote_uid: 3,
                    seen: true,
                    flagged: false,
                    marks: super::ReplyMarks::default(),
                    internet_message_id: Some("<moved@example.org>".into()),
                }],
            )
            .await
            .expect("mutation report");
            assert_eq!(report.failed, [] as [super::FailedMutation; 0]);
            assert_eq!(
                report.applied,
                [super::AppliedMutation {
                    local_key: "moved".into(),
                    moved: true,
                    moved_to: expected.map(|uid| super::MovedMessage::Imap {
                        remote_mailbox: "Archiv".into(),
                        uid_validity: 5,
                        uid,
                    }),
                }]
            );
            drop(session);
        };
        futures::join!(fixture, request);
    }

    #[test]
    fn moving_never_falls_back_to_global_expunge() {
        assert_eq!(safe_move_strategy(true, false), MoveStrategy::Move);
        assert_eq!(
            safe_move_strategy(false, true),
            MoveStrategy::CopyUidExpunge
        );
        assert_eq!(safe_move_strategy(false, false), MoveStrategy::Unavailable);
    }

    #[test]
    fn builds_multipart_html_mail_with_attachment_and_importance() {
        let message = build_message(
            &mail_account(),
            &OutgoingMessage {
                from_address: None,
                to: vec!["Anna <anna@example.org>".into()],
                cc: vec!["copy@example.org".into()],
                bcc: vec!["hidden@example.org".into()],
                subject: "Formatted message".into(),
                plain_text: "Hello world".into(),
                sanitized_html: "<p>Hello <strong>world</strong></p>".into(),
                attachments: vec![OutgoingAttachment {
                    file_name: "notes.txt".into(),
                    content_type: "text/plain".into(),
                    body: b"attachment body".to_vec(),
                    content_id: None,
                }],
                high_importance: true,
                in_reply_to: None,
                references: Vec::new(),
            },
        )
        .expect("build message");
        let formatted = String::from_utf8(message.formatted()).expect("UTF-8 MIME message");

        assert!(formatted.contains("Content-Type: multipart/mixed"));
        assert!(formatted.contains("Content-Type: multipart/alternative"));
        assert!(formatted.contains("Content-Type: text/plain; charset=utf-8"));
        assert!(formatted.contains("Content-Type: text/html; charset=utf-8"));
        assert!(formatted.contains("filename=\"notes.txt\""));
        assert!(formatted.contains("Importance: high"));
        assert!(formatted.contains("X-Priority: 1"));
        assert!(!formatted.contains("Bcc:"));
    }

    #[test]
    fn images_inside_the_text_travel_with_the_html_and_files_stay_attachments() {
        let message = build_message(
            &mail_account(),
            &OutgoingMessage {
                from_address: None,
                to: vec!["anna@example.org".into()],
                cc: Vec::new(),
                bcc: Vec::new(),
                subject: "Screenshot".into(),
                plain_text: "Siehe Bild".into(),
                sanitized_html: r#"<p>Siehe Bild</p><p><img src="cid:image-1.ab12@maicenta"></p>"#
                    .into(),
                attachments: vec![
                    OutgoingAttachment {
                        file_name: "image-1.png".into(),
                        content_type: "image/png".into(),
                        body: b"\x89PNG fake".to_vec(),
                        content_id: Some("image-1.ab12@maicenta".into()),
                    },
                    OutgoingAttachment {
                        file_name: "notes.txt".into(),
                        content_type: "text/plain".into(),
                        body: b"attachment body".to_vec(),
                        content_id: None,
                    },
                ],
                high_importance: false,
                in_reply_to: None,
                references: Vec::new(),
            },
        )
        .expect("build message");
        let formatted = String::from_utf8(message.formatted()).expect("UTF-8 MIME message");
        let position = |needle: &str| {
            formatted
                .find(needle)
                .unwrap_or_else(|| panic!("{needle} missing in\n{formatted}"))
        };

        // mixed { alternative { plain, related { html, image } }, notes.txt }
        assert!(position("multipart/mixed") < position("multipart/alternative"));
        assert!(position("multipart/alternative") < position("multipart/related"));
        assert!(position("multipart/related") < position("text/html"));
        assert!(position("text/html") < position("Content-ID: <image-1.ab12@maicenta>"));
        assert!(position("Content-ID: <image-1.ab12@maicenta>") < position("notes.txt"));
        assert!(formatted.contains("Content-Disposition: inline"));
        assert!(formatted.contains("Content-Disposition: attachment; filename=\"notes.txt\""));
    }

    #[test]
    fn replies_carry_threading_headers_and_the_filed_copy_keeps_bcc() {
        let outgoing = OutgoingMessage {
            from_address: None,
            to: vec!["anna@example.org".into()],
            cc: Vec::new(),
            bcc: vec!["hidden@example.org".into()],
            subject: "Re: Plan".into(),
            plain_text: "Ja".into(),
            sanitized_html: "<p>Ja</p>".into(),
            attachments: Vec::new(),
            high_importance: false,
            in_reply_to: Some("<b@example.org>".into()),
            references: vec![
                "<a@example.org>".into(),
                "not an id".into(),
                "<b@example.org>".into(),
            ],
        };
        let message_id = new_message_id("support@example.org");
        assert!(is_message_id(&message_id));
        assert!(message_id.ends_with("@example.org>"));
        assert_ne!(message_id, new_message_id("support@example.org"));

        let delivered = String::from_utf8(
            build_content_message(&mail_account(), &outgoing, Some(&message_id), true, false)
                .expect("delivered message")
                .formatted(),
        )
        .expect("UTF-8");
        assert!(delivered.contains(&format!("Message-ID: {message_id}")));
        assert!(delivered.contains("In-Reply-To: <b@example.org>"));
        assert!(delivered.contains("References: <a@example.org> <b@example.org>"));
        assert!(!delivered.contains("Bcc:"));

        let filed = String::from_utf8(
            build_content_message(&mail_account(), &outgoing, Some(&message_id), true, true)
                .expect("filed copy")
                .formatted(),
        )
        .expect("UTF-8");
        assert!(filed.contains(&format!("Message-ID: {message_id}")));
        assert!(filed.contains("Bcc: hidden@example.org"));
    }

    #[test]
    fn builds_retry_stable_draft_mime_without_requiring_a_recipient() {
        let local_key = "local.work.draft";
        let message_id = draft_message_id(local_key);
        assert_eq!(message_id, draft_message_id(local_key));
        let message = build_draft_message(
            &mail_account(),
            &OutgoingMessage {
                from_address: None,
                to: Vec::new(),
                cc: Vec::new(),
                bcc: Vec::new(),
                subject: "Unvollständiger Entwurf".into(),
                plain_text: "Noch ohne Empfänger".into(),
                sanitized_html: "<p>Noch ohne Empfänger</p>".into(),
                attachments: Vec::new(),
                high_importance: false,
                in_reply_to: None,
                references: Vec::new(),
            },
            &message_id,
        )
        .expect("draft MIME");
        let formatted = String::from_utf8(message.formatted()).expect("UTF-8 draft MIME");

        assert!(formatted.contains(&format!("Message-ID: {message_id}")));
        assert!(formatted.contains("Subject:"));
        assert!(!formatted.contains("\r\nTo:"));
        assert!(!formatted.contains("\r\nCc:"));
        assert!(!formatted.contains("\r\nBcc:"));
    }

    #[test]
    fn sends_from_a_configured_alias_with_matching_envelope() {
        let message = build_message(
            &mail_account(),
            &OutgoingMessage {
                from_address: Some("Kontakt@Example.org".into()),
                to: vec!["anna@example.org".into()],
                cc: Vec::new(),
                bcc: Vec::new(),
                subject: "Alias".into(),
                plain_text: "Hallo".into(),
                sanitized_html: "<p>Hallo</p>".into(),
                attachments: Vec::new(),
                high_importance: false,
                in_reply_to: None,
                references: Vec::new(),
            },
        )
        .expect("alias message");
        let formatted = String::from_utf8(message.formatted()).expect("UTF-8 MIME message");

        assert!(formatted.contains("From: \"MAICENTA Support\" <kontakt@example.org>"));
        assert_eq!(
            message
                .envelope()
                .from()
                .map(ToString::to_string)
                .as_deref(),
            Some("kontakt@example.org"),
            "the SMTP envelope sender follows the alias"
        );
    }

    #[test]
    fn rejects_a_sender_address_that_is_not_part_of_the_account() {
        let error = build_message(
            &mail_account(),
            &OutgoingMessage {
                from_address: Some("ceo@bank.example".into()),
                to: vec!["anna@example.org".into()],
                cc: Vec::new(),
                bcc: Vec::new(),
                subject: "Spoof".into(),
                plain_text: "x".into(),
                sanitized_html: "<p>x</p>".into(),
                attachments: Vec::new(),
                high_importance: false,
                in_reply_to: None,
                references: Vec::new(),
            },
        )
        .expect_err("foreign sender");

        assert!(matches!(
            error,
            super::ConnectorError::InvalidConfiguration(_)
        ));
    }

    #[test]
    fn retains_bcc_in_an_imap_draft() {
        let message = build_draft_message(
            &mail_account(),
            &OutgoingMessage {
                from_address: None,
                to: Vec::new(),
                cc: Vec::new(),
                bcc: vec!["hidden@example.org".into()],
                subject: "Privater Entwurf".into(),
                plain_text: "Entwurfstext".into(),
                sanitized_html: "<p>Entwurfstext</p>".into(),
                attachments: Vec::new(),
                high_importance: false,
                in_reply_to: None,
                references: Vec::new(),
            },
            &draft_message_id("local.private.draft"),
        )
        .expect("draft MIME");
        let formatted = String::from_utf8(message.formatted()).expect("UTF-8 draft MIME");

        assert!(formatted.contains("Bcc: hidden@example.org"));
    }

    #[test]
    fn builds_the_standard_xoauth2_imap_initial_response() {
        let mut authenticator = XOAuth2Authenticator {
            username: "alex@example.org",
            access_token: "short-lived-token",
        };
        let response = async_imap::Authenticator::process(&mut authenticator, b"");

        assert_eq!(
            response,
            b"user=alex@example.org\x01auth=Bearer short-lived-token\x01\x01"
        );
    }

    #[test]
    fn writes_a_server_search_that_finds_at_least_the_local_matches() {
        let criteria = RemoteSearchCriteria {
            words: vec!["telekom".into(), "Mittelstr".into()],
            to: vec!["anna@example.org".into()],
            subject: vec!["Say \"hi\"\r\n".into()],
            ..RemoteSearchCriteria::default()
        };
        assert_eq!(
            imap_search_query(&criteria, false).as_deref(),
            Some(
                r#"TEXT "telekom" TEXT "Mittelstr" OR TO "anna@example.org" CC "anna@example.org" SUBJECT "Say \"hi\"""#
            )
        );
        assert!(criteria.searches_text());

        let umlauts = RemoteSearchCriteria {
            words: vec!["Müller".into(), "Rechnung".into()],
            since_ms: Some(20_148 * 86_400_000 - 3_600_000),
            before_ms: Some(20_149 * 86_400_000 - 3_600_000),
            ..RemoteSearchCriteria::default()
        };
        assert_eq!(
            imap_search_query(&umlauts, false).as_deref(),
            Some(
                r#"CHARSET UTF-8 TEXT "Müller" TEXT "Rechnung" SINCE 28-Feb-2025 BEFORE 3-Mar-2025"#
            )
        );
        assert_eq!(
            imap_search_query(&umlauts, true).as_deref(),
            Some(r#"TEXT "Rechnung" SINCE 28-Feb-2025 BEFORE 3-Mar-2025"#),
            "without UTF-8 the server finds more, never less"
        );
        assert_eq!(
            imap_search_query(&RemoteSearchCriteria::default(), false),
            None
        );
        assert!(
            !RemoteSearchCriteria {
                from: vec!["anna".into()],
                ..RemoteSearchCriteria::default()
            }
            .searches_text()
        );
    }

    #[test]
    fn writes_imap_dates() {
        assert_eq!(imap_search_date(0), "1-Jan-1970");
        assert_eq!(imap_search_date(20_148), "1-Mar-2025");
        assert_eq!(imap_search_date(19_782), "29-Feb-2024");
        assert_eq!(imap_search_date(-1), "31-Dec-1969");
    }
}
