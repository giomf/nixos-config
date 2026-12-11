# Pattern sketches (Rust, std)

Minimal shapes to adapt, not libraries to paste whole. Assumes `thiserror` / `anyhow` / `tokio` only where the sketch says so; use the project's equivalents.

## Trait at the I/O seam (DIP, ISP) with a fake

```rust
use std::time::Instant;

/// Monotonic time source. Never blocks.
pub trait Clock {
    fn now(&self) -> Instant;
}

pub struct SystemClock;
impl Clock for SystemClock {
    fn now(&self) -> Instant { Instant::now() }
}

pub struct RateLimiter<'a> {
    clock: &'a dyn Clock, // dyn: no generic leaking into callers, cost is one vtable call
    interval: std::time::Duration,
    last: Option<Instant>,
}

impl RateLimiter<'_> {
    pub fn allow(&mut self) -> bool {
        let now = self.clock.now();
        if self.last.is_some_and(|l| now - l < self.interval) {
            return false;
        }
        self.last = Some(now);
        true
    }
}

// Test: struct FakeClock(std::cell::Cell<Instant>); advance it manually, no sleeps.
```

## Closed set: enum state machine

```rust
enum Conn {
    Idle,
    Connecting { attempt: u32 },
    Connected { session: Session },
    Closed,
}

enum Event { Start, Ok(Session), Failed, Close }

fn step(state: Conn, ev: Event) -> Conn {
    match (state, ev) {
        (Conn::Idle, Event::Start) => Conn::Connecting { attempt: 1 },
        (Conn::Connecting { .. }, Event::Ok(session)) => Conn::Connected { session },
        (Conn::Connecting { attempt }, Event::Failed) if attempt < 3 => Conn::Connecting { attempt: attempt + 1 },
        (_, Event::Close) | (Conn::Connecting { .. }, Event::Failed) => Conn::Closed,
        (s, _) => s, // ignore events that don't apply in this state
    }
}
// A new state forces every match without a catch-all to be revisited.
```

## Newtype + parse, don't validate

```rust
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub struct Port(u16);

impl std::str::FromStr for Port {
    type Err = ParsePortError;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s.parse::<u16>() {
            Ok(0) => Err(ParsePortError::Zero),
            Ok(p) => Ok(Port(p)),
            Err(e) => Err(ParsePortError::NotANumber(e)),
        }
    }
}

impl Port {
    pub fn get(&self) -> u16 { self.0 }
}
// Everything past the boundary takes `Port`, never re-checks a raw u16.
```

## Typestate (only when misuse is a real bug class)

```rust
use std::marker::PhantomData;

pub struct Unauthenticated;
pub struct Authenticated;

pub struct Client<S> { inner: Inner, _s: PhantomData<S> }

impl Client<Unauthenticated> {
    pub fn login(self, token: &Token) -> Result<Client<Authenticated>, AuthError> {
        self.inner.auth(token)?;
        Ok(Client { inner: self.inner, _s: PhantomData })
    }
}

impl Client<Authenticated> {
    pub fn fetch(&self, id: ItemId) -> Result<Item, FetchError> { self.inner.get(id) }
}
// Calling `fetch` before `login` doesn't compile. Cost: generic in every signature that stores a Client.
```

## Library errors: typed enum (`thiserror`)

```rust
#[derive(Debug, thiserror::Error)]
#[non_exhaustive]
pub enum ConfigError {
    #[error("reading config {path}")]
    Io { path: std::path::PathBuf, #[source] source: std::io::Error },
    #[error("invalid config {path}")]
    Parse { path: std::path::PathBuf, #[source] source: toml::de::Error },
    #[error("missing required key `{0}`")]
    Missing(&'static str),
}

pub fn load(path: &std::path::Path) -> Result<Config, ConfigError> {
    let text = std::fs::read_to_string(path)
        .map_err(|source| ConfigError::Io { path: path.into(), source })?;
    toml::from_str(&text).map_err(|source| ConfigError::Parse { path: path.into(), source })
}
```

## Binary errors: `anyhow` with context

```rust
fn main() -> anyhow::Result<()> {
    use anyhow::Context;
    let cfg = config::load(&args.config)
        .with_context(|| format!("loading {}", args.config.display()))?;
    run(cfg).context("server stopped")
}
// `{:#}` / `{:?}` prints the whole chain; no unwraps in setup.
```

## Composition root instead of globals

```rust
#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let cfg = Config::from_env()?;
    // Every long-lived object is created here once and passed down.
    let db = Db::connect(&cfg.db_url).await?;
    let http = reqwest::Client::new();
    let state = Arc::new(AppState { db, http, cfg });
    serve(state).await
}
```

## Decorator (same trait, wraps another impl)

```rust
pub trait Fetch {
    fn get(&self, path: &str) -> Result<Response, FetchError>;
}

pub struct Retrying<F> { inner: F, attempts: u32 }

impl<F: Fetch> Fetch for Retrying<F> {
    fn get(&self, path: &str) -> Result<Response, FetchError> {
        let mut r = self.inner.get(path);
        for _ in 1..self.attempts {
            match &r {
                Err(e) if e.is_transient() => r = self.inner.get(path),
                _ => break,
            }
        }
        r
    }
}
```

## Channel instead of shared mutable state

```rust
// One task owns the state; others send commands. No Arc<Mutex<_>>, no lock ordering.
enum Cmd {
    Incr(u64),
    Get(tokio::sync::oneshot::Sender<u64>),
}

async fn counter(mut rx: tokio::sync::mpsc::Receiver<Cmd>) {
    let mut total = 0u64;
    while let Some(cmd) = rx.recv().await {
        match cmd {
            Cmd::Incr(n) => total += n,
            Cmd::Get(reply) => { let _ = reply.send(total); } // receiver gone: caller gave up
        }
    }
}
// let (tx, rx) = tokio::sync::mpsc::channel(64); tokio::spawn(counter(rx));
```

## Explicit `finish` instead of fallible `Drop`

```rust
pub struct AtomicWriter { tmp: std::path::PathBuf, dest: std::path::PathBuf, file: std::io::BufWriter<std::fs::File> }

impl AtomicWriter {
    /// Flushes, fsyncs and renames into place. Dropping without calling this discards the write.
    pub fn finish(self) -> std::io::Result<()> {
        let file = self.file.into_inner().map_err(|e| e.into_error())?;
        file.sync_all()?;
        std::fs::rename(&self.tmp, &self.dest)
    }
}
// Drop only removes the temp file (best effort); errors that matter surface from `finish`.
```
