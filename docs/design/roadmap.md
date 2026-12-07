# Roadmap and open proposals

Status: 7 December 2026. This file tracks only open and deferred work across `ambient.md`, `arrays.md`, `capabilities.md`, `fmt.md`, `incremental.md`, `loops.md`, `modules.md`, `parallelism.md`, `patterns.md`, `performance.md`, `reflection.md`, `resources.md`, `stack.md`, `targets.md`, `testing.md` and `docs/content/project/status.md`. Completed features are documented under `docs/content/`.

Every item follows the rule in `docs/content/internals/reasons.md`: the compiler knows a small, fixed set of primitives, and features live in `core`, `std` or `engine`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `C2` | Partial | Deterministic tests: `extern qdx` blocks with capabilities, `raw_pages`/`raw_counted` and world/bench migration (built), and an opaque `pointer` type (the type, its primitives and the library's move onto it built, with world versions as two words and vectors in function values, and the move from the `_p` names back to the plain ones remaining) | `capabilities.md` | none | Sound test cache, `extern` blocks with capabilities for `O1` step 7b, worlds on Windows |
| `O1` | Partial | Targets `x86_64-linux` and `x86_64-windows` (the target, `--target`, `codegen/exec` and `target os` blocks with `linux` and `windows` built), one runtime module per OS, `core/sys` split into `core/machine`, the prelude, `std/sys` and `std/os/linux` (built), capabilities on portable functions (built), PE output and the smallest Windows runtime (built), `extern` library blocks, the Windows branches of `std` and the rest of the Windows runtime | `targets.md` | none | Windows, an OS-free vocabulary in `core`, the Windows half of `D1` |
| `X1` | Partial | What an executable says about itself: a general `.rsrc` writer with the compiler's manifest (built), a portable name and version written as UAPI.8 package metadata on both targets and as `VERSIONINFO` on Windows (built), and a Windows icon | `resources.md` | none (`O1` step 7a built) | Programs that carry their name, version and icon with no build script |
| `M1` | Open | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | none | Pinned workspace dependencies, prerequisite for `M2` |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, `std/sys` sockets | Remote `qdx get`, drives streaming byte/hash traits |
| `E1` | Open | Engine primitives (component queries, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | Worlds-in-engine decision | PRNG for `T3`, declarative game rules |
| `E2` | Open | World save/load and deterministic BLAKE3 world hash | `status.md` | `E1` | Replay verification across machines, persistence |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | `E1` (seeded PRNG) | Automated fuzzing and DST for `engine` and `std` |
| `D1` | Partial | Growing stacks on Windows and per-worker stacks (Linux growing stack and general tail calls built) | `stack.md` | none | Cross-platform deep recursion, prerequisite for `P11` |
| `P11` | Open | Deterministic fork-join parallelism (`join(f, g)` over atomic heap chunks and worker stacks) | `parallelism.md` | `D1` worker stacks | Multi-core `world` steps, parallel `tasks -- check`, 10+ GiB/s BLAKE3 |
| `L3` | Proposal | Loops, as `while` in the language, `while` rewritten into tail recursion, or library helpers such as `counted` and `repeated`, decided by measuring agent turns first | `loops.md` | none | A use for `let mut`, and repetition without a helper function for each loop |
| `A1` | Proposal | Fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | none | Flat O(1) inline buffers without heap indirection |
| `C1` | Partial | Phase 4: deterministic `ambient collect`/`reduce` with `P11` `join` (Phases 1 to 3 `ambient`, `ambient mut`, `with`, `using`, `io` built) | `ambient.md` | `P11` | Parallel deterministic accumulation without locks |
| `P10` | Active | Stage 1 general-purpose optimisations (`P10a` to `P10d` built, `P10e` to `P10i` next, ahead of Stage 2 `P12` to `P14`) | `performance.md` | none | Exhausts general-purpose headroom against `gcc -O2` before whole-program qdx passes |
| `F1` | Open | Canonical formatter (`qdx fmt`) with minimal token bridge in `compiler/fmt` and BLAKE3-cached `std/fmt` | `fmt.md` | none | Zero-config canonical formatting, CI/editor integration, and live-editable `std/fmt` without rebuilding `bootstrap/qdx` |
| `I1` | Deferred | Parsing once for every OS, then checking each declaration once by a hash of its source, in memory and later on disk | `incremental.md` | none | Cheaper cross-OS checking, incremental rebuilds |
| `U3` | Deferred | Nested union patterns (`found(d_record(decl))`) compiled to decision trees | `patterns.md` | none | Collapses remaining nested `match` arms if counts justify a pattern compiler |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |
| `P15` | Deferred | Automatic `region` insertion for discarded expressions, flat-returning functions and non-escaping tail-loop iterations | `performance.md` | none | Reclaims temporary bump-heap allocations automatically without GC or manual `region` placement |

## Suggested order

1. **Deterministic tests (`C2`).** `extern qdx` and the capability rule are built (steps 1 to 3), so tests can no longer reach the OS or process arguments. Steps 4a and 4b of `pointer` are built, so `raw_addr` no longer exposes randomized addresses. Step 4c remains, moving everything from the `_p` names back to the plain ones, ahead of step 7b of `targets.md`.
2. **Targets (`O1`).** Steps 1 to 6 and 7a of `targets.md` are built. Step 7b onward follows with `extern` library blocks, the Windows branches of `std` and the rest of the Windows runtime. Steps 1 and 2 of `resources.md` (`X1`) are built, and the Windows icon remains.
3. **Performance Stage 1 (`P10e` to `P10i`).** Finish all remaining general-purpose optimisations first (register-keeping in-place `vec`, tail-loop rotation, memory-operand ALU fusion, `sha256_records` parity, a match on a case already decided, a match on a field read kept in a register and names bound to names) so benchmarks remain apples-to-apples with `gcc -O2` / Rust before Stage 2 whole-program passes (`P12` to `P14`, `P11`).
4. **Canonical formatter (`F1`).** Minimal token bridge in `compiler/fmt` + BLAKE3-cached Wadler-Lindig formatter in `std/fmt` (`qdx fmt`, `--check`, `--stdin`), keeping formatting rules out of the compiler binary.
5. **Performance Stage 2 (`P12` -> `P13` -> `P14`).** Whole-program qdx passes: IPRA, closed-world closure devirtualisation, unboxed/SoA `vec[Record]` + pure loop auto-vectorisation.
6. **Packages (`M1` -> `M2`).** Local library pinning first, then networking and TLS 1.3 for remote `qdx get`.
7. **Engine & DST (`Worlds decision` -> `E1` -> `E2` & `T3`).** Settle whether `world` moves into `engine/` via reflection, then build engine primitives, world hashing/persistence and property/DST testing.
8. **Parallelism (`D1` worker stacks -> `P11` -> `C1` Phase 4).** Per-worker stacks, deterministic fork-join `join(f, g)`, and `ambient collect`/`reduce`.
9. **Checking each declaration once (`I1`).** Parsing once for every OS first, then the source hash, once checking for the other OSes costs more than the IR optimiser or a third OS arrives.
10. **Proposals & deferred (`L3`, `A1`, `U3`, `R2`, `P15`).** Revisit once concrete workloads justify them. 128-bit SIMD and floating-point SIMD (requiring a deterministic scalar float type first) remain deferred.

## Open proposals

### Worlds as engine code

Worlds are the largest non-primitive feature still in the compiler (`component`/`world` parsing, `k_world` ops, `compiler/parse/runtime/world.qdx`). Under the primitives rule, worlds belong in `engine/` as ordinary records and library code built on `vec[T]` and reflection.

Before deciding, measure two things: (1) which world operations reflection cannot express today (naming any general primitive needed), and (2) the cost of an `engine/` world benchmark against the compiler's version. Settle this before starting `E1`/`E2`.

### Loops (`L3`)

Tracked in `loops.md`. No code in the repository uses `let mut`, because nothing repeats inside a function for it to change across. The note compares loops in the language, `while` rewritten into tail recursion and library helpers, and starts with measuring how many turns an agent spends in each style.

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. Builds on the multi-word value layout (`compiler/check/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique`), and motivates const generics `[T; N]`.

### Accumulating ambients and more capabilities (`C1`)

Tracked in `ambient.md`. Ambients, `ambient mut` and the `io` capability are built. What remains is `collect` and `reduce` accumulators that combine in a fixed order across `P11` `join` branches, and the `random` and `clock` capabilities.
