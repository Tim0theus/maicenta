//! Threading headers of cached messages, the conversations they form, and
//! the reply and forward marks the user sets by answering.
use std::collections::{HashSet, VecDeque};

use maicenta_application::{ApplicationError, MessageThreadStore, ReplyKind};
use maicenta_domain::{AccountId, MessageFlag, MessageId, MessageThreading};
use rusqlite::{Connection, OptionalExtension, params};

use super::{
    SqliteMailStore, decode_flags, encode_flags, identity_columns, invalid_data,
    query_remote_identity, refresh_counts_of, storage_error,
};

/// Creates the threading tables and the reply marks of queued changes
/// (schema version 28).
const MIGRATION_V28: &str = "
    CREATE TABLE IF NOT EXISTS message_threading (
        message_id TEXT PRIMARY KEY NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
        internet_message_id TEXT,
        in_reply_to TEXT,
        thread_references TEXT NOT NULL DEFAULT '',
        conversation_id TEXT
    ) STRICT;
    CREATE INDEX IF NOT EXISTS message_threading_by_internet_id
        ON message_threading (internet_message_id)
        WHERE internet_message_id IS NOT NULL;
    CREATE INDEX IF NOT EXISTS message_threading_by_conversation
        ON message_threading (conversation_id)
        WHERE conversation_id IS NOT NULL;
    CREATE TABLE IF NOT EXISTS message_thread_links (
        message_id TEXT NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
        linked_id TEXT NOT NULL,
        PRIMARY KEY (message_id, linked_id)
    ) STRICT;
    CREATE INDEX IF NOT EXISTS message_thread_links_by_linked_id
        ON message_thread_links (linked_id);
";

/// Applies schema version 28. Running it again on a profile that already
/// has the new columns changes nothing.
pub(super) fn migrate_v28(connection: &Connection) -> Result<(), ApplicationError> {
    connection
        .execute_batch(MIGRATION_V28)
        .map_err(storage_error)?;
    for column in ["answered", "forwarded"] {
        let present = connection
            .query_row(
                "SELECT EXISTS(
                    SELECT 1 FROM pragma_table_info('pending_mail_mutations') WHERE name = ?1
                 )",
                [column],
                |row| row.get::<_, bool>(0),
            )
            .map_err(storage_error)?;
        if !present {
            connection
                .execute_batch(&format!(
                    "ALTER TABLE pending_mail_mutations ADD COLUMN {column}
                        INTEGER NOT NULL DEFAULT 0 CHECK ({column} IN (0, 1));"
                ))
                .map_err(storage_error)?;
        }
    }
    connection
        .execute_batch("PRAGMA user_version = 28;")
        .map_err(storage_error)
}

/// Flags that sync never takes away again: a server that does not report
/// them (Microsoft Graph lists, servers without `$Forwarded`) must not erase
/// what the user did.
pub(super) const STICKY_FLAG_BITS: u32 = 0b10_0010;

/// Upper bound on the identifiers followed while collecting a conversation.
const MAX_CONVERSATION_KEYS: usize = 500;

impl MessageThreadStore for SqliteMailStore {
    fn save_message_threading(
        &mut self,
        message_id: &MessageId,
        threading: &MessageThreading,
    ) -> Result<(), ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let exists = transaction
            .query_row(
                "SELECT EXISTS(SELECT 1 FROM messages WHERE id = ?1)",
                [message_id.as_str()],
                |row| row.get::<_, bool>(0),
            )
            .map_err(storage_error)?;
        if !exists {
            return Err(ApplicationError::NotFound);
        }
        write_threading(&transaction, message_id, threading)?;
        transaction.commit().map_err(storage_error)
    }

    fn message_threading(
        &self,
        message_id: &MessageId,
    ) -> Result<Option<MessageThreading>, ApplicationError> {
        let connection = self.connection()?;
        read_threading(&connection, message_id.as_str())
    }

    fn messages_without_threading(
        &self,
        account_id: &AccountId,
    ) -> Result<Vec<MessageId>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT m.id FROM messages m
                 JOIN remote_messages r ON r.message_id = m.id
                 WHERE m.account_id = ?1
                   AND NOT EXISTS (
                       SELECT 1 FROM message_threading t WHERE t.message_id = m.id
                   )
                 ORDER BY m.received_at_ms DESC",
            )
            .map_err(storage_error)?;
        statement
            .query_map([account_id.as_str()], |row| row.get::<_, String>(0))
            .map_err(storage_error)?
            .map(|id| MessageId::parse(id.map_err(storage_error)?).map_err(invalid_data))
            .collect()
    }

    fn local_copies_of(
        &self,
        account_id: &AccountId,
        internet_message_id: &str,
    ) -> Result<Vec<MessageId>, ApplicationError> {
        let connection = self.connection()?;
        let mut statement = connection
            .prepare(
                "SELECT m.id FROM message_threading t
                 JOIN messages m ON m.id = t.message_id
                 WHERE t.internet_message_id = ?1
                   AND m.account_id = ?2
                   AND (m.flags & ?3) = 0
                   AND NOT EXISTS (
                       SELECT 1 FROM remote_messages r WHERE r.message_id = m.id
                   )
                   AND NOT EXISTS (
                       SELECT 1 FROM local_drafts d WHERE d.message_id = m.id
                   )
                   AND NOT EXISTS (
                       SELECT 1 FROM pending_draft_operations p WHERE p.message_id = m.id
                   )
                 ORDER BY m.id",
            )
            .map_err(storage_error)?;
        statement
            .query_map(
                params![
                    internet_message_id,
                    account_id.as_str(),
                    encode_flags(&[MessageFlag::Draft])
                ],
                |row| row.get::<_, String>(0),
            )
            .map_err(storage_error)?
            .map(|id| MessageId::parse(id.map_err(storage_error)?).map_err(invalid_data))
            .collect()
    }

    fn conversation_message_ids(
        &self,
        message_id: &MessageId,
        limit: u32,
        account_ids: Option<&[AccountId]>,
    ) -> Result<Vec<MessageId>, ApplicationError> {
        let connection = self.connection()?;
        let scope =
            account_ids.map(|ids| ids.iter().map(AccountId::as_str).collect::<HashSet<_>>());
        if let Some(scope) = &scope {
            let anchor_account: Option<String> = connection
                .query_row(
                    "SELECT account_id FROM messages WHERE id = ?1",
                    [message_id.as_str()],
                    |row| row.get(0),
                )
                .optional()
                .map_err(storage_error)?;
            if !anchor_account.is_some_and(|id| scope.contains(id.as_str())) {
                return Ok(Vec::new());
            }
        }
        let limit = usize::try_from(limit).unwrap_or(usize::MAX).max(1);
        let mut members = HashSet::from([message_id.as_str().to_owned()]);
        let mut seen_keys = HashSet::new();
        let mut keys = VecDeque::new();
        queue_keys(&connection, message_id.as_str(), &mut seen_keys, &mut keys)?;
        while let Some(key) = keys.pop_front() {
            if members.len() >= limit {
                break;
            }
            for member in messages_with_key(&connection, &key, scope.as_ref())? {
                if members.len() >= limit {
                    break;
                }
                if members.insert(member.clone()) {
                    queue_keys(&connection, &member, &mut seen_keys, &mut keys)?;
                }
            }
        }
        let mut ordered = Vec::with_capacity(members.len());
        for member in members {
            let received = connection
                .query_row(
                    "SELECT received_at_ms FROM messages WHERE id = ?1",
                    [member.as_str()],
                    |row| row.get::<_, i64>(0),
                )
                .optional()
                .map_err(storage_error)?;
            if let Some(received) = received {
                ordered.push((received, member));
            }
        }
        ordered.sort();
        ordered
            .into_iter()
            .map(|(_, id)| MessageId::parse(id).map_err(invalid_data))
            .collect()
    }

    fn mark_replied(
        &mut self,
        message_id: &MessageId,
        kind: ReplyKind,
    ) -> Result<u32, ApplicationError> {
        let mut connection = self.connection()?;
        let transaction = connection.transaction().map_err(storage_error)?;
        let (encoded, account_id, mailbox_id): (u32, String, String) = transaction
            .query_row(
                "SELECT flags, account_id, mailbox_id FROM messages WHERE id = ?1",
                [message_id.as_str()],
                |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)),
            )
            .optional()
            .map_err(storage_error)?
            .ok_or(ApplicationError::NotFound)?;
        let mark = match kind {
            ReplyKind::Reply => MessageFlag::Answered,
            ReplyKind::Forward => MessageFlag::Forwarded,
        };
        let mut flags = decode_flags(encoded);
        if !flags.contains(&mark) {
            flags.push(mark);
        }
        transaction
            .execute(
                "UPDATE messages SET flags = ?1 WHERE id = ?2",
                params![encode_flags(&flags), message_id.as_str()],
            )
            .map_err(storage_error)?;
        if let Some((source_mailbox, identity)) = query_remote_identity(&transaction, message_id)? {
            let (uid_validity, remote_uid, provider_id) = identity_columns(&identity);
            transaction
                .execute(
                    "INSERT INTO pending_mail_mutations (
                        message_id, account_id, source_mailbox, target_mailbox,
                        uid_validity, remote_uid, remote_id, seen, flagged,
                        answered, forwarded, updated_at_ms
                     ) VALUES (?1, ?2, ?3, NULL, ?4, ?5, ?6, ?7, ?8, ?9, ?10,
                        CAST(strftime('%s', 'now') AS INTEGER) * 1000)
                     ON CONFLICT(message_id) DO UPDATE SET
                        answered = MAX(answered, excluded.answered),
                        forwarded = MAX(forwarded, excluded.forwarded),
                        updated_at_ms = excluded.updated_at_ms",
                    params![
                        message_id.as_str(),
                        account_id,
                        source_mailbox,
                        uid_validity,
                        remote_uid,
                        provider_id,
                        flags.contains(&MessageFlag::Seen),
                        flags.contains(&MessageFlag::Flagged),
                        kind == ReplyKind::Reply,
                        kind == ReplyKind::Forward,
                    ],
                )
                .map_err(storage_error)?;
        }
        refresh_counts_of(&transaction, [mailbox_id])?;
        let pending = transaction
            .query_row("SELECT COUNT(*) FROM pending_mail_mutations", [], |row| {
                row.get::<_, u32>(0)
            })
            .map_err(storage_error)?;
        transaction.commit().map_err(storage_error)?;
        Ok(pending)
    }
}

/// Replaces the threading rows of one message inside an open transaction.
pub(super) fn write_threading(
    connection: &Connection,
    message_id: &MessageId,
    threading: &MessageThreading,
) -> Result<(), ApplicationError> {
    connection
        .execute(
            "DELETE FROM message_thread_links WHERE message_id = ?1",
            [message_id.as_str()],
        )
        .map_err(storage_error)?;
    // An empty row records that the message has no threading headers, so
    // they are not fetched again.
    connection
        .execute(
            "INSERT INTO message_threading (
                message_id, internet_message_id, in_reply_to, thread_references,
                conversation_id
             ) VALUES (?1, ?2, ?3, ?4, ?5)
             ON CONFLICT(message_id) DO UPDATE SET
                internet_message_id = excluded.internet_message_id,
                in_reply_to = excluded.in_reply_to,
                thread_references = excluded.thread_references,
                conversation_id = excluded.conversation_id",
            params![
                message_id.as_str(),
                threading.internet_message_id,
                threading.in_reply_to,
                threading.references.join(" "),
                threading.conversation_id,
            ],
        )
        .map_err(storage_error)?;
    let mut insert = connection
        .prepare(
            "INSERT OR IGNORE INTO message_thread_links (message_id, linked_id)
             VALUES (?1, ?2)",
        )
        .map_err(storage_error)?;
    for linked in threading.in_reply_to.iter().chain(&threading.references) {
        insert
            .execute(params![message_id.as_str(), linked])
            .map_err(storage_error)?;
    }
    Ok(())
}

fn read_threading(
    connection: &Connection,
    message_id: &str,
) -> Result<Option<MessageThreading>, ApplicationError> {
    connection
        .query_row(
            "SELECT internet_message_id, in_reply_to, thread_references, conversation_id
             FROM message_threading WHERE message_id = ?1",
            [message_id],
            |row| {
                Ok(MessageThreading {
                    internet_message_id: row.get(0)?,
                    in_reply_to: row.get(1)?,
                    references: row
                        .get::<_, String>(2)?
                        .split_whitespace()
                        .map(str::to_owned)
                        .collect(),
                    conversation_id: row.get(3)?,
                })
            },
        )
        .optional()
        .map_err(storage_error)
}

/// A conversation key: a `Message-ID` or a provider conversation id.
#[derive(Clone, Eq, Hash, PartialEq)]
enum ConversationKey {
    MessageId(String),
    Conversation(String),
}

fn queue_keys(
    connection: &Connection,
    message_id: &str,
    seen: &mut HashSet<ConversationKey>,
    queue: &mut VecDeque<ConversationKey>,
) -> Result<(), ApplicationError> {
    let Some(threading) = read_threading(connection, message_id)? else {
        return Ok(());
    };
    let keys = threading
        .internet_message_id
        .into_iter()
        .chain(threading.in_reply_to)
        .chain(threading.references)
        .map(ConversationKey::MessageId)
        .chain(threading.conversation_id.map(ConversationKey::Conversation));
    for key in keys {
        if seen.len() >= MAX_CONVERSATION_KEYS {
            break;
        }
        if seen.insert(key.clone()) {
            queue.push_back(key);
        }
    }
    Ok(())
}

fn messages_with_key(
    connection: &Connection,
    key: &ConversationKey,
    scope: Option<&HashSet<&str>>,
) -> Result<Vec<String>, ApplicationError> {
    let (sql, value) = match key {
        ConversationKey::MessageId(id) => (
            "SELECT m.id, m.account_id FROM messages m
             JOIN (
                 SELECT message_id FROM message_threading WHERE internet_message_id = ?1
                 UNION
                 SELECT message_id FROM message_thread_links WHERE linked_id = ?1
             ) matches ON matches.message_id = m.id",
            id,
        ),
        ConversationKey::Conversation(id) => (
            "SELECT m.id, m.account_id FROM message_threading t
             JOIN messages m ON m.id = t.message_id WHERE t.conversation_id = ?1",
            id,
        ),
    };
    let mut statement = connection.prepare_cached(sql).map_err(storage_error)?;
    let mut rows = statement.query([value]).map_err(storage_error)?;
    let mut members = Vec::new();
    while let Some(row) = rows.next().map_err(storage_error)? {
        let account: String = row.get(1).map_err(storage_error)?;
        if scope.is_none_or(|ids| ids.contains(account.as_str())) {
            members.push(row.get(0).map_err(storage_error)?);
        }
    }
    Ok(members)
}

#[cfg(test)]
mod tests {
    use maicenta_application::{
        LocalDraftStore, MailStore, MailSyncStore, MessageThreadStore, RemoteMessageIdentity,
        RemoteMessageMetadata, ReplyKind,
    };
    use maicenta_domain::{
        AccountId, MailAddress, Mailbox, MailboxId, MailboxRole, MessageBody, MessageFlag,
        MessageId, MessageRecipients, MessageSummary, MessageThreading,
    };

    use crate::SqliteMailStore;

    fn account() -> AccountId {
        AccountId::parse("personal").expect("account id")
    }

    fn store_with_mailboxes() -> SqliteMailStore {
        let mut store = SqliteMailStore::open_in_memory().expect("profile");
        let mailboxes = [
            ("inbox", "INBOX", MailboxRole::Inbox),
            ("sent", "Sent", MailboxRole::Sent),
        ]
        .map(|(id, remote, role)| Mailbox {
            id: MailboxId::parse(id).expect("mailbox id"),
            account_id: account(),
            display_name: remote.into(),
            remote_name: Some(remote.into()),
            role,
            unread_count: 0,
            total_count: 0,
        });
        store.save_mailboxes(&mailboxes).expect("mailboxes");
        store
    }

    fn summary(id: &str, mailbox: &str, received_at_ms: i64) -> MessageSummary {
        MessageSummary {
            id: MessageId::parse(id).expect("message id"),
            account_id: account(),
            mailbox_id: MailboxId::parse(mailbox).expect("mailbox id"),
            from: MailAddress::new("anna@example.org", None).expect("address"),
            subject: "Plan".into(),
            preview: String::new(),
            received_at_ms,
            flags: vec![MessageFlag::Seen],
            has_attachments: false,
            size_bytes: None,
        }
    }

    fn save_remote(store: &mut SqliteMailStore, summary: &MessageSummary, uid: u32) {
        store
            .save_remote_message(
                summary,
                &MessageBody {
                    message_id: summary.id.clone(),
                    plain_text: Some("Text".into()),
                    sanitized_html: None,
                },
                &MessageRecipients {
                    message_id: summary.id.clone(),
                    to: String::new(),
                    cc: String::new(),
                    bcc: String::new(),
                },
                &RemoteMessageMetadata {
                    message_id: summary.id.clone(),
                    account_id: account(),
                    remote_mailbox: "INBOX".into(),
                    identity: RemoteMessageIdentity::ImapUid {
                        uid_validity: 1,
                        uid,
                    },
                    catalog_complete: true,
                    body_requested: true,
                    body_complete: true,
                },
                &[],
            )
            .expect("remote message");
    }

    fn threading(id: &str, in_reply_to: Option<&str>, references: &[&str]) -> MessageThreading {
        MessageThreading {
            internet_message_id: Some(id.into()),
            in_reply_to: in_reply_to.map(str::to_owned),
            references: references
                .iter()
                .map(|reference| (*reference).to_owned())
                .collect(),
            conversation_id: None,
        }
    }

    #[test]
    fn collects_earlier_and_later_messages_of_a_conversation() {
        let mut store = store_with_mailboxes();
        let messages = [
            ("first", 1_000, threading("<a@x>", None, &[])),
            (
                "reply",
                2_000,
                threading("<b@x>", Some("<a@x>"), &["<a@x>"]),
            ),
            // Only `References` links this one; its parent was never cached.
            (
                "later",
                3_000,
                threading("<d@x>", Some("<c@x>"), &["<a@x>", "<c@x>"]),
            ),
            ("other", 1_500, threading("<z@x>", None, &[])),
        ];
        for (index, (id, received, thread)) in messages.iter().enumerate() {
            let summary = summary(id, "inbox", *received);
            save_remote(&mut store, &summary, u32::try_from(index).expect("uid") + 1);
            store
                .save_message_threading(&summary.id, thread)
                .expect("threading");
        }
        assert_eq!(
            store
                .messages_without_threading(&account())
                .expect("all recorded"),
            Vec::<MessageId>::new()
        );
        let bare = summary("bare", "inbox", 4_000);
        save_remote(&mut store, &bare, 9);
        assert_eq!(
            store
                .messages_without_threading(&account())
                .expect("missing"),
            vec![bare.id.clone()]
        );
        store
            .save_message_threading(&bare.id, &MessageThreading::default())
            .expect("checked without headers");
        assert_eq!(
            store
                .messages_without_threading(&account())
                .expect("checked"),
            Vec::<MessageId>::new()
        );
        let reply = MessageId::parse("reply").expect("id");
        let ids = store
            .conversation_message_ids(&reply, 50, None)
            .expect("conversation")
            .into_iter()
            .map(|id| id.to_string())
            .collect::<Vec<_>>();
        assert_eq!(ids, ["first", "reply", "later"]);
        assert_eq!(
            store.message_threading(&reply).expect("read"),
            Some(threading("<b@x>", Some("<a@x>"), &["<a@x>"]))
        );
        let other = MessageId::parse("other").expect("id");
        assert_eq!(
            store
                .conversation_message_ids(&other, 50, None)
                .expect("single"),
            vec![other]
        );
        assert_eq!(
            store
                .conversation_message_ids(&reply, 2, None)
                .expect("capped")
                .len(),
            2
        );
    }

    #[test]
    fn scopes_conversation_before_spending_the_result_budget() {
        let mut store = store_with_mailboxes();
        let private = AccountId::parse("private").expect("account");
        let private_inbox = Mailbox {
            id: MailboxId::parse("private-inbox").expect("mailbox"),
            account_id: private.clone(),
            display_name: "Private inbox".into(),
            remote_name: None,
            role: MailboxRole::Inbox,
            unread_count: 0,
            total_count: 0,
        };
        store
            .save_mailboxes(&[private_inbox])
            .expect("private mailbox");

        let anchor = summary("anchor", "inbox", 1_000);
        let mut hidden = summary("a-private", "private-inbox", 2_000);
        hidden.account_id = private.clone();
        let visible = summary("z-visible", "inbox", 3_000);
        for (mail, headers) in [
            (&anchor, threading("<anchor@x>", None, &[])),
            (&hidden, threading("<private@x>", Some("<anchor@x>"), &[])),
            (&visible, threading("<visible@x>", Some("<anchor@x>"), &[])),
        ] {
            store
                .save_message(
                    mail,
                    &MessageBody {
                        message_id: mail.id.clone(),
                        plain_text: Some("Synthetic".into()),
                        sanitized_html: None,
                    },
                )
                .expect("message");
            store
                .save_message_threading(&mail.id, &headers)
                .expect("threading");
        }
        let work = [account()];
        assert_eq!(
            store
                .conversation_message_ids(&anchor.id, 2, Some(&work))
                .expect("work"),
            vec![anchor.id.clone(), visible.id.clone()],
        );
        assert_eq!(
            store
                .conversation_message_ids(&hidden.id, 10, Some(&work))
                .expect("hidden anchor"),
            Vec::<MessageId>::new()
        );
        assert_eq!(
            store
                .conversation_message_ids(&anchor.id, 10, Some(&[]))
                .expect("empty space"),
            Vec::<MessageId>::new()
        );
        let both = [account(), private];
        for scope in [None, Some(both.as_slice())] {
            assert_eq!(
                store
                    .conversation_message_ids(&anchor.id, 10, scope)
                    .expect("all eligible"),
                vec![anchor.id.clone(), hidden.id.clone(), visible.id.clone()],
            );
        }
    }

    #[test]
    fn finds_only_local_copies_of_a_sent_message() {
        let mut store = store_with_mailboxes();
        let local = summary("local.1", "sent", 1_000);
        store
            .save_local_message(
                &local,
                &MessageBody {
                    message_id: local.id.clone(),
                    plain_text: Some("Gesendet".into()),
                    sanitized_html: None,
                },
                &MessageRecipients {
                    message_id: local.id.clone(),
                    to: "bob@example.org".into(),
                    cc: String::new(),
                    bcc: String::new(),
                },
                &[],
                None,
            )
            .expect("local copy");
        let sent = threading("<sent@x>", None, &[]);
        store
            .save_message_threading(&local.id, &sent)
            .expect("threading");
        let server = summary("server.1", "sent", 1_000);
        save_remote(&mut store, &server, 9);
        store
            .save_message_threading(&server.id, &sent)
            .expect("threading");

        assert_eq!(
            store
                .local_copies_of(&account(), "<sent@x>")
                .expect("copies"),
            vec![local.id.clone()]
        );
        let other_account = AccountId::parse("other").expect("account");
        assert_eq!(
            store
                .local_copies_of(&other_account, "<sent@x>")
                .expect("copies"),
            Vec::<MessageId>::new()
        );
        assert_eq!(
            store
                .save_message_threading(&MessageId::parse("missing").expect("id"), &sent)
                .expect_err("unknown message"),
            maicenta_application::ApplicationError::NotFound
        );
    }

    #[test]
    fn reply_marks_reach_the_queue_and_survive_server_flags() {
        let mut store = store_with_mailboxes();
        let message = summary("message.1", "inbox", 1_000);
        save_remote(&mut store, &message, 3);

        assert_eq!(
            store
                .mark_replied(&message.id, ReplyKind::Reply)
                .expect("reply"),
            1
        );
        assert_eq!(
            store
                .mark_replied(&message.id, ReplyKind::Forward)
                .expect("forward"),
            1
        );
        let pending = store.pending_mail_mutations(&account()).expect("queue");
        assert_eq!(pending.len(), 1);
        assert!(pending[0].seen && !pending[0].flagged);
        assert!(pending[0].marks.answered && pending[0].marks.forwarded);
        assert_eq!(pending[0].target_mailbox, None);

        // The server has not seen the marks yet and reports plain flags.
        store
            .update_remote_message_flags(&message.id, &[MessageFlag::Seen])
            .expect("server flags");
        let flags = store.message_summary(&message.id).expect("summary").flags;
        assert!(flags.contains(&MessageFlag::Answered));
        assert!(flags.contains(&MessageFlag::Forwarded));
        assert!(!flags.contains(&MessageFlag::Flagged));
    }
}
