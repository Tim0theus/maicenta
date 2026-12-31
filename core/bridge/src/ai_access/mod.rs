//! Local MCP endpoint through which AI clients such as Claude, ChatGPT or
//! Codex work with the mail and tasks the user allowed them to.
//!
//! The endpoint runs inside the app: it listens on 127.0.0.1 only, asks for
//! the bearer token the user copied into the client, and serves the profile
//! the app has open, so no second process opens the encrypted database.
//! Clients read the accounts the user shared, with the files attached to
//! their mail; per account the user may also
//! let them change the read state and flag of mail, move mail and write
//! drafts, with files they upload. Tasks are shared separately, for reading,
//! changing or also deleting. Changes go the way the user's own changes go:
//! they are stored in the profile and reach the server with the app's next
//! synchronization. Nothing is ever sent. Mail text MAICENTA does not hold is fetched from
//! the server, like an attachment, only when the user allowed it and the app is online.

mod downloads;
mod http;
mod tools;
mod uploads;

use std::{
    collections::HashSet,
    io::ErrorKind,
    net::{Ipv4Addr, TcpListener},
    path::{Path, PathBuf},
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering},
    },
    thread::{self, JoinHandle},
    time::Duration,
};

use maicenta_application::WorkspaceStore;
use serde_json::{Value, json};
use zeroize::Zeroizing;

use crate::api::workspace::open_profile_store;

/// Port the endpoint listens on until the user picks another.
pub(crate) const DEFAULT_PORT: u16 = 47_823;
/// The lowest port the user may pick: lower ones need privileges.
pub(crate) const MIN_PORT: u16 = 1024;
/// Id of the local folders, which are no mail account but may be shared.
pub(crate) const LOCAL_ACCOUNT_ID: &str = "personal";
const MAX_LOG_ENTRIES: usize = 200;
/// Stays below the 20 000 characters a profile preference holds.
const MAX_LOG_CHARS: usize = 19_000;
const MAX_LOG_DETAIL_CHARS: usize = 160;
/// Requests served at the same time; more are refused until one ends.
const MAX_CONNECTIONS: usize = 8;
const ACCEPT_POLL: Duration = Duration::from_millis(100);

/// How far clients may work with the user's tasks. Each step includes the
/// ones before it.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq, PartialOrd)]
pub(crate) enum TaskAccess {
    #[default]
    Off,
    Read,
    /// Create and change tasks, also complete them.
    Edit,
    /// Delete tasks as well; they are gone for good.
    Delete,
}

impl TaskAccess {
    const ALL: [Self; 4] = [Self::Off, Self::Read, Self::Edit, Self::Delete];

    pub(crate) const fn key(self) -> &'static str {
        match self {
            Self::Off => "off",
            Self::Read => "read",
            Self::Edit => "edit",
            Self::Delete => "delete",
        }
    }

    pub(crate) fn from_key(key: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|access| access.key() == key)
    }
}

/// What the user allowed, as stored in the profile.
#[derive(Clone, Debug, Eq, PartialEq)]
pub(crate) struct Settings {
    pub(crate) enabled: bool,
    pub(crate) port: u16,
    pub(crate) token: String,
    /// The accounts clients may read.
    pub(crate) account_ids: Vec<String>,
    /// Shared accounts whose mail clients may mark read, unread or flagged.
    pub(crate) mark_ids: Vec<String>,
    /// Shared accounts whose mail clients may move between folders.
    pub(crate) move_ids: Vec<String>,
    /// Shared accounts in which clients may write drafts.
    pub(crate) draft_ids: Vec<String>,
    /// Whether mail text MAICENTA does not hold yet is fetched from the
    /// server when a client reads the mail.
    pub(crate) fetch_content: bool,
    pub(crate) tasks: TaskAccess,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            enabled: false,
            port: DEFAULT_PORT,
            token: String::new(),
            account_ids: Vec::new(),
            mark_ids: Vec::new(),
            move_ids: Vec::new(),
            draft_ids: Vec::new(),
            fetch_content: false,
            tasks: TaskAccess::Off,
        }
    }
}

fn string_list(value: &Value) -> Vec<String> {
    value
        .as_array()
        .map(|ids| {
            ids.iter()
                .filter_map(Value::as_str)
                .map(str::to_owned)
                .collect()
        })
        .unwrap_or_default()
}

impl Settings {
    /// Reads the settings; a profile without any gets the defaults.
    pub(crate) fn load(store: &impl WorkspaceStore) -> Result<Self, String> {
        let Some(stored) = store
            .ai_access_settings()
            .map_err(|error| error.to_string())?
        else {
            return Ok(Self::default());
        };
        let value: Value = serde_json::from_str(&stored).map_err(|error| error.to_string())?;
        let defaults = Self::default();
        Ok(Self {
            enabled: value["enabled"].as_bool().unwrap_or(defaults.enabled),
            port: value["port"]
                .as_u64()
                .and_then(|port| u16::try_from(port).ok())
                .filter(|port| *port >= MIN_PORT)
                .unwrap_or(defaults.port),
            token: value["token"].as_str().unwrap_or_default().to_owned(),
            account_ids: string_list(&value["accounts"]),
            mark_ids: string_list(&value["mark"]),
            move_ids: string_list(&value["move"]),
            draft_ids: string_list(&value["drafts"]),
            fetch_content: value["fetch"].as_bool().unwrap_or(defaults.fetch_content),
            tasks: value["tasks"]
                .as_str()
                .and_then(TaskAccess::from_key)
                .unwrap_or_default(),
        }
        .restricted_to_shared())
    }

    /// The settings with every right limited to the shared accounts: a
    /// client cannot change mail it may not read.
    pub(crate) fn restricted_to_shared(mut self) -> Self {
        let shared = self.account_ids.clone();
        for ids in [&mut self.mark_ids, &mut self.move_ids, &mut self.draft_ids] {
            ids.retain(|id| shared.contains(id));
        }
        self
    }

    pub(crate) fn save(&self, store: &mut impl WorkspaceStore) -> Result<(), String> {
        let value = json!({
            "enabled": self.enabled,
            "port": self.port,
            "token": self.token,
            "accounts": self.account_ids,
            "mark": self.mark_ids,
            "move": self.move_ids,
            "drafts": self.draft_ids,
            "fetch": self.fetch_content,
            "tasks": self.tasks.key(),
        });
        store
            .save_ai_access_settings(&value.to_string())
            .map_err(|error| error.to_string())
    }
}

/// A new random token for the clients to present.
pub(crate) fn new_token() -> Result<String, String> {
    let mut bytes = Zeroizing::new([0_u8; 32]);
    getrandom::fill(bytes.as_mut()).map_err(|error| error.to_string())?;
    let mut token = String::from("mct_");
    for byte in bytes.iter() {
        token.push_str(&format!("{byte:02x}"));
    }
    Ok(token)
}

/// What one running endpoint serves; requests share it read-only.
pub(crate) struct Context {
    pub(crate) database_path: PathBuf,
    pub(crate) port: u16,
    pub(crate) token: Zeroizing<String>,
    pub(crate) account_ids: HashSet<String>,
    pub(crate) mark_ids: HashSet<String>,
    pub(crate) move_ids: HashSet<String>,
    pub(crate) draft_ids: HashSet<String>,
    pub(crate) fetch_content: bool,
    pub(crate) tasks: TaskAccess,
    /// Minutes the user's clock is ahead of UTC, for dates in searches and
    /// in what the tools return.
    pub(crate) utc_offset_minutes: i32,
    /// Files waiting for the draft they are attached to.
    pub(crate) uploads: uploads::Uploads,
    /// Addresses clients download attachments from.
    pub(crate) downloads: downloads::Downloads,
}

impl Context {
    pub(crate) fn new(database_path: &Path, settings: &Settings, utc_offset_minutes: i32) -> Self {
        let set = |ids: &[String]| ids.iter().cloned().collect();
        Self {
            database_path: database_path.to_owned(),
            port: settings.port,
            token: Zeroizing::new(settings.token.clone()),
            account_ids: set(&settings.account_ids),
            mark_ids: set(&settings.mark_ids),
            move_ids: set(&settings.move_ids),
            draft_ids: set(&settings.draft_ids),
            fetch_content: settings.fetch_content,
            tasks: settings.tasks,
            utc_offset_minutes,
            uploads: uploads::Uploads::default(),
            downloads: downloads::Downloads::default(),
        }
    }
}

/// Counts the changes clients made, so the app knows when to show them.
static CHANGES: AtomicU64 = AtomicU64::new(0);

/// Whether the app is online; mail text is fetched only then.
static ONLINE: AtomicBool = AtomicBool::new(false);

/// The secret part of an address that stands in for the token.
fn random_id() -> Result<String, String> {
    let mut random = [0_u8; 32];
    getrandom::fill(&mut random).map_err(|error| error.to_string())?;
    Ok(random.iter().map(|byte| format!("{byte:02x}")).collect())
}

/// Tells the app that a client changed the profile.
pub(crate) fn note_change() {
    CHANGES.fetch_add(1, Ordering::SeqCst);
}

/// How many changes clients made since the app started.
pub(crate) fn changes() -> u64 {
    CHANGES.load(Ordering::SeqCst)
}

pub(crate) fn set_online(online: bool) {
    ONLINE.store(online, Ordering::SeqCst);
}

pub(crate) fn is_online() -> bool {
    ONLINE.load(Ordering::SeqCst)
}

#[derive(Clone, Debug, Eq, PartialEq)]
struct ServerKey {
    database_path: PathBuf,
    settings: Settings,
    utc_offset_minutes: i32,
}

struct Running {
    key: ServerKey,
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Running {
    fn shut_down(mut self) {
        self.stop.store(true, Ordering::Relaxed);
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

static SERVER: Mutex<Option<Running>> = Mutex::new(None);

/// Starts, restarts or stops the endpoint so it matches `settings`.
///
/// # Errors
///
/// Returns why the endpoint could not listen, such as a port in use.
pub(crate) fn apply(
    database_path: &Path,
    settings: &Settings,
    utc_offset_minutes: i32,
) -> Result<(), String> {
    let mut server = SERVER
        .lock()
        .map_err(|_| "the AI access state was poisoned".to_owned())?;
    let key = ServerKey {
        database_path: database_path.to_owned(),
        settings: settings.clone(),
        utc_offset_minutes,
    };
    if server
        .as_ref()
        .is_some_and(|running| running.key == key && settings.enabled)
    {
        return Ok(());
    }
    if let Some(running) = server.take() {
        running.shut_down();
    }
    if !settings.enabled {
        return Ok(());
    }
    if settings.token.is_empty() {
        return Err("the AI access has no token".into());
    }
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, settings.port))
        .map_err(|error| format!("127.0.0.1:{}: {error}", settings.port))?;
    listener
        .set_nonblocking(true)
        .map_err(|error| error.to_string())?;
    let context = Arc::new(Context::new(database_path, settings, utc_offset_minutes));
    let stop = Arc::new(AtomicBool::new(false));
    let thread = {
        let stop = Arc::clone(&stop);
        thread::Builder::new()
            .name("maicenta-ai-access".into())
            .spawn(move || accept_requests(&listener, &stop, &context))
            .map_err(|error| error.to_string())?
    };
    *server = Some(Running {
        key,
        stop,
        thread: Some(thread),
    });
    Ok(())
}

/// Stops the endpoint, if it runs.
pub(crate) fn stop() {
    let running = SERVER.lock().ok().and_then(|mut server| server.take());
    if let Some(running) = running {
        running.shut_down();
    }
}

/// Whether the endpoint runs for the profile at `database_path`.
pub(crate) fn is_running(database_path: &Path) -> bool {
    SERVER.lock().is_ok_and(|server| {
        server.as_ref().is_some_and(|running| {
            running.key.database_path == database_path
                && running
                    .thread
                    .as_ref()
                    .is_some_and(|thread| !thread.is_finished())
        })
    })
}

fn accept_requests(listener: &TcpListener, stop: &AtomicBool, context: &Arc<Context>) {
    let active = Arc::new(AtomicUsize::new(0));
    while !stop.load(Ordering::Relaxed) {
        match listener.accept() {
            Ok((stream, _)) => {
                if active.fetch_add(1, Ordering::SeqCst) >= MAX_CONNECTIONS {
                    active.fetch_sub(1, Ordering::SeqCst);
                    http::refuse_busy(stream);
                    continue;
                }
                let (context, finished) = (Arc::clone(context), Arc::clone(&active));
                let spawned = thread::Builder::new()
                    .name("maicenta-ai-request".into())
                    .spawn(move || {
                        http::serve_connection(stream, &context);
                        finished.fetch_sub(1, Ordering::SeqCst);
                    });
                if spawned.is_err() {
                    active.fetch_sub(1, Ordering::SeqCst);
                }
            }
            Err(error) if error.kind() == ErrorKind::WouldBlock => thread::sleep(ACCEPT_POLL),
            Err(_) => thread::sleep(ACCEPT_POLL),
        }
    }
}

/// One access of an AI client, as the log keeps it.
#[derive(Clone, Debug, Eq, PartialEq)]
pub(crate) struct LogEntry {
    pub(crate) at_ms: i64,
    pub(crate) tool: String,
    /// What was asked for: a folder, a search, the subject of a mail.
    pub(crate) detail: String,
    /// How many results the tool returned, where it lists some.
    pub(crate) count: Option<u32>,
    /// Why the tool failed; `None` when it succeeded.
    pub(crate) error: Option<String>,
}

impl LogEntry {
    fn to_json(&self) -> Value {
        json!({
            "t": self.at_ms,
            "n": self.tool,
            "d": self.detail,
            "c": self.count,
            "e": self.error,
        })
    }

    fn from_json(value: &Value) -> Option<Self> {
        Some(Self {
            at_ms: value["t"].as_i64()?,
            tool: value["n"].as_str()?.to_owned(),
            detail: value["d"].as_str().unwrap_or_default().to_owned(),
            count: value["c"]
                .as_u64()
                .and_then(|count| u32::try_from(count).ok()),
            error: value["e"].as_str().map(str::to_owned),
        })
    }
}

/// Serializes changes of the log, which requests append to concurrently.
static LOG_LOCK: Mutex<()> = Mutex::new(());

/// The logged accesses, newest first.
pub(crate) fn load_log(store: &impl WorkspaceStore) -> Result<Vec<LogEntry>, String> {
    let mut entries = stored_log(store)?;
    entries.reverse();
    Ok(entries)
}

fn stored_log(store: &impl WorkspaceStore) -> Result<Vec<LogEntry>, String> {
    let Some(stored) = store.ai_access_log().map_err(|error| error.to_string())? else {
        return Ok(Vec::new());
    };
    let value: Value = serde_json::from_str(&stored).unwrap_or(Value::Null);
    Ok(value
        .as_array()
        .map(|entries| entries.iter().filter_map(LogEntry::from_json).collect())
        .unwrap_or_default())
}

/// Adds `entry` to the log, dropping the oldest entries beyond its limits.
pub(crate) fn append_log(database_path: &Path, mut entry: LogEntry) -> Result<(), String> {
    let _guard = LOG_LOCK
        .lock()
        .map_err(|_| "the AI access log was poisoned".to_owned())?;
    entry.detail = shorten(&entry.detail, MAX_LOG_DETAIL_CHARS);
    entry.error = entry
        .error
        .map(|error| shorten(&error, MAX_LOG_DETAIL_CHARS));
    let mut store = open_profile_store(database_path)?;
    let mut entries = stored_log(&store)?;
    entries.push(entry);
    let excess = entries.len().saturating_sub(MAX_LOG_ENTRIES);
    entries.drain(..excess);
    loop {
        let serialized = Value::Array(entries.iter().map(LogEntry::to_json).collect()).to_string();
        if serialized.chars().count() <= MAX_LOG_CHARS || entries.len() <= 1 {
            return store
                .save_ai_access_log(&serialized)
                .map_err(|error| error.to_string());
        }
        entries.remove(0);
    }
}

pub(crate) fn clear_log(database_path: &Path) -> Result<(), String> {
    let _guard = LOG_LOCK
        .lock()
        .map_err(|_| "the AI access log was poisoned".to_owned())?;
    open_profile_store(database_path)?
        .save_ai_access_log("[]")
        .map_err(|error| error.to_string())
}

/// `text` cut to at most `limit` characters, marked with an ellipsis.
pub(crate) fn shorten(text: &str, limit: usize) -> String {
    if text.chars().count() <= limit {
        return text.to_owned();
    }
    let mut shortened: String = text.chars().take(limit.saturating_sub(1)).collect();
    shortened.push('…');
    shortened
}

#[cfg(test)]
mod tests {
    use maicenta_storage::SqliteMailStore;

    use super::{LogEntry, Settings, TaskAccess, load_log, new_token, shorten, stored_log};
    use maicenta_application::WorkspaceStore;

    #[test]
    fn keeps_settings_and_falls_back_to_the_defaults() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        assert_eq!(Settings::load(&store), Ok(Settings::default()));
        let settings = Settings {
            enabled: true,
            port: 50_000,
            token: "mct_abc".into(),
            account_ids: vec!["work".into(), "personal".into()],
            mark_ids: vec!["work".into()],
            move_ids: vec!["personal".into()],
            draft_ids: vec!["work".into(), "personal".into()],
            fetch_content: true,
            tasks: TaskAccess::Edit,
        };
        settings.save(&mut store).expect("save");
        assert_eq!(Settings::load(&store), Ok(settings));

        // Settings saved before the rights existed share for reading only,
        // and a right never outlives the sharing of its account.
        store
            .save_ai_access_settings(
                r#"{"enabled":true,"port":50000,"token":"t","accounts":["work"],"mark":["work","home"]}"#,
            )
            .expect("save");
        let loaded = Settings::load(&store).expect("load");
        assert_eq!(loaded.mark_ids, vec!["work".to_owned()]);
        assert!(loaded.move_ids.is_empty() && loaded.draft_ids.is_empty());
        assert!(!loaded.fetch_content);
        assert_eq!(loaded.tasks, TaskAccess::Off);

        store
            .save_ai_access_settings(r#"{"enabled":true,"port":80,"accounts":[1,"work"]}"#)
            .expect("save");
        let loaded = Settings::load(&store).expect("load");
        assert_eq!(loaded.port, super::DEFAULT_PORT);
        assert_eq!(loaded.account_ids, vec!["work".to_owned()]);
        assert!(loaded.token.is_empty());
    }

    #[test]
    fn makes_long_random_tokens() {
        let first = new_token().expect("token");
        let second = new_token().expect("token");
        assert!(first.starts_with("mct_"));
        assert_eq!(first.len(), 4 + 64);
        assert_ne!(first, second);
    }

    #[test]
    fn reads_the_log_newest_first_and_skips_broken_entries() {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        store
            .save_ai_access_log(
                r#"[{"t":1,"n":"list_folders","d":"","c":3,"e":null},{"x":1},{"t":2,"n":"read_message","d":"Rechnung","c":null,"e":"no access"}]"#,
            )
            .expect("log");
        let entries = load_log(&store).expect("log");
        assert_eq!(
            entries,
            vec![
                LogEntry {
                    at_ms: 2,
                    tool: "read_message".into(),
                    detail: "Rechnung".into(),
                    count: None,
                    error: Some("no access".into()),
                },
                LogEntry {
                    at_ms: 1,
                    tool: "list_folders".into(),
                    detail: String::new(),
                    count: Some(3),
                    error: None,
                },
            ]
        );
        store.save_ai_access_log("not json").expect("log");
        assert_eq!(stored_log(&store), Ok(Vec::new()));
    }

    #[test]
    fn serves_requests_over_tcp_until_stopped() {
        use std::{
            io::{Read, Write},
            net::{Ipv4Addr, TcpListener, TcpStream},
        };

        let path = std::env::temp_dir().join(format!(
            "maicenta-ai-access-server-{}.sqlite",
            std::process::id()
        ));
        crate::api::workspace::open_workspace(path.to_string_lossy().into_owned())
            .expect("profile");
        let port = TcpListener::bind((Ipv4Addr::LOCALHOST, 0))
            .and_then(|listener| listener.local_addr())
            .expect("free port")
            .port();
        let settings = Settings {
            enabled: true,
            port,
            token: "mct_tcp".into(),
            account_ids: vec!["personal".into()],
            ..Settings::default()
        };
        super::apply(&path, &settings, 0).expect("start");
        assert!(super::is_running(&path));
        // Applying the same settings again keeps the endpoint as it is.
        super::apply(&path, &settings, 0).expect("unchanged");

        let body =
            r#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_accounts"}}"#;
        let mut stream = TcpStream::connect((Ipv4Addr::LOCALHOST, port)).expect("connect");
        write!(
            stream,
            "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\nAuthorization: Bearer mct_tcp\r\n\
             Content-Type: application/json\r\nContent-Length: {}\r\n\r\n{body}",
            body.len()
        )
        .expect("write");
        let mut response = String::new();
        stream.read_to_string(&mut response).expect("read");
        assert!(response.starts_with("HTTP/1.1 200 OK\r\n"), "{response}");
        assert!(response.contains(r#"\"id\": \"personal\""#), "{response}");

        super::apply(
            &path,
            &Settings {
                enabled: false,
                ..settings
            },
            0,
        )
        .expect("stop");
        assert!(!super::is_running(&path));
        assert!(TcpStream::connect((Ipv4Addr::LOCALHOST, port)).is_err());
        for suffix in ["", "-shm", "-wal"] {
            let _ = std::fs::remove_file(format!("{}{suffix}", path.display()));
        }
    }

    #[test]
    fn shortens_by_characters() {
        assert_eq!(shorten("Grüße", 5), "Grüße");
        assert_eq!(shorten("Grüße aus Köln", 6), "Grüße…");
    }
}
