//! A network stream that gives up when the other side falls silent.
//!
//! A connection that dies without being closed, as after sleep or a change
//! of network, never answers again. Without a limit, a synchronization would
//! wait for it until its own, much longer, time is up.

use std::{
    future::Future,
    io,
    pin::Pin,
    task::{Context, Poll},
    time::Duration,
};

use tokio::{
    io::{AsyncRead, AsyncWrite, ReadBuf},
    time::{Instant, Sleep},
};

/// Fails reads and writes that make no progress for `limit`.
#[derive(Debug)]
pub(crate) struct StallGuard<T> {
    inner: T,
    limit: Duration,
    waiting: Pin<Box<Sleep>>,
    /// Whether `waiting` runs; it starts with the first wait.
    armed: bool,
}

impl<T> StallGuard<T> {
    pub(crate) fn new(inner: T, limit: Duration) -> Self {
        Self {
            inner,
            limit,
            waiting: Box::pin(tokio::time::sleep(limit)),
            armed: false,
        }
    }

    /// Passes on a finished `poll`; a pending one fails once the limit is
    /// reached.
    fn watch<R>(
        &mut self,
        poll: Poll<io::Result<R>>,
        context: &mut Context<'_>,
    ) -> Poll<io::Result<R>> {
        if poll.is_ready() {
            self.armed = false;
            return poll;
        }
        if !self.armed {
            self.armed = true;
            let deadline = Instant::now() + self.limit;
            self.waiting.as_mut().reset(deadline);
        }
        match self.waiting.as_mut().poll(context) {
            Poll::Ready(()) => {
                self.armed = false;
                Poll::Ready(Err(io::Error::new(
                    io::ErrorKind::TimedOut,
                    "the server stopped responding",
                )))
            }
            Poll::Pending => Poll::Pending,
        }
    }
}

impl<T: AsyncRead + Unpin> AsyncRead for StallGuard<T> {
    fn poll_read(
        mut self: Pin<&mut Self>,
        context: &mut Context<'_>,
        buffer: &mut ReadBuf<'_>,
    ) -> Poll<io::Result<()>> {
        let poll = Pin::new(&mut self.inner).poll_read(context, buffer);
        self.watch(poll, context)
    }
}

impl<T: AsyncWrite + Unpin> AsyncWrite for StallGuard<T> {
    fn poll_write(
        mut self: Pin<&mut Self>,
        context: &mut Context<'_>,
        data: &[u8],
    ) -> Poll<io::Result<usize>> {
        let poll = Pin::new(&mut self.inner).poll_write(context, data);
        self.watch(poll, context)
    }

    fn poll_flush(mut self: Pin<&mut Self>, context: &mut Context<'_>) -> Poll<io::Result<()>> {
        let poll = Pin::new(&mut self.inner).poll_flush(context);
        self.watch(poll, context)
    }

    fn poll_shutdown(mut self: Pin<&mut Self>, context: &mut Context<'_>) -> Poll<io::Result<()>> {
        let poll = Pin::new(&mut self.inner).poll_shutdown(context);
        self.watch(poll, context)
    }
}

#[cfg(test)]
mod tests {
    use std::{io::ErrorKind, time::Duration};

    use tokio::io::{AsyncReadExt, AsyncWriteExt};

    use super::StallGuard;

    #[tokio::test]
    async fn fails_when_the_server_falls_silent() {
        let (client, mut server) = tokio::io::duplex(64);
        let mut guarded = StallGuard::new(client, Duration::from_millis(200));
        // Slow answers are fine as long as each comes within the limit.
        let answers = tokio::spawn(async move {
            for _ in 0..4 {
                tokio::time::sleep(Duration::from_millis(80)).await;
                server.write_all(b"x").await.expect("answer");
            }
            server
        });
        let mut buffer = [0; 4];
        guarded.read_exact(&mut buffer).await.expect("four answers");
        let _open = answers.await.expect("server");
        let error = guarded.read_u8().await.expect_err("silence");
        assert_eq!(error.kind(), ErrorKind::TimedOut);
    }
}
