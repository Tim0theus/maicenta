//! Minimal Microsoft Graph client for calendars, contacts, and To Do.

use std::time::Duration;

use serde_json::Value;

pub(crate) const GRAPH_BASE: &str = "https://graph.microsoft.com/v1.0";
const REQUEST_TIMEOUT: Duration = Duration::from_secs(60);
const MAX_RETRY_AFTER: Duration = Duration::from_secs(10);
const MAX_GRAPH_ID_LENGTH: usize = 1_024;

/// Times in UTC, bodies as plain text, identifiers that survive moves.
const PREFER: &str =
    "IdType=\"ImmutableId\", outlook.timezone=\"UTC\", outlook.body-content-type=\"text\"";

/// What went wrong talking to Graph.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum GraphError {
    /// The access token was rejected; a fresh token may help.
    Unauthorized(String),
    /// The account has not granted the permission, or the service is not
    /// available for it (for example To Do without an Exchange mailbox).
    Forbidden(String),
    /// The server copy changed since it was last read.
    PreconditionFailed,
    NotFound,
    /// Graph refused the request content.
    Rejected(String),
    Connection(String),
    Protocol(String),
}

impl std::fmt::Display for GraphError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Unauthorized(detail) => {
                write!(formatter, "Microsoft Graph rejected the sign-in: {detail}")
            }
            Self::Forbidden(detail) => write!(formatter, "Microsoft Graph denied access: {detail}"),
            Self::PreconditionFailed => formatter.write_str("the entry changed on the server"),
            Self::NotFound => formatter.write_str("the entry no longer exists on the server"),
            Self::Rejected(detail) | Self::Protocol(detail) => {
                write!(formatter, "Microsoft Graph: {detail}")
            }
            Self::Connection(detail) => {
                write!(formatter, "Microsoft Graph is unreachable: {detail}")
            }
        }
    }
}

impl std::error::Error for GraphError {}

pub(crate) struct GraphClient {
    http: reqwest::Client,
    access_token: String,
}

/// One page of a collection listing.
pub(crate) struct Page {
    pub items: Vec<Value>,
    pub next: Option<String>,
}

impl GraphClient {
    pub(crate) fn new(access_token: &str) -> Result<Self, GraphError> {
        if access_token.is_empty() || access_token.chars().any(char::is_control) {
            return Err(GraphError::Unauthorized(
                "an OAuth access token is required".into(),
            ));
        }
        let http = reqwest::Client::builder()
            .timeout(REQUEST_TIMEOUT)
            .https_only(true)
            .build()
            .map_err(|error| GraphError::Connection(redact(&error)))?;
        Ok(Self {
            http,
            access_token: access_token.to_owned(),
        })
    }

    async fn send(
        &self,
        method: reqwest::Method,
        url: &str,
        body: Option<&Value>,
        if_match: Option<&str>,
    ) -> Result<Option<Value>, GraphError> {
        if !url.starts_with(GRAPH_BASE) {
            return Err(GraphError::Protocol(
                "refusing to follow a link outside Microsoft Graph".into(),
            ));
        }
        let mut retried = false;
        loop {
            let mut request = self
                .http
                .request(method.clone(), url)
                .bearer_auth(&self.access_token)
                .header("Prefer", PREFER)
                .header("Accept", "application/json");
            if let Some(tag) = if_match {
                request = request.header("If-Match", tag);
            }
            if let Some(body) = body {
                request = request
                    .header("Content-Type", "application/json")
                    .body(body.to_string());
            }
            let response = request
                .send()
                .await
                .map_err(|error| GraphError::Connection(redact(&error)))?;
            let status = response.status().as_u16();
            if !retried && matches!(status, 429 | 503) {
                let wait = response
                    .headers()
                    .get("Retry-After")
                    .and_then(|value| value.to_str().ok())
                    .and_then(|value| value.parse::<u64>().ok())
                    .map_or(Duration::from_secs(2), Duration::from_secs)
                    .min(MAX_RETRY_AFTER);
                tokio_sleep(wait).await;
                retried = true;
                continue;
            }
            let bytes = response
                .bytes()
                .await
                .map_err(|error| GraphError::Connection(redact(&error)))?;
            if (200..300).contains(&status) {
                if bytes.is_empty() {
                    return Ok(None);
                }
                return serde_json::from_slice(&bytes)
                    .map(Some)
                    .map_err(|error| GraphError::Protocol(error.to_string()));
            }
            let detail = serde_json::from_slice::<Value>(&bytes)
                .ok()
                .and_then(|payload| {
                    payload
                        .get("error")
                        .and_then(|error| error.get("message"))
                        .and_then(Value::as_str)
                        .map(|message| message.chars().take(300).collect::<String>())
                })
                .unwrap_or_else(|| format!("HTTP {status}"));
            return Err(match status {
                401 => GraphError::Unauthorized(detail),
                403 => GraphError::Forbidden(detail),
                404 => GraphError::NotFound,
                409 | 412 => GraphError::PreconditionFailed,
                400 | 422 => GraphError::Rejected(detail),
                429 | 500..=599 => GraphError::Connection(detail),
                _ => GraphError::Protocol(detail),
            });
        }
    }

    pub(crate) async fn page(&self, url: &str) -> Result<Page, GraphError> {
        let value = self
            .send(reqwest::Method::GET, url, None, None)
            .await?
            .unwrap_or(Value::Null);
        let items = value
            .get("value")
            .and_then(Value::as_array)
            .cloned()
            .unwrap_or_default();
        let next = value
            .get("@odata.nextLink")
            .and_then(Value::as_str)
            .map(str::to_owned);
        Ok(Page { items, next })
    }

    pub(crate) async fn create(&self, url: &str, body: &Value) -> Result<Value, GraphError> {
        self.send(reqwest::Method::POST, url, Some(body), None)
            .await?
            .ok_or_else(|| GraphError::Protocol("Graph did not return the new entry".into()))
    }

    pub(crate) async fn update(
        &self,
        url: &str,
        body: &Value,
        if_match: Option<&str>,
    ) -> Result<Value, GraphError> {
        self.send(reqwest::Method::PATCH, url, Some(body), if_match)
            .await?
            .ok_or_else(|| GraphError::Protocol("Graph did not return the entry".into()))
    }

    /// Deletes an entry; one that is already gone counts as deleted.
    pub(crate) async fn delete(&self, url: &str, if_match: Option<&str>) -> Result<(), GraphError> {
        match self
            .send(reqwest::Method::DELETE, url, None, if_match)
            .await
        {
            Ok(_) | Err(GraphError::NotFound) => Ok(()),
            Err(error) => Err(error),
        }
    }
}

async fn tokio_sleep(duration: Duration) {
    tokio::time::sleep(duration).await;
}

/// Removes URLs and query strings from transport errors so tokens or IDs in a
/// request never reach the interface.
fn redact(error: &reqwest::Error) -> String {
    let mut text = error.to_string();
    if let Some(url) = error.url() {
        text = text.replace(url.as_str(), "<graph>");
    }
    if let Some(index) = text.find('?') {
        text.truncate(index);
    }
    text
}

/// A Graph identifier safe to place in a URL path.
pub(crate) fn path_id(value: &str) -> Result<String, GraphError> {
    let valid = !value.is_empty()
        && value.len() <= MAX_GRAPH_ID_LENGTH
        && value.bytes().all(|byte| {
            byte.is_ascii_alphanumeric() || matches!(byte, b'-' | b'_' | b'=' | b'+' | b'/')
        });
    if !valid {
        return Err(GraphError::Protocol(
            "invalid Microsoft Graph identifier".into(),
        ));
    }
    let mut escaped = String::with_capacity(value.len());
    for byte in value.bytes() {
        match byte {
            b'+' => escaped.push_str("%2B"),
            b'/' => escaped.push_str("%2F"),
            b'=' => escaped.push_str("%3D"),
            other => escaped.push(char::from(other)),
        }
    }
    Ok(escaped)
}

#[cfg(test)]
mod tests {
    use super::path_id;

    #[test]
    fn escapes_identifiers_for_paths() {
        assert_eq!(path_id("AAMk+a/b=").as_deref(), Ok("AAMk%2Ba%2Fb%3D"));
        assert!(path_id("../me").is_err());
        assert!(path_id("a?b").is_err());
        assert!(path_id("").is_err());
    }
}
