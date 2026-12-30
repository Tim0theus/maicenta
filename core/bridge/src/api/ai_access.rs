//! Settings, state and log of the AI access: the local MCP endpoint through
//! which AI clients read, and where the user allows it change, the mail
//! accounts and tasks the user shared.

use std::{path::Path, time::Duration};

use maicenta_application::{MailAccountStore, language::localized};

use super::workspace::open_profile_store;
use crate::ai_access::{self, LOCAL_ACCOUNT_ID, MIN_PORT, Settings, TaskAccess};

/// An account the user can share with AI clients.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AiAccessAccountDto {
    pub id: String,
    pub name: String,
    /// Empty for the local folders.
    pub address: String,
}

/// The settings of the AI access and whether its endpoint runs.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AiAccessStateDto {
    pub enabled: bool,
    pub port: u16,
    pub token: String,
    /// The accounts the user shared.
    pub account_ids: Vec<String>,
    /// Shared accounts whose mail clients may mark read, unread or flagged.
    pub mark_account_ids: Vec<String>,
    /// Shared accounts whose mail clients may move.
    pub move_account_ids: Vec<String>,
    /// Shared accounts in which clients may write drafts.
    pub draft_account_ids: Vec<String>,
    /// Whether missing mail text is fetched from the server for clients.
    pub fetch_content: bool,
    /// What clients may do with the tasks: `off`, `read`, `edit`, which
    /// includes creating and completing them, or `delete`, which includes
    /// all of it.
    pub task_access: String,
    /// Every account that can be shared.
    pub accounts: Vec<AiAccessAccountDto>,
    pub running: bool,
    /// Why the endpoint does not run although it is enabled.
    pub error: Option<String>,
}

/// What the user allows; see [`AiAccessStateDto`].
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AiAccessSettingsInput {
    pub enabled: bool,
    pub port: u16,
    pub account_ids: Vec<String>,
    pub mark_account_ids: Vec<String>,
    pub move_account_ids: Vec<String>,
    pub draft_account_ids: Vec<String>,
    pub fetch_content: bool,
    /// What clients may do with the tasks: `off`, `read`, `edit`, which
    /// includes creating and completing them, or `delete`, which includes
    /// all of it.
    pub task_access: String,
}

/// One access of an AI client.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct AiAccessLogEntryDto {
    pub at_ms: i64,
    /// The tool the client used, such as `read_message`.
    pub tool: String,
    /// What it asked for: a folder, a search, the subject of a mail.
    pub detail: String,
    pub count: Option<u32>,
    /// Why the tool failed; `None` when it succeeded.
    pub error: Option<String>,
}

/// Loads the settings without starting or stopping anything.
///
/// # Errors
///
/// Returns an error when the profile cannot be read.
pub fn load_ai_access(database_path: String) -> Result<AiAccessStateDto, String> {
    let store = open_profile_store(&database_path)?;
    let settings = Settings::load(&store)?;
    state(Path::new(&database_path), &store, settings, None)
}

/// Starts or stops the endpoint as the stored settings say; the app calls
/// it after opening a profile. A port that is taken is reported in
/// `error`, not as a failure.
///
/// # Errors
///
/// Returns an error when the profile cannot be read.
pub fn apply_ai_access(
    database_path: String,
    utc_offset_minutes: i32,
) -> Result<AiAccessStateDto, String> {
    let store = open_profile_store(&database_path)?;
    let settings = Settings::load(&store)?;
    let error = ai_access::apply(Path::new(&database_path), &settings, utc_offset_minutes).err();
    state(Path::new(&database_path), &store, settings, error)
}

/// Saves what the user allowed and starts, restarts or stops the endpoint
/// to match. Enabling the access the first time creates its token. A right
/// is kept only for an account that is shared.
///
/// # Errors
///
/// Returns an error for a port below 1024 or when the settings cannot be
/// saved.
pub fn save_ai_access(
    database_path: String,
    input: AiAccessSettingsInput,
    utc_offset_minutes: i32,
) -> Result<AiAccessStateDto, String> {
    if input.port < MIN_PORT {
        return Err(format!("the port must be {MIN_PORT} or higher"));
    }
    let mut store = open_profile_store(&database_path)?;
    let shareable = shareable_accounts(&store)?;
    let known = |ids: &[String]| -> Vec<String> {
        shareable
            .iter()
            .filter(|account| ids.contains(&account.id))
            .map(|account| account.id.clone())
            .collect()
    };
    let mut settings = Settings::load(&store)?;
    settings.enabled = input.enabled;
    settings.port = input.port;
    settings.account_ids = known(&input.account_ids);
    settings.mark_ids = known(&input.mark_account_ids);
    settings.move_ids = known(&input.move_account_ids);
    settings.draft_ids = known(&input.draft_account_ids);
    settings.fetch_content = input.fetch_content;
    settings.tasks = TaskAccess::from_key(&input.task_access)
        .ok_or_else(|| format!("unknown task access {}", input.task_access))?;
    let mut settings = settings.restricted_to_shared();
    if settings.token.is_empty() && settings.enabled {
        settings.token = ai_access::new_token()?;
    }
    settings.save(&mut store)?;
    let error = ai_access::apply(Path::new(&database_path), &settings, utc_offset_minutes).err();
    state(Path::new(&database_path), &store, settings, error)
}

/// Replaces the token, which disconnects every client that has the old
/// one until it is given the new one.
///
/// # Errors
///
/// Returns an error when the settings cannot be saved.
pub fn renew_ai_access_token(
    database_path: String,
    utc_offset_minutes: i32,
) -> Result<AiAccessStateDto, String> {
    let mut store = open_profile_store(&database_path)?;
    let mut settings = Settings::load(&store)?;
    settings.token = ai_access::new_token()?;
    settings.save(&mut store)?;
    let error = ai_access::apply(Path::new(&database_path), &settings, utc_offset_minutes).err();
    state(Path::new(&database_path), &store, settings, error)
}

/// Stops the endpoint, for example before another profile is opened.
pub fn stop_ai_access() {
    ai_access::stop();
}

/// Tells the AI access whether the app is online: mail text is fetched
/// from the server for clients only then.
#[flutter_rust_bridge::frb(sync)]
pub fn set_ai_access_online(online: bool) {
    ai_access::set_online(online);
}

/// How many changes AI clients made since the app started.
#[flutter_rust_bridge::frb(sync)]
#[must_use]
pub fn ai_access_changes() -> u64 {
    ai_access::changes()
}

/// Waits until AI clients changed the profile, that is until the count of
/// their changes differs from `seen`, for at most `timeout_seconds`.
/// Returns the count, which equals `seen` when nothing changed in time.
pub async fn wait_for_ai_access_change(seen: u64, timeout_seconds: u32) -> u64 {
    let poll = Duration::from_millis(250);
    let mut waited = Duration::ZERO;
    let timeout = Duration::from_secs(u64::from(timeout_seconds.clamp(1, 300)));
    loop {
        let changes = ai_access::changes();
        if changes != seen || waited >= timeout {
            return changes;
        }
        tokio::time::sleep(poll).await;
        waited += poll;
    }
}

/// The logged accesses, newest first.
///
/// # Errors
///
/// Returns an error when the profile cannot be read.
pub fn load_ai_access_log(database_path: String) -> Result<Vec<AiAccessLogEntryDto>, String> {
    let store = open_profile_store(&database_path)?;
    Ok(ai_access::load_log(&store)?
        .into_iter()
        .map(|entry| AiAccessLogEntryDto {
            at_ms: entry.at_ms,
            tool: entry.tool,
            detail: entry.detail,
            count: entry.count,
            error: entry.error,
        })
        .collect())
}

/// Empties the log.
///
/// # Errors
///
/// Returns an error when the profile cannot be written.
pub fn clear_ai_access_log(database_path: String) -> Result<(), String> {
    ai_access::clear_log(Path::new(&database_path))
}

fn shareable_accounts(store: &impl MailAccountStore) -> Result<Vec<AiAccessAccountDto>, String> {
    let mut accounts: Vec<AiAccessAccountDto> = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(|account| AiAccessAccountDto {
            id: account.id.as_str().to_owned(),
            name: account.display_name,
            address: account.email.address().to_owned(),
        })
        .collect();
    accounts.push(AiAccessAccountDto {
        id: LOCAL_ACCOUNT_ID.to_owned(),
        name: localized("Lokale Ordner", "Local folders").to_owned(),
        address: String::new(),
    });
    Ok(accounts)
}

fn state(
    database_path: &Path,
    store: &impl MailAccountStore,
    settings: Settings,
    error: Option<String>,
) -> Result<AiAccessStateDto, String> {
    let accounts = shareable_accounts(store)?;
    let listed = |ids: Vec<String>| -> Vec<String> {
        ids.into_iter()
            .filter(|id| accounts.iter().any(|account| &account.id == id))
            .collect()
    };
    Ok(AiAccessStateDto {
        enabled: settings.enabled,
        port: settings.port,
        token: settings.token,
        account_ids: listed(settings.account_ids),
        mark_account_ids: listed(settings.mark_ids),
        move_account_ids: listed(settings.move_ids),
        draft_account_ids: listed(settings.draft_ids),
        fetch_content: settings.fetch_content,
        task_access: settings.tasks.key().to_owned(),
        accounts,
        running: settings.enabled && ai_access::is_running(database_path),
        error: if settings.enabled { error } else { None },
    })
}
