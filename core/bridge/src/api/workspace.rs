use std::{
    collections::{HashMap, HashSet},
    fs::{self, OpenOptions},
    io::{Read, Write},
    path::{Component, Path, PathBuf},
    sync::{
        Arc, Mutex, OnceLock,
        atomic::{AtomicBool, Ordering},
    },
    time::{Duration, SystemTime, UNIX_EPOCH},
};

use futures::future::join_all;
use maicenta_application::{
    DavStore, LocalDraftMetadata, LocalDraftStore, MailAccountStore, MailStore, MailSyncStore,
    MessageThreadStore, OfflineAttachment, PaneWidths, PendingDraftAction, PendingMailMutation,
    PendingMessageDeletion, RemoteMailboxSyncState, RemoteMessageIdentity, RemoteMessageMetadata,
    RemoteUids, ReplyKind, SearchOrder, SearchQuery, SecretStore, WorkspaceStore,
    language::localized,
};
use maicenta_dav_connector::{
    DavClient, DiscoveredCollection,
    graph::{self as graph_sync, GraphError, GraphSyncError},
    sync as dav_sync,
};
use maicenta_domain::{
    AccountId, AttachmentId, CalendarEvent, CollectionId, CollectionKind, Contact, ContactEmail,
    ContactLabel, ContactPhone, DavAccount, DavCollection, MailAccount, MailAddress, MailProvider,
    Mailbox, MailboxId, MailboxRole, MailboxScope, MessageAttachment, MessageBody, MessageFlag,
    MessageId, MessageRecipients, MessageSummary, MessageThreading, OfflineMailPeriod,
    OfflineMailPolicy, PostalAddress, Recurrence, RecurrenceFrequency, RemoteDeletion,
    SyncMetadata, TaskItem, TaskPriority, TaskStatus, TransportSecurity, WorkspaceItemId,
    WorkspaceSpace, normalized_categories, parse_threading_headers,
};
use maicenta_graph_connector::{
    GraphDraftIdentity, GraphDraftOperation, GraphMailboxCheckpoint, GraphMessage, GraphMutation,
    KnownGraphMessage,
};
use maicenta_mail_connector::{
    AppliedMutation, ConnectorError, KnownRemoteMessage, MailCredential, MissingDetails,
    MovedMessage, OutgoingAttachment, OutgoingMessage, RemoteAttachmentRequest, RemoteBodyRequest,
    RemoteDraftIdentity, RemoteDraftOperation, RemoteMailboxCheckpoint, RemoteMailboxPurge,
    RemoteMessage, RemoteMessageDeletion, RemoteMutation, RemoteSearchCriteria, RemoteSearchFolder,
    RemoteThreadingHeader, append_sent_copy, apply_draft_operations, apply_mailbox_mutations,
    decode_mailbox_name, delete_legacy_password, delete_messages as delete_imap_messages,
    download_attachment_part, download_attachment_parts, download_message_bodies,
    download_message_content, load_legacy_password, new_message_id, purge_mailboxes,
    search_remote_messages, send_message as send_smtp_message, server_files_sent_copies,
    stable_remote_key, synchronize_mailboxes, test_account, wait_for_mailbox_change,
};
use maicenta_rendering::{
    MessageRenderer, RenderPolicy, RenderedMessage, decode_attachment_part,
    repair_undecoded_file_name, safe_attachment_file_name, sanitize_composed_html_showing_images,
    sanitize_composed_html_with_images,
};
use maicenta_storage::SqliteMailStore;
use maicenta_vault::{ProfileVault, stage_archive};
use zeroize::Zeroizing;

const DEMO_ACCOUNT_ID: &str = "personal";
const DEMO_INBOX_ID: &str = "personal.inbox";
const MAX_OUTGOING_ATTACHMENTS: usize = 10;
const MAX_OUTGOING_ATTACHMENT_BYTES: u64 = 18 * 1024 * 1024;
/// Images a composed message may show inside its text. They share the byte
/// limit of the attachments but not their count.
const MAX_INLINE_IMAGES: usize = 20;
const MAX_INLINE_IMAGE_BYTES: usize = 10 * 1024 * 1024;
/// The editable document of a draft, which holds its images inside.
const MAX_DRAFT_DOCUMENT_BYTES: usize = 32 * 1024 * 1024;
const MAX_ON_DEMAND_ATTACHMENT_BYTES: usize = 100 * 1024 * 1024;
const INITIAL_MESSAGES_PER_MAILBOX: usize = 100;
/// Older unread or flagged messages the workspace loads per mailbox beyond
/// [`INITIAL_MESSAGES_PER_MAILBOX`], so the unread and follow-up views list
/// what their counts promise.
const MARKED_MESSAGES_PER_MAILBOX: usize = 1000;
const MAX_MESSAGE_PAGE_SIZE: usize = 200;
// QRESYNC-aware servers report deletions incrementally. Other servers need a
// bounded UID SEARCH ALL pass; doing that every 15 minutes keeps removals
// reasonably fresh without rescanning large folders on every five-minute poll.
const FULL_MAILBOX_RECONCILE_INTERVAL_MS: i64 = 15 * 60 * 1_000;
const ACCOUNT_PASSWORD_KEY: &str = "password";
const OAUTH_PROVIDER_KEY: &str = "oauth.provider";
const OAUTH_CLIENT_ID_KEY: &str = "oauth.client_id";
const OAUTH_CLIENT_SECRET_KEY: &str = "oauth.client_secret";
const OAUTH_ACCESS_TOKEN_KEY: &str = "oauth.access_token";
const OAUTH_REFRESH_TOKEN_KEY: &str = "oauth.refresh_token";
const OAUTH_EXPIRES_AT_KEY: &str = "oauth.expires_at_ms";
const OAUTH_TOKEN_ENDPOINT_KEY: &str = "oauth.token_endpoint";
const OAUTH_SCOPES_KEY: &str = "oauth.scopes";
const GOOGLE_TOKEN_ENDPOINT: &str = "https://oauth2.googleapis.com/token";
const MICROSOFT_TOKEN_ENDPOINT: &str = "https://login.microsoftonline.com/common/oauth2/v2.0/token";
const OAUTH_REFRESH_SKEW_MS: i64 = 120_000;
/// Prefix of collapsed-state entries that describe folder-pane groups rather
/// than mailboxes (`group.favorites`, `group.<account id>`).
const COLLAPSED_GROUP_PREFIX: &str = "group.";
const PROVIDER_IMAP: &str = "imap";
const PROVIDER_MICROSOFT_GRAPH: &str = "microsoft_graph";
const OAUTH_PROVIDER_MICROSOFT_GRAPH: &str = "microsoft_graph";
/// Graph attachment bytes arrive already decoded; the renderer treats this
/// transfer encoding as identity.
const GRAPH_ATTACHMENT_TRANSFER_ENCODING: &str = "binary";

static PROFILE_VAULTS: OnceLock<Mutex<HashMap<PathBuf, Arc<ProfileVault>>>> = OnceLock::new();

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    // First, so that installer hooks exit before any profile is opened.
    super::updates::run_startup_hooks();
    flutter_rust_bridge::setup_default_user_utils();
}

fn profile_vault(database_path: &Path) -> Result<Arc<ProfileVault>, String> {
    let cache = PROFILE_VAULTS.get_or_init(|| Mutex::new(HashMap::new()));
    if let Some(vault) = cache
        .lock()
        .map_err(|_| "profile vault cache was poisoned".to_owned())?
        .get(database_path)
        .cloned()
    {
        return Ok(vault);
    }

    #[cfg(not(test))]
    let vault = ProfileVault::open(database_path).map_err(|error| error.to_string())?;
    #[cfg(test)]
    let vault = ProfileVault::for_test(
        format!(
            "{:032x}",
            stable_remote_key(&database_path.to_string_lossy())
                .bytes()
                .fold(0_u128, |value, byte| (value << 4) ^ u128::from(byte))
        ),
        [0x5a; 32],
    );
    let vault = Arc::new(vault);
    cache
        .lock()
        .map_err(|_| "profile vault cache was poisoned".to_owned())?
        .insert(database_path.to_owned(), Arc::clone(&vault));
    Ok(vault)
}

fn replace_cached_vault(database_path: &Path, vault: ProfileVault) -> Result<(), String> {
    PROFILE_VAULTS
        .get_or_init(|| Mutex::new(HashMap::new()))
        .lock()
        .map_err(|_| "profile vault cache was poisoned".to_owned())?
        .insert(database_path.to_owned(), Arc::new(vault));
    Ok(())
}

pub(crate) fn open_profile_store(
    database_path: impl AsRef<Path>,
) -> Result<SqliteMailStore, String> {
    let database_path = database_path.as_ref();
    let vault = profile_vault(database_path)?;
    SqliteMailStore::open_encrypted(database_path, vault.key().as_bytes())
        .map_err(|error| error.to_string())
}

enum StoredMailCredential {
    Password(Zeroizing<String>),
    OAuth2(Zeroizing<String>),
}

impl StoredMailCredential {
    fn connector_credential(&self) -> MailCredential<'_> {
        match self {
            Self::Password(password) => MailCredential::Password(password.as_str()),
            Self::OAuth2(access_token) => MailCredential::OAuth2AccessToken(access_token.as_str()),
        }
    }

    /// Returns the OAuth access token an API-based connector requires.
    fn oauth_access_token(&self) -> Result<&str, String> {
        match self {
            Self::OAuth2(access_token) => Ok(access_token.as_str()),
            Self::Password(_) => Err(
                "this account is configured for Microsoft Graph but has no OAuth token; sign in again"
                    .into(),
            ),
        }
    }
}

/// Provider-neutral view of one synchronized remote message before it is
/// rendered and cached locally.
struct CachedRemoteInput {
    remote_mailbox: String,
    mailbox_role: MailboxRole,
    identity: RemoteMessageIdentity,
    flags: Vec<MessageFlag>,
    renderable_message: Vec<u8>,
    attachments: Vec<RemoteAttachmentDescriptor>,
    catalog_complete: bool,
    body_requested: bool,
    body_complete: bool,
    size_bytes: Option<u64>,
}

/// One server-side attachment that can be fetched later by its section or ID.
#[derive(Clone)]
struct RemoteAttachmentDescriptor {
    section: String,
    file_name: String,
    content_type: String,
    decoded_size_hint: u64,
    transfer_encoding: String,
}

impl From<RemoteMessage> for CachedRemoteInput {
    fn from(remote: RemoteMessage) -> Self {
        Self {
            remote_mailbox: remote.remote_mailbox,
            mailbox_role: remote.mailbox_role,
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: remote.uid_validity,
                uid: remote.uid,
            },
            flags: remote.flags,
            renderable_message: remote.renderable_message,
            attachments: remote
                .attachments
                .into_iter()
                .map(|part| RemoteAttachmentDescriptor {
                    section: part.section,
                    file_name: part.file_name,
                    content_type: part.content_type,
                    decoded_size_hint: part.decoded_size_hint,
                    transfer_encoding: part.transfer_encoding,
                })
                .collect(),
            catalog_complete: remote.catalog_complete,
            body_requested: remote.body_requested,
            body_complete: remote.body_complete,
            size_bytes: remote.size_bytes,
        }
    }
}

impl From<GraphMessage> for CachedRemoteInput {
    fn from(remote: GraphMessage) -> Self {
        Self {
            remote_mailbox: remote.folder_id,
            mailbox_role: remote.mailbox_role,
            identity: RemoteMessageIdentity::ProviderId(remote.id),
            flags: remote.flags,
            renderable_message: remote.renderable_message,
            attachments: remote
                .attachments
                .into_iter()
                .map(|part| RemoteAttachmentDescriptor {
                    section: part.attachment_id,
                    file_name: part.file_name,
                    content_type: part.content_type,
                    decoded_size_hint: part.size_bytes,
                    transfer_encoding: GRAPH_ATTACHMENT_TRANSFER_ENCODING.into(),
                })
                .collect(),
            catalog_complete: remote.catalog_complete,
            body_requested: remote.body_requested,
            body_complete: remote.body_complete,
            // Graph reports sizes separately; see `fill_graph_message_sizes`.
            size_bytes: None,
        }
    }
}

fn required_secret(
    store: &SqliteMailStore,
    account_id: &AccountId,
    key: &str,
    description: &str,
) -> Result<String, String> {
    store
        .get(account_id, key)
        .map_err(|error| error.to_string())?
        .ok_or_else(|| format!("no {description} is stored in the encrypted profile"))
}

async fn load_account_credential(
    database_path: &Path,
    account_id: &AccountId,
) -> Result<StoredMailCredential, String> {
    load_account_credential_refreshing(database_path, account_id, false).await
}

/// Marks an error after which the user has to sign in to the account again:
/// the server rejected the credentials, or the provider revoked the OAuth
/// grant. The app recognizes the prefix and offers to sign in again; the
/// account id and the original detail follow it, separated by `:`.
pub const REAUTHENTICATION_REQUIRED: &str = "maicenta:reauthentication-required";

fn reauthentication_required(account_id: &AccountId, detail: &str) -> String {
    format!("{REAUTHENTICATION_REQUIRED}:{account_id}:{detail}")
}

fn is_rejected_sign_in(error: &str) -> bool {
    error.contains("mail server authentication failed")
        || error.contains("OAuth token refresh failed")
}

/// Runs `operation` with the account's credential. When the server rejects
/// an OAuth access token before it expires, for example because the grant
/// was revoked and given again, it fetches a fresh token and tries once
/// more. A sign-in that still fails is reported as
/// [`REAUTHENTICATION_REQUIRED`].
async fn with_account_credential<T, F, Fut>(
    database_path: &Path,
    account_id: &AccountId,
    operation: F,
) -> Result<T, String>
where
    F: Fn(StoredMailCredential) -> Fut,
    Fut: std::future::Future<Output = Result<T, String>>,
{
    let rejected = |error: String| {
        if is_rejected_sign_in(&error) {
            reauthentication_required(account_id, &error)
        } else {
            error
        }
    };
    let credential = load_account_credential(database_path, account_id)
        .await
        .map_err(rejected)?;
    let oauth = matches!(credential, StoredMailCredential::OAuth2(_));
    match operation(credential).await {
        Err(error) if oauth && is_rejected_sign_in(&error) => {
            let fresh = load_account_credential_refreshing(database_path, account_id, true)
                .await
                .map_err(rejected)?;
            operation(fresh).await.map_err(rejected)
        }
        result => result.map_err(rejected),
    }
}

async fn load_account_credential_refreshing(
    database_path: &Path,
    account_id: &AccountId,
    force_refresh: bool,
) -> Result<StoredMailCredential, String> {
    let store = open_profile_store(database_path)?;
    let access_token = store
        .get(account_id, OAUTH_ACCESS_TOKEN_KEY)
        .map_err(|error| error.to_string())?;
    let Some(access_token) = access_token else {
        return required_secret(&store, account_id, ACCOUNT_PASSWORD_KEY, "password")
            .map(Zeroizing::new)
            .map(StoredMailCredential::Password);
    };
    let expires_at_ms = required_secret(
        &store,
        account_id,
        OAUTH_EXPIRES_AT_KEY,
        "OAuth token expiry",
    )?
    .parse::<i64>()
    .map_err(|_| "the stored OAuth token expiry is invalid".to_owned())?;
    if !force_refresh
        && expires_at_ms > current_timestamp_ms()?.saturating_add(OAUTH_REFRESH_SKEW_MS)
    {
        return Ok(StoredMailCredential::OAuth2(Zeroizing::new(access_token)));
    }
    let client_id = required_secret(&store, account_id, OAUTH_CLIENT_ID_KEY, "OAuth client ID")?;
    let client_secret = store
        .get(account_id, OAUTH_CLIENT_SECRET_KEY)
        .map_err(|error| error.to_string())?;
    let refresh_token = required_secret(
        &store,
        account_id,
        OAUTH_REFRESH_TOKEN_KEY,
        "OAuth refresh token",
    )?;
    let token_endpoint = required_secret(
        &store,
        account_id,
        OAUTH_TOKEN_ENDPOINT_KEY,
        "OAuth token endpoint",
    )?;
    let scopes = required_secret(&store, account_id, OAUTH_SCOPES_KEY, "OAuth scopes")?;
    drop(store);

    validate_oauth_token_endpoint(&token_endpoint)?;
    let form = oauth_refresh_form(
        &client_id,
        client_secret.as_deref(),
        &refresh_token,
        &scopes,
    );
    // Without a limit, a network that swallows the answer would hold up the
    // synchronization for good.
    let client = reqwest::Client::builder()
        .connect_timeout(std::time::Duration::from_secs(10))
        .timeout(std::time::Duration::from_secs(30))
        .build()
        .map_err(|error| error.to_string())?;
    // A dropped connection or a busy authorization server says nothing about
    // the grant: it is retried, and if it persists it is reported as a
    // passing problem instead of asking the user to sign in again.
    let mut delays = OAUTH_REFRESH_RETRY_DELAYS.iter();
    let response = loop {
        match client.post(&token_endpoint).form(&form).send().await {
            Ok(response) if !refresh_status_is_temporary(response.status()) => break response,
            outcome => match (delays.next(), outcome) {
                (Some(delay), _) => tokio::time::sleep(*delay).await,
                (None, Ok(response)) => break response,
                (None, Err(error)) => {
                    return Err(format!(
                        "the OAuth authorization server could not be reached: {error}"
                    ));
                }
            },
        }
    };
    let status = response.status();
    if refresh_status_is_temporary(status) {
        return Err(format!(
            "the OAuth authorization server is not available right now (HTTP {status})"
        ));
    }
    let payload: serde_json::Value = response
        .json()
        .await
        .map_err(|error| format!("OAuth token response was invalid: {error}"))?;
    if !status.is_success() {
        let detail = payload
            .get("error_description")
            .or_else(|| payload.get("error"))
            .and_then(serde_json::Value::as_str)
            .unwrap_or("the authorization server rejected the refresh token");
        return Err(format!("OAuth token refresh failed: {detail}"));
    }
    let refreshed_access_token = payload
        .get("access_token")
        .and_then(serde_json::Value::as_str)
        .filter(|value| !value.is_empty())
        .ok_or_else(|| "OAuth token response did not contain an access token".to_owned())?;
    let expires_in_seconds = payload
        .get("expires_in")
        .and_then(serde_json::Value::as_i64)
        .filter(|value| *value > 0)
        .ok_or_else(|| "OAuth token response did not contain a valid lifetime".to_owned())?;
    let new_expiry =
        current_timestamp_ms()?.saturating_add(expires_in_seconds.saturating_mul(1_000));
    let rotated_refresh_token = payload
        .get("refresh_token")
        .and_then(serde_json::Value::as_str)
        .filter(|value| !value.is_empty());
    let mut store = open_profile_store(database_path)?;
    store
        .set(account_id, OAUTH_ACCESS_TOKEN_KEY, refreshed_access_token)
        .map_err(|error| error.to_string())?;
    store
        .set(account_id, OAUTH_EXPIRES_AT_KEY, &new_expiry.to_string())
        .map_err(|error| error.to_string())?;
    if let Some(rotated_refresh_token) = rotated_refresh_token {
        store
            .set(account_id, OAUTH_REFRESH_TOKEN_KEY, rotated_refresh_token)
            .map_err(|error| error.to_string())?;
    }
    Ok(StoredMailCredential::OAuth2(Zeroizing::new(
        refreshed_access_token.to_owned(),
    )))
}

/// Pauses before the second and third attempt to refresh an OAuth token.
const OAUTH_REFRESH_RETRY_DELAYS: [std::time::Duration; 2] = [
    std::time::Duration::from_secs(1),
    std::time::Duration::from_secs(3),
];

/// Whether the authorization server answered that it cannot help right now,
/// which says nothing about whether the grant is still valid.
fn refresh_status_is_temporary(status: reqwest::StatusCode) -> bool {
    status.is_server_error()
        || status == reqwest::StatusCode::TOO_MANY_REQUESTS
        || status == reqwest::StatusCode::REQUEST_TIMEOUT
}

/// Form fields of a refresh-token request; the client secret is sent only
/// when the account was signed in with one.
fn oauth_refresh_form<'a>(
    client_id: &'a str,
    client_secret: Option<&'a str>,
    refresh_token: &'a str,
    scopes: &'a str,
) -> Vec<(&'static str, &'a str)> {
    let mut form = vec![("client_id", client_id)];
    if let Some(client_secret) = client_secret.filter(|value| !value.is_empty()) {
        form.push(("client_secret", client_secret));
    }
    form.extend([
        ("refresh_token", refresh_token),
        ("grant_type", "refresh_token"),
        ("scope", scopes),
    ]);
    form
}

fn validate_oauth_token_endpoint(value: &str) -> Result<(), String> {
    if matches!(value, GOOGLE_TOKEN_ENDPOINT | MICROSOFT_TOKEN_ENDPOINT) {
        Ok(())
    } else {
        Err("the stored OAuth token endpoint is not trusted".into())
    }
}

fn migrate_legacy_credentials(store: &mut SqliteMailStore) -> Result<(), String> {
    let accounts = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?;
    for account in accounts {
        if store
            .get(&account.id, ACCOUNT_PASSWORD_KEY)
            .map_err(|error| error.to_string())?
            .is_some()
        {
            continue;
        }
        let Ok(password) = load_legacy_password(&account) else {
            continue;
        };
        store
            .set(&account.id, ACCOUNT_PASSWORD_KEY, &password)
            .map_err(|error| error.to_string())?;
        let _ = delete_legacy_password(&account);
    }
    Ok(())
}

/// Mailbox data transferred to the Flutter interface.
pub struct MailboxDto {
    pub id: String,
    pub account_id: String,
    pub display_name: String,
    pub role: String,
    pub unread_count: u32,
    pub total_count: u32,
}

/// Message data transferred to the Flutter interface.
pub struct MessageDto {
    pub id: String,
    pub account_id: String,
    pub mailbox_id: String,
    pub sender: String,
    pub email: String,
    pub subject: String,
    pub preview: String,
    pub body: String,
    pub plain_text: String,
    pub received_at_ms: i64,
    pub unread: bool,
    pub flagged: bool,
    /// The user replied to this message.
    pub answered: bool,
    /// The user forwarded this message.
    pub forwarded: bool,
    pub draft: bool,
    pub editable_draft: bool,
    pub draft_synchronized: bool,
    pub draft_to: String,
    pub draft_cc: String,
    pub draft_bcc: String,
    pub to_recipients: String,
    pub cc_recipients: String,
    pub bcc_recipients: String,
    pub editor_delta_json: String,
    pub has_attachment: bool,
    pub attachments: Vec<MessageAttachmentDto>,
    /// Size of the complete message on the server in bytes, when known.
    pub size_bytes: Option<u32>,
    /// The text of the message is stored as the server has it. When it
    /// shows nothing, the message has no text and fetching it again does
    /// not help. False for mail listed with its header only.
    pub content_complete: bool,
}

/// Downloadable attachment metadata transferred to Flutter.
pub struct MessageAttachmentDto {
    pub id: String,
    pub file_name: String,
    pub content_type: String,
    pub size_bytes: u32,
    pub available_locally: bool,
}

/// Complete initial state required by the mail workspace.
/// A space such as "Work" or "Private"; see [`WorkspaceSpace`].
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SpaceDto {
    pub id: String,
    pub name: String,
    /// Index into the app's space color palette.
    pub color: u8,
    /// Mail account ids, CalDAV/CardDAV account ids, or `personal` for the
    /// local area.
    pub account_ids: Vec<String>,
}

impl From<WorkspaceSpace> for SpaceDto {
    fn from(space: WorkspaceSpace) -> Self {
        Self {
            id: space.id,
            name: space.name,
            color: space.color,
            account_ids: space.account_ids,
        }
    }
}

impl From<SpaceDto> for WorkspaceSpace {
    fn from(space: SpaceDto) -> Self {
        Self {
            id: space.id,
            name: space.name.trim().to_owned(),
            color: space.color,
            account_ids: space.account_ids,
        }
    }
}

pub struct WorkspaceSnapshot {
    pub mailboxes: Vec<MailboxDto>,
    pub favorite_mailbox_ids: Vec<String>,
    /// Mailboxes whose folder subtree is collapsed in the folder pane.
    pub collapsed_mailbox_ids: Vec<String>,
    /// User-defined folder order: listed mailboxes precede unlisted siblings.
    pub mailbox_order_ids: Vec<String>,
    /// User-defined account order, including the local area: listed accounts
    /// precede unlisted ones. May name accounts that no longer exist.
    pub account_order_ids: Vec<String>,
    pub dark_mode_enabled: bool,
    /// Widths the user dragged the folder pane and message list to; `None`
    /// keeps the default layout.
    pub folder_pane_width: Option<u32>,
    pub message_list_width: Option<u32>,
    /// User-defined views that show only the accounts assigned to them.
    pub spaces: Vec<SpaceDto>,
    /// The space the workspace shows; `None` shows every account.
    pub active_space_id: Option<String>,
    /// The newest messages of each mailbox, see `INITIAL_MESSAGES_PER_MAILBOX`.
    pub messages: Vec<MessageDto>,
    /// Older unread or flagged messages of each mailbox, newest first. They
    /// are not part of the date-ordered pages that `messages` begins.
    pub marked_messages: Vec<MessageDto>,
    pub calendar_events: Vec<CalendarEventDto>,
    pub tasks: Vec<TaskDto>,
    pub contacts: Vec<ContactDto>,
    pub mail_accounts: Vec<MailAccountDto>,
    /// Configured CalDAV/CardDAV accounts.
    pub dav_accounts: Vec<DavAccountDto>,
    /// Calendars, task lists, and address books of every DAV account.
    pub collections: Vec<CollectionDto>,
    pub sync_warnings: Vec<String>,
    /// Compact IMAP catalogue entries still scheduled for automatic
    /// continuation after the current synchronization pass.
    pub catalog_messages_remaining: u32,
    /// Mailboxes the pass did not reach, for example after the quick first
    /// pass of a new account that only fetches the folder list and the
    /// inbox. The app continues right away while this is non-zero.
    pub mailboxes_remaining: u32,
    pub delta_mailboxes_synchronized: u32,
    pub full_mailboxes_reconciled: u32,
    pub qresync_mailboxes_synchronized: u32,
    pub pending_mail_operations: u32,
    /// Message texts and attachments still to download for offline use,
    /// counted by [`download_offline_mail`]; zero in every other snapshot.
    pub offline_items_remaining: u32,
}

/// Result of pushing the durable draft queue for one account.
pub struct DraftSyncDto {
    pub synchronized: u32,
    pub pending: u32,
    pub warnings: Vec<String>,
}

/// Result of one bounded IMAP IDLE wait for the currently visible mailbox.
pub struct MailboxIdleDto {
    pub idle_supported: bool,
    pub changed: bool,
}

/// Repetition pattern of an event. `frequency` is one of `daily`, `weekly`,
/// `monthly`, `yearly`; `weekdays` are ISO weekdays (1 = Monday) for weekly
/// rules.
pub struct RecurrenceDto {
    pub frequency: String,
    pub interval: u32,
    pub weekdays: Vec<u8>,
    pub until_ms: Option<i64>,
    pub count: Option<u32>,
}

/// One calendar event. `all_day` events carry local midnight boundaries;
/// `reminder_minutes_before` is `None` without a reminder. Occurrences
/// starting at or before `reminder_dismissed_through_ms` had their reminder
/// closed. `collection_id` is `None` for the local personal calendar.
pub struct CalendarEventDto {
    pub id: String,
    pub title: String,
    pub starts_at_ms: i64,
    pub ends_at_ms: i64,
    pub all_day: bool,
    pub location: Option<String>,
    pub description: Option<String>,
    pub reminder_minutes_before: Option<u32>,
    pub reminder_dismissed_through_ms: Option<i64>,
    pub recurrence: Option<RecurrenceDto>,
    pub exception_dates: Vec<String>,
    pub collection_id: Option<String>,
}

/// One configured CalDAV/CardDAV account; the password stays in the vault.
pub struct DavAccountDto {
    pub id: String,
    pub display_name: String,
    pub server_url: String,
    pub username: String,
    pub last_sync_at_ms: Option<i64>,
}

/// One calendar, task list, or address book of a DAV account. `kind` is
/// `calendar`, `task_list`, or `address_book`.
pub struct CollectionDto {
    pub id: String,
    pub account_id: String,
    pub kind: String,
    pub display_name: String,
    pub color: Option<String>,
    pub enabled: bool,
}

/// User-supplied CalDAV/CardDAV account configuration. The password is
/// passed separately and stored in the encrypted profile.
pub struct DavAccountInput {
    pub id: String,
    pub display_name: String,
    pub server_url: String,
    pub username: String,
}

/// One collection found on a server during a connection test.
pub struct DiscoveredCollectionDto {
    pub kind: String,
    pub href: String,
    pub display_name: String,
}

/// Result of synchronizing every DAV account.
pub struct DavSyncDto {
    pub uploaded: u32,
    pub downloaded: u32,
    pub removed: u32,
    pub warnings: Vec<String>,
    pub snapshot: WorkspaceSnapshot,
}

/// One local task. `status` is one of `not_started`, `in_progress`,
/// `waiting`, `deferred`, `completed`; `priority` is `low`, `normal`, or
/// `high`.
pub struct TaskDto {
    pub id: String,
    pub title: String,
    pub description: Option<String>,
    pub starts_at_ms: Option<i64>,
    pub due_at_ms: Option<i64>,
    pub status: String,
    pub priority: String,
    pub reminder_at_ms: Option<i64>,
    pub reminder_dismissed: bool,
    pub completed_at_ms: Option<i64>,
    /// Topics the task is filed under.
    pub categories: Vec<String>,
    pub collection_id: Option<String>,
}

/// One labelled contact email address. `label` is one of `work`, `home`,
/// `mobile`, `fax`, `other`.
pub struct ContactEmailDto {
    pub label: String,
    pub address: String,
}

/// One labelled contact phone number; labels as in [`ContactEmailDto`].
pub struct ContactPhoneDto {
    pub label: String,
    pub number: String,
}

/// One labelled postal address; labels as in [`ContactEmailDto`]. Lines may
/// be empty, at least one is filled.
pub struct ContactAddressDto {
    pub label: String,
    pub street: String,
    pub postal_code: String,
    pub city: String,
    pub country: String,
}

/// One local contact with all stored details. `birthday` is an ISO 8601
/// calendar date (`YYYY-MM-DD`).
pub struct ContactDto {
    pub id: String,
    pub name: String,
    pub company: Option<String>,
    pub job_title: Option<String>,
    pub emails: Vec<ContactEmailDto>,
    pub phones: Vec<ContactPhoneDto>,
    pub addresses: Vec<ContactAddressDto>,
    pub birthday: Option<String>,
    pub website: Option<String>,
    pub notes: Option<String>,
    pub collection_id: Option<String>,
}

/// One additional sender address of an account. Used in snapshots and in
/// account input. `display_name` falls back to the account name when absent.
pub struct SenderAliasDto {
    pub address: String,
    pub display_name: Option<String>,
}

pub struct MailAccountDto {
    pub id: String,
    /// `imap` for the standards connector or `microsoft_graph`.
    pub provider: String,
    pub display_name: String,
    pub email: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub imap_security: String,
    pub imap_username: String,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub smtp_security: String,
    pub smtp_username: String,
    /// Name recipients see as the sender; `None` sends the bare address.
    /// The `display_name` is only the account's label in the app.
    pub sender_name: Option<String>,
    pub authentication: String,
    pub oauth_provider: Option<String>,
    /// Send-as aliases in their configured order.
    pub aliases: Vec<SenderAliasDto>,
    pub last_sync_at_ms: Option<i64>,
    /// A Microsoft Graph account signed in before MAICENTA asked for
    /// calendar, contact, and task access; a new sign-in grants it.
    pub calendar_access_missing: bool,
    /// How far back mail is kept for offline use: `1m`, `3m`, `12m`, `all`.
    pub offline_period: String,
    /// Whether attachments are downloaded for offline use as well.
    pub offline_attachments: bool,
}

/// User-created local message passed from the composition workflow.
pub struct LocalMessageInput {
    pub id: String,
    pub account_id: String,
    pub mailbox_id: String,
    pub sender: String,
    pub email: String,
    pub subject: String,
    pub preview: String,
    pub plain_text: String,
    pub html_text: String,
    pub attachment_paths: Vec<String>,
    pub retained_attachment_ids: Vec<String>,
    pub draft_to: String,
    pub draft_cc: String,
    pub draft_bcc: String,
    pub editor_delta_json: String,
    pub received_at_ms: i64,
    pub unread: bool,
    pub flagged: bool,
    pub draft: bool,
    pub has_attachment: bool,
    /// For the local copy of a sent message: what it went out with.
    pub sent_as: Option<SentMessageDto>,
    /// Images inside the text, shown in the local copy from their data.
    pub inline_images: Vec<InlineImageInput>,
}

/// User-supplied calendar event; fields as in [`CalendarEventDto`].
pub struct LocalCalendarEventInput {
    pub id: String,
    pub title: String,
    pub starts_at_ms: i64,
    pub ends_at_ms: i64,
    pub all_day: bool,
    pub location: Option<String>,
    pub description: Option<String>,
    pub reminder_minutes_before: Option<u32>,
    pub reminder_dismissed_through_ms: Option<i64>,
    pub recurrence: Option<RecurrenceDto>,
    pub exception_dates: Vec<String>,
    pub collection_id: Option<String>,
}

/// User-supplied task; fields as in [`TaskDto`].
pub struct LocalTaskInput {
    pub id: String,
    pub title: String,
    pub description: Option<String>,
    pub starts_at_ms: Option<i64>,
    pub due_at_ms: Option<i64>,
    pub status: String,
    pub priority: String,
    pub reminder_at_ms: Option<i64>,
    pub reminder_dismissed: bool,
    pub completed_at_ms: Option<i64>,
    /// Topics the task is filed under.
    pub categories: Vec<String>,
    pub collection_id: Option<String>,
}

/// User-supplied contact; fields as in [`ContactDto`]. Blank optional
/// fields are stored as absent, blank detail rows are dropped.
pub struct LocalContactInput {
    pub id: String,
    pub name: String,
    pub company: Option<String>,
    pub job_title: Option<String>,
    pub emails: Vec<ContactEmailDto>,
    pub phones: Vec<ContactPhoneDto>,
    pub addresses: Vec<ContactAddressDto>,
    pub birthday: Option<String>,
    pub website: Option<String>,
    pub notes: Option<String>,
    pub collection_id: Option<String>,
}

/// Complete user-supplied account configuration. `password` is accepted only
/// by credential-related functions and is never included in snapshots.
///
/// `provider` selects the connector: `imap` uses the IMAP/SMTP endpoints,
/// `microsoft_graph` synchronizes through the Graph API and keeps the endpoint
/// fields only as a documented fallback description.
pub struct MailAccountInput {
    pub id: String,
    pub provider: String,
    pub display_name: String,
    pub email: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub imap_security: String,
    pub imap_username: String,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub smtp_security: String,
    pub smtp_username: String,
    /// Name recipients see as the sender; blank or `None` sends the bare
    /// address. Never derived from `display_name`, the account's label.
    pub sender_name: Option<String>,
    /// Complete replacement list of send-as aliases. Saving an account with an
    /// empty list removes all aliases, so callers must pass the existing ones
    /// when only credentials or server settings change.
    pub aliases: Vec<SenderAliasDto>,
}

/// OAuth token set returned by an Authorization Code + PKCE exchange.
/// It is accepted only by credential functions and stored in the encrypted
/// profile; tokens are never returned in workspace snapshots.
pub struct OAuthTokenInput {
    pub provider: String,
    pub client_id: String,
    /// Public secret of a Google desktop client, which Google requires in
    /// token requests even with PKCE. `None` for Microsoft.
    pub client_secret: Option<String>,
    pub access_token: String,
    pub refresh_token: String,
    pub expires_at_ms: i64,
    pub token_endpoint: String,
    pub scopes: String,
}

/// Rich message submitted from the desktop composer.
pub struct OutgoingMessageInput {
    pub account_id: String,
    /// Sender address chosen in the composer: the account address or one of
    /// its aliases. `None` sends from the account address.
    pub from_address: Option<String>,
    pub to: Vec<String>,
    pub cc: Vec<String>,
    pub bcc: Vec<String>,
    pub subject: String,
    pub plain_text: String,
    pub html_text: String,
    pub attachment_paths: Vec<String>,
    pub stored_attachment_ids: Vec<String>,
    /// Images shown inside the HTML text, which refers to each of them as
    /// `cid:<content_id>`.
    pub inline_images: Vec<InlineImageInput>,
    pub high_importance: bool,
    /// The message this one replies to or forwards, if any.
    pub answers: Option<AnsweredMessageInput>,
}

/// A PNG, JPEG, or GIF image placed inside the text of a composed message,
/// such as a pasted screenshot.
pub struct InlineImageInput {
    /// Lowercase `local@domain` identifier the HTML refers to.
    pub content_id: String,
    pub content_type: String,
    pub data: Vec<u8>,
}

/// The cached message a reply or forward answers.
pub struct AnsweredMessageInput {
    pub message_id: String,
    /// `true` for a forward, `false` for a reply.
    pub forward: bool,
}

/// What a sent message went out with, so its local copy can be matched to
/// the server's copy and placed in its conversation.
#[derive(Clone)]
pub struct SentMessageDto {
    pub internet_message_id: String,
    pub in_reply_to: Option<String>,
    pub references: Vec<String>,
    /// A note for the user, such as a sent copy that could not be filed.
    pub notice: Option<String>,
}

/// Opens the local profile database and returns its mail workspace snapshot.
///
/// The first prototype run seeds deterministic local sample data. Subsequent
/// launches read the same persisted records from SQLite.
///
/// # Errors
///
/// Returns a user-presentable description when the profile database cannot be
/// opened, migrated, seeded, or read.
pub fn open_workspace(database_path: String) -> Result<WorkspaceSnapshot, String> {
    let account_id = AccountId::parse(DEMO_ACCOUNT_ID).map_err(|error| error.to_string())?;
    let database_path = PathBuf::from(database_path);
    let mut store = open_profile_store(&database_path)?;
    migrate_legacy_credentials(&mut store)?;
    // Best effort: a name that cannot be repaired stays as it was.
    let _ = repair_attachment_names(&mut store);
    profile_vault(&database_path)?
        .migrate_plaintext_objects(&profile_object_root(&database_path))
        .map_err(|error| error.to_string())?;

    if store
        .list_mailboxes(&account_id)
        .map_err(|error| error.to_string())?
        .is_empty()
    {
        seed_local_area(&mut store, &account_id)?;
    }

    load_snapshot(&store)
}

/// Decodes attachment names stored before the encoded names of a
/// BODYSTRUCTURE were decoded, such as `=_utf-8_B_…_=` ending in `.pdf_=`,
/// so they open with the right app again and are forwarded intact.
fn repair_attachment_names(store: &mut impl MailSyncStore) -> Result<usize, String> {
    let mut repaired = 0;
    for attachment in store
        .attachments_named_like("=_")
        .map_err(|error| error.to_string())?
    {
        if let Some(file_name) =
            repair_undecoded_file_name(&attachment.file_name, &attachment.content_type)
        {
            store
                .rename_attachment(&attachment.id, &file_name)
                .map_err(|error| error.to_string())?;
            repaired += 1;
        }
    }
    Ok(repaired)
}

/// Searches mail metadata or the broader locally cached content inside the
/// encrypted profile.
///
/// The default scope covers subject, sender, address, and all retained
/// recipients. When `include_content` is true it additionally covers preview,
/// cached body text, and attachment names. The encrypted FTS index returns
/// field-weighted matches without exposing terms or indexed text outside the
/// profile. Results come best match first, or newest first when
/// `newest_first` is true; `limit` keeps the first results of that order.
/// Filters in `query`, such as `von:` or `ab:`, narrow the results; see
/// [`SearchQuery`]. Their dates are days of a calendar `utc_offset_minutes`
/// ahead of UTC. A non-empty `mailbox_ids` keeps the search to those
/// folders: where the user chose to search.
///
/// # Errors
///
/// Returns an error when the query is excessive or the encrypted index cannot
/// be read.
pub fn search_profile_messages(
    database_path: String,
    query: String,
    include_content: bool,
    newest_first: bool,
    utc_offset_minutes: i32,
    limit: u32,
    mailbox_ids: Vec<String>,
) -> Result<Vec<MessageDto>, String> {
    if mailbox_ids.len() > 10_000 {
        return Err("too many folders to search".into());
    }
    let store = open_profile_store(database_path)?;
    let query = SearchQuery {
        mailbox_ids,
        ..SearchQuery::parse(&query, utc_offset_minutes)
    };
    let limit = usize::try_from(limit).map_err(|error| error.to_string())?;
    let order = if newest_first {
        SearchOrder::Newest
    } else {
        SearchOrder::Relevance
    };
    let summaries = store
        .search_messages(&query, include_content, order, limit)
        .map_err(|error| error.to_string())?;
    let synchronized_drafts = synchronized_draft_ids(&store, &summaries)?;
    summaries
        .into_iter()
        .map(|summary| {
            let body = store
                .message_body(&summary.id)
                .map_err(|error| error.to_string())?;
            let attachments = store
                .list_attachments(&summary.id)
                .map_err(|error| error.to_string())?;
            let recipients = store
                .message_recipients(&summary.id)
                .map_err(|error| error.to_string())?;
            let draft = store
                .local_draft_metadata(&summary.id)
                .map_err(|error| error.to_string())?;
            let draft_synchronized = synchronized_drafts.contains(summary.id.as_str());
            let complete = content_complete(&store, &summary.id)?;
            let mut dto = message_dto(
                summary,
                body,
                recipients,
                attachments,
                draft,
                draft_synchronized,
            );
            dto.content_complete = complete;
            Ok(dto)
        })
        .collect()
}

/// Most messages shown for one conversation.
const MAX_CONVERSATION_MESSAGES: u32 = 100;

/// Loads every cached message of the conversation `message_id` belongs to,
/// across folders and accounts, oldest first and including the message
/// itself. A supplied account scope is applied before the result limit;
/// `None` is the unrestricted "All" view.
///
/// # Errors
///
/// Returns an error when the profile cannot be opened or the message id is
/// invalid.
pub fn load_conversation(
    database_path: String,
    message_id: String,
    account_ids: Option<Vec<String>>,
) -> Result<Vec<MessageDto>, String> {
    let store = open_profile_store(database_path)?;
    let message_id = MessageId::parse(message_id).map_err(|error| error.to_string())?;
    let account_ids = account_ids
        .map(|ids| {
            ids.into_iter()
                .map(AccountId::parse)
                .collect::<Result<Vec<_>, _>>()
        })
        .transpose()
        .map_err(|error| error.to_string())?;
    let summaries = store
        .conversation_message_ids(
            &message_id,
            MAX_CONVERSATION_MESSAGES,
            account_ids.as_deref(),
        )
        .map_err(|error| error.to_string())?
        .iter()
        .map(|id| store.message_summary(id).map_err(|error| error.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    message_dtos(&store, summaries)
}

/// Loads one bounded page from an already encrypted local mailbox catalogue.
///
/// This never performs network I/O. Header-only entries are returned with an
/// empty body and can be populated on demand through
/// [`load_remote_message_content`].
///
/// # Errors
///
/// Returns a validation or encrypted-profile storage error.
pub fn load_mailbox_messages(
    database_path: String,
    mailbox_id: String,
    offset: u32,
    limit: u32,
) -> Result<Vec<MessageDto>, String> {
    if limit == 0 {
        return Ok(Vec::new());
    }
    let store = open_profile_store(database_path)?;
    let mailbox_id = MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?;
    let offset = usize::try_from(offset).map_err(|error| error.to_string())?;
    let limit = usize::try_from(limit)
        .map_err(|error| error.to_string())?
        .min(MAX_MESSAGE_PAGE_SIZE);
    let summaries = store
        .list_message_page(&mailbox_id, offset, limit)
        .map_err(|error| error.to_string())?;
    message_dtos(&store, summaries)
}

/// Loads one page of cached messages, largest first: of one mailbox when
/// `mailbox_id` is given, otherwise of every mailbox of the account.
///
/// This never performs network I/O. Messages whose size is not known yet
/// come last.
///
/// # Errors
///
/// Returns a validation or encrypted-profile storage error.
pub fn load_largest_messages(
    database_path: String,
    account_id: String,
    mailbox_id: Option<String>,
    offset: u32,
    limit: u32,
) -> Result<Vec<MessageDto>, String> {
    if limit == 0 {
        return Ok(Vec::new());
    }
    let store = open_profile_store(database_path)?;
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    let mailbox_id = mailbox_id
        .map(MailboxId::parse)
        .transpose()
        .map_err(|error| error.to_string())?;
    let offset = usize::try_from(offset).map_err(|error| error.to_string())?;
    let limit = usize::try_from(limit)
        .map_err(|error| error.to_string())?
        .min(MAX_MESSAGE_PAGE_SIZE);
    let summaries = store
        .list_largest_messages(&account_id, mailbox_id.as_ref(), offset, limit)
        .map_err(|error| error.to_string())?;
    message_dtos(&store, summaries)
}

/// Outcome of emptying a folder.
pub struct EmptiedMailboxDto {
    pub removed: u32,
    /// Messages kept because a change to them still waits for the server.
    pub kept: u32,
}

/// Empties a folder: its messages are removed locally at once and, for a
/// server folder, permanently from the server with the next synchronization.
/// Messages that reach the folder after this call are not affected.
///
/// # Errors
///
/// Returns a validation or encrypted-profile storage error.
pub fn empty_mailbox(
    database_path: String,
    mailbox_id: String,
) -> Result<EmptiedMailboxDto, String> {
    let mailbox_id = MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?;
    let now = current_timestamp_ms()?;
    let emptied = open_profile_store(&database_path)?
        .empty_mailbox(&mailbox_id, now)
        .map_err(|error| error.to_string())?;
    remove_attachment_objects(Path::new(&database_path), &emptied.removed_attachments);
    Ok(EmptiedMailboxDto {
        removed: u32::try_from(emptied.removed).unwrap_or(u32::MAX),
        kept: u32::try_from(emptied.kept).unwrap_or(u32::MAX),
    })
}

/// Outcome of deleting messages for good.
pub struct DeletedMessagesDto {
    pub removed: u32,
    /// Drafts kept because a change to them still waits for the server.
    pub kept: u32,
}

/// Deletes messages for good: they are removed locally at once and, for
/// server messages, from the server with the next synchronization.
///
/// # Errors
///
/// Returns a validation or encrypted-profile storage error.
pub fn delete_messages_permanently(
    database_path: String,
    message_ids: Vec<String>,
) -> Result<DeletedMessagesDto, String> {
    let message_ids = message_ids
        .into_iter()
        .map(|id| MessageId::parse(id).map_err(|error| error.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    let deleted = open_profile_store(&database_path)?
        .delete_messages_permanently(&message_ids)
        .map_err(|error| error.to_string())?;
    remove_attachment_objects(Path::new(&database_path), &deleted.removed_attachments);
    Ok(DeletedMessagesDto {
        removed: u32::try_from(deleted.removed).unwrap_or(u32::MAX),
        kept: u32::try_from(deleted.kept).unwrap_or(u32::MAX),
    })
}

/// Persists a locally composed message and its body atomically.
///
/// # Errors
///
/// Returns a user-presentable description when identifiers, the sender
/// address, or the storage transaction are invalid.
pub fn save_local_message(
    database_path: String,
    input: LocalMessageInput,
) -> Result<MessageDto, String> {
    let selected_attachments = load_outgoing_attachments(&input.attachment_paths)?;
    save_local_message_with(database_path, input, selected_attachments)
}

/// Like [`save_local_message`], with the content of the new attachments
/// instead of their paths.
pub(crate) fn save_local_message_with(
    database_path: String,
    input: LocalMessageInput,
    selected_attachments: Vec<OutgoingAttachment>,
) -> Result<MessageDto, String> {
    let images = inline_image_attachments(input.inline_images)?;
    let database_path = PathBuf::from(database_path);
    let mut store = open_profile_store(&database_path)?;
    let message_id = MessageId::parse(input.id).map_err(|error| error.to_string())?;
    let previous_attachments = store
        .list_attachments(&message_id)
        .map_err(|error| error.to_string())?;
    let retained_ids = input
        .retained_attachment_ids
        .iter()
        .map(|id| AttachmentId::parse(id).map_err(|error| error.to_string()))
        .collect::<Result<HashSet<_>, _>>()?;
    if retained_ids.len() != input.retained_attachment_ids.len() {
        return Err("retained attachment identifiers contain duplicates".into());
    }
    let retained_attachments = previous_attachments
        .iter()
        .filter(|attachment| retained_ids.contains(&attachment.id))
        .cloned()
        .collect::<Vec<_>>();
    if retained_attachments.len() != retained_ids.len()
        || retained_attachments
            .iter()
            .any(|attachment| !attachment.is_available_locally())
    {
        return Err("a retained draft attachment is missing or not local".into());
    }
    validate_combined_outgoing_attachments(&retained_attachments, &selected_attachments)?;
    if input.has_attachment != !(retained_attachments.is_empty() && selected_attachments.is_empty())
    {
        return Err("attachment indicator does not match selected files".into());
    }
    let mut flags = Vec::new();
    if !input.unread {
        flags.push(MessageFlag::Seen);
    }
    if input.flagged {
        flags.push(MessageFlag::Flagged);
    }
    if input.draft {
        flags.push(MessageFlag::Draft);
    }
    let summary = MessageSummary {
        id: message_id.clone(),
        account_id: AccountId::parse(input.account_id).map_err(|error| error.to_string())?,
        mailbox_id: MailboxId::parse(input.mailbox_id).map_err(|error| error.to_string())?,
        from: MailAddress::new(input.email, Some(input.sender))
            .map_err(|error| error.to_string())?,
        subject: input.subject,
        preview: input.preview,
        received_at_ms: input.received_at_ms,
        flags,
        has_attachments: input.has_attachment,
        size_bytes: None,
    };
    let body = MessageBody {
        message_id: message_id.clone(),
        plain_text: Some(input.plain_text),
        sanitized_html: Some(sanitize_composed_html_showing_images(
            &input.html_text,
            &images
                .iter()
                .filter_map(|image| {
                    Some((
                        image.content_id.as_deref()?,
                        image.content_type.as_str(),
                        image.body.as_slice(),
                    ))
                })
                .collect::<Vec<_>>(),
        )),
    };
    let recipients = MessageRecipients {
        message_id: message_id.clone(),
        to: input.draft_to.clone(),
        cc: input.draft_cc.clone(),
        bcc: input.draft_bcc.clone(),
    };
    let draft_metadata = input.draft.then(|| LocalDraftMetadata {
        message_id: message_id.clone(),
        to: input.draft_to,
        cc: input.draft_cc,
        bcc: input.draft_bcc,
        editor_delta_json: input.editor_delta_json,
    });
    if let Some(draft) = &draft_metadata {
        validate_draft_metadata(draft)?;
    }
    // Do not create object files until every user-provided message field has
    // passed domain validation. From here on, failures are rolled back below.
    let new_attachments =
        persist_attachment_objects(&database_path, &message_id, &selected_attachments)?;
    let mut attachments = retained_attachments;
    attachments.extend(new_attachments.iter().cloned());
    if let Err(error) = store.save_local_message(
        &summary,
        &body,
        &recipients,
        &attachments,
        draft_metadata.as_ref(),
    ) {
        remove_attachment_objects(&database_path, &new_attachments);
        return Err(error.to_string());
    }
    if let Some(sent) = input.sent_as.filter(|_| !input.draft) {
        let threading = MessageThreading {
            internet_message_id: Some(sent.internet_message_id)
                .filter(|id| maicenta_mail_connector::is_message_id(id)),
            in_reply_to: sent
                .in_reply_to
                .filter(|id| maicenta_mail_connector::is_message_id(id)),
            references: sent
                .references
                .into_iter()
                .filter(|id| maicenta_mail_connector::is_message_id(id))
                .take(maicenta_domain::MAX_REFERENCES)
                .collect(),
            conversation_id: None,
        };
        store
            .save_message_threading(&message_id, &threading)
            .map_err(|error| error.to_string())?;
    }
    let replaced_attachments = previous_attachments
        .iter()
        .filter(|attachment| !retained_ids.contains(&attachment.id))
        .cloned()
        .collect::<Vec<_>>();
    remove_attachment_objects(&database_path, &replaced_attachments);
    Ok(message_dto(
        summary,
        body,
        recipients,
        attachments,
        draft_metadata,
        false,
    ))
}

/// Downloads and stores the bounded display body for one header-only remote
/// search result.
///
/// # Errors
///
/// Returns an error when the remote identity is stale, the account credential
/// is unavailable, or the bounded IMAP body download cannot be persisted.
pub async fn load_remote_message_content(
    database_path: String,
    message_id: String,
) -> Result<Option<MessageDto>, String> {
    let message_id = MessageId::parse(message_id).map_err(|error| error.to_string())?;
    let store = open_profile_store(&database_path)?;
    let metadata = store
        .remote_message_metadata(&message_id)
        .map_err(|error| error.to_string())?;
    let account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == metadata.account_id)
        .ok_or_else(|| "mail account for this message no longer exists".to_owned())?;
    let known_mailbox_ids = store
        .list_mailboxes(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(|mailbox| mailbox.id)
        .collect::<HashSet<_>>();
    drop(store);
    let downloaded =
        with_account_credential(Path::new(&database_path), &account.id, |credential| {
            let (account, metadata, known_mailbox_ids) = (&account, &metadata, &known_mailbox_ids);
            async move {
                let downloaded = match (account.provider, &metadata.identity) {
                    (
                        MailProvider::ImapSmtp,
                        RemoteMessageIdentity::ImapUid { uid_validity, uid },
                    ) => download_message_content(
                        account,
                        credential.connector_credential(),
                        &metadata.remote_mailbox,
                        *uid_validity,
                        *uid,
                    )
                    .await
                    .map(CachedRemoteInput::from),
                    (MailProvider::MicrosoftGraph, RemoteMessageIdentity::ProviderId(id)) => {
                        maicenta_graph_connector::download_message_content(
                            credential.oauth_access_token()?,
                            &metadata.remote_mailbox,
                            id,
                            MailboxRole::Custom,
                        )
                        .await
                        .map(|remote| {
                            let mut input = CachedRemoteInput::from(remote);
                            // A message moved on the server into a folder that is not
                            // catalogued locally yet keeps its known mailbox until the
                            // next synchronization pass discovers the folder.
                            let known = remote_mailbox_id(account, &input.remote_mailbox)
                                .is_ok_and(|id| known_mailbox_ids.contains(&id));
                            if !known {
                                input.remote_mailbox.clone_from(&metadata.remote_mailbox);
                            }
                            input
                        })
                    }
                    _ => {
                        return Err(
                            "the stored remote identity does not match the account's provider"
                                .into(),
                        );
                    }
                };
                match downloaded {
                    Ok(remote) => Ok(Some(remote)),
                    Err(ConnectorError::RemoteMessageMissing(_)) => Ok(None),
                    Err(error) => Err(error.to_string()),
                }
            }
        })
        .await?;
    let remote = match downloaded {
        Some(remote) => remote,
        None => {
            let mut store = open_profile_store(&database_path)?;
            let removed_attachments = store
                .remove_vanished_remote_messages(
                    &metadata.account_id,
                    &metadata.remote_mailbox,
                    std::slice::from_ref(&metadata.identity),
                )
                .map_err(|error| error.to_string())?;
            remove_attachment_objects(Path::new(&database_path), &removed_attachments);
            return Ok(None);
        }
    };
    let mut store = open_profile_store(&database_path)?;
    let mut warnings = Vec::new();
    cache_remote_message(
        &database_path,
        &account,
        remote,
        message_id,
        current_timestamp_ms()?,
        &mut store,
        &mut warnings,
    )
    .map(Some)
}

/// Makes a server draft editable here. Its text and attachments are
/// downloaded when they are missing, and the draft is then recorded as
/// editable, so the composer can open it with everything it contains.
///
/// Returns `None` when the draft is no longer on the server.
///
/// # Errors
///
/// Returns a message for the user when the server cannot be reached or part
/// of the draft cannot be downloaded completely; the draft then stays
/// read-only.
pub async fn prepare_draft_for_editing(
    database_path: String,
    message_id: String,
) -> Result<Option<MessageDto>, String> {
    let id = MessageId::parse(message_id.clone()).map_err(|error| error.to_string())?;
    let mut refreshed = false;
    loop {
        let store = open_profile_store(&database_path)?;
        let summary = store
            .message_summary(&id)
            .map_err(|error| error.to_string())?;
        if !summary.flags.contains(&MessageFlag::Draft) {
            return Err(localized(
                "Diese Nachricht ist kein Entwurf.".into(),
                "This message is not a draft.".into(),
            ));
        }
        if store
            .local_draft_metadata(&id)
            .map_err(|error| error.to_string())?
            .is_some()
        {
            return Ok(message_dtos(&store, vec![summary])?.pop());
        }
        let metadata = store
            .remote_message_metadata(&id)
            .map_err(|error| error.to_string())?;
        let text_complete = metadata.body_requested && metadata.body_complete;
        let on_server = store
            .list_attachments(&id)
            .map_err(|error| error.to_string())?
            .into_iter()
            .filter(|attachment| attachment.object_key.is_none())
            .collect::<Vec<_>>();
        if text_complete && !on_server.is_empty() {
            // Attachments listed from the server's structure are complete;
            // they only need to be downloaded.
            let account = store
                .list_mail_accounts()
                .map_err(|error| error.to_string())?
                .into_iter()
                .find(|account| account.id == metadata.account_id)
                .ok_or_else(|| "mail account for this draft no longer exists".to_owned())?;
            drop(store);
            let items = on_server
                .into_iter()
                .map(|attachment| OfflineAttachment {
                    attachment,
                    remote: metadata.clone(),
                })
                .collect::<Vec<_>>();
            store_server_attachments(&database_path, &account, &items, &AtomicBool::new(false))
                .await?;
            let mut store = open_profile_store(&database_path)?;
            let missing = store
                .list_attachments(&id)
                .map_err(|error| error.to_string())?
                .iter()
                .filter(|attachment| attachment.object_key.is_none())
                .count();
            if missing > 0 {
                return Err(localized(
                    format!("{missing} Anhänge des Entwurfs konnten nicht geladen werden."),
                    format!("{missing} attachments of the draft could not be downloaded."),
                ));
            }
            let recipients = store
                .message_recipients(&id)
                .map_err(|error| error.to_string())?;
            store
                .save_synchronized_draft_metadata(&LocalDraftMetadata {
                    message_id: id.clone(),
                    to: recipients.to,
                    cc: recipients.cc,
                    bcc: recipients.bcc,
                    editor_delta_json: String::new(),
                })
                .map_err(|error| error.to_string())?;
            return Ok(message_dtos(&store, vec![summary])?.pop());
        }
        if refreshed {
            return Err(if text_complete {
                localized(
                    "Die Anhänge des Entwurfs sind zu groß, um ihn hier zu bearbeiten (mehr als 20 Dateien oder 25 MiB).".into(),
                    "The draft's attachments are too large to edit it here (more than 20 files or 25 MiB).".into(),
                )
            } else {
                localized(
                    "Der Text des Entwurfs konnte nicht vollständig geladen werden.".into(),
                    "The draft's text could not be downloaded completely.".into(),
                )
            });
        }
        drop(store);
        // Downloading the draft again decides afresh whether it is complete.
        if load_remote_message_content(database_path.clone(), message_id.clone())
            .await?
            .is_none()
        {
            return Ok(None);
        }
        refreshed = true;
    }
}

/// Waits for a push-style IMAP IDLE notification on one configured mailbox.
///
/// The call is bounded by `timeout_seconds`. If the server lacks QRESYNC, a
/// received IDLE notification marks only this mailbox for a full UID safety
/// reconciliation during the immediately following synchronization.
///
/// # Errors
///
/// Returns an account, credential, connection, or protocol error. Local and
/// virtual folders return an unsupported result without opening a connection.
pub async fn wait_for_mailbox_idle_change(
    database_path: String,
    mailbox_id: String,
    timeout_seconds: u32,
) -> Result<MailboxIdleDto, String> {
    let mailbox_id = MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?;
    let store = open_profile_store(&database_path)?;
    let accounts = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?;
    let mut selected = None;
    for account in accounts {
        let mailbox = store
            .list_mailboxes(&account.id)
            .map_err(|error| error.to_string())?
            .into_iter()
            .find(|mailbox| mailbox.id == mailbox_id);
        if let Some(mailbox) = mailbox {
            let remote_name = mailbox.remote_name.unwrap_or(mailbox.display_name);
            selected = Some((account, remote_name));
            break;
        }
    }
    let Some((account, remote_mailbox)) = selected else {
        return Ok(MailboxIdleDto {
            idle_supported: false,
            changed: false,
        });
    };
    let known = store
        .remote_mailbox_sync_states(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|state| state.remote_mailbox == remote_mailbox)
        .and_then(|state| Some((state.uid_validity, state.uid_next?)));
    drop(store);
    if account.provider == MailProvider::MicrosoftGraph {
        // Graph change notifications require a publicly reachable webhook,
        // which a local desktop client does not provide. Polling remains.
        return Ok(MailboxIdleDto {
            idle_supported: false,
            changed: false,
        });
    }

    let credential = load_account_credential(Path::new(&database_path), &account.id).await?;
    let result = wait_for_mailbox_change(
        &account,
        credential.connector_credential(),
        &remote_mailbox,
        known,
        std::time::Duration::from_secs(u64::from(timeout_seconds)),
    )
    .await
    .map_err(|error| error.to_string())?;

    if result.changed && !result.qresync_supported {
        let mut store = open_profile_store(&database_path)?;
        if let Some(mut state) = store
            .remote_mailbox_sync_states(&account.id)
            .map_err(|error| error.to_string())?
            .into_iter()
            .find(|state| state.remote_mailbox == remote_mailbox)
        {
            state.last_full_reconcile_at_ms = 0;
            store
                .save_remote_mailbox_sync_state(&state)
                .map_err(|error| error.to_string())?;
        }
    }

    Ok(MailboxIdleDto {
        idle_supported: result.idle_supported,
        changed: result.changed,
    })
}

/// Saves one cached or server-backed attachment to a user-selected destination.
///
/// # Errors
///
/// Returns an error when metadata is unknown or stale, the local object is
/// invalid, the server download cannot be verified, or the destination cannot
/// be written. Server-backed sections are fetched with IMAP `BODY.PEEK`.
pub async fn export_attachment(
    database_path: String,
    attachment_id: String,
    destination_path: String,
) -> Result<(), String> {
    let attachment_id = AttachmentId::parse(attachment_id).map_err(|error| error.to_string())?;
    let body = attachment_body(Path::new(&database_path), &attachment_id).await?;
    write_exported_attachment(Path::new(&destination_path), &body)
}

/// The content of an attachment, from its local copy or else the server.
pub(crate) async fn attachment_body(
    database_path: &Path,
    attachment_id: &AttachmentId,
) -> Result<Vec<u8>, String> {
    let store = open_profile_store(database_path)?;
    let attachment = store
        .attachment(attachment_id)
        .map_err(|error| error.to_string())?;

    if attachment.object_key.is_some() {
        return local_attachment_body(database_path, &attachment);
    }
    if attachment.size_bytes > MAX_ON_DEMAND_ATTACHMENT_BYTES as u64 {
        return Err("attachment exceeds the 100 MiB download limit".into());
    }
    let remote_section = attachment
        .remote_section
        .clone()
        .ok_or_else(|| "attachment has neither a local object nor a remote section".to_owned())?;
    let transfer_encoding = attachment
        .transfer_encoding
        .clone()
        .ok_or_else(|| "attachment transfer encoding is missing".to_owned())?;
    let metadata = store
        .remote_message_metadata(&attachment.message_id)
        .map_err(|error| error.to_string())?;
    let account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == metadata.account_id)
        .ok_or_else(|| "mail account for this attachment no longer exists".to_owned())?;
    drop(store);
    let (account, metadata, remote_section) = (&account, &metadata, &remote_section);
    let encoded = with_account_credential(database_path, &account.id, |credential| async move {
        match (account.provider, &metadata.identity) {
            (MailProvider::ImapSmtp, RemoteMessageIdentity::ImapUid { uid_validity, uid }) => {
                download_attachment_part(
                    account,
                    credential.connector_credential(),
                    &metadata.remote_mailbox,
                    *uid_validity,
                    *uid,
                    remote_section,
                )
                .await
            }
            (MailProvider::MicrosoftGraph, RemoteMessageIdentity::ProviderId(id)) => {
                maicenta_graph_connector::download_attachment(
                    credential.oauth_access_token()?,
                    id,
                    remote_section,
                    MAX_ON_DEMAND_ATTACHMENT_BYTES,
                )
                .await
            }
            _ => {
                return Err(
                    "the stored remote identity does not match the account's provider".into(),
                );
            }
        }
        .map_err(|error| error.to_string())
    })
    .await?;
    decode_attachment_part(&encoded, &transfer_encoding, MAX_ON_DEMAND_ATTACHMENT_BYTES)
        .map_err(|error| error.to_string())
}

/// Writes a complete password-protected profile backup.
///
/// The archive contains the already encrypted database, encrypted local
/// objects, and account credentials. Its profile key is wrapped with an
/// Argon2id-derived export key; the password itself is never stored.
///
/// # Errors
///
/// Returns an error when the profile cannot be checkpointed, an object is
/// unsafe, the password is too short, or the destination cannot be written.
pub fn export_profile(
    database_path: String,
    destination_path: String,
    password: String,
) -> Result<(), String> {
    let password = Zeroizing::new(password);
    let database_path = PathBuf::from(database_path);
    let store = open_profile_store(&database_path)?;
    store.checkpoint().map_err(|error| error.to_string())?;
    let vault = profile_vault(&database_path)?;
    let object_root = profile_object_root(&database_path);
    vault
        .migrate_plaintext_objects(&object_root)
        .map_err(|error| error.to_string())?;
    vault
        .export_archive(
            &database_path,
            &object_root,
            Path::new(&destination_path),
            password.as_str(),
        )
        .map_err(|error| error.to_string())
}

/// Replaces the active local profile with an authenticated portable backup.
///
/// Import first extracts and validates the encrypted database in a staging
/// directory. Existing local data is retained until the replacement and new
/// OS-protected profile key have both been installed.
///
/// # Errors
///
/// Returns an error for a wrong password, a modified archive, an invalid
/// database key, or a failed atomic replacement.
pub fn import_profile(
    database_path: String,
    source_path: String,
    password: String,
) -> Result<WorkspaceSnapshot, String> {
    let password = Zeroizing::new(password);
    let database_path = PathBuf::from(database_path);
    let parent = database_path
        .parent()
        .ok_or_else(|| "profile database has no parent directory".to_owned())?;
    let serial = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|error| error.to_string())?
        .as_nanos();
    let staging_root = parent.join(format!(".maicenta-import-{}-{serial}", std::process::id()));
    let staged = stage_archive(Path::new(&source_path), &staging_root, password.as_str())
        .map_err(|error| error.to_string())?;

    // Opening the staged database authenticates SQLCipher pages and applies
    // only normal forward schema migrations before any active data is moved.
    let staged_store =
        SqliteMailStore::open_encrypted(&staged.database_path, staged.vault.key().as_bytes())
            .map_err(|error| error.to_string())?;
    staged_store
        .schema_version()
        .map_err(|error| error.to_string())?;
    staged_store
        .integrity_check()
        .map_err(|error| error.to_string())?;
    staged_store
        .checkpoint()
        .map_err(|error| error.to_string())?;
    drop(staged_store);

    let previous_vault = profile_vault(&database_path).ok();
    if database_path.exists() {
        let current_store = open_profile_store(&database_path)?;
        current_store
            .checkpoint()
            .map_err(|error| error.to_string())?;
        drop(current_store);
    }
    install_staged_profile(&database_path, &staged.database_path, &staged.object_root)?;
    #[cfg(not(test))]
    if let Err(error) = staged.vault.install(&database_path) {
        rollback_imported_profile(&database_path)?;
        let _ = fs::remove_dir_all(&staging_root);
        return Err(error.to_string());
    }
    replace_cached_vault(&database_path, staged.vault.clone())?;
    cleanup_import_backups(&database_path)?;
    let _ = fs::remove_dir_all(&staging_root);
    #[cfg(not(test))]
    if let Some(previous) = previous_vault {
        if previous.profile_id() != staged.vault.profile_id() {
            let _ = previous.remove_from_key_store();
        }
    }
    #[cfg(test)]
    drop(previous_vault);

    let mut store = open_profile_store(&database_path)?;
    migrate_legacy_credentials(&mut store)?;
    load_snapshot(&store)
}

fn import_backup_path(path: &Path) -> PathBuf {
    let mut backup = path.as_os_str().to_owned();
    backup.push(".import-backup");
    PathBuf::from(backup)
}

fn install_staged_profile(
    database_path: &Path,
    staged_database: &Path,
    staged_objects: &Path,
) -> Result<(), String> {
    let object_root = profile_object_root(database_path);
    let database_backup = import_backup_path(database_path);
    let object_backup = import_backup_path(&object_root);
    if database_backup.exists() || object_backup.exists() {
        return Err("an earlier profile import backup requires manual recovery".into());
    }
    if database_path.exists() {
        fs::rename(database_path, &database_backup).map_err(|error| error.to_string())?;
    }
    if let Err(error) = fs::rename(staged_database, database_path) {
        if database_backup.exists() {
            let _ = fs::rename(&database_backup, database_path);
        }
        return Err(error.to_string());
    }
    if object_root.exists() {
        if let Err(error) = fs::rename(&object_root, &object_backup) {
            let _ = fs::rename(database_path, staged_database);
            if database_backup.exists() {
                let _ = fs::rename(&database_backup, database_path);
            }
            return Err(error.to_string());
        }
    }
    if staged_objects.exists() {
        if let Err(error) = fs::rename(staged_objects, &object_root) {
            if object_backup.exists() {
                let _ = fs::rename(&object_backup, &object_root);
            }
            let _ = fs::rename(database_path, staged_database);
            if database_backup.exists() {
                let _ = fs::rename(&database_backup, database_path);
            }
            return Err(error.to_string());
        }
    }
    Ok(())
}

#[cfg(not(test))]
fn rollback_imported_profile(database_path: &Path) -> Result<(), String> {
    let object_root = profile_object_root(database_path);
    let database_backup = import_backup_path(database_path);
    let object_backup = import_backup_path(&object_root);
    if database_path.exists() {
        fs::remove_file(database_path).map_err(|error| error.to_string())?;
    }
    if database_backup.exists() {
        fs::rename(&database_backup, database_path).map_err(|error| error.to_string())?;
    }
    if object_root.exists() {
        fs::remove_dir_all(&object_root).map_err(|error| error.to_string())?;
    }
    if object_backup.exists() {
        fs::rename(&object_backup, &object_root).map_err(|error| error.to_string())?;
    }
    Ok(())
}

fn cleanup_import_backups(database_path: &Path) -> Result<(), String> {
    let database_backup = import_backup_path(database_path);
    let object_backup = import_backup_path(&profile_object_root(database_path));
    if database_backup.exists() {
        fs::remove_file(database_backup).map_err(|error| error.to_string())?;
    }
    if object_backup.exists() {
        fs::remove_dir_all(object_backup).map_err(|error| error.to_string())?;
    }
    for suffix in ["-wal", "-shm"] {
        let mut path = database_path.as_os_str().to_owned();
        path.push(suffix);
        let path = PathBuf::from(path);
        if path.exists() {
            fs::remove_file(path).map_err(|error| error.to_string())?;
        }
    }
    Ok(())
}

#[cfg(test)]
fn export_local_attachment(
    database_path: String,
    attachment_id: String,
    destination_path: String,
) -> Result<(), String> {
    let database_path = PathBuf::from(database_path);
    let store = open_profile_store(&database_path)?;
    let attachment = store
        .attachment(&AttachmentId::parse(attachment_id).map_err(|error| error.to_string())?)
        .map_err(|error| error.to_string())?;
    let body = local_attachment_body(&database_path, &attachment)?;
    write_exported_attachment(Path::new(&destination_path), &body)
}

fn local_attachment_body(
    database_path: &Path,
    attachment: &MessageAttachment,
) -> Result<Vec<u8>, String> {
    let object_key = attachment
        .object_key
        .as_deref()
        .ok_or_else(|| "attachment is not cached locally".to_owned())?;
    let source = attachment_object_path(database_path, object_key)?;
    let source_metadata = fs::symlink_metadata(&source).map_err(|error| {
        format!(
            "stored attachment {} cannot be inspected: {error}",
            source.display()
        )
    })?;
    if !source_metadata.file_type().is_file() {
        return Err("stored attachment does not match its metadata".into());
    }
    let body = profile_vault(database_path)?
        .read_object(&source, object_key, attachment.size_bytes)
        .map_err(|error| error.to_string())?;
    if u64::try_from(body.len()).map_err(|error| error.to_string())? != attachment.size_bytes {
        return Err("stored attachment size does not match its metadata".into());
    }
    Ok(body)
}

fn write_exported_attachment(destination: &Path, body: &[u8]) -> Result<(), String> {
    let mut output = OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(destination)
        .map_err(|error| {
            format!(
                "attachment destination {} cannot be opened: {error}",
                destination.display()
            )
        })?;
    output.write_all(body).map_err(|error| {
        format!(
            "attachment destination {} cannot be written: {error}",
            destination.display()
        )
    })?;
    output.sync_all().map_err(|error| {
        format!(
            "attachment destination {} cannot be finalized: {error}",
            destination.display()
        )
    })
}

fn persist_attachment_objects(
    database_path: &Path,
    message_id: &MessageId,
    outgoing: &[OutgoingAttachment],
) -> Result<Vec<MessageAttachment>, String> {
    if outgoing.is_empty() {
        return Ok(Vec::new());
    }
    let attachment_directory = profile_object_root(database_path).join("attachments");
    fs::create_dir_all(&attachment_directory).map_err(|error| {
        format!(
            "attachment object directory {} cannot be created: {error}",
            attachment_directory.display()
        )
    })?;
    let serial = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|error| error.to_string())?
        .as_nanos();
    let mut stored = Vec::with_capacity(outgoing.len());
    let vault = profile_vault(database_path)?;

    for (index, source) in outgoing.iter().enumerate() {
        let size_bytes = u64::try_from(source.body.len()).map_err(|error| error.to_string())?;
        let digest = stable_remote_key(&format!("{}:{serial}:{index}", message_id.as_str()));
        let id = AttachmentId::parse(format!("attachment.{digest}"))
            .map_err(|error| error.to_string())?;
        let object_key = format!("attachments/{id}.bin");
        let final_path = attachment_object_path(database_path, &object_key)?;
        let write_result = vault
            .write_object(&final_path, &object_key, &source.body)
            .map_err(|error| error.to_string());
        if let Err(error) = write_result {
            remove_attachment_objects(database_path, &stored);
            return Err(error);
        }
        stored.push(MessageAttachment {
            id,
            message_id: message_id.clone(),
            file_name: source.file_name.clone(),
            content_type: source.content_type.clone(),
            size_bytes,
            object_key: Some(object_key),
            remote_section: None,
            transfer_encoding: None,
        });
    }

    Ok(stored)
}

fn profile_object_root(database_path: &Path) -> PathBuf {
    database_path.with_extension("objects")
}

fn attachment_object_path(database_path: &Path, object_key: &str) -> Result<PathBuf, String> {
    let relative = Path::new(object_key);
    if relative.is_absolute()
        || relative
            .components()
            .any(|component| !matches!(component, Component::Normal(_)))
        || !object_key.starts_with("attachments/")
    {
        return Err("attachment object key is unsafe".into());
    }
    Ok(profile_object_root(database_path).join(relative))
}

fn remove_attachment_objects(database_path: &Path, attachments: &[MessageAttachment]) {
    for attachment in attachments {
        let Some(object_key) = attachment.object_key.as_deref() else {
            continue;
        };
        if let Ok(path) = attachment_object_path(database_path, object_key) {
            let _ = fs::remove_file(path);
        }
    }
}

/// Persists mailbox placement and user-controlled flags for one message.
///
/// # Errors
///
/// Returns a user-presentable description when identifiers are invalid, the
/// message is missing, or the transaction fails.
pub fn update_local_message(
    database_path: String,
    message_id: String,
    mailbox_id: String,
    unread: bool,
    flagged: bool,
) -> Result<u32, String> {
    let mut store = open_profile_store(database_path)?;
    store
        .update_message_state(
            &MessageId::parse(message_id).map_err(|error| error.to_string())?,
            &MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?,
            unread,
            flagged,
        )
        .map_err(|error| error.to_string())
}

/// Creates a user-defined local mailbox.
///
/// # Errors
///
/// Returns a user-presentable description when the identifier, display name,
/// or storage transaction is invalid.
pub fn create_local_mailbox(
    database_path: String,
    mailbox_id: String,
    display_name: String,
) -> Result<(), String> {
    let display_name = validated_display_name(display_name)?;
    let mut store = open_profile_store(database_path)?;
    store
        .save_mailboxes(&[Mailbox {
            id: MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?,
            account_id: AccountId::parse(DEMO_ACCOUNT_ID).map_err(|error| error.to_string())?,
            display_name,
            remote_name: None,
            role: MailboxRole::Custom,
            unread_count: 0,
            total_count: 0,
        }])
        .map_err(|error| error.to_string())
}

/// Renames one locally stored mailbox.
///
/// # Errors
///
/// Returns a user-presentable description when the identifier, display name,
/// or storage operation is invalid.
pub fn rename_local_mailbox(
    database_path: String,
    mailbox_id: String,
    display_name: String,
) -> Result<(), String> {
    let display_name = validated_display_name(display_name)?;
    let mut store = open_profile_store(database_path)?;
    store
        .rename_mailbox(
            &MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?,
            &display_name,
        )
        .map_err(|error| error.to_string())
}

/// Deletes a custom mailbox and moves its contents to the fallback mailbox.
///
/// # Errors
///
/// Returns a user-presentable description when identifiers are invalid, the
/// target is not a custom mailbox, or the transaction fails.
pub fn delete_local_mailbox(
    database_path: String,
    mailbox_id: String,
    fallback_mailbox_id: String,
) -> Result<(), String> {
    let account_id = AccountId::parse(DEMO_ACCOUNT_ID).map_err(|error| error.to_string())?;
    let mailbox_id = MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?;
    let fallback_mailbox_id =
        MailboxId::parse(fallback_mailbox_id).map_err(|error| error.to_string())?;
    let mut store = open_profile_store(database_path)?;
    let mailbox = store
        .list_mailboxes(&account_id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|mailbox| mailbox.id == mailbox_id)
        .ok_or_else(|| "item not found".to_owned())?;
    if mailbox.role != MailboxRole::Custom {
        return Err("only custom local mailboxes can be deleted".into());
    }
    store
        .delete_mailbox(&mailbox_id, &fallback_mailbox_id)
        .map_err(|error| error.to_string())
}

/// Replaces the ordered favorite-mailbox list stored in the encrypted profile.
/// The exact mailbox identifiers remain provider-independent local keys.
///
/// # Errors
///
/// Returns an error when an identifier is invalid, duplicated, unknown, or
/// the encrypted preference cannot be committed.
pub fn save_favorite_mailboxes(
    database_path: String,
    mailbox_ids: Vec<String>,
) -> Result<(), String> {
    let mailbox_ids = mailbox_ids
        .into_iter()
        .map(|id| MailboxId::parse(id).map_err(|error| error.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    open_profile_store(Path::new(&database_path))?
        .save_favorite_mailbox_ids(&mailbox_ids)
        .map_err(|error| error.to_string())
}

/// Replaces the set of collapsed folder subtrees stored in the encrypted
/// profile.
///
/// # Errors
///
/// Returns an error when an identifier is invalid or duplicated, or the
/// encrypted preference cannot be committed.
pub fn save_collapsed_mailboxes(
    database_path: String,
    mailbox_ids: Vec<String>,
) -> Result<(), String> {
    let mailbox_ids = mailbox_ids
        .into_iter()
        .map(|id| MailboxId::parse(id).map_err(|error| error.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    open_profile_store(Path::new(&database_path))?
        .save_collapsed_mailbox_ids(&mailbox_ids)
        .map_err(|error| error.to_string())
}

/// Replaces the user-defined folder order stored in the encrypted profile.
///
/// Mailboxes listed here are shown before unlisted siblings in the folder
/// pane, in the stored sequence; identifiers of vanished folders are ignored
/// when the workspace is loaded.
///
/// # Errors
///
/// Returns an error when an identifier is invalid or duplicated, or the
/// encrypted preference cannot be committed.
pub fn save_mailbox_order(database_path: String, mailbox_ids: Vec<String>) -> Result<(), String> {
    let mailbox_ids = mailbox_ids
        .into_iter()
        .map(|id| MailboxId::parse(id).map_err(|error| error.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    open_profile_store(Path::new(&database_path))?
        .save_mailbox_order_ids(&mailbox_ids)
        .map_err(|error| error.to_string())
}

/// Replaces the user-defined account order stored in the encrypted profile.
///
/// Accounts listed here come before unlisted ones everywhere accounts are
/// listed; the local area takes part under its own identifier.
///
/// # Errors
///
/// Returns an error when an identifier is invalid or duplicated, or the
/// encrypted preference cannot be committed.
pub fn save_account_order(database_path: String, account_ids: Vec<String>) -> Result<(), String> {
    let account_ids = account_ids
        .into_iter()
        .map(|id| AccountId::parse(id).map_err(|error| error.to_string()))
        .collect::<Result<Vec<_>, _>>()?;
    open_profile_store(Path::new(&database_path))?
        .save_account_order_ids(&account_ids)
        .map_err(|error| error.to_string())
}

/// Replaces the user's spaces in the encrypted profile.
///
/// # Errors
///
/// Returns a validation or storage error when a space is invalid or the list
/// cannot be committed.
pub fn save_spaces(database_path: String, spaces: Vec<SpaceDto>) -> Result<(), String> {
    let spaces = spaces
        .into_iter()
        .map(WorkspaceSpace::from)
        .collect::<Vec<_>>();
    open_profile_store(Path::new(&database_path))?
        .save_spaces(&spaces)
        .map_err(|error| error.to_string())
}

/// Persists which space the workspace shows; `None` shows every account.
///
/// # Errors
///
/// Returns a storage error when the preference cannot be committed.
pub fn save_active_space(database_path: String, space_id: Option<String>) -> Result<(), String> {
    open_profile_store(Path::new(&database_path))?
        .save_active_space_id(space_id.as_deref())
        .map_err(|error| error.to_string())
}

/// Persists the selected light or dark desktop color scheme in the encrypted
/// profile.
///
/// # Errors
///
/// Returns an error when the profile cannot be opened or updated.
pub fn save_dark_mode(database_path: String, enabled: bool) -> Result<(), String> {
    open_profile_store(Path::new(&database_path))?
        .save_dark_mode_enabled(enabled)
        .map_err(|error| error.to_string())
}

/// Persists the widths the user dragged the folder pane and the message
/// list to.
///
/// # Errors
///
/// Returns an encrypted-profile storage error.
pub fn save_pane_widths(
    database_path: String,
    folder_pane: u32,
    message_list: u32,
) -> Result<(), String> {
    let clamp = |width: u32| u16::try_from(width).unwrap_or(u16::MAX);
    open_profile_store(Path::new(&database_path))?
        .save_pane_widths(PaneWidths {
            folder_pane: clamp(folder_pane),
            message_list: clamp(message_list),
        })
        .map_err(|error| error.to_string())
}

/// The recipients of one sent mail, as stored with it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SentRecipientsDto {
    /// To, Cc and Bcc recipients, comma separated.
    pub recipients: String,
    /// When the mail was sent, in Unix milliseconds.
    pub sent_at_ms: i64,
}

/// Loads the addresses the composer suggests; `None` until the client saved
/// them the first time.
///
/// # Errors
///
/// Returns an encrypted-profile storage error.
pub fn load_recipient_suggestions(database_path: String) -> Result<Option<String>, String> {
    open_profile_store(Path::new(&database_path))?
        .recipient_suggestions()
        .map_err(|error| error.to_string())
}

/// Replaces the addresses the composer suggests.
///
/// # Errors
///
/// Returns an error when the value is too long or cannot be committed.
pub fn save_recipient_suggestions(database_path: String, value: String) -> Result<(), String> {
    open_profile_store(Path::new(&database_path))?
        .save_recipient_suggestions(&value)
        .map_err(|error| error.to_string())
}

/// The recipients of the newest `limit` mails in sent folders, newest first,
/// to start the composer's suggestions from.
///
/// # Errors
///
/// Returns an encrypted-profile storage error.
pub fn load_sent_recipients(
    database_path: String,
    limit: u32,
) -> Result<Vec<SentRecipientsDto>, String> {
    let sent = open_profile_store(Path::new(&database_path))?
        .sent_recipient_lists(limit)
        .map_err(|error| error.to_string())?;
    Ok(sent
        .into_iter()
        .map(|sent| SentRecipientsDto {
            recipients: sent.recipients,
            sent_at_ms: sent.sent_at_ms,
        })
        .collect())
}

/// Creates or updates a local calendar event.
///
/// # Errors
///
/// Returns a validation or storage error when the event cannot be committed.
pub fn save_local_calendar_event(
    database_path: String,
    input: LocalCalendarEventInput,
) -> Result<(), String> {
    if input.ends_at_ms <= input.starts_at_ms {
        return Err("calendar event must end after it starts".into());
    }
    if input
        .reminder_minutes_before
        .is_some_and(|minutes| minutes > MAX_REMINDER_MINUTES)
    {
        return Err(format!(
            "reminder may be at most {MAX_REMINDER_MINUTES} minutes before the start"
        ));
    }
    let id = WorkspaceItemId::parse(input.id).map_err(|error| error.to_string())?;
    let recurrence = input.recurrence.map(recurrence_from_dto).transpose()?;
    for date in &input.exception_dates {
        if !is_iso_calendar_date(date) {
            return Err("exception dates must be ISO 8601 calendar dates (YYYY-MM-DD)".into());
        }
    }
    let mut store = open_profile_store(database_path)?;
    let existing = store
        .find_calendar_event(&id)
        .map_err(|error| error.to_string())?;
    let sync = next_sync_metadata(
        &mut store,
        existing.as_ref().map(|event| event.sync.clone()),
        input.collection_id,
    )?;
    let mut event = CalendarEvent {
        id,
        title: validated_text(input.title, "calendar title", 200)?,
        starts_at_ms: input.starts_at_ms,
        ends_at_ms: input.ends_at_ms,
        all_day: input.all_day,
        location: optional_text(input.location, "location", 500)?,
        description: optional_text(input.description, "description", MAX_NOTES_LENGTH)?,
        reminder_minutes_before: input.reminder_minutes_before,
        reminder_dismissed_through_ms: input.reminder_dismissed_through_ms,
        recurrence,
        exception_dates: input.exception_dates,
        sync,
    };
    if let Some(previous) = &existing {
        let reminder_only = CalendarEvent {
            reminder_dismissed_through_ms: previous.reminder_dismissed_through_ms,
            sync: previous.sync.clone(),
            ..event.clone()
        } == *previous
            && event.sync.collection_id == previous.sync.collection_id;
        if reminder_only && keeps_reminders_locally(&store, previous.sync.collection_id.as_ref())? {
            event.sync.dirty = previous.sync.dirty;
        }
    }
    store
        .save_calendar_event(&event)
        .map_err(|error| error.to_string())
}

/// Whether closing a reminder in `collection` is local state only.
///
/// Microsoft Graph keeps no record of reminders closed in MAICENTA, so such
/// a change has nothing to upload. Marking the record for upload anyway
/// sent the unchanged event back to Exchange, which often changes recurring
/// series on its own; the upload then failed its precondition and left a
/// "DAV conflict copy" behind for every closed reminder.
fn keeps_reminders_locally(
    store: &SqliteMailStore,
    collection: Option<&CollectionId>,
) -> Result<bool, String> {
    let Some(collection) = collection else {
        return Ok(false);
    };
    let Some(account_id) = store
        .list_dav_collections()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|candidate| &candidate.id == collection)
        .map(|candidate| candidate.account_id)
    else {
        return Ok(false);
    };
    Ok(store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .iter()
        .any(|account| {
            account.id == account_id && account.provider == MailProvider::MicrosoftGraph
        }))
}

fn recurrence_from_dto(dto: RecurrenceDto) -> Result<Recurrence, String> {
    let frequency = match dto.frequency.as_str() {
        "daily" => RecurrenceFrequency::Daily,
        "weekly" => RecurrenceFrequency::Weekly,
        "monthly" => RecurrenceFrequency::Monthly,
        "yearly" => RecurrenceFrequency::Yearly,
        other => return Err(format!("unknown recurrence frequency {other}")),
    };
    if dto.interval == 0 || dto.interval > 999 {
        return Err("recurrence interval must be between 1 and 999".into());
    }
    if dto.weekdays.iter().any(|day| !(1..=7).contains(day)) {
        return Err("recurrence weekdays must be ISO weekdays 1 to 7".into());
    }
    if dto.count.is_some_and(|count| count == 0) {
        return Err("recurrence count must be at least 1".into());
    }
    let mut weekdays = dto.weekdays;
    weekdays.sort_unstable();
    weekdays.dedup();
    Ok(Recurrence {
        frequency,
        interval: dto.interval,
        weekdays,
        until_ms: dto.until_ms,
        count: dto.count,
    })
}

fn recurrence_dto(recurrence: Recurrence) -> RecurrenceDto {
    RecurrenceDto {
        frequency: match recurrence.frequency {
            RecurrenceFrequency::Daily => "daily",
            RecurrenceFrequency::Weekly => "weekly",
            RecurrenceFrequency::Monthly => "monthly",
            RecurrenceFrequency::Yearly => "yearly",
        }
        .to_owned(),
        interval: recurrence.interval,
        weekdays: recurrence.weekdays,
        until_ms: recurrence.until_ms,
        count: recurrence.count,
    }
}

/// Synchronization metadata for a record the user just saved: it keeps its
/// server identity while it stays in the same collection and is marked for
/// upload. Moving it to another collection schedules the deletion of the old
/// server copy and lets the next synchronization create a fresh one.
fn next_sync_metadata(
    store: &mut SqliteMailStore,
    existing: Option<SyncMetadata>,
    collection_id: Option<String>,
) -> Result<SyncMetadata, String> {
    let collection_id = collection_id
        .map(CollectionId::parse)
        .transpose()
        .map_err(|error| error.to_string())?;
    if let Some(collection_id) = &collection_id {
        let known = store
            .list_dav_collections()
            .map_err(|error| error.to_string())?
            .iter()
            .any(|collection| &collection.id == collection_id);
        if !known {
            return Err("unknown calendar, task list, or address book".into());
        }
    }
    let Some(existing) = existing else {
        return Ok(SyncMetadata {
            collection_id,
            uid: None,
            remote_href: None,
            etag: None,
            dirty: true,
        });
    };
    if existing.collection_id == collection_id {
        return Ok(SyncMetadata {
            dirty: true,
            ..existing
        });
    }
    if let (Some(previous_collection), Some(href)) = (existing.collection_id, existing.remote_href)
    {
        store
            .record_remote_deletion(&RemoteDeletion {
                collection_id: previous_collection,
                href,
                etag: existing.etag,
            })
            .map_err(|error| error.to_string())?;
    }
    Ok(SyncMetadata {
        collection_id,
        uid: None,
        remote_href: None,
        etag: None,
        dirty: true,
    })
}

/// Removes a local calendar event.
///
/// # Errors
///
/// Returns an error when the identifier is invalid or unknown, or the change
/// cannot be committed.
pub fn delete_local_calendar_event(database_path: String, event_id: String) -> Result<(), String> {
    let event_id = WorkspaceItemId::parse(event_id).map_err(|error| error.to_string())?;
    open_profile_store(database_path)?
        .delete_calendar_event(&event_id)
        .map_err(|error| error.to_string())
}

/// Creates or updates a local task.
///
/// # Errors
///
/// Returns a validation or storage error when the task cannot be committed.
pub fn save_local_task(database_path: String, input: LocalTaskInput) -> Result<(), String> {
    if let (Some(starts_at_ms), Some(due_at_ms)) = (input.starts_at_ms, input.due_at_ms) {
        if due_at_ms < starts_at_ms {
            return Err("task must not be due before it starts".into());
        }
    }
    let id = WorkspaceItemId::parse(input.id).map_err(|error| error.to_string())?;
    let mut store = open_profile_store(database_path)?;
    let existing = store.find_task(&id).map_err(|error| error.to_string())?;
    let sync = next_sync_metadata(
        &mut store,
        existing.as_ref().map(|task| task.sync.clone()),
        input.collection_id,
    )?;
    let categories = validated_categories(&input.categories)?;
    // Categories of a server copy that are still unknown stay unknown until
    // the user sets some; writing none would delete those on the server.
    let categories = if categories.is_empty()
        && existing
            .as_ref()
            .is_some_and(|task| task.categories.is_none())
    {
        None
    } else {
        Some(categories)
    };
    let mut task = TaskItem {
        id,
        title: validated_text(input.title, "task title", 200)?,
        description: optional_text(input.description, "description", MAX_NOTES_LENGTH)?,
        starts_at_ms: input.starts_at_ms,
        due_at_ms: input.due_at_ms,
        status: parse_task_status(&input.status)?,
        priority: parse_task_priority(&input.priority)?,
        reminder_at_ms: input.reminder_at_ms,
        reminder_dismissed: input.reminder_dismissed,
        completed_at_ms: input.completed_at_ms,
        categories,
        sync,
    };
    if let Some(previous) = &existing {
        let reminder_only = TaskItem {
            reminder_dismissed: previous.reminder_dismissed,
            sync: previous.sync.clone(),
            ..task.clone()
        } == *previous
            && task.sync.collection_id == previous.sync.collection_id;
        if reminder_only && keeps_reminders_locally(&store, previous.sync.collection_id.as_ref())? {
            task.sync.dirty = previous.sync.dirty;
        }
    }
    store.save_task(&task).map_err(|error| error.to_string())
}

/// Removes a local task.
///
/// # Errors
///
/// Returns an error when the identifier is invalid or unknown, or the change
/// cannot be committed.
pub fn delete_local_task(database_path: String, task_id: String) -> Result<(), String> {
    let task_id = WorkspaceItemId::parse(task_id).map_err(|error| error.to_string())?;
    open_profile_store(database_path)?
        .delete_task(&task_id)
        .map_err(|error| error.to_string())
}

/// Creates or updates a local contact with all its details.
///
/// # Errors
///
/// Returns a validation or storage error when the contact cannot be committed.
pub fn save_local_contact(database_path: String, input: LocalContactInput) -> Result<(), String> {
    if input.emails.len() > MAX_CONTACT_DETAILS
        || input.phones.len() > MAX_CONTACT_DETAILS
        || input.addresses.len() > MAX_CONTACT_DETAILS
    {
        return Err(format!(
            "a contact may hold at most {MAX_CONTACT_DETAILS} entries per detail kind"
        ));
    }
    let emails = input
        .emails
        .into_iter()
        .filter(|email| !email.address.trim().is_empty())
        .map(|email| {
            Ok(ContactEmail {
                label: parse_contact_label(&email.label)?,
                address: MailAddress::new(email.address.trim(), None)
                    .map_err(|error| error.to_string())?,
            })
        })
        .collect::<Result<Vec<_>, String>>()?;
    let phones = input
        .phones
        .into_iter()
        .filter(|phone| !phone.number.trim().is_empty())
        .map(|phone| {
            Ok(ContactPhone {
                label: parse_contact_label(&phone.label)?,
                number: validated_text(phone.number, "phone number", 60)?,
            })
        })
        .collect::<Result<Vec<_>, String>>()?;
    let addresses = input
        .addresses
        .into_iter()
        .map(|address| {
            Ok(PostalAddress {
                label: parse_contact_label(&address.label)?,
                street: bounded_line(address.street, "street", 200)?,
                postal_code: bounded_line(address.postal_code, "postal code", 40)?,
                city: bounded_line(address.city, "city", 200)?,
                country: bounded_line(address.country, "country", 200)?,
            })
        })
        .filter(|address| {
            address.as_ref().is_ok_and(|address: &PostalAddress| {
                !(address.street.is_empty()
                    && address.postal_code.is_empty()
                    && address.city.is_empty()
                    && address.country.is_empty())
            }) || address.is_err()
        })
        .collect::<Result<Vec<_>, String>>()?;
    let birthday = optional_text(input.birthday, "birthday", 10)?;
    if let Some(birthday) = &birthday {
        if !is_iso_calendar_date(birthday) {
            return Err("birthday must be an ISO 8601 calendar date (YYYY-MM-DD)".into());
        }
    }
    let id = WorkspaceItemId::parse(input.id).map_err(|error| error.to_string())?;
    let mut store = open_profile_store(database_path)?;
    let existing = store
        .find_contact(&id)
        .map_err(|error| error.to_string())?
        .map(|contact| contact.sync);
    let sync = next_sync_metadata(&mut store, existing, input.collection_id)?;
    let contact = Contact {
        id,
        name: validated_text(input.name, "contact name", 200)?,
        company: optional_text(input.company, "company", 200)?,
        job_title: optional_text(input.job_title, "job title", 200)?,
        emails,
        phones,
        addresses,
        birthday,
        website: optional_text(input.website, "website", 500)?,
        notes: optional_text(input.notes, "notes", MAX_NOTES_LENGTH)?,
        sync,
    };
    store
        .save_contact(&contact)
        .map_err(|error| error.to_string())
}

/// Removes a local contact and all its details.
///
/// # Errors
///
/// Returns an error when the identifier is invalid or unknown, or the change
/// cannot be committed.
pub fn delete_local_contact(database_path: String, contact_id: String) -> Result<(), String> {
    let contact_id = WorkspaceItemId::parse(contact_id).map_err(|error| error.to_string())?;
    open_profile_store(database_path)?
        .delete_contact(&contact_id)
        .map_err(|error| error.to_string())
}

fn dav_account_from_input(input: DavAccountInput) -> Result<DavAccount, String> {
    let server_url = validated_text(input.server_url, "server URL", 500)?;
    let username = validated_text(input.username, "user name", 200)?;
    // Validates scheme and host the same way the connector will.
    DavClient::new(&server_url, &username, "x").map_err(|error| error.to_string())?;
    Ok(DavAccount {
        id: AccountId::parse(input.id).map_err(|error| error.to_string())?,
        display_name: validated_text(input.display_name, "account name", 200)?,
        server_url,
        username,
        last_sync_at_ms: None,
    })
}

fn discovered_collection_dto(collection: DiscoveredCollection) -> DiscoveredCollectionDto {
    DiscoveredCollectionDto {
        kind: match collection.kind {
            CollectionKind::Calendar => "calendar",
            CollectionKind::TaskList => "task_list",
            CollectionKind::AddressBook => "address_book",
        }
        .to_owned(),
        href: collection.href,
        display_name: collection.display_name,
    }
}

/// Connects to a CalDAV/CardDAV server and lists the calendars and address
/// books the credentials can reach, without storing anything.
///
/// # Errors
///
/// Returns a validation, connection, or authentication error.
pub async fn test_dav_account_connection(
    input: DavAccountInput,
    password: String,
) -> Result<Vec<DiscoveredCollectionDto>, String> {
    let account = dav_account_from_input(input)?;
    if password.is_empty() {
        return Err("a password is required".into());
    }
    let client = DavClient::new(&account.server_url, &account.username, &password)
        .map_err(|error| error.to_string())?;
    let discovered = client.discover().await.map_err(|error| error.to_string())?;
    Ok(discovered
        .into_iter()
        .map(discovered_collection_dto)
        .collect())
}

/// Saves a CalDAV/CardDAV account, stores its password in the encrypted
/// profile, and records the collections found on the server so they show
/// up immediately. An empty password keeps the stored one when editing.
///
/// # Errors
///
/// Returns a validation, connection, authentication, or storage error.
pub async fn save_dav_account(
    database_path: String,
    input: DavAccountInput,
    password: String,
) -> Result<(), String> {
    let mut account = dav_account_from_input(input)?;
    let mut store = open_profile_store(&database_path)?;
    let existing = store
        .list_dav_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|known| known.id == account.id);
    let password = if password.is_empty() {
        store
            .dav_secret(&account.id, ACCOUNT_PASSWORD_KEY)
            .map_err(|error| error.to_string())?
            .ok_or_else(|| "a password is required".to_owned())?
    } else {
        password
    };
    let client = DavClient::new(&account.server_url, &account.username, &password)
        .map_err(|error| error.to_string())?;
    let discovered = client.discover().await.map_err(|error| error.to_string())?;
    account.last_sync_at_ms = existing.and_then(|known| known.last_sync_at_ms);
    store
        .save_dav_account(&account)
        .map_err(|error| error.to_string())?;
    store
        .set_dav_secret(&account.id, ACCOUNT_PASSWORD_KEY, &password)
        .map_err(|error| error.to_string())?;
    dav_sync::reconcile_collections(&mut store, &account.id, &discovered)
        .map_err(|error| error.to_string())?;
    Ok(())
}

/// Removes a CalDAV/CardDAV account together with its collections, their
/// synchronized records, and the stored password. The server is not
/// touched.
///
/// # Errors
///
/// Returns an error when the account is unknown or cannot be removed.
pub fn delete_dav_account(database_path: String, account_id: String) -> Result<(), String> {
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    open_profile_store(database_path)?
        .delete_dav_account(&account_id)
        .map_err(|error| error.to_string())
}

/// Switches one calendar, task list, or address book on or off. A switched
/// off collection keeps its records but is neither shown nor synchronized.
///
/// # Errors
///
/// Returns an error when the collection is unknown or cannot be updated.
pub fn save_collection_enabled(
    database_path: String,
    collection_id: String,
    enabled: bool,
) -> Result<(), String> {
    let collection_id = CollectionId::parse(collection_id).map_err(|error| error.to_string())?;
    let mut store = open_profile_store(database_path)?;
    let mut collection = store
        .list_dav_collections()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|collection| collection.id == collection_id)
        .ok_or_else(|| "unknown collection".to_owned())?;
    collection.enabled = enabled;
    store
        .save_dav_collection(&collection)
        .map_err(|error| error.to_string())
}

/// Synchronizes every CalDAV/CardDAV account in both directions and
/// returns the refreshed workspace. Problems with single accounts or
/// records become warnings; the pass continues with the next account.
///
/// # Errors
///
/// Returns an error when the profile cannot be opened.
pub async fn synchronize_dav_accounts(database_path: String) -> Result<DavSyncDto, String> {
    let mut store = open_profile_store(&database_path)?;
    let accounts = store
        .list_dav_accounts()
        .map_err(|error| error.to_string())?;
    let mut uploaded = 0_u32;
    let mut downloaded = 0_u32;
    let mut removed = 0_u32;
    let mut warnings = Vec::new();
    for account in accounts {
        if SYNCHRONIZATION_STOP_REQUESTED.load(Ordering::SeqCst) {
            break;
        }
        let password = match store.dav_secret(&account.id, ACCOUNT_PASSWORD_KEY) {
            Ok(Some(password)) => password,
            Ok(None) => {
                warnings.push(localized(
                    format!("{}: kein Passwort hinterlegt.", account.display_name),
                    format!("{}: no password saved.", account.display_name),
                ));
                continue;
            }
            Err(error) => {
                warnings.push(format!("{}: {error}", account.display_name));
                continue;
            }
        };
        match dav_sync::synchronize_account(&mut store, &account, &password).await {
            Ok(report) => {
                for collection in &report.collections {
                    uploaded = uploaded.saturating_add(collection.uploaded);
                    downloaded = downloaded.saturating_add(collection.downloaded);
                    removed = removed
                        .saturating_add(collection.removed_locally)
                        .saturating_add(collection.removed_remotely);
                }
                warnings.extend(report.warnings);
            }
            Err(error) => warnings.push(format!("{}: {error}", account.display_name)),
        }
    }
    // Microsoft accounts bring their calendars, contacts, and To Do lists.
    let graph_accounts: Vec<MailAccount> = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|account| account.provider == MailProvider::MicrosoftGraph)
        .collect();
    for account in graph_accounts {
        if SYNCHRONIZATION_STOP_REQUESTED.load(Ordering::SeqCst) {
            break;
        }
        if !graph_calendar_access(&store, &account.id)? {
            continue;
        }
        match synchronize_graph_collections(&database_path, &mut store, &account.id).await {
            Ok(report) => {
                for collection in &report.collections {
                    uploaded = uploaded.saturating_add(collection.uploaded);
                    downloaded = downloaded.saturating_add(collection.downloaded);
                    removed = removed
                        .saturating_add(collection.removed_locally)
                        .saturating_add(collection.removed_remotely);
                }
                warnings.extend(
                    report
                        .warnings
                        .into_iter()
                        .map(|warning| format!("{}: {warning}", account.display_name)),
                );
            }
            Err(error) => warnings.push(format!("{}: {error}", account.display_name)),
        }
    }
    // Notices outlive failed discovery, missing credentials and removed
    // collections/accounts. Do not hide them behind a successful network pass.

    for warning in dav_sync::conflict_warnings(&store, None).map_err(|error| error.to_string())? {
        // Microsoft notices arrive prefixed with the account name.
        if !warnings.iter().any(|known| known.ends_with(&warning)) {
            warnings.push(warning);
        }
    }
    let snapshot = load_snapshot(&store)?;
    Ok(DavSyncDto {
        uploaded,
        downloaded,
        removed,
        warnings,
        snapshot,
    })
}

/// Whether a Microsoft account granted calendar, contact, and task access
/// when it signed in.
fn graph_calendar_access(store: &SqliteMailStore, account_id: &AccountId) -> Result<bool, String> {
    Ok(store
        .get(account_id, OAUTH_SCOPES_KEY)
        .map_err(|error| error.to_string())?
        .is_some_and(|scopes| graph_sync::grants_calendar_access(&scopes)))
}

/// Synchronizes the calendars, contacts, and To Do lists of a Microsoft
/// account. A rejected access token is refreshed once; a sign-in that still
/// fails is reported as [`REAUTHENTICATION_REQUIRED`].
async fn synchronize_graph_collections(
    database_path: &str,
    store: &mut SqliteMailStore,
    account_id: &AccountId,
) -> Result<dav_sync::SyncReport, String> {
    let path = Path::new(database_path);
    let sign_in_failed = |error: String| {
        if is_rejected_sign_in(&error) {
            reauthentication_required(account_id, &error)
        } else {
            error
        }
    };
    let token = |credential: StoredMailCredential| match credential {
        StoredMailCredential::OAuth2(token) => Ok(token),
        StoredMailCredential::Password(_) => {
            Err("a Microsoft account needs an OAuth sign-in".to_owned())
        }
    };
    let access_token = token(
        load_account_credential(path, account_id)
            .await
            .map_err(sign_in_failed)?,
    )?;
    match graph_sync::synchronize_account(store, account_id, &access_token).await {
        Err(GraphSyncError::Graph(GraphError::Unauthorized(_))) => {
            let fresh = token(
                load_account_credential_refreshing(path, account_id, true)
                    .await
                    .map_err(sign_in_failed)?,
            )?;
            graph_sync::synchronize_account(store, account_id, &fresh)
                .await
                .map_err(|error| match error {
                    GraphSyncError::Graph(GraphError::Unauthorized(detail)) => {
                        reauthentication_required(account_id, &detail)
                    }
                    other => other.to_string(),
                })
        }
        result => result.map_err(|error| error.to_string()),
    }
}

/// Saves account configuration and places its password inside the encrypted
/// profile vault.
///
/// # Errors
///
/// Returns a validation or encrypted-profile error. Passwords are never
/// included in workspace snapshots.
pub fn save_mail_account(
    database_path: String,
    input: MailAccountInput,
    password: String,
) -> Result<(), String> {
    let password = Zeroizing::new(password);
    let mut account = mail_account_from_input(input)?;
    if account.provider == MailProvider::MicrosoftGraph {
        return Err("a Microsoft Graph account requires OAuth 2.0 sign-in".into());
    }
    let mut store = open_profile_store(database_path)?;
    let existing = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|stored| stored.id == account.id);
    if let Some(existing) = &existing {
        account.last_sync_at_ms = existing.last_sync_at_ms;
    }
    if password.is_empty() && existing.is_none() {
        return Err("a password or app password is required for a new account".into());
    }
    store
        .save_mail_account(&account)
        .map_err(|error| error.to_string())?;
    if !password.is_empty() {
        store
            .set(&account.id, ACCOUNT_PASSWORD_KEY, password.as_str())
            .map_err(|error| error.to_string())?;
        remove_oauth_secrets(&mut store, &account.id)?;
    }
    Ok(())
}

/// Replaces the send-as aliases of an existing account and returns the
/// normalized list as stored.
///
/// Aliases are plain configuration, so this works for password and OAuth
/// accounts alike without touching credentials. The provider decides whether
/// it accepts mail from an alias; a rejected alias surfaces as a send error.
///
/// # Errors
///
/// Returns an error for an unknown account, a malformed alias, or a profile
/// storage failure.
pub fn save_mail_account_aliases(
    database_path: String,
    account_id: String,
    aliases: Vec<SenderAliasDto>,
) -> Result<Vec<SenderAliasDto>, String> {
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    let mut store = open_profile_store(database_path)?;
    let mut account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == account_id)
        .ok_or_else(|| "mail account not found".to_owned())?;
    account.aliases = sender_aliases_from_input(aliases, account.email.address())?;
    store
        .save_mail_account(&account)
        .map_err(|error| error.to_string())?;
    Ok(account
        .aliases
        .into_iter()
        .map(|alias| SenderAliasDto {
            address: alias.address().to_owned(),
            display_name: alias.display_name().map(str::to_owned),
        })
        .collect())
}

/// Saves an OAuth-backed IMAP/SMTP account and its refreshable token set in
/// the encrypted profile vault.
///
/// Native applications must use Authorization Code + PKCE. Only Google
/// desktop clients carry a client secret, which Google does not treat as
/// confidential for installed apps; it is stored with the tokens because
/// Google requires it for refreshes. The refresh token never crosses back
/// into Flutter snapshots.
pub fn save_oauth_mail_account(
    database_path: String,
    input: MailAccountInput,
    tokens: OAuthTokenInput,
) -> Result<(), String> {
    let access_token = Zeroizing::new(tokens.access_token);
    let refresh_token = Zeroizing::new(tokens.refresh_token);
    validate_oauth_token_input(
        &tokens.provider,
        &tokens.client_id,
        access_token.as_str(),
        refresh_token.as_str(),
        tokens.expires_at_ms,
        &tokens.token_endpoint,
        &tokens.scopes,
    )?;
    let mut account = mail_account_from_input(input)?;
    validate_oauth_provider_for_account(&account, &tokens.provider)?;
    let mut store = open_profile_store(database_path)?;
    if let Some(existing) = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|stored| stored.id == account.id)
    {
        account.last_sync_at_ms = existing.last_sync_at_ms;
    }
    store
        .save_mail_account(&account)
        .map_err(|error| error.to_string())?;
    for (key, value) in [
        (OAUTH_PROVIDER_KEY, tokens.provider.as_str()),
        (OAUTH_CLIENT_ID_KEY, tokens.client_id.as_str()),
        (OAUTH_ACCESS_TOKEN_KEY, access_token.as_str()),
        (OAUTH_REFRESH_TOKEN_KEY, refresh_token.as_str()),
        (OAUTH_TOKEN_ENDPOINT_KEY, tokens.token_endpoint.as_str()),
        (OAUTH_SCOPES_KEY, tokens.scopes.as_str()),
    ] {
        store
            .set(&account.id, key, value)
            .map_err(|error| error.to_string())?;
    }
    match tokens
        .client_secret
        .as_deref()
        .filter(|value| !value.is_empty())
    {
        Some(client_secret) => store.set(&account.id, OAUTH_CLIENT_SECRET_KEY, client_secret),
        None => store.remove(&account.id, OAUTH_CLIENT_SECRET_KEY),
    }
    .map_err(|error| error.to_string())?;
    store
        .set(
            &account.id,
            OAUTH_EXPIRES_AT_KEY,
            &tokens.expires_at_ms.to_string(),
        )
        .map_err(|error| error.to_string())?;
    store
        .remove(&account.id, ACCOUNT_PASSWORD_KEY)
        .map_err(|error| error.to_string())
}

fn validate_oauth_token_input(
    provider: &str,
    client_id: &str,
    access_token: &str,
    refresh_token: &str,
    expires_at_ms: i64,
    token_endpoint: &str,
    scopes: &str,
) -> Result<(), String> {
    if !matches!(
        provider,
        "google" | "microsoft365" | OAUTH_PROVIDER_MICROSOFT_GRAPH
    ) {
        return Err("OAuth provider must be google, microsoft365, or microsoft_graph".into());
    }
    if client_id.trim().is_empty()
        || access_token.is_empty()
        || refresh_token.is_empty()
        || scopes.trim().is_empty()
    {
        return Err("OAuth client ID, tokens, and scopes must not be empty".into());
    }
    validate_oauth_token_endpoint(token_endpoint)?;
    if expires_at_ms <= current_timestamp_ms()? {
        return Err("OAuth access token is already expired".into());
    }
    Ok(())
}

/// A Graph token has the `graph.microsoft.com` audience and cannot log in to
/// IMAP; an IMAP/SMTP token cannot call Graph. Reject mismatched pairs early
/// so a saved account never fails on every synchronization.
fn validate_oauth_provider_for_account(
    account: &MailAccount,
    oauth_provider: &str,
) -> Result<(), String> {
    match (account.provider, oauth_provider) {
        (MailProvider::MicrosoftGraph, OAUTH_PROVIDER_MICROSOFT_GRAPH)
        | (MailProvider::ImapSmtp, "google" | "microsoft365") => Ok(()),
        (MailProvider::MicrosoftGraph, _) => {
            Err("a Microsoft Graph account requires a microsoft_graph OAuth token set".into())
        }
        (MailProvider::ImapSmtp, _) => {
            Err("an IMAP/SMTP account cannot use a Microsoft Graph token set".into())
        }
    }
}

fn remove_oauth_secrets(store: &mut SqliteMailStore, account_id: &AccountId) -> Result<(), String> {
    for key in [
        OAUTH_PROVIDER_KEY,
        OAUTH_CLIENT_ID_KEY,
        OAUTH_CLIENT_SECRET_KEY,
        OAUTH_ACCESS_TOKEN_KEY,
        OAUTH_REFRESH_TOKEN_KEY,
        OAUTH_EXPIRES_AT_KEY,
        OAUTH_TOKEN_ENDPOINT_KEY,
        OAUTH_SCOPES_KEY,
    ] {
        store
            .remove(account_id, key)
            .map_err(|error| error.to_string())?;
    }
    Ok(())
}

/// Deletes an account, its cached mail, and its vault credential.
///
/// Calendar entries, tasks, contacts, and other accounts are not affected.
///
/// # Errors
///
/// Returns an account lookup or encrypted-profile storage error.
pub fn delete_mail_account(
    database_path: String,
    account_id: String,
) -> Result<WorkspaceSnapshot, String> {
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    let mut store = open_profile_store(&database_path)?;
    let account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == account_id)
        .ok_or_else(|| "mail account not found".to_owned())?;
    // One query instead of loading every cached message of the account: a
    // large mailbox otherwise keeps the removal running for a long time.
    let cached_attachments = store
        .list_account_attachments(&account.id)
        .map_err(|error| error.to_string())?;
    store
        .delete_mail_account(&account.id)
        .map_err(|error| error.to_string())?;
    remove_attachment_objects(Path::new(&database_path), &cached_attachments);
    load_snapshot(&store)
}

/// Tests IMAP login and SMTP submission connectivity without persisting the
/// supplied configuration or sending a message.
///
/// # Errors
///
/// Returns a validation, TLS, authentication, or protocol error.
pub async fn test_mail_account_connection(
    input: MailAccountInput,
    password: String,
) -> Result<(), String> {
    let password = Zeroizing::new(password);
    let account = mail_account_from_input(input)?;
    if account.provider == MailProvider::MicrosoftGraph {
        return Err("a Microsoft Graph account requires OAuth 2.0 sign-in".into());
    }
    test_account(&account, MailCredential::Password(password.as_str()))
        .await
        .map_err(|error| error.to_string())
}

/// Tests IMAP and SMTP with a short-lived OAuth access token without storing
/// either the configuration or token.
pub async fn test_oauth_mail_account_connection(
    input: MailAccountInput,
    access_token: String,
) -> Result<(), String> {
    let access_token = Zeroizing::new(access_token);
    if access_token.is_empty() {
        return Err("an OAuth access token is required".into());
    }
    let account = mail_account_from_input(input)?;
    match account.provider {
        MailProvider::ImapSmtp => test_account(
            &account,
            MailCredential::OAuth2AccessToken(access_token.as_str()),
        )
        .await
        .map_err(|error| error.to_string()),
        MailProvider::MicrosoftGraph => {
            maicenta_graph_connector::test_account(access_token.as_str())
                .await
                .map_err(|error| error.to_string())
        }
    }
}

/// Pushes queued draft creates, edits, and removals for one account without
/// running a full mailbox catalogue pass.
///
/// # Errors
///
/// Returns an account, credential, connection, protocol, or storage error.
pub async fn synchronize_mail_account_drafts(
    database_path: String,
    account_id: String,
) -> Result<DraftSyncDto, String> {
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    let store = open_profile_store(&database_path)?;
    let account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == account_id)
        .ok_or_else(|| "mail account not found".to_owned())?;
    drop(store);
    let (synchronized, warnings) =
        with_account_credential(Path::new(&database_path), &account.id, |credential| {
            let (database_path, account) = (&database_path, &account);
            async move { synchronize_pending_drafts(database_path, account, &credential).await }
        })
        .await?;
    let pending = open_profile_store(&database_path)?
        .pending_mail_mutation_count()
        .map_err(|error| error.to_string())?;
    Ok(DraftSyncDto {
        synchronized,
        pending,
        warnings,
    })
}

/// Hands queued changes to the servers, progressively catalogues compact
/// message metadata, synchronizes a bounded set of recent bodies for every
/// configured account, and returns a refreshed local snapshot. The inboxes
/// are left to [`check_new_mail`], which may run at the same time.
///
/// # Errors
///
/// Returns a credential, network, MIME, or storage error. Existing cached data
/// remains available when synchronization fails.
/// Set while a running synchronization should stop at its next safe point:
/// before the next account and, for IMAP, before the next mailbox. What a
/// pass has already fetched is still saved consistently.
static SYNCHRONIZATION_STOP_REQUESTED: AtomicBool = AtomicBool::new(false);

/// Sets the language of texts the core produces for the user, such as
/// synchronization warnings: `en` for English, anything else for German.
#[flutter_rust_bridge::frb(sync)]
pub fn set_ui_language(language_code: String) {
    maicenta_application::language::set_english(language_code == "en");
}

/// Asks a running mail, calendar, or contacts synchronization to stop at its
/// next safe point, for example before an account is removed.
#[flutter_rust_bridge::frb(sync)]
pub fn request_synchronization_stop() {
    SYNCHRONIZATION_STOP_REQUESTED.store(true, Ordering::SeqCst);
}

/// Clears an earlier stop request; called before a synchronization starts.
#[flutter_rust_bridge::frb(sync)]
pub fn reset_synchronization_stop() {
    SYNCHRONIZATION_STOP_REQUESTED.store(false, Ordering::SeqCst);
}

pub async fn synchronize_mail_accounts(database_path: String) -> Result<WorkspaceSnapshot, String> {
    synchronize_mail_accounts_until(&database_path, &SYNCHRONIZATION_STOP_REQUESTED).await
}

async fn synchronize_mail_accounts_until(
    database_path: &str,
    stop: &AtomicBool,
) -> Result<WorkspaceSnapshot, String> {
    let accounts = open_profile_store(database_path)?
        .list_mail_accounts()
        .map_err(|error| error.to_string())?;
    let mut sync_warnings = Vec::new();
    let mut catalog_messages_remaining = 0_u32;
    let mut mailboxes_remaining = 0_u32;
    let mut delta_mailboxes_synchronized = 0_u32;
    let mut full_mailboxes_reconciled = 0_u32;
    let mut qresync_mailboxes_synchronized = 0_u32;
    // All accounts at once: a slow or unreachable server holds up only its
    // own account.
    let reports = join_all(accounts.iter().map(|account| async move {
        if stop.load(Ordering::SeqCst) {
            return None;
        }
        let result = synchronize_account(database_path, account, MailboxScope::Others, stop).await;
        Some((account, result))
    }))
    .await;
    for (account, result) in reports.into_iter().flatten() {
        match result {
            Ok(report) => {
                catalog_messages_remaining =
                    catalog_messages_remaining.saturating_add(report.catalog_messages_remaining);
                mailboxes_remaining =
                    mailboxes_remaining.saturating_add(report.mailboxes_remaining);
                delta_mailboxes_synchronized = delta_mailboxes_synchronized
                    .saturating_add(report.delta_mailboxes_synchronized);
                full_mailboxes_reconciled =
                    full_mailboxes_reconciled.saturating_add(report.full_mailboxes_reconciled);
                qresync_mailboxes_synchronized = qresync_mailboxes_synchronized
                    .saturating_add(report.qresync_mailboxes_synchronized);
                sync_warnings.extend(
                    report
                        .warnings
                        .into_iter()
                        .map(|warning| format!("{}: {warning}", account.display_name)),
                );
            }
            Err(error) => sync_warnings.push(format!("{}: {error}", account.display_name)),
        }
    }
    let store = open_profile_store(database_path)?;
    let mut snapshot = load_snapshot(&store)?;
    snapshot.sync_warnings = sync_warnings;
    snapshot.catalog_messages_remaining = catalog_messages_remaining;
    snapshot.mailboxes_remaining = mailboxes_remaining;
    snapshot.delta_mailboxes_synchronized = delta_mailboxes_synchronized;
    snapshot.full_mailboxes_reconciled = full_mailboxes_reconciled;
    snapshot.qresync_mailboxes_synchronized = qresync_mailboxes_synchronized;
    Ok(snapshot)
}

/// What a check for new mail found.
pub struct NewMailDto {
    /// The refreshed profile; `None` when nothing changed.
    pub snapshot: Option<WorkspaceSnapshot>,
    /// Inbox messages still to be catalogued; check again while it shrinks.
    pub messages_remaining: u32,
    /// The account is new and only its folders were listed so far; check
    /// again right away.
    pub inbox_pending: bool,
    /// Mail rules changed mail, which the next synchronization hands to the
    /// server.
    pub changes_queued: bool,
    /// Why the check failed or was incomplete.
    pub warnings: Vec<String>,
}

/// The checks for new mail that run, by profile and account.
static INBOX_CHECKS: Mutex<Vec<(String, Arc<tokio::sync::Mutex<()>>)>> = Mutex::new(Vec::new());

fn inbox_check(database_path: &str, account_id: &AccountId) -> Arc<tokio::sync::Mutex<()>> {
    let key = format!("{database_path}\n{account_id}");
    let mut checks = INBOX_CHECKS
        .lock()
        .unwrap_or_else(std::sync::PoisonError::into_inner);
    if let Some((_, check)) = checks.iter().find(|(known, _)| *known == key) {
        return check.clone();
    }
    let check = Arc::new(tokio::sync::Mutex::new(()));
    checks.push((key, check.clone()));
    check
}

/// Synchronizes only the inbox of one account and runs the mail rules on
/// what arrived. It works on its own connection, so it may run while other
/// synchronizations and downloads are under way and does not wait for them.
///
/// # Errors
///
/// Returns a storage error when the profile cannot be read or the account is
/// unknown. Server failures are listed in `warnings`.
pub async fn check_new_mail(
    database_path: String,
    account_id: String,
) -> Result<NewMailDto, String> {
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    let check = inbox_check(&database_path, &account_id);
    let _running = check.lock().await;
    let account = open_profile_store(&database_path)?
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == account_id)
        .ok_or_else(|| "mail account not found".to_owned())?;
    // Short enough to always run to its end.
    let never = AtomicBool::new(false);
    let report =
        match synchronize_account(&database_path, &account, MailboxScope::Inbox, &never).await {
            Ok(report) => report,
            Err(error) => {
                return Ok(NewMailDto {
                    snapshot: None,
                    messages_remaining: 0,
                    inbox_pending: false,
                    changes_queued: false,
                    warnings: vec![format!("{}: {error}", account.display_name)],
                });
            }
        };
    let (changes_queued, rule_warnings) = apply_mail_rules(&database_path, &account).await;
    let snapshot = if report.changed || changes_queued || report.mailboxes_remaining > 0 {
        Some(load_snapshot(&open_profile_store(&database_path)?)?)
    } else {
        None
    };
    Ok(NewMailDto {
        snapshot,
        messages_remaining: report.catalog_messages_remaining,
        inbox_pending: report.mailboxes_remaining > 0,
        changes_queued,
        warnings: report
            .warnings
            .into_iter()
            .chain(rule_warnings)
            .map(|warning| format!("{}: {warning}", account.display_name))
            .collect(),
    })
}

/// Stores how much of an account's mail is kept for offline use. `period`
/// is one of `1m`, `3m`, `12m`, or `all`.
///
/// # Errors
///
/// Returns an error for an unknown account or period, or when the setting
/// cannot be saved.
pub fn save_offline_mail_policy(
    database_path: String,
    account_id: String,
    period: String,
    attachments: bool,
) -> Result<(), String> {
    let account_id = AccountId::parse(account_id).map_err(|error| error.to_string())?;
    let period = OfflineMailPeriod::parse(&period)
        .ok_or_else(|| format!("unknown offline period {period}"))?;
    open_profile_store(&database_path)?
        .save_offline_mail_policy(
            &account_id,
            OfflineMailPolicy {
                period,
                attachments,
            },
        )
        .map_err(|error| error.to_string())
}

/// Message texts one offline download call fetches per account at most.
const OFFLINE_BODY_BATCH: usize = 100;
/// Attachments one offline download call fetches per account at most.
const OFFLINE_ATTACHMENT_BATCH: usize = 10;
/// How long one offline download call spends on the texts, and then on the
/// attachments, of one account.
const OFFLINE_TIME_BUDGET: Duration = Duration::from_secs(8);

/// Attachments that could not be downloaded for offline use. They are not
/// tried again until the app restarts and stay available on demand.
static OFFLINE_ATTACHMENT_FAILURES: Mutex<Vec<AttachmentId>> = Mutex::new(Vec::new());

/// Downloads the next part of the mail that each account keeps for offline
/// use: first the texts of messages catalogued with their header only, then,
/// when the account's setting asks for it, their attachments. Newest mail
/// goes first. The work is bounded in time, so the app calls this again
/// while `offline_items_remaining` of the returned snapshot shrinks.
///
/// Accounts are handled one after another over a single connection each, so
/// a provider's limit on simultaneous connections is not strained.
///
/// # Errors
///
/// Returns a storage error when the profile cannot be read. Download
/// failures of an account are listed in `sync_warnings`; its remaining work
/// is then left out of the count, so the app does not keep retrying it.
pub async fn download_offline_mail(database_path: String) -> Result<WorkspaceSnapshot, String> {
    download_offline_mail_until(&database_path, &SYNCHRONIZATION_STOP_REQUESTED).await
}

async fn download_offline_mail_until(
    database_path: &str,
    stop: &AtomicBool,
) -> Result<WorkspaceSnapshot, String> {
    let store = open_profile_store(database_path)?;
    let accounts = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?;
    let policies = store
        .offline_mail_policies()
        .map_err(|error| error.to_string())?
        .into_iter()
        .collect::<HashMap<_, _>>();
    drop(store);
    let now = current_timestamp_ms()?;
    let mut warnings = Vec::new();
    let mut remaining = 0_usize;
    for account in &accounts {
        if stop.load(Ordering::SeqCst) {
            break;
        }
        let policy = policies.get(&account.id).copied().unwrap_or_default();
        let since = offline_since(policy.period, now);
        let downloaded = download_offline_bodies(database_path, account, since, stop).await;
        let downloaded = match downloaded {
            Ok(()) if policy.attachments && !stop.load(Ordering::SeqCst) => {
                download_offline_attachments(database_path, account, since, stop).await
            }
            result => result,
        };
        match downloaded {
            Ok(()) => {
                remaining = remaining.saturating_add(offline_items_remaining(
                    database_path,
                    account,
                    policy,
                    since,
                )?);
            }
            Err(error) => warnings.push(format!("{}: {error}", account.display_name)),
        }
    }
    let store = open_profile_store(database_path)?;
    let mut snapshot = load_snapshot(&store)?;
    snapshot.sync_warnings = warnings;
    snapshot.offline_items_remaining = u32::try_from(remaining).unwrap_or(u32::MAX);
    Ok(snapshot)
}

/// The oldest receive time a period covers; `None` covers every message.
fn offline_since(period: OfflineMailPeriod, now_ms: i64) -> Option<i64> {
    period
        .days()
        .map(|days| now_ms.saturating_sub(i64::from(days) * 24 * 60 * 60 * 1000))
}

fn offline_items_remaining(
    database_path: &str,
    account: &MailAccount,
    policy: OfflineMailPolicy,
    since: Option<i64>,
) -> Result<usize, String> {
    let store = open_profile_store(database_path)?;
    let bodies = store
        .offline_body_backlog(&account.id, since, 0)
        .map_err(|error| error.to_string())?
        .remaining;
    let attachments = if policy.attachments {
        store
            .offline_attachment_backlog(
                &account.id,
                since,
                MAX_ON_DEMAND_ATTACHMENT_BYTES as u64,
                &offline_attachment_failures(),
                0,
            )
            .map_err(|error| error.to_string())?
            .remaining
    } else {
        0
    };
    Ok(bodies.saturating_add(attachments))
}

fn offline_attachment_failures() -> Vec<AttachmentId> {
    OFFLINE_ATTACHMENT_FAILURES
        .lock()
        .map(|failures| failures.clone())
        .unwrap_or_default()
}

/// Downloads the texts of the newest header-only messages of an account.
async fn download_offline_bodies(
    database_path: &str,
    account: &MailAccount,
    since: Option<i64>,
    stop: &AtomicBool,
) -> Result<(), String> {
    let backlog = open_profile_store(database_path)?
        .offline_body_backlog(&account.id, since, OFFLINE_BODY_BATCH)
        .map_err(|error| error.to_string())?;
    download_message_texts(
        database_path,
        account,
        backlog.items,
        stop,
        OFFLINE_TIME_BUDGET,
    )
    .await
    .map(|_| ())
}

/// Downloads and stores the texts of header-only messages of one account, in
/// the given order, and returns how many were stored. Messages the server did
/// not return, or that could not be stored, are marked as requested, so they
/// do not hold up the rest; the regular synchronization retries or removes
/// them.
async fn download_message_texts(
    database_path: &str,
    account: &MailAccount,
    items: Vec<RemoteMessageMetadata>,
    stop: &AtomicBool,
    time_budget: Duration,
) -> Result<usize, String> {
    match account.provider {
        MailProvider::ImapSmtp => {
            download_imap_texts(database_path, account, items, stop, time_budget).await
        }
        MailProvider::MicrosoftGraph => {
            download_graph_texts(database_path, account, items, stop, time_budget).await
        }
    }
}

async fn download_graph_texts(
    database_path: &str,
    account: &MailAccount,
    items: Vec<RemoteMessageMetadata>,
    stop: &AtomicBool,
    time_budget: Duration,
) -> Result<usize, String> {
    let mut known = HashMap::new();
    let mut wanted = Vec::new();
    for metadata in items {
        let Some(id) = metadata.identity.provider_id().map(str::to_owned) else {
            continue;
        };
        wanted.push((metadata.remote_mailbox.clone(), id.clone()));
        known.insert(id, metadata);
    }
    if wanted.is_empty() {
        return Ok(0);
    }
    let wanted = &wanted;
    let downloaded = with_account_credential(
        Path::new(database_path),
        &account.id,
        |credential| async move {
            maicenta_graph_connector::download_message_bodies(
                credential.oauth_access_token()?,
                wanted,
                stop,
                time_budget,
            )
            .await
            .map_err(|error| error.to_string())
        },
    )
    .await?;
    let mut store = open_profile_store(database_path)?;
    let now = current_timestamp_ms()?;
    let mut warnings = Vec::new();
    let mut stored = 0;
    let mut settled = downloaded
        .missing
        .iter()
        .filter_map(|id| Some(known.get(id)?.message_id.clone()))
        .collect::<Vec<_>>();
    for remote in downloaded.messages {
        let Some(metadata) = known.get(&remote.id) else {
            continue;
        };
        // Removed while its text was on the way.
        if store.message_summary(&metadata.message_id).is_err() {
            continue;
        }
        let mut remote = CachedRemoteInput::from(remote);
        // A message moved on the server stays where it is known until the
        // next synchronization moves it.
        remote.remote_mailbox.clone_from(&metadata.remote_mailbox);
        let cached = cache_remote_message(
            database_path,
            account,
            remote,
            metadata.message_id.clone(),
            now,
            &mut store,
            &mut warnings,
        );
        if cached.is_err() {
            settled.push(metadata.message_id.clone());
        } else {
            stored += 1;
        }
    }
    store
        .mark_bodies_requested(&settled)
        .map_err(|error| error.to_string())?;
    Ok(stored)
}

async fn download_imap_texts(
    database_path: &str,
    account: &MailAccount,
    items: Vec<RemoteMessageMetadata>,
    stop: &AtomicBool,
    time_budget: Duration,
) -> Result<usize, String> {
    let mut local_keys = HashMap::<(String, u32, u32), MessageId>::new();
    let mut requests = Vec::<RemoteBodyRequest>::new();
    for metadata in items {
        let Some((uid_validity, uid)) = metadata.identity.imap_uid() else {
            continue;
        };
        // Folders keep the order of their newest message.
        match requests.iter_mut().find(|request| {
            request.remote_mailbox == metadata.remote_mailbox
                && request.uid_validity == uid_validity
        }) {
            Some(request) => request.uids.push(uid),
            None => requests.push(RemoteBodyRequest {
                remote_mailbox: metadata.remote_mailbox.clone(),
                uid_validity,
                uids: vec![uid],
            }),
        }
        local_keys.insert(
            (metadata.remote_mailbox, uid_validity, uid),
            metadata.message_id,
        );
    }
    if requests.is_empty() {
        return Ok(0);
    }
    let requests = &requests;
    let downloaded = with_account_credential(
        Path::new(database_path),
        &account.id,
        |credential| async move {
            download_message_bodies(
                account,
                credential.connector_credential(),
                requests,
                stop,
                time_budget,
            )
            .await
            .map_err(|error| error.to_string())
        },
    )
    .await?;
    let mut store = open_profile_store(database_path)?;
    let now = current_timestamp_ms()?;
    let mut warnings = Vec::new();
    let mut stored = 0;
    // Not returned or not storable: the regular synchronization retries or
    // removes them, so they do not hold up the rest.
    let mut settled = downloaded
        .missing
        .iter()
        .filter_map(|missing| {
            local_keys
                .get(&(
                    missing.remote_mailbox.clone(),
                    missing.uid_validity,
                    missing.uid,
                ))
                .cloned()
        })
        .collect::<Vec<_>>();
    for remote in downloaded.messages {
        let key = (
            remote.remote_mailbox.clone(),
            remote.uid_validity,
            remote.uid,
        );
        let Some(message_id) = local_keys.get(&key).cloned() else {
            continue;
        };
        // Removed while its text was on the way.
        if store.message_summary(&message_id).is_err() {
            continue;
        }
        let cached = cache_remote_message(
            database_path,
            account,
            CachedRemoteInput::from(remote),
            message_id.clone(),
            now,
            &mut store,
            &mut warnings,
        );
        if cached.is_err() {
            settled.push(message_id);
        } else {
            stored += 1;
        }
    }
    store
        .mark_bodies_requested(&settled)
        .map_err(|error| error.to_string())?;
    Ok(stored)
}

/// What a search on the mail servers added to the local search.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct ServerSearchReport {
    /// Matching messages whose text was downloaded, so the local search now
    /// finds them.
    pub downloaded: u32,
    /// Further matching messages whose text is still only on the server; a
    /// repeated server search downloads the next of them.
    pub remaining: u32,
    /// Accounts whose servers could not be searched, with the reason.
    pub warnings: Vec<String>,
}

/// How long the search of one account's folders may take.
const SERVER_SEARCH_TIME_BUDGET: Duration = Duration::from_secs(20);
/// How long downloading the texts of one account's hits may take.
const SERVER_SEARCH_DOWNLOAD_BUDGET: Duration = Duration::from_secs(15);
/// Texts of hits one server search downloads per account at most.
const SERVER_SEARCH_BODY_BATCH: usize = 50;

/// The stop signal of the running server search; a new search or
/// [`cancel_server_search`] sets it.
static SERVER_SEARCH_STOP: Mutex<Option<Arc<AtomicBool>>> = Mutex::new(None);

/// Searches the servers for mail whose text is not stored locally, because
/// it lies outside the period an account keeps offline, and downloads the
/// texts of the newest hits. Searching the profile again then finds them,
/// ranked like every other match; the server only narrows down which texts
/// are worth downloading.
///
/// Only searches that look at the text of messages need this: headers are
/// catalogued for all mail. `query`, `utc_offset_minutes` and `mailbox_ids`
/// mean the same as for [`search_profile_messages`]. A new server search
/// stops the one still running, which then reports what it got so far.
///
/// # Errors
///
/// Returns an error when the profile cannot be read. A server that cannot
/// be searched is listed in `warnings` instead.
pub async fn search_server_messages(
    database_path: String,
    query: String,
    utc_offset_minutes: i32,
    mailbox_ids: Vec<String>,
) -> Result<ServerSearchReport, String> {
    let stop = Arc::new(AtomicBool::new(false));
    if let Ok(mut running) = SERVER_SEARCH_STOP.lock()
        && let Some(previous) = running.replace(Arc::clone(&stop))
    {
        previous.store(true, Ordering::SeqCst);
    }
    let query = SearchQuery::parse(&query, utc_offset_minutes);
    search_server_messages_until(&database_path, &query, &mailbox_ids, &stop).await
}

/// Stops the running server search, for example when the search is cleared.
pub fn cancel_server_search() {
    if let Ok(mut running) = SERVER_SEARCH_STOP.lock()
        && let Some(previous) = running.take()
    {
        previous.store(true, Ordering::SeqCst);
    }
}

async fn search_server_messages_until(
    database_path: &str,
    query: &SearchQuery,
    mailbox_ids: &[String],
    stop: &AtomicBool,
) -> Result<ServerSearchReport, String> {
    let criteria = RemoteSearchCriteria {
        words: query.words(),
        from: query.from.clone(),
        to: query.to.clone(),
        subject: query.subject.clone(),
        body: query.body.clone(),
        since_ms: query.since_ms,
        before_ms: query.until_ms,
    };
    let mut report = ServerSearchReport::default();
    if !criteria.searches_text() {
        return Ok(report);
    }
    let accounts = open_profile_store(database_path)?
        .list_mail_accounts()
        .map_err(|error| error.to_string())?;
    let scope = mailbox_ids
        .iter()
        .map(String::as_str)
        .collect::<HashSet<_>>();
    for account in &accounts {
        if stop.load(Ordering::SeqCst) {
            break;
        }
        let searched = match account.provider {
            MailProvider::ImapSmtp => {
                search_account_server(database_path, account, &criteria, &scope, stop).await
            }
            MailProvider::MicrosoftGraph => {
                search_graph_account(database_path, account, &criteria, mailbox_ids, stop).await
            }
        };
        match searched {
            Ok((downloaded, remaining)) => {
                report.downloaded = report
                    .downloaded
                    .saturating_add(u32::try_from(downloaded).unwrap_or(u32::MAX));
                report.remaining = report
                    .remaining
                    .saturating_add(u32::try_from(remaining).unwrap_or(u32::MAX));
            }
            Err(error) => report
                .warnings
                .push(format!("{}: {error}", account.display_name)),
        }
    }
    Ok(report)
}

/// Like [`search_account_server`] for a Microsoft Graph account, whose whole
/// mailbox is searched at once; `scope` then narrows down the hits.
async fn search_graph_account(
    database_path: &str,
    account: &MailAccount,
    criteria: &RemoteSearchCriteria,
    scope: &[String],
    stop: &AtomicBool,
) -> Result<(usize, usize), String> {
    // Graph searches the entire account. Check the selected folders before
    // looking up credentials or sending the user's search terms, not just
    // when filtering the returned IDs.
    let has_scoped_headers = open_profile_store(database_path)?
        .has_header_only_provider_messages(&account.id, scope)
        .map_err(|error| error.to_string())?;
    if !has_scoped_headers || stop.load(Ordering::SeqCst) {
        return Ok((0, 0));
    }
    let hits = with_account_credential(
        Path::new(database_path),
        &account.id,
        |credential| async move {
            maicenta_graph_connector::search_messages(
                credential.oauth_access_token()?,
                criteria,
                stop,
                SERVER_SEARCH_TIME_BUDGET,
            )
            .await
            .map_err(|error| error.to_string())
        },
    )
    .await?;
    let matches = open_profile_store(database_path)?
        .header_only_provider_messages(&account.id, &hits, scope, SERVER_SEARCH_BODY_BATCH)
        .map_err(|error| error.to_string())?;
    if matches.items.is_empty() || stop.load(Ordering::SeqCst) {
        return Ok((0, matches.remaining));
    }
    let stored = download_message_texts(
        database_path,
        account,
        matches.items,
        stop,
        SERVER_SEARCH_DOWNLOAD_BUDGET,
    )
    .await?;
    let remaining = open_profile_store(database_path)?
        .header_only_provider_messages(&account.id, &hits, scope, 0)
        .map_err(|error| error.to_string())?
        .remaining;
    Ok((stored, remaining))
}

/// Searches one account's folders that hold header-only mail, within
/// `scope` when it is not empty, and downloads the texts of the newest hits.
/// Returns how many texts were stored and how many hits are left.
async fn search_account_server(
    database_path: &str,
    account: &MailAccount,
    criteria: &RemoteSearchCriteria,
    scope: &HashSet<&str>,
    stop: &AtomicBool,
) -> Result<(usize, usize), String> {
    let folders = open_profile_store(database_path)?
        .header_only_folders(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|folder| scope.is_empty() || scope.contains(folder.mailbox_id.as_str()))
        .map(|folder| RemoteSearchFolder {
            remote_mailbox: folder.remote_mailbox,
            uid_validity: folder.uid_validity,
        })
        .collect::<Vec<_>>();
    if folders.is_empty() {
        return Ok((0, 0));
    }
    let folders = &folders;
    let hits = with_account_credential(
        Path::new(database_path),
        &account.id,
        |credential| async move {
            search_remote_messages(
                account,
                credential.connector_credential(),
                folders,
                criteria,
                stop,
                SERVER_SEARCH_TIME_BUDGET,
            )
            .await
            .map_err(|error| error.to_string())
        },
    )
    .await?;
    let found = hits
        .into_iter()
        .map(|hits| RemoteUids {
            remote_mailbox: hits.remote_mailbox,
            uid_validity: hits.uid_validity,
            uids: hits.uids,
        })
        .collect::<Vec<_>>();
    let matches = open_profile_store(database_path)?
        .header_only_messages(&account.id, &found, SERVER_SEARCH_BODY_BATCH)
        .map_err(|error| error.to_string())?;
    if matches.items.is_empty() || stop.load(Ordering::SeqCst) {
        return Ok((0, matches.remaining));
    }
    let stored = download_message_texts(
        database_path,
        account,
        matches.items,
        stop,
        SERVER_SEARCH_DOWNLOAD_BUDGET,
    )
    .await?;
    // Texts left out when time ran out still count as remaining.
    let remaining = open_profile_store(database_path)?
        .header_only_messages(&account.id, &found, 0)
        .map_err(|error| error.to_string())?
        .remaining;
    Ok((stored, remaining))
}

/// Downloads attachments that are only on the server and keeps them as
/// encrypted local objects.
async fn download_offline_attachments(
    database_path: &str,
    account: &MailAccount,
    since: Option<i64>,
    stop: &AtomicBool,
) -> Result<(), String> {
    let backlog = open_profile_store(database_path)?
        .offline_attachment_backlog(
            &account.id,
            since,
            MAX_ON_DEMAND_ATTACHMENT_BYTES as u64,
            &offline_attachment_failures(),
            OFFLINE_ATTACHMENT_BATCH,
        )
        .map_err(|error| error.to_string())?;
    store_server_attachments(database_path, account, &backlog.items, stop).await
}

/// Downloads the given server attachments and keeps them as encrypted local
/// objects. An attachment that cannot be fetched stays on the server.
async fn store_server_attachments(
    database_path: &str,
    account: &MailAccount,
    items: &[OfflineAttachment],
    stop: &AtomicBool,
) -> Result<(), String> {
    if items.is_empty() {
        return Ok(());
    }
    let results = with_account_credential(
        Path::new(database_path),
        &account.id,
        |credential| async move {
            match account.provider {
                MailProvider::ImapSmtp => {
                    download_imap_attachments(account, &credential, items, stop).await
                }
                MailProvider::MicrosoftGraph => {
                    download_graph_attachments(&credential, items, stop).await
                }
            }
        },
    )
    .await?;
    let mut store = open_profile_store(database_path)?;
    for (index, result) in results {
        let item = &items[index];
        let attachment = &item.attachment;
        let decoded = result.and_then(|encoded| {
            let encoding = attachment.transfer_encoding.as_deref().unwrap_or("binary");
            decode_attachment_part(&encoded, encoding, MAX_ON_DEMAND_ATTACHMENT_BYTES)
                .map_err(|_| AttachmentFailure::Permanent)
        });
        match decoded {
            Ok(body) => {
                store_offline_attachment(Path::new(database_path), &mut store, attachment, &body)?;
            }
            Err(AttachmentFailure::Permanent) => {
                if let Ok(mut failures) = OFFLINE_ATTACHMENT_FAILURES.lock() {
                    failures.push(attachment.id.clone());
                }
            }
            Err(AttachmentFailure::Transient) => {}
        }
    }
    Ok(())
}

/// Why one attachment was not downloaded.
enum AttachmentFailure {
    /// The connection broke; the next call tries again.
    Transient,
    /// The attachment itself cannot be fetched or decoded.
    Permanent,
}

impl AttachmentFailure {
    fn from_connector(error: ConnectorError) -> Self {
        match error {
            ConnectorError::Connection(_) => Self::Transient,
            _ => Self::Permanent,
        }
    }
}

type AttachmentDownloads = Vec<(usize, Result<Vec<u8>, AttachmentFailure>)>;

async fn download_imap_attachments(
    account: &MailAccount,
    credential: &StoredMailCredential,
    items: &[OfflineAttachment],
    stop: &AtomicBool,
) -> Result<AttachmentDownloads, String> {
    let mut indexes = Vec::new();
    let mut requests = Vec::new();
    for (index, item) in items.iter().enumerate() {
        let (Some((uid_validity, uid)), Some(section)) = (
            item.remote.identity.imap_uid(),
            item.attachment.remote_section.clone(),
        ) else {
            continue;
        };
        indexes.push(index);
        requests.push(RemoteAttachmentRequest {
            remote_mailbox: item.remote.remote_mailbox.clone(),
            uid_validity,
            uid,
            section,
        });
    }
    let results = download_attachment_parts(
        account,
        credential.connector_credential(),
        &requests,
        stop,
        OFFLINE_TIME_BUDGET,
    )
    .await
    .map_err(|error| error.to_string())?;
    Ok(results
        .into_iter()
        .map(|(request, result)| {
            (
                indexes[request],
                result.map_err(AttachmentFailure::from_connector),
            )
        })
        .collect())
}

async fn download_graph_attachments(
    credential: &StoredMailCredential,
    items: &[OfflineAttachment],
    stop: &AtomicBool,
) -> Result<AttachmentDownloads, String> {
    let access_token = credential.oauth_access_token()?;
    let started = std::time::Instant::now();
    let mut results = Vec::new();
    for (index, item) in items.iter().enumerate() {
        if stop.load(Ordering::SeqCst) || started.elapsed() >= OFFLINE_TIME_BUDGET {
            break;
        }
        let (Some(message_id), Some(section)) = (
            item.remote.identity.provider_id(),
            item.attachment.remote_section.as_deref(),
        ) else {
            continue;
        };
        let result = maicenta_graph_connector::download_attachment(
            access_token,
            message_id,
            section,
            MAX_ON_DEMAND_ATTACHMENT_BYTES,
        )
        .await;
        match result {
            // A rejected token is handed back, so it can be refreshed.
            Err(error @ ConnectorError::Authentication(_)) if results.is_empty() => {
                return Err(error.to_string());
            }
            Err(ConnectorError::Connection(_)) => {
                results.push((index, Err(AttachmentFailure::Transient)));
                break;
            }
            result => results.push((index, result.map_err(AttachmentFailure::from_connector))),
        }
    }
    Ok(results)
}

/// Saves a downloaded attachment as an encrypted object and records it.
fn store_offline_attachment(
    database_path: &Path,
    store: &mut SqliteMailStore,
    attachment: &MessageAttachment,
    body: &[u8],
) -> Result<(), String> {
    let object_key = format!("attachments/{}.bin", attachment.id);
    let path = attachment_object_path(database_path, &object_key)?;
    profile_vault(database_path)?
        .write_object(&path, &object_key, body)
        .map_err(|error| error.to_string())?;
    let size_bytes = u64::try_from(body.len()).map_err(|error| error.to_string())?;
    match store.store_attachment_object(&attachment.id, &object_key, size_bytes) {
        Ok(true) => Ok(()),
        // The message changed or went away while downloading.
        Ok(false) => {
            let _ = fs::remove_file(&path);
            Ok(())
        }
        Err(error) => {
            let _ = fs::remove_file(&path);
            Err(error.to_string())
        }
    }
}

/// Runs the account's rules over newly arrived inbox mail. When they moved
/// or marked mail, a second pass hands those changes to the server right
/// away instead of with the next synchronization.
async fn apply_mail_rules(database_path: &str, account: &MailAccount) -> (bool, Vec<String>) {
    let run = match super::mail_rules::run_rules_on_new_mail(database_path, account).await {
        Ok(run) => run,
        Err(error) => {
            let warning = localized(format!("Regeln: {error}"), format!("Rules: {error}"));
            return (false, vec![warning]);
        }
    };
    (run.changed > 0, run.warnings)
}

/// Sends a multipart HTML message with a plain-text alternative and validated
/// user-selected attachments through one configured SMTP account.
///
/// # Errors
///
/// Returns an account lookup, credential, address, connection, or SMTP error.
pub async fn send_account_message(
    database_path: String,
    input: OutgoingMessageInput,
) -> Result<SentMessageDto, String> {
    if input.plain_text.len() > 1_000_000 || input.html_text.len() > 2_000_000 {
        return Err("message body exceeds the supported size".into());
    }
    let images = inline_image_attachments(input.inline_images)?;
    let content_ids = images
        .iter()
        .filter_map(|image| image.content_id.as_deref())
        .collect::<Vec<_>>();
    let sanitized_html = sanitize_composed_html_with_images(&input.html_text, &content_ids);
    let database_path = PathBuf::from(database_path);
    let store = open_profile_store(&database_path)?;
    let mut attachments =
        load_stored_outgoing_attachments(&store, &database_path, &input.stored_attachment_ids)?;
    attachments.extend(load_outgoing_attachments(&input.attachment_paths)?);
    validate_outgoing_attachment_set(&attachments)?;
    attachments.extend(images);
    validate_outgoing_byte_total(&attachments)?;
    let account_id = AccountId::parse(input.account_id).map_err(|error| error.to_string())?;
    let account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == account_id)
        .ok_or_else(|| "mail account not found".to_owned())?;
    let original = input
        .answers
        .as_ref()
        .map(|answer| -> Result<_, String> {
            let message_id =
                MessageId::parse(answer.message_id.clone()).map_err(|error| error.to_string())?;
            let threading = store
                .message_threading(&message_id)
                .map_err(|error| error.to_string())?
                .unwrap_or_default();
            Ok((message_id, answer.forward, threading))
        })
        .transpose()?;
    drop(store);
    let (in_reply_to, references) = match &original {
        // A forward joins the conversation without claiming to answer it.
        Some((_, forward, threading)) => (
            (!forward)
                .then(|| threading.internet_message_id.clone())
                .flatten(),
            threading.references_for_reply(),
        ),
        None => (None, Vec::new()),
    };
    let outgoing = OutgoingMessage {
        from_address: input.from_address,
        to: input.to,
        cc: input.cc,
        bcc: input.bcc,
        subject: input.subject,
        plain_text: input.plain_text,
        sanitized_html,
        attachments,
        high_importance: input.high_importance,
        in_reply_to,
        references,
    };
    let sent = send_outgoing_message(&database_path, &account, &outgoing).await?;
    if let Some((message_id, forward, _)) = original {
        let kind = if forward {
            ReplyKind::Forward
        } else {
            ReplyKind::Reply
        };
        // The message is out; a failed mark must not turn that into an error.
        if let Ok(mut store) = open_profile_store(&database_path) {
            let _ = store.mark_replied(&message_id, kind);
        }
    }
    Ok(SentMessageDto {
        internet_message_id: sent.internet_message_id,
        in_reply_to: outgoing.in_reply_to,
        references: outgoing.references,
        notice: sent.notice,
    })
}

/// A message the server accepted for delivery.
pub(crate) struct SentMessage {
    /// `Message-ID` the message went out with.
    pub(crate) internet_message_id: String,
    /// Why no copy could be filed in the server's sent folder, if so.
    pub(crate) notice: Option<String>,
}

/// Hands `outgoing` to the account's SMTP server or Microsoft Graph and files
/// a copy in the server's sent folder where the provider does not do that
/// itself.
///
/// # Errors
///
/// Returns an error when the message could not be handed over. A copy that
/// could not be filed is reported in [`SentMessage::notice`] instead, as the
/// message itself is already on its way.
pub(crate) async fn send_outgoing_message(
    database_path: &Path,
    account: &MailAccount,
    outgoing: &OutgoingMessage,
) -> Result<SentMessage, String> {
    let sender = outgoing
        .from_address
        .as_deref()
        .unwrap_or_else(|| account.email.address());
    let internet_message_id = new_message_id(sender);
    let sent_mailbox = sent_mailbox_name(database_path, account)?;
    // A rejected sign-in happens before the message is handed over, so the
    // retry with a fresh token cannot send it twice. Filing the copy never
    // fails the operation for the same reason.
    let notice = with_account_credential(database_path, &account.id, |credential| {
        let internet_message_id = internet_message_id.as_str();
        let sent_mailbox = sent_mailbox.as_deref();
        async move {
            match account.provider {
                MailProvider::ImapSmtp => {
                    send_smtp_message(
                        account,
                        credential.connector_credential(),
                        outgoing,
                        internet_message_id,
                    )
                    .await
                    .map_err(|error| error.to_string())?;
                    if server_files_sent_copies(account) {
                        return Ok(None);
                    }
                    let Some(sent_mailbox) = sent_mailbox else {
                        return Ok(Some(localized(
                            "Das Konto hat keinen Ordner „Gesendet“; die Kopie bleibt nur auf diesem Gerät."
                                .to_owned(),
                            "The account has no sent folder; the copy stays on this device only."
                                .to_owned(),
                        )));
                    };
                    Ok(append_sent_copy(
                        account,
                        credential.connector_credential(),
                        outgoing,
                        internet_message_id,
                        sent_mailbox,
                    )
                    .await
                    .err()
                    .map(|error| {
                        localized(
                            format!("Die Kopie in „Gesendet“ konnte nicht auf dem Server abgelegt werden: {error}"),
                            format!("The copy could not be filed in the server's sent folder: {error}"),
                        )
                    }))
                }
                MailProvider::MicrosoftGraph => maicenta_graph_connector::send_message(
                    credential.oauth_access_token()?,
                    account,
                    outgoing,
                    internet_message_id,
                )
                .await
                .map(|()| None)
                .map_err(|error| error.to_string()),
            }
        }
    })
    .await?;
    Ok(SentMessage {
        internet_message_id,
        notice,
    })
}

/// Server name of the account's sent folder, if one is known.
fn sent_mailbox_name(
    database_path: &Path,
    account: &MailAccount,
) -> Result<Option<String>, String> {
    Ok(open_profile_store(database_path)?
        .list_mailboxes(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|mailbox| mailbox.role == MailboxRole::Sent)
        .and_then(|mailbox| mailbox.remote_name))
}

fn load_outgoing_attachments(paths: &[String]) -> Result<Vec<OutgoingAttachment>, String> {
    if paths.len() > MAX_OUTGOING_ATTACHMENTS {
        return Err(format!(
            "at most {MAX_OUTGOING_ATTACHMENTS} attachments are supported"
        ));
    }
    let mut total_bytes = 0_u64;
    let mut attachments = Vec::with_capacity(paths.len());
    for raw_path in paths {
        let path = Path::new(raw_path);
        let metadata = fs::metadata(path)
            .map_err(|error| format!("attachment {} cannot be opened: {error}", path.display()))?;
        if !metadata.is_file() {
            return Err(format!("attachment {} is not a file", path.display()));
        }
        let remaining = MAX_OUTGOING_ATTACHMENT_BYTES.saturating_sub(total_bytes);
        if metadata.len() > remaining {
            return Err("attachments exceed the combined 18 MiB limit".into());
        }
        let file_name = path
            .file_name()
            .and_then(|name| name.to_str())
            .filter(|name| !name.is_empty() && !name.chars().any(char::is_control))
            .ok_or_else(|| format!("attachment {} has an invalid file name", path.display()))?
            .to_owned();
        let mut body = Vec::new();
        fs::File::open(path)
            .map_err(|error| format!("attachment {} cannot be opened: {error}", path.display()))?
            .take(remaining.saturating_add(1))
            .read_to_end(&mut body)
            .map_err(|error| format!("attachment {} cannot be read: {error}", path.display()))?;
        let body_len = u64::try_from(body.len()).map_err(|error| error.to_string())?;
        if body_len > remaining {
            return Err("attachments exceed the combined 18 MiB limit".into());
        }
        total_bytes += body_len;
        attachments.push(OutgoingAttachment {
            content_type: attachment_content_type(path).into(),
            file_name,
            body,
            content_id: None,
        });
    }
    Ok(attachments)
}

pub(crate) fn load_stored_outgoing_attachments(
    store: &SqliteMailStore,
    database_path: &Path,
    attachment_ids: &[String],
) -> Result<Vec<OutgoingAttachment>, String> {
    if attachment_ids.len() > MAX_OUTGOING_ATTACHMENTS {
        return Err(format!(
            "at most {MAX_OUTGOING_ATTACHMENTS} attachments are supported"
        ));
    }
    let unique_ids = attachment_ids.iter().collect::<HashSet<_>>();
    if unique_ids.len() != attachment_ids.len() {
        return Err("stored attachment identifiers contain duplicates".into());
    }

    attachment_ids
        .iter()
        .map(|raw_id| {
            let id = AttachmentId::parse(raw_id).map_err(|error| error.to_string())?;
            let attachment = store.attachment(&id).map_err(|error| error.to_string())?;
            let object_key = attachment
                .object_key
                .as_deref()
                .ok_or_else(|| "stored draft attachment is not available locally".to_owned())?;
            let path = attachment_object_path(database_path, object_key)?;
            let metadata = fs::symlink_metadata(&path).map_err(|error| {
                format!(
                    "stored attachment {} cannot be inspected: {error}",
                    path.display()
                )
            })?;
            if !metadata.file_type().is_file() {
                return Err("stored draft attachment does not match its metadata".into());
            }
            let body = profile_vault(database_path)?
                .read_object(&path, object_key, attachment.size_bytes)
                .map_err(|error| error.to_string())?;
            if u64::try_from(body.len()).map_err(|error| error.to_string())?
                != attachment.size_bytes
            {
                return Err("stored draft attachment size changed while reading".into());
            }
            Ok(OutgoingAttachment {
                file_name: attachment.file_name,
                content_type: attachment.content_type,
                body,
                content_id: None,
            })
        })
        .collect()
}

pub(crate) fn validate_outgoing_attachment_set(
    attachments: &[OutgoingAttachment],
) -> Result<(), String> {
    if attachments.len() > MAX_OUTGOING_ATTACHMENTS {
        return Err(format!(
            "at most {MAX_OUTGOING_ATTACHMENTS} attachments are supported"
        ));
    }
    let total = attachments.iter().try_fold(0_u64, |total, attachment| {
        let size = u64::try_from(attachment.body.len()).map_err(|error| error.to_string())?;
        total
            .checked_add(size)
            .ok_or_else(|| "attachment size overflow".to_owned())
    })?;
    if total > MAX_OUTGOING_ATTACHMENT_BYTES {
        return Err("attachments exceed the combined 18 MiB limit".into());
    }
    Ok(())
}

/// Checks the images of a composed message and turns them into inline MIME
/// parts. Their type is taken from their bytes, so a mislabeled file cannot
/// pass as an image.
fn inline_image_attachments(
    images: Vec<InlineImageInput>,
) -> Result<Vec<OutgoingAttachment>, String> {
    if images.len() > MAX_INLINE_IMAGES {
        return Err(format!(
            "at most {MAX_INLINE_IMAGES} images are supported in a message"
        ));
    }
    let mut seen = HashSet::new();
    images
        .into_iter()
        .enumerate()
        .map(|(index, image)| {
            if !is_inline_content_id(&image.content_id) || !seen.insert(image.content_id.clone()) {
                return Err("an image has an invalid or repeated content ID".to_owned());
            }
            if image.data.len() > MAX_INLINE_IMAGE_BYTES {
                return Err("an image in the message exceeds 10 MiB".to_owned());
            }
            let (content_type, extension) = sniff_inline_image(&image.data).ok_or_else(|| {
                "only PNG, JPEG, and GIF images can be sent inside the text".to_owned()
            })?;
            if !image.content_type.eq_ignore_ascii_case(content_type) {
                return Err("an image's content type does not match its data".to_owned());
            }
            Ok(OutgoingAttachment {
                file_name: format!("image-{}.{extension}", index + 1),
                content_type: content_type.to_owned(),
                body: image.data,
                content_id: Some(image.content_id),
            })
        })
        .collect()
}

/// `local@domain` built from lowercase letters, digits, dots, and hyphens.
fn is_inline_content_id(value: &str) -> bool {
    let Some((local, domain)) = value.split_once('@') else {
        return false;
    };
    let valid = |part: &str| {
        !part.is_empty()
            && part.bytes().all(|byte| {
                byte.is_ascii_lowercase() || byte.is_ascii_digit() || byte == b'.' || byte == b'-'
            })
    };
    value.len() <= 100 && valid(local) && valid(domain)
}

pub(crate) fn sniff_inline_image(data: &[u8]) -> Option<(&'static str, &'static str)> {
    if data.starts_with(b"\x89PNG\r\n\x1a\n") {
        Some(("image/png", "png"))
    } else if data.starts_with(&[0xFF, 0xD8, 0xFF]) {
        Some(("image/jpeg", "jpg"))
    } else if data.starts_with(b"GIF87a") || data.starts_with(b"GIF89a") {
        Some(("image/gif", "gif"))
    } else {
        None
    }
}

/// Attachments and inline images together stay below the attachment limit.
fn validate_outgoing_byte_total(parts: &[OutgoingAttachment]) -> Result<(), String> {
    let total = parts.iter().try_fold(0_u64, |total, part| {
        let size = u64::try_from(part.body.len()).map_err(|error| error.to_string())?;
        total
            .checked_add(size)
            .ok_or_else(|| "attachment size overflow".to_owned())
    })?;
    if total > MAX_OUTGOING_ATTACHMENT_BYTES {
        return Err("attachments and images exceed the combined 18 MiB limit".into());
    }
    Ok(())
}

fn validate_combined_outgoing_attachments(
    retained: &[MessageAttachment],
    selected: &[OutgoingAttachment],
) -> Result<(), String> {
    if retained.len() + selected.len() > MAX_OUTGOING_ATTACHMENTS {
        return Err(format!(
            "at most {MAX_OUTGOING_ATTACHMENTS} attachments are supported"
        ));
    }
    let retained_bytes = retained.iter().try_fold(0_u64, |total, attachment| {
        total
            .checked_add(attachment.size_bytes)
            .ok_or_else(|| "attachment size overflow".to_owned())
    })?;
    let selected_bytes = selected.iter().try_fold(0_u64, |total, attachment| {
        let size = u64::try_from(attachment.body.len()).map_err(|error| error.to_string())?;
        total
            .checked_add(size)
            .ok_or_else(|| "attachment size overflow".to_owned())
    })?;
    if retained_bytes.saturating_add(selected_bytes) > MAX_OUTGOING_ATTACHMENT_BYTES {
        return Err("attachments exceed the combined 18 MiB limit".into());
    }
    Ok(())
}

fn validate_draft_metadata(draft: &LocalDraftMetadata) -> Result<(), String> {
    if draft.to.len() > 20_000 || draft.cc.len() > 20_000 || draft.bcc.len() > 20_000 {
        return Err("draft recipient fields exceed the supported size".into());
    }
    if draft.editor_delta_json.len() > MAX_DRAFT_DOCUMENT_BYTES {
        return Err("editable draft document exceeds the supported size".into());
    }
    Ok(())
}

pub(crate) fn attachment_content_type(path: &Path) -> &'static str {
    match path
        .extension()
        .and_then(|extension| extension.to_str())
        .map(str::to_ascii_lowercase)
        .as_deref()
    {
        Some("pdf") => "application/pdf",
        Some("txt") | Some("log") => "text/plain",
        Some("csv") => "text/csv",
        Some("html") | Some("htm") => "text/html",
        Some("json") => "application/json",
        Some("png") => "image/png",
        Some("jpg") | Some("jpeg") => "image/jpeg",
        Some("gif") => "image/gif",
        Some("webp") => "image/webp",
        Some("zip") => "application/zip",
        Some("ics") => "text/calendar",
        Some("vcf") => "text/vcard",
        Some("docx") => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        Some("xlsx") => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        Some("pptx") => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        _ => "application/octet-stream",
    }
}

struct AccountSyncReport {
    /// Whether the pass changed mail in the profile.
    changed: bool,
    warnings: Vec<String>,
    catalog_messages_remaining: u32,
    mailboxes_remaining: u32,
    delta_mailboxes_synchronized: u32,
    full_mailboxes_reconciled: u32,
    qresync_mailboxes_synchronized: u32,
}

impl AccountSyncReport {
    /// A pass that did nothing.
    const fn unchanged() -> Self {
        Self {
            changed: false,
            warnings: Vec::new(),
            catalog_messages_remaining: 0,
            mailboxes_remaining: 0,
            delta_mailboxes_synchronized: 0,
            full_mailboxes_reconciled: 0,
            qresync_mailboxes_synchronized: 0,
        }
    }
}

/// One queued draft action expressed with provider-neutral identities.
struct PendingDraftUpload {
    local_key: String,
    target_mailbox: String,
    previous_remote: Option<(String, RemoteMessageIdentity)>,
    message: Option<OutgoingMessage>,
}

async fn synchronize_pending_drafts(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
) -> Result<(u32, Vec<String>), String> {
    let store = open_profile_store(database_path)?;
    let pending = store
        .pending_draft_operations(&account.id)
        .map_err(|error| error.to_string())?;
    if pending.is_empty() {
        return Ok((0, Vec::new()));
    }
    let mut warnings = Vec::new();
    let mut operations = Vec::with_capacity(pending.len());
    for pending_operation in pending {
        let previous_remote = pending_operation
            .previous_remote
            .map(|remote| (remote.remote_mailbox, remote.identity));
        let message = match pending_operation.action {
            PendingDraftAction::Delete => None,
            PendingDraftAction::Upsert => {
                let result = (|| -> Result<OutgoingMessage, String> {
                    let summary = store
                        .message_summary(&pending_operation.message_id)
                        .map_err(|error| error.to_string())?;
                    let body = store
                        .message_body(&pending_operation.message_id)
                        .map_err(|error| error.to_string())?;
                    let draft = store
                        .local_draft_metadata(&pending_operation.message_id)
                        .map_err(|error| error.to_string())?
                        .ok_or_else(|| "queued draft metadata is missing".to_owned())?;
                    let attachment_ids = store
                        .list_attachments(&pending_operation.message_id)
                        .map_err(|error| error.to_string())?
                        .into_iter()
                        .map(|attachment| attachment.id.to_string())
                        .collect::<Vec<_>>();
                    let attachments = load_stored_outgoing_attachments(
                        &store,
                        Path::new(database_path),
                        &attachment_ids,
                    )?;
                    validate_outgoing_attachment_set(&attachments)?;
                    let plain_text = body.plain_text.unwrap_or_default();
                    let sanitized_html = body
                        .sanitized_html
                        .unwrap_or_else(|| plain_text_as_html(&plain_text));
                    // A draft remembers its sender in the cached summary. Keep
                    // it only while it is still an address of this account,
                    // so a removed alias falls back to the primary address
                    // instead of blocking the draft upload.
                    let from_address = Some(summary.from.address().to_owned())
                        .filter(|address| account.sender_identity(address).is_some());
                    Ok(OutgoingMessage {
                        from_address,
                        to: draft_recipient_list(&draft.to),
                        cc: draft_recipient_list(&draft.cc),
                        bcc: draft_recipient_list(&draft.bcc),
                        subject: summary.subject,
                        plain_text,
                        sanitized_html,
                        attachments,
                        high_importance: summary.flags.contains(&MessageFlag::Flagged),
                        in_reply_to: None,
                        references: Vec::new(),
                    })
                })();
                match result {
                    Ok(message) => Some(message),
                    Err(error) => {
                        warnings.push(format!("Entwurf {}: {error}", pending_operation.message_id));
                        continue;
                    }
                }
            }
        };
        operations.push(PendingDraftUpload {
            local_key: pending_operation.message_id.to_string(),
            target_mailbox: pending_operation.target_mailbox,
            previous_remote,
            message,
        });
    }
    drop(store);
    if operations.is_empty() {
        return Ok((0, warnings));
    }
    let (applied, failed) = match account.provider {
        MailProvider::ImapSmtp => {
            let mut imap_operations = Vec::with_capacity(operations.len());
            for operation in operations {
                let previous_remote = match operation.previous_remote {
                    None => None,
                    Some((
                        remote_mailbox,
                        RemoteMessageIdentity::ImapUid { uid_validity, uid },
                    )) => Some(RemoteDraftIdentity {
                        remote_mailbox,
                        uid_validity,
                        remote_uid: uid,
                    }),
                    Some((_, RemoteMessageIdentity::ProviderId(_))) => {
                        warnings.push(localized(
                            format!(
                                "Entwurf {}: gespeicherte Serveridentität passt nicht zum IMAP-Konto",
                                operation.local_key
                            ),
                            format!(
                                "Draft {}: the saved server identity does not match the IMAP account",
                                operation.local_key
                            ),
                        ));
                        continue;
                    }
                };
                imap_operations.push(RemoteDraftOperation {
                    local_key: operation.local_key,
                    target_mailbox: operation.target_mailbox,
                    previous_remote,
                    message: operation.message,
                });
            }
            let report = apply_draft_operations(
                account,
                credential.connector_credential(),
                &imap_operations,
            )
            .await
            .map_err(|error| error.to_string())?;
            let applied = report
                .applied
                .into_iter()
                .map(|applied| {
                    (
                        applied.local_key,
                        applied.uploaded_remote.map(|remote| {
                            (
                                remote.remote_mailbox,
                                RemoteMessageIdentity::ImapUid {
                                    uid_validity: remote.uid_validity,
                                    uid: remote.remote_uid,
                                },
                            )
                        }),
                    )
                })
                .collect::<Vec<_>>();
            (applied, report.failed)
        }
        MailProvider::MicrosoftGraph => {
            let mut graph_operations = Vec::with_capacity(operations.len());
            for operation in operations {
                let previous_remote = match operation.previous_remote {
                    None => None,
                    Some((folder_id, RemoteMessageIdentity::ProviderId(message_id))) => {
                        Some(GraphDraftIdentity {
                            folder_id,
                            message_id,
                        })
                    }
                    Some((_, RemoteMessageIdentity::ImapUid { .. })) => {
                        warnings.push(localized(
                            format!(
                                "Entwurf {}: gespeicherte Serveridentität passt nicht zum Graph-Konto",
                                operation.local_key
                            ),
                            format!(
                                "Draft {}: the saved server identity does not match the Graph account",
                                operation.local_key
                            ),
                        ));
                        continue;
                    }
                };
                graph_operations.push(GraphDraftOperation {
                    local_key: operation.local_key,
                    target_folder_id: operation.target_mailbox,
                    previous_remote,
                    message: operation.message,
                });
            }
            let report = maicenta_graph_connector::apply_draft_operations(
                credential.oauth_access_token()?,
                account,
                &graph_operations,
            )
            .await
            .map_err(|error| error.to_string())?;
            let applied = report
                .applied
                .into_iter()
                .map(|applied| {
                    (
                        applied.local_key,
                        applied.uploaded_remote.map(|remote| {
                            (
                                remote.folder_id,
                                RemoteMessageIdentity::ProviderId(remote.message_id),
                            )
                        }),
                    )
                })
                .collect::<Vec<_>>();
            (applied, report.failed)
        }
    };
    let synchronized = u32::try_from(applied.len()).unwrap_or(u32::MAX);
    let mut store = open_profile_store(database_path)?;
    for (local_key, uploaded_remote) in applied {
        let message_id = MessageId::parse(&local_key).map_err(|error| error.to_string())?;
        let uploaded_remote =
            uploaded_remote.map(|(remote_mailbox, identity)| RemoteMessageMetadata {
                message_id: message_id.clone(),
                account_id: account.id.clone(),
                remote_mailbox,
                identity,
                catalog_complete: true,
                body_requested: true,
                body_complete: true,
            });
        store
            .complete_draft_operation(&message_id, uploaded_remote.as_ref())
            .map_err(|error| error.to_string())?;
    }
    warnings.extend(
        failed
            .into_iter()
            .map(|failure| format!("Entwurf {}: {}", failure.local_key, failure.error)),
    );
    Ok((synchronized, warnings))
}

fn draft_recipient_list(value: &str) -> Vec<String> {
    value
        .split([',', ';'])
        .map(str::trim)
        .filter(|recipient| !recipient.is_empty())
        .map(str::to_owned)
        .collect()
}

/// Synchronizes the mailboxes of one account that are in `scope`. Queued
/// changes are handed to the server with the pass over the other mailboxes,
/// so the one over the inbox stays short.
async fn synchronize_account(
    database_path: &str,
    account: &MailAccount,
    scope: MailboxScope,
    stop: &AtomicBool,
) -> Result<AccountSyncReport, String> {
    with_account_credential(
        Path::new(database_path),
        &account.id,
        |credential| async move {
            match account.provider {
                MailProvider::ImapSmtp => {
                    synchronize_imap_account(database_path, account, &credential, scope, stop).await
                }
                MailProvider::MicrosoftGraph => {
                    synchronize_graph_account(database_path, account, &credential, scope).await
                }
            }
        },
    )
    .await
}

/// Synchronizes one Microsoft Graph account through per-folder delta queries.
///
/// Graph reports removals explicitly, so every pass is a delta pass and no
/// periodic full reconciliation is needed. Folders are addressed by their
/// stable IDs; display names are refreshed on every pass.
/// Records one change the server applied. A moved message keeps its local
/// copy under its new server identity when the connector found it; otherwise
/// it is removed and downloaded again from its new folder.
fn complete_applied_mutation(
    store: &mut SqliteMailStore,
    applied: AppliedMutation,
    pending: &[PendingMailMutation],
) -> Result<(), String> {
    let message_id = MessageId::parse(applied.local_key).map_err(|error| error.to_string())?;
    let relocation = applied.moved_to.and_then(|moved| match moved {
        MovedMessage::Imap {
            remote_mailbox,
            uid_validity,
            uid,
        } => Some((
            remote_mailbox,
            RemoteMessageIdentity::ImapUid { uid_validity, uid },
        )),
        // Local Graph IDs derive from the provider ID, so the copy can only
        // stay when the immutable ID survived the move.
        MovedMessage::Provider { remote_mailbox, id } => pending
            .iter()
            .any(|mutation| {
                mutation.message_id == message_id
                    && mutation.identity == RemoteMessageIdentity::ProviderId(id.clone())
            })
            .then_some((remote_mailbox, RemoteMessageIdentity::ProviderId(id))),
    });
    if let Some((remote_mailbox, identity)) = relocation {
        if store
            .relocate_moved_message(&message_id, &remote_mailbox, &identity)
            .map_err(|error| error.to_string())?
        {
            return Ok(());
        }
    }
    store
        .complete_mail_mutation(&message_id, applied.moved)
        .map_err(|error| error.to_string())
}

/// Whether the user emptied the inbox and the server does not know yet.
/// Until then its mail must not be fetched again. Other emptied folders do
/// not hold up new mail.
fn inbox_purge_is_pending(database_path: &str, account: &MailAccount) -> Result<bool, String> {
    let store = open_profile_store(database_path)?;
    let purges = store
        .pending_mailbox_purges(&account.id)
        .map_err(|error| error.to_string())?;
    if purges.is_empty() {
        return Ok(false);
    }
    Ok(store
        .list_mailboxes(&account.id)
        .map_err(|error| error.to_string())?
        .iter()
        .filter(|mailbox| mailbox.role == MailboxRole::Inbox)
        .any(|inbox| {
            let name = inbox.remote_name.as_ref().unwrap_or(&inbox.display_name);
            purges.iter().any(|purge| &purge.remote_mailbox == name)
        }))
}

/// Messages the user changed or deleted while the server does not know yet:
/// what it says about them is out of date.
fn locally_changed_messages(
    database_path: &str,
    account: &MailAccount,
) -> Result<HashSet<MessageId>, String> {
    let store = open_profile_store(database_path)?;
    let mut ids = store
        .pending_mail_mutations(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(|mutation| mutation.message_id)
        .collect::<HashSet<_>>();
    for deletion in store
        .pending_message_deletions(&account.id)
        .map_err(|error| error.to_string())?
    {
        ids.insert(MessageId::parse(deletion.message_key).map_err(|error| error.to_string())?);
    }
    Ok(ids)
}

/// Tells whether a pass changed mail, from the rows written while mail was
/// stored and from the number of messages.
struct MailChanges {
    messages: u64,
    rows: u64,
}

impl MailChanges {
    fn since_now(database_path: &str, account: &MailAccount) -> Result<Self, String> {
        Ok(Self {
            messages: Self::messages(database_path, account)?,
            rows: 0,
        })
    }

    fn messages(database_path: &str, account: &MailAccount) -> Result<u64, String> {
        Ok(open_profile_store(database_path)?
            .list_mailboxes(&account.id)
            .map_err(|error| error.to_string())?
            .iter()
            .map(|mailbox| u64::from(mailbox.total_count))
            .sum())
    }

    fn any(&self, database_path: &str, account: &MailAccount) -> Result<bool, String> {
        Ok(self.rows > 0 || Self::messages(database_path, account)? != self.messages)
    }
}

/// Hands the drafts, changes and deletions the user made to Microsoft Graph.
async fn push_graph_changes(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
) -> Result<Vec<String>, String> {
    let access_token = credential.oauth_access_token()?;
    let (_, mut warnings) = synchronize_pending_drafts(database_path, account, credential).await?;
    let pending = open_profile_store(database_path)?
        .pending_mail_mutations(&account.id)
        .map_err(|error| error.to_string())?;
    if !pending.is_empty() {
        let mut graph_mutations = Vec::with_capacity(pending.len());
        for mutation in &pending {
            match &mutation.identity {
                RemoteMessageIdentity::ProviderId(id) => graph_mutations.push(GraphMutation {
                    local_key: mutation.message_id.to_string(),
                    message_id: id.clone(),
                    target_folder_id: mutation.target_mailbox.clone(),
                    seen: mutation.seen,
                    flagged: mutation.flagged,
                    marks: mutation.marks,
                }),
                RemoteMessageIdentity::ImapUid { .. } => warnings.push(localized(
                    format!(
                        "Änderung {}: gespeicherte Serveridentität passt nicht zum Graph-Konto",
                        mutation.message_id
                    ),
                    format!(
                        "Change {}: the saved server identity does not match the Graph account",
                        mutation.message_id
                    ),
                )),
            }
        }
        let report =
            maicenta_graph_connector::apply_mailbox_mutations(access_token, &graph_mutations)
                .await
                .map_err(|error| error.to_string())?;
        let mut store = open_profile_store(database_path)?;
        for applied in report.applied {
            complete_applied_mutation(&mut store, applied, &pending)?;
        }
        warnings.extend(report.failed.into_iter().map(|failure| {
            localized(
                format!("Änderung {}: {}", failure.local_key, failure.error),
                format!("Change {}: {}", failure.local_key, failure.error),
            )
        }));
    }

    purge_graph_folders(database_path, &account.id, access_token).await?;
    delete_graph_messages(database_path, &account.id, access_token).await?;
    Ok(warnings)
}

/// Hands the drafts, changes and emptied folders of the user to the IMAP
/// server.
async fn push_imap_changes(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
    warnings: &mut Vec<String>,
) -> Result<(), String> {
    warnings.extend(
        synchronize_pending_drafts(database_path, account, credential)
            .await?
            .1,
    );
    let pending = open_profile_store(database_path)?
        .pending_mail_mutations(&account.id)
        .map_err(|error| error.to_string())?;
    if !pending.is_empty() {
        let threading_store = open_profile_store(database_path)?;
        let mut remote_mutations = Vec::with_capacity(pending.len());
        for mutation in &pending {
            match mutation.identity {
                RemoteMessageIdentity::ImapUid { uid_validity, uid } => {
                    // Only a move needs the header, to find the message again.
                    let internet_message_id = if mutation.target_mailbox.is_some() {
                        threading_store
                            .message_threading(&mutation.message_id)
                            .map_err(|error| error.to_string())?
                            .and_then(|threading| threading.internet_message_id)
                    } else {
                        None
                    };
                    remote_mutations.push(RemoteMutation {
                        local_key: mutation.message_id.to_string(),
                        source_mailbox: mutation.source_mailbox.clone(),
                        target_mailbox: mutation.target_mailbox.clone(),
                        uid_validity,
                        remote_uid: uid,
                        seen: mutation.seen,
                        flagged: mutation.flagged,
                        marks: mutation.marks,
                        internet_message_id,
                    });
                }
                RemoteMessageIdentity::ProviderId(_) => warnings.push(localized(
                    format!(
                        "Änderung {}: gespeicherte Serveridentität passt nicht zum IMAP-Konto",
                        mutation.message_id
                    ),
                    format!(
                        "Change {}: the saved server identity does not match the IMAP account",
                        mutation.message_id
                    ),
                )),
            }
        }
        let report = apply_mailbox_mutations(
            account,
            credential.connector_credential(),
            &remote_mutations,
        )
        .await
        .map_err(|error| error.to_string())?;
        let mut store = open_profile_store(database_path)?;
        for applied in report.applied {
            complete_applied_mutation(&mut store, applied, &pending)?;
        }
        warnings.extend(report.failed.into_iter().map(|failure| {
            localized(
                format!("Änderung {}: {}", failure.local_key, failure.error),
                format!("Change {}: {}", failure.local_key, failure.error),
            )
        }));
    }

    purge_imap_mailboxes(database_path, account, credential).await?;
    Ok(())
}

/// Splits pending deletions into those for the IMAP server and the keys of
/// those IMAP cannot address, for which nothing is left to do.
fn imap_deletions(
    pending: Vec<PendingMessageDeletion>,
) -> (Vec<RemoteMessageDeletion>, Vec<String>) {
    let mut finished = Vec::new();
    let mut remote = Vec::new();
    for deletion in pending {
        match deletion.identity {
            RemoteMessageIdentity::ImapUid { uid_validity, uid } => {
                remote.push(RemoteMessageDeletion {
                    local_key: deletion.message_key,
                    remote_mailbox: deletion.remote_mailbox,
                    uid_validity,
                    uid,
                });
            }
            RemoteMessageIdentity::ProviderId(_) => finished.push(deletion.message_key),
        }
    }
    (remote, finished)
}

#[allow(clippy::too_many_lines)]
async fn synchronize_graph_account(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
    scope: MailboxScope,
) -> Result<AccountSyncReport, String> {
    let access_token = credential.oauth_access_token()?;
    let mut warnings = match scope {
        MailboxScope::Inbox if inbox_purge_is_pending(database_path, account)? => {
            return Ok(AccountSyncReport::unchanged());
        }
        MailboxScope::Inbox => Vec::new(),
        MailboxScope::Others => push_graph_changes(database_path, account, credential).await?,
    };

    let mut changes = MailChanges::since_now(database_path, account)?;
    let mut pending_message_ids = locally_changed_messages(database_path, account)?;
    let now = current_timestamp_ms()?;
    let checkpoints = open_profile_store(database_path)?
        .remote_mailbox_sync_states(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(|state| GraphMailboxCheckpoint {
            folder_id: state.remote_mailbox,
            delta_cursor: state.delta_cursor,
            catalog_complete: state.catalog_complete,
        })
        .collect::<Vec<_>>();
    let without_threading = open_profile_store(database_path)?
        .messages_without_threading(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .collect::<HashSet<_>>();
    let known_messages = open_profile_store(database_path)?
        .remote_messages_for_account(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter_map(|metadata| {
            let id = metadata.identity.provider_id()?.to_owned();
            Some(KnownGraphMessage {
                local_key: metadata.message_id.to_string(),
                folder_id: metadata.remote_mailbox,
                id,
                needs_catalog_refresh: !metadata.catalog_complete,
                // Header-only catalogue entries count as well: Graph passes
                // fill recent bodies progressively instead of only retrying
                // incomplete downloads.
                needs_body_refresh: !metadata.body_complete,
                needs_threading: without_threading.contains(&metadata.message_id),
            })
        })
        .collect::<Vec<_>>();
    let synchronized = maicenta_graph_connector::synchronize_mailboxes(
        access_token,
        &known_messages,
        &checkpoints,
        25,
        scope,
    )
    .await
    .map_err(|error| error.to_string())?;
    // What the user changed in the meantime is newer than the answer.
    pending_message_ids.extend(locally_changed_messages(database_path, account)?);

    let mut store = open_profile_store(database_path)?;
    let existing_mailboxes = store
        .list_mailboxes(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(|mailbox| (mailbox.id.to_string(), mailbox))
        .collect::<HashMap<_, _>>();
    let mailboxes = synchronized
        .mailboxes
        .iter()
        .map(|folder| {
            let id = remote_mailbox_id(account, &folder.folder_id)?;
            let (unread_count, total_count) = existing_mailboxes
                .get(id.as_str())
                .map_or((0, 0), |mailbox| {
                    (mailbox.unread_count, mailbox.total_count)
                });
            Ok(Mailbox {
                id,
                account_id: account.id.clone(),
                display_name: folder.display_name.clone(),
                remote_name: Some(folder.folder_id.clone()),
                role: folder.role,
                unread_count,
                total_count,
            })
        })
        .collect::<Result<Vec<_>, String>>()?;
    store
        .save_mailboxes(&mailboxes)
        .map_err(|error| error.to_string())?;
    let known_mailbox_ids = mailboxes
        .iter()
        .map(|mailbox| mailbox.id.clone())
        .collect::<HashSet<_>>();
    let mut catalog_messages_remaining = 0_u32;
    for state in &synchronized.mailbox_states {
        if !state.removed_ids.is_empty() {
            let vanished = state
                .removed_ids
                .iter()
                .cloned()
                .map(RemoteMessageIdentity::ProviderId)
                .collect::<Vec<_>>();
            let removed_attachments = store
                .remove_vanished_remote_messages(&account.id, &state.folder_id, &vanished)
                .map_err(|error| error.to_string())?;
            remove_attachment_objects(Path::new(database_path), &removed_attachments);
        }
        catalog_messages_remaining = catalog_messages_remaining
            .saturating_add(u32::try_from(state.catalog_remaining).unwrap_or(u32::MAX));
    }
    let rows_before = store.total_changes().map_err(|error| error.to_string())?;
    let mut reported_sizes = Vec::new();
    for update in synchronized.flag_updates {
        let message_id = MessageId::parse(update.local_key).map_err(|error| error.to_string())?;
        if let Some(size) = update.size_bytes {
            reported_sizes.push((message_id.clone(), size));
        }
        if pending_message_ids.contains(&message_id) {
            continue;
        }
        store
            .update_remote_message_flags(&message_id, &update.flags)
            .map_err(|error| error.to_string())?;
    }
    store
        .record_message_sizes(&reported_sizes)
        .map_err(|error| error.to_string())?;
    record_threading_headers(&mut store, account, synchronized.threading_headers)?;
    for remote in synchronized.messages {
        let remote = CachedRemoteInput::from(remote);
        let message_id = remote_message_id(account, &remote)?;
        if pending_message_ids.contains(&message_id) {
            continue;
        }
        if !known_mailbox_ids.contains(&remote_mailbox_id(account, &remote.remote_mailbox)?) {
            warnings.push(
                localized(
                    "Eine Nachricht liegt in einem Ordner, der noch nicht katalogisiert ist, und wird beim nächsten Abgleich übernommen",
                    "A message is in a folder that is not cataloged yet; it will be added in the next synchronization",
                )
                .into(),
            );
            continue;
        }
        cache_remote_message(
            database_path,
            account,
            remote,
            message_id,
            now,
            &mut store,
            &mut warnings,
        )?;
    }
    changes.rows = store
        .total_changes()
        .map_err(|error| error.to_string())?
        .saturating_sub(rows_before);
    for state in &synchronized.mailbox_states {
        store
            .save_remote_mailbox_sync_state(&RemoteMailboxSyncState {
                account_id: account.id.clone(),
                remote_mailbox: state.folder_id.clone(),
                uid_validity: 0,
                uid_next: None,
                highest_modseq: None,
                delta_cursor: state.delta_cursor.clone(),
                catalog_complete: state.catalog_complete,
                last_full_reconcile_at_ms: now,
            })
            .map_err(|error| error.to_string())?;
    }
    store
        .update_account_last_sync(&account.id, now)
        .map_err(|error| error.to_string())?;
    drop(store);
    if scope == MailboxScope::Others {
        fill_graph_message_sizes(database_path, &account.id, access_token).await?;
    }
    Ok(AccountSyncReport {
        changed: changes.any(database_path, account)?,
        warnings,
        catalog_messages_remaining,
        mailboxes_remaining: 0,
        delta_mailboxes_synchronized: u32::try_from(synchronized.mailbox_states.len())
            .unwrap_or(u32::MAX),
        full_mailboxes_reconciled: 0,
        qresync_mailboxes_synchronized: 0,
    })
}

/// How many of the newest messages of a folder get their text downloaded in
/// later passes when they were first catalogued with the header only.
const BODY_BACKFILL_WINDOW: usize = 200;

/// The newest `window` cached messages of each IMAP folder, by UID.
fn recent_imap_messages(messages: &[RemoteMessageMetadata], window: usize) -> HashSet<MessageId> {
    let mut by_mailbox = HashMap::<(&str, u32), Vec<(u32, &MessageId)>>::new();
    for metadata in messages {
        if let Some((uid_validity, uid)) = metadata.identity.imap_uid() {
            by_mailbox
                .entry((metadata.remote_mailbox.as_str(), uid_validity))
                .or_default()
                .push((uid, &metadata.message_id));
        }
    }
    by_mailbox
        .into_values()
        .flat_map(|mut uids| {
            uids.sort_unstable_by_key(|(uid, _)| std::cmp::Reverse(*uid));
            uids.truncate(window);
            uids.into_iter().map(|(_, id)| id.clone())
        })
        .collect()
}

#[allow(clippy::too_many_lines)]
async fn synchronize_imap_account(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
    scope: MailboxScope,
    stop: &AtomicBool,
) -> Result<AccountSyncReport, String> {
    let mut warnings = Vec::new();
    let deferred = match scope {
        MailboxScope::Inbox if inbox_purge_is_pending(database_path, account)? => {
            return Ok(AccountSyncReport::unchanged());
        }
        MailboxScope::Inbox => {
            imap_deletions(
                open_profile_store(database_path)?
                    .pending_message_deletions(&account.id)
                    .map_err(|error| error.to_string())?,
            )
            .0
        }
        MailboxScope::Others => {
            push_imap_changes(database_path, account, credential, &mut warnings).await?;
            delete_messages_on_imap_server(database_path, account, credential, &mut warnings)
                .await?
        }
    };

    let mut changes = MailChanges::since_now(database_path, account)?;
    let mut pending_message_ids = locally_changed_messages(database_path, account)?;
    let mut deferred_uids = HashMap::<&str, HashSet<(u32, u32)>>::new();
    for deletion in &deferred {
        pending_message_ids
            .insert(MessageId::parse(&deletion.local_key).map_err(|error| error.to_string())?);
        deferred_uids
            .entry(&deletion.remote_mailbox)
            .or_default()
            .insert((deletion.uid_validity, deletion.uid));
    }
    let now = current_timestamp_ms()?;
    let stored_mailbox_states = open_profile_store(database_path)?
        .remote_mailbox_sync_states(&account.id)
        .map_err(|error| error.to_string())?;
    let mailbox_checkpoints = stored_mailbox_states
        .iter()
        .map(|state| RemoteMailboxCheckpoint {
            remote_mailbox: state.remote_mailbox.clone(),
            uid_validity: state.uid_validity,
            uid_next: state.uid_next,
            highest_modseq: state.highest_modseq,
            catalog_complete: state.catalog_complete,
            force_full_reconcile: !state.catalog_complete
                || now.saturating_sub(state.last_full_reconcile_at_ms)
                    >= FULL_MAILBOX_RECONCILE_INTERVAL_MS,
        })
        .collect::<Vec<_>>();
    let without_size = open_profile_store(database_path)?
        .messages_without_size(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .collect::<HashSet<_>>();
    let without_threading = open_profile_store(database_path)?
        .messages_without_threading(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .collect::<HashSet<_>>();
    let remote_messages = open_profile_store(database_path)?
        .remote_messages_for_account(&account.id)
        .map_err(|error| error.to_string())?;
    let recent = recent_imap_messages(&remote_messages, BODY_BACKFILL_WINDOW);
    let mut known_messages = remote_messages
        .into_iter()
        .filter_map(|metadata| {
            let (uid_validity, uid) = metadata.identity.imap_uid()?;
            // Mail catalogued with its header only gets its text in a later
            // pass when it is among the newest of its folder, so opening it
            // rarely has to wait for the server.
            let needs_body = if metadata.body_requested {
                !metadata.body_complete
            } else {
                recent.contains(&metadata.message_id)
            };
            Some(KnownRemoteMessage {
                local_key: metadata.message_id.to_string(),
                remote_mailbox: metadata.remote_mailbox,
                uid_validity,
                uid,
                needs_catalog_refresh: !metadata.catalog_complete,
                needs_body_refresh: needs_body,
                missing: MissingDetails {
                    size: without_size.contains(&metadata.message_id),
                    threading: without_threading.contains(&metadata.message_id),
                },
            })
        })
        .collect::<Vec<_>>();
    // Treat deferred UIDs as known so they do not fill the catalog's fetch
    // budget over and over. The flag and message loops never cache them.
    known_messages.extend(deferred.iter().map(|deletion| KnownRemoteMessage {
        local_key: deletion.local_key.clone(),
        remote_mailbox: deletion.remote_mailbox.clone(),
        uid_validity: deletion.uid_validity,
        uid: deletion.uid,
        needs_catalog_refresh: false,
        needs_body_refresh: false,
        missing: MissingDetails::default(),
    }));
    // A new account starts with a pass that only lists its folders, so they
    // show within a second or two. The next pass fetches the inbox, newest
    // mail first.
    let only_folders = AtomicBool::new(true);
    let stop = if scope == MailboxScope::Inbox
        && open_profile_store(database_path)?
            .list_mailboxes(&account.id)
            .map_err(|error| error.to_string())?
            .is_empty()
    {
        &only_folders
    } else {
        stop
    };
    let synchronized = synchronize_mailboxes(
        account,
        credential.connector_credential(),
        &known_messages,
        &mailbox_checkpoints,
        25,
        scope,
        stop,
    )
    .await
    .map_err(|error| error.to_string())?;
    // What the user changed in the meantime is newer than the answer.
    pending_message_ids.extend(locally_changed_messages(database_path, account)?);
    let mailboxes_remaining = u32::try_from(
        synchronized
            .mailboxes
            .iter()
            .filter(|mailbox| scope.includes(mailbox.role))
            .count()
            .saturating_sub(synchronized.mailbox_states.len()),
    )
    .unwrap_or(u32::MAX);
    let mut store = open_profile_store(database_path)?;
    let existing_mailboxes = store
        .list_mailboxes(&account.id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(|mailbox| (mailbox.id.to_string(), mailbox))
        .collect::<HashMap<_, _>>();
    let mailboxes = synchronized
        .mailboxes
        .iter()
        .map(|remote| {
            let id = remote_mailbox_id(account, &remote.remote_name)?;
            let (unread_count, total_count) = existing_mailboxes
                .get(id.as_str())
                .map_or((0, 0), |mailbox| {
                    (mailbox.unread_count, mailbox.total_count)
                });
            Ok(Mailbox {
                id,
                account_id: account.id.clone(),
                display_name: decode_mailbox_name(&remote.remote_name),
                remote_name: Some(remote.remote_name.clone()),
                role: remote.role,
                unread_count,
                total_count,
            })
        })
        .collect::<Result<Vec<_>, String>>()?;
    store
        .save_mailboxes(&mailboxes)
        .map_err(|error| error.to_string())?;
    let mut catalog_messages_remaining = 0_u32;
    for state in &synchronized.mailbox_states {
        if state.full_reconcile {
            let active = imap_identities(state.uid_validity, &state.active_uids);
            let removed_attachments = store
                .reconcile_remote_mailbox(&account.id, &state.remote_mailbox, &active)
                .map_err(|error| error.to_string())?;
            remove_attachment_objects(Path::new(database_path), &removed_attachments);
        } else if !state.vanished_uids.is_empty() {
            let vanished = imap_identities(state.uid_validity, &state.vanished_uids);
            let removed_attachments = store
                .remove_vanished_remote_messages(&account.id, &state.remote_mailbox, &vanished)
                .map_err(|error| error.to_string())?;
            remove_attachment_objects(Path::new(database_path), &removed_attachments);
        }
        catalog_messages_remaining = catalog_messages_remaining
            .saturating_add(u32::try_from(state.catalog_remaining).unwrap_or(u32::MAX));
    }
    let rows_before = store.total_changes().map_err(|error| error.to_string())?;
    let mut reported_sizes = Vec::new();
    for update in synchronized.flag_updates {
        let message_id = MessageId::parse(update.local_key).map_err(|error| error.to_string())?;
        if let Some(size) = update.size_bytes {
            reported_sizes.push((message_id.clone(), size));
        }
        if pending_message_ids.contains(&message_id) {
            continue;
        }
        store
            .update_remote_message_flags(&message_id, &update.flags)
            .map_err(|error| error.to_string())?;
    }
    store
        .record_message_sizes(&reported_sizes)
        .map_err(|error| error.to_string())?;
    record_threading_headers(&mut store, account, synchronized.threading_headers)?;
    for remote in synchronized.messages {
        if deferred_uids
            .get(remote.remote_mailbox.as_str())
            .is_some_and(|uids| uids.contains(&(remote.uid_validity, remote.uid)))
        {
            continue;
        }
        let remote = CachedRemoteInput::from(remote);
        let message_id = remote_message_id(account, &remote)?;
        if pending_message_ids.contains(&message_id) {
            continue;
        }
        cache_remote_message(
            database_path,
            account,
            remote,
            message_id,
            now,
            &mut store,
            &mut warnings,
        )?;
    }
    changes.rows = store
        .total_changes()
        .map_err(|error| error.to_string())?
        .saturating_sub(rows_before);
    let previous_states = stored_mailbox_states
        .into_iter()
        .map(|state| (state.remote_mailbox.clone(), state))
        .collect::<HashMap<_, _>>();
    for state in &synchronized.mailbox_states {
        let last_full_reconcile_at_ms = if state.full_reconcile {
            now
        } else {
            previous_states
                .get(&state.remote_mailbox)
                .map_or(now, |previous| previous.last_full_reconcile_at_ms)
        };
        store
            .save_remote_mailbox_sync_state(&RemoteMailboxSyncState {
                account_id: account.id.clone(),
                remote_mailbox: state.remote_mailbox.clone(),
                uid_validity: state.uid_validity,
                uid_next: state.uid_next,
                highest_modseq: state.highest_modseq,
                delta_cursor: None,
                catalog_complete: state.catalog_remaining == 0,
                last_full_reconcile_at_ms,
            })
            .map_err(|error| error.to_string())?;
    }
    store
        .update_account_last_sync(&account.id, now)
        .map_err(|error| error.to_string())?;
    let full_mailboxes_reconciled = synchronized
        .mailbox_states
        .iter()
        .filter(|state| state.full_reconcile)
        .count();
    let delta_mailboxes_synchronized = synchronized
        .mailbox_states
        .len()
        .saturating_sub(full_mailboxes_reconciled);
    let qresync_mailboxes_synchronized = synchronized
        .mailbox_states
        .iter()
        .filter(|state| state.qresync_used)
        .count();
    Ok(AccountSyncReport {
        changed: changes.any(database_path, account)?,
        warnings,
        catalog_messages_remaining,
        mailboxes_remaining,
        delta_mailboxes_synchronized: u32::try_from(delta_mailboxes_synchronized)
            .unwrap_or(u32::MAX),
        full_mailboxes_reconciled: u32::try_from(full_mailboxes_reconciled).unwrap_or(u32::MAX),
        qresync_mailboxes_synchronized: u32::try_from(qresync_mailboxes_synchronized)
            .unwrap_or(u32::MAX),
    })
}

/// Purges the folders the user emptied before anything is catalogued again,
/// so their messages do not come back. A failure stops this account's pass;
/// the folder stays empty locally and the purge is retried next time.
async fn purge_imap_mailboxes(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
) -> Result<(), String> {
    let purges = open_profile_store(database_path)?
        .pending_mailbox_purges(&account.id)
        .map_err(|error| error.to_string())?;
    if purges.is_empty() {
        return Ok(());
    }
    let remote = purges
        .iter()
        .map(|purge| RemoteMailboxPurge {
            remote_mailbox: purge.remote_mailbox.clone(),
            uid_validity: purge.uid_validity,
            max_uid: purge.max_uid,
        })
        .collect::<Vec<_>>();
    let report = purge_mailboxes(account, credential.connector_credential(), &remote)
        .await
        .map_err(|error| error.to_string())?;
    let mut store = open_profile_store(database_path)?;
    for purge in &purges {
        if report.purged.contains(&purge.remote_mailbox) {
            store
                .complete_mailbox_purge(&account.id, &purge.remote_mailbox, purge.revision)
                .map_err(|error| error.to_string())?;
        }
    }
    match report.failed.first() {
        Some(failure) => Err(purge_failed(
            &decode_mailbox_name(&failure.local_key),
            &failure.error,
        )),
        None => Ok(()),
    }
}

/// Executes only the IDs recorded at confirmation. Progress is kept after
/// each group so a large folder can finish across synchronization attempts.
async fn purge_graph_folders(
    database_path: &str,
    account_id: &AccountId,
    access_token: &str,
) -> Result<(), String> {
    let purges = open_profile_store(database_path)?
        .pending_mailbox_purges(account_id)
        .map_err(|error| error.to_string())?;
    for purge in purges {
        for ids in purge.graph_message_ids.chunks(100) {
            maicenta_graph_connector::purge_folder(access_token, &purge.remote_mailbox, ids)
                .await
                .map_err(|error| purge_failed(&purge.remote_mailbox, &error.to_string()))?;
            open_profile_store(database_path)?
                .complete_graph_purge_messages(account_id, &purge.remote_mailbox, ids)
                .map_err(|error| error.to_string())?;
        }
        open_profile_store(database_path)?
            .complete_mailbox_purge(account_id, &purge.remote_mailbox, purge.revision)
            .map_err(|error| error.to_string())?;
    }
    Ok(())
}

/// Deletes the messages the user removed for good before anything is
/// catalogued again. Unsupported servers leave requests queued and normal
/// synchronization continues without re-caching the deferred messages.
async fn delete_messages_on_imap_server(
    database_path: &str,
    account: &MailAccount,
    credential: &StoredMailCredential,
    warnings: &mut Vec<String>,
) -> Result<Vec<RemoteMessageDeletion>, String> {
    let pending = open_profile_store(database_path)?
        .pending_message_deletions(&account.id)
        .map_err(|error| error.to_string())?;
    let (remote, mut finished) = imap_deletions(pending);
    let report = if remote.is_empty() {
        maicenta_mail_connector::DeletionReport::default()
    } else {
        delete_imap_messages(account, credential.connector_credential(), &remote)
            .await
            .map_err(|error| error.to_string())?
    };
    finished.extend(report.deleted);
    open_profile_store(database_path)?
        .complete_message_deletions(&account.id, &finished)
        .map_err(|error| error.to_string())?;
    if let Some(failure) = report.failed.first() {
        return Err(deletion_failed(&failure.error));
    }
    if report.scoped_expunge_unavailable {
        warnings.push(localized(
            "Einzelne E-Mails wurden nur lokal entfernt. Der IMAP-Server unterstützt das gezielte endgültige Löschen nicht; die Aufträge bleiben offen.".into(),
            "Some messages were removed only locally. The IMAP server does not support targeted permanent deletion; the requests remain pending.".into(),
        ));
        return Ok(remote);
    }
    Ok(Vec::new())
}

/// See [`delete_messages_on_imap_server`]. Each message is deleted only in
/// the folder it was last seen in; one that moved elsewhere on the server
/// counts as gone there.
async fn delete_graph_messages(
    database_path: &str,
    account_id: &AccountId,
    access_token: &str,
) -> Result<(), String> {
    let pending = open_profile_store(database_path)?
        .pending_message_deletions(account_id)
        .map_err(|error| error.to_string())?;
    let mut by_folder: Vec<(String, Vec<String>, Vec<String>)> = Vec::new();
    let mut not_addressable = Vec::new();
    for deletion in pending {
        let RemoteMessageIdentity::ProviderId(id) = deletion.identity else {
            not_addressable.push(deletion.message_key);
            continue;
        };
        match by_folder
            .iter_mut()
            .find(|(folder, _, _)| *folder == deletion.remote_mailbox)
        {
            Some((_, ids, keys)) => {
                ids.push(id);
                keys.push(deletion.message_key);
            }
            None => by_folder.push((
                deletion.remote_mailbox,
                vec![id],
                vec![deletion.message_key],
            )),
        }
    }
    open_profile_store(database_path)?
        .complete_message_deletions(account_id, &not_addressable)
        .map_err(|error| error.to_string())?;
    for (folder, ids, keys) in by_folder {
        // Like a folder purge, in portions that fit the request timeout.
        for (ids, keys) in ids.chunks(100).zip(keys.chunks(100)) {
            maicenta_graph_connector::purge_folder(access_token, &folder, ids)
                .await
                .map_err(|error| deletion_failed(&error.to_string()))?;
            open_profile_store(database_path)?
                .complete_message_deletions(account_id, keys)
                .map_err(|error| error.to_string())?;
        }
    }
    Ok(())
}

fn deletion_failed(error: &str) -> String {
    localized(
        format!(
            "Endgültig gelöschte Nachrichten konnten auf dem Server nicht entfernt werden: {error}"
        ),
        format!("Messages deleted for good could not be removed from the server: {error}"),
    )
}

fn purge_failed(remote_mailbox: &str, error: &str) -> String {
    localized(
        format!("Ordner „{remote_mailbox}“ konnte auf dem Server nicht geleert werden: {error}"),
        format!("Folder “{remote_mailbox}” could not be emptied on the server: {error}"),
    )
}

/// Fills in the mailbox sizes of Graph messages that were catalogued without
/// one. Graph's delta listing does not report sizes, so they are looked up
/// separately; a failed lookup is simply repeated on the next pass.
async fn fill_graph_message_sizes(
    database_path: &str,
    account_id: &AccountId,
    access_token: &str,
) -> Result<(), String> {
    let mut wanted: HashMap<String, HashSet<String>> = HashMap::new();
    let mut local_ids = HashMap::new();
    {
        let store = open_profile_store(database_path)?;
        let missing = store
            .messages_without_size(account_id)
            .map_err(|error| error.to_string())?
            .into_iter()
            .collect::<HashSet<_>>();
        if missing.is_empty() {
            return Ok(());
        }
        for metadata in store
            .remote_messages_for_account(account_id)
            .map_err(|error| error.to_string())?
        {
            if !missing.contains(&metadata.message_id) {
                continue;
            }
            let Some(id) = metadata.identity.provider_id() else {
                continue;
            };
            wanted
                .entry(metadata.remote_mailbox.clone())
                .or_default()
                .insert(id.to_owned());
            local_ids.insert(id.to_owned(), metadata.message_id);
        }
    }
    if wanted.is_empty() {
        return Ok(());
    }
    let wanted = wanted
        .into_iter()
        .map(|(folder, ids)| (folder, ids.into_iter().collect()))
        .collect::<Vec<_>>();
    let Ok(sizes) = maicenta_graph_connector::fetch_message_sizes(access_token, &wanted).await
    else {
        return Ok(());
    };
    let sizes = sizes
        .into_iter()
        .filter_map(|(id, size)| Some((local_ids.get(&id)?.clone(), size)))
        .collect::<Vec<_>>();
    open_profile_store(database_path)?
        .record_message_sizes(&sizes)
        .map_err(|error| error.to_string())
}

/// Stores the threading headers fetched for messages cached before they
/// were recorded. A message removed meanwhile is skipped.
fn record_threading_headers(
    store: &mut SqliteMailStore,
    account: &MailAccount,
    headers: Vec<RemoteThreadingHeader>,
) -> Result<(), String> {
    let conversation_header = (account.provider == MailProvider::MicrosoftGraph)
        .then_some(maicenta_graph_connector::CONVERSATION_HEADER);
    for fetched in headers {
        let message_id = MessageId::parse(fetched.local_key).map_err(|error| error.to_string())?;
        let threading = parse_threading_headers(&fetched.header, conversation_header);
        match store.save_message_threading(&message_id, &threading) {
            Ok(()) | Err(maicenta_application::ApplicationError::NotFound) => {}
            Err(error) => return Err(error.to_string()),
        }
    }
    Ok(())
}

fn imap_identities(uid_validity: u32, uids: &[u32]) -> Vec<RemoteMessageIdentity> {
    uids.iter()
        .map(|uid| RemoteMessageIdentity::ImapUid {
            uid_validity,
            uid: *uid,
        })
        .collect()
}

fn cache_remote_message(
    database_path: &str,
    account: &MailAccount,
    remote: CachedRemoteInput,
    message_id: MessageId,
    now: i64,
    store: &mut SqliteMailStore,
    warnings: &mut Vec<String>,
) -> Result<MessageDto, String> {
    let remote_attachment_parts = remote.attachments.clone();
    // Only Graph writes the conversation header; in other mail anybody could.
    let threading = parse_threading_headers(
        &remote.renderable_message,
        (account.provider == MailProvider::MicrosoftGraph)
            .then_some(maicenta_graph_connector::CONVERSATION_HEADER),
    );
    let remote_body_requested = remote.body_requested;
    let remote_body_complete = remote.body_complete;
    let rendered = MessageRenderer
        .render(&remote.renderable_message, RenderPolicy::default())
        .unwrap_or_else(|_| RenderedMessage {
            subject: Some("(Unreadable message)".into()),
            from_address: None,
            from_display_name: None,
            to_recipients: String::new(),
            cc_recipients: String::new(),
            bcc_recipients: String::new(),
            date_ms: None,
            plain_text: Some(
                "This message could not be parsed safely. Its server copy was not changed.".into(),
            ),
            sanitized_html: None,
            blocked_remote_images: 0,
            attachment_count: 0,
            attachments: Vec::new(),
            attachments_complete: true,
        });
    let from_address = rendered
        .from_address
        .unwrap_or_else(|| "unknown@maicenta.invalid".into());
    // Some senders write an empty name, such as `"" <news@example.org>`. It
    // counts as no name: an error here would end the account's whole pass, and
    // the same message would stop every later one as well.
    let sender = rendered
        .from_display_name
        .filter(|name| !name.trim().is_empty());
    let mut plain_text = remote_body_requested
        .then(|| rendered.plain_text.clone())
        .flatten();
    let sanitized_html = remote_body_requested
        .then(|| rendered.sanitized_html.clone())
        .flatten();
    // A message without any text keeps an empty body; `content_complete`
    // tells the app that there is nothing more to fetch.
    if remote_body_requested && plain_text.is_none() && sanitized_html.is_none() {
        plain_text = Some(String::new());
    }
    let preview = if remote_body_requested {
        compact_preview(plain_text.as_deref().unwrap_or("HTML message"), 160)
    } else {
        String::new()
    };
    let from = MailAddress::new(from_address, sender.clone())
        .or_else(|_| MailAddress::new("unknown@maicenta.invalid", sender))
        .map_err(|error| error.to_string())?;
    let summary = MessageSummary {
        id: message_id.clone(),
        account_id: account.id.clone(),
        mailbox_id: remote_mailbox_id(account, &remote.remote_mailbox)?,
        from,
        subject: rendered
            .subject
            .filter(|subject| !subject.trim().is_empty())
            .unwrap_or_else(|| localized("(Kein Betreff)", "(No subject)").into()),
        preview,
        received_at_ms: rendered.date_ms.unwrap_or(now),
        flags: remote.flags,
        has_attachments: rendered.attachment_count > 0 || !remote_attachment_parts.is_empty(),
        size_bytes: remote.size_bytes,
    };
    let body = MessageBody {
        message_id: message_id.clone(),
        plain_text,
        sanitized_html,
    };
    let metadata = RemoteMessageMetadata {
        message_id: message_id.clone(),
        account_id: account.id.clone(),
        remote_mailbox: remote.remote_mailbox,
        identity: remote.identity,
        catalog_complete: remote.catalog_complete,
        body_requested: remote_body_requested,
        body_complete: remote_body_complete,
    };
    let recipients = MessageRecipients {
        message_id: message_id.clone(),
        to: rendered.to_recipients,
        cc: rendered.cc_recipients,
        bcc: rendered.bcc_recipients,
    };
    // Incomplete content is recorded in `metadata`, and the reading pane offers
    // to load the rest, so it is no news for the synchronization report.
    if rendered.attachment_count > 0 && !rendered.attachments_complete {
        warnings.push(localized(
            format!(
                "Nachricht „{}“: Anhänge überschreiten das lokale Limit von 20 Dateien oder 25 MiB und bleiben auf dem Server",
                summary.subject
            ),
            format!(
                "Message “{}”: attachments exceed the local limit of 20 files or 25 MiB and stay on the server",
                summary.subject
            ),
        ));
    }
    let attachments_complete = rendered.attachments_complete;
    let decoded_attachments = rendered
        .attachments
        .into_iter()
        .map(|attachment| OutgoingAttachment {
            file_name: attachment.file_name,
            content_type: attachment.content_type,
            body: attachment.body,
            content_id: None,
        })
        .collect::<Vec<_>>();
    let previous_attachments = store
        .list_attachments(&message_id)
        .map_err(|error| error.to_string())?;
    let reuse_previous_attachments = !remote_body_requested && !previous_attachments.is_empty();
    let mut attachments =
        persist_attachment_objects(Path::new(database_path), &message_id, &decoded_attachments)?;
    if attachments.len() == remote_attachment_parts.len() {
        for (attachment, remote_part) in attachments.iter_mut().zip(&remote_attachment_parts) {
            attachment.remote_section = Some(remote_part.section.clone());
            attachment.transfer_encoding = Some(remote_part.transfer_encoding.clone());
        }
    } else if attachments.is_empty() && !remote_attachment_parts.is_empty() {
        attachments = remote_attachment_parts
            .iter()
            .enumerate()
            .map(|(index, remote_part)| {
                let digest =
                    stable_remote_key(&format!("{}:{}", message_id.as_str(), remote_part.section));
                Ok(MessageAttachment {
                    id: AttachmentId::parse(format!("attachment.remote.{digest}"))
                        .map_err(|error| error.to_string())?,
                    message_id: message_id.clone(),
                    file_name: safe_attachment_file_name(
                        Some(&remote_part.file_name),
                        index + 1,
                        &remote_part.content_type,
                    ),
                    content_type: remote_part.content_type.clone(),
                    size_bytes: remote_part.decoded_size_hint,
                    object_key: None,
                    remote_section: Some(remote_part.section.clone()),
                    transfer_encoding: Some(remote_part.transfer_encoding.clone()),
                })
            })
            .collect::<Result<Vec<_>, String>>()?;
    }
    if reuse_previous_attachments {
        remove_attachment_objects(Path::new(database_path), &attachments);
        attachments.clone_from(&previous_attachments);
    }
    if let Err(error) =
        store.save_remote_message(&summary, &body, &recipients, &metadata, &attachments)
    {
        if !reuse_previous_attachments {
            remove_attachment_objects(Path::new(database_path), &attachments);
        }
        return Err(error.to_string());
    }
    store
        .save_message_threading(&summary.id, &threading)
        .map_err(|error| error.to_string())?;
    if let Some(internet_message_id) = &threading.internet_message_id {
        // The server's copy of a message sent from here replaces the copy
        // that was kept locally until it arrived.
        let local_copies = store
            .local_copies_of(&account.id, internet_message_id)
            .map_err(|error| error.to_string())?;
        if !local_copies.is_empty() {
            let deleted = store
                .delete_messages_permanently(&local_copies)
                .map_err(|error| error.to_string())?;
            remove_attachment_objects(Path::new(database_path), &deleted.removed_attachments);
        }
    }
    // A draft is editable here once its text and every attachment are local.
    let draft_metadata = (summary.flags.contains(&MessageFlag::Draft)
        && metadata.body_requested
        && metadata.body_complete
        && attachments_complete
        && attachments
            .iter()
            .all(|attachment| attachment.object_key.is_some()))
    .then(|| LocalDraftMetadata {
        message_id: summary.id.clone(),
        to: recipients.to.clone(),
        cc: recipients.cc.clone(),
        bcc: recipients.bcc.clone(),
        editor_delta_json: String::new(),
    });
    if let Some(draft) = &draft_metadata {
        store
            .save_synchronized_draft_metadata(draft)
            .map_err(|error| error.to_string())?;
    }
    let draft_synchronized = draft_metadata.is_some();
    if !reuse_previous_attachments {
        remove_attachment_objects(Path::new(database_path), &previous_attachments);
    }
    let dto_id = summary.id.clone();
    let mut dto = message_dto(
        summary,
        body,
        recipients,
        attachments,
        draft_metadata,
        draft_synchronized,
    );
    // The stored state counts: a header-only refresh keeps an earlier text.
    dto.content_complete = content_complete(store, &dto_id)?;
    Ok(dto)
}

/// Derives the stable local message ID from the provider identity.
///
/// IMAP IDs embed the mailbox, UIDVALIDITY, and UID (the inbox keeps its
/// original shorter form for compatibility with existing profiles). Provider
/// IDs are folder-independent, so a message moved on the server keeps the
/// same local ID and only changes its mailbox.
fn remote_message_id(
    account: &MailAccount,
    remote: &CachedRemoteInput,
) -> Result<MessageId, String> {
    let value = match &remote.identity {
        RemoteMessageIdentity::ImapUid { uid_validity, uid } => {
            if remote.mailbox_role == MailboxRole::Inbox {
                format!("{}.{}.{}", account.id, uid_validity, uid)
            } else {
                format!(
                    "{}.{}.{}.{}",
                    account.id,
                    stable_remote_key(&remote.remote_mailbox),
                    uid_validity,
                    uid
                )
            }
        }
        RemoteMessageIdentity::ProviderId(id) => {
            format!("{}.graph.{}", account.id, stable_remote_key(id))
        }
    };
    MessageId::parse(value).map_err(|error| error.to_string())
}

fn mail_account_from_input(input: MailAccountInput) -> Result<MailAccount, String> {
    let id = AccountId::parse(input.id).map_err(|error| error.to_string())?;
    if id.as_str() == DEMO_ACCOUNT_ID {
        return Err("the reserved local profile identifier cannot be used".into());
    }
    let provider = parse_mail_provider(&input.provider)?;
    let display_name = validated_text(input.display_name, "account display name", 100)?;
    let sender_name = input
        .sender_name
        .map(|name| name.trim().to_owned())
        .filter(|name| !name.is_empty())
        .map(|name| validated_text(name, "sender name", 255))
        .transpose()?;
    let imap_host = validated_server_name(input.imap_host, "IMAP server")?;
    let smtp_host = validated_server_name(input.smtp_host, "SMTP server")?;
    let imap_username = validated_text(input.imap_username, "IMAP username", 320)?;
    let smtp_username = validated_text(input.smtp_username, "SMTP username", 320)?;
    if input.imap_port == 0 || input.smtp_port == 0 {
        return Err("mail server ports must be between 1 and 65535".into());
    }
    let aliases = sender_aliases_from_input(input.aliases, input.email.trim())?;
    Ok(MailAccount {
        id,
        provider,
        email: MailAddress::new(input.email, sender_name).map_err(|error| error.to_string())?,
        display_name,
        imap_host,
        imap_port: input.imap_port,
        imap_security: parse_transport_security(&input.imap_security)?,
        imap_username,
        smtp_host,
        smtp_port: input.smtp_port,
        smtp_security: parse_transport_security(&input.smtp_security)?,
        smtp_username,
        aliases,
        last_sync_at_ms: None,
    })
}

const MAX_SENDER_ALIASES: usize = 50;

/// Validates the alias list of an account input. Blank rows are ignored,
/// duplicates and the primary address are dropped, and each address must be
/// a plausible mailbox. The provider remains the authority on whether it
/// accepts an alias; MAICENTA only prevents malformed `From` headers.
fn sender_aliases_from_input(
    aliases: Vec<SenderAliasDto>,
    primary: &str,
) -> Result<Vec<MailAddress>, String> {
    let mut validated: Vec<MailAddress> = Vec::new();
    for alias in aliases {
        let address = alias.address.trim().to_owned();
        if address.is_empty() {
            continue;
        }
        if address.len() > 320 || address.chars().any(char::is_control) {
            return Err(format!("alias {address} is not a valid email address"));
        }
        let display_name = alias
            .display_name
            .map(|name| name.trim().to_owned())
            .filter(|name| !name.is_empty());
        if let Some(name) = &display_name {
            if name.chars().count() > 100 || name.chars().any(char::is_control) {
                return Err(format!("the display name of alias {address} is invalid"));
            }
        }
        let parsed = MailAddress::new(address.clone(), display_name)
            .map_err(|_| format!("alias {address} is not a valid email address"))?;
        if parsed.address().eq_ignore_ascii_case(primary)
            || validated
                .iter()
                .any(|existing| existing.address().eq_ignore_ascii_case(parsed.address()))
        {
            continue;
        }
        validated.push(parsed);
    }
    if validated.len() > MAX_SENDER_ALIASES {
        return Err(format!(
            "at most {MAX_SENDER_ALIASES} aliases are supported"
        ));
    }
    Ok(validated)
}

fn parse_mail_provider(value: &str) -> Result<MailProvider, String> {
    match value {
        PROVIDER_IMAP => Ok(MailProvider::ImapSmtp),
        PROVIDER_MICROSOFT_GRAPH => Ok(MailProvider::MicrosoftGraph),
        _ => Err("mail provider must be imap or microsoft_graph".into()),
    }
}

const fn mail_provider_name(value: MailProvider) -> &'static str {
    match value {
        MailProvider::ImapSmtp => PROVIDER_IMAP,
        MailProvider::MicrosoftGraph => PROVIDER_MICROSOFT_GRAPH,
    }
}

fn parse_transport_security(value: &str) -> Result<TransportSecurity, String> {
    match value {
        "tls" => Ok(TransportSecurity::Tls),
        "starttls" => Ok(TransportSecurity::StartTls),
        _ => Err("transport security must be tls or starttls".into()),
    }
}

fn transport_security_name(value: TransportSecurity) -> &'static str {
    match value {
        TransportSecurity::Tls => "tls",
        TransportSecurity::StartTls => "starttls",
    }
}

fn validated_server_name(value: String, field: &str) -> Result<String, String> {
    let value = validated_text(value, field, 253)?;
    if value.contains(char::is_whitespace) || value.contains('/') || value.contains(':') {
        Err(format!("{field} must be a hostname without scheme or port"))
    } else {
        Ok(value)
    }
}

/// Most categories a task may have. Servers hold more only in odd cases.
const MAX_TASK_CATEGORIES: usize = 50;
/// Longest category name; Outlook's limit is the same.
const MAX_CATEGORY_LENGTH: usize = 255;
/// Longest free-text note accepted for events, tasks, and contacts.
const MAX_NOTES_LENGTH: usize = 10_000;
/// Longest reminder lead time: four weeks.
const MAX_REMINDER_MINUTES: u32 = 40_320;
/// Email addresses, phone numbers, or postal addresses per contact.
const MAX_CONTACT_DETAILS: usize = 10;

/// Trims an optional text and treats a blank value as absent.
fn optional_text(
    value: Option<String>,
    field: &str,
    maximum: usize,
) -> Result<Option<String>, String> {
    match value {
        Some(value) if !value.trim().is_empty() => validated_text(value, field, maximum).map(Some),
        _ => Ok(None),
    }
}

/// Trims one line of a postal address; blank lines are kept as empty.
fn bounded_line(value: String, field: &str, maximum: usize) -> Result<String, String> {
    let trimmed = value.trim();
    if trimmed.chars().count() > maximum {
        return Err(format!("{field} must contain at most {maximum} characters"));
    }
    Ok(trimmed.to_owned())
}

fn is_iso_calendar_date(value: &str) -> bool {
    let bytes = value.as_bytes();
    if bytes.len() != 10 || bytes[4] != b'-' || bytes[7] != b'-' {
        return false;
    }
    let digits = |range: std::ops::Range<usize>| {
        value[range.clone()]
            .bytes()
            .all(|byte| byte.is_ascii_digit())
    };
    if !(digits(0..4) && digits(5..7) && digits(8..10)) {
        return false;
    }
    let month: u32 = value[5..7].parse().unwrap_or(0);
    let day: u32 = value[8..10].parse().unwrap_or(0);
    (1..=12).contains(&month) && (1..=31).contains(&day)
}

fn parse_task_status(value: &str) -> Result<TaskStatus, String> {
    match value {
        "not_started" => Ok(TaskStatus::NotStarted),
        "in_progress" => Ok(TaskStatus::InProgress),
        "waiting" => Ok(TaskStatus::Waiting),
        "deferred" => Ok(TaskStatus::Deferred),
        "completed" => Ok(TaskStatus::Completed),
        other => Err(format!("unknown task status {other}")),
    }
}

pub(crate) fn task_status_key(status: TaskStatus) -> &'static str {
    match status {
        TaskStatus::NotStarted => "not_started",
        TaskStatus::InProgress => "in_progress",
        TaskStatus::Waiting => "waiting",
        TaskStatus::Deferred => "deferred",
        TaskStatus::Completed => "completed",
    }
}

fn parse_task_priority(value: &str) -> Result<TaskPriority, String> {
    match value {
        "low" => Ok(TaskPriority::Low),
        "normal" => Ok(TaskPriority::Normal),
        "high" => Ok(TaskPriority::High),
        other => Err(format!("unknown task priority {other}")),
    }
}

pub(crate) fn task_priority_key(priority: TaskPriority) -> &'static str {
    match priority {
        TaskPriority::Low => "low",
        TaskPriority::Normal => "normal",
        TaskPriority::High => "high",
    }
}

fn parse_contact_label(value: &str) -> Result<ContactLabel, String> {
    match value {
        "work" => Ok(ContactLabel::Work),
        "home" => Ok(ContactLabel::Home),
        "mobile" => Ok(ContactLabel::Mobile),
        "fax" => Ok(ContactLabel::Fax),
        "other" => Ok(ContactLabel::Other),
        other => Err(format!("unknown contact label {other}")),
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

/// The names as tasks store them, within the limits of their number and
/// length.
fn validated_categories(names: &[String]) -> Result<Vec<String>, String> {
    let categories = normalized_categories(names);
    if categories.len() > MAX_TASK_CATEGORIES {
        return Err(format!(
            "a task has at most {MAX_TASK_CATEGORIES} categories"
        ));
    }
    if categories
        .iter()
        .any(|name| name.chars().count() > MAX_CATEGORY_LENGTH)
    {
        return Err(format!(
            "a category must contain at most {MAX_CATEGORY_LENGTH} characters"
        ));
    }
    Ok(categories)
}

fn validated_text(value: String, field: &str, maximum: usize) -> Result<String, String> {
    let trimmed = value.trim();
    if trimmed.is_empty() || trimmed.chars().count() > maximum {
        Err(format!("{field} must contain 1 to {maximum} characters"))
    } else {
        Ok(trimmed.to_owned())
    }
}

fn remote_mailbox_id(account: &MailAccount, remote_name: &str) -> Result<MailboxId, String> {
    MailboxId::parse(format!(
        "{}.mailbox.{}",
        account.id,
        stable_remote_key(remote_name)
    ))
    .map_err(|error| error.to_string())
}

fn compact_preview(value: &str, maximum: usize) -> String {
    let normalized = value.split_whitespace().collect::<Vec<_>>().join(" ");
    if normalized.chars().count() <= maximum {
        normalized
    } else {
        format!("{}…", normalized.chars().take(maximum).collect::<String>())
    }
}

pub(crate) fn current_timestamp_ms() -> Result<i64, String> {
    let milliseconds = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|error| error.to_string())?
        .as_millis();
    i64::try_from(milliseconds).map_err(|error| error.to_string())
}

fn validated_display_name(value: String) -> Result<String, String> {
    let trimmed = value.trim();
    if trimmed.is_empty() || trimmed.chars().count() > 100 {
        Err("mailbox display name must contain 1 to 100 characters".into())
    } else {
        Ok(trimmed.to_owned())
    }
}

fn load_snapshot(store: &SqliteMailStore) -> Result<WorkspaceSnapshot, String> {
    let mail_accounts = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?;
    let offline_policies = store
        .offline_mail_policies()
        .map_err(|error| error.to_string())?
        .into_iter()
        .collect::<HashMap<_, _>>();
    let mail_account_dtos = mail_accounts
        .iter()
        .cloned()
        .map(|account| {
            let offline = offline_policies
                .get(&account.id)
                .copied()
                .unwrap_or_default();
            let provider = store
                .get(&account.id, OAUTH_PROVIDER_KEY)
                .map_err(|error| error.to_string())?;
            let calendar_access_missing = account.provider == MailProvider::MicrosoftGraph
                && !graph_calendar_access(store, &account.id)?;
            let mut dto = mail_account_dto(account, provider);
            dto.calendar_access_missing = calendar_access_missing;
            dto.offline_period = offline.period.as_str().into();
            dto.offline_attachments = offline.attachments;
            Ok(dto)
        })
        .collect::<Result<Vec<_>, String>>()?;
    let mut account_ids =
        vec![AccountId::parse(DEMO_ACCOUNT_ID).map_err(|error| error.to_string())?];
    account_ids.extend(mail_accounts.iter().map(|account| account.id.clone()));
    let mut mailboxes = Vec::new();
    for account_id in account_ids {
        mailboxes.extend(
            store
                .list_mailboxes(&account_id)
                .map_err(|error| error.to_string())?,
        );
    }
    let known_mailbox_ids = mailboxes
        .iter()
        .map(|mailbox| mailbox.id.as_str())
        .collect::<HashSet<_>>();
    let favorite_mailbox_ids = match store
        .favorite_mailbox_ids()
        .map_err(|error| error.to_string())?
    {
        Some(ids) => ids
            .into_iter()
            .filter(|id| known_mailbox_ids.contains(id.as_str()))
            .map(|id| id.to_string())
            .collect(),
        None => mailboxes
            .iter()
            .filter(|mailbox| {
                matches!(
                    mailbox.role,
                    MailboxRole::Inbox | MailboxRole::Drafts | MailboxRole::Sent
                )
            })
            .take(3)
            .map(|mailbox| mailbox.id.to_string())
            .collect(),
    };
    // Folder-pane group headers (Favorites, one per account) share this
    // preference under the reserved `group.` prefix; they are not mailboxes
    // and therefore bypass the known-mailbox filter.
    let collapsed_mailbox_ids = store
        .collapsed_mailbox_ids()
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|id| {
            id.as_str().starts_with(COLLAPSED_GROUP_PREFIX)
                || known_mailbox_ids.contains(id.as_str())
        })
        .map(|id| id.to_string())
        .collect();
    let mailbox_order_ids = store
        .mailbox_order_ids()
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|id| known_mailbox_ids.contains(id.as_str()))
        .map(|id| id.to_string())
        .collect();
    let mut messages = Vec::new();
    let mut marked_messages = Vec::new();

    for mailbox in &mailboxes {
        let summaries = store
            .list_message_page(&mailbox.id, 0, INITIAL_MESSAGES_PER_MAILBOX)
            .map_err(|error| error.to_string())?;
        messages.extend(message_dtos(store, summaries)?);
        if usize::try_from(mailbox.total_count).unwrap_or(usize::MAX) > INITIAL_MESSAGES_PER_MAILBOX
        {
            let marked = store
                .list_marked_messages(
                    &mailbox.id,
                    INITIAL_MESSAGES_PER_MAILBOX,
                    MARKED_MESSAGES_PER_MAILBOX,
                )
                .map_err(|error| error.to_string())?;
            marked_messages.extend(message_dtos(store, marked)?);
        }
    }

    let spaces: Vec<SpaceDto> = store
        .spaces()
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(SpaceDto::from)
        .collect();
    // A deleted space must not keep the workspace filtered.
    let active_space_id = store
        .active_space_id()
        .map_err(|error| error.to_string())?
        .filter(|id| spaces.iter().any(|space| &space.id == id));
    let pane_widths = store.pane_widths().map_err(|error| error.to_string())?;
    Ok(WorkspaceSnapshot {
        spaces,
        active_space_id,
        dark_mode_enabled: store
            .dark_mode_enabled()
            .map_err(|error| error.to_string())?,
        folder_pane_width: pane_widths.map(|widths| u32::from(widths.folder_pane)),
        message_list_width: pane_widths.map(|widths| u32::from(widths.message_list)),
        favorite_mailbox_ids,
        collapsed_mailbox_ids,
        mailbox_order_ids,
        account_order_ids: store
            .account_order_ids()
            .map_err(|error| error.to_string())?
            .into_iter()
            .map(|id| id.to_string())
            .collect(),
        mailboxes: mailboxes.into_iter().map(mailbox_dto).collect(),
        messages,
        marked_messages,
        calendar_events: store
            .list_calendar_events()
            .map_err(|error| error.to_string())?
            .into_iter()
            .map(calendar_event_dto)
            .collect(),
        tasks: store
            .list_tasks()
            .map_err(|error| error.to_string())?
            .into_iter()
            .map(task_dto)
            .collect(),
        contacts: store
            .list_contacts()
            .map_err(|error| error.to_string())?
            .into_iter()
            .map(contact_dto)
            .collect(),
        mail_accounts: mail_account_dtos,
        dav_accounts: store
            .list_dav_accounts()
            .map_err(|error| error.to_string())?
            .into_iter()
            .map(dav_account_dto)
            .collect(),
        collections: store
            .list_dav_collections()
            .map_err(|error| error.to_string())?
            .into_iter()
            .map(collection_dto)
            .collect(),
        sync_warnings: Vec::new(),
        catalog_messages_remaining: 0,
        mailboxes_remaining: 0,
        delta_mailboxes_synchronized: 0,
        full_mailboxes_reconciled: 0,
        qresync_mailboxes_synchronized: 0,
        offline_items_remaining: 0,
        pending_mail_operations: store
            .pending_mail_mutation_count()
            .map_err(|error| error.to_string())?,
    })
}

fn message_dtos(
    store: &SqliteMailStore,
    summaries: Vec<MessageSummary>,
) -> Result<Vec<MessageDto>, String> {
    let synchronized_drafts = synchronized_draft_ids(store, &summaries)?;
    summaries
        .into_iter()
        .map(|summary| {
            let body = store
                .message_body(&summary.id)
                .map_err(|error| error.to_string())?;
            let attachments = store
                .list_attachments(&summary.id)
                .map_err(|error| error.to_string())?;
            let recipients = store
                .message_recipients(&summary.id)
                .map_err(|error| error.to_string())?;
            let draft = store
                .local_draft_metadata(&summary.id)
                .map_err(|error| error.to_string())?;
            let draft_synchronized = synchronized_drafts.contains(summary.id.as_str());
            let complete = content_complete(store, &summary.id)?;
            let mut dto = message_dto(
                summary,
                body,
                recipients,
                attachments,
                draft,
                draft_synchronized,
            );
            dto.content_complete = complete;
            Ok(dto)
        })
        .collect()
}

fn synchronized_draft_ids(
    store: &SqliteMailStore,
    summaries: &[MessageSummary],
) -> Result<HashSet<String>, String> {
    let account_ids = summaries
        .iter()
        .filter(|summary| summary.flags.contains(&MessageFlag::Draft))
        .map(|summary| summary.account_id.clone())
        .collect::<HashSet<_>>();
    let mut remote_ids = HashSet::new();
    let mut pending_ids = HashSet::new();
    for account_id in account_ids {
        remote_ids.extend(
            store
                .remote_messages_for_account(&account_id)
                .map_err(|error| error.to_string())?
                .into_iter()
                .map(|remote| remote.message_id.to_string()),
        );
        pending_ids.extend(
            store
                .pending_draft_operations(&account_id)
                .map_err(|error| error.to_string())?
                .into_iter()
                .map(|pending| pending.message_id.to_string()),
        );
    }
    remote_ids.retain(|message_id| !pending_ids.contains(message_id));
    Ok(remote_ids)
}

fn mailbox_dto(mailbox: Mailbox) -> MailboxDto {
    MailboxDto {
        id: mailbox.id.to_string(),
        account_id: mailbox.account_id.to_string(),
        display_name: mailbox.display_name,
        role: mailbox_role_name(mailbox.role).into(),
        unread_count: mailbox.unread_count,
        total_count: mailbox.total_count,
    }
}

/// What earlier versions stored as the text of a message without any.
const LEGACY_NO_TEXT_PLACEHOLDER: &str = "Message without a displayable text body.";

/// Whether the stored text of a message is the server's complete text.
/// Local messages are always complete.
pub(crate) fn content_complete(
    store: &SqliteMailStore,
    message_id: &MessageId,
) -> Result<bool, String> {
    match store.remote_message_metadata(message_id) {
        Ok(metadata) => Ok(metadata.body_requested && metadata.body_complete),
        Err(maicenta_application::ApplicationError::NotFound) => Ok(true),
        Err(error) => Err(error.to_string()),
    }
}

fn message_dto(
    summary: MessageSummary,
    body: MessageBody,
    recipients: MessageRecipients,
    attachments: Vec<MessageAttachment>,
    draft_metadata: Option<LocalDraftMetadata>,
    draft_synchronized: bool,
) -> MessageDto {
    let unread = summary.is_unread();
    let flagged = summary.flags.contains(&MessageFlag::Flagged);
    let answered = summary.flags.contains(&MessageFlag::Answered);
    let forwarded = summary.flags.contains(&MessageFlag::Forwarded);
    let draft = summary.flags.contains(&MessageFlag::Draft);
    // Older versions stored this English placeholder for mail without text;
    // the app now says so in its own language.
    let mut body = body;
    if body.sanitized_html.is_none()
        && body.plain_text.as_deref() == Some(LEGACY_NO_TEXT_PLACEHOLDER)
    {
        body.plain_text = Some(String::new());
    }
    let mut summary = summary;
    if summary.preview == LEGACY_NO_TEXT_PLACEHOLDER {
        summary.preview.clear();
    }
    let plain_text = body.plain_text.clone().unwrap_or_default();
    let sender = summary
        .from
        .display_name()
        .unwrap_or(summary.from.address())
        .to_owned();
    let body = body
        .sanitized_html
        .or_else(|| body.plain_text.map(|text| plain_text_as_html(&text)))
        .unwrap_or_default();
    let editable_draft = draft_metadata.is_some();
    let (draft_to, draft_cc, draft_bcc, editor_delta_json) = draft_metadata.map_or_else(
        || (String::new(), String::new(), String::new(), String::new()),
        |metadata| {
            (
                metadata.to,
                metadata.cc,
                metadata.bcc,
                metadata.editor_delta_json,
            )
        },
    );

    MessageDto {
        id: summary.id.to_string(),
        account_id: summary.account_id.to_string(),
        mailbox_id: summary.mailbox_id.to_string(),
        sender,
        email: summary.from.address().to_owned(),
        subject: summary.subject,
        preview: summary.preview,
        body,
        plain_text,
        received_at_ms: summary.received_at_ms,
        unread,
        flagged,
        answered,
        forwarded,
        draft,
        editable_draft,
        draft_synchronized,
        draft_to,
        draft_cc,
        draft_bcc,
        to_recipients: recipients.to,
        cc_recipients: recipients.cc,
        bcc_recipients: recipients.bcc,
        editor_delta_json,
        has_attachment: summary.has_attachments,
        size_bytes: summary
            .size_bytes
            .map(|size| u32::try_from(size).unwrap_or(u32::MAX)),
        content_complete: true,
        attachments: attachments
            .into_iter()
            .map(|attachment| {
                let available_locally = attachment.is_available_locally();
                MessageAttachmentDto {
                    id: attachment.id.to_string(),
                    file_name: attachment.file_name,
                    content_type: attachment.content_type,
                    size_bytes: u32::try_from(attachment.size_bytes).unwrap_or(u32::MAX),
                    available_locally,
                }
            })
            .collect(),
    }
}

fn calendar_event_dto(event: CalendarEvent) -> CalendarEventDto {
    CalendarEventDto {
        id: event.id.to_string(),
        title: event.title,
        starts_at_ms: event.starts_at_ms,
        ends_at_ms: event.ends_at_ms,
        all_day: event.all_day,
        location: event.location,
        description: event.description,
        reminder_minutes_before: event.reminder_minutes_before,
        reminder_dismissed_through_ms: event.reminder_dismissed_through_ms,
        recurrence: event.recurrence.map(recurrence_dto),
        exception_dates: event.exception_dates,
        collection_id: event.sync.collection_id.map(|id| id.to_string()),
    }
}

fn dav_account_dto(account: DavAccount) -> DavAccountDto {
    DavAccountDto {
        id: account.id.to_string(),
        display_name: account.display_name,
        server_url: account.server_url,
        username: account.username,
        last_sync_at_ms: account.last_sync_at_ms,
    }
}

fn collection_dto(collection: DavCollection) -> CollectionDto {
    CollectionDto {
        id: collection.id.to_string(),
        account_id: collection.account_id.to_string(),
        kind: match collection.kind {
            CollectionKind::Calendar => "calendar",
            CollectionKind::TaskList => "task_list",
            CollectionKind::AddressBook => "address_book",
        }
        .to_owned(),
        display_name: collection.display_name,
        color: collection.color,
        enabled: collection.enabled,
    }
}

fn task_dto(task: TaskItem) -> TaskDto {
    TaskDto {
        id: task.id.to_string(),
        title: task.title,
        description: task.description,
        starts_at_ms: task.starts_at_ms,
        due_at_ms: task.due_at_ms,
        status: task_status_key(task.status).to_owned(),
        priority: task_priority_key(task.priority).to_owned(),
        reminder_at_ms: task.reminder_at_ms,
        reminder_dismissed: task.reminder_dismissed,
        completed_at_ms: task.completed_at_ms,
        categories: task.categories.unwrap_or_default(),
        collection_id: task.sync.collection_id.map(|id| id.to_string()),
    }
}

fn contact_dto(contact: Contact) -> ContactDto {
    ContactDto {
        id: contact.id.to_string(),
        name: contact.name,
        company: contact.company,
        job_title: contact.job_title,
        emails: contact
            .emails
            .into_iter()
            .map(|email| ContactEmailDto {
                label: contact_label_key(email.label).to_owned(),
                address: email.address.address().to_owned(),
            })
            .collect(),
        phones: contact
            .phones
            .into_iter()
            .map(|phone| ContactPhoneDto {
                label: contact_label_key(phone.label).to_owned(),
                number: phone.number,
            })
            .collect(),
        addresses: contact
            .addresses
            .into_iter()
            .map(|address| ContactAddressDto {
                label: contact_label_key(address.label).to_owned(),
                street: address.street,
                postal_code: address.postal_code,
                city: address.city,
                country: address.country,
            })
            .collect(),
        birthday: contact.birthday,
        website: contact.website,
        notes: contact.notes,
        collection_id: contact.sync.collection_id.map(|id| id.to_string()),
    }
}

fn mail_account_dto(account: MailAccount, oauth_provider: Option<String>) -> MailAccountDto {
    let authentication = if oauth_provider.is_some() {
        "oauth2"
    } else {
        "password"
    };
    MailAccountDto {
        id: account.id.to_string(),
        provider: mail_provider_name(account.provider).into(),
        display_name: account.display_name,
        email: account.email.address().to_owned(),
        imap_host: account.imap_host,
        imap_port: account.imap_port,
        imap_security: transport_security_name(account.imap_security).into(),
        imap_username: account.imap_username,
        smtp_host: account.smtp_host,
        smtp_port: account.smtp_port,
        smtp_security: transport_security_name(account.smtp_security).into(),
        smtp_username: account.smtp_username,
        sender_name: account.email.display_name().map(str::to_owned),
        authentication: authentication.into(),
        oauth_provider,
        aliases: account
            .aliases
            .into_iter()
            .map(|alias| SenderAliasDto {
                address: alias.address().to_owned(),
                display_name: alias.display_name().map(str::to_owned),
            })
            .collect(),
        last_sync_at_ms: account.last_sync_at_ms,
        calendar_access_missing: false,
        offline_period: OfflineMailPeriod::default().as_str().into(),
        offline_attachments: false,
    }
}

/// Creates the standard folders of the local area and a single welcome
/// message that walks a new user through the first steps.
fn seed_local_area(store: &mut SqliteMailStore, account_id: &AccountId) -> Result<(), String> {
    let inbox_id = MailboxId::parse(DEMO_INBOX_ID).map_err(|error| error.to_string())?;
    let mailboxes = [
        local_mailbox(
            account_id,
            &inbox_id,
            localized("Posteingang", "Inbox"),
            MailboxRole::Inbox,
            1,
            1,
        ),
        local_mailbox(
            account_id,
            &MailboxId::parse("personal.drafts").map_err(|error| error.to_string())?,
            localized("Entwürfe", "Drafts"),
            MailboxRole::Drafts,
            0,
            0,
        ),
        local_mailbox(
            account_id,
            &MailboxId::parse("personal.sent").map_err(|error| error.to_string())?,
            localized("Gesendet", "Sent"),
            MailboxRole::Sent,
            0,
            0,
        ),
        local_mailbox(
            account_id,
            &MailboxId::parse("personal.archive").map_err(|error| error.to_string())?,
            localized("Archiv", "Archive"),
            MailboxRole::Archive,
            0,
            0,
        ),
        local_mailbox(
            account_id,
            &MailboxId::parse("personal.trash").map_err(|error| error.to_string())?,
            localized("Papierkorb", "Trash"),
            MailboxRole::Trash,
            0,
            0,
        ),
    ];
    store
        .save_mailboxes(&mailboxes)
        .map_err(|error| error.to_string())?;

    let (summary, body) = welcome_message(account_id, &inbox_id, current_timestamp_ms()?)?;
    store
        .save_summaries(&[summary])
        .map_err(|error| error.to_string())?;
    store.save_body(&body).map_err(|error| error.to_string())
}

fn local_mailbox(
    account_id: &AccountId,
    id: &MailboxId,
    display_name: &str,
    role: MailboxRole,
    unread_count: u32,
    total_count: u32,
) -> Mailbox {
    Mailbox {
        id: id.clone(),
        account_id: account_id.clone(),
        display_name: display_name.into(),
        remote_name: None,
        role,
        unread_count,
        total_count,
    }
}

const WELCOME_TEXT_GERMAN: &str = "Hallo,

schön, dass du die Beta von MAICENTA ausprobierst. Diese Nachricht liegt nur in deinem lokalen Profil; sie wurde nicht verschickt und kann jederzeit gelöscht werden.

So legst du los:

1. Konto hinzufügen
Datei → Kontoeinstellungen → „Konto hinzufügen“. Gib deine E-Mail-Adresse ein. MAICENTA erkennt Microsoft 365, Google und IMAP/SMTP und schlägt die passende Anmeldung vor. Gmail-Konten richtest du in dieser Beta über IMAP mit einem App-Passwort ein.

2. Ordner und Favoriten
Links stehen deine Konten mit ihren Ordnern. Ziehe einen Ordner in die Favoriten, um ihn oben schnell zu erreichen, und Nachrichten auf einen Ordner, um sie zu verschieben.

3. Suchen
Das Suchfeld oben durchsucht Betreff, Absender und Empfänger aller Konten.

4. Kalender, Aufgaben und Kontakte
Unten links wechselst du zwischen den Modulen. Diese Daten liegen bisher nur lokal.

5. Profil sichern
Alles bleibt verschlüsselt auf deinem Rechner. Unter Datei → Import/Export erstellst du eine passwortgeschützte Sicherung, die du auf einem anderen Rechner wiederherstellen kannst. Lege vor jedem Beta-Update eine an.

Externe Bilder und Skripte in E-Mails werden standardmäßig blockiert.

Fehler gefunden oder eine Idee? Unter Datei → Optionen → „Über MAICENTA“ kopierst du die Diagnosezeile für einen Fehlerbericht auf https://github.com/Tim0theus/maicenta/issues.

Viel Spaß
Das MAICENTA Team";

const WELCOME_TEXT_ENGLISH: &str = "Hello,

thank you for trying the MAICENTA beta. This message exists only in your local profile; it was never sent and you can delete it at any time.

Getting started:

1. Add an account
File → Account settings → “Add account”. Enter your email address. MAICENTA recognizes Microsoft 365, Google, and IMAP/SMTP and suggests the right sign-in. In this beta, set up Gmail accounts through IMAP with an app password.

2. Folders and favorites
Your accounts and their folders are on the left. Drag a folder into Favorites to reach it quickly at the top, and drag messages onto a folder to move them.

3. Search
The search field at the top searches subject, sender, and recipients across all accounts.

4. Calendar, tasks, and contacts
Switch between the modules at the bottom left. This data is stored locally for now.

5. Back up your profile
Everything stays encrypted on your computer. Under File → Import/Export you create a password-protected backup that you can restore on another computer. Create one before every beta update.

External images and scripts in emails are blocked by default.

Found a bug or have an idea? Under File → Options → “About MAICENTA” you can copy the diagnostic line for a bug report at https://github.com/Tim0theus/maicenta/issues.

Enjoy
The MAICENTA Team";

fn welcome_message(
    account_id: &AccountId,
    mailbox_id: &MailboxId,
    received_at_ms: i64,
) -> Result<(MessageSummary, MessageBody), String> {
    let message_id = MessageId::parse("local.welcome").map_err(|error| error.to_string())?;
    Ok((
        MessageSummary {
            id: message_id.clone(),
            account_id: account_id.clone(),
            mailbox_id: mailbox_id.clone(),
            from: MailAddress::new("hello@maicenta.local", Some("MAICENTA Team".into()))
                .map_err(|error| error.to_string())?,
            subject: localized("Willkommen bei MAICENTA", "Welcome to MAICENTA").into(),
            preview: localized(
                "Die ersten Schritte: Konto hinzufügen, Ordner, Suche und Sicherung.",
                "Getting started: add an account, folders, search, and backup.",
            )
            .into(),
            received_at_ms,
            flags: vec![],
            has_attachments: false,
            size_bytes: None,
        },
        MessageBody {
            message_id,
            plain_text: Some(localized(WELCOME_TEXT_GERMAN, WELCOME_TEXT_ENGLISH).into()),
            sanitized_html: None,
        },
    ))
}

pub(crate) fn plain_text_as_html(text: &str) -> String {
    let escaped = text
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#39;")
        .replace("\r\n", "\n")
        .replace('\r', "\n")
        .replace('\n', "<br>");
    format!("<div style=\"font-family:Arial;font-size:14px;line-height:1.55\">{escaped}</div>")
}

pub(crate) const fn mailbox_role_name(role: MailboxRole) -> &'static str {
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

#[cfg(test)]
mod tests {
    use std::{
        fs,
        path::PathBuf,
        sync::atomic::{AtomicBool, AtomicU64, Ordering},
        time::SystemTime,
    };

    use super::{
        ACCOUNT_PASSWORD_KEY, ContactAddressDto, ContactEmailDto, ContactPhoneDto,
        GOOGLE_TOKEN_ENDPOINT, LocalCalendarEventInput, LocalContactInput, LocalMessageInput,
        LocalTaskInput, MICROSOFT_TOKEN_ENDPOINT, MailAccountInput, OAUTH_CLIENT_SECRET_KEY,
        OAUTH_REFRESH_TOKEN_KEY, OAuthTokenInput, RecurrenceDto, SentMessageDto,
        attachment_content_type, attachment_object_path, cache_remote_message,
        create_local_mailbox, delete_local_calendar_event, delete_local_contact,
        delete_local_mailbox, delete_local_task, export_local_attachment, export_profile,
        import_profile, load_conversation, load_mailbox_messages, load_outgoing_attachments,
        mail_account_from_input, oauth_refresh_form, open_profile_store, open_workspace,
        remote_mailbox_id, remote_message_id, rename_local_mailbox, save_account_order,
        save_collapsed_mailboxes, save_dark_mode, save_favorite_mailboxes,
        save_local_calendar_event, save_local_contact, save_local_message, save_local_task,
        save_mail_account, save_mail_account_aliases, save_mailbox_order, save_oauth_mail_account,
        search_profile_messages, synchronize_mail_accounts_until, update_local_message,
    };
    use super::{
        ServerSearchReport, cancel_server_search, download_offline_mail_until, offline_since,
        save_offline_mail_policy, search_server_messages_until,
    };
    use maicenta_application::{
        MailAccountStore, MailStore, MailSyncStore, MessageThreadStore, SearchQuery, SecretStore,
    };
    use maicenta_domain::{
        AccountId, MailAddress, Mailbox, MailboxId, MailboxRole, MessageFlag, MessageId,
        OfflineMailPeriod,
    };
    use maicenta_graph_connector::GraphMessage;
    use maicenta_mail_connector::{RemoteAttachmentPart, RemoteMessage};

    use super::{
        CachedRemoteInput, DEMO_ACCOUNT_ID, DEMO_INBOX_ID, SenderAliasDto,
        sender_aliases_from_input, welcome_message,
    };

    static NEXT_DATABASE_ID: AtomicU64 = AtomicU64::new(0);

    fn local_draft_input(
        id: &str,
        subject: &str,
        attachment_paths: Vec<String>,
        retained_attachment_ids: Vec<String>,
    ) -> LocalMessageInput {
        LocalMessageInput {
            id: id.into(),
            account_id: "personal".into(),
            mailbox_id: "personal.drafts".into(),
            sender: "Entwurf".into(),
            email: "demo@maicenta.local".into(),
            subject: subject.into(),
            preview: "Bearbeitbarer Entwurf".into(),
            plain_text: "Bearbeitbarer Entwurf".into(),
            html_text: "<p><strong>Bearbeitbarer Entwurf</strong></p>".into(),
            attachment_paths,
            retained_attachment_ids,
            draft_to: "anna@example.org".into(),
            draft_cc: "copy@example.org".into(),
            draft_bcc: String::new(),
            editor_delta_json:
                "[{\"insert\":\"Bearbeitbarer Entwurf\",\"attributes\":{\"bold\":true}},{\"insert\":\"\\n\"}]"
                    .into(),
            received_at_ms: 1_785_830_400_000,
            unread: false,
            flagged: false,
            draft: true,
            has_attachment: true,
            sent_as: None,
            inline_images: Vec::new(),
        }
    }

    #[test]
    fn seeds_then_reloads_the_same_workspace() {
        let path = temporary_database_path();
        let first = open_workspace(path.to_string_lossy().into_owned()).expect("first open");
        let second = open_workspace(path.to_string_lossy().into_owned()).expect("second open");

        assert_eq!(first.mailboxes.len(), 5);
        assert_eq!(first.messages.len(), 1);
        assert!(first.calendar_events.is_empty(), "no sample events");
        assert!(first.tasks.is_empty(), "no sample tasks");
        assert!(first.contacts.is_empty(), "no sample contacts");
        assert!(first.mail_accounts.is_empty());
        assert_eq!(
            first.favorite_mailbox_ids,
            ["personal.inbox", "personal.drafts", "personal.sent"]
        );
        assert!(!first.dark_mode_enabled);
        assert_eq!(second.mailboxes.len(), 5);
        assert_eq!(second.messages.len(), 1);
        let welcome = &second.messages[0];
        assert_eq!(welcome.id, "local.welcome");
        assert_eq!(welcome.mailbox_id, "personal.inbox");
        assert!(welcome.unread);
        assert!(welcome.body.contains("Konto hinzufügen"));

        save_favorite_mailboxes(
            path.to_string_lossy().into_owned(),
            vec!["personal.archive".into(), "personal.inbox".into()],
        )
        .expect("save favorite order");
        let reordered = open_workspace(path.to_string_lossy().into_owned()).expect("reopen");
        assert_eq!(
            reordered.favorite_mailbox_ids,
            ["personal.archive", "personal.inbox"]
        );
        save_collapsed_mailboxes(
            path.to_string_lossy().into_owned(),
            vec![
                "personal.inbox".into(),
                "unknown.folder".into(),
                "group.favorites".into(),
            ],
        )
        .expect("save collapsed folders");
        let collapsed = open_workspace(path.to_string_lossy().into_owned()).expect("reopen");
        assert_eq!(
            collapsed.collapsed_mailbox_ids,
            ["personal.inbox", "group.favorites"]
        );
        save_mailbox_order(
            path.to_string_lossy().into_owned(),
            vec![
                "personal.sent".into(),
                "unknown.folder".into(),
                "personal.inbox".into(),
            ],
        )
        .expect("save folder order");
        let ordered = open_workspace(path.to_string_lossy().into_owned()).expect("reopen");
        assert_eq!(
            ordered.mailbox_order_ids,
            ["personal.sent", "personal.inbox"]
        );
        save_account_order(
            path.to_string_lossy().into_owned(),
            vec!["account.work".into(), "personal".into()],
        )
        .expect("save account order");
        assert_eq!(
            open_workspace(path.to_string_lossy().into_owned())
                .expect("reopen")
                .account_order_ids,
            ["account.work", "personal"]
        );
        save_dark_mode(path.to_string_lossy().into_owned(), true).expect("save dark mode");
        assert!(
            open_workspace(path.to_string_lossy().into_owned())
                .expect("reopen dark mode")
                .dark_mode_enabled
        );

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn escapes_plain_text_before_exposing_it_as_html() {
        assert_eq!(
            super::plain_text_as_html("Hello <script>\n& goodbye"),
            "<div style=\"font-family:Arial;font-size:14px;line-height:1.55\">Hello &lt;script&gt;<br>&amp; goodbye</div>"
        );
    }

    #[test]
    fn loads_bounded_local_mailbox_pages() {
        let path = temporary_database_path();
        open_workspace(path.to_string_lossy().into_owned()).expect("seed workspace");
        let account_id = AccountId::parse(DEMO_ACCOUNT_ID).expect("account id");
        let inbox_id = MailboxId::parse(DEMO_INBOX_ID).expect("inbox id");
        let (mut summary, mut body) =
            welcome_message(&account_id, &inbox_id, 1_785_746_520_000).expect("message");
        summary.id = MessageId::parse("local.second").expect("message id");
        body.message_id = summary.id.clone();
        let mut store = open_profile_store(&path).expect("reopen storage");
        store.save_summaries(&[summary]).expect("second summary");
        store.save_body(&body).expect("second body");
        drop(store);

        let first = load_mailbox_messages(
            path.to_string_lossy().into_owned(),
            "personal.inbox".into(),
            0,
            1,
        )
        .expect("first page");
        let second = load_mailbox_messages(
            path.to_string_lossy().into_owned(),
            "personal.inbox".into(),
            1,
            1,
        )
        .expect("second page");

        assert_eq!(first.len(), 1);
        assert_eq!(second.len(), 1);
        assert_ne!(first[0].id, second[0].id);

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn rejects_attachment_object_paths_outside_the_profile() {
        let database_path = temporary_database_path();

        assert!(attachment_object_path(&database_path, "../secret.txt").is_err());
        assert!(attachment_object_path(&database_path, "/tmp/secret.txt").is_err());
        assert!(attachment_object_path(&database_path, "other/file.bin").is_err());
        assert!(attachment_object_path(&database_path, "attachments/file.bin").is_ok());
    }

    #[test]
    fn persists_user_mail_actions_across_workspace_restarts() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        let attachment_path = path.with_extension("attachment.pdf");
        fs::write(&attachment_path, b"persistent attachment").expect("write source attachment");
        open_workspace(database_path.clone()).expect("seed workspace");

        create_local_mailbox(
            database_path.clone(),
            "local.folder.follow-up".into(),
            "Später".into(),
        )
        .expect("create custom mailbox");
        save_local_message(
            database_path.clone(),
            LocalMessageInput {
                id: "local.composed-message".into(),
                account_id: "personal".into(),
                mailbox_id: "personal.drafts".into(),
                sender: "Entwurf".into(),
                email: "demo@maicenta.local".into(),
                subject: "Persistenter Entwurf".into(),
                preview: "Bleibt nach dem Neustart erhalten.".into(),
                plain_text: "Bleibt nach dem Neustart erhalten.".into(),
                html_text: "<p>Bleibt nach dem <strong>Neustart</strong> erhalten.</p>".into(),
                attachment_paths: vec![attachment_path.to_string_lossy().into_owned()],
                retained_attachment_ids: Vec::new(),
                draft_to: "anna@example.org".into(),
                draft_cc: String::new(),
                draft_bcc: String::new(),
                editor_delta_json: "[{\"insert\":\"Bleibt erhalten.\\n\"}]".into(),
                received_at_ms: 1_785_830_400_000,
                unread: true,
                flagged: true,
                draft: true,
                has_attachment: true,
                sent_as: None,
                inline_images: Vec::new(),
            },
        )
        .expect("save composed message");
        update_local_message(
            database_path.clone(),
            "local.composed-message".into(),
            "local.folder.follow-up".into(),
            false,
            false,
        )
        .expect("move and update message");
        rename_local_mailbox(
            database_path.clone(),
            "local.folder.follow-up".into(),
            "Nachfassen".into(),
        )
        .expect("rename mailbox");

        let restarted = open_workspace(database_path.clone()).expect("restart workspace");
        let custom = restarted
            .mailboxes
            .iter()
            .find(|mailbox| mailbox.id == "local.folder.follow-up")
            .expect("persisted mailbox");
        assert_eq!(custom.display_name, "Nachfassen");
        assert_eq!((custom.total_count, custom.unread_count), (1, 0));
        let message = restarted
            .messages
            .iter()
            .find(|message| message.id == "local.composed-message")
            .expect("persisted message");
        assert_eq!(message.mailbox_id, "local.folder.follow-up");
        assert!(!message.unread);
        assert!(!message.flagged);
        assert!(message.body.contains("Bleibt nach dem"));
        assert!(message.body.contains("erhalten."));
        assert!(message.body.contains("<strong>Neustart</strong>"));
        assert!(message.draft);
        assert!(message.editable_draft);
        assert_eq!(message.draft_to, "anna@example.org");
        assert_eq!(
            message.editor_delta_json,
            "[{\"insert\":\"Bleibt erhalten.\\n\"}]"
        );
        assert_eq!(message.attachments.len(), 1);
        assert_eq!(message.attachments[0].content_type, "application/pdf");
        assert_eq!(message.attachments[0].size_bytes, 21);
        let export_path = path.with_extension("exported.pdf");
        export_local_attachment(
            database_path.clone(),
            message.attachments[0].id.clone(),
            export_path.to_string_lossy().into_owned(),
        )
        .expect("export attachment");
        assert_eq!(
            fs::read(&export_path).expect("read export"),
            b"persistent attachment"
        );

        delete_local_mailbox(
            database_path.clone(),
            "local.folder.follow-up".into(),
            "personal.inbox".into(),
        )
        .expect("delete custom mailbox");
        let after_delete = open_workspace(database_path).expect("restart after delete");
        assert!(
            after_delete
                .mailboxes
                .iter()
                .all(|mailbox| mailbox.id != "local.folder.follow-up")
        );
        assert!(after_delete.messages.iter().any(|message| {
            message.id == "local.composed-message" && message.mailbox_id == "personal.inbox"
        }));

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_file(attachment_path);
        let _ = fs::remove_file(export_path);
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn searches_full_message_bodies_through_the_bridge() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        save_local_message(
            database_path.clone(),
            LocalMessageInput {
                id: "local.search.test".into(),
                account_id: "personal".into(),
                mailbox_id: "personal.sent".into(),
                sender: "Suchtest".into(),
                email: "search@example.org".into(),
                subject: "Nicht im Suchbegriff".into(),
                preview: "Kurze Vorschau".into(),
                plain_text: "Die einzigartige Quantennotiz steht nur im Nachrichtentext.".into(),
                html_text: "<p>Die einzigartige Quantennotiz steht nur im Nachrichtentext.</p>"
                    .into(),
                attachment_paths: Vec::new(),
                retained_attachment_ids: Vec::new(),
                draft_to: String::new(),
                draft_cc: String::new(),
                draft_bcc: String::new(),
                editor_delta_json: String::new(),
                received_at_ms: 1_785_830_400_000,
                unread: false,
                flagged: false,
                draft: false,
                has_attachment: false,
                sent_as: None,
                inline_images: Vec::new(),
            },
        )
        .expect("save searchable message");

        let results = search_profile_messages(
            database_path,
            "quantennot".into(),
            true,
            false,
            0,
            20,
            Vec::new(),
        )
        .expect("profile search");
        assert_eq!(results.len(), 1);
        assert_eq!(results[0].id, "local.search.test");

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn editing_a_draft_retains_its_attachment_and_composer_state() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        let attachment_path = path.with_extension("draft.txt");
        fs::write(&attachment_path, b"retained draft attachment").expect("write attachment");
        open_workspace(database_path.clone()).expect("seed workspace");

        let first = save_local_message(
            database_path.clone(),
            local_draft_input(
                "local.editable-draft",
                "Erste Fassung",
                vec![attachment_path.to_string_lossy().into_owned()],
                Vec::new(),
            ),
        )
        .expect("save initial draft");
        let attachment_id = first.attachments[0].id.clone();
        let edited = save_local_message(
            database_path.clone(),
            local_draft_input(
                "local.editable-draft",
                "Überarbeitete Fassung",
                Vec::new(),
                vec![attachment_id.clone()],
            ),
        )
        .expect("edit draft");

        assert_eq!(edited.attachments[0].id, attachment_id);
        assert_eq!(edited.draft_to, "anna@example.org");
        assert!(edited.editor_delta_json.contains("bold"));
        let reopened = open_workspace(database_path).expect("reopen workspace");
        let persisted = reopened
            .messages
            .iter()
            .find(|message| message.id == "local.editable-draft")
            .expect("persisted draft");
        assert_eq!(persisted.subject, "Überarbeitete Fassung");
        assert_eq!(persisted.attachments[0].id, attachment_id);
        assert!(persisted.editable_draft);

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_file(attachment_path);
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn persists_personal_workspace_actions_across_restarts() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");

        save_local_calendar_event(
            database_path.clone(),
            LocalCalendarEventInput {
                id: "local.event.bridge".into(),
                title: "Bridge-Termin".into(),
                starts_at_ms: 1_785_830_400_000,
                ends_at_ms: 1_785_834_000_000,
                all_day: false,
                location: Some("Lokal".into()),
                description: Some("  Agenda  ".into()),
                reminder_minutes_before: Some(30),
                reminder_dismissed_through_ms: None,
                recurrence: Some(RecurrenceDto {
                    frequency: "weekly".into(),
                    interval: 1,
                    weekdays: vec![3, 1, 3],
                    until_ms: None,
                    count: Some(10),
                }),
                exception_dates: vec!["2026-08-10".into()],
                collection_id: None,
            },
        )
        .expect("save event");
        save_local_task(
            database_path.clone(),
            LocalTaskInput {
                id: "local.task.bridge".into(),
                title: "Bridge-Aufgabe".into(),
                description: None,
                starts_at_ms: None,
                due_at_ms: Some(1_785_916_800_000),
                status: "completed".into(),
                priority: "high".into(),
                reminder_at_ms: Some(1_785_900_000_000),
                reminder_dismissed: true,
                completed_at_ms: Some(1_785_910_000_000),
                categories: vec![" Haus ".into(), "haus".into(), "Steuer".into()],
                collection_id: None,
            },
        )
        .expect("save task");
        save_local_contact(
            database_path.clone(),
            LocalContactInput {
                id: "local.contact.bridge".into(),
                name: "Bridge Kontakt".into(),
                company: Some("Beispiel GmbH".into()),
                job_title: Some(" ".into()),
                emails: vec![
                    ContactEmailDto {
                        label: "work".into(),
                        address: " bridge@example.org ".into(),
                    },
                    ContactEmailDto {
                        label: "home".into(),
                        address: String::new(),
                    },
                ],
                phones: vec![ContactPhoneDto {
                    label: "mobile".into(),
                    number: "+49 170 1234567".into(),
                }],
                addresses: vec![
                    ContactAddressDto {
                        label: "work".into(),
                        street: "Musterstraße 1".into(),
                        postal_code: "12345".into(),
                        city: "Berlin".into(),
                        country: String::new(),
                    },
                    ContactAddressDto {
                        label: "home".into(),
                        street: String::new(),
                        postal_code: String::new(),
                        city: String::new(),
                        country: String::new(),
                    },
                ],
                birthday: Some("1980-05-17".into()),
                website: None,
                notes: Some("Notiz".into()),
                collection_id: None,
            },
        )
        .expect("save contact");

        let restarted = open_workspace(database_path.clone()).expect("restart workspace");
        let event = restarted
            .calendar_events
            .iter()
            .find(|event| event.id == "local.event.bridge")
            .expect("event");
        assert_eq!(event.description.as_deref(), Some("Agenda"));
        assert_eq!(event.reminder_minutes_before, Some(30));
        let recurrence = event.recurrence.as_ref().expect("recurrence");
        assert_eq!(recurrence.frequency, "weekly");
        assert_eq!(
            recurrence.weekdays,
            vec![1, 3],
            "weekdays are sorted and unique"
        );
        assert_eq!(recurrence.count, Some(10));
        assert_eq!(event.exception_dates, vec!["2026-08-10".to_owned()]);
        assert_eq!(event.collection_id, None);
        let task = restarted
            .tasks
            .iter()
            .find(|task| task.id == "local.task.bridge")
            .expect("task");
        assert_eq!(task.status, "completed");
        assert_eq!(task.priority, "high");
        assert!(task.reminder_dismissed);
        assert_eq!(task.categories, vec!["Haus", "Steuer"]);
        let contact = restarted
            .contacts
            .iter()
            .find(|contact| contact.id == "local.contact.bridge")
            .expect("contact");
        assert_eq!(contact.company.as_deref(), Some("Beispiel GmbH"));
        assert_eq!(contact.job_title, None, "blank optional text is dropped");
        assert_eq!(contact.emails.len(), 1, "blank email rows are dropped");
        assert_eq!(contact.emails[0].address, "bridge@example.org");
        assert_eq!(contact.emails[0].label, "work");
        assert_eq!(contact.phones.len(), 1);
        assert_eq!(contact.addresses.len(), 1, "blank address rows are dropped");
        assert_eq!(contact.addresses[0].city, "Berlin");
        assert_eq!(contact.birthday.as_deref(), Some("1980-05-17"));

        assert!(
            save_local_contact(
                database_path.clone(),
                LocalContactInput {
                    id: "local.contact.invalid".into(),
                    name: "Ungültig".into(),
                    company: None,
                    job_title: None,
                    emails: Vec::new(),
                    phones: Vec::new(),
                    addresses: Vec::new(),
                    birthday: Some("17.05.1980".into()),
                    website: None,
                    notes: None,
                    collection_id: None,
                },
            )
            .is_err(),
            "non-ISO birthdays are rejected"
        );

        delete_local_calendar_event(database_path.clone(), "local.event.bridge".into())
            .expect("delete event");
        delete_local_task(database_path.clone(), "local.task.bridge".into()).expect("delete task");
        delete_local_contact(database_path.clone(), "local.contact.bridge".into())
            .expect("delete contact");
        assert!(
            delete_local_contact(database_path.clone(), "local.contact.bridge".into()).is_err(),
            "deleting twice reports the missing contact"
        );
        let emptied = open_workspace(database_path).expect("workspace after deletes");
        assert!(emptied.calendar_events.is_empty());
        assert!(emptied.tasks.is_empty());
        assert!(emptied.contacts.is_empty());

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn validates_and_loads_user_selected_attachments() {
        let path = temporary_database_path().with_extension("pdf");
        fs::write(&path, b"attachment bytes").expect("write attachment");

        let attachments = load_outgoing_attachments(&[path.to_string_lossy().into_owned()])
            .expect("load attachment");

        assert_eq!(attachments.len(), 1);
        assert_eq!(attachments[0].content_type, "application/pdf");
        assert_eq!(attachments[0].body, b"attachment bytes");
        assert_eq!(
            attachment_content_type(PathBuf::from("unknown.bin").as_path()),
            "application/octet-stream"
        );
        fs::remove_file(path).expect("remove attachment");
    }

    #[test]
    fn remote_message_ids_are_unique_across_mailboxes() {
        let account = mail_account_from_input(MailAccountInput {
            id: "work".into(),
            provider: "imap".into(),
            display_name: "Work".into(),
            email: "user@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let inbox = RemoteMessage {
            remote_mailbox: "INBOX".into(),
            mailbox_role: MailboxRole::Inbox,
            uid_validity: 42,
            uid: 7,
            flags: Vec::new(),
            renderable_message: Vec::new(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
            size_bytes: Some(2_048),
        };
        let sent = RemoteMessage {
            remote_mailbox: "Sent".into(),
            mailbox_role: MailboxRole::Sent,
            ..inbox.clone()
        };

        let inbox = CachedRemoteInput::from(inbox);
        let sent = CachedRemoteInput::from(sent);
        assert_eq!(
            remote_message_id(&account, &inbox)
                .expect("inbox id")
                .as_str(),
            "work.42.7"
        );
        assert_ne!(
            remote_message_id(&account, &inbox).expect("inbox id"),
            remote_message_id(&account, &sent).expect("sent id")
        );
        let graph = CachedRemoteInput::from(GraphMessage {
            folder_id: "AAMkFolder=".into(),
            mailbox_role: MailboxRole::Inbox,
            id: "AAMkMessage=".into(),
            flags: Vec::new(),
            renderable_message: Vec::new(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: false,
            body_complete: false,
        });
        let graph_id = remote_message_id(&account, &graph).expect("graph id");
        assert!(graph_id.as_str().starts_with("work.graph."));
    }

    #[test]
    #[allow(clippy::too_many_lines)]
    fn the_server_copy_of_a_sent_message_replaces_its_local_copy() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        let account = mail_account_from_input(MailAccountInput {
            id: "sent-test".into(),
            provider: "imap".into(),
            display_name: "Sent Test".into(),
            email: "user@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let sent_mailbox = remote_mailbox_id(&account, "Sent").expect("mailbox id");
        let mut store = open_profile_store(&path).expect("storage");
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[Mailbox {
                id: sent_mailbox.clone(),
                account_id: account.id.clone(),
                display_name: "Sent".into(),
                remote_name: Some("Sent".into()),
                role: MailboxRole::Sent,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        drop(store);
        let sent_as = SentMessageDto {
            internet_message_id: "<sent.1@example.org>".into(),
            in_reply_to: Some("<question@example.org>".into()),
            references: vec!["<question@example.org>".into()],
            notice: None,
        };
        save_local_message(
            database_path.clone(),
            LocalMessageInput {
                id: "local.sent.1".into(),
                account_id: account.id.to_string(),
                mailbox_id: sent_mailbox.to_string(),
                sender: "Ich".into(),
                email: "user@example.org".into(),
                subject: "Re: Frage".into(),
                preview: "Antwort".into(),
                plain_text: "Antwort".into(),
                html_text: "<p>Antwort</p>".into(),
                attachment_paths: Vec::new(),
                retained_attachment_ids: Vec::new(),
                draft_to: "anna@example.org".into(),
                draft_cc: String::new(),
                draft_bcc: String::new(),
                editor_delta_json: String::new(),
                received_at_ms: 1_785_830_400_000,
                unread: false,
                flagged: false,
                draft: false,
                has_attachment: false,
                sent_as: Some(sent_as),
                inline_images: Vec::new(),
            },
        )
        .expect("local copy");
        let local_id = MessageId::parse("local.sent.1").expect("id");
        let store = open_profile_store(&path).expect("storage");
        assert_eq!(
            store
                .message_threading(&local_id)
                .expect("threading")
                .and_then(|threading| threading.in_reply_to),
            Some("<question@example.org>".into())
        );
        drop(store);

        let remote = CachedRemoteInput::from(RemoteMessage {
            remote_mailbox: "Sent".into(),
            mailbox_role: MailboxRole::Sent,
            uid_validity: 7,
            uid: 3,
            flags: vec![MessageFlag::Seen],
            renderable_message: b"From: user@example.org\r\nTo: anna@example.org\r\n\
Subject: Re: Frage\r\nMessage-ID: <sent.1@example.org>\r\n\
In-Reply-To: <question@example.org>\r\n\r\nAntwort\r\n"
                .to_vec(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
            size_bytes: Some(200),
        });
        let server_id = remote_message_id(&account, &remote).expect("message id");
        let mut store = open_profile_store(&path).expect("storage");
        let mut warnings = Vec::new();
        cache_remote_message(
            &database_path,
            &account,
            remote,
            server_id.clone(),
            1_785_830_400_000,
            &mut store,
            &mut warnings,
        )
        .expect("cache server copy");
        assert!(
            store.message_summary(&local_id).is_err(),
            "local copy removed"
        );
        assert_eq!(
            store
                .conversation_message_ids(&server_id, 10, None)
                .expect("conversation"),
            vec![server_id.clone()]
        );
        drop(store);
        assert_eq!(
            load_conversation(database_path.clone(), server_id.to_string(), Some(vec![]))
                .expect("conversation in empty scope")
                .len(),
            0
        );
        let conversation = load_conversation(
            database_path,
            server_id.to_string(),
            Some(vec![account.id.to_string()]),
        )
        .expect("conversation");
        assert_eq!(conversation.len(), 1);
        assert_eq!(conversation[0].subject, "Re: Frage");

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn blank_sender_names_and_partial_content_do_not_disturb_a_sync() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        let account = mail_account_from_input(MailAccountInput {
            id: "blank-sender".into(),
            provider: "imap".into(),
            display_name: "Blank Sender".into(),
            email: "user@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let mut store = open_profile_store(&path).expect("storage");
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[Mailbox {
                id: remote_mailbox_id(&account, "INBOX").expect("mailbox id"),
                account_id: account.id.clone(),
                display_name: "Inbox".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let mut warnings = Vec::new();
        for (uid, from) in [
            (1, "\"\" <news@example.org>"),
            (2, "\"  \" <news@example.org>"),
            (3, "=?utf-8?Q?_?= <news@example.org>"),
        ] {
            let remote = CachedRemoteInput::from(RemoteMessage {
                remote_mailbox: "INBOX".into(),
                mailbox_role: MailboxRole::Inbox,
                uid_validity: 7,
                uid,
                flags: Vec::new(),
                renderable_message: format!("From: {from}\r\nTo: user@example.org\r\n\r\nText\r\n")
                    .into_bytes(),
                attachments: Vec::new(),
                catalog_complete: true,
                body_requested: true,
                body_complete: false,
                size_bytes: Some(100),
            });
            let id = remote_message_id(&account, &remote).expect("message id");
            cache_remote_message(
                &database_path,
                &account,
                remote,
                id.clone(),
                1_785_830_400_000,
                &mut store,
                &mut warnings,
            )
            .unwrap_or_else(|error| panic!("{from}: {error}"));
            let summary = store.message_summary(&id).expect("summary");
            assert_eq!(summary.from.address(), "news@example.org");
            assert_eq!(summary.from.display_name(), None);
            assert_eq!(summary.subject, "(Kein Betreff)");
            assert!(!super::content_complete(&store, &id).expect("metadata"));
        }
        assert_eq!(warnings, Vec::<String>::new());
        drop(store);
        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn a_server_draft_with_local_attachments_is_editable() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        let account = mail_account_from_input(MailAccountInput {
            id: "draft-test".into(),
            provider: "imap".into(),
            display_name: "Draft Test".into(),
            email: "user@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let remote = CachedRemoteInput::from(RemoteMessage {
            remote_mailbox: "Drafts".into(),
            mailbox_role: MailboxRole::Drafts,
            uid_validity: 7,
            uid: 3,
            flags: vec![MessageFlag::Draft],
            renderable_message: br#"From: User <user@example.org>
To: Anna <anna@example.org>
Subject: Offer
MIME-Version: 1.0
Content-Type: multipart/mixed; boundary=draft

--draft
Content-Type: text/plain; charset=utf-8

Here is the offer
--draft
Content-Type: application/pdf
Content-Disposition: attachment; filename="offer.pdf"
Content-Transfer-Encoding: base64

b2ZmZXIgYnl0ZXM=
--draft--
"#
            .to_vec(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
            size_bytes: Some(1_024),
        });
        let message_id = remote_message_id(&account, &remote).expect("message id");
        let mut store = open_profile_store(&path).expect("storage");
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[Mailbox {
                id: remote_mailbox_id(&account, "Drafts").expect("mailbox id"),
                account_id: account.id.clone(),
                display_name: "Drafts".into(),
                remote_name: Some("Drafts".into()),
                role: MailboxRole::Drafts,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let message = cache_remote_message(
            &database_path,
            &account,
            remote,
            message_id,
            1_785_830_400_000,
            &mut store,
            &mut Vec::new(),
        )
        .expect("cache server draft");

        assert!(message.editable_draft);
        assert_eq!(message.draft_to, "Anna <anna@example.org>");
        assert_eq!(message.attachments.len(), 1);
        assert!(message.attachments[0].available_locally);

        drop(store);
        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn caches_decoded_incoming_attachment_and_exports_it() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        let account = mail_account_from_input(MailAccountInput {
            id: "incoming-test".into(),
            provider: "imap".into(),
            display_name: "Incoming Test".into(),
            email: "user@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let remote = RemoteMessage {
            remote_mailbox: "INBOX".into(),
            mailbox_role: MailboxRole::Inbox,
            uid_validity: 42,
            uid: 9,
            flags: Vec::new(),
            renderable_message: br#"From: Anna <anna@example.org>
Subject: Incoming attachment
MIME-Version: 1.0
Content-Type: multipart/mixed; boundary=incoming

--incoming
Content-Type: text/plain; charset=utf-8

See attachment
--incoming
Content-Type: application/pdf
Content-Disposition: attachment; filename="report.pdf"
Content-Transfer-Encoding: base64

aW5jb21pbmcgYnl0ZXM=
--incoming--
"#
            .to_vec(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
            size_bytes: Some(2_048),
        };
        let remote = CachedRemoteInput::from(remote);
        let message_id = remote_message_id(&account, &remote).expect("message id");
        let mut store = open_profile_store(&path).expect("storage");
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[Mailbox {
                id: remote_mailbox_id(&account, "INBOX").expect("mailbox id"),
                account_id: account.id.clone(),
                display_name: "INBOX".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let mut warnings = Vec::new();
        cache_remote_message(
            &database_path,
            &account,
            remote,
            message_id.clone(),
            1_785_830_400_000,
            &mut store,
            &mut warnings,
        )
        .expect("cache remote message");
        drop(store);

        assert!(warnings.is_empty());
        let restarted = open_workspace(database_path.clone()).expect("reload workspace");
        let message = restarted
            .messages
            .iter()
            .find(|message| message.id == message_id.as_str())
            .expect("cached message");
        assert_eq!(message.attachments.len(), 1);
        assert_eq!(message.attachments[0].file_name, "report.pdf");
        assert_eq!(message.attachments[0].content_type, "application/pdf");
        let export_path = path.with_extension("incoming-export.pdf");
        export_local_attachment(
            database_path,
            message.attachments[0].id.clone(),
            export_path.to_string_lossy().into_owned(),
        )
        .expect("export attachment");
        assert_eq!(
            fs::read(&export_path).expect("read export"),
            b"incoming bytes"
        );

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_file(export_path);
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn exposes_selectively_synchronized_attachment_as_server_download() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        let account = mail_account_from_input(MailAccountInput {
            id: "server-attachment-test".into(),
            provider: "imap".into(),
            display_name: "Server Attachment Test".into(),
            email: "user@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let remote = RemoteMessage {
            remote_mailbox: "INBOX".into(),
            mailbox_role: MailboxRole::Inbox,
            uid_validity: 42,
            uid: 10,
            flags: Vec::new(),
            renderable_message: b"From: Anna <anna@example.org>\r\nSubject: Selective attachment\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nBody only\r\n".to_vec(),
            attachments: vec![
                RemoteAttachmentPart {
                    section: "2".into(),
                    file_name: "../../server.pdf".into(),
                    content_type: "application/pdf".into(),
                    decoded_size_hint: 321,
                    transfer_encoding: "base64".into(),
                },
                // As names were stored before their encoding was decoded.
                RemoteAttachmentPart {
                    section: "3".into(),
                    file_name: "=?utf-8?B?TGFuZHdlaHJzdHJhw59lIFs=?= =?utf-8?Q?6].pdf?=".into(),
                    content_type: "application/pdf".into(),
                    decoded_size_hint: 654,
                    transfer_encoding: "base64".into(),
                },
            ],
            catalog_complete: true,
            body_requested: true,
            body_complete: true,
            size_bytes: Some(2_048),
        };
        let remote = CachedRemoteInput::from(remote);
        let message_id = remote_message_id(&account, &remote).expect("message id");
        let mut store = open_profile_store(&path).expect("storage");
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[Mailbox {
                id: remote_mailbox_id(&account, "INBOX").expect("mailbox id"),
                account_id: account.id.clone(),
                display_name: "INBOX".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let mut warnings = Vec::new();
        cache_remote_message(
            &database_path,
            &account,
            remote,
            message_id.clone(),
            1_785_830_400_000,
            &mut store,
            &mut warnings,
        )
        .expect("cache remote metadata");
        drop(store);

        assert!(warnings.is_empty());
        let snapshot = open_workspace(database_path).expect("reload workspace");
        let attachments = &snapshot
            .messages
            .iter()
            .find(|message| message.id == message_id.as_str())
            .expect("cached message")
            .attachments;
        let attachment = attachments
            .iter()
            .find(|attachment| attachment.size_bytes == 321)
            .expect("server attachment");
        let repaired = attachments
            .iter()
            .find(|attachment| attachment.size_bytes == 654)
            .expect("encoded attachment");
        assert_eq!(repaired.file_name, "Landwehrstraße [6].pdf");
        assert_eq!(attachment.file_name, "server.pdf");
        assert_eq!(attachment.size_bytes, 321);
        assert!(!attachment.available_locally);

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn stores_oauth_tokens_without_exposing_them_in_snapshots() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        save_oauth_mail_account(
            database_path.clone(),
            MailAccountInput {
                id: "oauth-account".into(),
                provider: "imap".into(),
                display_name: "Exchange Online".into(),
                email: "alex@example.org".into(),
                imap_host: "outlook.office365.com".into(),
                imap_port: 993,
                imap_security: "tls".into(),
                imap_username: "alex@example.org".into(),
                smtp_host: "smtp.office365.com".into(),
                smtp_port: 587,
                smtp_security: "starttls".into(),
                smtp_username: "alex@example.org".into(),
                sender_name: None,
                aliases: Vec::new(),
            },
            OAuthTokenInput {
                provider: "microsoft365".into(),
                client_id: "public-client-id".into(),
                client_secret: None,
                access_token: "access-token-marker".into(),
                refresh_token: "refresh-token-marker".into(),
                expires_at_ms: 1_893_456_000_000,
                token_endpoint: MICROSOFT_TOKEN_ENDPOINT.into(),
                scopes: "offline_access https://outlook.office.com/SMTP.Send".into(),
            },
        )
        .expect("save OAuth account");

        let snapshot = open_workspace(database_path.clone()).expect("snapshot");
        let account = snapshot
            .mail_accounts
            .iter()
            .find(|account| account.id == "oauth-account")
            .expect("OAuth account");
        assert_eq!(account.authentication, "oauth2");
        assert_eq!(account.oauth_provider.as_deref(), Some("microsoft365"));
        let store = open_profile_store(&path).expect("profile store");
        let account_id = AccountId::parse("oauth-account").expect("account id");
        assert_eq!(
            store
                .get(&account_id, OAUTH_REFRESH_TOKEN_KEY)
                .expect("refresh token"),
            Some("refresh-token-marker".into())
        );
        assert_eq!(
            store
                .get(&account_id, ACCOUNT_PASSWORD_KEY)
                .expect("password"),
            None
        );

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn a_stop_request_skips_the_remaining_accounts() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        for id in ["first-account", "second-account"] {
            save_mail_account(
                database_path.clone(),
                MailAccountInput {
                    id: id.into(),
                    provider: "imap".into(),
                    display_name: id.into(),
                    email: format!("{id}@example.org"),
                    // Nothing listens on port 1, so each pass fails fast.
                    imap_host: "127.0.0.1".into(),
                    imap_port: 1,
                    imap_security: "tls".into(),
                    imap_username: format!("{id}@example.org"),
                    smtp_host: "127.0.0.1".into(),
                    smtp_port: 1,
                    smtp_security: "tls".into(),
                    smtp_username: format!("{id}@example.org"),
                    sender_name: None,
                    aliases: Vec::new(),
                },
                "password-marker".into(),
            )
            .expect("save account");
        }
        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("runtime");
        let stop = AtomicBool::new(false);

        let unstopped = runtime
            .block_on(synchronize_mail_accounts_until(&database_path, &stop))
            .expect("pass");
        assert_eq!(unstopped.sync_warnings.len(), 2);

        let check = runtime
            .block_on(super::check_new_mail(
                database_path.clone(),
                "first-account".into(),
            ))
            .expect("check");
        assert_eq!(check.warnings.len(), 1);
        assert!(check.snapshot.is_none(), "nothing changed");
        assert!(!check.inbox_pending && !check.changes_queued);

        stop.store(true, Ordering::SeqCst);
        let stopped = runtime
            .block_on(synchronize_mail_accounts_until(&database_path, &stop))
            .expect("stopped pass");
        assert_eq!(stopped.sync_warnings, Vec::<String>::new());
        assert_eq!(stopped.mail_accounts.len(), 2);

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn an_account_that_cannot_download_offline_mail_is_not_retried() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        save_mail_account(
            database_path.clone(),
            MailAccountInput {
                id: "offline-account".into(),
                provider: "imap".into(),
                display_name: "Offline".into(),
                email: "offline@example.org".into(),
                // Nothing listens on port 1, so the download fails fast.
                imap_host: "127.0.0.1".into(),
                imap_port: 1,
                imap_security: "tls".into(),
                imap_username: "offline@example.org".into(),
                smtp_host: "127.0.0.1".into(),
                smtp_port: 1,
                smtp_security: "tls".into(),
                smtp_username: "offline@example.org".into(),
                sender_name: None,
                aliases: Vec::new(),
            },
            "password-marker".into(),
        )
        .expect("save account");
        let mut store = open_profile_store(&path).expect("storage");
        let account = store.list_mail_accounts().expect("accounts").remove(0);
        store
            .save_mailboxes(&[Mailbox {
                id: remote_mailbox_id(&account, "INBOX").expect("mailbox id"),
                account_id: account.id.clone(),
                display_name: "INBOX".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let header_only = CachedRemoteInput::from(RemoteMessage {
            remote_mailbox: "INBOX".into(),
            mailbox_role: MailboxRole::Inbox,
            uid_validity: 7,
            uid: 3,
            flags: Vec::new(),
            renderable_message: b"From: anna@example.org\r\nSubject: Frage\r\n\r\n".to_vec(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: false,
            body_complete: false,
            size_bytes: Some(200),
        });
        let message_id = remote_message_id(&account, &header_only).expect("message id");
        cache_remote_message(
            &database_path,
            &account,
            header_only,
            message_id,
            1_785_830_400_000,
            &mut store,
            &mut Vec::new(),
        )
        .expect("cache header");
        drop(store);

        save_offline_mail_policy(
            database_path.clone(),
            account.id.to_string(),
            "all".into(),
            true,
        )
        .expect("save setting");
        assert!(
            save_offline_mail_policy(
                database_path.clone(),
                account.id.to_string(),
                "6m".into(),
                false
            )
            .is_err()
        );

        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("runtime");
        let stop = AtomicBool::new(false);
        let snapshot = runtime
            .block_on(download_offline_mail_until(&database_path, &stop))
            .expect("download pass");
        assert_eq!(snapshot.sync_warnings.len(), 1);
        assert_eq!(snapshot.offline_items_remaining, 0);
        let dto = &snapshot.mail_accounts[0];
        assert_eq!(dto.offline_period, "all");
        assert!(dto.offline_attachments);
        let backlog = open_profile_store(&path)
            .expect("storage")
            .offline_body_backlog(&account.id, None, 10)
            .expect("backlog");
        assert_eq!(backlog.remaining, 1, "the text is still wanted");

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn asks_the_server_only_for_text_that_is_not_stored() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        save_mail_account(
            database_path.clone(),
            MailAccountInput {
                id: "search-account".into(),
                provider: "imap".into(),
                display_name: "Archiv".into(),
                email: "archiv@example.org".into(),
                // Nothing listens on port 1, so a server search fails fast.
                imap_host: "127.0.0.1".into(),
                imap_port: 1,
                imap_security: "tls".into(),
                imap_username: "archiv@example.org".into(),
                smtp_host: "127.0.0.1".into(),
                smtp_port: 1,
                smtp_security: "tls".into(),
                smtp_username: "archiv@example.org".into(),
                sender_name: None,
                aliases: Vec::new(),
            },
            "password-marker".into(),
        )
        .expect("save account");
        let mut store = open_profile_store(&path).expect("storage");
        let account = store.list_mail_accounts().expect("accounts").remove(0);
        let inbox = remote_mailbox_id(&account, "INBOX").expect("mailbox id");
        store
            .save_mailboxes(&[Mailbox {
                id: inbox.clone(),
                account_id: account.id.clone(),
                display_name: "INBOX".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let header_only = CachedRemoteInput::from(RemoteMessage {
            remote_mailbox: "INBOX".into(),
            mailbox_role: MailboxRole::Inbox,
            uid_validity: 7,
            uid: 3,
            flags: Vec::new(),
            renderable_message: b"From: glasfaser@telekom.de\r\nSubject: Bestellung\r\n\r\n"
                .to_vec(),
            attachments: Vec::new(),
            catalog_complete: true,
            body_requested: false,
            body_complete: false,
            size_bytes: Some(200),
        });
        let message_id = remote_message_id(&account, &header_only).expect("message id");
        cache_remote_message(
            &database_path,
            &account,
            header_only,
            message_id,
            1_758_153_600_000,
            &mut store,
            &mut Vec::new(),
        )
        .expect("cache header");
        drop(store);

        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("runtime");
        let search = |text: &str, scope: &[String]| {
            let stop = AtomicBool::new(false);
            runtime
                .block_on(search_server_messages_until(
                    &database_path,
                    &SearchQuery::parse(text, 60),
                    scope,
                    &stop,
                ))
                .expect("server search")
        };
        assert_eq!(
            search("von:telekom betreff:Bestellung", &[]),
            ServerSearchReport::default(),
            "headers are searched locally"
        );
        assert_eq!(
            search("telekom mittelstr", &["elsewhere".to_owned()]),
            ServerSearchReport::default(),
            "folders outside the search are left alone"
        );
        let report = search("telekom mittelstr", &[inbox.to_string()]);
        assert_eq!(report.downloaded, 0);
        assert_eq!(report.warnings.len(), 1, "the unreachable server is named");
        assert!(report.warnings[0].starts_with("Archiv: "));
        cancel_server_search();

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    #[allow(clippy::too_many_lines)]
    fn graph_search_does_not_read_credentials_outside_the_selected_folders() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        let mut store = open_profile_store(&path).expect("storage");
        let mut scopes = Vec::new();
        for (id, name) in [("private-graph", "Private"), ("work-graph", "Work")] {
            let account = mail_account_from_input(MailAccountInput {
                id: id.into(),
                provider: "microsoft_graph".into(),
                display_name: name.into(),
                email: format!("{id}@example.org"),
                imap_host: "127.0.0.1".into(),
                imap_port: 1,
                imap_security: "tls".into(),
                imap_username: format!("{id}@example.org"),
                smtp_host: "127.0.0.1".into(),
                smtp_port: 1,
                smtp_security: "tls".into(),
                smtp_username: format!("{id}@example.org"),
                sender_name: None,
                aliases: Vec::new(),
            })
            .expect("account");
            // Deliberately no stored credentials: crossing the boundary
            // yields a credential error before a real network call.
            store.save_mail_account(&account).expect("save account");
            let inbox = remote_mailbox_id(&account, "AAMkInbox=").expect("inbox id");
            let archive = remote_mailbox_id(&account, "AAMkArchive=").expect("archive id");
            store
                .save_mailboxes(&[
                    Mailbox {
                        id: inbox.clone(),
                        account_id: account.id.clone(),
                        display_name: "Inbox".into(),
                        remote_name: Some("AAMkInbox=".into()),
                        role: MailboxRole::Inbox,
                        unread_count: 0,
                        total_count: 0,
                    },
                    Mailbox {
                        id: archive.clone(),
                        account_id: account.id.clone(),
                        display_name: "Archive".into(),
                        remote_name: Some("AAMkArchive=".into()),
                        role: MailboxRole::Archive,
                        unread_count: 0,
                        total_count: 0,
                    },
                ])
                .expect("mailboxes");
            let header = CachedRemoteInput::from(GraphMessage {
                folder_id: "AAMkInbox=".into(),
                mailbox_role: MailboxRole::Inbox,
                id: "AAMkMessage=".into(),
                flags: Vec::new(),
                renderable_message: b"From: sender@example.org\r\nSubject: Fixture\r\n\r\n"
                    .to_vec(),
                attachments: Vec::new(),
                catalog_complete: true,
                body_requested: false,
                body_complete: false,
            });
            let message_id = remote_message_id(&account, &header).expect("message id");
            cache_remote_message(
                &database_path,
                &account,
                header,
                message_id,
                1_758_153_600_000,
                &mut store,
                &mut Vec::new(),
            )
            .expect("cache header");
            scopes.push((inbox.to_string(), archive.to_string()));
        }
        drop(store);
        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("runtime");
        let search = |scope: &[String]| {
            runtime
                .block_on(search_server_messages_until(
                    &database_path,
                    &SearchQuery::parse("synthetic confidential", 60),
                    scope,
                    &AtomicBool::new(false),
                ))
                .expect("search")
        };
        let private = search(&[scopes[0].0.clone()]);
        assert_eq!(
            private.warnings.len(),
            1,
            "only the selected account's credential may be requested"
        );
        assert!(private.warnings[0].starts_with("Private: "));
        let work = search(&[scopes[1].0.clone()]);
        assert_eq!(work.warnings.len(), 1);
        assert!(work.warnings[0].starts_with("Work: "));
        assert_eq!(
            search(&[scopes[0].1.clone()]),
            ServerSearchReport::default(),
            "an empty selected folder must not search other folders or accounts"
        );
        assert_eq!(
            search(&["unknown-folder".to_owned()]),
            ServerSearchReport::default()
        );
        assert_eq!(
            search(&[]).warnings.len(),
            2,
            "unrestricted search still includes both accounts"
        );
        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn offline_periods_reach_back_from_now() {
        let day = 24 * 60 * 60 * 1000;
        assert_eq!(
            offline_since(OfflineMailPeriod::OneMonth, 100 * day),
            Some(69 * day)
        );
        assert_eq!(offline_since(OfflineMailPeriod::All, 100 * day), None);
    }

    #[test]
    fn tells_a_message_without_text_from_one_not_loaded_yet() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        let account = mail_account_from_input(MailAccountInput {
            id: "text-test".into(),
            provider: "imap".into(),
            display_name: "Text".into(),
            email: "timm@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "timm@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "timm@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("account");
        let mut store = open_profile_store(&path).expect("storage");
        store.save_mail_account(&account).expect("save account");
        store
            .save_mailboxes(&[Mailbox {
                id: remote_mailbox_id(&account, "INBOX").expect("mailbox id"),
                account_id: account.id.clone(),
                display_name: "INBOX".into(),
                remote_name: Some("INBOX".into()),
                role: MailboxRole::Inbox,
                unread_count: 0,
                total_count: 0,
            }])
            .expect("save mailbox");
        let remote = |uid, body_requested| {
            CachedRemoteInput::from(RemoteMessage {
                remote_mailbox: "INBOX".into(),
                mailbox_role: MailboxRole::Inbox,
                uid_validity: 7,
                uid,
                flags: Vec::new(),
                renderable_message: b"From: alex@example.org\r\nSubject: Koebeck\r\n\r\n".to_vec(),
                attachments: Vec::new(),
                catalog_complete: true,
                body_requested,
                body_complete: body_requested,
                size_bytes: Some(80),
            })
        };
        let mut cache = |input: CachedRemoteInput| {
            let id = remote_message_id(&account, &input).expect("message id");
            cache_remote_message(
                &database_path,
                &account,
                input,
                id,
                1_785_830_400_000,
                &mut store,
                &mut Vec::new(),
            )
            .expect("cache message")
        };

        let header_only = cache(remote(3, false));
        assert!(!header_only.content_complete);

        let without_text = cache(remote(4, true));
        assert!(without_text.content_complete);
        assert_eq!(without_text.plain_text, "");
        assert_eq!(without_text.preview, "");
        drop(store);

        let snapshot = open_workspace(database_path.clone()).expect("snapshot");
        let listed = |id: &str| {
            snapshot
                .messages
                .iter()
                .find(|message| message.id == id)
                .expect("listed message")
                .content_complete
        };
        assert!(!listed(&header_only.id));
        assert!(listed(&without_text.id));

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn keeps_the_google_client_secret_only_while_the_account_uses_it() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("workspace");
        let account = || MailAccountInput {
            id: "gmail-account".into(),
            provider: "imap".into(),
            display_name: "Gmail".into(),
            email: "alex@gmail.com".into(),
            imap_host: "imap.gmail.com".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "alex@gmail.com".into(),
            smtp_host: "smtp.gmail.com".into(),
            smtp_port: 465,
            smtp_security: "tls".into(),
            smtp_username: "alex@gmail.com".into(),
            sender_name: None,
            aliases: Vec::new(),
        };
        let tokens = |client_secret: Option<&str>| OAuthTokenInput {
            provider: "google".into(),
            client_id: "desktop-client-id".into(),
            client_secret: client_secret.map(str::to_owned),
            access_token: "access-token-marker".into(),
            refresh_token: "refresh-token-marker".into(),
            expires_at_ms: 1_893_456_000_000,
            token_endpoint: GOOGLE_TOKEN_ENDPOINT.into(),
            scopes: "openid email https://mail.google.com/".into(),
        };
        let account_id = AccountId::parse("gmail-account").expect("account id");
        let stored_secret = || {
            open_profile_store(&path)
                .expect("profile store")
                .get(&account_id, OAUTH_CLIENT_SECRET_KEY)
                .expect("client secret")
        };

        save_oauth_mail_account(
            database_path.clone(),
            account(),
            tokens(Some("desktop-secret")),
        )
        .expect("save Google account");
        assert_eq!(stored_secret(), Some("desktop-secret".into()));

        save_oauth_mail_account(database_path.clone(), account(), tokens(None))
            .expect("re-authorize without a secret");
        assert_eq!(stored_secret(), None);

        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
        let _ = fs::remove_dir_all(path.with_extension("objects"));
    }

    #[test]
    fn sends_the_client_secret_in_refresh_requests_only_when_stored() {
        assert_eq!(
            oauth_refresh_form("client", Some("secret"), "refresh", "scope"),
            vec![
                ("client_id", "client"),
                ("client_secret", "secret"),
                ("refresh_token", "refresh"),
                ("grant_type", "refresh_token"),
                ("scope", "scope"),
            ]
        );
        for missing in [None, Some("")] {
            assert_eq!(
                oauth_refresh_form("client", missing, "refresh", "scope"),
                vec![
                    ("client_id", "client"),
                    ("refresh_token", "refresh"),
                    ("grant_type", "refresh_token"),
                    ("scope", "scope"),
                ]
            );
        }
    }

    #[test]
    fn exports_and_restores_a_complete_profile_with_vault_credentials() {
        let source = temporary_database_path();
        let target = temporary_database_path();
        let archive = source.with_extension("maicenta-profile");
        let source_path = source.to_string_lossy().into_owned();
        let target_path = target.to_string_lossy().into_owned();
        open_workspace(source_path.clone()).expect("source workspace");
        save_mail_account(
            source_path.clone(),
            MailAccountInput {
                id: "portable-account".into(),
                provider: "imap".into(),
                display_name: "Portable Account".into(),
                email: "portable@example.org".into(),
                imap_host: "imap.example.org".into(),
                imap_port: 993,
                imap_security: "tls".into(),
                imap_username: "portable@example.org".into(),
                smtp_host: "smtp.example.org".into(),
                smtp_port: 587,
                smtp_security: "starttls".into(),
                smtp_username: "portable@example.org".into(),
                sender_name: None,
                aliases: Vec::new(),
            },
            "vault-secret-marker".into(),
        )
        .expect("save portable account");
        export_profile(
            source_path,
            archive.to_string_lossy().into_owned(),
            "correct horse battery staple".into(),
        )
        .expect("export profile");
        assert!(
            !fs::read(&archive)
                .expect("archive")
                .windows("vault-secret-marker".len())
                .any(|window| window == b"vault-secret-marker")
        );

        open_workspace(target_path.clone()).expect("target workspace");
        let restored = import_profile(
            target_path,
            archive.to_string_lossy().into_owned(),
            "correct horse battery staple".into(),
        )
        .expect("import profile");
        assert!(
            restored
                .mail_accounts
                .iter()
                .any(|account| account.id == "portable-account")
        );
        let store = open_profile_store(&target).expect("restored storage");
        let account = mail_account_from_input(MailAccountInput {
            id: "portable-account".into(),
            provider: "imap".into(),
            display_name: "Portable Account".into(),
            email: "portable@example.org".into(),
            imap_host: "imap.example.org".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "portable@example.org".into(),
            smtp_host: "smtp.example.org".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "portable@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .expect("restored account id");
        assert_eq!(
            store.get(&account.id, "password").expect("restored secret"),
            Some("vault-secret-marker".into())
        );

        for path in [&source, &target] {
            for suffix in ["", "-shm", "-wal"] {
                let _ = fs::remove_file(format!("{}{suffix}", path.display()));
            }
            let _ = fs::remove_dir_all(path.with_extension("objects"));
        }
        let _ = fs::remove_file(archive);
    }

    #[test]
    fn closing_a_reminder_of_a_microsoft_event_needs_no_upload() {
        use super::PROVIDER_MICROSOFT_GRAPH;
        use maicenta_application::{DavStore, WorkspaceStore};
        use maicenta_domain::{
            CalendarEvent, CollectionId, CollectionKind, DavAccount, DavCollection, SyncMetadata,
            WorkspaceItemId,
        };

        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        let mut store = open_profile_store(&path).unwrap();
        let microsoft = mail_account_from_input(MailAccountInput {
            id: "work".into(),
            provider: PROVIDER_MICROSOFT_GRAPH.into(),
            display_name: "Work".into(),
            email: "user@example.org".into(),
            imap_host: "outlook.office365.com".into(),
            imap_port: 993,
            imap_security: "tls".into(),
            imap_username: "user@example.org".into(),
            smtp_host: "smtp.office365.com".into(),
            smtp_port: 587,
            smtp_security: "starttls".into(),
            smtp_username: "user@example.org".into(),
            sender_name: None,
            aliases: Vec::new(),
        })
        .unwrap();
        store.save_mail_account(&microsoft).unwrap();
        store
            .save_dav_account(&DavAccount {
                id: AccountId::parse("caldav").unwrap(),
                display_name: "CalDAV".into(),
                server_url: "https://example.invalid".into(),
                username: "synthetic".into(),
                last_sync_at_ms: None,
            })
            .unwrap();
        for (id, account) in [("work.calendar", "work"), ("caldav.calendar", "caldav")] {
            store
                .save_dav_collection(&DavCollection {
                    id: CollectionId::parse(id).unwrap(),
                    account_id: AccountId::parse(account).unwrap(),
                    kind: CollectionKind::Calendar,
                    href: format!("/{id}/"),
                    display_name: id.into(),
                    color: None,
                    ctag: None,
                    enabled: true,
                    position: 0,
                })
                .unwrap();
            store
                .save_calendar_event(&CalendarEvent {
                    id: WorkspaceItemId::parse(format!("{id}.event")).unwrap(),
                    title: "Daily".into(),
                    starts_at_ms: 1_000_000,
                    ends_at_ms: 2_000_000,
                    all_day: false,
                    location: None,
                    description: None,
                    reminder_minutes_before: Some(15),
                    reminder_dismissed_through_ms: None,
                    recurrence: None,
                    exception_dates: Vec::new(),
                    sync: SyncMetadata {
                        collection_id: Some(CollectionId::parse(id).unwrap()),
                        uid: Some("event".into()),
                        remote_href: Some("event".into()),
                        etag: Some("server".into()),
                        dirty: false,
                    },
                })
                .unwrap();
        }
        drop(store);
        let save = |collection: &str, title: &str| {
            super::save_local_calendar_event(
                database_path.clone(),
                LocalCalendarEventInput {
                    id: format!("{collection}.event"),
                    title: title.into(),
                    starts_at_ms: 1_000_000,
                    ends_at_ms: 2_000_000,
                    all_day: false,
                    location: None,
                    description: None,
                    reminder_minutes_before: Some(15),
                    reminder_dismissed_through_ms: Some(1_000_000),
                    recurrence: None,
                    exception_dates: Vec::new(),
                    collection_id: Some(collection.into()),
                },
            )
            .unwrap();
            let event = open_profile_store(&path)
                .unwrap()
                .find_calendar_event(
                    &WorkspaceItemId::parse(format!("{collection}.event")).unwrap(),
                )
                .unwrap()
                .unwrap();
            assert_eq!(event.reminder_dismissed_through_ms, Some(1_000_000));
            event.sync.dirty
        };

        assert!(
            !save("work.calendar", "Daily"),
            "Graph keeps no closed reminders, so there is nothing to upload"
        );
        assert!(
            save("work.calendar", "Daily standup"),
            "a real edit is uploaded"
        );
        assert!(
            save("caldav.calendar", "Daily"),
            "CalDAV stores the closed reminder on the server"
        );
        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn returns_dav_recovery_without_credentials_and_after_account_removal() {
        use maicenta_application::{DavItemKind, DavStore, WorkspaceStore};
        use maicenta_domain::{
            CollectionId, CollectionKind, DavAccount, DavCollection, SyncMetadata, TaskItem,
            TaskPriority, TaskStatus, WorkspaceItemId,
        };

        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        let sync_without_network = || {
            use std::{
                future::Future,
                task::{Context, Poll, Waker},
            };
            let mut future = std::pin::pin!(super::synchronize_dav_accounts(database_path.clone()));
            match future
                .as_mut()
                .poll(&mut Context::from_waker(Waker::noop()))
            {
                Poll::Ready(result) => result.unwrap(),
                Poll::Pending => panic!("missing credentials must not initiate network work"),
            }
        };

        let mut store = open_profile_store(&path).unwrap();
        let account = DavAccount {
            id: AccountId::parse("synthetic").unwrap(),
            display_name: "Synthetic".into(),
            server_url: "https://example.invalid".into(),
            username: "synthetic".into(),
            last_sync_at_ms: None,
        };
        store.save_dav_account(&account).unwrap();
        let collection = DavCollection {
            id: CollectionId::parse("synthetic.tasks").unwrap(),
            account_id: account.id.clone(),
            kind: CollectionKind::TaskList,
            href: "/tasks/".into(),
            display_name: "Tasks".into(),
            color: None,
            ctag: None,
            enabled: true,
            position: 0,
        };
        store.save_dav_collection(&collection).unwrap();
        let task = TaskItem {
            id: WorkspaceItemId::parse("synthetic.task").unwrap(),
            title: "Local edit".into(),
            description: Some("Synthetic recovery notes".into()),
            starts_at_ms: None,
            due_at_ms: None,
            status: TaskStatus::NotStarted,
            priority: TaskPriority::Normal,
            reminder_at_ms: None,
            reminder_dismissed: false,
            completed_at_ms: None,
            categories: Some(Vec::new()),
            sync: SyncMetadata {
                collection_id: Some(collection.id.clone()),
                uid: Some("task".into()),
                remote_href: Some("/tasks/task.ics".into()),
                etag: Some("old".into()),
                dirty: true,
            },
        };
        store.save_task(&task).unwrap();
        store
            .preserve_dav_conflict(
                &collection,
                &task.id,
                DavItemKind::Task,
                "/tasks/task.ics",
                "task",
            )
            .unwrap();
        let recovery_id = store.list_dav_conflicts(None).unwrap()[0]
            .recovery_id
            .to_string();
        drop(store);
        // No password is present: the bridge must surface the persisted notice
        // without making any request to the synthetic server URL.
        let result = sync_without_network();
        assert_eq!(result.warnings.len(), 2);
        assert!(
            result
                .warnings
                .iter()
                .any(|warning| warning.contains("Konfliktkopie"))
        );
        assert!(
            result
                .snapshot
                .tasks
                .iter()
                .any(|task| task.id == recovery_id && task.collection_id.is_none())
        );
        super::delete_dav_account(database_path.clone(), account.id.to_string()).unwrap();
        let result = sync_without_network();
        assert_eq!(result.warnings.len(), 1);
        assert_eq!(result.snapshot.tasks.len(), 1);
        super::delete_local_task(database_path.clone(), recovery_id).unwrap();
        let result = sync_without_network();
        assert_eq!(result.warnings, Vec::<String>::new());
        for suffix in ["", "-shm", "-wal"] {
            let _ = fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    fn temporary_database_path() -> PathBuf {
        let unique = SystemTime::now()
            .duration_since(SystemTime::UNIX_EPOCH)
            .expect("system clock")
            .as_nanos();
        let serial = NEXT_DATABASE_ID.fetch_add(1, Ordering::Relaxed);
        std::env::temp_dir().join(format!(
            "maicenta-bridge-{}-{unique}-{serial}.sqlite",
            std::process::id()
        ))
    }

    #[test]
    fn validates_and_normalizes_sender_aliases_from_account_input() {
        let aliases = sender_aliases_from_input(
            vec![
                SenderAliasDto {
                    address: " kontakt@example.org ".into(),
                    display_name: Some(" Support ".into()),
                },
                SenderAliasDto {
                    address: String::new(),
                    display_name: None,
                },
                SenderAliasDto {
                    address: "USER@example.org".into(),
                    display_name: None,
                },
                SenderAliasDto {
                    address: "Kontakt@example.org".into(),
                    display_name: None,
                },
                SenderAliasDto {
                    address: "info@example.org".into(),
                    display_name: Some("   ".into()),
                },
            ],
            "user@example.org",
        )
        .expect("valid aliases");

        assert_eq!(
            aliases,
            vec![
                MailAddress::new("kontakt@example.org", Some("Support".into())).expect("alias"),
                MailAddress::new("info@example.org", None).expect("alias"),
            ]
        );
        assert!(
            sender_aliases_from_input(
                vec![SenderAliasDto {
                    address: "not an address".into(),
                    display_name: None,
                }],
                "user@example.org",
            )
            .is_err(),
            "malformed alias addresses are rejected"
        );
    }

    #[test]
    fn exposes_saved_aliases_in_the_account_snapshot() {
        let path = temporary_database_path();
        let database_path = path.to_string_lossy().into_owned();
        open_workspace(database_path.clone()).expect("seed workspace");
        save_mail_account(
            database_path.clone(),
            MailAccountInput {
                id: "alias-test".into(),
                provider: "imap".into(),
                display_name: "Alias Test".into(),
                email: "user@example.org".into(),
                imap_host: "imap.example.org".into(),
                imap_port: 993,
                imap_security: "tls".into(),
                imap_username: "user@example.org".into(),
                smtp_host: "smtp.example.org".into(),
                smtp_port: 465,
                smtp_security: "tls".into(),
                smtp_username: "user@example.org".into(),
                sender_name: None,
                aliases: vec![SenderAliasDto {
                    address: "kontakt@example.org".into(),
                    display_name: Some("Support".into()),
                }],
            },
            "app-password".into(),
        )
        .expect("save account");

        let snapshot = open_workspace(database_path.clone()).expect("snapshot");
        let account = snapshot
            .mail_accounts
            .iter()
            .find(|account| account.id == "alias-test")
            .expect("saved account");
        assert_eq!(account.aliases.len(), 1);
        assert_eq!(account.aliases[0].address, "kontakt@example.org");
        assert_eq!(account.aliases[0].display_name.as_deref(), Some("Support"));

        let replaced = save_mail_account_aliases(
            database_path.clone(),
            "alias-test".into(),
            vec![
                SenderAliasDto {
                    address: "info@example.org".into(),
                    display_name: None,
                },
                SenderAliasDto {
                    address: "user@example.org".into(),
                    display_name: None,
                },
            ],
        )
        .expect("replace aliases");
        assert_eq!(replaced.len(), 1, "the primary address is not an alias");
        assert_eq!(replaced[0].address, "info@example.org");
        assert!(
            save_mail_account_aliases(database_path, "missing".into(), Vec::new()).is_err(),
            "unknown accounts are rejected"
        );
        let _ = std::fs::remove_file(path);
    }
}

#[cfg(test)]
mod reauthentication_tests {
    use maicenta_domain::AccountId;

    use super::{
        REAUTHENTICATION_REQUIRED, is_rejected_sign_in, reauthentication_required,
        refresh_status_is_temporary,
    };

    #[test]
    fn marks_rejected_sign_ins_for_the_app() {
        assert!(is_rejected_sign_in(
            "mail server authentication failed: [AUTHENTICATIONFAILED] Invalid credentials"
        ));
        assert!(is_rejected_sign_in(
            "OAuth token refresh failed with HTTP 400: invalid_grant"
        ));
        assert!(!is_rejected_sign_in("connection timed out"));
        assert!(!is_rejected_sign_in(
            "mail server connection failed: the server turned the sign-in away for now: x"
        ));
        assert!(!is_rejected_sign_in(
            "the OAuth authorization server could not be reached: error sending request"
        ));
        assert!(!is_rejected_sign_in(
            "the OAuth authorization server is not available right now (HTTP 503)"
        ));
        for temporary in [500, 502, 503, 408, 429] {
            assert!(refresh_status_is_temporary(
                reqwest::StatusCode::from_u16(temporary).expect("status")
            ));
        }
        for definitive in [400, 401, 403] {
            assert!(!refresh_status_is_temporary(
                reqwest::StatusCode::from_u16(definitive).expect("status")
            ));
        }

        let account = AccountId::parse("account.gmail-1").expect("valid id");
        assert_eq!(
            reauthentication_required(&account, "mail server authentication failed: x"),
            format!(
                "{REAUTHENTICATION_REQUIRED}:account.gmail-1:mail server authentication failed: x"
            )
        );
    }
}

#[cfg(test)]
mod inline_image_tests {
    use super::{InlineImageInput, MAX_INLINE_IMAGES, inline_image_attachments};

    const PNG: &[u8] = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR";

    fn image(content_id: &str, content_type: &str, data: &[u8]) -> InlineImageInput {
        InlineImageInput {
            content_id: content_id.to_owned(),
            content_type: content_type.to_owned(),
            data: data.to_vec(),
        }
    }

    #[test]
    fn turns_pasted_images_into_inline_parts() {
        let parts = inline_image_attachments(vec![
            image("image-1.ab12@maicenta", "image/png", PNG),
            image(
                "image-2.cd34@maicenta",
                "IMAGE/JPEG",
                &[0xFF, 0xD8, 0xFF, 0xE0],
            ),
        ])
        .expect("valid images");

        assert_eq!(parts.len(), 2);
        assert_eq!(parts[0].file_name, "image-1.png");
        assert_eq!(parts[0].content_type, "image/png");
        assert_eq!(
            parts[0].content_id.as_deref(),
            Some("image-1.ab12@maicenta")
        );
        assert_eq!(parts[1].file_name, "image-2.jpg");
        assert_eq!(parts[1].content_type, "image/jpeg");
    }

    #[test]
    fn rejects_images_that_could_break_or_disguise_the_message() {
        for images in [
            vec![image("no-domain", "image/png", PNG)],
            vec![image("Upper@maicenta", "image/png", PNG)],
            vec![image("a b@maicenta", "image/png", PNG)],
            vec![image("a>@maicenta", "image/png", PNG)],
            vec![
                image("same@maicenta", "image/png", PNG),
                image("same@maicenta", "image/png", PNG),
            ],
            vec![image("a@maicenta", "image/jpeg", PNG)],
            vec![image("a@maicenta", "image/svg+xml", b"<svg></svg>")],
            (0..=MAX_INLINE_IMAGES)
                .map(|index| image(&format!("image-{index}@maicenta"), "image/png", PNG))
                .collect(),
        ] {
            assert!(inline_image_attachments(images).is_err());
        }
    }
}

#[cfg(test)]
mod body_backfill_tests {
    use maicenta_application::{RemoteMessageIdentity, RemoteMessageMetadata};
    use maicenta_domain::{AccountId, MessageId};

    use super::recent_imap_messages;

    fn cached(mailbox: &str, uid: u32) -> RemoteMessageMetadata {
        RemoteMessageMetadata {
            message_id: MessageId::parse(format!("work.{mailbox}.{uid}")).expect("message id"),
            account_id: AccountId::parse("work").expect("account id"),
            remote_mailbox: mailbox.into(),
            identity: RemoteMessageIdentity::ImapUid {
                uid_validity: 1,
                uid,
            },
            catalog_complete: true,
            body_requested: false,
            body_complete: false,
        }
    }

    #[test]
    fn picks_the_newest_messages_of_each_folder() {
        let messages = [
            cached("INBOX", 3),
            cached("INBOX", 9),
            cached("INBOX", 5),
            cached("Archive", 1),
        ];
        let mut recent = recent_imap_messages(&messages, 2)
            .into_iter()
            .map(|id| id.to_string())
            .collect::<Vec<_>>();
        recent.sort();
        assert_eq!(recent, ["work.Archive.1", "work.INBOX.5", "work.INBOX.9"]);
    }
}
