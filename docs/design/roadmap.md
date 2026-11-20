# Roadmap and open proposals

Status: draft, 18 November 2026. This file ties together the open plans in `core.md`, `modules.md`, `performance.md`, `testing.md`, `reflection.md`, `commands.md`, `stack.md`, `backend.md` and `docs/content/status.md`, and collects design ideas that have not been approved. Nothing under "Open proposals" is decided.

Every track follows the principle in `core.md`, which says that the compiler knows a small, fixed set of primitives and that features are written in `core`, `std` or `engine` on top of them. Work that would teach the compiler one library's feature is redesigned as a general primitive and library code, and the compiler should shrink over time while the libraries grow.

## How the design files connect

As of the IR round-trip and single-site inlining, `tasks -- bench` counts `62,591,937` instructions for `sha256_records` against `20,104,078` for `sha256_parameters`, so the record version still costs about 3.1x as much. `compiler_builds_tasks` runs `102,276,610`. `std/` is made of flat top-level modules apart from `std/sys`. The open work falls into the tracks below.

| ID | Item | Source | Depends on | Enables |
| --- | --- | --- | --- | --- |
| `P1a` | Instruction-class counts and seeded layout mode | `performance.md` | Current emitter (Step 4) | Judging changes under 5% (`P6b` to `P10`) without layout noise |
| `P6b` | Small-callee inlining rule | `performance.md` | ANF IR (Step 5), emitter size (Step 4) | Removes call overhead on small shared functions before unboxing, measured with `P1a` |
| `P7` | Record unboxing: read-only records and worker/wrapper are built, CPR is left | `performance.md` | ANF IR (Step 5) | Closes the `sha256_records` vs `sha256_parameters` gap; fewer short-lived allocations |
| `P8` | Dead record reuse and loop regions; TRMC is built | `performance.md` | `P7` | Constant-stack list building in `std/list.qdx`; fewer heap allocations in loops |
| `P3b` | Re-measure region exit zeroing and 3x scratch | `performance.md`, `status.md` | `P7`, `P8` | Decides whether zeroing moves to `raw_alloc`/`new_bytes` or uses `rep stosq`; makes large or frequent regions usable |
| `P9` | Direct IR backend with SSA linear-scan registers | `backend.md` | `P5` to `P8` | Removes the `compiler/ir/raise.qdx` round-trip (about 5.3% of compile time) and operand-stack push/pop traffic |
| `D1` | A stack that grows on a fault with no check per call, and general tail calls through callee-removes-arguments | `stack.md` | `P7`, `P8`, `P9` | Recursion limited only by memory; functions that call each other last run forever in constant stack |
| `P10` | Condition-proven check removal | `performance.md` | `P1a`, `P9` | Drops redundant bounds and divisor checks if instruction-class counts justify it |
| `P11` | Deterministic fork-join parallelism | `performance.md` | Heap chunking design (`P9` helps) | Multi-core `world` steps, parallel compiler and test runs, Merkle-tree hashing (`H2` BLAKE3) |
| `R1` | Traits and reflection, reading and constructing values, with notes and refusals still to add | `reflection.md` | none | `K1`'s parser in `std`; hash for `T1` and `E2`; serialization for `E2`; `show`; comparison in `core`; generic traversal in compiler passes |
| `K1` | Command lines as `command_line` in `std`, over an ordinary union with notes | `commands.md` | `R1` notes and refusals | Typed commands, derived help and errors for the compiler, `tasks/` and every qdx tool; the `--layout-seed` option of `P1a` |
| `S1` | `core` beside `std`, with the syntax standing for `core` names and comparison, list literals and test printers moved out of the compiler, after checking only what is reached and dot calls found by type, which are built | `core.md` | `P6b`, `P7` if derived comparison costs more | A compiler that knows only primitives; library code costs nothing where unused; private names per directory; one form for every library name; the layout `H2` and `K1`'s parser land in |
| `M1` | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | `std/sha256.qdx`, `hex_of` (built) | Pinned workspace dependencies; needed before remote packages (`M2`) |
| `M2` | GitHub fetch (DNS, TCP, TLS 1.3, HTTP, gzip, tar) | `modules.md` | `M1`, `std/sys` network calls, `std/sha256.qdx`, X25519, ChaCha20 | Remote `qdx get`; a real case for streaming byte and hash interfaces (`R1`) |
| `T1` | Test result cache (hash of reachable declarations and embeds) | `testing.md` | none | Incremental `qdx test`; makes mutation runs (`T2`) affordable on the whole workspace |
| `T2` | Mutation runs (`qdx test --mutants`) | `testing.md` | `compiler/checked` (built); faster with `T1` | Checks that inline `test` blocks fail on real bugs |
| `T3` | Generated inputs with shrinking, and DST | `testing.md`, `status.md` | Seeded PRNG (`E1`) | Property tests and deterministic simulation tests for `engine` and `std` |
| `H2` | Proposal: fast internal hash (BLAKE2b or BLAKE3) | New proposal | `S1` (`rotate_right_64` is built) | Fingerprints for the `T1` cache and `E2` world hashing; BLAKE3 scales with `P11` |
| `E1` | Engine primitives (component iteration, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | none | PRNG for `T3`, `fixed` for `R1`, declarative game rules |
| `E2` | World save/load and deterministic world hash | `status.md` | Faster with `H2` | Replay checks across machines; persistence |
| `L1` | Proposal: library and compiler fixes (`sorted` merge sort, `contains` jump, `stdin`, multiple compiler errors) | `status.md`, new proposal | none | Removes $O(n^2)$ library paths; better compiler errors |

### Dependencies between tracks

1. Package fetching (`M1`, `M2`), test caching (`T1`), mutation runs (`T2`), library work (`L1`, `H2`), reflection (`R1`) and command lines (`K1`) do not have to wait for `P7` to `P11`, because the performance work only changes the IR and backend underneath them.
2. The IR passes `P6b`, `P7` and `P8` should settle on ANF (`compiler/ir/`) before `P9` removes `raise.qdx`. `T2` mutates `compiler/checked/`, which sits before lowering, so `P9` leaves it unaffected.
3. Region exit zeroes the whole region allocation with `rep stosb`, and `moves_blocks` reserves 3x scratch (`compiler/codegen/regions.qdx`). As a result a `region` currently slows down any phase whose kept output is close to its total allocation, or whose lifetime ends just before the process exits, which describes both `checked_func` and `gen_program`. The fix, `P3b`, has to wait until `P7` and `P8` have reduced allocations (`performance.md`, Step 3).
4. Moving comparison into `core` (step 6 of `core.md`) must not slow `tasks -- bench`. If derived equality and order cost more than the compiler's routines, `P6b` and `P7` come first, because performance requirement 6 makes the optimiser, not the compiler's feature set, responsible for that gap.
5. `M1` (`qdx.lock`) and `M2` (GitHub, TLS) need SHA-256 (`std/sha256.qdx`) to agree with outside tools, and `tasks/benchmarks/sha256_*` stay fixed as calibration targets for `P7` and `P9`. Internal users such as the `T1` cache, the `E2` world hash and compiler or build fingerprints have no protocol to match, so they are free to use a faster hash (`H2`).

## Development order

Track E comes first, because reflection is what `K1`, `T1`, `E2` and `show` build on, and `P1a` waits for `K1`. `S1` comes before `K1`, because `K1` adds library code and should be written in the new layout. The other tracks can move in parallel wherever dependencies allow, while the steps inside each track follow their numbered order.

### Track A: compiler and performance (`performance.md`)

1. `P1a` adds an instruction-class breakdown to `--count-instructions` and a seeded code layout mode, so that timing changes under 5% can be judged.
2. `P6b` adds the small-callee size rule in `compiler/ir/inline.qdx`.
3. `P7` builds record unboxing and measures `sha256_records` against `sha256_parameters`. Read-only records and worker/wrapper are built, which took `sha256_records` from 3.4 to 1.97 times the instructions of `sha256_parameters`, and CPR is left.
4. `P8` builds dead record reuse, TRMC for list constructors, and loop-carried regions.
5. `P3b` re-measures `region` exit zeroing and the 3x scratch once `P7` and `P8` have removed the temporary records, comparing `rep stosb` with zeroing at allocation.
6. `P9` generates x86-64 directly from ANF IR with SSA linear-scan register allocation, which retires `compiler/ir/raise.qdx`.
7. `P10` removes checks that an enclosing condition already proves, but only if the `P1a` numbers justify it, and `P11` then adds deterministic fork-join parallelism.

### Track B: modules, cryptography and packages (`modules.md`)

1. `S1` splits the library into `core` and `std` as `core.md` describes, and `M1` builds local library pinning (`qdx get`, `qdx update`, `qdx verify`, `build/libs/` and `qdx.lock`) on top of the existing `sha256`.
2. `H2`, if we take it, adds BLAKE2b, BLAKE3 or both as `std/crypto/<algorithm>` with an `impl hasher`, beside `std/crypto/sha256`, leaving `tasks/benchmarks/sha256_*` untouched.
3. `M2` adds what GitHub sources need, which is TLS 1.3 with X25519 and ChaCha20-Poly1305, DNS and TCP in `std/sys`, and HTTP/1.1, gzip and tar. It is also the point to check whether `M2` and `H2` reveal the streaming interface that a `byte_source` trait from `R1` would need.

### Track C: testing (`testing.md`)

1. `T1` caches test results by hash, so `qdx test` skips any test whose reachable declarations and embedded files have not changed. It can start on `sha256` and move to `H2` later.
2. `T2` adds `qdx test --mutants <program> <function>` over `compiler/checked/`, relying on `T1` for speed.
3. `T3` adds seeded generated inputs with shrinking once `E1` has settled the engine's PRNG design.

### Track D: library, engine and language (`status.md`)

- `L1` can be done at any time. It replaces the insertion sort in `std/list.qdx:sorted` with merge sort, makes `std/bytes.qdx:contains` jump between occurrences of the first byte, adds `stdin` reading to `std/io.qdx`, and lets the compiler report more than one error and handle stack overflow.
- The engine work runs from `E1` to `E2`. `E1` adds component queries, step skip reasons, a seeded PRNG, a distinct `fixed` type (`status.md`) and world freeing, and `E2` follows with deterministic world hashing, which can use `H2`, and serialization.

### Track E: traits, reflection and command lines (`reflection.md`, `commands.md`)

1. `R1` has traits, derived functions and `others` built. Notes and refusals follow, in the order of work in `reflection.md`.
2. `K1` then writes `command_line` in `std` over an ordinary union and its notes, and moves the compiler and `tasks/` onto it. It lands before `P1a` so that `--layout-seed` is declared the new way.

## Open proposals

None of these are decided. Each records the options, and the limits found in the current compiler, so later work starts from facts.

### Proposal 1: fast hashing (`H2`)

Where new algorithms go is decided in `core.md`. Each is a directory of `std/crypto` with an `impl` of `core`'s `hasher`. `tasks/benchmarks/sha256_*` stay as they are, as compiler baselines. Which algorithm is still open, and two are candidates.

- **BLAKE2b** works in 64-bit `int` arithmetic, so it needs none of the `& 0xffffffff` masking that `std/sha256.qdx` does on every operation, and its rotation is a single `rotate_right_64` instruction, which is already built. With little-endian byte order and 12 rounds over 128-byte blocks, it suits the scalar single-core code that qdx produces today.
- **BLAKE3** runs 7 rounds of 32-bit ARX over a Merkle tree of 1 KiB chunks. Without SIMD it gets less done per word than BLAKE2b, but the tree splits across cores once `P11` lands, and a single function covers plain, keyed and extendable output.

### Proposal 2: region exit overhead (`P3b`)

Profiling during the compiler refactor showed that regions which return an `int` or `bool`, use somewhere between 8 and 500 KB and keep nothing caused no regression. The regions around `checked_func` and `gen_program` did slow things down, by `+5.72M` instructions for the first and by `+18.45M` instructions and `+2,983` page faults for the second, which used `6.1 MB` and kept `60 KB`. Both costs come from `rep stosb` clearing on exit and from the 3x scratch reservation.

Until `P3b`, regions belong only around multi-phase work that keeps a small output. When `P3b` runs, it should try `rep stosq` and zeroing at allocation (`raw_alloc`, `new_bytes`), as `performance.md` describes.

### Proposal 3: library and compiler fixes (`L1`)

- Replace the $O(n^2)$ insertion sort in `std/list.qdx:sorted` with merge sort (`docs/content/status.md`, Known problems).
- Speed up `std/bytes.qdx:contains` by using `index_of_byte` to jump to each occurrence of the first byte before calling `starts_at`.
- Close the other gaps listed in `docs/content/status.md` as time allows, namely `stdin` reading in `std/io.qdx`, a distinct `opaque fixed` type with overflow handling in `engine/fixed.qdx`, and reporting more than one compiler error.

### Proposal 4: worlds as engine code

Worlds are the largest feature the compiler still holds that is not a primitive. The compiler parses `component` and `world` declarations, makes each world's unions and functions in `compiler/builtins`, generates `k_world` operations in the code generator, and adds the 648-line world runtime in `compiler/runtime/world.qdx` to any program that declares a world. Under the principle of `core.md`, a world belongs in `engine/` as library code. Its components would be ordinary records, and the world a type whose storage, spawning, queries and steps the engine derives by reflecting over the components it holds.

Before this is decided, it needs two facts. The first is which world operations reflection cannot express today, which would name the general primitive to add, if any. The second is what the engine's world benchmark costs as library code against the compiler's version, which performance requirement 6 makes the optimiser's problem rather than a reason to keep worlds in the compiler. `E1` and `E2` add to worlds, so the answer is best known before they start.
