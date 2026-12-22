//! The little HTTP the MCP Streamable HTTP transport needs: one JSON-RPC
//! message per POST to `/mcp`, answered with JSON. The endpoint offers no
//! event stream, so GET and DELETE are refused as the transport allows.

use std::{
    io::{Read, Write},
    net::TcpStream,
    time::Duration,
};

use serde_json::{Value, json};

use super::{Context, tools};

const MAX_HEADER_BYTES: usize = 16 * 1024;
const MAX_BODY_BYTES: usize = 1024 * 1024;
const TIMEOUT: Duration = Duration::from_secs(15);
const PATH: &str = "/mcp";

#[derive(Debug)]
pub(super) struct Request {
    method: String,
    path: String,
    headers: Vec<(String, String)>,
    body: Vec<u8>,
}

impl Request {
    fn header(&self, name: &str) -> Option<&str> {
        self.headers
            .iter()
            .find(|(key, _)| key.eq_ignore_ascii_case(name))
            .map(|(_, value)| value.as_str())
    }
}

#[derive(Debug, Eq, PartialEq)]
pub(super) struct Response {
    status: u16,
    headers: Vec<(&'static str, String)>,
    body: Vec<u8>,
}

impl Response {
    fn json(status: u16, value: &Value) -> Self {
        Self {
            status,
            headers: vec![("Content-Type", "application/json".into())],
            body: value.to_string().into_bytes(),
        }
    }

    fn text(status: u16, text: &str) -> Self {
        Self {
            status,
            headers: vec![("Content-Type", "text/plain; charset=utf-8".into())],
            body: text.as_bytes().to_vec(),
        }
    }

    fn empty(status: u16) -> Self {
        Self {
            status,
            headers: Vec::new(),
            body: Vec::new(),
        }
    }

    fn with_header(mut self, name: &'static str, value: &str) -> Self {
        self.headers.push((name, value.to_owned()));
        self
    }

    fn to_bytes(&self) -> Vec<u8> {
        let mut head = format!("HTTP/1.1 {} {}\r\n", self.status, reason(self.status));
        for (name, value) in &self.headers {
            head.push_str(&format!("{name}: {value}\r\n"));
        }
        head.push_str(&format!(
            "Content-Length: {}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n",
            self.body.len()
        ));
        let mut bytes = head.into_bytes();
        bytes.extend_from_slice(&self.body);
        bytes
    }
}

const fn reason(status: u16) -> &'static str {
    match status {
        200 => "OK",
        202 => "Accepted",
        400 => "Bad Request",
        401 => "Unauthorized",
        403 => "Forbidden",
        404 => "Not Found",
        405 => "Method Not Allowed",
        408 => "Request Timeout",
        411 => "Length Required",
        413 => "Content Too Large",
        431 => "Request Header Fields Too Large",
        501 => "Not Implemented",
        503 => "Service Unavailable",
        _ => "Error",
    }
}

/// Answers one request on `stream` and closes it.
pub(super) fn serve_connection(mut stream: TcpStream, context: &Context) {
    let _ = stream.set_nonblocking(false);
    let _ = stream.set_read_timeout(Some(TIMEOUT));
    let _ = stream.set_write_timeout(Some(TIMEOUT));
    let response = match read_request(&mut stream) {
        Ok(request) => respond(&request, context),
        Err(status) => Response::empty(status),
    };
    let _ = stream.write_all(&response.to_bytes());
    let _ = stream.flush();
}

/// Turns a client away while as many requests as allowed are served.
pub(super) fn refuse_busy(mut stream: TcpStream) {
    let _ = stream.set_nonblocking(false);
    let _ = stream.set_write_timeout(Some(TIMEOUT));
    let response = Response::empty(503).with_header("Retry-After", "1");
    let _ = stream.write_all(&response.to_bytes());
}

fn read_request(stream: &mut impl Read) -> Result<Request, u16> {
    let mut buffer = Vec::with_capacity(4096);
    let mut chunk = [0_u8; 4096];
    let header_end = loop {
        if let Some(end) = find_header_end(&buffer) {
            break end;
        }
        if buffer.len() > MAX_HEADER_BYTES {
            return Err(431);
        }
        let read = stream.read(&mut chunk).map_err(|_| 408_u16)?;
        if read == 0 {
            return Err(400);
        }
        buffer.extend_from_slice(&chunk[..read]);
    };
    let head = std::str::from_utf8(&buffer[..header_end]).map_err(|_| 400_u16)?;
    let mut lines = head.split("\r\n");
    let mut request_line = lines.next().unwrap_or_default().split(' ');
    let (Some(method), Some(path), Some(version)) = (
        request_line.next(),
        request_line.next(),
        request_line.next(),
    ) else {
        return Err(400);
    };
    if !version.starts_with("HTTP/1.") {
        return Err(400);
    }
    let mut headers = Vec::new();
    for line in lines.filter(|line| !line.is_empty()) {
        let (name, value) = line.split_once(':').ok_or(400_u16)?;
        headers.push((name.trim().to_owned(), value.trim().to_owned()));
    }
    let mut request = Request {
        method: method.to_owned(),
        path: path.to_owned(),
        headers,
        body: Vec::new(),
    };
    if request.header("transfer-encoding").is_some() {
        return Err(501);
    }
    let length = match request.header("content-length") {
        Some(length) => length.parse::<usize>().map_err(|_| 400_u16)?,
        None if request.method == "POST" => return Err(411),
        None => 0,
    };
    if length > MAX_BODY_BYTES {
        return Err(413);
    }
    let mut body = buffer.split_off(header_end + 4);
    if body.len() > length {
        return Err(400);
    }
    let missing = length - body.len();
    let mut rest = vec![0_u8; missing];
    stream.read_exact(&mut rest).map_err(|_| 408_u16)?;
    body.extend_from_slice(&rest);
    request.body = body;
    Ok(request)
}

fn find_header_end(buffer: &[u8]) -> Option<usize> {
    buffer.windows(4).position(|window| window == b"\r\n\r\n")
}

pub(super) fn respond(request: &Request, context: &Context) -> Response {
    // Pages in a browser can reach 127.0.0.1 too; the host and origin checks
    // keep them out, also through a DNS name rebound to this machine.
    if !request
        .header("host")
        .is_some_and(|host| host_allowed(host, context.port))
    {
        return Response::text(403, "This endpoint serves 127.0.0.1 only.");
    }
    if request
        .header("origin")
        .is_some_and(|origin| !origin_allowed(origin, context.port))
    {
        return Response::text(403, "Requests from web pages are not allowed.");
    }
    let path = request.path.split('?').next().unwrap_or_default();
    if path != PATH && path != "/mcp/" {
        return Response::text(404, "The MCP endpoint is /mcp.");
    }
    if request.method != "POST" {
        return Response::empty(405).with_header("Allow", "POST");
    }
    if !authorized(request.header("authorization"), &context.token) {
        return Response::text(401, "The token is missing or no longer valid.")
            .with_header("WWW-Authenticate", "Bearer realm=\"MAICENTA\"");
    }
    let Ok(message) = serde_json::from_slice::<Value>(&request.body) else {
        return Response::json(
            400,
            &json!({
                "jsonrpc": "2.0",
                "id": null,
                "error": {"code": -32700, "message": "Parse error"},
            }),
        );
    };
    match tools::handle_message(context, &message) {
        Some(reply) => Response::json(200, &reply),
        None => Response::empty(202),
    }
}

fn host_allowed(host: &str, port: u16) -> bool {
    let host = host.to_ascii_lowercase();
    ["127.0.0.1", "localhost"]
        .iter()
        .any(|name| host == *name || host == format!("{name}:{port}"))
}

fn origin_allowed(origin: &str, port: u16) -> bool {
    let origin = origin.to_ascii_lowercase();
    origin == format!("http://127.0.0.1:{port}") || origin == format!("http://localhost:{port}")
}

fn authorized(header: Option<&str>, token: &str) -> bool {
    let Some((scheme, presented)) = header.and_then(|header| header.trim().split_once(' ')) else {
        return false;
    };
    scheme.eq_ignore_ascii_case("bearer")
        && !token.is_empty()
        && same_bytes(presented.trim(), token)
}

/// Compares without stopping at the first difference, so the time taken
/// tells nothing about how much of a guessed token was right.
fn same_bytes(left: &str, right: &str) -> bool {
    let (left, right) = (left.as_bytes(), right.as_bytes());
    let mut difference = u8::from(left.len() != right.len());
    for index in 0..left.len().max(right.len()) {
        difference |=
            left.get(index).copied().unwrap_or(0) ^ right.get(index).copied().unwrap_or(0);
    }
    difference == 0
}

#[cfg(test)]
mod tests {
    use std::{collections::HashSet, io::Cursor, path::PathBuf};

    use serde_json::{Value, json};
    use zeroize::Zeroizing;

    use super::{Context, Request, read_request, respond, same_bytes};

    fn context() -> Context {
        Context {
            database_path: PathBuf::from("/nonexistent/maicenta.sqlite"),
            port: 47_823,
            token: Zeroizing::new("mct_secret".into()),
            account_ids: HashSet::new(),
            mark_ids: HashSet::new(),
            move_ids: HashSet::new(),
            draft_ids: HashSet::new(),
            fetch_content: false,
            utc_offset_minutes: 60,
        }
    }

    fn post(headers: &[(&str, &str)], body: &Value) -> Request {
        Request {
            method: "POST".into(),
            path: "/mcp".into(),
            headers: headers
                .iter()
                .map(|(name, value)| ((*name).to_owned(), (*value).to_owned()))
                .collect(),
            body: body.to_string().into_bytes(),
        }
    }

    const AUTHORIZED: [(&str, &str); 2] = [
        ("Host", "127.0.0.1:47823"),
        ("Authorization", "Bearer mct_secret"),
    ];

    #[test]
    fn reads_a_request_with_its_body() {
        let raw =
            b"POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:47823\r\nContent-Length: 7\r\n\r\n{\"a\":1}";
        let request = read_request(&mut Cursor::new(raw.to_vec())).expect("request");
        assert_eq!(request.method, "POST");
        assert_eq!(request.path, "/mcp");
        assert_eq!(request.header("host"), Some("127.0.0.1:47823"));
        assert_eq!(request.body, b"{\"a\":1}");
    }

    #[test]
    fn refuses_requests_it_does_not_read() {
        let read = |raw: &[u8]| read_request(&mut Cursor::new(raw.to_vec())).map(|_| ());
        assert_eq!(read(b"POST /mcp HTTP/1.1\r\nHost: x\r\n\r\n"), Err(411));
        assert_eq!(
            read(b"POST /mcp HTTP/1.1\r\nContent-Length: 99999999\r\n\r\n"),
            Err(413)
        );
        assert_eq!(
            read(b"POST /mcp HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n"),
            Err(501)
        );
        assert_eq!(
            read(b"POST /mcp HTTP/1.1\r\nContent-Length: 9\r\n\r\n{}"),
            Err(408)
        );
        assert_eq!(read(b"GARBAGE\r\n\r\n"), Err(400));
        assert_eq!(read(&vec![b'a'; 20_000]), Err(431));
    }

    #[test]
    fn answers_only_local_clients_with_the_token() {
        let context = context();
        let ping = json!({"jsonrpc": "2.0", "id": 1, "method": "ping"});
        let status = |headers: &[(&str, &str)]| respond(&post(headers, &ping), &context).status;

        assert_eq!(status(&AUTHORIZED), 200);
        assert_eq!(
            status(&[
                ("Host", "localhost:47823"),
                ("Authorization", "bearer mct_secret")
            ]),
            200
        );
        assert_eq!(status(&[("Host", "127.0.0.1:47823")]), 401);
        assert_eq!(
            status(&[
                ("Host", "127.0.0.1:47823"),
                ("Authorization", "Bearer mct_secreT")
            ]),
            401
        );
        assert_eq!(
            status(&[
                ("Host", "127.0.0.1:47823"),
                ("Authorization", "Basic mct_secret")
            ]),
            401
        );
        assert_eq!(
            status(&[("Host", "evil.example:47823"), AUTHORIZED[1]]),
            403
        );
        assert_eq!(status(&[AUTHORIZED[1]]), 403);
        assert_eq!(
            status(&[
                AUTHORIZED[0],
                AUTHORIZED[1],
                ("Origin", "https://evil.example")
            ]),
            403
        );
        assert_eq!(
            status(&[
                AUTHORIZED[0],
                AUTHORIZED[1],
                ("Origin", "http://127.0.0.1:47823")
            ]),
            200
        );
    }

    #[test]
    fn serves_json_rpc_on_post_to_the_mcp_path() {
        let context = context();
        let mut request = post(
            &AUTHORIZED,
            &json!({"jsonrpc": "2.0", "id": 7, "method": "ping"}),
        );
        let response = respond(&request, &context);
        let reply: Value = serde_json::from_slice(&response.body).expect("json");
        assert_eq!(reply, json!({"jsonrpc": "2.0", "id": 7, "result": {}}));

        request.body = br#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.to_vec();
        assert_eq!(respond(&request, &context).status, 202);

        request.body = b"{not json".to_vec();
        assert_eq!(respond(&request, &context).status, 400);

        request.method = "GET".into();
        assert_eq!(respond(&request, &context).status, 405);

        request.method = "POST".into();
        request.path = "/other".into();
        assert_eq!(respond(&request, &context).status, 404);
    }

    #[test]
    fn compares_tokens_completely() {
        assert!(same_bytes("abc", "abc"));
        assert!(!same_bytes("abc", "abd"));
        assert!(!same_bytes("abc", "abcd"));
        assert!(!same_bytes("", "a"));
    }

    #[test]
    fn writes_a_closing_response() {
        let bytes = super::Response::empty(202).to_bytes();
        let text = String::from_utf8(bytes).expect("utf-8");
        assert!(text.starts_with("HTTP/1.1 202 Accepted\r\n"));
        assert!(text.contains("Content-Length: 0\r\n"));
        assert!(text.contains("Connection: close\r\n"));
        assert!(text.ends_with("\r\n\r\n"));
    }
}
