# Roadmap and open proposals

Status: draft, 25 November 2026. This file ties together the open plans in `modules.md`, `performance.md`, `parallelism.md`, `arrays.md`, `testing.md`, `reflection.md`, `stack.md`, `patterns.md` and `docs/content/status.md`, and collects design ideas whose open proposals are not yet approved. Nothing marked open under "Proposals" is decided.

Every track follows the rule under Reasons for the rules in `docs/content/internals.md` that the compiler knows a small, fixed set of primitives and that features are written in `core`, `std` or `engine` on top of them. Work that would teach the compiler one library's feature is redesigned as a general primitive and library code, and the compiler should shrink over time while the libraries grow.

## How the design files connect

As of the finished register backend, unrolling, matching in place, loop regions and union results in registers, `tasks -- bench` counts `5,550,023` instructions for `sha256_records` against `5,572,525` for `sha256_parameters` (about 0.996x here and 0.91x on 16 MiB alone), `40,166,584` for `sha256_lists`, `7,001,382` for `allocation` and `127,866,661` for `compiler_builds_tasks`. The open and recently completed work falls into the tracks below.

| ID | Item | Source | Depends on | Enables |
| --- | --- | --- | --- | --- |
| `P1a` | Instruction-class counts in `--count-instructions` and seeded layout mode (`--layout-seed`), built | `performance.md` | none for class counts; `K1` (built) for `--layout-seed` | Judging changes under 5% without layout noise |
| `P7` | Record unboxing, built, with read-only records, worker/wrapper, records returned as fields and union results in registers | `performance.md` | ANF IR (Step 5), `P9` | Closed the `sha256_records` vs `sha256_parameters` gap; a `result` that costs a correct run nothing (`G1`) |
| `P8` | Reuse and loops, built, with filling cells in place, unrolling over fixed values and written shapes, and loop regions | `performance.md` | `P7`, `P9` | `sha256_records` at 82 instructions a byte and `sha256_lists` at 0.29x CPU time; constant-heap loop state |
| `P3b` | Region exit with no clearing and 2x scratch, built, clearing moved to `new_bytes` and `raw_alloc` | `performance.md`, `status.md` | `P7` (records built), `P8` (built) | Large and frequent regions are usable |
| `P9` | The register backend, built, with ten value registers and one frame, CPR, live ranges by branch, direct self tail calls, 32-bit masks, masked sums in 32-bit instructions, fewer register moves, matching in place and x1 | `performance.md` | none | The SHA-256 target of `performance.md`, 40 instructions a byte; closes the `sha256_records` gap with CPR |
| `D1` | A stack that grows on a fault with no check per call and general tail calls, built on Linux, with Windows and worker stacks left | `stack.md` | `P7`, `P8`, `P9` | Recursion limited only by memory; functions that call each other last run forever in constant stack |
| `P7b` | Pointer-free records returned in registers out of `region` (zero evacuation) | `performance.md` | `P7`, `P3b` (both built) | Eliminates the hidden `region` vs `P7` barrier in `sha256`, `blake3` and `engine` |
| `V1` | Dynamic contiguous arrays (`vec[T]`), built with `t_vec`, 7 primitives, regions, `core/vec.qdx` and `compiler/ir/unique.qdx` static uniqueness in-place updates | `language.md`, `library.md`, `internals.md` | `S2` step 1 (`layout.qdx`, built) | $O(1)$ indexed growable buffers (210M push/s, 204M zero-alloc update/s); enables `Proposal 4` (worlds in `engine/`), `M2` codecs and $O(1)$-split `P11` parallelism |
| `P10` | Condition-proven check removal (deferred after `P1a` showed `div` at 0.003% and `sha256` branches at 1.1%) | `performance.md` | `P1a` (built), `P9` (built) | Drops redundant bounds checks once `M2` codecs or `A1` arrays justify it |
| `P11` | Deterministic fork-join parallelism (`join(f, g)` over shared atomic heap chunks and per-worker stacks) | `parallelism.md`, `stack.md` | `F1b` (built), `D1` worker stacks | Multi-core `world` steps, parallel `tasks -- check`, 10+ GiB/s BLAKE3 (`H2`) |
| `S2` | First-class 256-bit integer SIMD family (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4` via `t_simd(elem: int_kind)`), VEX/`ymm` backend, inline `ymm` fields in records/unions/lists/`vec[V]`/regions, `core/simd.qdx`, `u8x32` `bytes.contains` and 8-way AVX2 BLAKE3 (**2.03 GiB/s**, `6.29 insn/B`, `112 B` heap), built | `language.md`, `library.md`, `internals.md` | `P9` (built), `x1` (built) | 2+ GiB/s single-core BLAKE3, 32 B/iter `bytes.contains`, vectorized SHA-256/ChaCha20, multi-word foundation for `A1` |
| `A1` | Proposal: fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | `S2` (multi-word layout) | Flat $O(1)$ indexed buffers without 25-parameter flattening or `list` overhead |
| `F1a` | Function values, built, with `fn(A) -> B`, BLAKE3 content identity (`compiler/hash`), the primitives `function_hash`, `function_hash_at` and `function_at`, `core/function.qdx`, indirect calls, and copies for named function arguments | `language.md`, `internals.md` | `H2` (built) | The test list of `S1`; `sorted_by` and other caller choices |
| `F1b` | Closures (`|a, b| ...`), built with positional captures, descriptor `block_size`/`scan_fn` in regions, traits over captures, reachability-checked capture traits, capture unboxing during specialisation, and `core` higher-order functions (`mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `sorted_by`, `mapped_err`) | `language.md`, `internals.md` | `F1a` | `mapped`, `sorted_by` and callbacks with captured values |
| `R1` | Traits, reflection, derived comparison, notes (`#[key = value, flag]`, `core/note.qdx`, `field.notes`, `type_notes`, `case_notes_at`, `case_notes`) and compile-time refusals (`refuse(message)`), all built | `reflection.md`, `language.md` | none | `K1`'s parser in `std`; hash for `T1` and `E2`; serialization for `E2`; `show`; comparison in `core`; generic traversal in compiler passes |
| `K1` | Command lines as `command_line` in `std/cli`, built over unions/records with notes and refusals, with `compiler/main.qdx` and `tasks/main.qdx` moved onto it | `library.md`, `commands.md` | `R1` (built), `G1`, `G2` | Typed commands, derived help and errors for the compiler, `tasks/` and every qdx tool; the `--layout-seed` option of `P1a` |
| `S1` | Tests as library code, built, with `program_tests()` giving a list of `test_case` records, `reported`, `outcome` and claim helpers in `core/report.qdx`, `run_tests@std/testing`, world `impl`s of `shown` and `reported`, and `--tests`, `compiler/runtime/tests.qdx` and `compiler/check/runner.qdx` deleted | `testing.md`, `internals.md` | `F1a` | A compiler with no test runtime, no printers and no test entry point |
| `M1` | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | `std/crypto/sha256`, `hex_of` (built) | Pinned workspace dependencies; needed before remote packages (`M2`) |
| `M2` | GitHub fetch (DNS, TCP, TLS 1.3, HTTP, gzip, tar) | `modules.md` | `M1`, `G1`, `G2`, `core/sys` network calls, `std/crypto/sha256`, X25519, ChaCha20 | Remote `qdx get`; a real case for streaming byte and hash interfaces (`R1`) |
| `T1` | Test result cache, built, with two-tier BLAKE3 semantic cache (`build/test/results.bin`), directory stat manifest (`build/test/dirs.bin`), IR/codegen pruning for cached tests, and `--no-cache` | `testing.md` | `H2` (built) | Incremental `qdx test` (~33 ms warm workspace); makes mutation runs (`T2`) affordable on the whole workspace |
| `T2` | Mutation runs (`qdx test --mutants <program> <function>`), built over `compiler/checked/` with BLAKE3 `results.bin`/`mutants.bin` caching, early-exit and timeout protection | `testing.md` | `compiler/checked` (built), `T1` (built) | Checks that inline `test` blocks fail on real bugs |
| `T3` | Generated inputs with shrinking, and DST | `testing.md`, `status.md` | Seeded PRNG (`E1`) | Property tests and deterministic simulation tests for `engine` and `std` |
| `H2` | Fast internal hash (`std/crypto/blake3`, built) | `library.md`, `performance.md` | none (`G2` `u32` and `rotate_right` built) | Content hashing for `F1a`, `T1` cache and `E2` world hashing; scales with AVX2 and `P11` |
| `E1` | Engine primitives (component iteration, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | Proposal 4 decision (`R1`) | PRNG for `T3`, `fixed` for `R1`, declarative game rules |
| `E2` | World save/load and deterministic world hash | `status.md` | Faster with `H2` | Replay checks across machines; persistence |
| `R2` | Reflection over declarations, starting with the program's tests | `reflection.md` | `R1` | Finding functions by their notes; could give `S1`'s test list without `program_tests()` |
| `L1` | Proposal: library and compiler fixes (`sorted` merge sort, `contains` jump, `stdin`, multiple compiler errors) | `status.md`, new proposal | none (`stdin` after `G1`) | Removes $O(n^2)$ library paths; better compiler errors |
| `U1` | Record updates (`value with { field: expr }`), built, desugared in the checker to `k_make` and used across `compiler/` | `status.md` | none | Concise field updates on records without copying unchanged fields or repeating module addresses |
| `U2` | Or-patterns in `match` arms (`a() \| b() => expr`), built with shared arm bodies in IR and codegen and used across `compiler/` | `status.md` | none | Collapsed repetitive `match` arms across 39 `compiler/` files, cutting `compiler_builds_tasks` to 0.935 of its instructions and shrinking the compiler binary by 14.7% |
| `U3` | Nested union patterns (`found(d_record(decl))`), compiled to `k_switch` decision trees in the checker | `patterns.md` | `U2`; re-evaluated after `G1` and `F1b` | Collapses nested `match` blocks on `maybe`, `result` and `list` if remaining counts after `G1` and `F1b` justify a pattern-matrix compiler |
| `G1` | Errors as values, built, with `result`, `unit`, `?`, error unions passed on by their cases, `main` giving a `result`, and `parse`, `decode`, `std/io` and `std/process` returning results | `status.md` | Union results in registers (`P7`) | Programs that handle a missing file or bad input; `parse` for `G2` |
| `G2` | Fixed-width integers, built, with literals typed by unification, closed traits, overflow checks and `core/integer.qdx` | `status.md` | `G1` | Width in the type; `u32` SHA-256 with no masks, at 0.866 of the cycles; byte readers for every width |

### Dependencies between tracks

1. Package pinning (`M1`), test caching (`T1`), mutation runs (`T2`), fast hashing (`H2`), or-patterns (`U2`), reflection (`R1`) and the pure-library parts of `L1` do not have to wait for `P7` to `P11`, because the performance work only changes the IR and backend underneath them (`U2` touches only `v_switch` arm emission in `compiler/codegen/emit.qdx`, independent of `P7` step 8). By contrast, `K1` and `M2` depend on `G1` and `G2`, `stdin` in `L1` waits for `G1`, `U3` waits for `U2` and is re-evaluated after `G1` and `F1b` settle, and `E1` waits for the Proposal 4 decision once `R1` settles what reflection can express.
2. CPR (`P7`) finishes on top of `P9`'s direct emitter, and `P8` is built. `T2` mutates `compiler/checked/`, which sits before lowering, so `P9` leaves it unaffected. `U1` desugars in the checker, so `P7` and `P9` optimise the records it builds without IR changes.
3. `P3b` is built: region exit clears nothing, the evacuation takes 2x scratch with a bitmap for forwarding, and `new_bytes` and `raw_alloc` clear what they read before writing.
4. `M1` (`qdx.lock`) and `M2` (GitHub, TLS) need SHA-256 (`std/crypto/sha256`) to agree with outside tools, and `tasks/benchmarks/sha256_*` stay fixed as calibration targets for `P7` and `P9`. Internal users such as `F1a`'s content hashes, the `T1` cache, the `E2` world hash and compiler or build fingerprints have no protocol to match, so they use BLAKE3 (`H2`).

## Development order

Work proceeds in four phases, while steps inside each track follow their numbered order.

1. **Backend core.** Built: `P7` finished with union results in registers, `D1` (the growing stack and general tail calls) on Linux, and `P3b` (region exit with no clearing and 2x scratch).
2. **Language core.** Built: `U1` (record updates), `U2` (or-patterns), `G1` (errors as values), `G2` (fixed-width integers), `H2` (BLAKE3), `F1a` (content-addressed function values), `F1b` (closures, reachability-checked capture traits, capture unboxing, and `core` higher-order functions), and `S1` (tests as library code in `core/report.qdx` and `std/testing`). `U3` (nested union patterns) was recounted (118 arms, 116 in `compiler/`) and deferred in favour of Phase 3 (`R1` notes and refusals).
3. **Tooling and agent infrastructure.** Built: `R1` (notes and refusals), `K1` (`command_line` in `std/cli`, with `compiler/main.qdx` and `tasks/main.qdx` migrated), `T1` (two-tier BLAKE3 test result cache), `T2` (`qdx test --mutants`, with TCE and non-zero equivalence filtering), `P1a` (instruction-class breakdown in `--count-instructions` and `--layout-seed`) and `V1` (`vec[T]` dynamic contiguous arrays with static uniqueness in-place updates). Next: `L1` (merge sort, `bytes.contains`, `stdin` on `result`, and multiple compiler errors), and `P10` if instruction-class counts justify it.
4. **Packages, engine and parallelism.** Build `M1` and `M2` on top of `G1` and `G2`. Settle Proposal 4 once `R1` is ready, then build `E1`, `E2`, and `T3`. Finish with `P11` (deterministic fork-join parallelism), with `R2` last of all since nothing waits on it.

### Track A: compiler and performance (`performance.md`, `stack.md`)

1. `P9` has closed the three gaps in the first allocator, added x1 (steps 1 and 2 of the register backend), and kept ten value registers with one frame per function (step 3 of the register backend, keeping `rax` as the accumulator).
2. `P7` has finished record unboxing with records returned as fields, step 4 of the register backend, and `sha256_records` now runs fewer instructions than `sha256_parameters`.
3. `P9` has worked masked sums out in 32-bit instructions (step 5 of the register backend), and the third inlining rule and `P8` unrolling are built, which brought `sha256_records` to 95 instructions a byte, and `P9` has cut register moves (step 6 of the register backend), which brought it to 82.
4. `P8` has added unrolling over written shapes and loop regions, dead record reuse having been dropped for matching in place (step 7 of the register backend).
5. `P7` has ended with union results in registers, step 8 of the register backend, which closed the backend steps that come before Track G.
6. `D1` has added the growing stack and general tail calls on Linux, including the right side of `and` and `or`, before `F1a` adds indirect calls. Windows and worker stacks are left in `stack.md`.
7. `P3b` has moved clearing from region exit to the two allocations that read before they write, and cut the evacuation's scratch to 2x.
8. `P1a` adds an instruction-class breakdown to `--count-instructions` (which needs no new flag and can land at any time) and a seeded code layout mode (`--layout-seed`, after `K1` in Track E), so that timing changes under 5% can be judged.
9. `P10` removes checks that an enclosing condition already proves, but only if the `P1a` numbers justify it, and `P11` then adds deterministic fork-join parallelism.

### Track G: errors and integers

1. `G1` (built) added `result`, `unit`, `?`, single-case error-union wrapping, `main` returning `result[i64, E]`, and `parse`, `decode`, `std/io` and `std/process` returning typed `result` errors.
2. `G2` (built) added the integer types of every width, literals typed by unification, closed traits checked for each member, the overflow built-ins, `core/integer.qdx`, and SHA-256 in `u32`.

### Track F: function values

0. `H2` (built) added `std/crypto/blake3` (`u32`, `rorx`, `impl hasher`), verified against official vectors and benchmarked against `std/crypto/sha256`.
1. `F1a` has added `fn(A) -> B` values, hashed with BLAKE3 in `compiler/hash`, one read-only descriptor per hash, indirect calls and tail calls through `rax` and `rcx`, the primitives `function_hash` and `function_at`, and `core/function.qdx` with `decode_error.unknown_function`. A call that passes a named function to a parameter called through goes to a copy of the callee with direct calls, which costs what the same program written with direct calls does.
2. `S1` (Track C) builds the test harness on it.
3. `F1b` (built) added closures (`|a, b| ...`), positional captures unified with `F1a` when empty, descriptor-driven `copy`/`scan` in `regions.qdx`, traits over captures, reachability-based capture trait checking (`compiler/check/flow.qdx`), closure unboxing during specialisation (`compiler/ir/known.qdx`), and `core` higher-order functions (`sorted_by`, `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `mapped_err`) on plain `fn(A) -> B` types.

### Track E: traits, reflection and command lines (`reflection.md`)

1. `R1` (built) added notes (`#[key = value, flag]`, `core/note.qdx`, `field.notes`, `type_notes`, `case_notes_at`, `case_notes`) and compile-time refusals (`refuse(message)`).
2. `K1` (built) added `command_line` in `std/cli` over unions/records with notes and refusals, and moved `compiler/main.qdx` and `tasks/main.qdx` onto it.
3. `R2` adds reflection over declarations, last in the whole order.

### Track C: testing (`testing.md`)

- `S1` (built) moved what a test does when it runs into `core/report.qdx` and `std/testing/testing.qdx` and deleted `--tests`, `compiler/runtime/tests.qdx` and `compiler/check/runner.qdx`. It comes before `T1`, so the cache is built on the new split.

1. `T1` caches test results by hash, so `qdx test` skips any test whose reachable declarations and embedded files have not changed, using `H2` (BLAKE3).
2. `T2` adds `qdx test --mutants <program> <function>` over `compiler/checked/`, relying on `T1` for speed.
3. `T3` adds seeded generated inputs with shrinking once `E1` has settled the engine's PRNG design.

### Track B: modules, cryptography and packages (`modules.md`)

1. `M1` builds local library pinning (`qdx get`, `qdx update`, `qdx verify`, `build/libs/` and `qdx.lock`) on top of `std/crypto/sha256`.
2. `M2` adds what GitHub sources need on top of `G1` and `G2`, which is TLS 1.3 with X25519 and ChaCha20-Poly1305, DNS and TCP in `core/sys`, and HTTP/1.1, gzip and tar. It is also the point to check whether `M2` and `H2` reveal the streaming interface that a `byte_source` trait from `R1` would need.

### Track D: library, engine and language (`status.md`, `patterns.md`)

- `U1` is built, adding `value with { field: expr }` in the parser and checker and replacing hand-written record copies across `compiler/`.
- `U2` (`status.md`) is built, adding `a() | b() => expr` or-patterns with shared arm bodies across IR and code generation and replacing repetitive `match` arms across 39 `compiler/` files.
- `U3` (`patterns.md`) is conditional on `U2` and re-measuring nested `match` counts after `G1` and `F1b` settle; when justified, it adds nested union patterns compiled to `k_switch` decision trees in `compiler/check/`.
- `L1` can be done whenever needed (`stdin` after `G1`). It replaces the insertion sort in `core/list.qdx:sorted` with merge sort, makes `core/bytes.qdx:contains` jump between occurrences of the first byte, adds `stdin` reading to `std/io/io.qdx`, and lets the compiler report more than one error.
- The engine work runs from `E1` to `E2` after Proposal 4 settles whether worlds stay in the compiler or move to `engine/` on top of `R1`. `E1` adds component queries, step skip reasons, a seeded PRNG, a distinct `fixed` type (`status.md`) and world freeing, and `E2` follows with deterministic world hashing (`H2` BLAKE3) and serialization.

## Proposals

Open proposals wait for a decision once the needed facts are measured; decided ones stay recorded below with their rationale.

### Proposal 1: fast hashing (`H2`, decided as BLAKE3)

Where new algorithms go is decided under Reasons for the rules in `docs/content/internals.md`. Each is a directory of `std/crypto` with an `impl` of `core`'s `hasher`. `tasks/benchmarks/sha256_*` stay as they are, as compiler baselines.

**BLAKE3** (`std/crypto/blake3`) is chosen over BLAKE2b and SHA-256 for internal content hashing (`F1a`, `T1`, `E2`, build fingerprints): it runs 7 rounds of 32-bit `u32` ARX (using x86-64's BMI2 `rorx` and native 32-bit instructions from `G2`) instead of 10 rounds of 64-bit ARX or 64 rounds of SHA-256, beating both on short checked-AST hashes (`<= 64` bytes in single-pass and partition refinement nodes), and its 1 KiB Merkle-tree chunk structure vectorizes naturally with AVX2 and splits cleanly across cores once `P11` lands. `std/crypto/sha256` stays for internet protocols (`M1`, `M2`) where outside tools specify SHA-256.

### Proposal 2: region exit overhead (`P3b`)

Profiling during the compiler refactor showed that regions which return an `int` or `bool`, use somewhere between 8 and 500 KB and keep nothing caused no regression. The regions around `checked_func` and `gen_program` did slow things down, by `+5.72M` instructions for the first and by `+18.45M` instructions and `+2,983` page faults for the second, which used `6.1 MB` and kept `60 KB`. Both costs come from `rep stosb` clearing on exit and from the 3x scratch reservation.

`P3b` is built, with clearing moved to `raw_alloc` and `new_bytes` and the scratch cut to 2x, as `performance.md` records, so a region now pays only for copying what it keeps.

### Proposal 3: library and compiler fixes (`L1`)

- Replace the $O(n^2)$ insertion sort in `core/list.qdx:sorted` with merge sort (`docs/content/status.md`, Known problems).
- Speed up `core/bytes.qdx:contains` by using `index_of_byte` to jump to each occurrence of the first byte before calling `starts_at`.
- Close the other gaps listed in `docs/content/status.md` as time allows, namely `stdin` reading in `std/io/io.qdx`, a distinct `opaque fixed` type with overflow handling in `engine/fixed.qdx`, and reporting more than one compiler error.

### Proposal 4: worlds as engine code

Worlds are the largest feature the compiler still holds that is not a primitive. The compiler parses `component` and `world` declarations, makes each world's unions and functions in `compiler/builtins`, generates `k_world` operations in the code generator, and adds the world runtime in `compiler/runtime/world.qdx` to any program that declares a world. Under the rule that the compiler knows only primitives, a world belongs in `engine/` as library code. Its components would be ordinary records, and the world a type whose storage, spawning, queries and steps the engine derives by reflecting over the components it holds.

Before this is decided, it needs two facts. The first is which world operations reflection cannot express today, which would name the general primitive to add, if any. The second is what the engine's world benchmark costs as library code against the compiler's version, which performance requirement 6 makes the optimiser's problem rather than a reason to keep worlds in the compiler. `E1` and `E2` add to worlds, so the answer is best known before they start.
