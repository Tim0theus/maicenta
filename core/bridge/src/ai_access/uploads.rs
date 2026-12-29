//! Files clients hand over for the drafts they write.
//!
//! The app is sandboxed and cannot open a path a client names, and a model
//! cannot write out a whole PDF as text. So a client asks for an address,
//! uploads the file to it with an ordinary HTTP request, and names the
//! upload when it writes the draft. The address is random, takes one file
//! and expires; it stands in for the bearer token, which the model itself
//! does not know. Uploads are kept in memory only, until a draft takes them.

use std::{
    sync::{Mutex, MutexGuard, PoisonError},
    time::{Duration, Instant},
};

use maicenta_rendering::safe_attachment_file_name;

/// The largest file, which is also the limit of a whole message.
pub(super) const MAX_UPLOAD_BYTES: usize = 18 * 1024 * 1024;
/// How long an address waits for its file, and a file for its draft.
pub(super) const LIFETIME: Duration = Duration::from_secs(15 * 60);
/// Beyond these limits the oldest uploads are dropped.
const MAX_UPLOADS: usize = 20;
const MAX_TOTAL_BYTES: usize = 2 * MAX_UPLOAD_BYTES;

struct Upload {
    id: String,
    file_name: String,
    /// When the address was given out, then when the file arrived.
    since: Instant,
    body: Option<Vec<u8>>,
}

#[derive(Default)]
pub(crate) struct Uploads(Mutex<Vec<Upload>>);

impl Uploads {
    /// The uploads that have not expired.
    fn current(&self) -> MutexGuard<'_, Vec<Upload>> {
        let mut uploads = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        uploads.retain(|upload| upload.since.elapsed() < LIFETIME);
        uploads
    }

    /// Makes room for a file and gives its id, which also is the secret
    /// part of its address.
    pub(super) fn prepare(&self, file_name: String) -> Result<String, String> {
        let mut random = [0_u8; 32];
        getrandom::fill(&mut random).map_err(|error| error.to_string())?;
        let id: String = random.iter().map(|byte| format!("{byte:02x}")).collect();
        let mut uploads = self.current();
        if uploads.len() >= MAX_UPLOADS {
            uploads.remove(0);
        }
        uploads.push(Upload {
            id: id.clone(),
            file_name,
            since: Instant::now(),
            body: None,
        });
        Ok(id)
    }

    /// Whether the address with this id still waits for its file.
    pub(super) fn awaits(&self, id: &str) -> bool {
        self.current()
            .iter()
            .any(|upload| upload.id == id && upload.body.is_none())
    }

    /// Stores the file and gives its name; `None` if the address does not
    /// wait for one.
    pub(super) fn fill(&self, id: &str, body: Vec<u8>) -> Option<String> {
        let mut uploads = self.current();
        let index = uploads
            .iter()
            .position(|upload| upload.id == id && upload.body.is_none())?;
        let mut upload = uploads.remove(index);
        let file_name = upload.file_name.clone();
        upload.since = Instant::now();
        upload.body = Some(body);
        uploads.push(upload);
        let size = |uploads: &[Upload]| -> usize {
            uploads
                .iter()
                .filter_map(|upload| upload.body.as_ref().map(Vec::len))
                .sum()
        };
        while size(&uploads) > MAX_TOTAL_BYTES {
            uploads.remove(0);
        }
        Some(file_name)
    }

    /// Name and content of an uploaded file. It stays until [`Self::remove`],
    /// so a draft that could not be saved can be tried again.
    pub(super) fn file(&self, id: &str) -> Result<(String, Vec<u8>), String> {
        let uploads = self.current();
        let upload = uploads.iter().find(|upload| upload.id == id).ok_or(
            "An upload_id is unknown, used or expired; call prepare_attachment again and upload \
the file.",
        )?;
        let body = upload.body.clone().ok_or_else(|| {
            format!(
                "{} was not uploaded yet; send it to its upload_url first.",
                upload.file_name
            )
        })?;
        Ok((upload.file_name.clone(), body))
    }

    pub(super) fn remove(&self, ids: &[String]) {
        self.current().retain(|upload| !ids.contains(&upload.id));
    }
}

/// A name for the file without folders or characters that would show it as
/// something it is not; `None` if nothing is left of `supplied`.
pub(super) fn file_name(supplied: &str) -> Option<String> {
    let visible: String = supplied
        .trim()
        .chars()
        // Marks that reverse the direction can hide the real extension.
        .filter(|character| {
            !matches!(character, '\u{200e}' | '\u{200f}' | '\u{202a}'..='\u{202e}' | '\u{2066}'..='\u{2069}')
        })
        .collect();
    let last = visible.rsplit(['/', '\\']).next().unwrap_or_default();
    if last.chars().all(|character| matches!(character, '.' | ' ')) {
        return None;
    }
    Some(safe_attachment_file_name(
        Some(last),
        1,
        "application/octet-stream",
    ))
}

#[cfg(test)]
mod tests {
    use super::{LIFETIME, MAX_UPLOAD_BYTES, MAX_UPLOADS, Uploads, file_name};

    #[test]
    fn an_address_takes_one_file_until_it_expires() {
        let uploads = Uploads::default();
        let id = uploads.prepare("Plan.pdf".into()).expect("id");
        assert_eq!(id.len(), 64);
        assert!(uploads.awaits(&id));
        assert!(uploads.file(&id).is_err(), "nothing was uploaded yet");
        assert!(!uploads.awaits("other"));
        assert_eq!(uploads.fill("other", vec![1]), None);

        assert_eq!(uploads.fill(&id, vec![1, 2]).as_deref(), Some("Plan.pdf"));
        assert!(!uploads.awaits(&id));
        assert_eq!(uploads.fill(&id, vec![3]), None, "one file only");
        assert_eq!(uploads.file(&id), Ok(("Plan.pdf".into(), vec![1, 2])));

        if let Some(past) = std::time::Instant::now().checked_sub(LIFETIME) {
            uploads.0.lock().expect("uploads")[0].since = past;
            assert!(uploads.file(&id).is_err());
        }
    }

    #[test]
    fn drops_the_oldest_uploads_beyond_its_limits() {
        let uploads = Uploads::default();
        let first = uploads.prepare("a".into()).expect("id");
        for _ in 0..MAX_UPLOADS {
            uploads.prepare("b".into()).expect("id");
        }
        assert!(!uploads.awaits(&first));

        let ids: Vec<String> = (0..3)
            .map(|_| {
                let id = uploads.prepare("c".into()).expect("id");
                uploads.fill(&id, vec![0; MAX_UPLOAD_BYTES]).expect("file");
                id
            })
            .collect();
        assert!(uploads.file(&ids[0]).is_err());
        assert!(uploads.file(&ids[1]).is_ok() && uploads.file(&ids[2]).is_ok());
    }

    #[test]
    fn names_files_as_what_they_are() {
        assert_eq!(
            file_name("/Users/a/Angebot 1.pdf").as_deref(),
            Some("Angebot 1.pdf")
        );
        assert_eq!(file_name("C:\\x\\Plan.xlsx").as_deref(), Some("Plan.xlsx"));
        assert_eq!(
            file_name("rechnung\u{202e}fdp.exe").as_deref(),
            Some("rechnungfdp.exe")
        );
        for empty in ["", " ", "..", "a/"] {
            assert_eq!(file_name(empty), None, "{empty:?}");
        }
    }
}
