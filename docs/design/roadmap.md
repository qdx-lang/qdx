# Roadmap and Open Proposals

Status: draft architecture map and open proposals, 18 November 2026. This document ties together the open plans in `modules.md`, `performance.md`, `testing.md`, and `docs/content/status.md`, and records unapproved design ideas as proposals only. Nothing in **Open Proposals** is decided.

## How the design documents connect

Today (`tasks -- bench` baseline after the IR round-trip and single-site inlining), `sha256_records` (`62,591,937` instructions) still runs ~3.1x the instructions of `sha256_parameters` (`20,104,078`), `compiler_builds_tasks` runs `102,276,610` instructions, and `std/` uses flat top-level modules except `std/sys`. Across the open design documents, work falls into four connected tracks.

| ID | Item | Source | Depends on | Unlocks / Feeds |
| --- | --- | --- | --- | --- |
| `P1a` | Instruction-class counts & seeded layout mode | `performance.md` | Current emitter (`Step 4`) | Validating <5% optimizations (`P6b`..`P10`) without layout noise |
| `P6b` | Small-callee inlining rule | `performance.md` | ANF IR (`Step 5`), emitter size (`Step 4`) | Removes small shared call overhead before unboxing (validated with `P1a`) |
| `P7` | Record unboxing (worker/wrapper, CPR, read-only) | `performance.md` | ANF IR (`Step 5`) | Closes `sha256_records` vs `sha256_parameters` gap; cuts short-lived allocations |
| `P8` | Dead record reuse, TRMC & loop regions | `performance.md` | `P7` | Constant-stack list building (`std/list.qdx`); fewer heap allocations inside loops |
| `P3b` | Re-measure region exit zeroing & 3x scratch | `performance.md`, `status.md` | `P7`, `P8` | Determines whether zeroing moves to `raw_alloc`/`new_bytes` or widens (`rep stosq`); makes large/frequent regions viable |
| `P9` | Direct IR backend & SSA Linear Scan registers | `performance.md` | `P5`..`P8` | Retires `compiler/ir/raise.qdx` round-trip (~5.3% compile overhead) and operand-stack push/pop traffic |
| `P10` | Condition-proven check elimination | `performance.md` | `P1a`, `P9` | Drops redundant bounds/divisor checks if instruction-class counts justify it |
| `P11` | Deterministic fork-join parallelism | `performance.md` | Heap chunking design (`P9` helpful) | Multi-core `world` steps, parallel compiler/test runs, Merkle-tree scaling (`H2` BLAKE3) |
| `M0` | Recursive `std/` discovery in tooling | `tasks/docs.qdx` | — | Enables `std/crypto/...` or `std/hash/...` submodules without breaking `qdx test` / doc checks |
| `M1` | Local libraries, `build/libs/`, and `qdx.lock` | `modules.md` | `std/sha256.qdx`, `hex_of` (built) | Pinned workspace dependencies; prerequisite for remote packages (`M2`) |
| `M2` | GitHub fetch (DNS, TCP, TLS 1.3, HTTP, gzip, tar) | `modules.md` | `M1`, `std/sys` network calls, `std/sha256.qdx` / X25519 / ChaCha20 | Remote `qdx get`; real forcing case for streaming byte/hash abstractions (`C1`) |
| `T1` | Test result cache (hash reachable decls + embeds) | `testing.md` | — | Fast incremental `qdx test`; makes mutation runs (`T2`) practical at workspace scale |
| `T2` | Mutation runs (`qdx test --mutants`) | `testing.md` | `compiler/checked` (built), benefits from `T1` | Mechanical verification that inline `test` blocks fail on real bugs |
| `T3` | Generated inputs with shrinking & DST | `testing.md`, `status.md` | Seeded PRNG (`E1`) | Property-based and deterministic simulation testing for `engine` and `std` |
| `H2` | **Proposal:** Fast internal hash (`BLAKE2b` / `BLAKE3`) | New proposal | `M0` (`rotate_right_64` already built) | Fast internal fingerprints for `T1` test cache and `E2` world hashing; scales with `P11` (BLAKE3) |
| `C1` | **Proposal:** Static contracts / traits | `status.md`, new proposal | Concrete examples (`M2` streams, `std/sha256`/`H2`, distinct `fixed`) | Generic algorithms beyond `equatable` / `ordered` (`hasher`, `byte_source`, `shown`, `numeric`) |
| `E1` | Engine primitives (component iteration, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | — | Feeds `T3` (PRNG), `C1` (`fixed` usability), and declarative game rules |
| `E2` | World save/load & deterministic world hash | `status.md` | Benefits from `H2` | Cross-machine replay verification and persistence |
| `L1` | **Proposal:** Stdlib & compiler quality-of-life (`sorted` merge sort, `contains` jump, `stdin`, multi-error compiler) | `status.md`, new proposal | — | Fixes $O(n^2)$ library paths and improves compiler ergonomics immediately |

### Cross-track bridges to keep clear

1. **`performance.md` vs `testing.md` / `modules.md`:** Package fetching (`M1` -> `M2`), test caching (`T1`), mutation runs (`T2`), and stdlib improvements (`L1`, `H2`) are **not blocked** by `P7`–`P11`. Compiler performance tracks optimize the same IR/backend underneath them.
2. **IR round-trip vs optimization passes:** All IR optimization passes (`P6b`, `P7`, `P8`) are meant to stabilize on ANF (`compiler/ir/`) **before** `P9` removes `raise.qdx`. Meanwhile, `T2` (mutation runs) intentionally mutates `compiler/checked/` before lowering, so `P9` will not disrupt `T2`.
3. **Regions vs `P7`–`P8` (`P3b`):** Because `region` exit currently zeroes the entire region allocation with `rep stosb` and `moves_blocks` allocates 3x scratch (`compiler/codegen/regions.qdx`), adding `region` around phases whose kept output is close to total allocation or whose lifetime ends right before process exit (`checked_func`, `gen_program`) currently regresses performance. Solving this properly sits after `P7`–`P8` shrink allocations (`performance.md`, Step 3).
4. **External hashes vs internal hashes:** `modules.md` (`M1` `qdx.lock`, `M2` GitHub/TLS) requires SHA-256 (`std/sha256.qdx`) for ecosystem interoperability, and `tasks/benchmarks/sha256_*` remain fixed calibration targets for `P7` and `P9`. Internal consumers (`T1` test cache, `E2` world hash, compiler/build fingerprints) have no protocol lock-in and are free to use a faster software hash (`H2`).

---

## Development Order

Tracks `A`, `B`, `C`, and `D` can advance in parallel where dependencies permit; inside each track, follow the numbered sequence.

### Track A — Compiler & Performance (`performance.md`)
1. **`P1a`:** Add instruction-class breakdown to `--count-instructions` and a seeded code layout mode so sub-5% timing moves can be judged reliably.
2. **`P6b`:** Add the small-callee size rule in `compiler/ir/inline.qdx`.
3. **`P7`:** Implement record unboxing (worker/wrapper, CPR, read-only record scalarization) and measure against `sha256_records` vs `sha256_parameters`.
4. **`P8`:** Implement dead-record reuse, TRMC for list constructors, and loop-carried regions.
5. **`P3b`:** Re-measure `region` exit zeroing (`rep stosb` / allocation-time clearing) and 3x scratch once `P7`–`P8` remove temporary records.
6. **`P9`:** Generate x86-64 directly from ANF IR with SSA linear-scan register allocation, retiring `compiler/ir/raise.qdx`.
7. **`P10` -> `P11`:** Condition-proven check removal (`P10`, only if `P1a` justifies it), followed by deterministic fork-join parallelism (`P11`).

### Track B — Modules, Cryptography & Packages (`modules.md`)
1. **`M0` + `M1`:** Generalize `tasks/docs.qdx:library_sources()` for `std` submodules (`M0`), and build local library pinning (`qdx get/update/verify`, `build/libs/`, `qdx.lock`) using existing `sha256` (`M1`).
2. **`H2` (if pursued):** Add `std/crypto/blake2b` and/or `std/crypto/blake3` under the proposed module convention below, keeping `tasks/benchmarks/sha256_*` untouched.
3. **`M2`:** Add TLS 1.3 (`X25519`, `ChaCha20-Poly1305`), DNS/TCP (`std/sys`), HTTP/1.1, gzip, and tar for GitHub sources. Notice whether `M2` + `H2` expose the concrete streaming interface needed to justify `C1`.

### Track C — Testing (`testing.md`)
1. **`T1`:** Implement hash-based test result caching (`qdx test` skipping unchanged reachable declarations + embedded files). Can start with `sha256` or switch to `H2` once available.
2. **`T2`:** Add `qdx test --mutants <program> <function>` over `compiler/checked/`, leaning on `T1` for speed.
3. **`T3`:** Add seeded generated inputs with shrinking once `E1` settles the engine's deterministic PRNG design.

### Track D — Stdlib, Engine & Language UX (`status.md`)
- **Anytime (`L1` quick wins):** Replace insertion sort in `std/list.qdx:sorted` with merge sort; add a first-byte scan jump in `std/bytes.qdx:contains`; add `stdin` reading in `std/io.qdx`; improve compiler multi-error reporting and stack-overflow behavior.
- **Engine (`E1` -> `E2`):** Component queries, step skip reasons, seeded PRNG, distinct `fixed` type (`status.md`), world freeing, then deterministic world hashing (`E2`, pairing naturally with `H2`) and serialization.
- **Contracts (`C1` proposal):** Revisit static contracts only after concrete implementations (`H2` + `M2` streams + `fixed`) settle the exact signatures needed.

---

## Open Proposals (Not Decided)

Nothing below is settled. These capture concrete options and constraints observed in the current compiler so later work starts from facts.

### Proposal 1 — Module Layout for Cryptography & Fast Software Hashing (`M0`, `H2`)

- **Why not put new algorithms flat in `std/`:**
  - `compiler/workspace/workspace.qdx` (`library_tokens`) loads every `.qdx` file in root `std/` into every compilation unit. Keeping crypto/compression algorithms in root `std/` increases parse/resolve/check cost on every compile even when dead-code elimination (`compiler/ir/reach.qdx`) strips them later.
  - Everything `pub` in root `std/` shares one namespace, forcing long prefixes (`sha256_*` in `std/sha256.qdx`).
- **Submodule constraint from `compiler/resolve/cycles.qdx`:**
  - Subdirectories like `std/crypto/blake3` (or `std/blake3`) already work in `compiler/workspace/workspace.qdx` (`directory_of`) and `compiler/lex/lexer.qdx` (`continues_address`), and are loaded lazily only when addressed via `@...`.
  - However, `cycles.qdx` (`is_outside_the_rule`) only exempts `<...>` internal modules (`<prelude>`, `<world runtime>`, `<test runtime>`), **not** `std`. Therefore dependencies must stay strictly one-way: `std/crypto/*` may call helpers in `std/` (`little_endian`, `hex_of`, `slice`, `reversed`), provided `std/` never calls back into `std/crypto/*`.
- **Proposed convention (open):**
  - Keep root `std/` for core language data types and OS wrappers (`bytes`, `list`, `map`, `maybe`, `io`, `process`).
  - Place hashing, MAC, cipher, and key-exchange modules under `std/crypto/<alg>/` (or flat `@std/<alg>` if shorter addresses outweigh directory grouping), sharing identical function/type names per role, e.g. `hash(...)`, `hasher`, `init(...)`, `with_bytes(...)`, `digest(...)`, and `keyed(...)` where applicable.
  - Keep existing `std/sha256.qdx` (a wrapper in `std/` could only call `@std/crypto/sha256` without a module cycle if `std/crypto/sha256` used no root `std/` helpers, like `std/sys`) and leave `tasks/benchmarks/sha256_*` unchanged as compiler optimization baselines.
- **Software hash candidates:**
  - **`BLAKE2b`:** Uses native 64-bit `int` arithmetic (no `& 0xffffffff` masking per operation, unlike `std/sha256.qdx`), single-instruction `rotate_right_64` (already built in), little-endian memory order, and 12 rounds over 128-byte blocks — an ideal fit for scalar single-core `qdx` today.
  - **`BLAKE3`:** 7 rounds (32-bit ARX) and a 1 KB chunk Merkle tree. Lower scalar word utilization without SIMD today, but scales linearly across cores once `P11` (deterministic parallelism) lands and unifies single-shot, keyed, and extendable outputs.

### Proposal 2 — Static Contracts / Traits Adapted to `qdx` (`C1`)

- **Timing / trigger question:** Decide whether to prototype contracts now (before two concrete implementations exist) or wait until `H2` (two hashers) and `M2` (streams: files, `bytes`, TLS, gzip) expose real shared signatures (*Rule of Three*). Two constraints (`equatable`, `ordered`) are currently hardcoded in `compiler/check/instances.qdx`.
- **Proposed design principles ("gold standards" fit for `qdx`):**
  1. **Static monomorphization only (no `dyn` / vtables):** `compiler/codegen/regions.qdx` (type-specific copy/scan) and structural `==`/`<` require knowing every concrete type at compile time, and `qdx` intentionally omits function values (`docs/content/differences.md`). Any user-defined contract should generalize `[T: ordered]` via `compiler/check/instances.qdx` monomorphization, keeping zero indirect call overhead and preserving finite-instantiation termination (`docs/content/language.md`).
  2. **Strict coherence (zero collisions):** Match `qdx`'s module rule ("collisions must be impossible"): an implementation of contract `C` for type `T` should only be legal in the directory defining `T` or the directory defining `C` — never in a third directory. That guarantees at most one implementation per `(Type, Contract)` pair workspace-wide.
  3. **Pure value-returning signatures (no `&mut` / method-call syntax):** `qdx` values are immutable and dot syntax reads fields only. Contract functions should take and return values (`with_bytes(state: self, data: bytes) -> self`, `digest(state: self) -> bytes`), extending the spirit of `pub opaque ... ordered as map_entries` in `std/map.qdx`.
  4. **Small, orthogonal contracts:** Keep small capability contracts (`hasher`, `byte_source`, `shown`, `numeric` if `fixed` becomes distinct) rather than large bundles, preserving the existing `union` + `match` pattern (`differences.md`) whenever a closed set of 2–3 choices is known statically.

### Proposal 3 — Region Exit Overhead (`P3b`)

- Empirical profiling during the compiler refactor showed zero-copy validation regions (`int`/`bool` return, ~8–500 KB used, `0` bytes kept) succeed cleanly, whereas regions around `checked_func` (`+5.72M` insns) and `gen_program` (`+18.45M` insns, `+2,983` page faults on `6.1 MB` used / `60 KB` kept) hurt performance due to `rep stosb` clearing on exit and 3x scratch reservation.
- Keeping regions scoped to multi-phase work with tiny kept outputs until `P7`–`P8` (`P3b`) avoids regressions; when `P3b` runs, evaluate `rep stosq` and allocation-time zeroing (`raw_alloc` / `new_bytes`) per `performance.md`.

### Proposal 4 — Stdlib & Ergonomics Quick Wins (`L1`)

- Replace $O(n^2)$ insertion sort in `std/list.qdx:sorted` with merge sort (`docs/content/status.md` Known problems).
- Speed up `std/bytes.qdx:contains` by jumping to occurrences of the first byte with `index_of_byte` before calling `starts_at`.
- Address remaining `docs/content/status.md` gaps as capacity allows: `stdin` reading in `std/io.qdx`, distinct `opaque fixed` type + overflow handling in `engine/fixed.qdx`, and multi-error compiler diagnostics.
