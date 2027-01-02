# Canonical Code Formatter (`F1`)

Status: proposed 30 November 2026. It was written before `std/fmt` became the module that turns values into text, so the formatter needs another folder. Where this document says `std/fmt`, read that folder, whose name is open.

## Motivation

qdx enforces one form for each construct (`docs/content/internals/reasons.md`), has no comments, and forbids trailing commas except in a one-element tuple such as `(i64,)`, where the comma is required. That makes canonical formatting unusually clean, since there is no comment-attachment trivia to preserve and no optional comma to decide on.

At the same time, formatting rules, line-breaking heuristics and CLI options evolve much faster than the compiler's core stages. Keeping the compiler minimal means the compiler itself holds only a small, stable bridge, while all formatting rules live in `std/fmt`, just as `qdx test` delegates test execution and reporting to `std/test`.

## Requirements

1. **Zero configuration, one canonical form.** No config file and no style flags. Every valid qdx file has one canonical formatting, so human and agent edits produce minimal, consistent diffs.
2. **Minimal compiler bridge.** The compiler piece (`compiler/fmt/`) depends only on `workspace`, `qdx_lexer`, `parse` and `source`, never on `resolve`, `check`, `ir` or `codegen`. It exposes only the flat token stream from `compiler/lex` (whose token kinds rarely change). Adding new language syntax does not require editing the compiler bridge.
3. **Live-editable `std/fmt` with fast cached runs.** Editing `std/fmt` takes effect on the next `qdx fmt` run without rebuilding `bootstrap/qdx`, while steady-state runs execute in milliseconds with zero compilation.
4. **Safety and idempotence.**
   - Syntactically invalid files are refused before any file is modified.
   - `fmt(fmt(x)) == fmt(x)` (idempotent).
   - `parse(fmt(x)) == parse(x)` (preserves program meaning and literal spellings such as `'a'`, `0xFF`, `1_000_000`).

## Architecture

### 1. Compiler bridge (`compiler/fmt/`)

`compiler/fmt/` is a thin command module (matching `compiler/test/` and `compiler/test/bench/`):

1. **Discovery & validation:** Resolves the target `.qdx` files (or reads `--stdin`), lexes each file with `qdx_lexer`, which keeps the spaces, and validates syntax with `compiler/parse`.
2. **Cached `std/fmt` executable (`build/fmt/`):**
   - Computes a content-addressed BLAKE3 key from the compiler binary hash and the reachable source files of `std/fmt` (reusing the same caching pattern as `compiler/test/cache/`).
   - On a cache hit, runs the cached executable in `build/fmt/` directly, with no compilation.
   - On a cache miss (first run or after editing `std/fmt`), compiles `std/fmt` once, writes the executable to `build/fmt/`, and runs it. `qdx clean` removes `build/fmt/` along with the rest of `build/`.
3. **Stable token handoff:** Passes the flat token list (`kind`, `at` with `line`/`col`, `written`) to the `std/fmt` process (encoded via the prelude's `Encode`/`Decode` format) and receives the formatted bytes back.

Because the bridge only hands over the variants of `TokenKind`, the compiler-side code stays small and stable even as the language and `std/fmt` grow.

### 2. Formatter library (`std/fmt`)

`std/fmt` holds all formatting logic and can be tested directly with `qdx test std/fmt`:

- **Wadler-Lindig pretty-printer (`doc`, `group`, `nest`, `line`, `render`):** General-purpose, pure pretty-printer that lays out expressions on one line when they fit the target width and breaks them cleanly when they exceed it.
- **Canonical qdx style (matching the existing codebase):**
  - 2-space indentation, LF line endings, single trailing newline.
  - Target line width justified from the measured line-length distribution of `compiler/` and `std/` (around 100 columns).
  - `test` declarations attached directly below their `fn` with no blank line, and one blank line separating all other top-level declarations.
  - Broken binary chains (`and`, `or`, `++`) and dot chains (`.method(...)`) place the operator or `.` at the start of the continuation line.
  - Literal spellings (`'a'`, `0xFF`, `1_000_000`, string escapes) preserved verbatim from each token's `written` field.

## CLI

```sh
qdx fmt [<path>...]           # format .qdx files or directories in place (default: .)
qdx fmt --check [<path>...]   # exit 0 if formatted, exit 1 listing unformatted files (CI / lefthook)
qdx fmt --stdin               # read source from stdin, write formatted source to stdout (editors)
```

Exit status follows `docs/content/reference/commands.md`: `0` on success, `1` on syntax error or `--check` mismatch, `2` on invalid command-line usage.

## Phased Implementation Plan

1. **Phase 1 (`std/fmt` core).** Implement the Wadler-Lindig `doc` renderer and token-stream formatter in `std/fmt`, with unit tests covering every construct, idempotence (`fmt(fmt(x)) == fmt(x)`), and round-trip literal preservation.
2. **Phase 2 (`compiler/fmt/` bridge & BLAKE3 cache).** Add the `qdx fmt` subcommand, `build/fmt/` executable cache, token handoff, `--check`, and `--stdin`.
3. **Phase 3 (workspace check).** Verify `parse(fmt(x)) == parse(x)` across `compiler/`, `std/` and `tasks/`, and wire `qdx fmt --check` into `lefthook.yml` / CI once the style is settled.
