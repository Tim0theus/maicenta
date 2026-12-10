//! Mail rules as ordered rows with one row per condition, exception or action.
use maicenta_application::{ApplicationError, MailRuleStore};
use maicenta_domain::{
    AccountId, MailRule, MailboxId, MessageId, RuleAction, RuleCondition, RuleField, TextMatch,
    validate_rules,
};
use rusqlite::params;

use super::{SqliteMailStore, invalid_data, storage_error};

/// Creates the rule tables (schema version 27).
pub(super) const MIGRATION_V27: &str = "
    CREATE TABLE IF NOT EXISTS mail_rules (
        id TEXT PRIMARY KEY NOT NULL,
        position INTEGER NOT NULL,
        name TEXT NOT NULL,
        enabled INTEGER NOT NULL CHECK (enabled IN (0, 1)),
        account_id TEXT REFERENCES mail_accounts(id) ON DELETE CASCADE,
        stop_processing INTEGER NOT NULL CHECK (stop_processing IN (0, 1)),
        created_at_ms INTEGER NOT NULL
    ) STRICT;
    CREATE TABLE IF NOT EXISTS mail_rule_parts (
        rule_id TEXT NOT NULL REFERENCES mail_rules(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        part TEXT NOT NULL CHECK (part IN ('condition', 'exception', 'action')),
        kind TEXT NOT NULL,
        field TEXT,
        matching TEXT,
        value TEXT NOT NULL DEFAULT '',
        PRIMARY KEY (rule_id, position)
    ) STRICT;
    CREATE TABLE IF NOT EXISTS mail_rule_handled (
        message_id TEXT PRIMARY KEY NOT NULL REFERENCES messages(id) ON DELETE CASCADE
    ) STRICT;
    PRAGMA user_version = 27;
";

/// One stored row: part, kind, field, matching and value.
type PartRow = (
    &'static str,
    &'static str,
    Option<&'static str>,
    Option<&'static str>,
    String,
);

fn condition_row(part: &'static str, condition: &RuleCondition) -> PartRow {
    match condition {
        RuleCondition::Text {
            field,
            matching,
            values,
        } => (
            part,
            "text",
            Some(field_name(*field)),
            Some(match_name(*matching)),
            join_values(values),
        ),
        RuleCondition::HasAttachment => (part, "attachment", None, None, String::new()),
        RuleCondition::SentToMe => (part, "to_me", None, None, String::new()),
        RuleCondition::SentOnlyToMe => (part, "only_to_me", None, None, String::new()),
        RuleCondition::LargerThanKb(kilobytes) => {
            (part, "larger_than", None, None, kilobytes.to_string())
        }
    }
}

fn action_row(action: &RuleAction) -> PartRow {
    match action {
        RuleAction::MoveTo(mailbox) => ("action", "move", None, None, mailbox.clone()),
        RuleAction::Delete => ("action", "delete", None, None, String::new()),
        RuleAction::ForwardTo(addresses) => {
            ("action", "forward", None, None, join_values(addresses))
        }
        RuleAction::MarkRead => ("action", "mark_read", None, None, String::new()),
        RuleAction::Flag => ("action", "flag", None, None, String::new()),
    }
}

/// Values hold no control characters (see [`MailRule::validate`]), so a line
/// break separates them safely.
fn join_values(values: &[String]) -> String {
    values
        .iter()
        .map(|value| value.trim())
        .collect::<Vec<_>>()
        .join("\n")
}

fn split_values(value: &str) -> Vec<String> {
    value
        .split('\n')
        .filter(|value| !value.is_empty())
        .map(str::to_owned)
        .collect()
}

const fn field_name(field: RuleField) -> &'static str {
    match field {
        RuleField::Sender => "sender",
        RuleField::Recipients => "recipients",
        RuleField::Subject => "subject",
        RuleField::Body => "body",
        RuleField::SubjectOrBody => "subject_or_body",
    }
}

fn parse_field(name: Option<&str>) -> Result<RuleField, ApplicationError> {
    Ok(match name {
        Some("sender") => RuleField::Sender,
        Some("recipients") => RuleField::Recipients,
        Some("subject") => RuleField::Subject,
        Some("body") => RuleField::Body,
        Some("subject_or_body") => RuleField::SubjectOrBody,
        _ => return Err(invalid_data("stored rule field is unknown")),
    })
}

const fn match_name(matching: TextMatch) -> &'static str {
    match matching {
        TextMatch::Contains => "contains",
        TextMatch::Word => "word",
        TextMatch::Equals => "equals",
    }
}

fn parse_match(name: Option<&str>) -> Result<TextMatch, ApplicationError> {
    Ok(match name {
        Some("contains") => TextMatch::Contains,
        Some("word") => TextMatch::Word,
        Some("equals") => TextMatch::Equals,
        _ => return Err(invalid_data("stored rule match is unknown")),
    })
}

fn parse_condition(
    kind: &str,
    field: Option<&str>,
    matching: Option<&str>,
    value: &str,
) -> Result<RuleCondition, ApplicationError> {
    Ok(match kind {
        "text" => RuleCondition::Text {
            field: parse_field(field)?,
            matching: parse_match(matching)?,
            values: split_values(value),
        },
        "attachment" => RuleCondition::HasAttachment,
        "to_me" => RuleCondition::SentToMe,
        "only_to_me" => RuleCondition::SentOnlyToMe,
        "larger_than" => RuleCondition::LargerThanKb(
            value
                .parse()
                .map_err(|_| invalid_data("stored rule size is invalid"))?,
        ),
        _ => return Err(invalid_data("stored rule condition is unknown")),
    })
}

fn parse_action(kind: &str, value: &str) -> Result<RuleAction, ApplicationError> {
    Ok(match kind {
        "move" => RuleAction::MoveTo(value.to_owned()),
        "delete" => RuleAction::Delete,
        "forward" => RuleAction::ForwardTo(split_values(value)),
        "mark_read" => RuleAction::MarkRead,
        "flag" => RuleAction::Flag,
        _ => return Err(invalid_data("stored rule action is unknown")),
    })
}

impl MailRuleStore for SqliteMailStore {
    fn mail_rules(&self) -> Result<Vec<MailRule>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id, name, enabled, account_id, stop_processing, created_at_ms
                 FROM mail_rules ORDER BY position",
            )
            .map_err(storage_error)?;
        let mut rules = statement
            .query_map([], |row| {
                Ok(MailRule {
                    id: row.get(0)?,
                    name: row.get(1)?,
                    enabled: row.get(2)?,
                    account_id: row.get(3)?,
                    conditions: Vec::new(),
                    exceptions: Vec::new(),
                    actions: Vec::new(),
                    stop_processing: row.get(4)?,
                    created_at_ms: row.get(5)?,
                })
            })
            .map_err(storage_error)?
            .collect::<Result<Vec<_>, _>>()
            .map_err(storage_error)?;
        let mut parts = connection
            .prepare(
                "SELECT part, kind, field, matching, value FROM mail_rule_parts
                 WHERE rule_id = ?1 ORDER BY position",
            )
            .map_err(storage_error)?;
        for rule in &mut rules {
            let rows = parts
                .query_map([rule.id.as_str()], |row| {
                    Ok((
                        row.get::<_, String>(0)?,
                        row.get::<_, String>(1)?,
                        row.get::<_, Option<String>>(2)?,
                        row.get::<_, Option<String>>(3)?,
                        row.get::<_, String>(4)?,
                    ))
                })
                .map_err(storage_error)?
                .collect::<Result<Vec<_>, _>>()
                .map_err(storage_error)?;
            for (part, kind, field, matching, value) in rows {
                match part.as_str() {
                    "action" => rule.actions.push(parse_action(&kind, &value)?),
                    "condition" | "exception" => {
                        let condition =
                            parse_condition(&kind, field.as_deref(), matching.as_deref(), &value)?;
                        if part == "condition" {
                            rule.conditions.push(condition);
                        } else {
                            rule.exceptions.push(condition);
                        }
                    }
                    _ => return Err(invalid_data("stored rule part is unknown")),
                }
            }
        }
        Ok(rules)
    }

    fn save_mail_rules(&mut self, rules: &[MailRule]) -> Result<(), ApplicationError> {
        validate_rules(rules).map_err(ApplicationError::Storage)?;
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        transaction
            .execute("DELETE FROM mail_rules", [])
            .map_err(storage_error)?;
        for (position, rule) in rules.iter().enumerate() {
            transaction
                .execute(
                    "INSERT INTO mail_rules (
                        id, position, name, enabled, account_id, stop_processing,
                        created_at_ms
                    ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)",
                    params![
                        rule.id,
                        i64::try_from(position).map_err(storage_error)?,
                        rule.name.trim(),
                        rule.enabled,
                        rule.account_id,
                        rule.stop_processing,
                        rule.created_at_ms,
                    ],
                )
                .map_err(storage_error)?;
            let rows = rule
                .conditions
                .iter()
                .map(|condition| condition_row("condition", condition))
                .chain(
                    rule.exceptions
                        .iter()
                        .map(|exception| condition_row("exception", exception)),
                )
                .chain(rule.actions.iter().map(action_row));
            for (position, (part, kind, field, matching, value)) in rows.enumerate() {
                transaction
                    .execute(
                        "INSERT INTO mail_rule_parts (
                            rule_id, position, part, kind, field, matching, value
                        ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)",
                        params![
                            rule.id,
                            i64::try_from(position).map_err(storage_error)?,
                            part,
                            kind,
                            field,
                            matching,
                            value,
                        ],
                    )
                    .map_err(storage_error)?;
            }
        }
        transaction.commit().map_err(storage_error)
    }

    fn unhandled_inbox_messages(
        &self,
        account_id: &AccountId,
        since_ms: i64,
        limit: u32,
    ) -> Result<Vec<MessageId>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT messages.id FROM messages
                 JOIN mailboxes ON mailboxes.id = messages.mailbox_id
                 WHERE messages.account_id = ?1
                   AND mailboxes.role = 'inbox'
                   AND messages.received_at_ms >= ?2
                   AND NOT EXISTS (
                       SELECT 1 FROM mail_rule_handled
                       WHERE mail_rule_handled.message_id = messages.id
                   )
                 ORDER BY messages.received_at_ms, messages.id
                 LIMIT ?3",
            )
            .map_err(storage_error)?;
        collect_ids(
            statement
                .query_map(params![account_id.as_str(), since_ms, limit], |row| {
                    row.get::<_, String>(0)
                })
                .map_err(storage_error)?,
        )
    }

    fn mark_handled_by_rules(&mut self, message_ids: &[MessageId]) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        {
            let mut statement = transaction
                .prepare_cached(
                    "INSERT OR IGNORE INTO mail_rule_handled (message_id)
                     SELECT id FROM messages WHERE id = ?1",
                )
                .map_err(storage_error)?;
            for message_id in message_ids {
                statement
                    .execute([message_id.as_str()])
                    .map_err(storage_error)?;
            }
        }
        transaction.commit().map_err(storage_error)
    }

    fn mailbox_message_ids(
        &self,
        mailbox_id: &MailboxId,
        limit: u32,
    ) -> Result<Vec<MessageId>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT id FROM messages WHERE mailbox_id = ?1
                 ORDER BY received_at_ms DESC, id LIMIT ?2",
            )
            .map_err(storage_error)?;
        collect_ids(
            statement
                .query_map(params![mailbox_id.as_str(), limit], |row| {
                    row.get::<_, String>(0)
                })
                .map_err(storage_error)?,
        )
    }
}

fn collect_ids(
    rows: impl Iterator<Item = rusqlite::Result<String>>,
) -> Result<Vec<MessageId>, ApplicationError> {
    rows.map(|row| MessageId::parse(row.map_err(storage_error)?).map_err(invalid_data))
        .collect()
}
