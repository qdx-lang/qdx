# Roadmap and open proposals

Status: 20 December 2026. This file tracks only open and deferred work across `abi.md`, `ambient.md`, `arrays.md`, `backend.md`, `codegen.md`, `floats.md`, `fmt.md`, `incremental.md`, `library.md`, `lir.md`, `loops.md`, `manifest.md`, `maps.md`, `modules.md`, `names.md`, `ownership.md`, `parallelism.md`, `performance.md`, `records.md`, `reflection.md`, `stack.md`, `storage.md`, `strings.md`, `testing.md` and `docs/content/project/status.md`. Completed features are documented under `docs/content/`.

Every item follows the rule in `docs/content/internals/reasons.md`: the compiler knows a small, fixed set of primitives, and features live in `std`. The repository scope is strictly `compiler/` and `std/`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `G0` | Open | Remove `world`, `component`, `entity`, and `engine/` from the compiler and repository (strictly `compiler/` + `std/` scope) | none | none | Eliminates compiler-wide `world`/`entity` special cases across lex, parse, resolve, check, IR, and codegen ahead of `G1`, `B1`, and `B2` |
| `G1` | Open | Unified codegen and IR register-class pipeline (remove GPR-only vs mixed YMM fork, fix float-in-region leak, unify calls/regalloc/rotate/unbox, fix `ambient.qdx` typed `let mut` joins) | `codegen.md` | `G0` | Fixes float `region` leak, enables float tail calls/unboxing/rotation, clean base for `B1`, `L4`, `N1` and `O1` |
| `B1` | Open | Backend module separation: split `compiler/codegen/` into `codegen/` (x86 function codegen), `runtime/` (OS startup/alloc/region/closure stubs), `link/` (reachability/layout/relocations), and `binary/` (ELF/PE/PDB/UAPI.8/symbols) plus shared leaf `target/` and `x86/` | `backend.md` | `G1` | Clean acyclic backend boundaries with byte-for-byte identical output (`build/qdx2 == build/qdx3`), isolates container formats from codegen |
| `B2` | Open | Target-independent LLVM-style typed SSA LIR (`compiler/lir/`) with pure `load`/`store`/runtime-call lowering, verifier, text printer, and low-level SSA passes; `codegen/` consumes `lir` via structured `x86_inst` | `lir.md` | `B1`, `O1` | Clean home for SCCP/GVN/LICM/DCE/`cold`/`P14`, eliminates `c_raw` byte decoder for `P12` IPRA, enables future non-x86 backends |
| `L4` | Open | Value-semantics field assignment (`p.x = v`, `p.a.b = v`) and `&mut` parameters, removing record `with { ... }` | `records.md` | `G1` | Systems-language record updates with pure value semantics, cleaner `O1` without legacy record-`with` |
| `S3` | Partial | Records held inside a `vec`, the open step of compact storage, folded into step 3 of `O1` | `storage.md`, `ownership.md` | `O1` | Records side by side in memory |
| `N1` | Partial | `f128`, float vectors and mathematical functions (`f16`, `bf16`, `f32` and `f64` are built, with their text and traits) | `floats.md` | none | `f32x8` and `f64x4` |
| `O1` | Open | Ownership and deterministic freeing (written `T`/`&T`/`&mut T` modes, first-class borrows with written lifetimes, explicit `.clone()`, regions placed at compile time with no copy-out, inline per-thread freelists, plain verb names, opt-in `rc[T]`/`arc[T]`, zero GC) | `ownership.md` | `L4` | General-purpose long-lived programs without leaks, final memory model for `B2` (`lir.md`) |
| `O2` | Open | Owned regions (frame and request arenas as values) and a bump heap for each `P11` task | `ownership.md` (outline, own doc to come) | `O1`, `P11` for task regions | Freeing a frame's or request's memory in one reset, parallel memory without `arc` |
| `M3` | Partial | Project manifest `qdx.json` with a `src/` root, workspaces, and a lockfile that pins the compiler (`std/encoding/json` is built) | `manifest.md` | none | One shape for every project, reproducible builds across machines |
| `S4` | Open | Persistent hash trie for tables that branch or leave a region, small maps without buckets, dense tables and sets | `maps.md` | none | A faster compiler, cheap versions of a map for any program |
| `S1` | Partial | Standard library layout (one `std`, with one prelude in `std/prelude`) and contiguous `list` / `linked_list` (the prelude table, `unique` through record fields, `std/hash`, the hash `map` and `ordered_map`, and the compiler's move to both are built) | `library.md` | none | Fast-by-default collections |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, `std/sys` sockets | Remote `qdx add`, drives streaming byte/hash traits |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | none | Automated fuzzing and DST for `std` and user programs |
| `D1` | Partial | Per-worker stacks (the growing stack on Linux and on Windows and general tail calls built) | `stack.md` | none | Cross-platform deep recursion, prerequisite for `P11` |
| `P11` | Open | Deterministic fork-join parallelism (`join(f, g)` over atomic heap chunks and worker stacks) | `parallelism.md` | `D1` worker stacks | Parallel `tasks -- check`, 10+ GiB/s BLAKE3 |
| `L3` | Proposal | Loops, as `while` in the language, `while` rewritten into tail recursion, or library helpers such as `counted` and `repeated`, decided by measuring agent turns first | `loops.md` | none | A use for `let mut`, and repetition without a helper function for each loop |
| `A1` | Proposal | Fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | none | Flat O(1) inline buffers without heap indirection |
| `C1` | Partial | Phase 4: deterministic `ambient collect`/`reduce` with `P11` `join` (Phases 1 to 3 `ambient`, `ambient mut`, `with`, `using`, `io` built) | `ambient.md` | `P11` | Parallel deterministic accumulation without locks |
| `P10` | Active | Stage 1 general-purpose optimisations (`P10a` to `P10f` and the parity of `P10g` built, the loop state of `P10g`, `P10h` and `P10i` next, ahead of Stage 2 `P12` to `P14`) | `performance.md` | none | Exhausts general-purpose headroom against `gcc -O2` before whole-program qdx passes |
| `X1` | Open | Calls from programs in other languages, through exported functions behind a thunk that takes the System V or Windows x64 convention, switches to a qdx stack and sets up `r13`, `r14` and `r15`, with a page under `docs/content` for their writers | none yet | `P12` (`abi.md`) | Libraries and plugins written in qdx for C, Rust and other languages |
| `F1` | Open | Canonical formatter (`qdx fmt`) with minimal token bridge in `compiler/fmt` and BLAKE3-cached `std/fmt` | `fmt.md` | none | Zero-config canonical formatting, CI/editor integration, and live-editable `std/fmt` without rebuilding `bootstrap/qdx` |
| `I1` | Deferred | Parsing once for every OS, then checking each declaration once by a hash of its source, in memory and later on disk | `incremental.md` | none | Cheaper cross-OS checking, incremental rebuilds |
| `I2` | Proposal | Numbers in place of text for names inside the compiler | `names.md` | `S4` | One-word keys in the compiler's hot tables |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |
| `P15` | Open | Automatic `region` insertion for discarded expressions, flat-returning functions and non-escaping tail-loop iterations | `performance.md` | `O1` placement analysis | Reclaims temporary bump-heap allocations automatically without GC or manual `region` placement |

## Suggested order

1. **Remove `world`, `component`, `entity`, and `engine/` (`G0`).** Strip ECS/world syntax, embedded runtime, `entity`, and `engine/` so the repository is strictly `compiler/` and `std/`. Removes cross-stage special cases before `G1`, `B1`, and `B2`.
2. **Unified codegen and IR register-class pipeline (`G1`).** Merge the forked GPR-only vs mixed (GPR+YMM) paths in `function.qdx`, `allocation.qdx`, `body.qdx`, `loops.qdx`, and `call.qdx`/`simd.qdx` (fixing the float-in-region memory leak and restoring mixed tail calls), fix `ambient.qdx` typed `let mut` joins, and lift YMM bailouts in `ir/rotate` and `ir/unbox`. Comes before `B1`, `L4`, `N1`, and `O1` so they build on one clean pipeline.
3. **Backend module separation (`B1`, `backend.md`).** Split `compiler/codegen/` into `codegen/` (x86 function codegen), `runtime/` (OS startup/alloc/region/closure stubs), `link/` (reachability/layout/relocations), and `binary/` (ELF/PE/PDB/UAPI.8/symbols) plus shared leaf `target/` and `x86/`. Zero behaviour change (`build/qdx2 == build/qdx3`).
4. **Value-semantics field assignment and `&mut` parameters (`L4`).** Add `&mut` parameters and field-path assignment (`p.x = v`, `p.a.b = v`) on `let mut`, `ambient mut`, and `&mut` parameters, migrate existing record `with { ... }` sites, and remove record `with { ... }`. Comes ahead of `O1` so ownership analysis builds directly on the final update syntax.
5. **Floating-point types (`N1`).** `f128`, then the vectors and the mathematical functions.
6. **Ownership and memory (`O1`).** Plain verb names first (`push`, `sort`, `filter`, `map`, `clone`), then the allocator, written modes and lifetimes, deterministic drops, region placement without copy-out, `update` and `get_mut` in `std`, and opt-in `rc[T]`/`arc[T]`. Comes ahead of `B2` (`lir.md`) so `ir → lir` lowers directly from the final memory model. Owned regions (`O2`) and automatic regions (`P15`) follow it directly, and task regions wait for `P11`.
7. **Records inside a `vec` (`S3`),** now part of step 3 of `O1`. What remains after it is large records, if measuring supports them.
8. **The project manifest (`M3`).** `string` and `char` are built, and the library and the compiler use them, and `std/encoding/json` is built on them. Next is `qdx.json`, `src/`, workspaces and the pinned compiler.
9. **Map families (`S4`).** The persistent hash trie on one table first, then the rest of the compiler's scope tables if it pays. Its small nodes are possible now that fields take their own size.
10. **A tool for the optimiser, on the compiler library.** Local libraries (`M1`) are built, so a tool in its own repository takes the compiler with `qdx add compiler` and runs its passes one at a time. The first one shows a function after each pass, bisects a miscompile by applying a pass to some functions only, and explains why `unique` kept or dropped a parameter. It is worth having early because finding what a pass did otherwise takes a throwaway compiler build for every question.
11. **Standard library, prelude & collections (`S1`).** The compiler moved its tables to the hash `map` and `ordered_map` on 13 December 2026, and building `tasks` takes about 9% less time with 9% more memory, while the compiler building itself takes about 4% longer. A table stays ordered when the compiler goes back to an earlier version of it, as with names in scope, or carries it out of a region once for each function, since a hash map is copied whole in both cases. Moving the rules of `compiler/ir/known` to hash maps was measured and dropped, because the compiler's own build then peaked at 2.3 GiB. What remains is the `core/`/`std/` subdirectory cleanup, then `vec` → `list` (`linked_list` explicit).
12. **Target-independent SSA LIR (`B2`, `lir.md`).** Introduce `compiler/lir/` (pure LLVM-style typed SSA with `phi`, verifier, text printer), lower `ir` to explicit `load`/`store`/runtime calls on the settled `O1` memory model, move classic low-level passes (SCCP, copy prop, GVN/CSE, LICM, DCE, `cold`) into `lir/`, and have `codegen/` emit structured `x86_inst` via unified linear-scan regalloc.
13. **Performance Stage 1 (`P10g` to `P10i`).** Finish all remaining general-purpose optimisations first (a loop's record state kept in registers, a match on a case already decided, a match on a field read kept in a register and names bound to names) on `ir/` + `lir/` so benchmarks remain apples-to-apples with `gcc -O2` / Rust before Stage 2 whole-program passes (`P12` to `P14`, `P11`).
14. **Canonical formatter (`F1`).** Minimal token bridge in `compiler/fmt` + BLAKE3-cached Wadler-Lindig formatter in `std/fmt` (`qdx fmt`, `--check`, `--stdin`), keeping formatting rules out of the compiler binary.
15. **Performance Stage 2 (`P12` -> `P13` -> `P14`).** Whole-program qdx passes built on `lir/` + structured `x86_inst`: the qdx calling convention of `abi.md` (IPRA), closed-world closure devirtualisation, unboxed/SoA `vec[Record]` + pure loop auto-vectorisation.
16. **Calls from other languages (`X1`).** Once the convention inside a program is settled, exported functions get a thunk from the System V and Windows x64 conventions, and `docs/content` gets a page for programs that call qdx.
17. **Remote packages (`M2`).** Networking and TLS 1.3 for remote `qdx add`, on the local libraries of `M1`.
18. **Property testing & DST (`T3`).** Seeded property tests with shrinking and deterministic simulation testing for `std` and user programs.
19. **Parallelism & concurrency (`D1` worker stacks -> `P11` -> `C1` Phase 4 -> `std/sync`).** Per-worker stacks, deterministic fork-join `join(f, g)`, `ambient collect`/`reduce`, and `std/sync` (`channel`, `atomic`, `mutex[T]`) over `O1` + `arc[T]` for concurrent mutable state and future async/task runtimes.
20. **Checking each declaration once (`I1`).** Parsing once for every OS first, then the source hash, once checking for the other OSes costs more than the IR optimiser or a third OS arrives.
21. **Proposals & deferred (`L3`, `A1`, `I2`, `R2`).** Revisit once concrete workloads justify them. 128-bit SIMD remains deferred, and floating-point SIMD is part of `N1`.

## Open proposals

### Loops (`L3`)

Tracked in `loops.md`. No code in the repository uses `let mut`, because nothing repeats inside a function for it to change across. The note compares loops in the language, `while` rewritten into tail recursion and library helpers, and starts with measuring how many turns an agent spends in each style.

### Compile-time refusals read other directories' bodies

`ownership.md` holds that what a program means is checked one directory at a time. `refuse` and the copies for `const` parameters are the exception. `compiler/check/refuse/refuse.qdx` follows calls into any function in the program, so a change to a body in another directory can make a call start or stop being refused with no signature changed. The evaluator also stops after `most_calls_followed` calls or at an unknown value, and a `refuse` it does not reach lets the call pass. Decide whether a refusal may follow calls only within its own directory, or through functions whose result the signature fixes.

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. Builds on the multi-word value layout (`compiler/check/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique`), and motivates const generics `[T; N]`.

### Accumulating ambients and more capabilities (`C1`)

Tracked in `ambient.md`. Ambients, `ambient mut` and the `io` capability are built. What remains is `collect` and `reduce` accumulators that combine in a fixed order across `P11` `join` branches, and the `random` and `clock` capabilities.
