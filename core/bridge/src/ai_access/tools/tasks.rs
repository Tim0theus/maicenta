//! The tools for tasks. The user shares tasks as a whole, apart from the
//! mail accounts, in steps: reading, changing, deleting. Tasks of lists the
//! user switched off stay unknown to clients, as they are hidden in the app.

use std::{cmp::Ordering, collections::HashMap};

use maicenta_application::{DavStore, MailAccountStore, WorkspaceStore, language::localized};
use maicenta_dav_connector::ical::{
    local_day_start_ms, local_iso_date, local_iso_time, local_time_ms,
};
use maicenta_domain::{
    CollectionKind, DavCollection, MailProvider, TaskItem, TaskPriority, TaskStatus,
    WorkspaceItemId, normalized_categories,
};
use serde_json::{Map, Value, json};

use super::{
    Context, DEFAULT_LIMIT, MAX_LIMIT, MAX_OFFSET, MAX_QUERY_CHARS, Scope, TaskAccess, Tool,
    ToolError, ToolOutput, changing, count, new_local_id, note_change, number_argument, read_only,
    shorten, string_argument,
};
use crate::api::workspace::{
    LocalTaskInput, current_timestamp_ms, delete_local_task, save_local_task, task_priority_key,
    task_status_key,
};

/// Id clients use for the list of tasks that are in no synchronized list.
const LOCAL_LIST_ID: &str = "local";
/// Characters of the notes `list_tasks` shows; `read_task` returns all.
const MAX_NOTES_PREVIEW_CHARS: usize = 200;
const STATUSES: [&str; 5] = [
    "not_started",
    "in_progress",
    "waiting",
    "deferred",
    "completed",
];
const PRIORITIES: [&str; 3] = ["low", "normal", "high"];
const SORTS: [&str; 5] = ["due", "priority", "title", "category", "start"];

/// The task tool `name`, if the user allowed what it does.
pub(super) fn tool(name: &str, access: TaskAccess) -> Option<Tool> {
    let (needed, tool): (TaskAccess, Tool) = match name {
        "list_task_lists" => (TaskAccess::Read, list_task_lists),
        "list_tasks" => (TaskAccess::Read, list_tasks),
        "read_task" => (TaskAccess::Read, read_task),
        "create_task" => (TaskAccess::Edit, create_task),
        "update_task" => (TaskAccess::Edit, update_task),
        "delete_task" => (TaskAccess::Delete, delete_task),
        _ => return None,
    };
    (access >= needed).then_some(tool)
}

/// The definitions of the task tools the user allowed.
pub(super) fn definitions(access: TaskAccess) -> Vec<Value> {
    let mut tools = Vec::new();
    if access >= TaskAccess::Read {
        tools.extend(read_definitions());
    }
    if access >= TaskAccess::Edit {
        tools.extend(edit_definitions());
    }
    if access >= TaskAccess::Delete {
        tools.push(json!({
            "name": "delete_task",
            "title": "Delete a task",
            "description": "Deletes one task for good; it cannot be restored. Only when the \
        user asked to delete it. To finish a task, set its status to completed with update_task.",
            "inputSchema": {
                "type": "object",
                "properties": {"task_id": task_id_schema()},
                "required": ["task_id"],
                "additionalProperties": false,
            },
            "annotations": {
                "title": "Delete a task",
                "readOnlyHint": false,
                "destructiveHint": true,
                "idempotentHint": false,
                "openWorldHint": false,
            },
        }));
    }
    tools
}

fn task_id_schema() -> Value {
    json!({"type": "string", "description": "Id from list_tasks."})
}

fn read_definitions() -> [Value; 3] {
    [
        json!({
            "name": "list_task_lists",
            "title": "List task lists and topics",
            "description": "Lists the task lists with their ids and the categories (topics) \
        in use, each with its number of open and of all tasks. Reuse an existing category when \
        one fits.",
            "inputSchema": {"type": "object", "properties": {}, "additionalProperties": false},
            "annotations": read_only("List task lists and topics"),
        }),
        json!({
            "name": "list_tasks",
            "title": "List tasks",
            "description": "Lists tasks with their dates, status, priority, categories and the \
        start of their notes; open tasks unless status says otherwise. Filters are combined.",
            "inputSchema": {
                "type": "object",
                "properties": {
                    "status": {
                        "type": "string",
                        "enum": ["open", "all", "not_started", "in_progress", "waiting",
                            "deferred", "completed"],
                        "description": "open, the default, is everything not completed.",
                    },
                    "category": {
                        "type": "string",
                        "description": "Only tasks of this category; an empty text finds tasks \
        without any.",
                    },
                    "list_id": {
                        "type": "string",
                        "description": "Only tasks of this list, from list_task_lists.",
                    },
                    "query": {
                        "type": "string",
                        "description": "Only tasks whose title, notes or categories contain \
        every word.",
                    },
                    "due_from": {
                        "type": "string",
                        "description": "Only tasks due on or after this day, YYYY-MM-DD.",
                    },
                    "due_until": {
                        "type": "string",
                        "description": "Only tasks due on or before this day, YYYY-MM-DD.",
                    },
                    "sort": {
                        "type": "string",
                        "enum": SORTS,
                        "description": "due if left out: earliest first, undated last.",
                    },
                    "limit": {
                        "type": "integer",
                        "minimum": 1,
                        "maximum": MAX_LIMIT,
                        "description": format!(
                            "How many tasks to return, {DEFAULT_LIMIT} if left out."
                        ),
                    },
                    "offset": {
                        "type": "integer",
                        "minimum": 0,
                        "maximum": MAX_OFFSET,
                        "description": "How many tasks to skip, for paging.",
                    },
                },
                "additionalProperties": false,
            },
            "annotations": read_only("List tasks"),
        }),
        json!({
            "name": "read_task",
            "title": "Read a task",
            "description": "Returns one task with its complete notes.",
            "inputSchema": {
                "type": "object",
                "properties": {"task_id": task_id_schema()},
                "required": ["task_id"],
                "additionalProperties": false,
            },
            "annotations": read_only("Read a task"),
        }),
    ]
}

/// The fields a client may set; `clearable` ones accept null when a task is
/// changed.
fn field_schemas(clearable: bool) -> Map<String, Value> {
    let text = if clearable {
        json!(["string", "null"])
    } else {
        json!("string")
    };
    let clears = if clearable { " null removes it." } else { "" };
    let fields = json!({
        "title": {"type": "string"},
        "notes": {"type": text, "description": format!("Plain text.{clears}")},
        "start": {"type": text, "description": format!("Start day, YYYY-MM-DD.{clears}")},
        "due": {"type": text, "description": format!("Due day, YYYY-MM-DD.{clears}")},
        "reminder": {
            "type": text,
            "description": format!(
                "When to remind, as local time YYYY-MM-DDTHH:MM or with an offset.{clears}"
            ),
        },
        "status": {
            "type": "string",
            "enum": STATUSES,
            "description": "completed finishes the task.",
        },
        "priority": {"type": "string", "enum": PRIORITIES},
        "categories": {
            "type": "array",
            "items": {"type": "string"},
            "description": "Topics of the task, such as Tax or House. Replaces the ones it has.",
        },
        "list_id": {
            "type": "string",
            "description": "List the task belongs to, from list_task_lists; the local list if \
        a new task names none.",
        },
    });
    match fields {
        Value::Object(fields) => fields,
        _ => Map::new(),
    }
}

fn edit_definitions() -> [Value; 2] {
    let mut changeable = field_schemas(true);
    changeable.insert("task_id".into(), task_id_schema());
    [
        json!({
            "name": "create_task",
            "title": "Create a task",
            "description": "Creates a task. A task in a synchronized list reaches its server \
        with MAICENTA's next synchronization.",
            "inputSchema": {
                "type": "object",
                "properties": field_schemas(false),
                "required": ["title"],
                "additionalProperties": false,
            },
            "annotations": changing("Create a task", false),
        }),
        json!({
            "name": "update_task",
            "title": "Change a task",
            "description": "Changes a task: completes or reopens it, files it under \
        categories, moves its dates or its list. Fields left out stay as they are.",
            "inputSchema": {
                "type": "object",
                "properties": changeable,
                "required": ["task_id"],
                "additionalProperties": false,
            },
            "annotations": changing("Change a task", true),
        }),
    ]
}

/// The tasks clients may see and the lists they are in.
struct Tasks {
    lists: Vec<DavCollection>,
    tasks: Vec<TaskItem>,
}

impl Tasks {
    fn load(scope: &Scope) -> Result<Self, ToolError> {
        let failed = |error: maicenta_application::ApplicationError| {
            ToolError::new(error.to_string(), String::new())
        };
        let microsoft: Vec<_> = scope
            .store
            .list_mail_accounts()
            .map_err(failed)?
            .into_iter()
            .filter(|account| account.provider == MailProvider::MicrosoftGraph)
            .map(|account| account.id)
            .collect();
        let enabled: Vec<DavCollection> = scope
            .store
            .list_dav_collections()
            .map_err(failed)?
            .into_iter()
            .filter(|collection| collection.enabled)
            .collect();
        let tasks = scope
            .store
            .list_tasks()
            .map_err(failed)?
            .into_iter()
            .filter(|task| {
                task.sync
                    .collection_id
                    .as_ref()
                    .is_none_or(|id| enabled.iter().any(|collection| &collection.id == id))
            })
            .collect();
        // Microsoft calendars hold only appointments; their tasks live in
        // To Do lists.
        let lists = enabled
            .into_iter()
            .filter(|collection| match collection.kind {
                CollectionKind::TaskList => true,
                CollectionKind::Calendar => !microsoft.contains(&collection.account_id),
                CollectionKind::AddressBook => false,
            })
            .collect();
        Ok(Self { lists, tasks })
    }

    fn task(&self, arguments: &Map<String, Value>) -> Result<&TaskItem, ToolError> {
        let id = string_argument(arguments, "task_id")
            .ok_or_else(|| ToolError::new("task_id is required", ""))?;
        self.tasks
            .iter()
            .find(|task| task.id.as_str() == id)
            .ok_or_else(|| {
                ToolError::new(
                    format!("No task has the id {id}; list_tasks lists them."),
                    id,
                )
            })
    }

    /// Checks a list id from a client; `None` is the local list.
    fn collection_id(&self, id: &str, detail: &str) -> Result<Option<String>, ToolError> {
        if id == LOCAL_LIST_ID {
            return Ok(None);
        }
        if self.lists.iter().any(|list| list.id.as_str() == id) {
            return Ok(Some(id.to_owned()));
        }
        Err(ToolError::new(
            format!("No task list has the id {id}; list_task_lists lists them."),
            detail,
        ))
    }
}

fn list_id(task: &TaskItem) -> &str {
    task.sync
        .collection_id
        .as_ref()
        .map_or(LOCAL_LIST_ID, |id| id.as_str())
}

fn categories(task: &TaskItem) -> &[String] {
    task.categories.as_deref().unwrap_or_default()
}

fn task_json(task: &TaskItem, whole_notes: bool) -> Value {
    let notes = task.description.as_deref().unwrap_or_default();
    let mut value = json!({
        "id": task.id.as_str(),
        "title": task.title,
        "status": task_status_key(task.status),
        "priority": task_priority_key(task.priority),
        "categories": categories(task),
        "start": task.starts_at_ms.map(local_iso_date),
        "due": task.due_at_ms.map(local_iso_date),
        "reminder": task.reminder_at_ms.map(local_iso_time),
        "completed": task.completed_at_ms.map(local_iso_time),
        "list_id": list_id(task),
        "notes": if whole_notes {
            notes.to_owned()
        } else {
            shorten(notes, MAX_NOTES_PREVIEW_CHARS)
        },
    });
    if !whole_notes && notes.chars().count() > MAX_NOTES_PREVIEW_CHARS {
        value["notes_truncated"] = Value::Bool(true);
    }
    value
}

fn list_task_lists(
    _context: &Context,
    scope: &Scope,
    _arguments: &Map<String, Value>,
) -> Result<ToolOutput, ToolError> {
    let known = Tasks::load(scope)?;
    let counted = |matching: &dyn Fn(&TaskItem) -> bool| {
        let all = known.tasks.iter().filter(|task| matching(task));
        let (mut open, mut total) = (0_u32, 0_u32);
        for task in all {
            total += 1;
            open += u32::from(!task.completed());
        }
        (open, total)
    };
    let mut lists = Vec::new();
    let names = std::iter::once((
        LOCAL_LIST_ID,
        localized("Meine Aufgaben (lokal)", "My tasks (local)"),
    ))
    .chain(
        known
            .lists
            .iter()
            .map(|list| (list.id.as_str(), list.display_name.as_str())),
    );
    for (id, name) in names {
        let (open, total) = counted(&|task| list_id(task) == id);
        lists.push(json!({"id": id, "name": name, "open": open, "total": total}));
    }
    let mut topics: Vec<Value> = Vec::new();
    let mut names = normalized_categories(known.tasks.iter().flat_map(categories));
    names.sort_by_key(|name| name.to_lowercase());
    for name in &names {
        let (open, total) = counted(&|task| has_category(task, name));
        topics.push(json!({"name": name, "open": open, "total": total}));
    }
    Ok(ToolOutput {
        blocks: Vec::new(),
        count: count(&lists),
        value: json!({"lists": lists, "categories": topics}),
        detail: String::new(),
    })
}

fn has_category(task: &TaskItem, name: &str) -> bool {
    let name = name.to_lowercase();
    categories(task)
        .iter()
        .any(|category| category.to_lowercase() == name)
}

/// One of `allowed`, or the reason the argument is none of them.
fn choice<'a>(
    arguments: &'a Map<String, Value>,
    name: &str,
    allowed: &[&str],
) -> Result<Option<&'a str>, ToolError> {
    match arguments.get(name) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::String(value)) if allowed.contains(&value.as_str()) => Ok(Some(value)),
        Some(_) => Err(ToolError::new(
            format!("{name} is one of {}", allowed.join(", ")),
            "",
        )),
    }
}

/// A day in local time.
fn day(value: &str, name: &str) -> Result<i64, ToolError> {
    local_day_start_ms(value.trim())
        .ok_or_else(|| ToolError::new(format!("{name} is a day such as 2026-12-31"), value))
}

/// A text argument: `None` when left out, `Some(None)` to clear the field.
fn text_change<'a>(
    arguments: &'a Map<String, Value>,
    name: &str,
) -> Result<Option<Option<&'a str>>, ToolError> {
    match arguments.get(name) {
        None => Ok(None),
        Some(Value::Null) => Ok(Some(None)),
        Some(Value::String(value)) => Ok(Some(Some(value.trim()).filter(|text| !text.is_empty()))),
        Some(_) => Err(ToolError::new(format!("{name} is a text"), "")),
    }
}

fn list_tasks(
    _context: &Context,
    scope: &Scope,
    arguments: &Map<String, Value>,
) -> Result<ToolOutput, ToolError> {
    let known = Tasks::load(scope)?;
    let mut allowed = vec!["open", "all"];
    allowed.extend(STATUSES);
    let status = choice(arguments, "status", &allowed)?.unwrap_or("open");
    let sort = choice(arguments, "sort", &SORTS)?.unwrap_or(SORTS[0]);
    let category = text_change(arguments, "category")?;
    let list = string_argument(arguments, "list_id")
        .map(|id| known.collection_id(id, "").map(|_| id))
        .transpose()?;
    let query = string_argument(arguments, "query").unwrap_or_default();
    if query.chars().count() > MAX_QUERY_CHARS {
        return Err(ToolError::new(
            format!("query is longer than {MAX_QUERY_CHARS} characters"),
            shorten(query, 60),
        ));
    }
    let words: Vec<String> = query.split_whitespace().map(str::to_lowercase).collect();
    let bound = |name| {
        string_argument(arguments, name)
            .map(|value| day(value, name))
            .transpose()
    };
    let (due_from, due_until) = (bound("due_from")?, bound("due_until")?);
    let limit = number_argument(arguments, "limit", DEFAULT_LIMIT, MAX_LIMIT)?;
    let offset = number_argument(arguments, "offset", 0, MAX_OFFSET)?;

    let mut found: Vec<&TaskItem> = known
        .tasks
        .iter()
        .filter(|task| match status {
            "open" => !task.completed(),
            "all" => true,
            status => task_status_key(task.status) == status,
        })
        .filter(|task| match category {
            None => true,
            Some(None) => categories(task).is_empty(),
            Some(Some(name)) => has_category(task, name),
        })
        .filter(|task| list.is_none_or(|id| list_id(task) == id))
        .filter(|task| {
            // Synchronized tasks may carry a time of day; days are compared.
            let due = task
                .due_at_ms
                .and_then(|due| local_day_start_ms(&local_iso_date(due)));
            due_from.is_none_or(|from| due.is_some_and(|due| due >= from))
                && due_until.is_none_or(|until| due.is_some_and(|due| due <= until))
        })
        .filter(|task| {
            let text = format!(
                "{}\n{}\n{}",
                task.title,
                task.description.as_deref().unwrap_or_default(),
                categories(task).join("\n")
            )
            .to_lowercase();
            words.iter().all(|word| text.contains(word))
        })
        .collect();
    found.sort_by(|a, b| compare(a, b, sort));
    let total = found.len();
    let tasks: Vec<Value> = found
        .into_iter()
        .skip(offset)
        .take(limit)
        .map(|task| task_json(task, false))
        .collect();
    let detail = [
        category.map(|name| name.unwrap_or(localized("Ohne Thema", "No topic"))),
        Some(query).filter(|query| !query.is_empty()),
    ]
    .into_iter()
    .flatten()
    .collect::<Vec<_>>()
    .join(" · ");
    Ok(ToolOutput {
        blocks: Vec::new(),
        count: count(&tasks),
        value: json!({"tasks": tasks, "total": total}),
        detail,
    })
}

/// Orders tasks by `sort`, then by due day and title.
fn compare(a: &TaskItem, b: &TaskItem, sort: &str) -> Ordering {
    // Tasks without the value come last.
    fn filled_first<T: Ord>(a: Option<T>, b: Option<T>) -> Ordering {
        match (a, b) {
            (Some(a), Some(b)) => a.cmp(&b),
            (a, b) => b.is_some().cmp(&a.is_some()),
        }
    }
    let rank = |task: &TaskItem| match task.priority {
        TaskPriority::High => 0,
        TaskPriority::Normal => 1,
        TaskPriority::Low => 2,
    };
    let title = |task: &TaskItem| task.title.to_lowercase();
    let topic = |task: &TaskItem| categories(task).first().map(|name| name.to_lowercase());
    let first = match sort {
        "priority" => rank(a).cmp(&rank(b)),
        "title" => title(a).cmp(&title(b)),
        "category" => filled_first(topic(a), topic(b)),
        "start" => filled_first(a.starts_at_ms, b.starts_at_ms),
        _ => Ordering::Equal,
    };
    first
        .then_with(|| filled_first(a.due_at_ms, b.due_at_ms))
        .then_with(|| title(a).cmp(&title(b)))
        .then_with(|| a.id.as_str().cmp(b.id.as_str()))
}

fn read_task(
    _context: &Context,
    scope: &Scope,
    arguments: &Map<String, Value>,
) -> Result<ToolOutput, ToolError> {
    let known = Tasks::load(scope)?;
    let task = known.task(arguments)?;
    Ok(ToolOutput {
        blocks: Vec::new(),
        value: task_json(task, true),
        detail: task.title.clone(),
        count: None,
    })
}

fn create_task(
    context: &Context,
    scope: &Scope,
    arguments: &Map<String, Value>,
) -> Result<ToolOutput, ToolError> {
    let known = Tasks::load(scope)?;
    let title = string_argument(arguments, "title")
        .ok_or_else(|| ToolError::new("title is required", ""))?;
    let task = LocalTaskInput {
        id: new_local_id("local.task")?,
        title: title.to_owned(),
        description: None,
        starts_at_ms: None,
        due_at_ms: None,
        status: task_status_key(TaskStatus::NotStarted).to_owned(),
        priority: task_priority_key(TaskPriority::Normal).to_owned(),
        reminder_at_ms: None,
        reminder_dismissed: false,
        completed_at_ms: None,
        categories: Vec::new(),
        collection_id: None,
    };
    save(context, scope, &known, arguments, task)
}

fn update_task(
    context: &Context,
    scope: &Scope,
    arguments: &Map<String, Value>,
) -> Result<ToolOutput, ToolError> {
    let known = Tasks::load(scope)?;
    let task = known.task(arguments)?;
    if !arguments.keys().any(|name| name != "task_id") {
        return Err(ToolError::new(
            "Give at least one field to change.",
            &task.title,
        ));
    }
    let task = LocalTaskInput {
        id: task.id.to_string(),
        title: task.title.clone(),
        description: task.description.clone(),
        starts_at_ms: task.starts_at_ms,
        due_at_ms: task.due_at_ms,
        status: task_status_key(task.status).to_owned(),
        priority: task_priority_key(task.priority).to_owned(),
        reminder_at_ms: task.reminder_at_ms,
        reminder_dismissed: task.reminder_dismissed,
        completed_at_ms: task.completed_at_ms,
        categories: categories(task).to_vec(),
        collection_id: task.sync.collection_id.as_ref().map(ToString::to_string),
    };
    save(context, scope, &known, arguments, task)
}

/// Applies the fields in `arguments` to `task`, stores it and returns it as
/// it is now.
fn save(
    context: &Context,
    scope: &Scope,
    known: &Tasks,
    arguments: &Map<String, Value>,
    mut task: LocalTaskInput,
) -> Result<ToolOutput, ToolError> {
    let previous_title = task.title.clone();
    apply(known, arguments, &mut task).map_err(|mut error| {
        error.detail.clone_from(&previous_title);
        error
    })?;
    let (id, title) = (task.id.clone(), task.title.clone());
    save_local_task(context.database_path.to_string_lossy().into_owned(), task)
        .map_err(|error| ToolError::new(error, &title))?;
    note_change();
    let stored = WorkspaceItemId::parse(id)
        .ok()
        .and_then(|id| scope.store.find_task(&id).ok().flatten());
    Ok(ToolOutput {
        blocks: Vec::new(),
        value: stored.map_or(Value::Null, |task| task_json(&task, true)),
        detail: title,
        count: None,
    })
}

fn apply(
    known: &Tasks,
    arguments: &Map<String, Value>,
    task: &mut LocalTaskInput,
) -> Result<(), ToolError> {
    if let Some(title) = text_change(arguments, "title")? {
        task.title = title
            .ok_or_else(|| ToolError::new("title must not be empty", ""))?
            .to_owned();
    }
    if let Some(notes) = text_change(arguments, "notes")? {
        task.description = notes.map(|notes| notes.replace("\r\n", "\n"));
    }
    if let Some(start) = text_change(arguments, "start")? {
        task.starts_at_ms = start.map(|value| day(value, "start")).transpose()?;
    }
    if let Some(due) = text_change(arguments, "due")? {
        task.due_at_ms = due.map(|value| day(value, "due")).transpose()?;
    }
    if let Some(reminder) = text_change(arguments, "reminder")? {
        let reminder = reminder
            .map(|value| {
                local_time_ms(value).ok_or_else(|| {
                    ToolError::new("reminder is a local time such as 2026-12-31T09:00", "")
                })
            })
            .transpose()?;
        if reminder != task.reminder_at_ms {
            task.reminder_at_ms = reminder;
            task.reminder_dismissed = false;
        }
    }
    if let Some(status) = choice(arguments, "status", &STATUSES)? {
        let completed = task_status_key(TaskStatus::Completed);
        task.completed_at_ms = if status != completed {
            None
        } else if task.status == completed {
            task.completed_at_ms
        } else {
            Some(current_timestamp_ms().map_err(|error| ToolError::new(error, ""))?)
        };
        status.clone_into(&mut task.status);
    }
    if let Some(priority) = choice(arguments, "priority", &PRIORITIES)? {
        priority.clone_into(&mut task.priority);
    }
    match arguments.get("categories") {
        None | Some(Value::Null) => {}
        Some(Value::Array(names)) if names.iter().all(Value::is_string) => {
            task.categories = canonical(known, names.iter().filter_map(Value::as_str));
        }
        Some(_) => return Err(ToolError::new("categories is a list of names", "")),
    }
    if let Some(id) = string_argument(arguments, "list_id") {
        task.collection_id = known.collection_id(id, "")?;
    }
    Ok(())
}

/// `names` spelled like the categories already in use, so a client does not
/// split a topic by writing it differently.
fn canonical<'a>(known: &Tasks, names: impl Iterator<Item = &'a str>) -> Vec<String> {
    let used: HashMap<String, &String> = known
        .tasks
        .iter()
        .rev()
        .flat_map(categories)
        .map(|name| (name.to_lowercase(), name))
        .collect();
    normalized_categories(names)
        .into_iter()
        .map(|name| {
            used.get(&name.to_lowercase())
                .map_or(name, |used| (*used).clone())
        })
        .collect()
}

fn delete_task(
    context: &Context,
    scope: &Scope,
    arguments: &Map<String, Value>,
) -> Result<ToolOutput, ToolError> {
    let known = Tasks::load(scope)?;
    let task = known.task(arguments)?;
    delete_local_task(
        context.database_path.to_string_lossy().into_owned(),
        task.id.to_string(),
    )
    .map_err(|error| ToolError::new(error, &task.title))?;
    note_change();
    Ok(ToolOutput {
        blocks: Vec::new(),
        value: json!({"deleted": task.id.as_str(), "title": task.title}),
        detail: task.title.clone(),
        count: None,
    })
}

#[cfg(test)]
mod tests {
    use maicenta_application::WorkspaceStore;
    use maicenta_domain::WorkspaceItemId;
    use serde_json::{Value, json};

    use super::super::{TaskAccess, tests::Profile};
    use crate::{
        ai_access::{changes, load_log},
        api::workspace::open_profile_store,
    };

    const TASK_TOOLS: [&str; 6] = [
        "list_task_lists",
        "list_tasks",
        "read_task",
        "create_task",
        "update_task",
        "delete_task",
    ];

    fn profile(access: TaskAccess) -> Profile {
        let mut profile = Profile::new(false);
        profile.context.tasks = access;
        profile
    }

    fn create(profile: &Profile, arguments: &Value) -> String {
        let (is_error, task) = profile.call("create_task", arguments);
        assert!(!is_error, "{task}");
        task["id"].as_str().expect("id").to_owned()
    }

    fn titles(profile: &Profile, arguments: &Value) -> Vec<String> {
        let (is_error, listed) = profile.call("list_tasks", arguments);
        assert!(!is_error, "{listed}");
        listed["tasks"]
            .as_array()
            .expect("tasks")
            .iter()
            .map(|task| task["title"].as_str().expect("title").to_owned())
            .collect()
    }

    #[test]
    fn offers_only_the_task_tools_the_user_allowed() {
        for (access, offered) in [
            (TaskAccess::Off, 0),
            (TaskAccess::Read, 3),
            (TaskAccess::Edit, 5),
            (TaskAccess::Delete, 6),
        ] {
            let profile = profile(access);
            let names = profile.tool_names();
            for (index, tool) in TASK_TOOLS.into_iter().enumerate() {
                assert_eq!(names.iter().any(|name| name == tool), index < offered);
                let (_, reply) = profile.call(tool, &json!({}));
                assert_eq!(
                    reply == json!(format!("Unknown tool: {tool}")),
                    index >= offered,
                    "{access:?} {tool} {reply}"
                );
            }
        }
    }

    #[test]
    fn creates_changes_completes_and_deletes_a_task() {
        let profile = profile(TaskAccess::Delete);
        let before = changes();
        let id = create(
            &profile,
            &json!({
                "title": " Belege sortieren ",
                "notes": "Ordner 2026",
                "start": "2026-07-01",
                "due": "2026-07-31",
                "reminder": "2026-07-30T09:15",
                "priority": "high",
                "categories": ["Steuer", " steuer ", "Haus"],
            }),
        );
        assert!(changes() > before);
        let (_, task) = profile.call("read_task", &json!({"task_id": id}));
        assert_eq!(task["title"], "Belege sortieren");
        assert_eq!(task["start"], "2026-07-01");
        assert_eq!(task["due"], "2026-07-31");
        assert!(
            task["reminder"]
                .as_str()
                .expect("reminder")
                .starts_with("2026-07-30T09:15")
        );
        assert_eq!(task["categories"], json!(["Steuer", "Haus"]));
        assert_eq!(task["list_id"], "local");

        let (is_error, task) = profile.call(
            "update_task",
            &json!({"task_id": id, "status": "completed", "due": null, "reminder": null}),
        );
        assert!(!is_error, "{task}");
        assert_eq!(task["status"], "completed");
        assert!(task["completed"].is_string());
        assert!(task["due"].is_null() && task["reminder"].is_null());
        assert_eq!(task["notes"], "Ordner 2026", "left out fields stay");
        assert_eq!(task["categories"], json!(["Steuer", "Haus"]));

        let (_, task) = profile.call(
            "update_task",
            &json!({"task_id": id, "status": "in_progress", "categories": []}),
        );
        assert!(task["completed"].is_null());
        assert_eq!(task["categories"], json!([]));

        let (is_error, _) = profile.call("delete_task", &json!({"task_id": id}));
        assert!(!is_error);
        let store = open_profile_store(&profile.context.database_path).expect("profile");
        assert!(
            store
                .find_task(&WorkspaceItemId::parse(id).expect("id"))
                .expect("query")
                .is_none()
        );
        let log = load_log(&store).expect("log");
        assert!(
            log.iter()
                .any(|entry| entry.tool == "delete_task" && entry.detail == "Belege sortieren")
        );
    }

    #[test]
    fn filters_and_sorts_tasks() {
        let profile = profile(TaskAccess::Edit);
        for (title, due, priority, topics) in [
            ("zz Beta", "2031-03-02", "low", json!(["Zz Haus"])),
            ("zz Alpha", "2031-03-03", "high", json!(["Zz Steuer"])),
            ("zz Gamma", "2031-03-01", "normal", json!([])),
        ] {
            create(
                &profile,
                &json!({"title": title, "due": due, "priority": priority, "categories": topics}),
            );
        }
        for (arguments, expected) in [
            (json!({}), vec!["zz Gamma", "zz Beta", "zz Alpha"]),
            (
                json!({"sort": "title"}),
                vec!["zz Alpha", "zz Beta", "zz Gamma"],
            ),
            (
                json!({"sort": "priority"}),
                vec!["zz Alpha", "zz Gamma", "zz Beta"],
            ),
            (
                json!({"sort": "category"}),
                vec!["zz Beta", "zz Alpha", "zz Gamma"],
            ),
            (json!({"category": "zz haus"}), vec!["zz Beta"]),
            (json!({"category": ""}), vec!["zz Gamma"]),
            (
                json!({"due_from": "2031-03-02", "due_until": "2031-03-02"}),
                vec!["zz Beta"],
            ),
            (json!({"limit": 1, "offset": 1}), vec!["zz Beta"]),
            (json!({"status": "completed"}), vec![]),
        ] {
            let mut arguments = arguments;
            arguments["query"] = json!("zz");
            assert_eq!(titles(&profile, &arguments), expected, "{arguments}");
        }

        // A topic keeps the spelling it is already used with.
        let id = create(
            &profile,
            &json!({"title": "zz Delta", "categories": ["ZZ HAUS"]}),
        );
        let (_, task) = profile.call("read_task", &json!({"task_id": id}));
        assert_eq!(task["categories"], json!(["Zz Haus"]));
        let (_, lists) = profile.call("list_task_lists", &json!({}));
        assert!(
            lists["categories"]
                .as_array()
                .expect("categories")
                .contains(&json!({"name": "Zz Haus", "open": 2, "total": 2}))
        );
        assert_eq!(lists["lists"][0]["id"], "local");
    }

    #[test]
    fn rejects_what_it_cannot_store() {
        let profile = profile(TaskAccess::Edit);
        let id = create(&profile, &json!({"title": "Bleibt"}));
        for arguments in [
            json!({}),
            json!({"title": ""}),
            json!({"due": "morgen"}),
            json!({"reminder": "2026-13-01T09:00"}),
            json!({"status": "done"}),
            json!({"categories": "Haus"}),
            json!({"list_id": "unknown"}),
        ] {
            let mut change = arguments.clone();
            change["task_id"] = json!(id);
            let (is_error, reply) = profile.call("update_task", &change);
            assert!(is_error, "{change} {reply}");
        }
        assert!(profile.call("create_task", &json!({"notes": "x"})).0);
        assert!(profile.call("read_task", &json!({"task_id": "nope"})).0);
        let (_, task) = profile.call("read_task", &json!({"task_id": id}));
        assert_eq!(task["title"], "Bleibt");
    }
}
