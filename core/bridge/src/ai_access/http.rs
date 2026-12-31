//! The little HTTP the MCP Streamable HTTP transport needs: one JSON-RPC
//! message per POST to `/mcp`, answered with JSON. The endpoint offers no
//! event stream, so GET and DELETE are refused as the transport allows.
//! Files for drafts are uploaded to addresses below `/uploads/`, attachments
//! downloaded from addresses below `/downloads/`.

use std::{
    io::{Read, Write},
    net::TcpStream,
    time::Duration,
};

use serde_json::{Value, json};

use super::{Context, tools, uploads::MAX_UPLOAD_BYTES};

const MAX_HEADER_BYTES: usize = 16 * 1024;
const MAX_BODY_BYTES: usize = 1024 * 1024;
const TIMEOUT: Duration = Duration::from_secs(15);
const PATH: &str = "/mcp";
pub(super) const UPLOAD_PATH: &str = "/uploads/";
pub(super) const DOWNLOAD_PATH: &str = "/downloads/";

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

    /// The id in the address of an upload.
    fn upload_id(&self) -> Option<&str> {
        self.path.strip_prefix(UPLOAD_PATH)
    }

    /// The id in the address of a download.
    fn download_id(&self) -> Option<&str> {
        self.path.strip_prefix(DOWNLOAD_PATH)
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
        415 => "Unsupported Media Type",
        431 => "Request Header Fields Too Large",
        501 => "Not Implemented",
        502 => "Bad Gateway",
        503 => "Service Unavailable",
        _ => "Error",
    }
}

/// Answers one request on `stream` and closes it.
pub(super) fn serve_connection(mut stream: TcpStream, context: &Context) {
    let _ = stream.set_nonblocking(false);
    let _ = stream.set_read_timeout(Some(TIMEOUT));
    let _ = stream.set_write_timeout(Some(TIMEOUT));
    let limit = |request: &Request| match request.upload_id() {
        Some(id) if context.uploads.awaits(id) => Ok(MAX_UPLOAD_BYTES),
        Some(_) => Err(404),
        None => Ok(MAX_BODY_BYTES),
    };
    let response = match read_request(&mut stream, limit) {
        Ok(request) => respond(request, context),
        Err(404) => unknown_upload(),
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

fn unknown_upload() -> Response {
    Response::text(404, "This upload address is unknown, used or expired.")
}

/// Reads one request; `limit` says how long its body may be, or with which
/// status it is refused before the body is read.
fn read_request(
    stream: &mut (impl Read + Write),
    limit: impl Fn(&Request) -> Result<usize, u16>,
) -> Result<Request, u16> {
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
        None if matches!(request.method.as_str(), "POST" | "PUT") => return Err(411),
        None => 0,
    };
    if length > limit(&request)? {
        return Err(413);
    }
    let mut body = buffer.split_off(header_end + 4);
    if body.len() > length {
        return Err(400);
    }
    let missing = length - body.len();
    // curl asks before it sends a large file.
    if missing > 0
        && request
            .header("expect")
            .is_some_and(|value| value.eq_ignore_ascii_case("100-continue"))
    {
        stream
            .write_all(b"HTTP/1.1 100 Continue\r\n\r\n")
            .map_err(|_| 408_u16)?;
    }
    let mut rest = vec![0_u8; missing];
    stream.read_exact(&mut rest).map_err(|_| 408_u16)?;
    body.extend_from_slice(&rest);
    request.body = body;
    Ok(request)
}

fn find_header_end(buffer: &[u8]) -> Option<usize> {
    buffer.windows(4).position(|window| window == b"\r\n\r\n")
}

pub(super) fn respond(request: Request, context: &Context) -> Response {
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
    if request.upload_id().is_some() {
        return store_upload(request, context);
    }
    if request.download_id().is_some() {
        return send_download(&request, context);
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

/// Takes the file sent to an address `prepare_attachment` gave out. The
/// address is the permission; no token is asked for.
fn store_upload(request: Request, context: &Context) -> Response {
    if !matches!(request.method.as_str(), "PUT" | "POST") {
        return Response::empty(405).with_header("Allow", "PUT, POST");
    }
    if request
        .header("content-type")
        .is_some_and(|value| value.to_ascii_lowercase().starts_with("multipart/"))
    {
        return Response::text(
            415,
            "Send the bytes of the file as the body, not as a form: curl -T <file> <address>",
        );
    }
    let size = request.body.len();
    if size == 0 {
        return Response::text(400, "The file is empty.");
    }
    let id = request.upload_id().unwrap_or_default().to_owned();
    match context.uploads.fill(&id, request.body) {
        Some(file_name) => Response::json(
            200,
            &json!({"upload_id": id, "file_name": file_name, "size_bytes": size}),
        ),
        None => unknown_upload(),
    }
}

/// Sends the attachment behind an address `read_attachment` gave out. Here
/// too the address is the permission.
fn send_download(request: &Request, context: &Context) -> Response {
    if request.method != "GET" {
        return Response::empty(405).with_header("Allow", "GET");
    }
    let id = request.download_id().unwrap_or_default();
    let Some(download) = context.downloads.get(id) else {
        return Response::text(
            404,
            "This download address is unknown or expired; call read_attachment again.",
        );
    };
    match tools::download(context, &download) {
        // The sender chose the file and its type, so a browser that opens
        // the address must store it instead of showing it.
        Ok(body) => Response {
            status: 200,
            headers: vec![
                ("Content-Type", "application/octet-stream".into()),
                (
                    "Content-Disposition",
                    format!(
                        "attachment; filename*=UTF-8''{}",
                        percent_encoded(&download.file_name)
                    ),
                ),
                ("X-Content-Type-Options", "nosniff".into()),
            ],
            body,
        },
        Err(error) => Response::text(502, &error),
    }
}

fn percent_encoded(value: &str) -> String {
    value.bytes().fold(String::new(), |mut encoded, byte| {
        if byte.is_ascii_alphanumeric() || matches!(byte, b'-' | b'.' | b'_' | b'~') {
            encoded.push(char::from(byte));
        } else {
            encoded.push_str(&format!("%{byte:02X}"));
        }
        encoded
    })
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
    use std::{
        collections::HashSet,
        io::{Cursor, Read, Write},
        net::{TcpListener, TcpStream},
        path::PathBuf,
    };

    use serde_json::{Value, json};
    use zeroize::Zeroizing;

    use super::{
        Context, MAX_BODY_BYTES, Request, read_request, respond, same_bytes, serve_connection,
    };
    use crate::ai_access::{TaskAccess, downloads::Downloads, uploads::Uploads};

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
            tasks: TaskAccess::Off,
            utc_offset_minutes: 60,
            uploads: Uploads::default(),
            downloads: Downloads::default(),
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
        let request =
            read_request(&mut Cursor::new(raw.to_vec()), |_| Ok(MAX_BODY_BYTES)).expect("request");
        assert_eq!(request.method, "POST");
        assert_eq!(request.path, "/mcp");
        assert_eq!(request.header("host"), Some("127.0.0.1:47823"));
        assert_eq!(request.body, b"{\"a\":1}");
    }

    #[test]
    fn refuses_requests_it_does_not_read() {
        let read = |raw: &[u8]| {
            read_request(&mut Cursor::new(raw.to_vec()), |_| Ok(MAX_BODY_BYTES)).map(|_| ())
        };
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
        let status = |headers: &[(&str, &str)]| respond(post(headers, &ping), &context).status;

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
        let ask = |method: &str, path: &str, body: &[u8]| {
            let mut request = post(&AUTHORIZED, &Value::Null);
            request.method = method.into();
            request.path = path.into();
            request.body = body.to_vec();
            respond(request, &context)
        };
        let ping = br#"{"jsonrpc":"2.0","id":7,"method":"ping"}"#;
        let response = ask("POST", "/mcp", ping);
        let reply: Value = serde_json::from_slice(&response.body).expect("json");
        assert_eq!(reply, json!({"jsonrpc": "2.0", "id": 7, "result": {}}));

        let notification = br#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#;
        assert_eq!(ask("POST", "/mcp", notification).status, 202);
        assert_eq!(ask("POST", "/mcp", b"{not json").status, 400);
        assert_eq!(ask("GET", "/mcp", ping).status, 405);
        assert_eq!(ask("POST", "/other", ping).status, 404);
    }

    /// Sends `parts` to the endpoint over a real connection, waiting for an
    /// interim answer between them, and gives everything it answered.
    fn exchange(context: &Context, parts: &[&[u8]]) -> String {
        let listener = TcpListener::bind("127.0.0.1:0").expect("listener");
        let mut client =
            TcpStream::connect(listener.local_addr().expect("address")).expect("client");
        let (server, _) = listener.accept().expect("connection");
        std::thread::scope(|scope| {
            scope.spawn(|| serve_connection(server, context));
            let mut answer = Vec::new();
            for (index, part) in parts.iter().enumerate() {
                if index > 0 {
                    let mut interim = [0_u8; 25];
                    client.read_exact(&mut interim).expect("interim answer");
                    answer.extend_from_slice(&interim);
                }
                client.write_all(part).expect("send");
            }
            client.read_to_end(&mut answer).expect("answer");
            String::from_utf8(answer).expect("utf-8")
        })
    }

    #[test]
    fn takes_a_large_file_at_its_address_only() {
        let context = context();
        let id = context.uploads.prepare("Plan.pdf".into()).expect("id");
        // Larger than an MCP message may be, sent as curl -T does.
        let file = vec![7_u8; 3 * 1024 * 1024];
        let head = |id: &str, length: usize| {
            format!(
                "PUT /uploads/{id} HTTP/1.1\r\nHost: 127.0.0.1:47823\r\nContent-Length: {length}\r\n\
Expect: 100-continue\r\n\r\n"
            )
        };

        let unknown = exchange(&context, &[head("0000", file.len()).as_bytes()]);
        assert!(unknown.starts_with("HTTP/1.1 404 "), "{unknown}");
        let too_large = exchange(&context, &[head(&id, 19 * 1024 * 1024).as_bytes()]);
        assert!(too_large.starts_with("HTTP/1.1 413 "), "{too_large}");

        let stored = exchange(&context, &[head(&id, file.len()).as_bytes(), &file]);
        assert!(
            stored.starts_with("HTTP/1.1 100 Continue\r\n\r\nHTTP/1.1 200 OK\r\n"),
            "{stored}"
        );
        assert!(stored.contains(r#""size_bytes":3145728"#), "{stored}");
        assert_eq!(
            context.uploads.file(&id),
            Ok(("Plan.pdf".into(), file.clone()))
        );

        let again = exchange(&context, &[head(&id, file.len()).as_bytes()]);
        assert!(again.starts_with("HTTP/1.1 404 "), "{again}");
    }

    #[test]
    fn refuses_uploads_that_are_no_plain_file() {
        let context = context();
        let id = context.uploads.prepare("Plan.pdf".into()).expect("id");
        let status = |method: &str, headers: &[(&str, &str)], body: &[u8]| {
            let mut request = post(headers, &Value::Null);
            request.method = method.into();
            request.path = format!("/uploads/{id}");
            request.body = body.to_vec();
            respond(request, &context).status
        };
        let host = AUTHORIZED[0];
        assert_eq!(status("GET", &[host], b""), 405);
        assert_eq!(status("PUT", &[host], b""), 400);
        assert_eq!(status("PUT", &[("Host", "evil.example")], b"x"), 403);
        assert_eq!(
            status("PUT", &[host, ("Origin", "https://evil.example")], b"x"),
            403
        );
        assert_eq!(
            status(
                "POST",
                &[host, ("Content-Type", "multipart/form-data; boundary=a")],
                b"x"
            ),
            415
        );
        assert_eq!(status("POST", &[host], b"x"), 200);
    }

    #[test]
    fn refuses_downloads_without_a_valid_address() {
        let context = context();
        let status = |method: &str, path: &str, host: &str| {
            let mut request = post(&[("Host", host)], &Value::Null);
            request.method = method.into();
            request.path = path.into();
            respond(request, &context).status
        };
        assert_eq!(status("GET", "/downloads/0000", "127.0.0.1:47823"), 404);
        assert_eq!(status("GET", "/downloads/", "127.0.0.1:47823"), 404);
        assert_eq!(status("PUT", "/downloads/0000", "127.0.0.1:47823"), 405);
        assert_eq!(status("GET", "/downloads/0000", "evil.example"), 403);
    }

    #[test]
    fn encodes_file_names_for_the_header() {
        assert_eq!(
            super::percent_encoded("Anhang ä\"\r\n.pdf"),
            "Anhang%20%C3%A4%22%0D%0A.pdf"
        );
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
