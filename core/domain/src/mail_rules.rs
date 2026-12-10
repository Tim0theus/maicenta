//! Mail rules: conditions, exceptions and actions for arriving mail, in the
//! manner of a desktop mail client's rules wizard.
//!
//! A rule applies when every condition matches and no exception does. One
//! condition with several values matches when any value does, so "subject
//! contains `invoice` or `receipt`" is a single condition.

use std::collections::HashSet;

/// Part of a mail a text condition looks at.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum RuleField {
    /// Sender name and address.
    Sender,
    /// Names and addresses in To and Cc.
    Recipients,
    Subject,
    /// The message text.
    Body,
    /// Subject or message text.
    SubjectOrBody,
}

/// How a text condition compares its values.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum TextMatch {
    /// The value appears anywhere, also inside longer words.
    Contains,
    /// The value appears as a whole word or phrase.
    Word,
    /// The field equals the value; for recipients, any one of them does.
    Equals,
}

/// One test of a mail; see the module documentation for how they combine.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum RuleCondition {
    Text {
        field: RuleField,
        matching: TextMatch,
        /// Matches when any of the values does; case is ignored.
        values: Vec<String>,
    },
    HasAttachment,
    /// One of the account's addresses is in To or Cc.
    SentToMe,
    /// One of the account's addresses is the only recipient.
    SentOnlyToMe,
    /// Larger than this many kilobytes on the server.
    LargerThanKb(u32),
}

/// What a rule does with a matching mail.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum RuleAction {
    /// Moves the mail into a folder of the rule's account.
    MoveTo(String),
    /// Moves the mail into the account's trash.
    Delete,
    /// Forwards the mail to these addresses.
    ForwardTo(Vec<String>),
    MarkRead,
    Flag,
}

/// A user-defined rule.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MailRule {
    pub id: String,
    pub name: String,
    pub enabled: bool,
    /// The mail account the rule watches; `None` watches every account.
    pub account_id: Option<String>,
    pub conditions: Vec<RuleCondition>,
    pub exceptions: Vec<RuleCondition>,
    pub actions: Vec<RuleAction>,
    /// Skips the rules after this one for a mail it applied to.
    pub stop_processing: bool,
    /// When the rule was created; new mail received since then runs through
    /// it automatically, older mail only when the user runs it.
    pub created_at_ms: i64,
}

/// The facts about one mail that rules look at.
#[derive(Clone, Debug)]
pub struct RuleMail<'a> {
    pub sender_name: &'a str,
    pub sender_address: &'a str,
    /// To and Cc entries as stored, such as `Name <address>`.
    pub to: Vec<&'a str>,
    pub cc: Vec<&'a str>,
    pub subject: &'a str,
    /// Readable message text; the preview when the text is not loaded.
    pub body: &'a str,
    pub has_attachments: bool,
    pub size_bytes: Option<u64>,
    /// Lowercase addresses of the receiving account and its aliases.
    pub own_addresses: &'a HashSet<String>,
}

impl MailRule {
    /// Most rules a profile may hold.
    pub const MAX_RULES: usize = 200;
    /// Most conditions, exceptions or actions in one rule.
    pub const MAX_PARTS: usize = 30;
    /// Most values in one condition or forward action.
    pub const MAX_VALUES: usize = 100;
    /// Longest rule name in characters.
    pub const MAX_NAME_CHARS: usize = 120;
    /// Longest single value in characters.
    pub const MAX_VALUE_CHARS: usize = 500;

    /// Whether the rule watches mail of `account_id`.
    #[must_use]
    pub fn watches(&self, account_id: &str) -> bool {
        self.account_id.as_deref().is_none_or(|id| id == account_id)
    }

    /// Whether `mail` meets every condition and none of the exceptions.
    #[must_use]
    pub fn applies_to(&self, mail: &RuleMail<'_>) -> bool {
        self.conditions
            .iter()
            .all(|condition| condition.matches(mail))
            && !self
                .exceptions
                .iter()
                .any(|exception| exception.matches(mail))
    }

    /// Checks the rule's fields.
    ///
    /// # Errors
    ///
    /// Returns a description of the first invalid field.
    pub fn validate(&self) -> Result<(), String> {
        if self.id.is_empty()
            || self.id.len() > 64
            || !self
                .id
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '_' | '-'))
        {
            return Err("rule id must be 1-64 letters, digits, '.', '_' or '-'".into());
        }
        let name = self.name.trim();
        if name.is_empty()
            || name.chars().count() > Self::MAX_NAME_CHARS
            || name.chars().any(char::is_control)
        {
            return Err(format!(
                "rule name must have 1-{} characters",
                Self::MAX_NAME_CHARS
            ));
        }
        if self.conditions.len() > Self::MAX_PARTS
            || self.exceptions.len() > Self::MAX_PARTS
            || self.actions.len() > Self::MAX_PARTS
        {
            return Err("rule has too many parts".into());
        }
        if self.actions.is_empty() {
            return Err("rule needs at least one action".into());
        }
        for condition in self.conditions.iter().chain(&self.exceptions) {
            if let RuleCondition::Text { values, .. } = condition {
                validate_values(values)?;
            }
        }
        for action in &self.actions {
            match action {
                RuleAction::MoveTo(mailbox) => {
                    if self.account_id.is_none() {
                        return Err("moving mail needs a rule for one account".into());
                    }
                    if mailbox.is_empty() || mailbox.len() > 255 {
                        return Err("rule moves mail into an invalid folder".into());
                    }
                }
                RuleAction::ForwardTo(addresses) => {
                    validate_values(addresses)?;
                    if addresses
                        .iter()
                        .any(|address| !is_plain_address(address.trim()))
                    {
                        return Err("rule forwards to an invalid address".into());
                    }
                }
                RuleAction::Delete | RuleAction::MarkRead | RuleAction::Flag => {}
            }
        }
        Ok(())
    }
}

/// Checks a complete ordered rule list.
///
/// # Errors
///
/// Returns a description of the first invalid rule or a duplicate id.
pub fn validate_rules(rules: &[MailRule]) -> Result<(), String> {
    if rules.len() > MailRule::MAX_RULES {
        return Err("too many rules".into());
    }
    let mut ids = HashSet::new();
    for rule in rules {
        rule.validate()?;
        if !ids.insert(rule.id.as_str()) {
            return Err("rule ids must be unique".into());
        }
    }
    Ok(())
}

fn validate_values(values: &[String]) -> Result<(), String> {
    if values.is_empty() || values.len() > MailRule::MAX_VALUES {
        return Err(format!(
            "a rule condition needs 1-{} values",
            MailRule::MAX_VALUES
        ));
    }
    if values.iter().any(|value| {
        value.trim().is_empty()
            || value.chars().count() > MailRule::MAX_VALUE_CHARS
            || value.chars().any(char::is_control)
    }) {
        return Err("a rule value is empty, too long or has control characters".into());
    }
    Ok(())
}

fn is_plain_address(address: &str) -> bool {
    let Some((local, domain)) = address.split_once('@') else {
        return false;
    };
    !local.is_empty()
        && domain.contains('.')
        && !domain.starts_with('.')
        && !domain.ends_with('.')
        && !address
            .chars()
            .any(|c| c.is_whitespace() || c.is_control() || matches!(c, '<' | '>' | ',' | ';'))
}

impl RuleCondition {
    /// Whether `mail` meets this condition.
    #[must_use]
    pub fn matches(&self, mail: &RuleMail<'_>) -> bool {
        match self {
            Self::Text {
                field,
                matching,
                values,
            } => values
                .iter()
                .map(|value| value.trim().to_lowercase())
                .filter(|value| !value.is_empty())
                .any(|value| field_matches(mail, *field, *matching, &value)),
            Self::HasAttachment => mail.has_attachments,
            Self::SentToMe => mail
                .to
                .iter()
                .chain(&mail.cc)
                .any(|recipient| is_own(mail, recipient)),
            Self::SentOnlyToMe => {
                let recipients = mail.to.iter().chain(&mail.cc).collect::<Vec<_>>();
                recipients.len() == 1 && is_own(mail, recipients[0])
            }
            Self::LargerThanKb(kilobytes) => mail
                .size_bytes
                .is_some_and(|size| size > u64::from(*kilobytes) * 1024),
        }
    }
}

fn is_own(mail: &RuleMail<'_>, recipient: &str) -> bool {
    mail.own_addresses
        .contains(&address_of(recipient).to_lowercase())
}

/// The address in an entry like `Name <address>`, or the entry itself.
#[must_use]
pub fn address_of(entry: &str) -> &str {
    let entry = entry.trim();
    match (entry.rfind('<'), entry.rfind('>')) {
        (Some(start), Some(end)) if start < end => entry[start + 1..end].trim(),
        _ => entry,
    }
}

fn field_matches(mail: &RuleMail<'_>, field: RuleField, matching: TextMatch, value: &str) -> bool {
    let text = |text: &str| text_matches(&text.to_lowercase(), matching, value);
    match field {
        RuleField::Sender => {
            text(mail.sender_address)
                || text(mail.sender_name)
                || matching == TextMatch::Contains
                    && text(&format!("{} <{}>", mail.sender_name, mail.sender_address))
        }
        RuleField::Recipients => mail.to.iter().chain(&mail.cc).any(|recipient| {
            text(address_of(recipient)) || text(recipient) || {
                let name = recipient.split('<').next().unwrap_or_default();
                text(name.trim().trim_matches('"'))
            }
        }),
        RuleField::Subject => text(mail.subject),
        RuleField::Body => text(mail.body),
        RuleField::SubjectOrBody => text(mail.subject) || text(mail.body),
    }
}

/// Compares lowercase `text` with a lowercase `value`.
fn text_matches(text: &str, matching: TextMatch, value: &str) -> bool {
    match matching {
        TextMatch::Contains => text.contains(value),
        TextMatch::Equals => text.trim() == value,
        TextMatch::Word => text.match_indices(value).any(|(start, found)| {
            let before = text[..start].chars().next_back();
            let after = text[start + found.len()..].chars().next();
            !before.is_some_and(char::is_alphanumeric) && !after.is_some_and(char::is_alphanumeric)
        }),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn mail(own: &HashSet<String>) -> RuleMail<'_> {
        RuleMail {
            sender_name: "Rechnungsstelle Stadtwerke",
            sender_address: "billing@stadtwerke.example",
            to: vec!["Timm <timm@example.org>"],
            cc: vec!["\"Buchhaltung\" <buchhaltung@example.org>"],
            subject: "Ihre Rechnung für März",
            body: "Guten Tag, anbei die Rechnungen. Viele Grüße",
            has_attachments: true,
            size_bytes: Some(300 * 1024),
            own_addresses: own,
        }
    }

    fn text(field: RuleField, matching: TextMatch, values: &[&str]) -> RuleCondition {
        RuleCondition::Text {
            field,
            matching,
            values: values.iter().map(|value| (*value).to_owned()).collect(),
        }
    }

    fn rule(conditions: Vec<RuleCondition>, exceptions: Vec<RuleCondition>) -> MailRule {
        MailRule {
            id: "rule.1".into(),
            name: "Rechnungen".into(),
            enabled: true,
            account_id: Some("account.work".into()),
            conditions,
            exceptions,
            actions: vec![RuleAction::MoveTo("work.invoices".into())],
            stop_processing: false,
            created_at_ms: 0,
        }
    }

    #[test]
    fn text_conditions_ignore_case_and_take_any_value() {
        let own = HashSet::new();
        let mail = mail(&own);
        assert!(text(RuleField::Subject, TextMatch::Contains, &["RECHNUNG"]).matches(&mail));
        assert!(
            text(
                RuleField::Subject,
                TextMatch::Contains,
                &["mahnung", "märz"]
            )
            .matches(&mail)
        );
        assert!(!text(RuleField::Subject, TextMatch::Contains, &["mahnung"]).matches(&mail));
        assert!(text(RuleField::Sender, TextMatch::Contains, &["stadtwerke"]).matches(&mail));
        assert!(
            text(
                RuleField::Sender,
                TextMatch::Equals,
                &["Billing@Stadtwerke.example"]
            )
            .matches(&mail)
        );
        assert!(
            text(RuleField::Recipients, TextMatch::Equals, &["buchhaltung"]).matches(&mail),
            "a quoted display name compares without its quotes"
        );
        assert!(text(RuleField::Body, TextMatch::Contains, &["anbei"]).matches(&mail));
        assert!(text(RuleField::SubjectOrBody, TextMatch::Word, &["grüße"]).matches(&mail));
    }

    #[test]
    fn word_matches_need_word_boundaries() {
        let own = HashSet::new();
        let mail = mail(&own);
        assert!(text(RuleField::Subject, TextMatch::Word, &["rechnung"]).matches(&mail));
        assert!(text(RuleField::Subject, TextMatch::Word, &["rechnung für"]).matches(&mail));
        assert!(
            !text(RuleField::Body, TextMatch::Word, &["rechnung"]).matches(&mail),
            "the body only has the longer word Rechnungen"
        );
        assert!(text(RuleField::Body, TextMatch::Contains, &["rechnung"]).matches(&mail));
        assert!(!text(RuleField::Subject, TextMatch::Word, &["ihr"]).matches(&mail));
    }

    #[test]
    fn rules_need_all_conditions_and_no_exception() {
        let own = HashSet::new();
        let mail = mail(&own);
        let subject = text(RuleField::Subject, TextMatch::Word, &["rechnung"]);
        let sender = text(RuleField::Sender, TextMatch::Contains, &["stadtwerke"]);
        let other_sender = text(RuleField::Sender, TextMatch::Contains, &["telekom"]);
        assert!(rule(vec![subject.clone(), sender.clone()], vec![]).applies_to(&mail));
        assert!(!rule(vec![subject.clone(), other_sender.clone()], vec![]).applies_to(&mail));
        assert!(!rule(vec![subject.clone()], vec![sender]).applies_to(&mail));
        assert!(rule(vec![subject], vec![other_sender]).applies_to(&mail));
        assert!(
            rule(vec![], vec![]).applies_to(&mail),
            "no condition: all mail"
        );
    }

    #[test]
    fn recognizes_mail_sent_to_the_account() {
        let own = HashSet::from(["timm@example.org".to_owned()]);
        let mut mail = mail(&own);
        assert!(RuleCondition::SentToMe.matches(&mail));
        assert!(!RuleCondition::SentOnlyToMe.matches(&mail));
        mail.cc.clear();
        assert!(RuleCondition::SentOnlyToMe.matches(&mail));
        mail.to = vec!["someone@example.org"];
        assert!(!RuleCondition::SentToMe.matches(&mail));
    }

    #[test]
    fn checks_attachments_and_size() {
        let own = HashSet::new();
        let mut mail = mail(&own);
        assert!(RuleCondition::HasAttachment.matches(&mail));
        assert!(RuleCondition::LargerThanKb(200).matches(&mail));
        assert!(!RuleCondition::LargerThanKb(300).matches(&mail));
        mail.size_bytes = None;
        assert!(!RuleCondition::LargerThanKb(1).matches(&mail));
    }

    #[test]
    fn validation_rejects_incomplete_rules() {
        let valid = rule(vec![], vec![]);
        assert_eq!(validate_rules(std::slice::from_ref(&valid)), Ok(()));

        let mut no_action = valid.clone();
        no_action.actions.clear();
        assert!(no_action.validate().is_err());

        let mut every_account_move = valid.clone();
        every_account_move.account_id = None;
        assert!(every_account_move.validate().is_err());

        let mut empty_value = valid.clone();
        empty_value.conditions = vec![text(RuleField::Subject, TextMatch::Contains, &[" "])];
        assert!(empty_value.validate().is_err());

        let mut bad_forward = valid.clone();
        bad_forward.actions = vec![RuleAction::ForwardTo(vec!["not an address".into()])];
        assert!(bad_forward.validate().is_err());
        bad_forward.actions = vec![RuleAction::ForwardTo(vec!["a@b.example".into()])];
        assert_eq!(bad_forward.validate(), Ok(()));

        assert!(validate_rules(&[valid.clone(), valid]).is_err());
    }
}
