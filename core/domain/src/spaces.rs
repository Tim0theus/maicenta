/// A user-defined view such as "Work" or "Private" that shows only the
/// accounts assigned to it.
///
/// Spaces only filter what the workspace displays; every account keeps
/// synchronizing, and all data stays in the same profile. `account_ids` hold
/// mail account ids, CalDAV/CardDAV account ids, or `personal` for the local
/// area.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct WorkspaceSpace {
    pub id: String,
    pub name: String,
    /// Index into the app's space color palette.
    pub color: u8,
    pub account_ids: Vec<String>,
}

impl WorkspaceSpace {
    /// Most spaces a profile may hold.
    pub const MAX_SPACES: usize = 50;
    /// Most accounts one space may list.
    pub const MAX_ACCOUNTS: usize = 200;
    /// Longest name in characters.
    pub const MAX_NAME_CHARS: usize = 60;
    /// Number of colors in the palette; `color` must be below it.
    pub const COLOR_COUNT: u8 = 16;

    /// Checks one space; [`validate_spaces`] also checks the whole list.
    ///
    /// # Errors
    ///
    /// Returns a description of the first invalid field.
    pub fn validate(&self) -> Result<(), String> {
        if !is_plain_id(&self.id, 64) {
            return Err("space id must be 1-64 letters, digits, '.', '_' or '-'".into());
        }
        let name = self.name.trim();
        if name.is_empty() || name.chars().count() > Self::MAX_NAME_CHARS {
            return Err(format!(
                "space name must have 1-{} characters",
                Self::MAX_NAME_CHARS
            ));
        }
        if name.chars().any(char::is_control) {
            return Err("space name must not contain control characters".into());
        }
        if self.color >= Self::COLOR_COUNT {
            return Err("space color is out of range".into());
        }
        if self.account_ids.len() > Self::MAX_ACCOUNTS {
            return Err("space lists too many accounts".into());
        }
        let mut seen = std::collections::HashSet::new();
        for account_id in &self.account_ids {
            if account_id.is_empty()
                || account_id.len() > 255
                || account_id
                    .chars()
                    .any(|c| c.is_control() || c == ',' || c.is_whitespace())
            {
                return Err("space lists an invalid account id".into());
            }
            if !seen.insert(account_id.as_str()) {
                return Err("space lists an account twice".into());
            }
        }
        Ok(())
    }
}

/// Checks a complete list of spaces: each space and unique ids.
///
/// # Errors
///
/// Returns a description of the first problem.
pub fn validate_spaces(spaces: &[WorkspaceSpace]) -> Result<(), String> {
    if spaces.len() > WorkspaceSpace::MAX_SPACES {
        return Err("too many spaces".into());
    }
    let mut ids = std::collections::HashSet::new();
    for space in spaces {
        space.validate()?;
        if !ids.insert(space.id.as_str()) {
            return Err("space ids must be unique".into());
        }
    }
    Ok(())
}

fn is_plain_id(value: &str, max: usize) -> bool {
    !value.is_empty()
        && value.len() <= max
        && value
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '_' | '-'))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn space(id: &str, name: &str) -> WorkspaceSpace {
        WorkspaceSpace {
            id: id.into(),
            name: name.into(),
            color: 3,
            account_ids: vec!["personal".into(), "account.work".into()],
        }
    }

    #[test]
    fn accepts_a_normal_list() {
        assert_eq!(
            validate_spaces(&[space("space.1", "Arbeit"), space("space.2", "Privat")]),
            Ok(())
        );
    }

    #[test]
    fn rejects_bad_names_ids_colors_and_duplicates() {
        assert!(space("", "Arbeit").validate().is_err());
        assert!(space("a b", "Arbeit").validate().is_err());
        assert!(space("space.1", "  ").validate().is_err());
        assert!(space("space.1", "Tab\there").validate().is_err());
        assert!(space("space.1", &"x".repeat(61)).validate().is_err());
        let mut colored = space("space.1", "Arbeit");
        colored.color = WorkspaceSpace::COLOR_COUNT;
        assert!(colored.validate().is_err());
        let mut twice = space("space.1", "Arbeit");
        twice.account_ids.push("personal".into());
        assert!(twice.validate().is_err());
        let mut comma = space("space.1", "Arbeit");
        comma.account_ids = vec!["a,b".into()];
        assert!(comma.validate().is_err());
        assert!(validate_spaces(&[space("space.1", "A"), space("space.1", "B")]).is_err());
    }
}
