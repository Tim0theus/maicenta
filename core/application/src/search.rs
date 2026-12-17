//! The language of the search field: words searched everywhere, plus filters
//! such as `von:anna betreff:"Neue Nachricht" ab:01.01.2025 anhang:ja`.
//!
//! Filters have a German and an English name each, so a search keeps working
//! after the app's language changes. An unknown name, such as `Re:` or
//! `https:`, stays part of the searched words.

const DAY_MS: i64 = 86_400_000;

/// A search, split into its words and filters.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SearchQuery {
    /// Words searched in every field; where they match decides the ranking.
    pub text: String,
    /// Only mail from these senders: a name, an address, or `@domain`.
    pub from: Vec<String>,
    /// Only mail to these recipients, including copies.
    pub to: Vec<String>,
    /// Only mail with these words in the subject.
    pub subject: Vec<String>,
    /// Only mail with these words in the text.
    pub body: Vec<String>,
    /// Only mail with attachments.
    pub has_attachments: bool,
    /// Only mail received at or after this time.
    pub since_ms: Option<i64>,
    /// Only mail received before this time: the end of the `bis:` day.
    pub until_ms: Option<i64>,
    /// Only mail in these mailboxes, all mail when empty. Set by where the
    /// user searches, not by the words of the search; alone it finds nothing.
    pub mailbox_ids: Vec<String>,
}

impl SearchQuery {
    /// Splits `query` into words and filters. Dates are days of the user's
    /// calendar, which is `utc_offset_minutes` ahead of UTC.
    #[must_use]
    pub fn parse(query: &str, utc_offset_minutes: i32) -> Self {
        let offset_ms = i64::from(utc_offset_minutes) * 60_000;
        let mut search = Self::default();
        let mut words = Vec::new();
        for token in tokens(query) {
            if !search.apply_filter(&token, offset_ms) {
                words.push(token.replace('"', ""));
            }
        }
        search.text = words.join(" ");
        search
    }

    /// Whether the search has neither words nor filters.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.text.trim().is_empty()
            && self.from.is_empty()
            && self.to.is_empty()
            && self.subject.is_empty()
            && self.body.is_empty()
            && !self.has_attachments
            && self.since_ms.is_none()
            && self.until_ms.is_none()
    }

    /// The searched words as the full-text index splits them: runs of
    /// letters and digits, so `Mittelstr.` searches for `Mittelstr`.
    #[must_use]
    pub fn words(&self) -> Vec<String> {
        search_words(&self.text)
    }

    /// Applies `token` if it is a filter, such as `von:anna`.
    fn apply_filter(&mut self, token: &str, offset_ms: i64) -> bool {
        let Some((name, value)) = token.split_once(':') else {
            return false;
        };
        let value = value.replace('"', "");
        let value = value.trim();
        if value.is_empty() {
            return false;
        }
        match name.to_lowercase().as_str() {
            "von" | "from" => self.from.push(value.to_owned()),
            "an" | "to" => self.to.push(value.to_owned()),
            "betreff" | "subject" => self.subject.push(value.to_owned()),
            "text" | "body" => self.body.push(value.to_owned()),
            "anhang" | "attachment" | "has"
                if matches!(
                    value.to_lowercase().as_str(),
                    "ja" | "yes" | "true" | "1" | "anhang" | "attachment"
                ) =>
            {
                self.has_attachments = true;
            }
            "ab" | "seit" | "since" => match calendar_day(value) {
                Some(day) => self.since_ms = Some(day * DAY_MS - offset_ms),
                None => return false,
            },
            "bis" | "until" => match calendar_day(value) {
                Some(day) => self.until_ms = Some((day + 1) * DAY_MS - offset_ms),
                None => return false,
            },
            _ => return false,
        }
        true
    }
}

/// The words of `text` as the full-text index splits them, at most 16 of
/// at most 64 characters each.
#[must_use]
pub fn search_words(text: &str) -> Vec<String> {
    text.split(|character: char| !character.is_alphanumeric())
        .filter(|token| !token.is_empty())
        .take(16)
        .map(|token| token.chars().take(64).collect::<String>())
        .collect()
}

/// Splits at spaces outside quotes, so `von:"Anna Schmidt"` stays one token.
fn tokens(query: &str) -> Vec<String> {
    let mut tokens = Vec::new();
    let mut current = String::new();
    let mut quoted = false;
    for character in query.chars() {
        if character == '"' {
            quoted = !quoted;
        }
        if character.is_whitespace() && !quoted {
            if !current.is_empty() {
                tokens.push(std::mem::take(&mut current));
            }
        } else {
            current.push(character);
        }
    }
    if !current.is_empty() {
        tokens.push(current);
    }
    tokens
}

/// Days since 1970-01-01 of a date written `2025-03-31` or `31.3.2025`.
fn calendar_day(value: &str) -> Option<i64> {
    let parts = value
        .split(['-', '.'])
        .map(|part| part.parse::<i64>().ok())
        .collect::<Option<Vec<_>>>()?;
    let [first, second, third] = parts[..] else {
        return None;
    };
    let (year, month, day) = if value.contains('-') {
        (first, second, third)
    } else {
        (third, second, first)
    };
    if !(1..=9999).contains(&year)
        || !(1..=12).contains(&month)
        || !(1..=days_in_month(year, month)).contains(&day)
    {
        return None;
    }
    Some(days_from_civil(year, month, day))
}

const fn days_in_month(year: i64, month: i64) -> i64 {
    match month {
        2 if year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) => 29,
        2 => 28,
        4 | 6 | 9 | 11 => 30,
        _ => 31,
    }
}

/// Days since 1970-01-01 in the proleptic Gregorian calendar.
const fn days_from_civil(year: i64, month: i64, day: i64) -> i64 {
    let year = if month <= 2 { year - 1 } else { year };
    let era = year.div_euclid(400);
    let year_of_era = year - era * 400;
    let shifted_month = (month + 9) % 12;
    let day_of_year = (153 * shifted_month + 2) / 5 + day - 1;
    let day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    era * 146_097 + day_of_era - 719_468
}

#[cfg(test)]
mod tests {
    use super::{DAY_MS, SearchQuery, calendar_day, search_words};

    #[test]
    fn splits_words_and_filters() {
        let search = SearchQuery::parse(
            r#"Rechnung von:bayernportal an:anna@example.org betreff:"Neuer Bescheid" text:Frist anhang:ja"#,
            0,
        );
        assert_eq!(
            search,
            SearchQuery {
                text: "Rechnung".into(),
                from: vec!["bayernportal".into()],
                to: vec!["anna@example.org".into()],
                subject: vec!["Neuer Bescheid".into()],
                body: vec!["Frist".into()],
                has_attachments: true,
                since_ms: None,
                until_ms: None,
                mailbox_ids: Vec::new(),
            }
        );
        assert_eq!(
            SearchQuery::parse("FROM:Anna SUBJECT:Plan", 0),
            SearchQuery::parse("von:Anna betreff:Plan", 0),
            "English names work too, in any case"
        );
    }

    #[test]
    fn keeps_unknown_names_and_empty_filters_as_words() {
        let search = SearchQuery::parse("Re: Termin https://example.org von:", 0);
        assert_eq!(search.text, "Re: Termin https://example.org von:");
        assert_eq!(search.from, Vec::<String>::new());
        assert!(SearchQuery::parse("  ", 0).is_empty());
        assert!(!SearchQuery::parse("anhang:ja", 0).is_empty());
        assert_eq!(
            SearchQuery::parse("anhang:vielleicht", 0).text,
            "anhang:vielleicht"
        );
    }

    #[test]
    fn splits_words_like_the_index() {
        assert_eq!(
            SearchQuery::parse("telekom Mittelstr. 19", 0).words(),
            ["telekom", "Mittelstr", "19"]
        );
        assert_eq!(
            search_words("Müller-Lüdenscheidt"),
            ["Müller", "Lüdenscheidt"]
        );
        assert_eq!(search_words(" .,; "), Vec::<String>::new());
    }

    #[test]
    fn reads_calendar_days_in_the_users_time_zone() {
        assert_eq!(calendar_day("1970-01-01"), Some(0));
        assert_eq!(calendar_day("2025-03-01"), Some(20_148));
        assert_eq!(calendar_day("1.3.2025"), Some(20_148));
        assert_eq!(calendar_day("29.02.2024"), Some(19_782));
        assert_eq!(calendar_day("29.02.2025"), None);
        assert_eq!(calendar_day("2025-13-01"), None);
        assert_eq!(calendar_day("morgen"), None);

        // Berlin in winter is one hour ahead of UTC.
        let search = SearchQuery::parse("ab:01.03.2025 bis:2025-03-01", 60);
        assert_eq!(search.since_ms, Some(20_148 * DAY_MS - 3_600_000));
        assert_eq!(search.until_ms, Some(20_149 * DAY_MS - 3_600_000));
        assert_eq!(SearchQuery::parse("ab:gestern", 60).text, "ab:gestern");
    }
}
