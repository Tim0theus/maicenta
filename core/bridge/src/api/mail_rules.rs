//! Mail rules for the app: loading and saving them, running them over new
//! inbox mail after each synchronization, and running them on demand.

use std::{
    collections::HashSet,
    path::{Path, PathBuf},
};

use maicenta_application::{
    MailAccountStore, MailRuleStore, MailStore, MailSyncStore, MessageThreadStore, ReplyKind,
    language::localized,
};
use maicenta_domain::{
    MailAccount, MailRule, MailboxId, MailboxRole, MessageFlag, MessageId, RuleAction,
    RuleCondition, RuleField, RuleMail, TextMatch,
};
use maicenta_mail_connector::OutgoingMessage;
use maicenta_rendering::sanitize_composed_html;
use maicenta_storage::SqliteMailStore;

use super::workspace::{
    current_timestamp_ms, load_remote_message_content, load_stored_outgoing_attachments,
    open_profile_store, send_outgoing_message, validate_outgoing_attachment_set,
};

/// New inbox mail one account runs through its rules per synchronization;
/// the rest waits for the next pass.
const NEW_MAIL_PER_PASS: u32 = 200;

/// Most mails one "run now" looks at.
const RUN_NOW_LIMIT: u32 = 10_000;

/// A mail rule as the app edits it; see [`MailRule`].
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MailRuleDto {
    pub id: String,
    pub name: String,
    pub enabled: bool,
    /// `None` watches every mail account.
    pub account_id: Option<String>,
    pub conditions: Vec<MailRuleConditionDto>,
    pub exceptions: Vec<MailRuleConditionDto>,
    pub actions: Vec<MailRuleActionDto>,
    pub stop_processing: bool,
    pub created_at_ms: i64,
}

/// One condition or exception.
///
/// `kind` is `text`, `attachment`, `to_me`, `only_to_me` or `larger_than`.
/// Text conditions use `field` (`sender`, `recipients`, `subject`, `body`,
/// `subject_or_body`), `matching` (`contains`, `word`, `equals`) and
/// `values`; `larger_than` uses `kilobytes`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MailRuleConditionDto {
    pub kind: String,
    pub field: String,
    pub matching: String,
    pub values: Vec<String>,
    pub kilobytes: u32,
}

/// One action: `move` (to `mailbox_id`), `delete`, `forward` (to
/// `addresses`), `mark_read` or `flag`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MailRuleActionDto {
    pub kind: String,
    pub mailbox_id: String,
    pub addresses: Vec<String>,
}

/// What running rules over a folder did, or would do for a dry run.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct MailRuleRunDto {
    /// Mails at least one rule applied to.
    pub matched: u32,
    /// Mails moved, deleted or marked.
    pub changed: u32,
    pub forwarded: u32,
    pub warnings: Vec<String>,
}

/// Loads the mail rules in the order they run.
///
/// # Errors
///
/// Returns a storage error when the rules cannot be read.
pub fn load_mail_rules(database_path: String) -> Result<Vec<MailRuleDto>, String> {
    Ok(open_profile_store(database_path)?
        .mail_rules()
        .map_err(|error| error.to_string())?
        .into_iter()
        .map(MailRuleDto::from)
        .collect())
}

/// Replaces the complete ordered rule list.
///
/// # Errors
///
/// Returns a description of the first invalid rule or a storage error.
pub fn save_mail_rules(database_path: String, rules: Vec<MailRuleDto>) -> Result<(), String> {
    let rules = rules
        .into_iter()
        .map(MailRule::try_from)
        .collect::<Result<Vec<_>, _>>()?;
    open_profile_store(database_path)?
        .save_mail_rules(&rules)
        .map_err(|error| error.to_string())
}

/// Runs the rules `rule_ids`, enabled or not, over every mail in
/// `mailbox_id`, regardless of when it arrived. A `dry_run` only counts the
/// mails they apply to. Server changes follow with the next synchronization.
///
/// # Errors
///
/// Returns an error when the folder or the rules cannot be read.
pub async fn run_mail_rules_now(
    database_path: String,
    mailbox_id: String,
    rule_ids: Vec<String>,
    dry_run: bool,
) -> Result<MailRuleRunDto, String> {
    let mailbox_id = MailboxId::parse(mailbox_id).map_err(|error| error.to_string())?;
    let store = open_profile_store(&database_path)?;
    let mailbox = mailbox_by_id(&store, &mailbox_id)?;
    let account = store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .into_iter()
        .find(|account| account.id == mailbox.account_id)
        .ok_or_else(|| "mail account not found".to_owned())?;
    let rules = store
        .mail_rules()
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|rule| rule_ids.contains(&rule.id) && rule.watches(account.id.as_str()))
        .collect::<Vec<_>>();
    let message_ids = store
        .mailbox_message_ids(&mailbox_id, RUN_NOW_LIMIT)
        .map_err(|error| error.to_string())?;
    drop(store);
    let runner = RuleRunner::new(Path::new(&database_path), &account, &rules)?;
    let mut run = MailRuleRunDto::default();
    for message_id in &message_ids {
        runner.run(message_id, false, dry_run, &mut run).await?;
    }
    Ok(run)
}

/// Runs the enabled rules over inbox mail of `account` that arrived since
/// the rules were created and that no pass has seen yet.
pub(crate) async fn run_rules_on_new_mail(
    database_path: &str,
    account: &MailAccount,
) -> Result<MailRuleRunDto, String> {
    let mut store = open_profile_store(database_path)?;
    let rules = store
        .mail_rules()
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|rule| rule.enabled && rule.watches(account.id.as_str()))
        .collect::<Vec<_>>();
    let mut run = MailRuleRunDto::default();
    let Some(since) = rules.iter().map(|rule| rule.created_at_ms).min() else {
        return Ok(run);
    };
    let message_ids = store
        .unhandled_inbox_messages(&account.id, since, NEW_MAIL_PER_PASS)
        .map_err(|error| error.to_string())?;
    if message_ids.is_empty() {
        return Ok(run);
    }
    let runner = RuleRunner::new(Path::new(database_path), account, &rules)?;
    for message_id in &message_ids {
        runner.run(message_id, true, false, &mut run).await?;
    }
    // Recorded even when an action failed, so a failing forward is not
    // retried with every synchronization.
    store
        .mark_handled_by_rules(&message_ids)
        .map_err(|error| error.to_string())?;
    Ok(run)
}

/// What the rules that apply to one mail ask for together.
struct Plan {
    /// The first move or delete wins.
    target: Option<MailboxId>,
    mark_read: bool,
    flag: bool,
    forward_to: Vec<String>,
}

struct RuleRunner<'a> {
    database_path: PathBuf,
    account: &'a MailAccount,
    rules: &'a [MailRule],
    own_addresses: HashSet<String>,
    trash: Option<MailboxId>,
    known_mailboxes: HashSet<MailboxId>,
}

impl<'a> RuleRunner<'a> {
    fn new(
        database_path: &Path,
        account: &'a MailAccount,
        rules: &'a [MailRule],
    ) -> Result<Self, String> {
        let mailboxes = open_profile_store(database_path)?
            .list_mailboxes(&account.id)
            .map_err(|error| error.to_string())?;
        Ok(Self {
            database_path: database_path.to_owned(),
            account,
            rules,
            own_addresses: std::iter::once(&account.email)
                .chain(&account.aliases)
                .map(|address| address.address().to_lowercase())
                .collect(),
            trash: mailboxes
                .iter()
                .find(|mailbox| mailbox.role == MailboxRole::Trash)
                .map(|mailbox| mailbox.id.clone()),
            known_mailboxes: mailboxes.into_iter().map(|mailbox| mailbox.id).collect(),
        })
    }

    /// Applies the matching rules to one mail and counts what happened.
    /// `new_mail` limits each rule to mail received since its creation.
    async fn run(
        &self,
        message_id: &MessageId,
        new_mail: bool,
        dry_run: bool,
        run: &mut MailRuleRunDto,
    ) -> Result<(), String> {
        let store = open_profile_store(&self.database_path)?;
        let Ok(summary) = store.message_summary(message_id) else {
            return Ok(());
        };
        if summary.flags.contains(&MessageFlag::Draft) {
            return Ok(());
        }
        let recipients = store
            .message_recipients(message_id)
            .map_err(|error| error.to_string())?;
        let body = store.message_body(message_id).ok();
        drop(store);
        let body_text = body
            .as_ref()
            .and_then(|body| {
                body.plain_text
                    .clone()
                    .filter(|text| !text.trim().is_empty())
                    .or_else(|| body.sanitized_html.as_deref().map(html_to_text))
            })
            .unwrap_or_else(|| summary.preview.clone());
        let mail = RuleMail {
            sender_name: summary.from.display_name().unwrap_or_default(),
            sender_address: summary.from.address(),
            to: split_recipients(&recipients.to),
            cc: split_recipients(&recipients.cc),
            subject: &summary.subject,
            body: &body_text,
            has_attachments: summary.has_attachments,
            size_bytes: summary.size_bytes,
            own_addresses: &self.own_addresses,
        };
        let mut plan = Plan {
            target: None,
            mark_read: false,
            flag: false,
            forward_to: Vec::new(),
        };
        let mut matched = false;
        for rule in self.rules {
            if new_mail && summary.received_at_ms < rule.created_at_ms {
                continue;
            }
            if !rule.applies_to(&mail) {
                continue;
            }
            matched = true;
            self.add_actions(rule, &mut plan, &mut run.warnings);
            if rule.stop_processing {
                break;
            }
        }
        if !matched {
            return Ok(());
        }
        run.matched += 1;
        if dry_run {
            return Ok(());
        }
        // A mail from the account itself is not forwarded, so a rule that
        // forwards to the account's own address cannot loop.
        let own_mail = self
            .own_addresses
            .contains(&mail.sender_address.to_lowercase());
        if !plan.forward_to.is_empty() && !own_mail {
            match self.forward(message_id, &plan.forward_to).await {
                Ok(true) => run.forwarded += 1,
                Ok(false) => {}
                Err(error) => run.warnings.push(localized(
                    format!("Regel: „{}“ nicht weitergeleitet: {error}", summary.subject),
                    format!("Rule: “{}” not forwarded: {error}", summary.subject),
                )),
            }
        }
        let unread = !summary.flags.contains(&MessageFlag::Seen);
        let flagged = summary.flags.contains(&MessageFlag::Flagged);
        let target = plan.target.unwrap_or_else(|| summary.mailbox_id.clone());
        let new_unread = unread && !plan.mark_read;
        let new_flagged = flagged || plan.flag;
        if target != summary.mailbox_id || new_unread != unread || new_flagged != flagged {
            open_profile_store(&self.database_path)?
                .update_message_state(message_id, &target, new_unread, new_flagged)
                .map_err(|error| error.to_string())?;
            run.changed += 1;
        }
        Ok(())
    }

    fn add_actions(&self, rule: &MailRule, plan: &mut Plan, warnings: &mut Vec<String>) {
        for action in &rule.actions {
            match action {
                RuleAction::MoveTo(mailbox) => {
                    let target = MailboxId::parse(mailbox.clone())
                        .ok()
                        .filter(|id| self.known_mailboxes.contains(id));
                    match target {
                        Some(target) => {
                            plan.target.get_or_insert(target);
                        }
                        None => push_once(
                            warnings,
                            localized(
                                format!(
                                    "Regel „{}“: Der Zielordner existiert nicht mehr.",
                                    rule.name
                                ),
                                format!(
                                    "Rule “{}”: the target folder no longer exists.",
                                    rule.name
                                ),
                            ),
                        ),
                    }
                }
                RuleAction::Delete => match &self.trash {
                    Some(trash) => {
                        plan.target.get_or_insert_with(|| trash.clone());
                    }
                    None => push_once(
                        warnings,
                        localized(
                            format!(
                                "Regel „{}“: {} hat keinen Papierkorb.",
                                rule.name, self.account.display_name
                            ),
                            format!(
                                "Rule “{}”: {} has no trash folder.",
                                rule.name, self.account.display_name
                            ),
                        ),
                    ),
                },
                RuleAction::ForwardTo(addresses) => {
                    for address in addresses {
                        let address = address.trim().to_owned();
                        if !plan
                            .forward_to
                            .iter()
                            .any(|known| known.eq_ignore_ascii_case(&address))
                        {
                            plan.forward_to.push(address);
                        }
                    }
                }
                RuleAction::MarkRead => plan.mark_read = true,
                RuleAction::Flag => plan.flag = true,
            }
        }
    }

    /// Forwards one mail with its text and the attachments stored locally.
    /// Returns `false` when the mail no longer exists on the server.
    async fn forward(&self, message_id: &MessageId, to: &[String]) -> Result<bool, String> {
        let complete = open_profile_store(&self.database_path)?
            .remote_message_metadata(message_id)
            .is_ok_and(|metadata| metadata.body_complete);
        if !complete
            && load_remote_message_content(
                self.database_path.to_string_lossy().into_owned(),
                message_id.to_string(),
            )
            .await?
            .is_none()
        {
            return Ok(false);
        }
        let store = open_profile_store(&self.database_path)?;
        let outgoing = forwarded_message(&store, &self.database_path, message_id, to)?;
        drop(store);
        send_outgoing_message(&self.database_path, self.account, &outgoing).await?;
        // The forward is out; a failed mark must not report it as failed.
        if let Ok(mut store) = open_profile_store(&self.database_path) {
            let _ = store.mark_replied(message_id, ReplyKind::Forward);
        }
        Ok(true)
    }
}

fn push_once(warnings: &mut Vec<String>, warning: String) {
    if !warnings.contains(&warning) {
        warnings.push(warning);
    }
}

fn mailbox_by_id(
    store: &SqliteMailStore,
    mailbox_id: &MailboxId,
) -> Result<maicenta_domain::Mailbox, String> {
    store
        .list_mail_accounts()
        .map_err(|error| error.to_string())?
        .iter()
        .find_map(|account| {
            store
                .list_mailboxes(&account.id)
                .ok()?
                .into_iter()
                .find(|mailbox| &mailbox.id == mailbox_id)
        })
        .ok_or_else(|| "folder not found".to_owned())
}

/// Builds the forward of a stored mail: a header block with sender,
/// recipients and subject above the original text, with the attachments
/// that are stored locally and fit the sending limit.
fn forwarded_message(
    store: &SqliteMailStore,
    database_path: &Path,
    message_id: &MessageId,
    to: &[String],
) -> Result<OutgoingMessage, String> {
    let summary = store
        .message_summary(message_id)
        .map_err(|error| error.to_string())?;
    let recipients = store
        .message_recipients(message_id)
        .map_err(|error| error.to_string())?;
    let body = store
        .message_body(message_id)
        .map_err(|error| error.to_string())?;
    let sender = match summary.from.display_name() {
        Some(name) if !name.trim().is_empty() => {
            format!("{name} <{}>", summary.from.address())
        }
        _ => summary.from.address().to_owned(),
    };
    let mut header = vec![
        (localized("Von", "From"), sender),
        (localized("An", "To"), recipients.to.clone()),
    ];
    if !recipients.cc.trim().is_empty() {
        header.push(("Cc", recipients.cc.clone()));
    }
    header.push((localized("Betreff", "Subject"), summary.subject.clone()));
    let title = localized(
        "--- Ursprüngliche Nachricht ---",
        "--- Original Message ---",
    );
    let plain_header = header
        .iter()
        .map(|(label, value)| format!("{label}: {value}"))
        .collect::<Vec<_>>()
        .join("\n");
    let html_header = header
        .iter()
        .map(|(label, value)| format!("<b>{label}:</b> {}", escape_html(value)))
        .collect::<Vec<_>>()
        .join("<br>");
    let plain_original = body
        .plain_text
        .clone()
        .filter(|text| !text.trim().is_empty())
        .or_else(|| body.sanitized_html.as_deref().map(html_to_text))
        .unwrap_or_else(|| summary.preview.clone());
    let html_original = body.sanitized_html.clone().unwrap_or_else(|| {
        format!(
            "<div style=\"white-space:pre-wrap\">{}</div>",
            escape_html(&plain_original)
        )
    });
    let html = format!(
        "<div style=\"font-family:Arial;font-size:14px;line-height:1.55\"><p>{title}<br>{html_header}</p></div>{html_original}"
    );
    let attachment_ids = store
        .list_attachments(message_id)
        .map_err(|error| error.to_string())?
        .into_iter()
        .filter(|attachment| attachment.object_key.is_some())
        .map(|attachment| attachment.id.to_string())
        .collect::<Vec<_>>();
    let attachments = load_stored_outgoing_attachments(store, database_path, &attachment_ids)
        .ok()
        .filter(|attachments| validate_outgoing_attachment_set(attachments).is_ok())
        .unwrap_or_default();
    Ok(OutgoingMessage {
        from_address: None,
        to: to.to_vec(),
        cc: Vec::new(),
        bcc: Vec::new(),
        subject: forward_subject(&summary.subject),
        plain_text: format!("{title}\n{plain_header}\n\n{plain_original}"),
        sanitized_html: sanitize_composed_html(&html),
        attachments,
        high_importance: false,
        in_reply_to: None,
        references: store
            .message_threading(message_id)
            .map_err(|error| error.to_string())?
            .unwrap_or_default()
            .references_for_reply(),
    })
}

fn forward_subject(subject: &str) -> String {
    let trimmed = subject.trim();
    let lower = trimmed.to_lowercase();
    if ["fwd:", "fw:", "wg:"]
        .iter()
        .any(|prefix| lower.starts_with(prefix))
    {
        trimmed.to_owned()
    } else {
        format!("Fwd: {trimmed}")
    }
}

/// Splits a stored recipient list such as `"Doe, Jane" <jane@x>, bob@y` at
/// commas and semicolons outside quotes and angle brackets.
fn split_recipients(list: &str) -> Vec<&str> {
    let mut entries = Vec::new();
    let (mut start, mut quoted, mut angle) = (0, false, false);
    for (index, character) in list.char_indices() {
        match character {
            '"' => quoted = !quoted,
            '<' if !quoted => angle = true,
            '>' if !quoted => angle = false,
            ',' | ';' if !quoted && !angle => {
                entries.push(&list[start..index]);
                start = index + 1;
            }
            _ => {}
        }
    }
    entries.push(&list[start..]);
    entries
        .into_iter()
        .map(str::trim)
        .filter(|entry| !entry.is_empty())
        .collect()
}

/// Readable text of sanitized HTML for matching: tags dropped, line breaks
/// kept, common entities decoded.
pub(crate) fn html_to_text(html: &str) -> String {
    let mut text = String::with_capacity(html.len());
    let mut rest = html;
    while let Some(start) = rest.find('<') {
        text.push_str(&rest[..start]);
        let Some(end) = rest[start..].find('>') else {
            rest = "";
            break;
        };
        let tag = rest[start + 1..start + end].trim_start_matches('/');
        let name = tag
            .split(|c: char| c.is_whitespace() || c == '/')
            .next()
            .unwrap_or_default()
            .to_ascii_lowercase();
        if matches!(
            name.as_str(),
            "br" | "p" | "div" | "li" | "tr" | "h1" | "h2" | "h3" | "blockquote"
        ) {
            text.push('\n');
        } else if matches!(name.as_str(), "td" | "th") {
            text.push(' ');
        }
        rest = &rest[start + end + 1..];
    }
    text.push_str(rest);
    text.replace("&nbsp;", " ")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&#39;", "'")
        .replace("&amp;", "&")
}

fn escape_html(text: &str) -> String {
    text.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
}

impl From<MailRule> for MailRuleDto {
    fn from(rule: MailRule) -> Self {
        Self {
            id: rule.id,
            name: rule.name,
            enabled: rule.enabled,
            account_id: rule.account_id,
            conditions: rule.conditions.into_iter().map(condition_dto).collect(),
            exceptions: rule.exceptions.into_iter().map(condition_dto).collect(),
            actions: rule
                .actions
                .into_iter()
                .map(|action| {
                    let (kind, mailbox_id, addresses) = match action {
                        RuleAction::MoveTo(mailbox) => ("move", mailbox, Vec::new()),
                        RuleAction::Delete => ("delete", String::new(), Vec::new()),
                        RuleAction::ForwardTo(addresses) => ("forward", String::new(), addresses),
                        RuleAction::MarkRead => ("mark_read", String::new(), Vec::new()),
                        RuleAction::Flag => ("flag", String::new(), Vec::new()),
                    };
                    MailRuleActionDto {
                        kind: kind.into(),
                        mailbox_id,
                        addresses,
                    }
                })
                .collect(),
            stop_processing: rule.stop_processing,
            created_at_ms: rule.created_at_ms,
        }
    }
}

fn condition_dto(condition: RuleCondition) -> MailRuleConditionDto {
    let mut dto = MailRuleConditionDto {
        kind: String::new(),
        field: String::new(),
        matching: String::new(),
        values: Vec::new(),
        kilobytes: 0,
    };
    match condition {
        RuleCondition::Text {
            field,
            matching,
            values,
        } => {
            dto.kind = "text".into();
            dto.field = match field {
                RuleField::Sender => "sender",
                RuleField::Recipients => "recipients",
                RuleField::Subject => "subject",
                RuleField::Body => "body",
                RuleField::SubjectOrBody => "subject_or_body",
            }
            .into();
            dto.matching = match matching {
                TextMatch::Contains => "contains",
                TextMatch::Word => "word",
                TextMatch::Equals => "equals",
            }
            .into();
            dto.values = values;
        }
        RuleCondition::HasAttachment => dto.kind = "attachment".into(),
        RuleCondition::SentToMe => dto.kind = "to_me".into(),
        RuleCondition::SentOnlyToMe => dto.kind = "only_to_me".into(),
        RuleCondition::LargerThanKb(kilobytes) => {
            dto.kind = "larger_than".into();
            dto.kilobytes = kilobytes;
        }
    }
    dto
}

impl TryFrom<MailRuleDto> for MailRule {
    type Error = String;

    fn try_from(dto: MailRuleDto) -> Result<Self, String> {
        let conditions = |items: Vec<MailRuleConditionDto>| {
            items
                .into_iter()
                .map(condition_from_dto)
                .collect::<Result<Vec<_>, String>>()
        };
        Ok(Self {
            id: dto.id,
            name: dto.name,
            enabled: dto.enabled,
            account_id: dto.account_id.filter(|id| !id.is_empty()),
            conditions: conditions(dto.conditions)?,
            exceptions: conditions(dto.exceptions)?,
            actions: dto
                .actions
                .into_iter()
                .map(|action| {
                    Ok(match action.kind.as_str() {
                        "move" => RuleAction::MoveTo(action.mailbox_id),
                        "delete" => RuleAction::Delete,
                        "forward" => RuleAction::ForwardTo(action.addresses),
                        "mark_read" => RuleAction::MarkRead,
                        "flag" => RuleAction::Flag,
                        other => return Err(format!("unknown rule action {other}")),
                    })
                })
                .collect::<Result<Vec<_>, String>>()?,
            stop_processing: dto.stop_processing,
            created_at_ms: if dto.created_at_ms > 0 {
                dto.created_at_ms
            } else {
                current_timestamp_ms()?
            },
        })
    }
}

fn condition_from_dto(dto: MailRuleConditionDto) -> Result<RuleCondition, String> {
    Ok(match dto.kind.as_str() {
        "text" => RuleCondition::Text {
            field: match dto.field.as_str() {
                "sender" => RuleField::Sender,
                "recipients" => RuleField::Recipients,
                "subject" => RuleField::Subject,
                "body" => RuleField::Body,
                "subject_or_body" => RuleField::SubjectOrBody,
                other => return Err(format!("unknown rule field {other}")),
            },
            matching: match dto.matching.as_str() {
                "contains" => TextMatch::Contains,
                "word" => TextMatch::Word,
                "equals" => TextMatch::Equals,
                other => return Err(format!("unknown rule match {other}")),
            },
            values: dto.values,
        },
        "attachment" => RuleCondition::HasAttachment,
        "to_me" => RuleCondition::SentToMe,
        "only_to_me" => RuleCondition::SentOnlyToMe,
        "larger_than" => RuleCondition::LargerThanKb(dto.kilobytes),
        other => return Err(format!("unknown rule condition {other}")),
    })
}

#[cfg(test)]
mod tests {
    use maicenta_domain::{
        AccountId, MailAddress, MailProvider, Mailbox, MessageBody, MessageSummary,
        TransportSecurity,
    };

    use super::*;

    fn temporary_database_path() -> PathBuf {
        use std::sync::atomic::{AtomicU32, Ordering};
        static NEXT: AtomicU32 = AtomicU32::new(0);
        std::env::temp_dir().join(format!(
            "maicenta-rules-{}-{}-{}.sqlite",
            std::process::id(),
            current_timestamp_ms().expect("clock"),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ))
    }

    fn block_on<T>(future: impl Future<Output = T>) -> T {
        tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("runtime")
            .block_on(future)
    }

    fn mailbox(id: &str, role: MailboxRole) -> Mailbox {
        Mailbox {
            id: MailboxId::parse(id).expect("id"),
            account_id: AccountId::parse("account.work").expect("id"),
            display_name: id.into(),
            remote_name: None,
            role,
            unread_count: 0,
            total_count: 0,
        }
    }

    fn message(id: &str, subject: &str, received_at_ms: i64) -> MessageSummary {
        MessageSummary {
            id: MessageId::parse(id).expect("id"),
            account_id: AccountId::parse("account.work").expect("id"),
            mailbox_id: MailboxId::parse("work.inbox").expect("id"),
            from: MailAddress::new("billing@stadtwerke.example", Some("Stadtwerke".into()))
                .expect("address"),
            subject: subject.into(),
            preview: "Vorschau".into(),
            received_at_ms,
            flags: Vec::new(),
            has_attachments: false,
            size_bytes: None,
        }
    }

    #[test]
    fn runs_rules_over_new_inbox_mail_once() {
        let path = temporary_database_path();
        let database = path.to_string_lossy().into_owned();
        super::super::workspace::open_workspace(database.clone()).expect("profile");
        let account = MailAccount {
            id: AccountId::parse("account.work").expect("id"),
            provider: MailProvider::ImapSmtp,
            display_name: "Arbeit".into(),
            email: MailAddress::new("user@example.org", None).expect("address"),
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
        };
        let mut store = open_profile_store(&path).expect("store");
        store.save_mail_account(&account).expect("account");
        store
            .save_mailboxes(&[
                mailbox("work.inbox", MailboxRole::Inbox),
                mailbox("work.invoices", MailboxRole::Custom),
                mailbox("work.trash", MailboxRole::Trash),
            ])
            .expect("mailboxes");
        for summary in [
            message("old", "Rechnung Januar", 1_000),
            message("invoice", "Ihre Rechnung", 5_000),
            message("reminder", "Mahnung zur Rechnung", 6_000),
            message("other", "Hallo", 7_000),
        ] {
            let body = MessageBody {
                message_id: summary.id.clone(),
                plain_text: Some("Text".into()),
                sanitized_html: None,
            };
            store.save_message(&summary, &body).expect("message");
        }
        let rules = vec![
            MailRule {
                id: "rule.invoices".into(),
                name: "Rechnungen".into(),
                enabled: true,
                account_id: Some("account.work".into()),
                conditions: vec![RuleCondition::Text {
                    field: RuleField::Subject,
                    matching: TextMatch::Word,
                    values: vec!["rechnung".into()],
                }],
                exceptions: vec![RuleCondition::Text {
                    field: RuleField::Subject,
                    matching: TextMatch::Contains,
                    values: vec!["mahnung".into()],
                }],
                actions: vec![
                    RuleAction::MoveTo("work.invoices".into()),
                    RuleAction::MarkRead,
                ],
                stop_processing: true,
                created_at_ms: 2_000,
            },
            MailRule {
                id: "rule.reminders".into(),
                name: "Mahnungen".into(),
                enabled: true,
                account_id: None,
                conditions: vec![RuleCondition::Text {
                    field: RuleField::Sender,
                    matching: TextMatch::Contains,
                    values: vec!["stadtwerke".into()],
                }],
                exceptions: Vec::new(),
                actions: vec![RuleAction::Flag],
                stop_processing: false,
                created_at_ms: 2_000,
            },
        ];
        store.save_mail_rules(&rules).expect("rules");
        drop(store);

        let run = block_on(run_rules_on_new_mail(&database, &account)).expect("run");
        assert_eq!(
            (run.matched, run.changed, run.forwarded),
            (3, 3, 0),
            "invoice moved and read, reminder and other flagged; old mail predates the rules"
        );
        assert_eq!(run.warnings, Vec::<String>::new());
        let store = open_profile_store(&path).expect("store");
        let state = |id: &str| {
            let summary = store
                .message_summary(&MessageId::parse(id).expect("id"))
                .expect("summary");
            (
                summary.mailbox_id.as_str().to_owned(),
                summary.flags.contains(&MessageFlag::Seen),
                summary.flags.contains(&MessageFlag::Flagged),
            )
        };
        assert_eq!(state("invoice"), ("work.invoices".into(), true, false));
        assert_eq!(state("reminder"), ("work.inbox".into(), false, true));
        assert_eq!(state("old"), ("work.inbox".into(), false, false));

        let again = block_on(run_rules_on_new_mail(&database, &account)).expect("run again");
        assert_eq!(
            again,
            MailRuleRunDto::default(),
            "handled mail is not run twice"
        );

        let preview = block_on(run_mail_rules_now(
            database.clone(),
            "work.inbox".into(),
            vec!["rule.invoices".into()],
            true,
        ))
        .expect("dry run");
        assert_eq!(
            (preview.matched, preview.changed),
            (1, 0),
            "only the old invoice"
        );
        let applied = block_on(run_mail_rules_now(
            database,
            "work.inbox".into(),
            vec!["rule.invoices".into()],
            false,
        ))
        .expect("run now");
        assert_eq!((applied.matched, applied.changed), (1, 1));
        assert_eq!(state("old"), ("work.invoices".into(), true, false));
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn splits_recipient_lists_outside_quotes() {
        assert_eq!(
            split_recipients("\"Doe, Jane\" <jane@example.org>, bob@example.org; <c@d.example>"),
            vec![
                "\"Doe, Jane\" <jane@example.org>",
                "bob@example.org",
                "<c@d.example>"
            ]
        );
        assert_eq!(split_recipients(" "), Vec::<&str>::new());
    }

    #[test]
    fn reads_text_out_of_html() {
        assert_eq!(
            html_to_text("<p>Hallo&nbsp;Welt</p><div>A &amp; B<br>C</div>"),
            "\nHallo Welt\n\nA & B\nC\n"
        );
    }

    #[test]
    fn prefixes_forward_subjects_once() {
        assert_eq!(forward_subject("Rechnung"), "Fwd: Rechnung");
        assert_eq!(forward_subject("WG: Rechnung"), "WG: Rechnung");
        assert_eq!(forward_subject("fwd: Rechnung"), "fwd: Rechnung");
    }

    #[test]
    fn converts_rules_both_ways() {
        let dto = MailRuleDto {
            id: "rule.1".into(),
            name: "Newsletter".into(),
            enabled: true,
            account_id: Some("account.work".into()),
            conditions: vec![MailRuleConditionDto {
                kind: "text".into(),
                field: "subject_or_body".into(),
                matching: "word".into(),
                values: vec!["Newsletter".into()],
                kilobytes: 0,
            }],
            exceptions: vec![MailRuleConditionDto {
                kind: "larger_than".into(),
                field: String::new(),
                matching: String::new(),
                values: Vec::new(),
                kilobytes: 100,
            }],
            actions: vec![
                MailRuleActionDto {
                    kind: "move".into(),
                    mailbox_id: "work.news".into(),
                    addresses: Vec::new(),
                },
                MailRuleActionDto {
                    kind: "forward".into(),
                    mailbox_id: String::new(),
                    addresses: vec!["a@b.example".into()],
                },
            ],
            stop_processing: true,
            created_at_ms: 42,
        };
        let rule = MailRule::try_from(dto.clone()).expect("valid rule");
        assert_eq!(MailRuleDto::from(rule), dto);

        let mut unknown = dto;
        unknown.actions[0].kind = "explode".into();
        assert!(MailRule::try_from(unknown).is_err());
    }
}
