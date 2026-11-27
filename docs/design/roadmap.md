# Roadmap and open proposals

Status: 27 November 2026. This file tracks only open and deferred work across `ambient.md`, `arrays.md`, `bench.md`, `modules.md`, `parallelism.md`, `patterns.md`, `performance.md`, `primitives.md`, `reflection.md`, `stack.md`, `testing.md`, `tuples.md` and `docs/content/status.md`. Completed features are documented under `docs/content/`.

Every item follows the rule in `docs/content/internals.md`: the compiler knows a small, fixed set of primitives, and features live in `core`, `std` or `engine`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `K1` | Open | Move library knowledge out of the compiler (builtins declared in `core`, `()` ambients as capabilities, `opaque` and benchmarks in `std/bench`), and fix the docs, numbers, messages and tests from the 24 to 27 November review, and measure Landlock against the static test check | `primitives.md` | none | Measuring `P10e` onward on the library form of `measure` |
| `M1` | Open | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | none | Pinned workspace dependencies; prerequisite for `M2` |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, `core/sys` sockets | Remote `qdx get`; drives streaming byte/hash traits |
| `E1` | Open | Engine primitives (component queries, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | Worlds-in-engine decision | PRNG for `T3`, declarative game rules |
| `E2` | Open | World save/load and deterministic BLAKE3 world hash | `status.md` | `E1` | Replay verification across machines; persistence |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | `E1` (seeded PRNG) | Automated fuzzing and DST for `engine` and `std` |
| `D1` | Partial | Growing stacks on Windows and per-worker stacks (Linux growing stack and general tail calls built) | `stack.md` | none | Cross-platform deep recursion; prerequisite for `P11` |
| `P11` | Open | Deterministic fork-join parallelism (`join(f, g)` over atomic heap chunks and worker stacks) | `parallelism.md` | `D1` worker stacks | Multi-core `world` steps, parallel `tasks -- check`, 10+ GiB/s BLAKE3 |
| `A1` | Proposal | Fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | none | Flat $O(1)$ inline buffers without heap indirection |
| `C1` | Partial | Phase 4: deterministic `ambient collect`/`reduce` with `P11` `join` (Phases 1–3 `ambient`, `ambient mut`, `with`, `using`, `io@core/sys` built) | `ambient.md` | `P11` | Parallel deterministic accumulation without locks |
| `P10` | Active | Stage 1 general-purpose optimisations (`P10a`–`P10d` built; `P10e`–`P10g` next, ahead of Stage 2 `P12`–`P14`) | `performance.md` | none | Exhausts general-purpose headroom against `gcc -O2` before qdx-specific superpowers |
| `U3` | Deferred | Nested union patterns (`found(d_record(decl))`) compiled to decision trees | `patterns.md` | none | Collapses remaining nested `match` arms if counts justify a pattern compiler |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |

## Suggested order

1. **Back to primitives (`K1`).** Finish this before more optimizations, because it changes how benchmarks are written and measured.
2. **Performance Stage 1 (`P10e`–`P10g`).** Squeeze all remaining general-purpose optimisations first (register-keeping in-place `vec`, tail-loop rotation, memory-operand ALU fusion, `sha256_records` parity) so benchmarks remain apples-to-apples with `gcc -O2` / Rust before Stage 2 superpowers (`P12`–`P14`, `P11`).
3. **Performance Stage 2 (`P12` -> `P13` -> `P14`).** Whole-program qdx superpowers: IPRA, closed-world closure devirtualisation, unboxed/SoA `vec[Record]` + pure loop auto-vectorisation.
4. **Packages (`M1` -> `M2`).** Local library pinning first, then networking and TLS 1.3 for remote `qdx get`.
5. **Engine & DST (`Worlds decision` -> `E1` -> `E2` & `T3`).** Settle whether `world` moves into `engine/` via reflection, then build engine primitives, world hashing/persistence and property/DST testing.
6. **Parallelism (`D1` worker stacks -> `P11` -> `C1` Phase 4).** Per-worker stacks, deterministic fork-join `join(f, g)`, and `ambient collect`/`reduce`.
7. **Proposals & deferred (`A1`, `U3`, `R2`).** Revisit once concrete workloads justify them; 128-bit SIMD and floating-point SIMD (requiring a deterministic scalar float type first) remain deferred.

## Open proposals

### Worlds as engine code

Worlds are the largest non-primitive feature still in the compiler (`component`/`world` parsing, `k_world` ops, `compiler/runtime/world.qdx`). Under the primitives rule, worlds belong in `engine/` as ordinary records and library code built on `vec[T]` and reflection.

Before deciding, measure two things: (1) which world operations reflection cannot express today (naming any general primitive needed), and (2) the cost of an `engine/` world benchmark against the compiler's version. Settle this before starting `E1`/`E2`.

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. Builds on the multi-word value layout (`compiler/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique.qdx`), and motivates const generics `[T; N]`.

### Compiler-threaded ambient values and capabilities (`C1`)

Tracked in `ambient.md`. Whole-program inferred read-only context, auto-threaded `mut` state (lowered to `P7` register returns and `unique.qdx` in-place updates), deterministic `P11`-safe `collect`/`reduce` accumulators, and `io`/`random`/`clock` capabilities — with explicit `using (...)` only at `pub fn` boundaries.
