//! Addresses from which clients download attachments of shared mail.
//!
//! A model cannot take in a whole file through a tool result, and the
//! sandboxed app cannot write to a path a client names. So the client gets
//! an address and fetches the file with an ordinary HTTP request. Like the
//! address of an upload it is random, expires, and stands in for the bearer
//! token. Only the id of the attachment is kept; its content is read when it
//! is asked for.

use std::{
    sync::{Mutex, MutexGuard, PoisonError},
    time::{Duration, Instant},
};

/// How long an address can be used, as often as needed.
pub(super) const LIFETIME: Duration = Duration::from_secs(15 * 60);
/// Beyond this number the oldest addresses are dropped.
const MAX_DOWNLOADS: usize = 100;

/// The attachment an address stands for.
#[derive(Clone, Debug, Eq, PartialEq)]
pub(super) struct Download {
    pub(super) attachment_id: String,
    pub(super) file_name: String,
}

#[derive(Default)]
pub(crate) struct Downloads(Mutex<Vec<(String, Instant, Download)>>);

impl Downloads {
    /// The addresses that have not expired.
    fn current(&self) -> MutexGuard<'_, Vec<(String, Instant, Download)>> {
        let mut downloads = self.0.lock().unwrap_or_else(PoisonError::into_inner);
        downloads.retain(|(_, since, _)| since.elapsed() < LIFETIME);
        downloads
    }

    /// Gives the secret part of a new address for `download`.
    pub(super) fn offer(&self, download: Download) -> Result<String, String> {
        let id = super::random_id()?;
        let mut downloads = self.current();
        if downloads.len() >= MAX_DOWNLOADS {
            downloads.remove(0);
        }
        downloads.push((id.clone(), Instant::now(), download));
        Ok(id)
    }

    pub(super) fn get(&self, id: &str) -> Option<Download> {
        self.current()
            .iter()
            .find(|(offered, _, _)| offered == id)
            .map(|(_, _, download)| download.clone())
    }
}

#[cfg(test)]
mod tests {
    use super::{Download, Downloads, LIFETIME, MAX_DOWNLOADS};

    fn download(name: &str) -> Download {
        Download {
            attachment_id: format!("attachment.{name}"),
            file_name: name.into(),
        }
    }

    #[test]
    fn an_address_works_until_it_expires() {
        let downloads = Downloads::default();
        let id = downloads.offer(download("a")).expect("id");
        assert_eq!(id.len(), 64);
        assert_eq!(downloads.get(&id), Some(download("a")));
        assert_eq!(downloads.get(&id), Some(download("a")), "more than once");
        assert_eq!(downloads.get("other"), None);

        if let Some(past) = std::time::Instant::now().checked_sub(LIFETIME) {
            downloads.0.lock().expect("downloads")[0].1 = past;
            assert_eq!(downloads.get(&id), None);
        }
    }

    #[test]
    fn drops_the_oldest_addresses_beyond_its_limit() {
        let downloads = Downloads::default();
        let first = downloads.offer(download("a")).expect("id");
        let second = downloads.offer(download("b")).expect("id");
        for _ in 1..MAX_DOWNLOADS {
            downloads.offer(download("c")).expect("id");
        }
        assert_eq!(downloads.get(&first), None);
        assert_eq!(downloads.get(&second), Some(download("b")));
    }
}
