# Roadmap and open proposals

Status: 26 November 2026. This file tracks only open and deferred work across `ambient.md`, `arrays.md`, `modules.md`, `parallelism.md`, `patterns.md`, `performance.md`, `reflection.md`, `stack.md`, `testing.md`, `tuples.md` and `docs/content/status.md`. Completed features are documented under `docs/content/`.

Every item follows the rule in `docs/content/internals.md`: the compiler knows a small, fixed set of primitives, and features live in `core`, `std` or `engine`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `M1` | Open | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | none | Pinned workspace dependencies; prerequisite for `M2` |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, `core/sys` sockets | Remote `qdx get`; drives streaming byte/hash traits |
| `E1` | Open | Engine primitives (component queries, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | Worlds-in-engine decision | PRNG for `T3`, declarative game rules |
| `E2` | Open | World save/load and deterministic BLAKE3 world hash | `status.md` | `E1` | Replay verification across machines; persistence |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | `E1` (seeded PRNG) | Automated fuzzing and DST for `engine` and `std` |
| `D1` | Partial | Growing stacks on Windows and per-worker stacks (Linux growing stack and general tail calls built) | `stack.md` | none | Cross-platform deep recursion; prerequisite for `P11` |
| `P11` | Open | Deterministic fork-join parallelism (`join(f, g)` over atomic heap chunks and worker stacks) | `parallelism.md` | `D1` worker stacks | Multi-core `world` steps, parallel `tasks -- check`, 10+ GiB/s BLAKE3 |
| `A1` | Proposal | Fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | none | Flat $O(1)$ inline buffers without heap indirection |
| `L2` | Open | First-class arbitrary-arity tuples (`()`, `(T,)`, `(A, B, ...)`, `t.0`, `let (a, b) = ...`, derived traits) | `tuples.md` | none | Multi-value returns without one-off records; prerequisite for `C1` and `P11` `join` |
| `C1` | Open | Compiler-threaded ambient values and capabilities (`ambient`, `ambient mut`, `ambient collect`, `with`, `using`) | `ambient.md` | `L2` | Eliminates `got_*` state threading and 5+ param context passing; unifies `test`/`P11` purity and `T3` DST |
| `P10` | Deferred | Condition-proven bounds/division check removal | `performance.md` | none | Drops redundant checks once `M2` codecs or `A1` arrays justify it |
| `U3` | Deferred | Nested union patterns (`found(d_record(decl))`) compiled to decision trees | `patterns.md` | none | Collapses remaining nested `match` arms if counts justify a pattern compiler |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |

## Suggested order

1. **Tuples & Ambients (`L2` -> `C1`).** First-class arbitrary-arity tuples first, then compiler-threaded ambient values, auto-threaded `mut` state, `io` capabilities and deterministic `collect`/`reduce`.
2. **Packages (`M1` -> `M2`).** Local library pinning first, then networking and TLS 1.3 for remote `qdx get`.
3. **Engine & DST (`Worlds decision` -> `E1` -> `E2` & `T3`).** Settle whether `world` moves into `engine/` via reflection, then build engine primitives, world hashing/persistence and property/DST testing.
4. **Parallelism (`D1` worker stacks -> `P11`).** Per-worker stacks and deterministic fork-join `join(f, g)`.
5. **Proposals & deferred (`A1`, `P10`, `U3`, `R2`).** Revisit once concrete workloads justify them; 128-bit SIMD and floating-point SIMD (requiring a deterministic scalar float type first) remain deferred.

## Open proposals

### Worlds as engine code

Worlds are the largest non-primitive feature still in the compiler (`component`/`world` parsing, `k_world` ops, `compiler/runtime/world.qdx`). Under the primitives rule, worlds belong in `engine/` as ordinary records and library code built on `vec[T]` and reflection.

Before deciding, measure two things: (1) which world operations reflection cannot express today (naming any general primitive needed), and (2) the cost of an `engine/` world benchmark against the compiler's version. Settle this before starting `E1`/`E2`.

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. Builds on the multi-word value layout (`compiler/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique.qdx`), and motivates const generics `[T; N]`.

### Compiler-threaded ambient values and capabilities (`C1`)

Tracked in `ambient.md`. Whole-program inferred read-only context, auto-threaded `mut` state (lowered to `P7` register returns and `unique.qdx` in-place updates), deterministic `P11`-safe `collect`/`reduce` accumulators, and `io`/`random`/`clock` capabilities — with explicit `using (...)` only at `pub fn` boundaries.
