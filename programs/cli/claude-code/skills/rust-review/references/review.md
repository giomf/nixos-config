# PR review checklist (Rust, std)

Design, principles and the panic/error/ownership baseline come from SKILL.md. This file adds the review workflow and the platform checks SKILL.md doesn't cover.

## Gather context

- Target: PR number/URL (`gh pr view <n>`, `gh pr diff <n>`), branch (`git diff <base>...HEAD`), or the working tree (`git diff HEAD`). Default to the current branch against its merge base with main.
- Read the PR description and linked issue to learn the intent.
- Read every changed file **in full**, plus the modules, trait definitions and callers the change touches. Never judge a hunk without its surroundings.
- Detect the setup: workspace layout, edition, MSRV, features, lint config, async runtime, test layout (unit `mod tests`, `tests/`, doctests, `proptest`/`insta`), whether the crate is a library (public API, semver) or a binary.
- Ask before running anything that compiles. If the user agrees: `cargo clippy --all-targets --all-features -- -D warnings`, `cargo test` for the affected crates, `cargo +nightly miri test` only for changes to `unsafe` code and only if the project already uses miri. Report what you ran. Don't install toolchains to do it.

## Correctness

- Panics: `unwrap`/`expect`, slice indexing `v[i]` and `&s[a..b]` (also panics on non-char-boundary in `str`), integer division by zero, `RefCell` double borrow, `.lock().unwrap()` on a mutex that can be poisoned by a panicking holder (decide the policy; `parking_lot` doesn't poison).
- Integers: `as` casts that truncate or wrap silently (`u64 as u32`, `i64 as usize`, `f64 as i32` saturates) → `try_from` / `checked_*`; arithmetic that overflows in release (wraps) but panics in debug; `usize` underflow in `len() - 1`.
- Errors: `?` losing context (add `.context()` / map to a variant carrying the path or id); `let _ = fallible()` discarding a `Result`; `.ok()` / `unwrap_or_default()` hiding failures; `#[must_use]` results ignored.
- Iteration: `collect::<Result<Vec<_>, _>>()` vs silently filtering errors; `zip` truncating unequal lengths; `HashMap` iteration order assumed stable (output, tests, hashing into signatures).
- Strings: byte length vs char count; `to_lowercase` vs `to_ascii_lowercase` on protocol data; `Path` ↔ `String` lossy conversions (`to_string_lossy`, `display`) used as identifiers; `OsStr` assumed UTF-8.
- `Drop`: ordering of fields matters for guards and handles; errors in `Drop` are lost (`BufWriter` drop swallows flush errors → call `flush()`/`into_inner()` explicitly); no panics in `Drop`.
- Trait impls consistent: `Eq`/`Hash`/`Ord` agree with each other and with `PartialEq`; `Borrow` impls hash the same as the owned type; `Clone` on a handle type means shared or deep — document which.
- `Default` that produces an invalid value; `#[derive(Default)]` on a type with invariants.
- Serde: `#[serde(default)]`, `deny_unknown_fields`, `rename_all` and enum tagging match the wire format; field renames are breaking changes for stored data.

## Unsafe and FFI

- Every `unsafe` block has a `// SAFETY:` comment that actually proves the invariants (aliasing, alignment, initialisation, lifetime, validity of the bit pattern), not a restatement of the call.
- Soundness of the safe wrapper: can any safe caller trigger UB (e.g. via a malicious `Ord`/`Hash`/`Iterator` impl, a panic mid-update, `mem::forget`)?
- `transmute` → `from_ne_bytes` / `bytemuck` / `zerocopy` / pointer casts with checked alignment; `MaybeUninit` instead of `mem::uninitialized`/zeroed for non-zeroable types; `&mut` aliasing via raw pointers; `Send`/`Sync` impls justified.
- FFI: `#[repr(C)]` on shared types, `CString`/`CStr` lifetimes (no `.as_ptr()` on a temporary), ownership of returned pointers documented and freed by the right allocator, panics never unwind across `extern "C"` (use `catch_unwind` or `extern "C-unwind"` deliberately), nullable pointers as `Option<NonNull<T>>` / `Option<&T>`.

## Concurrency (threads)

- Every piece of shared mutable state names its protection; prefer moving data into one owner + channels over `Arc<Mutex<_>>` meshes.
- Lock scope: guard dropped before blocking I/O, callbacks or `.await`; no lock held while calling into user code; consistent lock ordering across multiple mutexes; `RwLock` writer starvation considered.
- Atomics: ordering other than `SeqCst` justified in a comment; no check-then-act across two atomic ops (use `compare_exchange`/`fetch_update`).
- Thread lifetime: `std::thread::scope` over `'static` + `Arc` clones when threads end in the scope; spawned threads joined or deliberately detached with a shutdown path; `JoinHandle` results (panics) checked.

## Async

- No blocking calls on the executor: `std::fs`, `std::thread::sleep`, `std::sync::Mutex` held across `.await`, CPU-heavy loops, blocking DB/HTTP clients → `tokio::fs`, `tokio::time::sleep`, `spawn_blocking`, async clients. A `std::sync::Mutex` *not* held across `.await` is fine and often preferable to `tokio::sync::Mutex`.
- Cancellation safety: futures in `select!` branches or behind timeouts must be cancel-safe (`read_exact`, partially sent frames, `mpsc::Receiver::recv` is fine, `recv_many` into a local buffer isn't). State mutated before an `.await` that may never resume.
- Spawned tasks: `JoinHandle` awaited or deliberately dropped; errors and panics surfaced (not lost in a detached task); `JoinSet`/`TaskTracker` + `CancellationToken` for structured shutdown; no unbounded `spawn` per request without backpressure.
- Channels bounded unless unbounded is argued; a full channel's behaviour (wait, drop, error) is chosen.
- Timeouts on every network operation; retries with backoff and a cap.
- `Send` bounds: futures holding `Rc`/`RefCell`/non-`Send` guards across `.await` in code spawned on a multi-threaded runtime.
- No nested runtimes (`block_on` inside async); runtime built once in `main` (`#[tokio::main]`), not in library code.

## Security

- Untrusted input (network, files, CLI args, env): parsed into validated types at the boundary; sizes bounded before allocating (`Vec::with_capacity(untrusted_len)` is a DoS); recursion depth bounded (nested JSON/serde, recursive enums).
- Path handling: user-controlled paths joined with `Path::join` can escape (`..`, absolute paths replace the base) → canonicalize and check prefix, or reject components; symlink TOCTOU.
- Commands: `std::process::Command` with separate args, never `sh -c` with interpolated strings.
- SQL: query parameters, never `format!` into SQL.
- Secrets: not in `Debug`/`Display`/logs/`tracing` fields (wrap in `secrecy::SecretString` or a newtype with a redacting `Debug`); `zeroize` where the project requires it; files created with restrictive permissions (`OpenOptionsExt::mode`).
- Randomness for security from `rand::rngs::OsRng`/`getrandom`, not seeded RNGs; constant-time comparison for tokens/MACs (`subtle`).
- TLS verification never disabled outside tests; `danger_accept_invalid_certs` flagged.
- Dependencies added: maintained, needed, default features trimmed, no duplicate crate for the same job; `cargo deny`/`audit` config respected.

## Performance

Only where it plausibly matters (hot paths, large data, per-request code). Don't micro-optimise setup code.

- Needless allocation: `clone()`/`to_string()`/`to_vec()` where a borrow works; `String` params that could be `&str`; `format!` in loops; `collect()` into a `Vec` just to iterate again; missing `with_capacity` for known sizes.
- `Cow<'_, str>` where data is usually borrowed and sometimes owned; `Arc<str>`/`Arc<[T]>` for shared immutable data instead of `Arc<String>`.
- Containers: `Vec` + linear search in a hot path; `BTreeMap` where order is unneeded; `HashMap` with default SipHash on hot internal keys (`ahash`/`FxHash` if already a dependency).
- I/O: unbuffered `File`/`TcpStream` reads/writes in loops (`BufReader`/`BufWriter`); `read_to_string` of unbounded input; `println!` in tight loops (lock stdout once).
- Async: `Box::pin`/`dyn Future` per call in hot paths; `Arc<Mutex<_>>` contention where sharding or message passing fits.
- Compile time: heavy generics in widely used APIs; proc-macro dependencies pulled in for one use.

## Design additions

- Module layout: core logic doesn't `use` I/O modules; no cycles between modules or crates; `pub(crate)` by default, `pub` only for real API.
- APIs hard to misuse: newtypes / `Duration` for units, no `bool` parameter traps (use an enum), `impl AsRef<Path>` / `impl Into<String>` only when it helps callers, `#[must_use]` on results and builders, `#[non_exhaustive]` on public enums and structs that will grow.
- Library public API: no leaking dependency types unless deliberate (they become part of semver); `Error` types implement `std::error::Error + Send + Sync + 'static`; `Debug` on all public types; breaking changes called out.
- Explicit state machines (`enum State`) over `bool`/`Option` field combinations.
- Tests: included and covering error paths; deterministic (no wall clock, real network, test ordering, `HashMap` order); fakes via traits, not `#[cfg(test)]` branches inside production logic; property tests for parsers if the project uses `proptest`/`quickcheck`.

## Idiomatic Rust

Hunt non-idiomatic code. Don't report how much the codebase already uses idioms; the user knows the codebase.

- Sentinel values (`-1`, `""`, `0` for "none") → `Option`; `(bool, T)` / out-parameters → `Option<T>` / `Result<T, E>`.
- `match` on `Option`/`Result` that a combinator or `?` expresses (`map`, `and_then`, `ok_or_else`, `unwrap_or_else`, let-else, `if let ... else`).
- Index loops `for i in 0..v.len()` → iterators (`iter().enumerate()`, `windows`, `chunks`, `zip`); manual accumulation → `sum`/`fold`/`any`/`all`/`position`.
- `&String`/`&Vec<T>`/`&Box<T>` params → `&str`/`&[T]`/`&T`.
- `impl From` for conversions instead of ad-hoc `to_x` functions; `TryFrom`/`FromStr` for fallible ones; `Display` instead of `fn to_string`.
- `String` building with `+` in loops → `push_str`/`write!`; `"".to_string()` → `String::new()`.
- `Box<dyn Error>` / `String` errors in libraries → typed enum; manual `impl Error` boilerplate → `thiserror` if already a dependency.
- `lazy_static!`/`once_cell` → `std::sync::LazyLock`/`OnceLock` when MSRV allows.
- Clippy-fixable nits: only report if clippy isn't run in CI; otherwise leave them to clippy.

Ask for the fixes to public API signatures in this PR; leave internal idiom fixes as follow-ups.

## Readability

- Names follow Rust API guidelines (`snake_case`, `UpperCamelCase`, `as_`/`to_`/`into_` cost conventions, no `get_` prefix on getters) and the project's documented conventions. Flag violations in new or moved code.
- Early returns / let-else over deep nesting.
- Doc comments on public items say what and why, with `# Errors` / `# Panics` / `# Safety` sections where they apply; comments explain *why*, no stale or commented-out code.
- Magic numbers named (`const`).

## Report

Verify each finding against the code before reporting; drop anything you can't point to. No nits `rustfmt` or `clippy` would fix. Use the findings format from SKILL.md section 6. Extra tags:

- `bug`: correctness, panics on reachable paths, unchecked errors, lossy casts, async misuse that loses data.
- `unsafe`: unsound or unjustified `unsafe`, FFI ownership.
- `security`: input validation, path traversal, injection, secrets, TLS, randomness.
- `concurrency`: data races via interior mutability, deadlocks, blocking the executor, cancel safety, task lifetime.
- `perf`: clones, allocations, algorithmic complexity in hot paths.
- `style`: idioms and readability.
- `question`: open questions about intent or environment.

Order: `bug`, `unsafe`, `security` and `ownership` first, then `concurrency`, `design`, `perf`, `cost`, `style`, `question`. List questions separately in the terminal report. End with a 2–3 sentence verdict on design quality and merge readiness.

## Posting to GitHub

- Post only when the user passes `--comment` and the target is a GitHub PR. Never post otherwise.
- Always create a **pending** review: `POST /repos/{owner}/{repo}/pulls/{n}/reviews` with `commit_id` and `comments`, and **no `event` field**. Never submit, approve or request changes; the user finishes the review.
- Post every finding, including the ones without a single line (anchor those on line 1 of the file). To add a comment to an existing pending review, use the GraphQL `addPullRequestReviewThread` mutation with the review's `node_id`.
- Start each comment body with its tag: `[bug] …`, `[unsafe] …`, `[design] …`, `[question] …`.
- Keep comments short and follow the repo's rules for PR text (e.g. `AGENTS.md`), but never post a bare fix. Each comment states, in one or two sentences, what is wrong or could be better, why it matters, and the fix. The reader must understand it without opening the code. Not `` `spawn_blocking` `` but `` [concurrency] `load_config` calls `std::fs::read_to_string` inside the request handler, which blocks a Tokio worker thread for every request; use `tokio::fs::read_to_string` or load the config once at startup. ``
- Afterwards, list the review's comments via the API and check the count matches the findings.
