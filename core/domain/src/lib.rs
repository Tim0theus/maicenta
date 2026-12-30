//! Provider-independent domain types for the MAICENTA workspace.
//!
//! This crate intentionally contains no Flutter, database, or mail-protocol
//! dependencies. Integrations depend on these stable domain types.

mod collections;
mod identifiers;
mod mail;
mod mail_rules;
mod mail_threading;
mod modules;
mod spaces;
mod workspace;

pub use collections::{CollectionKind, DavAccount, DavCollection, RemoteDeletion};
pub use identifiers::{
    AccountId, AttachmentId, CollectionId, DomainError, MailboxId, MessageId, WorkspaceItemId,
};
pub use mail::{
    MailAddress, Mailbox, MailboxRole, MailboxScope, MessageAttachment, MessageBody, MessageFlag,
    MessageRecipients, MessageSummary,
};
pub use mail_rules::{
    MailRule, RuleAction, RuleCondition, RuleField, RuleMail, TextMatch, address_of, validate_rules,
};
pub use mail_threading::{MAX_REFERENCES, MessageThreading, ReplyMarks, parse_threading_headers};
pub use modules::{ModuleState, WorkspaceModule};
pub use spaces::{WorkspaceSpace, validate_spaces};
pub use workspace::{
    CalendarEvent, Contact, ContactEmail, ContactLabel, ContactPhone, MailAccount, MailProvider,
    OfflineMailPeriod, OfflineMailPolicy, PostalAddress, Recurrence, RecurrenceFrequency,
    SyncMetadata, TaskItem, TaskPriority, TaskStatus, TransportSecurity, normalized_categories,
};
