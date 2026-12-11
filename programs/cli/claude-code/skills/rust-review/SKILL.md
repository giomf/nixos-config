---
name: rust-review
description: Review Rust pull requests, branches, commits or diffs for std applications, services, CLIs and libraries (not no_std/embedded), covering correctness, ownership and borrowing, error handling, unsafe, concurrency and async, security, performance and software design (SOLID, YAGNI, value semantics, traits vs enums vs dyn, newtypes, typestate). Use when the user asks to review a Rust PR or Rust changes, or says "rust review", "review this Rust", "code quality" on a Rust project, or invokes /rust-review.
---

# Rust PR Review (std, non-embedded)

Review Rust changes against this guide. Sections 1–5 are the design criteria; `references/review.md` holds the review workflow and the platform checks (bugs, unsafe, concurrency, async, security, performance).

Design is about managing dependencies so code stays easy to change and test. The borrow checker enforces memory safety, not good design: ownership must still be simple, and every `clone`, `Arc`, `RefCell` and `unsafe` must earn its place.

## 1. Baseline rules

Flag every violation in the diff, and never propose one in a fix:

- **No panics on recoverable paths.** `unwrap`/`expect`/indexing/`panic!` only where the invariant is proven locally (and `expect` says why), in tests, or in `main` setup. Input, I/O, parsing, network and config failures return `Result`. Libraries never panic on caller input.
- **Errors follow the project's policy.** Detect it first (`thiserror`, `anyhow`/`eyre`, `snafu`, hand-written enums). Libraries return typed errors (an enum the caller can match); binaries may use `anyhow` with `.context()`. No `Box<dyn Error>` in a library's public API without reason, no `String` as an error type, no errors swallowed with `let _ =` or `.ok()` without a comment.
- **Ownership in the signature.** Take `&T`/`&str`/`&[T]` to read, `&mut T` to modify, `T` by value to consume or store. No `clone()` to silence the borrow checker where a borrow or a restructure would do. `Rc`/`Arc` only for genuinely shared lifetime; `RefCell`/`Mutex` interior mutability only when `&mut` can't be threaded through.
- **`unsafe` is minimal, encapsulated and justified.** Every `unsafe` block has a `// SAFETY:` comment stating which invariants hold and why; every `unsafe fn` and unsafe trait documents its contract under `# Safety`. A safe wrapper must be sound for *all* safe callers. No `unsafe` for performance without a measurement.
- **No lint silencing without reason.** `#[allow(...)]` (prefer `#[expect(...)]` on Rust ≥ 1.81) carries a comment; no crate-wide `allow` added by the PR.

## 2. Read the project first

Before recommending anything:

- **Agent instructions (mandatory):** read the repo's agent entry point: `AGENTS.md`, `CLAUDE.md`, or whatever file the project or user named as the jump-in point, plus any files it links to. Its rules override the defaults in this guide. Turn every coding rule in those files (naming, documentation, error policy, formatting) into a check on the diff. If none exists, say so in the review.
- **Edition and MSRV:** `edition` and `rust-version` in `Cargo.toml` (workspace and crate), `rust-toolchain.toml`. Don't suggest features newer than the MSRV (let-else 1.65, `LazyLock` 1.80, `#[expect]` 1.81, async fn in traits 1.75).
- **Lints:** `[lints]` / `[workspace.lints]` in `Cargo.toml`, `clippy.toml`, `#![deny/warn(...)]` at crate roots, `rustfmt.toml`, `deny.toml`.
- **Crate kind:** library (public API, semver, docs) or binary (app, service, CLI). Library rules are stricter: typed errors, no panics, no global state, minimal dependencies and features.
- **Dependencies:** reuse what's already in `Cargo.toml` (`tokio`, `serde`, `thiserror`, `anyhow`, `tracing`, `clap`, `itertools`, `bytes`, …) before suggesting hand-written code. Never add a dependency without asking. If the project is async, its runtime's rules apply.
- **Existing conventions:** reuse the project's error types, newtypes, logging (`tracing` vs `log`), test helpers and module layout before introducing new ones.

## 3. Principles

SOLID, applied to traits, generics and enums as much as to modules:

- **SRP / separation of concerns:** isolate what changes for different reasons (domain logic vs I/O vs OS calls vs formatting). I/O sits at the edge; the core is plain functions on plain data, testable without a filesystem, network, clock or runtime ("functional core, imperative shell").
- **OCP:** add new variants without editing existing code, using the mechanism from section 4 that fits whether the set of variants is open or closed.
- **LSP:** every implementor of a trait honours its *semantic* contract, not just its signature: blocking or not, cancel safety, thread safety, units, which errors it returns and when. Document it on the trait. A fake that never fails, or an `async fn` impl that blocks the executor, breaks LSP even though it compiles.
- **ISP:** traits ask only for what the user calls. Small traits (`Read`, `Write`, `Display`) beat a 12-method `Storage` trait; a function that only reads takes `impl Read`, not `&mut File`.
- **DIP:** high-level logic depends on a trait it owns, not on a concrete client, DB or OS type. The I/O boundary (filesystem, sockets, clock, HTTP, DB) is the canonical seam: production injects the real thing, tests inject a fake.

Beyond SOLID:

- **Design for change, not for every change:** separate the aspects that are *expected* to vary (storage backend, transport, output format). Don't add seams on speculation.
- **YAGNI:** build only what a current requirement needs. Flag speculative generality: traits with one impl and no test fake, generic parameters with one instantiation, unused cargo features, builder types for structs with two fields, config knobs nobody sets, "for later" hooks. Deleting them is the fix.
- **DRY:** one source of truth for constants, protocol definitions and defaults (`const`, enums, `Default`). Don't DRY with macros what a function or generic does.
- **Value semantics:** plain owned data (`#[derive(Clone, Debug, PartialEq)]` structs and enums) over graphs of `Rc<RefCell<_>>` / `Arc<Mutex<_>>`. If shared mutable state appears, ask whether an owner + messages (channels) or passing `&mut` would remove it.
- **Make illegal states unrepresentable:** enums over flag combinations and `Option` soups, newtypes over primitive obsession (`UserId(u64)`, not `u64`), typestate only when misuse is costly and the state set is small, parse-don't-validate at trust boundaries (`TryFrom`/`FromStr` into a validated type).
- **Non-intrusive design:** blanket impls and extension traits let existing types (including foreign ones) fit in; mind the orphan rule and use a newtype when it bites.

## 4. Decision guide

### Polymorphism: pick the first row that fits

| Situation | Mechanism |
|---|---|
| Closed, known set of alternatives (messages, states, commands, AST nodes, config shapes) | **`enum` + `match`** (exhaustive; a new variant is a compile error everywhere it matters) |
| Behaviour fixed at compile time, one type per call site | **Generics** with trait bounds / `impl Trait` (static dispatch) |
| Open set, needs runtime heterogeneity (`Vec` of mixed types, plugin, runtime-selected backend) | **`Box<dyn Trait>`** / `Arc<dyn Trait>` (trait must be dyn-compatible) |
| Same, but non-owning, passed down the stack | `&dyn Trait` / `&mut dyn Trait` |
| Shared default behaviour | Default methods on the trait; never emulate inheritance with `Deref` |

Adding **operations** often while types stay fixed → `enum` (new `match` is cheap). Adding **types** often while operations stay fixed → trait + generics or `dyn`.

Generics vs `dyn`: generics are faster and inline but cost compile time and binary size and infect every caller's signature. `dyn` is one vtable call, keeps signatures simple and is fine outside hot loops. Don't make a type generic over a backend just to unit-test it if `&dyn Trait` would do.

### Callbacks and behaviour injection (Strategy, Command)

| Situation | Use |
|---|---|
| Called during the call, not stored | `impl Fn(..)` / `impl FnMut(..)` parameter (or `&dyn Fn` to cut monomorphisation) |
| Stored, one concrete type known to the owner | Generic field `F: Fn(..)` |
| Stored, heterogeneous or swapped at runtime | `Box<dyn Fn(..) + Send + Sync>` (`+ 'static` if it outlives the scope) |
| Crosses threads/tasks | Same, with `Send` (+ `Sync` if shared); prefer sending messages over a channel to calling back into foreign state |

### Other patterns

- **Global state / Singleton:** avoid. Build services in a **composition root** (`main` or the app's setup fn) and pass them down (`&T`, `Arc<T>`, or an `AppState` struct). `static`s with `LazyLock`/`OnceLock` only for truly process-wide, immutable things (compiled regexes). Libraries never require init of a global.
- **Builder:** only for types with many optional fields or validation across fields; otherwise a struct literal with `..Default::default()`.
- **Newtype:** for units, IDs, validated strings and to implement foreign traits; derive or forward only what's needed.
- **Typestate:** `Connection<Open>` vs `Connection<Closed>` when calling the wrong method in the wrong state is a real bug class; not for every state machine (use an `enum` state there).
- **Observer:** prefer channels (`mpsc`, `broadcast`, `watch`) over registries of callbacks; a dropped receiver is the unsubscribe.
- **Decorator / Adapter:** a wrapper implementing the same trait (`Retrying<C: Client>`), or a newtype that makes a foreign type implement your trait, keeping its crate out of the core.
- **RAII guards:** cleanup in `Drop` (temp dirs, locks, spans); never rely on `Drop` for anything that must report an error (flush, commit): give it an explicit `fn finish(self) -> Result`.

## 5. Every abstraction has a price

For every abstraction the PR introduces (trait, generic parameter, `dyn`, macro, newtype, typestate, builder, module split), and every one you suggest, check:

- **Why it earns its place:** ≥2 real impls, a test seam, a crate/process/I/O boundary, or a bug class it rules out.
- **What it costs:** compile time and binary size (monomorphisation, proc macros), generic bounds leaking into every caller, lost readability (macros, lifetimes in public types), allocations and indirection in hot paths.

If the case is weak, report it as `cost` with the plain alternative. Likewise, don't suggest a new seam without stating its price.

## 6. How to review

Load `references/review.md` and follow it. Start the review with a summary of what the changes do, in no more than 10 sentences. Then output a findings list, most severe first:

```
[tag] file:line: problem → suggested fix (one line why)
```

`ownership` = breaks section 1 (panics, error policy, ownership in signatures, `unsafe` hygiene, lint silencing). `design` = a principle from section 3 or a mismatch with section 4. `cost` = an abstraction whose price in section 5 isn't justified. `review.md` adds `bug`, `unsafe`, `security`, `concurrency`, `perf`, `style` and `question`. Close with the one or two changes that matter most.

Never post to GitHub unless the user passes `--comment`; then always as a **pending** review, never submitted (see "Posting to GitHub" in `references/review.md`).

## 7. References

Load `references/patterns.md` when a suggested fix needs one of these patterns. It has sketches: trait seam with a fake, enum state machine, newtype + parse-don't-validate, typestate, library error enum with `thiserror`, `anyhow` context in binaries, composition root, Decorator, channel instead of shared state, explicit `finish` instead of fallible `Drop`.
