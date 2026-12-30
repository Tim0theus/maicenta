//! Conversion between Microsoft Graph JSON and MAICENTA's calendar events,
//! tasks, and contacts.
//!
//! Graph is asked to report every time in UTC (`Prefer: outlook.timezone`).
//! Whole days are the exception: Graph keeps them as midnight in the zone
//! they were created in, so a UTC report of a Berlin all-day event starts at
//! 23:00 the evening before. Adding twelve hours before taking the date
//! recovers the intended day for every zone within ±12 hours of UTC.
//!
//! Writes use UTC for single appointments, which is exact. Recurring and
//! all-day appointments need a named zone so the series follows daylight
//! saving time and days stay days; Graph expects Windows zone names there.

use chrono::{DateTime, Datelike, Duration, NaiveDate, NaiveDateTime, TimeZone, Utc};
use chrono_tz::Tz;
use maicenta_domain::{
    CalendarEvent, CollectionId, Contact, ContactEmail, ContactLabel, ContactPhone, MailAddress,
    PostalAddress, Recurrence, RecurrenceFrequency, SyncMetadata, TaskItem, TaskPriority,
    TaskStatus, WorkspaceItemId, normalized_categories,
};
use serde_json::{Map, Value, json};

use crate::ical::{local_date, local_midnight_ms};

/// Separates the parts of a stored event entity tag; see [`event_etag`].
const ETAG_SEPARATOR: char = '\u{1f}';
const KEEP_RECURRENCE: &str = "keep-recurrence";
const DAY_MS: i64 = 86_400_000;

/// Graph accepts at most three email addresses per contact.
const MAX_CONTACT_EMAILS: usize = 3;
const MAX_PHONES_PER_KIND: usize = 2;

/// Windows zone names with the IANA zone that has the same rules. Graph
/// reports and expects the Windows names.
const WINDOWS_ZONES: &[(&str, &str)] = &[
    ("UTC", "Etc/UTC"),
    ("W. Europe Standard Time", "Europe/Berlin"),
    ("Romance Standard Time", "Europe/Paris"),
    ("Central Europe Standard Time", "Europe/Budapest"),
    ("Central European Standard Time", "Europe/Warsaw"),
    ("GMT Standard Time", "Europe/London"),
    ("Greenwich Standard Time", "Atlantic/Reykjavik"),
    ("FLE Standard Time", "Europe/Kiev"),
    ("GTB Standard Time", "Europe/Bucharest"),
    ("E. Europe Standard Time", "Europe/Chisinau"),
    ("Russian Standard Time", "Europe/Moscow"),
    ("Turkey Standard Time", "Europe/Istanbul"),
    ("Eastern Standard Time", "America/New_York"),
    ("Central Standard Time", "America/Chicago"),
    ("Mountain Standard Time", "America/Denver"),
    ("US Mountain Standard Time", "America/Phoenix"),
    ("Pacific Standard Time", "America/Los_Angeles"),
    ("Alaskan Standard Time", "America/Anchorage"),
    ("Hawaiian Standard Time", "Pacific/Honolulu"),
    ("Atlantic Standard Time", "America/Halifax"),
    ("Canada Central Standard Time", "America/Regina"),
    ("Central Standard Time (Mexico)", "America/Mexico_City"),
    ("SA Pacific Standard Time", "America/Bogota"),
    ("E. South America Standard Time", "America/Sao_Paulo"),
    ("Argentina Standard Time", "America/Argentina/Buenos_Aires"),
    ("India Standard Time", "Asia/Kolkata"),
    ("China Standard Time", "Asia/Shanghai"),
    ("Tokyo Standard Time", "Asia/Tokyo"),
    ("Korea Standard Time", "Asia/Seoul"),
    ("Singapore Standard Time", "Asia/Singapore"),
    ("Arabian Standard Time", "Asia/Dubai"),
    ("Israel Standard Time", "Asia/Jerusalem"),
    ("South Africa Standard Time", "Africa/Johannesburg"),
    ("Egypt Standard Time", "Africa/Cairo"),
    ("AUS Eastern Standard Time", "Australia/Sydney"),
    ("E. Australia Standard Time", "Australia/Brisbane"),
    ("Cen. Australia Standard Time", "Australia/Adelaide"),
    ("W. Australia Standard Time", "Australia/Perth"),
    ("New Zealand Standard Time", "Pacific/Auckland"),
];

/// Further IANA zones that share the rules of a Windows zone above.
const IANA_ALIASES: &[(&str, &str)] = &[
    ("Etc/GMT", "UTC"),
    ("UTC", "UTC"),
    ("Europe/Amsterdam", "W. Europe Standard Time"),
    ("Europe/Andorra", "W. Europe Standard Time"),
    ("Europe/Luxembourg", "W. Europe Standard Time"),
    ("Europe/Monaco", "W. Europe Standard Time"),
    ("Europe/Oslo", "W. Europe Standard Time"),
    ("Europe/Rome", "W. Europe Standard Time"),
    ("Europe/Stockholm", "W. Europe Standard Time"),
    ("Europe/Vienna", "W. Europe Standard Time"),
    ("Europe/Zurich", "W. Europe Standard Time"),
    ("Europe/Brussels", "Romance Standard Time"),
    ("Europe/Copenhagen", "Romance Standard Time"),
    ("Europe/Madrid", "Romance Standard Time"),
    ("Europe/Belgrade", "Central Europe Standard Time"),
    ("Europe/Bratislava", "Central Europe Standard Time"),
    ("Europe/Ljubljana", "Central Europe Standard Time"),
    ("Europe/Prague", "Central Europe Standard Time"),
    ("Europe/Sarajevo", "Central European Standard Time"),
    ("Europe/Skopje", "Central European Standard Time"),
    ("Europe/Zagreb", "Central European Standard Time"),
    ("Europe/Dublin", "GMT Standard Time"),
    ("Europe/Lisbon", "GMT Standard Time"),
    ("Europe/Helsinki", "FLE Standard Time"),
    ("Europe/Kyiv", "FLE Standard Time"),
    ("Europe/Riga", "FLE Standard Time"),
    ("Europe/Sofia", "FLE Standard Time"),
    ("Europe/Tallinn", "FLE Standard Time"),
    ("Europe/Vilnius", "FLE Standard Time"),
    ("Europe/Athens", "GTB Standard Time"),
    ("Asia/Calcutta", "India Standard Time"),
    ("America/Buenos_Aires", "Argentina Standard Time"),
    ("America/Toronto", "Eastern Standard Time"),
    ("America/Detroit", "Eastern Standard Time"),
    ("America/Vancouver", "Pacific Standard Time"),
    ("Australia/Melbourne", "AUS Eastern Standard Time"),
];

/// IANA zone for a Windows or IANA zone name Graph reported.
pub(crate) fn zone_for_name(name: &str) -> Option<Tz> {
    if let Ok(zone) = name.parse::<Tz>() {
        return Some(zone);
    }
    WINDOWS_ZONES
        .iter()
        .find(|(windows, _)| windows.eq_ignore_ascii_case(name))
        .and_then(|(_, iana)| iana.parse().ok())
}

/// Windows zone name Graph accepts for an IANA zone.
pub(crate) fn windows_name_for(iana: &str) -> Option<&'static str> {
    WINDOWS_ZONES
        .iter()
        .find(|(_, zone)| *zone == iana)
        .map(|(windows, _)| *windows)
        .or_else(|| {
            IANA_ALIASES
                .iter()
                .find(|(zone, _)| *zone == iana)
                .map(|(_, windows)| *windows)
        })
}

/// A zone to write named times in: its Windows name and its rules.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct WriteZone {
    pub name: &'static str,
    pub zone: Tz,
}

impl WriteZone {
    pub(crate) const UTC: Self = Self {
        name: "UTC",
        zone: Tz::UTC,
    };

    /// The zone of this computer, when Graph knows a name for it.
    pub(crate) fn local() -> Option<Self> {
        let iana = iana_time_zone::get_timezone().ok()?;
        Self::for_iana(&iana)
    }

    pub(crate) fn for_iana(iana: &str) -> Option<Self> {
        let name = windows_name_for(iana)?;
        Some(Self {
            name,
            zone: zone_for_name(name)?,
        })
    }

    fn for_windows(name: &str) -> Option<Self> {
        let (windows, iana) = WINDOWS_ZONES
            .iter()
            .find(|(windows, _)| windows.eq_ignore_ascii_case(name))?;
        Some(Self {
            name: windows,
            zone: iana.parse().ok()?,
        })
    }
}

fn parse_naive(value: &str) -> Option<NaiveDateTime> {
    let value = value.trim();
    NaiveDateTime::parse_from_str(value, "%Y-%m-%dT%H:%M:%S%.f")
        .ok()
        .or_else(|| {
            DateTime::parse_from_rfc3339(value)
                .ok()
                .map(|moment| moment.naive_utc())
        })
}

/// Unix timestamp of a Graph `dateTimeTimeZone` value.
pub(crate) fn instant_ms(value: &Value) -> Option<i64> {
    let naive = parse_naive(value.get("dateTime")?.as_str()?)?;
    let zone = value
        .get("timeZone")
        .and_then(Value::as_str)
        .unwrap_or("UTC");
    if zone.is_empty() || zone.eq_ignore_ascii_case("UTC") {
        return Some(Utc.from_utc_datetime(&naive).timestamp_millis());
    }
    match zone_for_name(zone) {
        Some(zone) => zone
            .from_local_datetime(&naive)
            .earliest()
            .map(|moment| moment.timestamp_millis()),
        // An unknown zone is read as UTC rather than dropping the value.
        None => Some(Utc.from_utc_datetime(&naive).timestamp_millis()),
    }
}

/// Calendar day of a value Graph keeps as midnight in some zone.
pub(crate) fn day_of(value: &Value) -> Option<NaiveDate> {
    let naive = parse_naive(value.get("dateTime")?.as_str()?)?;
    let zone = value
        .get("timeZone")
        .and_then(Value::as_str)
        .unwrap_or("UTC");
    if zone.is_empty() || zone.eq_ignore_ascii_case("UTC") {
        Some((naive + Duration::hours(12)).date())
    } else {
        Some(naive.date())
    }
}

fn text(value: &Value, key: &str) -> Option<String> {
    value
        .get(key)
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|text| !text.is_empty())
        .map(str::to_owned)
}

/// Plain text of a Graph `itemBody`. HTML bodies lose their markup.
fn body_text(value: &Value) -> Option<String> {
    let body = value.get("body")?;
    let content = body.get("content").and_then(Value::as_str)?;
    let html = body
        .get("contentType")
        .and_then(Value::as_str)
        .is_some_and(|kind| kind.eq_ignore_ascii_case("html"));
    let content = if html {
        strip_html(content)
    } else {
        content.replace("\r\n", "\n")
    };
    let content = content.trim();
    (!content.is_empty()).then(|| content.to_owned())
}

fn strip_html(html: &str) -> String {
    let mut out = String::with_capacity(html.len());
    let mut in_tag = false;
    let mut tag = String::new();
    for character in html.chars() {
        match character {
            '<' => {
                in_tag = true;
                tag.clear();
            }
            '>' if in_tag => {
                in_tag = false;
                let name = tag
                    .trim_start_matches('/')
                    .split(|c: char| c.is_whitespace() || c == '/')
                    .next()
                    .unwrap_or_default()
                    .to_ascii_lowercase();
                // Block ends and line breaks end a line.
                let closing = tag.starts_with('/');
                if name == "br" || (closing && matches!(name.as_str(), "p" | "div" | "li" | "tr")) {
                    out.push('\n');
                }
            }
            _ if in_tag => tag.push(character),
            _ => out.push(character),
        }
    }
    let decoded = out
        .replace("&nbsp;", " ")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&amp;", "&");
    let mut lines: Vec<&str> = decoded.lines().map(str::trim_end).collect();
    lines.dedup_by(|a, b| a.is_empty() && b.is_empty());
    lines.join("\n")
}

/// What the stored entity tag of an event remembers besides Graph's tag.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub(crate) struct EventMeta {
    /// The tag to send as `If-Match`.
    pub etag: Option<String>,
    /// Graph's repetition cannot be expressed locally (for example "every
    /// second Tuesday"); uploads leave it untouched.
    pub keep_recurrence: bool,
    /// Windows name of the zone the event was created in.
    pub zone: Option<String>,
}

/// Entity tag stored for an event: Graph's tag, followed by what an upload
/// needs to know about the server copy. The same JSON always gives the same
/// value, so comparing it detects changes.
pub(crate) fn event_etag(value: &Value) -> Option<String> {
    let etag = value.get("@odata.etag").and_then(Value::as_str)?;
    let keep = recurrence_is_inexact(value);
    let zone = text(value, "originalStartTimeZone");
    if !keep && zone.is_none() {
        return Some(etag.to_owned());
    }
    Some(format!(
        "{etag}{ETAG_SEPARATOR}{}{ETAG_SEPARATOR}{}",
        if keep { KEEP_RECURRENCE } else { "" },
        zone.unwrap_or_default()
    ))
}

pub(crate) fn event_meta(stored: Option<&str>) -> EventMeta {
    let Some(stored) = stored else {
        return EventMeta::default();
    };
    let mut parts = stored.split(ETAG_SEPARATOR);
    let etag = parts
        .next()
        .filter(|tag| !tag.is_empty())
        .map(str::to_owned);
    let keep_recurrence = parts.next() == Some(KEEP_RECURRENCE);
    let zone = parts
        .next()
        .filter(|zone| !zone.is_empty())
        .map(str::to_owned);
    EventMeta {
        etag,
        keep_recurrence,
        zone,
    }
}

/// The `If-Match` part of any stored entity tag.
pub(crate) fn if_match(stored: Option<&str>) -> Option<&str> {
    stored
        .and_then(|stored| stored.split(ETAG_SEPARATOR).next())
        .filter(|tag| !tag.is_empty())
}

fn recurrence_is_inexact(value: &Value) -> bool {
    value
        .get("recurrence")
        .and_then(|recurrence| recurrence.get("pattern"))
        .and_then(|pattern| pattern.get("type"))
        .and_then(Value::as_str)
        .is_some_and(|kind| matches!(kind, "relativeMonthly" | "relativeYearly"))
}

fn weekday_number(name: &str) -> Option<u8> {
    Some(match name.to_ascii_lowercase().as_str() {
        "monday" => 1,
        "tuesday" => 2,
        "wednesday" => 3,
        "thursday" => 4,
        "friday" => 5,
        "saturday" => 6,
        "sunday" => 7,
        _ => return None,
    })
}

fn weekday_name(number: u8) -> &'static str {
    match number {
        1 => "monday",
        2 => "tuesday",
        3 => "wednesday",
        4 => "thursday",
        5 => "friday",
        6 => "saturday",
        _ => "sunday",
    }
}

fn recurrence_from_graph(value: &Value) -> Option<Recurrence> {
    let recurrence = value.get("recurrence").filter(|value| !value.is_null())?;
    let pattern = recurrence.get("pattern")?;
    let frequency = match pattern.get("type").and_then(Value::as_str)? {
        "daily" => RecurrenceFrequency::Daily,
        "weekly" => RecurrenceFrequency::Weekly,
        "absoluteMonthly" | "relativeMonthly" => RecurrenceFrequency::Monthly,
        "absoluteYearly" | "relativeYearly" => RecurrenceFrequency::Yearly,
        _ => return None,
    };
    let interval = pattern
        .get("interval")
        .and_then(Value::as_u64)
        .and_then(|interval| u32::try_from(interval).ok())
        .unwrap_or(1)
        .max(1);
    let mut weekdays: Vec<u8> = if frequency == RecurrenceFrequency::Weekly {
        pattern
            .get("daysOfWeek")
            .and_then(Value::as_array)
            .map(|days| {
                days.iter()
                    .filter_map(Value::as_str)
                    .filter_map(weekday_number)
                    .collect()
            })
            .unwrap_or_default()
    } else {
        Vec::new()
    };
    weekdays.sort_unstable();
    weekdays.dedup();
    let range = recurrence.get("range");
    let (until_ms, count) = match range.and_then(|range| range.get("type")?.as_str()) {
        Some("endDate") => {
            let end = range
                .and_then(|range| range.get("endDate")?.as_str())
                .and_then(|date| NaiveDate::parse_from_str(date, "%Y-%m-%d").ok());
            // The end date includes its whole day.
            (end.map(|date| local_midnight_ms(date) + DAY_MS - 1), None)
        }
        Some("numbered") => (
            None,
            range
                .and_then(|range| range.get("numberOfOccurrences")?.as_u64())
                .and_then(|count| u32::try_from(count).ok())
                .filter(|count| *count > 0),
        ),
        _ => (None, None),
    };
    Some(Recurrence {
        frequency,
        interval,
        weekdays,
        until_ms,
        count,
    })
}

/// Dates of the cancelled occurrences of a series. Graph names an
/// occurrence `OID.<series id>.<YYYY-MM-DD>`.
fn cancelled_dates(value: &Value) -> Vec<String> {
    let mut dates: Vec<String> = value
        .get("cancelledOccurrences")
        .and_then(Value::as_array)
        .map(|occurrences| {
            occurrences
                .iter()
                .filter_map(Value::as_str)
                .filter_map(|occurrence| occurrence.rsplit('.').next())
                .filter(|date| NaiveDate::parse_from_str(date, "%Y-%m-%d").is_ok())
                .map(str::to_owned)
                .collect()
        })
        .unwrap_or_default();
    dates.sort();
    dates.dedup();
    dates
}

fn sync_metadata(
    value: &Value,
    collection_id: &CollectionId,
    etag: Option<String>,
) -> SyncMetadata {
    SyncMetadata {
        collection_id: Some(collection_id.clone()),
        uid: text(value, "iCalUId"),
        remote_href: text(value, "id"),
        etag,
        dirty: false,
    }
}

/// Builds the local event for a Graph event.
///
/// # Errors
///
/// Returns a description when the event lacks an identity or a usable time.
pub(crate) fn event_from_graph(
    value: &Value,
    id: WorkspaceItemId,
    collection_id: &CollectionId,
) -> Result<CalendarEvent, String> {
    if text(value, "id").is_none() {
        return Err("event without an identifier".into());
    }
    let all_day = value
        .get("isAllDay")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let start = value.get("start").ok_or("event without a start")?;
    let end = value.get("end").ok_or("event without an end")?;
    let (starts_at_ms, mut ends_at_ms) = if all_day {
        let first = day_of(start).ok_or("unreadable start day")?;
        let after_last = day_of(end).ok_or("unreadable end day")?;
        let after_last = if after_last > first {
            after_last
        } else {
            first + Duration::days(1)
        };
        (local_midnight_ms(first), local_midnight_ms(after_last))
    } else {
        (
            instant_ms(start).ok_or("unreadable start time")?,
            instant_ms(end).ok_or("unreadable end time")?,
        )
    };
    if ends_at_ms <= starts_at_ms {
        // Graph allows appointments without duration; MAICENTA does not.
        ends_at_ms = starts_at_ms + 60_000;
    }
    let reminder_on = value
        .get("isReminderOn")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let reminder_minutes_before = reminder_on
        .then(|| {
            value
                .get("reminderMinutesBeforeStart")
                .and_then(Value::as_u64)
                .and_then(|minutes| u32::try_from(minutes).ok())
        })
        .flatten();
    let recurrence = recurrence_from_graph(value);
    Ok(CalendarEvent {
        id,
        title: text(value, "subject").unwrap_or_else(|| "(Ohne Titel)".into()),
        starts_at_ms,
        ends_at_ms,
        all_day,
        location: value
            .get("location")
            .and_then(|location| text(location, "displayName")),
        description: body_text(value),
        reminder_minutes_before,
        reminder_dismissed_through_ms: None,
        exception_dates: if recurrence.is_some() {
            cancelled_dates(value)
        } else {
            Vec::new()
        },
        recurrence,
        sync: sync_metadata(value, collection_id, event_etag(value)),
    })
}

fn named_time(at_ms: i64, zone: WriteZone) -> Value {
    let local = DateTime::<Utc>::from_timestamp_millis(at_ms)
        .unwrap_or_default()
        .with_timezone(&zone.zone);
    json!({
        "dateTime": local.format("%Y-%m-%dT%H:%M:%S").to_string(),
        "timeZone": zone.name,
    })
}

fn day_time(day: NaiveDate, zone: WriteZone) -> Value {
    json!({
        "dateTime": format!("{}T00:00:00", day.format("%Y-%m-%d")),
        "timeZone": zone.name,
    })
}

/// Graph JSON for a local event. `meta` describes the server copy the event
/// was last reconciled with; `local_zone` is the zone of this computer.
pub(crate) fn graph_from_event(
    event: &CalendarEvent,
    meta: &EventMeta,
    local_zone: Option<WriteZone>,
) -> Value {
    let named_zone = meta
        .zone
        .as_deref()
        .and_then(WriteZone::for_windows)
        .or(local_zone)
        .unwrap_or(WriteZone::UTC);
    let mut body = Map::new();
    body.insert("subject".into(), json!(event.title));
    body.insert(
        "body".into(),
        json!({
            "contentType": "text",
            "content": event.description.clone().unwrap_or_default(),
        }),
    );
    body.insert(
        "location".into(),
        json!({ "displayName": event.location.clone().unwrap_or_default() }),
    );
    body.insert("isAllDay".into(), json!(event.all_day));
    // The day boundaries and the series rules are computed in this zone.
    let zone = if event.all_day || event.recurrence.is_some() {
        named_zone
    } else {
        WriteZone::UTC
    };
    if event.all_day {
        let first = local_date(event.starts_at_ms);
        let after_last = local_date(event.ends_at_ms).max(first + Duration::days(1));
        body.insert("start".into(), day_time(first, zone));
        body.insert("end".into(), day_time(after_last, zone));
    } else {
        body.insert("start".into(), named_time(event.starts_at_ms, zone));
        body.insert("end".into(), named_time(event.ends_at_ms, zone));
    }
    body.insert(
        "isReminderOn".into(),
        json!(event.reminder_minutes_before.is_some()),
    );
    if let Some(minutes) = event.reminder_minutes_before {
        body.insert("reminderMinutesBeforeStart".into(), json!(minutes));
    }
    if !meta.keep_recurrence {
        body.insert(
            "recurrence".into(),
            event.recurrence.as_ref().map_or(Value::Null, |recurrence| {
                graph_recurrence(event, recurrence, zone)
            }),
        );
    }
    Value::Object(body)
}

fn graph_recurrence(event: &CalendarEvent, recurrence: &Recurrence, zone: WriteZone) -> Value {
    let start = if event.all_day {
        local_date(event.starts_at_ms)
    } else {
        DateTime::<Utc>::from_timestamp_millis(event.starts_at_ms)
            .unwrap_or_default()
            .with_timezone(&zone.zone)
            .date_naive()
    };
    let mut pattern = Map::new();
    pattern.insert("interval".into(), json!(recurrence.interval.max(1)));
    pattern.insert("firstDayOfWeek".into(), json!("monday"));
    match recurrence.frequency {
        RecurrenceFrequency::Daily => {
            pattern.insert("type".into(), json!("daily"));
        }
        RecurrenceFrequency::Weekly => {
            let days: Vec<&str> = if recurrence.weekdays.is_empty() {
                vec![weekday_name(
                    u8::try_from(start.weekday().number_from_monday()).unwrap_or(1),
                )]
            } else {
                recurrence
                    .weekdays
                    .iter()
                    .map(|day| weekday_name(*day))
                    .collect()
            };
            pattern.insert("type".into(), json!("weekly"));
            pattern.insert("daysOfWeek".into(), json!(days));
        }
        RecurrenceFrequency::Monthly => {
            pattern.insert("type".into(), json!("absoluteMonthly"));
            pattern.insert("dayOfMonth".into(), json!(start.day()));
        }
        RecurrenceFrequency::Yearly => {
            pattern.insert("type".into(), json!("absoluteYearly"));
            pattern.insert("dayOfMonth".into(), json!(start.day()));
            pattern.insert("month".into(), json!(start.month()));
        }
    }
    let mut range = Map::new();
    range.insert(
        "startDate".into(),
        json!(start.format("%Y-%m-%d").to_string()),
    );
    range.insert("recurrenceTimeZone".into(), json!(zone.name));
    if let Some(until_ms) = recurrence.until_ms {
        let until = DateTime::<Utc>::from_timestamp_millis(until_ms)
            .unwrap_or_default()
            .with_timezone(&zone.zone)
            .date_naive()
            .max(start);
        range.insert("type".into(), json!("endDate"));
        range.insert(
            "endDate".into(),
            json!(until.format("%Y-%m-%d").to_string()),
        );
    } else if let Some(count) = recurrence.count {
        range.insert("type".into(), json!("numbered"));
        range.insert("numberOfOccurrences".into(), json!(count.max(1)));
    } else {
        range.insert("type".into(), json!("noEnd"));
    }
    json!({ "pattern": pattern, "range": range })
}

// ---------------------------------------------------------------------------
// Tasks (Microsoft To Do)
// ---------------------------------------------------------------------------

/// Builds the local task for a Microsoft To Do task.
///
/// # Errors
///
/// Returns a description when the task lacks an identity.
pub(crate) fn task_from_graph(
    value: &Value,
    id: WorkspaceItemId,
    collection_id: &CollectionId,
) -> Result<TaskItem, String> {
    if text(value, "id").is_none() {
        return Err("task without an identifier".into());
    }
    let status = match value.get("status").and_then(Value::as_str) {
        Some("inProgress") => TaskStatus::InProgress,
        Some("completed") => TaskStatus::Completed,
        Some("waitingOnOthers") => TaskStatus::Waiting,
        Some("deferred") => TaskStatus::Deferred,
        _ => TaskStatus::NotStarted,
    };
    let priority = match value.get("importance").and_then(Value::as_str) {
        Some("low") => TaskPriority::Low,
        Some("high") => TaskPriority::High,
        _ => TaskPriority::Normal,
    };
    let day = |key: &str| {
        value
            .get(key)
            .filter(|value| !value.is_null())
            .and_then(day_of)
            .map(local_midnight_ms)
    };
    let reminder_on = value
        .get("isReminderOn")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    Ok(TaskItem {
        id,
        title: text(value, "title").unwrap_or_else(|| "(Ohne Titel)".into()),
        description: body_text(value),
        starts_at_ms: day("startDateTime"),
        due_at_ms: day("dueDateTime"),
        status,
        priority,
        reminder_at_ms: reminder_on
            .then(|| value.get("reminderDateTime").and_then(instant_ms))
            .flatten(),
        reminder_dismissed: false,
        completed_at_ms: value.get("completedDateTime").and_then(instant_ms),
        categories: Some(normalized_categories(
            value
                .get("categories")
                .and_then(Value::as_array)
                .into_iter()
                .flatten()
                .filter_map(Value::as_str),
        )),
        sync: sync_metadata(
            value,
            collection_id,
            value
                .get("@odata.etag")
                .and_then(Value::as_str)
                .map(str::to_owned),
        ),
    })
}

/// Graph JSON for a local task. Unknown categories are left out, which
/// keeps those on the server.
pub(crate) fn graph_from_task(task: &TaskItem, local_zone: Option<WriteZone>) -> Value {
    let zone = local_zone.unwrap_or(WriteZone::UTC);
    let day =
        |at_ms: Option<i64>| at_ms.map_or(Value::Null, |at_ms| day_time(local_date(at_ms), zone));
    let mut value = json!({
        "title": task.title,
        "body": {
            "contentType": "text",
            "content": task.description.clone().unwrap_or_default(),
        },
        "status": match task.status {
            TaskStatus::NotStarted => "notStarted",
            TaskStatus::InProgress => "inProgress",
            TaskStatus::Waiting => "waitingOnOthers",
            TaskStatus::Deferred => "deferred",
            TaskStatus::Completed => "completed",
        },
        "importance": match task.priority {
            TaskPriority::Low => "low",
            TaskPriority::Normal => "normal",
            TaskPriority::High => "high",
        },
        "startDateTime": day(task.starts_at_ms),
        "dueDateTime": day(task.due_at_ms),
        "isReminderOn": task.reminder_at_ms.is_some(),
        "reminderDateTime": task
            .reminder_at_ms
            .map_or(Value::Null, |at_ms| named_time(at_ms, WriteZone::UTC)),
    });
    if let Some(categories) = &task.categories {
        value["categories"] = json!(categories);
    }
    value
}

// ---------------------------------------------------------------------------
// Contacts
// ---------------------------------------------------------------------------

fn address_from_graph(value: &Value, label: ContactLabel) -> Option<PostalAddress> {
    let line = |key: &str| text(value, key).unwrap_or_default();
    let city = match (text(value, "city"), text(value, "state")) {
        (Some(city), Some(state)) => format!("{city}, {state}"),
        (Some(city), None) => city,
        (None, Some(state)) => state,
        (None, None) => String::new(),
    };
    let address = PostalAddress {
        label,
        street: line("street"),
        postal_code: line("postalCode"),
        city,
        country: line("countryOrRegion"),
    };
    let empty = address.street.is_empty()
        && address.postal_code.is_empty()
        && address.city.is_empty()
        && address.country.is_empty();
    (!empty).then_some(address)
}

fn graph_address(address: &PostalAddress) -> Value {
    json!({
        "street": address.street,
        "postalCode": address.postal_code,
        "city": address.city,
        "countryOrRegion": address.country,
    })
}

/// Builds the local contact for a Graph contact.
///
/// # Errors
///
/// Returns a description when the contact lacks an identity.
pub(crate) fn contact_from_graph(
    value: &Value,
    id: WorkspaceItemId,
    collection_id: &CollectionId,
) -> Result<Contact, String> {
    if text(value, "id").is_none() {
        return Err("contact without an identifier".into());
    }
    let emails: Vec<ContactEmail> = value
        .get("emailAddresses")
        .and_then(Value::as_array)
        .map(|addresses| {
            addresses
                .iter()
                .filter_map(|entry| text(entry, "address"))
                .filter_map(|address| MailAddress::new(&address, None).ok())
                .map(|address| ContactEmail {
                    label: ContactLabel::Other,
                    address,
                })
                .collect()
        })
        .unwrap_or_default();
    let mut phones = Vec::new();
    let mut push_phones = |key: &str, label: ContactLabel| {
        if let Some(numbers) = value.get(key).and_then(Value::as_array) {
            for number in numbers.iter().filter_map(Value::as_str) {
                let number = number.trim();
                if !number.is_empty() {
                    phones.push(ContactPhone {
                        label,
                        number: number.to_owned(),
                    });
                }
            }
        }
    };
    push_phones("businessPhones", ContactLabel::Work);
    push_phones("homePhones", ContactLabel::Home);
    if let Some(mobile) = text(value, "mobilePhone") {
        phones.push(ContactPhone {
            label: ContactLabel::Mobile,
            number: mobile,
        });
    }
    let addresses = [
        ("homeAddress", ContactLabel::Home),
        ("businessAddress", ContactLabel::Work),
        ("otherAddress", ContactLabel::Other),
    ]
    .into_iter()
    .filter_map(|(key, label)| {
        value
            .get(key)
            .and_then(|address| address_from_graph(address, label))
    })
    .collect();
    let name = text(value, "displayName")
        .or_else(|| {
            let given = text(value, "givenName").unwrap_or_default();
            let surname = text(value, "surname").unwrap_or_default();
            let joined = format!("{given} {surname}").trim().to_owned();
            (!joined.is_empty()).then_some(joined)
        })
        .or_else(|| text(value, "companyName"))
        .or_else(|| {
            emails
                .first()
                .map(|email| email.address.address().to_owned())
        })
        .unwrap_or_else(|| "(Ohne Namen)".into());
    Ok(Contact {
        id,
        name,
        company: text(value, "companyName"),
        job_title: text(value, "jobTitle"),
        emails,
        phones,
        addresses,
        birthday: text(value, "birthday")
            .and_then(|birthday| birthday.get(..10).map(str::to_owned))
            .filter(|date| NaiveDate::parse_from_str(date, "%Y-%m-%d").is_ok()),
        website: text(value, "businessHomePage"),
        notes: text(value, "personalNotes"),
        sync: sync_metadata(
            value,
            collection_id,
            value
                .get("@odata.etag")
                .and_then(Value::as_str)
                .map(str::to_owned),
        ),
    })
}

/// Graph JSON for a local contact. Graph has fixed slots: up to three
/// addresses without labels, two business and two home numbers, one mobile
/// number, and one home, business, and other postal address.
pub(crate) fn graph_from_contact(contact: &Contact) -> Value {
    let (given, surname) = match contact.name.trim().rsplit_once(' ') {
        Some((given, surname)) => (given.trim().to_owned(), surname.trim().to_owned()),
        None => (contact.name.trim().to_owned(), String::new()),
    };
    let emails: Vec<Value> = contact
        .emails
        .iter()
        .take(MAX_CONTACT_EMAILS)
        .map(|email| {
            json!({
                "address": email.address.address(),
                "name": contact.name,
            })
        })
        .collect();
    let numbers = |label: ContactLabel| -> Vec<&str> {
        contact
            .phones
            .iter()
            .filter(|phone| phone.label == label)
            .map(|phone| phone.number.as_str())
            .collect()
    };
    let mobiles = numbers(ContactLabel::Mobile);
    let mut business = numbers(ContactLabel::Work);
    // Numbers without a slot of their own go to the business numbers.
    business.extend(numbers(ContactLabel::Other));
    business.extend(numbers(ContactLabel::Fax));
    business.extend(mobiles.iter().skip(1));
    business.truncate(MAX_PHONES_PER_KIND);
    let mut home = numbers(ContactLabel::Home);
    home.truncate(MAX_PHONES_PER_KIND);
    let address = |label: ContactLabel| {
        contact
            .addresses
            .iter()
            .find(|address| address.label == label)
            .map_or(Value::Null, graph_address)
    };
    json!({
        "displayName": contact.name,
        "givenName": given,
        "surname": surname,
        "companyName": contact.company.clone().unwrap_or_default(),
        "jobTitle": contact.job_title.clone().unwrap_or_default(),
        "emailAddresses": emails,
        "businessPhones": business,
        "homePhones": home,
        "mobilePhone": mobiles.first().copied().unwrap_or_default(),
        "homeAddress": address(ContactLabel::Home),
        "businessAddress": address(ContactLabel::Work),
        "otherAddress": address(ContactLabel::Other),
        "birthday": contact
            .birthday
            .as_ref()
            .map_or(Value::Null, |date| json!(format!("{date}T11:59:00Z"))),
        "businessHomePage": contact.website.clone().unwrap_or_default(),
        "personalNotes": contact.notes.clone().unwrap_or_default(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn collection() -> CollectionId {
        CollectionId::parse("ms.work.cal").expect("collection")
    }

    fn item() -> WorkspaceItemId {
        WorkspaceItemId::parse("ms.work.cal.ev1").expect("item")
    }

    #[test]
    fn reads_a_timed_event_reported_in_utc() {
        let value = json!({
            "@odata.etag": "W/\"abc\"",
            "id": "AAMk-1",
            "iCalUId": "040000008200E00074C5B7101A82E008",
            "subject": "Teamrunde",
            "body": { "contentType": "text", "content": "Agenda\r\nPunkt 1" },
            "location": { "displayName": "Raum Nord" },
            "start": { "dateTime": "2026-12-07T08:30:00.0000000", "timeZone": "UTC" },
            "end": { "dateTime": "2026-12-07T09:15:00.0000000", "timeZone": "UTC" },
            "isAllDay": false,
            "isReminderOn": true,
            "reminderMinutesBeforeStart": 15,
            "originalStartTimeZone": "W. Europe Standard Time",
        });
        let event = event_from_graph(&value, item(), &collection()).expect("event");
        assert_eq!(event.title, "Teamrunde");
        assert_eq!(event.starts_at_ms, 1_796_632_200_000);
        assert_eq!(event.ends_at_ms - event.starts_at_ms, 45 * 60_000);
        assert_eq!(event.location.as_deref(), Some("Raum Nord"));
        assert_eq!(event.description.as_deref(), Some("Agenda\nPunkt 1"));
        assert_eq!(event.reminder_minutes_before, Some(15));
        assert_eq!(event.sync.remote_href.as_deref(), Some("AAMk-1"));
        let meta = event_meta(event.sync.etag.as_deref());
        assert_eq!(meta.etag.as_deref(), Some("W/\"abc\""));
        assert_eq!(meta.zone.as_deref(), Some("W. Europe Standard Time"));
        assert!(!meta.keep_recurrence);
        assert_eq!(if_match(event.sync.etag.as_deref()), Some("W/\"abc\""));
    }

    #[test]
    fn keeps_the_day_of_an_all_day_event_from_any_zone() {
        // Berlin midnight reported in UTC is 23:00 the day before.
        let berlin = json!({
            "id": "a",
            "isAllDay": true,
            "start": { "dateTime": "2026-12-23T23:00:00.0000000", "timeZone": "UTC" },
            "end": { "dateTime": "2026-12-25T23:00:00.0000000", "timeZone": "UTC" },
        });
        let event = event_from_graph(&berlin, item(), &collection()).expect("event");
        assert!(event.all_day);
        assert_eq!(local_date(event.starts_at_ms).to_string(), "2026-12-24");
        assert_eq!(local_date(event.ends_at_ms).to_string(), "2026-12-26");

        // New York midnight reported in UTC is 05:00 the same day.
        let new_york = json!({
            "id": "b",
            "isAllDay": true,
            "start": { "dateTime": "2026-07-04T04:00:00.0000000", "timeZone": "UTC" },
            "end": { "dateTime": "2026-07-05T04:00:00.0000000", "timeZone": "UTC" },
        });
        let event = event_from_graph(&new_york, item(), &collection()).expect("event");
        assert_eq!(local_date(event.starts_at_ms).to_string(), "2026-07-04");
    }

    #[test]
    fn reads_series_with_their_cancelled_occurrences() {
        let value = json!({
            "id": "series",
            "subject": "Jour fixe",
            "start": { "dateTime": "2026-12-07T08:00:00", "timeZone": "UTC" },
            "end": { "dateTime": "2026-12-07T09:00:00", "timeZone": "UTC" },
            "recurrence": {
                "pattern": { "type": "weekly", "interval": 2, "daysOfWeek": ["thursday", "monday"] },
                "range": { "type": "numbered", "numberOfOccurrences": 10, "startDate": "2026-12-07" },
            },
            "cancelledOccurrences": [
                "OID.AAMkAGI2.2026-12-21",
                "OID.AAMkAGI2.2026-12-10",
                "garbage",
            ],
        });
        let event = event_from_graph(&value, item(), &collection()).expect("event");
        let recurrence = event.recurrence.expect("recurrence");
        assert_eq!(recurrence.frequency, RecurrenceFrequency::Weekly);
        assert_eq!(recurrence.interval, 2);
        assert_eq!(recurrence.weekdays, vec![1, 4]);
        assert_eq!(recurrence.count, Some(10));
        assert_eq!(event.exception_dates, vec!["2026-12-10", "2026-12-21"]);
    }

    #[test]
    fn leaves_inexpressible_series_alone_on_upload() {
        let value = json!({
            "@odata.etag": "W/\"1\"",
            "id": "series",
            "subject": "Zweiter Dienstag",
            "start": { "dateTime": "2026-12-08T08:00:00", "timeZone": "UTC" },
            "end": { "dateTime": "2026-12-08T09:00:00", "timeZone": "UTC" },
            "recurrence": {
                "pattern": { "type": "relativeMonthly", "interval": 1, "daysOfWeek": ["tuesday"], "index": "second" },
                "range": { "type": "noEnd", "startDate": "2026-12-08" },
            },
        });
        let event = event_from_graph(&value, item(), &collection()).expect("event");
        let meta = event_meta(event.sync.etag.as_deref());
        assert!(meta.keep_recurrence);
        let body = graph_from_event(&event, &meta, None);
        assert!(body.get("recurrence").is_none(), "{body}");
    }

    #[test]
    fn writes_single_events_in_utc_and_series_in_a_named_zone() {
        let event = CalendarEvent {
            id: item(),
            title: "Planung".into(),
            starts_at_ms: 1_796_632_200_000,
            ends_at_ms: 1_796_635_800_000,
            all_day: false,
            location: None,
            description: Some("Notizen".into()),
            reminder_minutes_before: None,
            reminder_dismissed_through_ms: None,
            recurrence: None,
            exception_dates: Vec::new(),
            sync: SyncMetadata::local(),
        };
        let berlin = WriteZone::for_iana("Europe/Berlin");
        let single = graph_from_event(&event, &EventMeta::default(), berlin);
        assert_eq!(single["start"]["timeZone"], "UTC");
        assert_eq!(single["start"]["dateTime"], "2026-12-07T08:30:00");
        assert_eq!(single["isReminderOn"], false);
        assert_eq!(single["recurrence"], Value::Null);

        let series = CalendarEvent {
            recurrence: Some(Recurrence {
                frequency: RecurrenceFrequency::Weekly,
                interval: 1,
                weekdays: Vec::new(),
                until_ms: None,
                count: Some(5),
            }),
            ..event
        };
        let body = graph_from_event(&series, &EventMeta::default(), berlin);
        assert_eq!(body["start"]["timeZone"], "W. Europe Standard Time");
        assert_eq!(body["start"]["dateTime"], "2026-12-07T09:30:00");
        assert_eq!(body["recurrence"]["pattern"]["type"], "weekly");
        assert_eq!(
            body["recurrence"]["pattern"]["daysOfWeek"],
            json!(["monday"])
        );
        assert_eq!(body["recurrence"]["range"]["type"], "numbered");
        assert_eq!(body["recurrence"]["range"]["startDate"], "2026-12-07");
        assert_eq!(
            body["recurrence"]["range"]["recurrenceTimeZone"],
            "W. Europe Standard Time"
        );
    }

    #[test]
    fn reads_and_writes_to_do_tasks() {
        let value = json!({
            "@odata.etag": "W/\"t1\"",
            "id": "task-1",
            "categories": ["Steuer", "steuer", " "],
            "title": "Steuererklärung",
            "body": { "contentType": "html", "content": "<p>Belege&nbsp;sammeln</p><p>Abgeben</p>" },
            "status": "inProgress",
            "importance": "high",
            "dueDateTime": { "dateTime": "2026-12-14T23:00:00.0000000", "timeZone": "UTC" },
            "isReminderOn": true,
            "reminderDateTime": { "dateTime": "2026-12-14T08:00:00.0000000", "timeZone": "UTC" },
        });
        let mut task = task_from_graph(&value, item(), &collection()).expect("task");
        assert_eq!(task.categories, Some(vec!["Steuer".into()]));
        assert_eq!(task.status, TaskStatus::InProgress);
        assert_eq!(task.priority, TaskPriority::High);
        assert_eq!(task.description.as_deref(), Some("Belege sammeln\nAbgeben"));
        assert_eq!(
            local_date(task.due_at_ms.expect("due")).to_string(),
            "2026-12-15"
        );
        assert_eq!(task.reminder_at_ms, Some(1_797_235_200_000));
        assert_eq!(task.sync.etag.as_deref(), Some("W/\"t1\""));

        let body = graph_from_task(&task, WriteZone::for_iana("Europe/Berlin"));
        assert_eq!(body["categories"], json!(["Steuer"]));
        task.categories = None;
        assert!(graph_from_task(&task, None).get("categories").is_none());
        assert_eq!(body["status"], "inProgress");
        assert_eq!(body["importance"], "high");
        assert_eq!(body["dueDateTime"]["dateTime"], "2026-12-15T00:00:00");
        assert_eq!(body["reminderDateTime"]["timeZone"], "UTC");
        assert_eq!(body["startDateTime"], Value::Null);
    }

    #[test]
    fn maps_contacts_to_the_fixed_graph_slots() {
        let value = json!({
            "@odata.etag": "W/\"c1\"",
            "id": "contact-1",
            "displayName": "Anna Beispiel",
            "companyName": "Beispiel GmbH",
            "emailAddresses": [
                { "name": "Anna", "address": "anna@example.org" },
                { "name": "Anna", "address": "not an address" },
            ],
            "businessPhones": ["+49 30 1234"],
            "homePhones": [],
            "mobilePhone": "+49 170 5555",
            "homeAddress": { "street": "Hauptstr. 1", "city": "Berlin", "postalCode": "10115", "countryOrRegion": "Deutschland" },
            "businessAddress": {},
            "birthday": "1990-05-01T11:59:00Z",
        });
        let contact = contact_from_graph(&value, item(), &collection()).expect("contact");
        assert_eq!(contact.name, "Anna Beispiel");
        assert_eq!(contact.emails.len(), 1);
        assert_eq!(contact.phones.len(), 2);
        assert_eq!(contact.phones[1].label, ContactLabel::Mobile);
        assert_eq!(contact.addresses.len(), 1);
        assert_eq!(contact.addresses[0].city, "Berlin");
        assert_eq!(contact.birthday.as_deref(), Some("1990-05-01"));

        let body = graph_from_contact(&contact);
        assert_eq!(body["givenName"], "Anna");
        assert_eq!(body["surname"], "Beispiel");
        assert_eq!(body["mobilePhone"], "+49 170 5555");
        assert_eq!(body["businessPhones"], json!(["+49 30 1234"]));
        assert_eq!(body["homeAddress"]["street"], "Hauptstr. 1");
        assert_eq!(body["businessAddress"], Value::Null);
        assert_eq!(body["birthday"], "1990-05-01T11:59:00Z");
    }

    #[test]
    fn translates_zone_names_both_ways() {
        assert_eq!(
            windows_name_for("Europe/Berlin"),
            Some("W. Europe Standard Time")
        );
        assert_eq!(
            windows_name_for("Europe/Vienna"),
            Some("W. Europe Standard Time")
        );
        assert_eq!(windows_name_for("Mars/Olympus"), None);
        assert_eq!(
            zone_for_name("Pacific Standard Time"),
            Some(Tz::America__Los_Angeles)
        );
        assert_eq!(zone_for_name("Europe/Berlin"), Some(Tz::Europe__Berlin));
        let value =
            json!({ "dateTime": "2026-07-01T10:00:00", "timeZone": "W. Europe Standard Time" });
        assert_eq!(instant_ms(&value), Some(1_782_892_800_000));
    }
}
