//! The headers that tie the messages of one conversation together.

/// Most `References` entries kept per message. Long threads list every
/// ancestor; the newest ones are enough to find the conversation.
pub const MAX_REFERENCES: usize = 50;
/// Largest header block that is searched for threading headers.
const MAX_HEADER_BYTES: usize = 256 * 1024;
const MAX_ID_LENGTH: usize = 998;

/// Reply and forward marks to add to a server message. Marks are only ever
/// added, never taken away.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct ReplyMarks {
    pub answered: bool,
    pub forwarded: bool,
}

/// Threading data of one message.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct MessageThreading {
    /// `Message-ID`, including the angle brackets.
    pub internet_message_id: Option<String>,
    /// `In-Reply-To`: the message this one answers.
    pub in_reply_to: Option<String>,
    /// `References`: earlier messages of the conversation, oldest first.
    pub references: Vec<String>,
    /// A provider's own conversation key (Microsoft Graph `conversationId`).
    pub conversation_id: Option<String>,
}

impl MessageThreading {
    /// Whether nothing links this message to others.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.internet_message_id.is_none()
            && self.in_reply_to.is_none()
            && self.references.is_empty()
            && self.conversation_id.is_none()
    }

    /// `References` for a reply to this message: its own references followed
    /// by its `Message-ID`, capped at [`MAX_REFERENCES`].
    #[must_use]
    pub fn references_for_reply(&self) -> Vec<String> {
        let mut references = self.references.clone();
        if references.is_empty() {
            references.extend(self.in_reply_to.iter().cloned());
        }
        references.extend(self.internet_message_id.iter().cloned());
        let excess = references.len().saturating_sub(MAX_REFERENCES);
        references.drain(..excess);
        references
    }
}

/// Reads the threading headers from the header block of a raw message.
///
/// `conversation_header` names a trusted header that carries a provider's
/// conversation key; pass `None` for messages from untrusted sources, whose
/// headers anybody could have written.
#[must_use]
pub fn parse_threading_headers(raw: &[u8], conversation_header: Option<&str>) -> MessageThreading {
    let mut threading = MessageThreading::default();
    for (name, value) in unfolded_headers(raw) {
        if name.eq_ignore_ascii_case("Message-ID") {
            if threading.internet_message_id.is_none() {
                threading.internet_message_id = message_ids(&value).into_iter().next();
            }
        } else if name.eq_ignore_ascii_case("In-Reply-To") {
            if threading.in_reply_to.is_none() {
                // Some clients add free text after the id; the first id wins.
                threading.in_reply_to = message_ids(&value).into_iter().next();
            }
        } else if name.eq_ignore_ascii_case("References") {
            if threading.references.is_empty() {
                let mut references = message_ids(&value);
                let excess = references.len().saturating_sub(MAX_REFERENCES);
                references.drain(..excess);
                threading.references = references;
            }
        } else if conversation_header.is_some_and(|header| name.eq_ignore_ascii_case(header))
            && threading.conversation_id.is_none()
        {
            let value = value.trim();
            if !value.is_empty() && value.len() <= 512 {
                threading.conversation_id = Some(value.to_owned());
            }
        }
    }
    threading
}

/// The header fields of `raw`, with folded lines joined.
fn unfolded_headers(raw: &[u8]) -> Vec<(String, String)> {
    let raw = &raw[..raw.len().min(MAX_HEADER_BYTES)];
    let text = String::from_utf8_lossy(raw);
    let mut headers: Vec<(String, String)> = Vec::new();
    for line in text.split('\n') {
        let line = line.strip_suffix('\r').unwrap_or(line);
        if line.is_empty() {
            break;
        }
        if line.starts_with([' ', '\t']) {
            if let Some((_, value)) = headers.last_mut() {
                value.push(' ');
                value.push_str(line.trim());
            }
            continue;
        }
        if let Some((name, value)) = line.split_once(':') {
            headers.push((name.trim().to_owned(), value.trim().to_owned()));
        }
    }
    headers
}

/// Every `<id>` in a header value, in order and without duplicates.
fn message_ids(value: &str) -> Vec<String> {
    let mut ids: Vec<String> = Vec::new();
    let mut rest = value;
    while let Some(start) = rest.find('<') {
        let Some(length) = rest[start..].find('>') else {
            break;
        };
        let candidate = &rest[start..=start + length];
        rest = &rest[start + length + 1..];
        let valid = candidate.len() > 2
            && candidate.len() <= MAX_ID_LENGTH
            && candidate[1..candidate.len() - 1]
                .bytes()
                .all(|byte| byte.is_ascii_graphic() && !matches!(byte, b'<' | b'>' | b'"' | b'\\'));
        if valid && !ids.iter().any(|id| id == candidate) {
            ids.push(candidate.to_owned());
        }
    }
    ids
}

#[cfg(test)]
mod tests {
    use super::{MAX_REFERENCES, MessageThreading, parse_threading_headers};

    #[test]
    fn reads_folded_threading_headers_case_insensitively() {
        let raw = b"From: anna@example.org\r\n\
message-id: <c@example.org>\r\n\
In-Reply-To: <b@example.org> (Anna's message)\r\n\
References: <a@example.org>\r\n \
<b@example.org> <a@example.org>\r\n\
X-MAICENTA-Conversation: AAQk=\r\n\
\r\n\
References: <body@example.org>\r\n";
        let threading = parse_threading_headers(raw, Some("X-MAICENTA-Conversation"));
        assert_eq!(
            threading.internet_message_id.as_deref(),
            Some("<c@example.org>")
        );
        assert_eq!(threading.in_reply_to.as_deref(), Some("<b@example.org>"));
        assert_eq!(threading.references, ["<a@example.org>", "<b@example.org>"]);
        assert_eq!(threading.conversation_id.as_deref(), Some("AAQk="));

        let untrusted = parse_threading_headers(raw, None);
        assert_eq!(untrusted.conversation_id, None);
    }

    #[test]
    fn skips_malformed_ids() {
        let raw = b"Message-ID: no-brackets@example.org\nReferences: <> <ok@x> <bad\"@x>\n\n";
        let threading = parse_threading_headers(raw, None);
        assert_eq!(threading.internet_message_id, None);
        assert_eq!(threading.references, ["<ok@x>"]);
    }

    #[test]
    fn builds_capped_references_for_a_reply() {
        let threading = MessageThreading {
            internet_message_id: Some("<new@x>".into()),
            in_reply_to: Some("<old@x>".into()),
            references: Vec::new(),
            conversation_id: None,
        };
        assert_eq!(threading.references_for_reply(), ["<old@x>", "<new@x>"]);

        let long = MessageThreading {
            internet_message_id: Some("<last@x>".into()),
            references: (0..60).map(|index| format!("<{index}@x>")).collect(),
            ..MessageThreading::default()
        };
        let references = long.references_for_reply();
        assert_eq!(references.len(), MAX_REFERENCES);
        assert_eq!(references.last().map(String::as_str), Some("<last@x>"));
    }
}
