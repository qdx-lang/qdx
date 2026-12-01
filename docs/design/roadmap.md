# Roadmap and open proposals

Status: 30 November 2026. This file tracks only open and deferred work across `ambient.md`, `arrays.md`, `fmt.md`, `layout.md`, `modules.md`, `parallelism.md`, `patterns.md`, `performance.md`, `primitives.md`, `reflection.md`, `stack.md`, `targets.md`, `testing.md` and `docs/content/status.md`. Completed features are documented under `docs/content/`.

Every item follows the rule in `docs/content/internals.md`: the compiler knows a small, fixed set of primitives, and features live in `core`, `std` or `engine`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `K1` | Partial | Open questions from the 24 to 27 November review (the `;` after a block statement, the test commands naming `std/testing`, where the bench statistics live); the numbers, tests, `opaque`, `std/bench`, messages and Landlock removal are built | `primitives.md` | none | Tools whose limits are stated, and tests that each pin a rule |
| `K2` | Partial | Compiler layout (the tree of components, the derived walks and `codegen/x86` built): the tree of components first, then walks derived from each tree's types, `check/` split by returning wants instead of calling back, the backend split into `x86`, `codegen`, `os/*` and formats, tool commands in their own directories, large files split by concern | `layout.md` | none | Enforced compiler structure, faster focused tests, and the runtime module per OS that `O1` needs |
| `O1` | Partial | Targets `x86_64-linux` and `x86_64-windows` (the target, `--target` and `codegen/exec` built), `target os` blocks checked on every build, one runtime module per OS, `core/sys` split, capabilities on portable functions, `extern` blocks, PE output and the Windows runtime | `targets.md` | none | Windows; an OS-free vocabulary in `core`; the Windows half of `D1` |
| `M1` | Open | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | none | Pinned workspace dependencies; prerequisite for `M2` |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, `core/sys` sockets | Remote `qdx get`; drives streaming byte/hash traits |
| `E1` | Open | Engine primitives (component queries, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | Worlds-in-engine decision | PRNG for `T3`, declarative game rules |
| `E2` | Open | World save/load and deterministic BLAKE3 world hash | `status.md` | `E1` | Replay verification across machines; persistence |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | `E1` (seeded PRNG) | Automated fuzzing and DST for `engine` and `std` |
| `D1` | Partial | Growing stacks on Windows and per-worker stacks (Linux growing stack and general tail calls built) | `stack.md` | none | Cross-platform deep recursion; prerequisite for `P11` |
| `P11` | Open | Deterministic fork-join parallelism (`join(f, g)` over atomic heap chunks and worker stacks) | `parallelism.md` | `D1` worker stacks | Multi-core `world` steps, parallel `tasks -- check`, 10+ GiB/s BLAKE3 |
| `A1` | Proposal | Fixed-size value arrays (`[T; N]`) with const generics and static uniqueness in-place updates | `arrays.md` | none | Flat $O(1)$ inline buffers without heap indirection |
| `C1` | Partial | Phase 4: deterministic `ambient collect`/`reduce` with `P11` `join` (Phases 1–3 `ambient`, `ambient mut`, `with`, `using`, `io@core/sys` built) | `ambient.md` | `P11` | Parallel deterministic accumulation without locks |
| `P10` | Active | Stage 1 general-purpose optimisations (`P10a`–`P10d` built; `P10e`–`P10i` next, ahead of Stage 2 `P12`–`P14`) | `performance.md` | none | Exhausts general-purpose headroom against `gcc -O2` before qdx-specific superpowers |
| `F1` | Open | Canonical formatter (`qdx fmt`) with minimal token bridge in `compiler/fmt` and BLAKE3-cached `std/fmt` | `fmt.md` | `K1` | Zero-config canonical formatting, CI/editor integration, and live-editable `std/fmt` without rebuilding `bootstrap/qdx` |
| `U3` | Deferred | Nested union patterns (`found(d_record(decl))`) compiled to decision trees | `patterns.md` | none | Collapses remaining nested `match` arms if counts justify a pattern compiler |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |
| `P15` | Deferred | Automatic `region` insertion for discarded expressions, flat-returning functions and non-escaping tail-loop iterations | `performance.md` | none | Reclaims temporary bump-heap allocations automatically without GC or manual `region` placement |

## Suggested order

1. **Back to primitives (`K1`).** Built except three open questions, which wait for the owner and block nothing below.
2. **Compiler layout (`K2`).** The tree of components comes first, so each later change is made where its code ends up, then the hand-written walkers become derived walks, since they shrink every pass, and the backend step builds the Linux runtime module that `O1` needs.
3. **Targets (`O1`).** Steps 1 to 5 of `targets.md` need no Windows machine and settle where OS code lives before more of it is written. The Windows steps follow.
4. **Performance Stage 1 (`P10e`–`P10i`).** Squeeze all remaining general-purpose optimisations first (register-keeping in-place `vec`, tail-loop rotation, memory-operand ALU fusion, `sha256_records` parity, a match on a case already decided, a match on a field read kept in a register and names bound to names) so benchmarks remain apples-to-apples with `gcc -O2` / Rust before Stage 2 superpowers (`P12`–`P14`, `P11`).
5. **Canonical formatter (`F1`).** Minimal token bridge in `compiler/fmt` + BLAKE3-cached Wadler-Lindig formatter in `std/fmt` (`qdx fmt`, `--check`, `--stdin`), keeping formatting rules out of the compiler binary.
6. **Performance Stage 2 (`P12` -> `P13` -> `P14`).** Whole-program qdx superpowers: IPRA, closed-world closure devirtualisation, unboxed/SoA `vec[Record]` + pure loop auto-vectorisation.
7. **Packages (`M1` -> `M2`).** Local library pinning first, then networking and TLS 1.3 for remote `qdx get`.
8. **Engine & DST (`Worlds decision` -> `E1` -> `E2` & `T3`).** Settle whether `world` moves into `engine/` via reflection, then build engine primitives, world hashing/persistence and property/DST testing.
9. **Parallelism (`D1` worker stacks -> `P11` -> `C1` Phase 4).** Per-worker stacks, deterministic fork-join `join(f, g)`, and `ambient collect`/`reduce`.
10. **Proposals & deferred (`A1`, `U3`, `R2`, `P15`).** Revisit once concrete workloads justify them; 128-bit SIMD and floating-point SIMD (requiring a deterministic scalar float type first) remain deferred.

## Open proposals

### Worlds as engine code

Worlds are the largest non-primitive feature still in the compiler (`component`/`world` parsing, `k_world` ops, `compiler/parse/runtime/world.qdx`). Under the primitives rule, worlds belong in `engine/` as ordinary records and library code built on `vec[T]` and reflection.

Before deciding, measure two things: (1) which world operations reflection cannot express today (naming any general primitive needed), and (2) the cost of an `engine/` world benchmark against the compiler's version. Settle this before starting `E1`/`E2`.

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. Builds on the multi-word value layout (`compiler/check/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique.qdx`), and motivates const generics `[T; N]`.

### Accumulating ambients and more capabilities (`C1`)

Tracked in `ambient.md`. Ambients, `ambient mut` and the `io` capability are built. What remains is `collect` and `reduce` accumulators that combine in a fixed order across `P11` `join` branches, and the `random` and `clock` capabilities.
