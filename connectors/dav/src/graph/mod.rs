//! Calendars, contacts, and To Do lists of a Microsoft account through
//! Microsoft Graph.
//!
//! A Microsoft mail account brings these along without a server address:
//! its calendars, contact folders, and To Do lists become collections owned
//! by the mail account. They are reconciled like DAV collections: local
//! deletions are sent, changed records uploaded with `If-Match`, then the
//! server listing is compared by entity tag. The server wins conflicts; the
//! local version is kept as a recovery copy, as for DAV.
//!
//! Known limits of this first version: changed single occurrences of a
//! series show at their original time, and "every second Tuesday" style
//! series are shown monthly but left untouched on the server.

mod client;
mod mapping;

use std::collections::{HashMap, HashSet};

use chrono::{DateTime, Duration, NaiveDate, Utc};
use maicenta_application::{ApplicationError, DavStore, WorkspaceStore, language::localized};
use maicenta_domain::{AccountId, CollectionKind, DavCollection, WorkspaceItemId};
use serde_json::Value;

pub use client::GraphError;
use client::{GRAPH_BASE, GraphClient, path_id};
use mapping::{
    WriteZone, contact_from_graph, event_etag, event_from_graph, event_meta, graph_from_contact,
    graph_from_event, graph_from_task, if_match, task_from_graph,
};

use crate::{
    ical::local_midnight_ms,
    sync::{
        CollectionReport, LocalRecord, SyncReport, collection_id_for, conflict_warnings,
        item_id_for, local_records, now_ms,
    },
};

/// Scope that shows the account granted calendar access; accounts signed in
/// before MAICENTA asked for it have to sign in again.
pub const CALENDAR_SCOPE: &str = "Calendars.ReadWrite";

/// Collection path of the default contact folder, which Graph does not list
/// among the contact folders.
const DEFAULT_CONTACTS: &str = "contacts";
const PAGE_SIZE: usize = 100;
/// Listings stop after this many pages; vanished entries are then not
/// removed locally because the listing may be incomplete.
const MAX_PAGES: usize = 60;
/// Removed occurrences sent per upload of a series.
const MAX_CANCELLED_PER_UPLOAD: usize = 25;

const EVENT_SELECT: &str = "id,subject,body,start,end,isAllDay,location,recurrence,\
isReminderOn,reminderMinutesBeforeStart,type,iCalUId,originalStartTimeZone";
const CONTACT_SELECT: &str = "id,displayName,givenName,surname,companyName,jobTitle,\
emailAddresses,businessPhones,homePhones,mobilePhone,homeAddress,businessAddress,otherAddress,\
birthday,businessHomePage,personalNotes";

/// Errors that stop the synchronization of an account.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum GraphSyncError {
    Graph(GraphError),
    Storage(ApplicationError),
}

impl From<GraphError> for GraphSyncError {
    fn from(error: GraphError) -> Self {
        Self::Graph(error)
    }
}

impl From<ApplicationError> for GraphSyncError {
    fn from(error: ApplicationError) -> Self {
        Self::Storage(error)
    }
}

impl std::fmt::Display for GraphSyncError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Graph(error) => write!(formatter, "{error}"),
            Self::Storage(error) => write!(formatter, "{error}"),
        }
    }
}

impl std::error::Error for GraphSyncError {}

/// Whether a stored scope list includes calendar access.
#[must_use]
pub fn grants_calendar_access(scopes: &str) -> bool {
    scopes
        .split_whitespace()
        .any(|scope| scope.rsplit('/').next() == Some(CALENDAR_SCOPE))
}

struct Found {
    href: String,
    name: String,
    color: Option<String>,
}

fn kind_label(kind: CollectionKind) -> String {
    match kind {
        CollectionKind::Calendar => localized("Kalender", "Calendars"),
        CollectionKind::AddressBook => localized("Kontakte", "Contacts"),
        CollectionKind::TaskList => localized("Aufgaben", "Tasks"),
    }
    .to_owned()
}

/// Every entry of a listing; `complete` is false when it was cut short.
async fn all_pages(client: &GraphClient, first: String) -> Result<(Vec<Value>, bool), GraphError> {
    let mut items = Vec::new();
    let mut next = Some(first);
    for _ in 0..MAX_PAGES {
        let Some(url) = next.take() else {
            return Ok((items, true));
        };
        let page = client.page(&url).await?;
        items.extend(page.items);
        next = page.next;
    }
    Ok((items, next.is_none()))
}

/// CSS color for a Graph calendar color name.
fn calendar_color(value: &Value) -> Option<String> {
    let hex = value
        .get("hexColor")
        .and_then(Value::as_str)
        .filter(|hex| hex.len() == 7 && hex.starts_with('#'));
    if let Some(hex) = hex {
        return Some(hex.to_ascii_uppercase());
    }
    let color = match value.get("color").and_then(Value::as_str)? {
        "lightBlue" => "#A6D1F5",
        "lightGreen" => "#87D28E",
        "lightOrange" => "#FCAB73",
        "lightGray" => "#C0C0C0",
        "lightYellow" => "#F5E76A",
        "lightTeal" => "#6CE0E0",
        "lightPink" => "#F49FC4",
        "lightBrown" => "#D7A97A",
        "lightRed" => "#F1898E",
        _ => return None,
    };
    Some(color.to_owned())
}

async fn discover(client: &GraphClient, kind: CollectionKind) -> Result<Vec<Found>, GraphError> {
    let text = |value: &Value, key: &str| {
        value
            .get(key)
            .and_then(Value::as_str)
            .map(str::trim)
            .filter(|text| !text.is_empty())
            .map(str::to_owned)
    };
    let mut found = Vec::new();
    match kind {
        CollectionKind::Calendar => {
            let (calendars, _) = all_pages(
                client,
                format!(
                    "{GRAPH_BASE}/me/calendars?$select=id,name,hexColor,color&$top={PAGE_SIZE}"
                ),
            )
            .await?;
            for calendar in &calendars {
                if let Some(href) = text(calendar, "id") {
                    found.push(Found {
                        href,
                        name: text(calendar, "name").unwrap_or_else(|| kind_label(kind)),
                        color: calendar_color(calendar),
                    });
                }
            }
        }
        CollectionKind::AddressBook => {
            found.push(Found {
                href: DEFAULT_CONTACTS.into(),
                name: kind_label(kind),
                color: None,
            });
            let (folders, _) = all_pages(
                client,
                format!("{GRAPH_BASE}/me/contactFolders?$select=id,displayName&$top={PAGE_SIZE}"),
            )
            .await?;
            for folder in &folders {
                if let Some(href) = text(folder, "id") {
                    found.push(Found {
                        href,
                        name: text(folder, "displayName").unwrap_or_else(|| kind_label(kind)),
                        color: None,
                    });
                }
            }
        }
        CollectionKind::TaskList => {
            let (lists, _) = all_pages(
                client,
                format!("{GRAPH_BASE}/me/todo/lists?$top={PAGE_SIZE}"),
            )
            .await?;
            for list in &lists {
                if let Some(href) = text(list, "id") {
                    found.push(Found {
                        href,
                        name: text(list, "displayName").unwrap_or_else(|| kind_label(kind)),
                        color: None,
                    });
                }
            }
        }
    }
    Ok(found)
}

/// Records the collections of one kind: new ones are added switched on,
/// known ones keep their settings, vanished ones are removed with their
/// records. Kinds whose discovery failed are left alone.
fn reconcile<S: DavStore>(
    store: &mut S,
    account_id: &AccountId,
    kind: CollectionKind,
    found: &[Found],
) -> Result<(), ApplicationError> {
    let known: Vec<DavCollection> = store
        .list_dav_collections()?
        .into_iter()
        .filter(|collection| &collection.account_id == account_id && collection.kind == kind)
        .collect();
    for (position, entry) in found.iter().enumerate() {
        let existing = known
            .iter()
            .find(|collection| collection.href == entry.href);
        store.save_dav_collection(&DavCollection {
            id: existing.map_or_else(
                || collection_id_for(account_id, &entry.href),
                |collection| collection.id.clone(),
            ),
            account_id: account_id.clone(),
            kind,
            href: entry.href.clone(),
            display_name: entry.name.clone(),
            color: entry
                .color
                .clone()
                .or_else(|| existing.and_then(|collection| collection.color.clone())),
            ctag: existing.and_then(|collection| collection.ctag.clone()),
            enabled: existing.is_none_or(|collection| collection.enabled),
            position: u32::try_from(position).unwrap_or(u32::MAX),
        })?;
    }
    for stale in known
        .iter()
        .filter(|collection| !found.iter().any(|entry| entry.href == collection.href))
    {
        store.delete_dav_collection(&stale.id)?;
    }
    Ok(())
}

/// Synchronizes the calendars, contacts, and To Do lists of one Microsoft
/// account with the profile.
///
/// # Errors
///
/// Returns [`GraphError::Unauthorized`] when the access token is rejected,
/// so the caller can fetch a fresh one and try again, and a storage error
/// when the profile cannot be read or written. Other problems become
/// warnings.
pub async fn synchronize_account<S: WorkspaceStore + DavStore>(
    store: &mut S,
    account_id: &AccountId,
    access_token: &str,
) -> Result<SyncReport, GraphSyncError> {
    let client = GraphClient::new(access_token)?;
    let local_zone = WriteZone::local();
    let mut report = SyncReport::default();
    let mut reachable = Vec::new();
    for kind in [
        CollectionKind::Calendar,
        CollectionKind::AddressBook,
        CollectionKind::TaskList,
    ] {
        match discover(&client, kind).await {
            Ok(found) => {
                reconcile(store, account_id, kind, &found)?;
                reachable.push(kind);
            }
            Err(error @ GraphError::Unauthorized(_)) => return Err(error.into()),
            Err(error) => report
                .warnings
                .push(format!("{}: {error}", kind_label(kind))),
        }
    }
    let collections: Vec<DavCollection> = store
        .list_dav_collections()?
        .into_iter()
        .filter(|collection| {
            &collection.account_id == account_id
                && collection.enabled
                && reachable.contains(&collection.kind)
        })
        .collect();
    for collection in &collections {
        match synchronize_collection(store, &client, collection, local_zone).await {
            Ok((collection_report, warnings)) => {
                report.collections.push(collection_report);
                report.warnings.extend(warnings);
            }
            Err(GraphSyncError::Graph(error @ GraphError::Unauthorized(_))) => {
                return Err(error.into());
            }
            Err(error) => report
                .warnings
                .push(format!("{}: {error}", collection.display_name)),
        }
    }
    store.discard_redundant_dav_conflicts()?;
    report
        .warnings
        .extend(conflict_warnings(store, Some(account_id))?);
    Ok(report)
}

fn item_url(collection: &DavCollection, href: &str) -> Result<String, GraphError> {
    let id = path_id(href)?;
    Ok(match collection.kind {
        CollectionKind::Calendar => format!("{GRAPH_BASE}/me/events/{id}"),
        CollectionKind::AddressBook => format!("{GRAPH_BASE}/me/contacts/{id}"),
        CollectionKind::TaskList => format!(
            "{GRAPH_BASE}/me/todo/lists/{}/tasks/{id}",
            path_id(&collection.href)?
        ),
    })
}

fn items_url(collection: &DavCollection) -> Result<String, GraphError> {
    Ok(match collection.kind {
        CollectionKind::Calendar => format!(
            "{GRAPH_BASE}/me/calendars/{}/events",
            path_id(&collection.href)?
        ),
        CollectionKind::AddressBook if collection.href == DEFAULT_CONTACTS => {
            format!("{GRAPH_BASE}/me/contacts")
        }
        CollectionKind::AddressBook => format!(
            "{GRAPH_BASE}/me/contactFolders/{}/contacts",
            path_id(&collection.href)?
        ),
        CollectionKind::TaskList => format!(
            "{GRAPH_BASE}/me/todo/lists/{}/tasks",
            path_id(&collection.href)?
        ),
    })
}

/// The entity tag stored for a Graph entry of a collection.
fn stored_etag(collection: &DavCollection, value: &Value) -> Option<String> {
    match collection.kind {
        CollectionKind::Calendar => event_etag(value),
        CollectionKind::AddressBook | CollectionKind::TaskList => value
            .get("@odata.etag")
            .and_then(Value::as_str)
            .map(str::to_owned),
    }
}

/// Whether a record belongs in a collection of this kind on Graph.
fn fits(collection: &DavCollection, record: &LocalRecord) -> bool {
    matches!(
        (collection.kind, record),
        (CollectionKind::Calendar, LocalRecord::Event(_))
            | (CollectionKind::AddressBook, LocalRecord::Contact(_))
            | (CollectionKind::TaskList, LocalRecord::Task(_))
    )
}

async fn list_entries(
    client: &GraphClient,
    collection: &DavCollection,
) -> Result<(Vec<Value>, bool), GraphError> {
    let base = items_url(collection)?;
    match collection.kind {
        CollectionKind::Calendar => {
            let with_cancelled =
                format!("{base}?$select={EVENT_SELECT},cancelledOccurrences&$top={PAGE_SIZE}");
            match all_pages(client, with_cancelled).await {
                // Older tenants may not know the cancelled occurrences yet.
                Err(GraphError::Rejected(_)) => {
                    all_pages(
                        client,
                        format!("{base}?$select={EVENT_SELECT}&$top={PAGE_SIZE}"),
                    )
                    .await
                }
                result => result,
            }
        }
        CollectionKind::AddressBook => {
            all_pages(
                client,
                format!("{base}?$select={CONTACT_SELECT}&$top={PAGE_SIZE}"),
            )
            .await
        }
        CollectionKind::TaskList => all_pages(client, format!("{base}?$top={PAGE_SIZE}")).await,
    }
}

#[allow(clippy::too_many_lines)]
async fn synchronize_collection<S: WorkspaceStore + DavStore>(
    store: &mut S,
    client: &GraphClient,
    collection: &DavCollection,
    local_zone: Option<WriteZone>,
) -> Result<(CollectionReport, Vec<String>), GraphSyncError> {
    let mut report = CollectionReport {
        collection_id: collection.id.to_string(),
        display_name: collection.display_name.clone(),
        ..CollectionReport::default()
    };
    let mut warnings = Vec::new();

    // 1. Deletions the user made locally.
    for deletion in store.list_remote_deletions(&collection.id)? {
        let url = item_url(collection, &deletion.href)?;
        match client
            .delete(&url, if_match(deletion.etag.as_deref()))
            .await
        {
            Ok(()) => {
                report.removed_remotely += 1;
                store.clear_remote_deletion(&collection.id, &deletion.href)?;
            }
            Err(GraphError::PreconditionFailed) => {
                warnings.push(localized(
                    format!(
                        "{}: ein auf dem Server geänderter Eintrag wurde nicht gelöscht und kommt zurück.",
                        collection.display_name
                    ),
                    format!(
                        "{}: an entry changed on the server was not deleted and comes back.",
                        collection.display_name
                    ),
                ));
                store.clear_remote_deletion(&collection.id, &deletion.href)?;
            }
            Err(GraphError::Forbidden(detail)) => {
                warnings.push(format!("{}: {detail}", collection.display_name));
                store.clear_remote_deletion(&collection.id, &deletion.href)?;
            }
            Err(error) => return Err(error.into()),
        }
    }

    // 2. Local changes.
    let mut records: Vec<LocalRecord> = local_records(store, collection)?
        .into_iter()
        .filter(|record| fits(collection, record))
        .collect();
    let mut local_etags = HashMap::new();
    for record in &mut records {
        if record.sync().dirty {
            match upload(client, collection, record, local_zone).await {
                Ok(()) => {
                    report.uploaded += 1;
                    record.save(store)?;
                }
                Err(GraphError::PreconditionFailed) => {
                    let href = record.sync().remote_href.clone().unwrap_or_default();
                    let uid = record.sync().uid.clone().unwrap_or_else(|| href.clone());
                    store.preserve_dav_conflict(
                        collection,
                        record.id(),
                        record.kind(),
                        &href,
                        &uid,
                    )?;
                    record.sync_mut().dirty = false;
                    record.sync_mut().etag = None;
                }
                Err(GraphError::Forbidden(detail) | GraphError::Rejected(detail)) => {
                    // A read-only calendar or content Graph refuses: the
                    // server version comes back below.
                    warnings.push(format!("{}: {detail}", collection.display_name));
                    record.sync_mut().etag = None;
                }
                Err(error) => return Err(error.into()),
            }
        }
        if let Some(href) = &record.sync().remote_href {
            local_etags.insert(href.clone(), record.sync().etag.clone());
        }
    }

    // 3. Server changes.
    let (entries, complete) = list_entries(client, collection).await?;
    let mut remote = HashSet::new();
    for entry in &entries {
        let Some(href) = entry.get("id").and_then(Value::as_str) else {
            continue;
        };
        if entry
            .get("type")
            .and_then(Value::as_str)
            .is_some_and(|kind| matches!(kind, "occurrence" | "exception"))
        {
            continue;
        }
        remote.insert(href.to_owned());
        let etag = stored_etag(collection, entry);
        if etag.is_some() && local_etags.get(href) == Some(&etag) {
            continue;
        }
        let existing = records
            .iter()
            .find(|record| record.sync().remote_href.as_deref() == Some(href));
        match record_from_entry(collection, href, entry, existing) {
            Ok(mut record) => {
                if existing.is_none() {
                    record.close_past_reminders(now_ms());
                }
                record.save(store)?;
                report.downloaded += 1;
            }
            Err(detail) => warnings.push(localized(
                format!(
                    "{}: ein Eintrag wurde übersprungen ({detail}).",
                    collection.display_name
                ),
                format!(
                    "{}: an entry was skipped ({detail}).",
                    collection.display_name
                ),
            )),
        }
    }
    if complete {
        for record in &records {
            if let Some(href) = &record.sync().remote_href {
                if !remote.contains(href) {
                    record.delete(store)?;
                    // The deletion came from the server; nothing to send back.
                    store.clear_remote_deletion(&collection.id, href)?;
                    report.removed_locally += 1;
                }
            }
        }
    }
    Ok((report, warnings))
}

fn record_from_entry(
    collection: &DavCollection,
    href: &str,
    entry: &Value,
    existing: Option<&LocalRecord>,
) -> Result<LocalRecord, String> {
    let id: WorkspaceItemId = existing.map_or_else(
        || item_id_for(&collection.id, href),
        |record| record.id().clone(),
    );
    match collection.kind {
        CollectionKind::Calendar => {
            let mut event = event_from_graph(entry, id, &collection.id)?;
            // Closing a reminder is local state Graph does not keep.
            if let Some(LocalRecord::Event(previous)) = existing {
                event.reminder_dismissed_through_ms = previous.reminder_dismissed_through_ms;
            }
            Ok(LocalRecord::Event(event))
        }
        CollectionKind::TaskList => {
            let mut task = task_from_graph(entry, id, &collection.id)?;
            if let Some(LocalRecord::Task(previous)) = existing {
                task.reminder_dismissed =
                    previous.reminder_dismissed && previous.reminder_at_ms == task.reminder_at_ms;
            }
            Ok(LocalRecord::Task(task))
        }
        CollectionKind::AddressBook => {
            contact_from_graph(entry, id, &collection.id).map(LocalRecord::Contact)
        }
    }
}

fn text(value: &Value, key: &str) -> Option<String> {
    value
        .get(key)
        .and_then(Value::as_str)
        .filter(|text| !text.is_empty())
        .map(str::to_owned)
}

/// Creates or updates one record on Graph and stores the new identity and
/// entity tag in it.
async fn upload(
    client: &GraphClient,
    collection: &DavCollection,
    record: &mut LocalRecord,
    local_zone: Option<WriteZone>,
) -> Result<(), GraphError> {
    let remote = record.sync().remote_href.clone();
    let stored = record.sync().etag.clone();
    let body = match &*record {
        LocalRecord::Event(event) => {
            graph_from_event(event, &event_meta(stored.as_deref()), local_zone)
        }
        LocalRecord::Task(task) => graph_from_task(task, local_zone),
        LocalRecord::Contact(contact) => graph_from_contact(contact),
    };
    let response = match &remote {
        Some(href) => {
            client
                .update(
                    &item_url(collection, href)?,
                    &body,
                    if_match(stored.as_deref()),
                )
                .await?
        }
        None => client.create(&items_url(collection)?, &body).await?,
    };
    let href = text(&response, "id")
        .or(remote)
        .ok_or_else(|| GraphError::Protocol("Graph returned an entry without an id".into()))?;
    let sync = record.sync_mut();
    sync.remote_href = Some(href.clone());
    sync.etag = stored_etag(collection, &response);
    if let Some(uid) = text(&response, "iCalUId") {
        sync.uid = Some(uid);
    }
    sync.dirty = false;
    if let LocalRecord::Event(event) = &*record {
        if event.recurrence.is_some() && !event.exception_dates.is_empty() {
            cancel_occurrences(client, &href, &event.exception_dates).await?;
            // The series changed again; the next listing brings its new tag.
            record.sync_mut().etag = None;
        }
    }
    Ok(())
}

/// Deletes the occurrences of a series on the given local dates. Dates that
/// are already cancelled on the server have no occurrence left to find.
async fn cancel_occurrences(
    client: &GraphClient,
    series_href: &str,
    dates: &[String],
) -> Result<(), GraphError> {
    let series = path_id(series_href)?;
    for date in dates.iter().rev().take(MAX_CANCELLED_PER_UPLOAD) {
        let Ok(day) = NaiveDate::parse_from_str(date, "%Y-%m-%d") else {
            continue;
        };
        let stamp = |day: NaiveDate| {
            DateTime::<Utc>::from_timestamp_millis(local_midnight_ms(day))
                .unwrap_or_default()
                .format("%Y-%m-%dT%H:%M:%SZ")
                .to_string()
        };
        let url = format!(
            "{GRAPH_BASE}/me/events/{series}/instances?startDateTime={}&endDateTime={}&$select=id",
            stamp(day),
            stamp(day + Duration::days(1)),
        );
        let page = client.page(&url).await?;
        for occurrence in page.items {
            if let Some(id) = occurrence.get("id").and_then(Value::as_str) {
                client
                    .delete(&format!("{GRAPH_BASE}/me/events/{}", path_id(id)?), None)
                    .await?;
            }
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    use super::{calendar_color, grants_calendar_access};

    #[test]
    fn recognizes_calendar_access_in_stored_scopes() {
        assert!(grants_calendar_access(
            "openid offline_access https://graph.microsoft.com/Mail.ReadWrite https://graph.microsoft.com/Calendars.ReadWrite"
        ));
        assert!(!grants_calendar_access(
            "openid offline_access https://graph.microsoft.com/Mail.ReadWrite"
        ));
        assert!(!grants_calendar_access("Calendars.Read"));
    }

    #[test]
    fn picks_a_color_for_each_calendar() {
        assert_eq!(
            calendar_color(&json!({ "hexColor": "#e74856", "color": "lightRed" })).as_deref(),
            Some("#E74856")
        );
        assert_eq!(
            calendar_color(&json!({ "hexColor": "", "color": "lightGreen" })).as_deref(),
            Some("#87D28E")
        );
        assert_eq!(calendar_color(&json!({ "color": "auto" })), None);
    }
}
