# Roadmap and open proposals

Status: 24 December 2026. This file tracks only open and deferred work across `abi.md`, `ambient.md`, `arrays.md`, `capabilities.md`, `const-fn.md`, `floats.md`, `fmt.md`, `incremental.md`, `library.md`, `lir.md`, `loops.md`, `macros.md`, `manifest.md`, `maps.md`, `modules.md`, `names.md`, `ownership.md`, `parallelism.md`, `performance.md`, `proofs.md`, `reflection.md`, `stack.md`, `state.md`, `storage.md`, `strings.md`, `tasks.md`, `testing.md` and `docs/content/project/status.md`. Completed features are documented under `docs/content/`.

Every item follows the rule in `docs/content/internals/reasons.md`: the compiler knows a small, fixed set of primitives, and features live in `std`. The repository scope is strictly `compiler/` and `std/`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `B2` | Open | Target-independent LLVM-style typed SSA LIR (`compiler/lir/`) with pure `load`/`store`/runtime-call lowering, verifier, text printer, and low-level SSA passes; `codegen/` consumes `lir` via structured `x86_inst` | `lir.md` | `O1` | Clean home for SCCP/GVN/LICM/DCE/`cold`/`P14`, eliminates `CRaw` byte decoder for `P12` IPRA, enables future non-x86 backends |
| `S3` | Partial | Records held inside a `Vec`, the open step of compact storage, folded into step 3 of `O1` | `storage.md`, `ownership.md` | `O1` | Records side by side in memory |
| `N2` | Proposal | A number held as two `f64`, with about 31 digits, as a type of the library | none yet | none | More digits than `f64` at a small part of the cost of `f128` |
| `N3` | Open | The count of a shift taken modulo the width of its type, for every integer and vector type, and a written count of that width or more, or below 0, refused in functions and constants alike | none, decided 24 December 2026 | Typed constants of `K2` | A shift by an unknown count without tests, which took 1.86 times as long in a loop that only shifts |
| `K1` | Paused | `const fn`, whose body is part of its interface, as the only functions a compile-time refusal may call, with guards checked where they are written and running out of calls reported as its own error | `const-fn.md` | none | Replaced by `K2` |
| `K2` | Active | Typed macros, with `code { ... }` and `$` as the one form for code that writes code, types and fields as ordinary data, and one evaluator in place of `refuse`, the five field forms and the two evaluators of today | `macros.md` | none | Refusals checked one directory at a time, the checker of `O1`, the lengths of `A1`, `R2`, claims of `V1` about known values |
| `G1` | Partial | Traits as parameters, `trait C`, so that one function can take a function that works for every type with any trait (built, with `std/reflect` on it), and the static and `dyn` forms of stored ones | `trait-parameters.md` | `O1` | Calls of stored functions through a table instead of a `match` |
| `O1` | Open | Ownership and deterministic freeing (written `T`/`&T`/`&mut T` modes, first-class borrows with written lifetimes, explicit `.clone()`, regions placed at compile time with no copy-out, inline per-thread freelists, plain verb names, opt-in `Rc[T]`/`Arc[T]`, zero GC) | `ownership.md` | `K2` for step 5 | General-purpose long-lived programs without leaks, final memory model for `B2` (`lir.md`) |
| `O2` | Open | Owned regions (frame and request arenas as values) and a bump heap for each `P11` task | `ownership.md` (outline, own doc to come) | `O1`, `P11` for task regions | Freeing a frame's or request's memory in one reset, parallel memory without `arc` |
| `M3` | Partial | Project manifest `qdx.json` with a `src/` root, workspaces, and a lockfile that pins the compiler (`std/encoding/json` is built) | `manifest.md` | none | One shape for every project, reproducible builds across machines |
| `S4` | Open | Persistent hash trie for tables that branch or leave a region, small maps without buckets, dense tables and sets | `maps.md` | none | A faster compiler, cheap versions of a map for any program |
| `S1` | Partial | Standard library layout (one `std`, with one prelude in `std/prelude`) and contiguous `List` / `linked_list` (the prelude table, `unique` through record fields, `std/hash`, the hash `Map` and `OrderedMap`, and the compiler's move to both are built) | `library.md` | none | Fast-by-default collections |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, `std/sys` sockets | Remote `qdx add`, drives streaming byte/hash traits |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | none | Automated fuzzing and DST for `std` and user programs |
| `D1` | Partial | Per-worker stacks (the growing stack on Linux and on Windows and general tail calls built) | `stack.md` | none | Cross-platform deep recursion, prerequisite for `P11` |
| `D2` | Open | A stack as large as the machine's memory that never moves, so a value on it can be passed by its address (tried in a copy of the compiler) | `stack.md` | none | Borrowing a large record without a copy, returned `&mut`, `O1` |
| `P11` | Open | Deterministic fork-join parallelism (`join(f, g)` over atomic heap chunks and worker stacks) | `parallelism.md` | `D1` worker stacks | Parallel `tasks -- check`, 10+ GiB/s BLAKE3 |
| `L3` | Proposal | Loops, as `while` in the language, `while` rewritten into tail recursion, or library helpers such as `counted` and `repeated`, decided by measuring agent turns first | `loops.md` | none | A use for `let mut`, and repetition without a helper function for each loop |
| `A1` | Proposal | Fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | none | Flat O(1) inline buffers without heap indirection |
| `C1` | Partial | Phase 4: deterministic `ambient collect`/`reduce` with `P11` `join` (Phases 1 to 3 `ambient`, `ambient mut`, `with`, `using`, `io` built) | `ambient.md` | `P11` | Parallel deterministic accumulation without locks |
| `C2` | Open | Permissions written as `#[uses(fs.read)]`, typed `extern` blocks for Linux, Windows and x86, and names that belong to libraries, in place of `io` | `capabilities.md` | `O1`, `M3` | A function's use of the outside visible above it, `qdx add` showing what a library calls |
| `C4` | Partial | `static mut`, whose use a permission shows (plain `static` with `#[keep]` is built), and parameters and `&mut` in place of `ambient`, `with` and `using` | `state.md` | `C2` for `static mut`, `C2` and `O1` for ambients | State that a signature always shows |
| `C3` | Proposal | Tasks that wait, each on its own stack, and `channel` | `tasks.md` | `D2`, `O1`, `C2` | Servers with many connections |
| `P10` | Active | Stage 1 general-purpose optimisations (`P10a` to `P10f` and the parity of `P10g` built, the loop state of `P10g`, `P10h`, `P10i` and `P10j` next, and `P10k`, inlining small functions that branch, to be designed, ahead of Stage 2 `P12` to `P14`) | `performance.md` | none | Exhausts general-purpose headroom against `gcc -O2` before whole-program qdx passes |
| `V1` | Proposal | Proofs, with `Proof[P]` a caller has to supply, `prove(P)` and a prover in the compiler that starts with boolean algebra and order | `proofs.md` | `B2` | Calls that cannot go wrong, facts for the optimiser and `P14` |
| `X1` | Open | Calls from programs in other languages, through exported functions behind a thunk that takes the System V or Windows x64 convention, switches to a qdx stack and sets up `r13`, `r14` and `r15`, with a page under `docs/content` for their writers | none yet | `P12` (`abi.md`) | Libraries and plugins written in qdx for C, Rust and other languages |
| `F1` | Open | Canonical formatter (`qdx fmt`) with minimal token bridge in `compiler/fmt` and BLAKE3-cached `std/fmt` | `fmt.md` | none | Zero-config canonical formatting, CI/editor integration, and live-editable `std/fmt` without rebuilding `bootstrap/qdx` |
| `I1` | Deferred | Parsing once for every OS, then checking each declaration once by a hash of its source, in memory and later on disk | `incremental.md` | none | Cheaper cross-OS checking, incremental rebuilds |
| `I2` | Proposal | Numbers in place of text for names inside the compiler | `names.md` | `S4` | One-word keys in the compiler's hot tables |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |
| `P15` | Open | Automatic `region` insertion for discarded expressions, flat-returning functions and non-escaping tail-loop iterations | `performance.md` | `O1` placement analysis | Reclaims temporary bump-heap allocations automatically without GC or manual `region` placement |

## Suggested order

1. **Code that writes code (`K2`).** `const fn`, `code { ... }`, `$` and one evaluator, with `std/fmt`, JSON and `std/cli` moved to them and `refuse` removed, before the checker of `O1` relies on checking one directory at a time. It takes the place of `K1`.
2. **A stack that never moves (`D2`).** Right before `O1`, whose records on the stack are passed by address.
3. **Ownership and memory (`O1`).** The audit and the representation, then the allocator, written modes and lifetimes, deterministic drops, region placement without copy-out, `update` and `get_mut` in `std`, and opt-in `Rc[T]`/`Arc[T]`. Comes ahead of `B2` (`lir.md`) so `ir → lir` lowers directly from the final memory model. Owned regions (`O2`) and automatic regions (`P15`) follow it directly, and task regions wait for `P11`.
4. **Records inside a `Vec` (`S3`),** now part of step 3 of `O1`. What remains after it is large records, if measuring supports them.
5. **The project manifest (`M3`).** `string` and `char` are built, and the library and the compiler use them, and `std/encoding/json` is built on them. Next is `qdx.json`, `src/`, workspaces and the pinned compiler.
6. **Permissions and `extern` (`C2`).** After the manifest, which holds the words and the directories, and after `O1`, whose borrows an `extern` passes. Before remote packages, so that `qdx add` shows what a library calls from the start.
7. **Map families (`S4`).** The persistent hash trie on one table first, then the rest of the compiler's scope tables if it pays. Its small nodes are possible now that fields take their own size.
8. **A tool for the optimiser, on the compiler library.** Local libraries (`M1`) are built, so a tool in its own repository takes the compiler with `qdx add compiler` and runs its passes one at a time. The first one shows a function after each pass, bisects a miscompile by applying a pass to some functions only, and explains why `unique` kept or dropped a parameter. It is worth having early because finding what a pass did otherwise takes a throwaway compiler build for every question.
9. **Standard library, prelude & collections (`S1`).** The compiler moved its tables to the hash `Map` and `OrderedMap` on 13 December 2026, and building `tasks` takes about 9% less time with 9% more memory, while the compiler building itself takes about 4% longer. A table stays ordered when the compiler goes back to an earlier version of it, as with names in scope, or carries it out of a region once for each function, since a hash map is copied whole in both cases. Moving the rules of `compiler/ir/known` to hash maps was measured and dropped, because the compiler's own build then peaked at 2.3 GiB. What remains is the `core/`/`std/` subdirectory cleanup, then `Vec` → `List` (`linked_list` explicit).
10. **Target-independent SSA LIR (`B2`, `lir.md`).** Introduce `compiler/lir/` (pure LLVM-style typed SSA with `phi`, verifier, text printer), lower `ir` to explicit `load`/`store`/runtime calls on the settled `O1` memory model, move classic low-level passes (SCCP, copy prop, GVN/CSE, LICM, DCE, `cold`) into `lir/`, and have `codegen/` emit structured `x86_inst` via unified linear-scan regalloc.
11. **Performance Stage 1 (`P10g` to `P10k`).** Finish all remaining general-purpose optimisations first (a loop's record state kept in registers, a match on a case already decided, a match on a field read kept in a register and names bound to names, division by a written number, small functions that branch copied into their callers) on `ir/` + `lir/` so benchmarks remain apples-to-apples with `gcc -O2` / Rust before Stage 2 whole-program passes (`P12` to `P14`, `P11`).
12. **Canonical formatter (`F1`).** Minimal token bridge in `compiler/fmt` + BLAKE3-cached Wadler-Lindig formatter in `std/fmt` (`qdx fmt`, `--check`, `--stdin`), keeping formatting rules out of the compiler binary.
13. **Proofs (`V1`).** After `B2`, whose values carry the facts, and before Stage 2, whose vectorisation can use them.
14. **Performance Stage 2 (`P12` -> `P13` -> `P14`).** Whole-program qdx passes built on `lir/` + structured `x86_inst`: the qdx calling convention of `abi.md` (IPRA), closed-world closure devirtualisation, unboxed/SoA `Vec[Record]` + pure loop auto-vectorisation.
15. **Calls from other languages (`X1`).** Once the convention inside a program is settled, exported functions get a thunk from the System V and Windows x64 conventions, and `docs/content` gets a page for programs that call qdx.
16. **Remote packages (`M2`).** Networking and TLS 1.3 for remote `qdx add`, on the local libraries of `M1`.
17. **Property testing & DST (`T3`).** Seeded property tests with shrinking and deterministic simulation testing for `std` and user programs.
18. **Parallelism & concurrency (`D1` worker stacks -> `P11` -> `C1` Phase 4 -> `C3`).** Per-worker stacks, deterministic fork-join `join(f, g)` and `ambient collect`/`reduce`. Then tasks and `channel` (`tasks.md`), whose design is a draft.
19. **Checking each declaration once (`I1`).** Parsing once for every OS first, then the source hash, once checking for the other OSes costs more than the IR optimiser or a third OS arrives.
20. **Proposals & deferred (`L3`, `A1`, `N2`, `I2`, `R2`).** Revisit once concrete workloads justify them. 128-bit SIMD remains deferred, and so do `f16` and `bf16` vectors.

## Open proposals

### Loops (`L3`)

Tracked in `loops.md`. No code in the repository uses `let mut`, because nothing repeats inside a function for it to change across. The note compares loops in the language, `while` rewritten into tail recursion and library helpers, and starts with measuring how many turns an agent spends in each style.

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. Builds on the multi-word value layout (`compiler/check/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique`), and motivates const generics `[T; N]`.

### A number held as two `f64` (`N2`)

One `f64` holds the number and a second one the part that did not fit, which gives about 31 digits in the range of an `f64`. The functions of `std/math/generic/pair` already calculate this way inside `sin` and `exp`, so a public type would be a record with the same steps. Measured in qdx on 24 December 2026 on a Core i7-14650HX, a multiplication and an addition in a chain take 1.4 ns for `f64`, 5.9 ns for two of them and about 140 ns for `f128`. It waits for a program that needs more digits than `f64` and cannot pay for `f128`.

`f80` was weighed for the same use and left out. It has 19 digits, only x86 has it, and its values cannot live in the registers the compiler uses, so through `extern x86` every step would load and store them. In C that took 4.4 ns, against 3.6 ns for two `f64`.

### Accumulating ambients and more capabilities (`C1`)

Tracked in `ambient.md`. Ambients, `ambient mut` and the `io` capability are built. What remains is `collect` and `reduce` accumulators that combine in a fixed order across `P11` `join` branches. The `random` and `clock` permissions are part of `C2`. Ambients leave the language with `C4`, and `collect` and `reduce` have not been designed again since that decision.
