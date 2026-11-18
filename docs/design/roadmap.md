# Roadmap and open proposals

Status: draft, 18 November 2026. This file links the open plans in `modules.md`, `performance.md`, `testing.md` and `docs/content/status.md`, and lists design ideas that are not approved. Nothing under "Open proposals" is decided.

## How the design files connect

Current `tasks -- bench` numbers, after the IR round-trip and single-site inlining: `sha256_records` runs `62,591,937` instructions, about 3.1x the `20,104,078` of `sha256_parameters`, and `compiler_builds_tasks` runs `102,276,610`. `std/` holds flat top-level modules, except `std/sys`. The open work falls into four tracks.

| ID | Item | Source | Depends on | Enables |
| --- | --- | --- | --- | --- |
| `P1a` | Instruction-class counts and seeded layout mode | `performance.md` | Current emitter (Step 4) | Judging changes under 5% (`P6b` to `P10`) without layout noise |
| `P6b` | Small-callee inlining rule | `performance.md` | ANF IR (Step 5), emitter size (Step 4) | Removes call overhead on small shared functions before unboxing, measured with `P1a` |
| `P7` | Record unboxing (worker/wrapper, CPR, read-only) | `performance.md` | ANF IR (Step 5) | Closes the `sha256_records` vs `sha256_parameters` gap; fewer short-lived allocations |
| `P8` | Dead record reuse, TRMC and loop regions | `performance.md` | `P7` | Constant-stack list building in `std/list.qdx`; fewer heap allocations in loops |
| `P3b` | Re-measure region exit zeroing and 3x scratch | `performance.md`, `status.md` | `P7`, `P8` | Decides whether zeroing moves to `raw_alloc`/`new_bytes` or uses `rep stosq`; makes large or frequent regions usable |
| `P9` | Direct IR backend with SSA linear-scan registers | `performance.md` | `P5` to `P8` | Removes the `compiler/ir/raise.qdx` round-trip (about 5.3% of compile time) and operand-stack push/pop traffic |
| `P10` | Condition-proven check removal | `performance.md` | `P1a`, `P9` | Drops redundant bounds and divisor checks if instruction-class counts justify it |
| `P11` | Deterministic fork-join parallelism | `performance.md` | Heap chunking design (`P9` helps) | Multi-core `world` steps, parallel compiler and test runs, Merkle-tree hashing (`H2` BLAKE3) |
| `M0` | Recursive `std/` discovery in tooling | `tasks/docs.qdx` | none | `std/crypto/...` or `std/hash/...` submodules without breaking `qdx test` or doc checks |
| `M1` | Local libraries, `build/libs/` and `qdx.lock` | `modules.md` | `std/sha256.qdx`, `hex_of` (built) | Pinned workspace dependencies; needed before remote packages (`M2`) |
| `M2` | GitHub fetch (DNS, TCP, TLS 1.3, HTTP, gzip, tar) | `modules.md` | `M1`, `std/sys` network calls, `std/sha256.qdx`, X25519, ChaCha20 | Remote `qdx get`; a real case for streaming byte and hash interfaces (`C1`) |
| `T1` | Test result cache (hash of reachable declarations and embeds) | `testing.md` | none | Incremental `qdx test`; makes mutation runs (`T2`) affordable on the whole workspace |
| `T2` | Mutation runs (`qdx test --mutants`) | `testing.md` | `compiler/checked` (built); faster with `T1` | Checks that inline `test` blocks fail on real bugs |
| `T3` | Generated inputs with shrinking, and DST | `testing.md`, `status.md` | Seeded PRNG (`E1`) | Property tests and deterministic simulation tests for `engine` and `std` |
| `H2` | Proposal: fast internal hash (BLAKE2b or BLAKE3) | New proposal | `M0` (`rotate_right_64` is built) | Fingerprints for the `T1` cache and `E2` world hashing; BLAKE3 scales with `P11` |
| `C1` | Proposal: static contracts | `status.md`, new proposal | Concrete cases (`M2` streams, `std/sha256` and `H2`, distinct `fixed`) | Generic code beyond `equatable` and `ordered` (`hasher`, `byte_source`, `shown`, `numeric`) |
| `E1` | Engine primitives (component iteration, skip reasons, seeded PRNG, distinct `fixed`, world freeing) | `status.md` | none | PRNG for `T3`, `fixed` for `C1`, declarative game rules |
| `E2` | World save/load and deterministic world hash | `status.md` | Faster with `H2` | Replay checks across machines; persistence |
| `L1` | Proposal: library and compiler fixes (`sorted` merge sort, `contains` jump, `stdin`, multiple compiler errors) | `status.md`, new proposal | none | Removes $O(n^2)$ library paths; better compiler errors |

### Dependencies between tracks

1. Package fetching (`M1`, `M2`), test caching (`T1`), mutation runs (`T2`) and library work (`L1`, `H2`) do not wait on `P7` to `P11`. The performance work changes the IR and backend under them.
2. The IR passes (`P6b`, `P7`, `P8`) should settle on ANF (`compiler/ir/`) before `P9` removes `raise.qdx`. `T2` mutates `compiler/checked/`, which comes before lowering, so `P9` does not affect it.
3. Region exit zeroes the whole region allocation with `rep stosb`, and `moves_blocks` allocates 3x scratch (`compiler/codegen/regions.qdx`). A `region` around a phase whose kept output is close to its total allocation, or whose lifetime ends just before process exit (`checked_func`, `gen_program`), is slower today. The fix (`P3b`) comes after `P7` and `P8` reduce allocations (`performance.md`, Step 3).
4. `M1` (`qdx.lock`) and `M2` (GitHub, TLS) need SHA-256 (`std/sha256.qdx`) to match outside tools, and `tasks/benchmarks/sha256_*` stay fixed as calibration targets for `P7` and `P9`. Internal users (`T1` cache, `E2` world hash, compiler and build fingerprints) have no protocol to match and can use a faster hash (`H2`).

## Development order

Tracks A to D can move in parallel where dependencies allow. Inside a track, follow the numbered order.

### Track A: compiler and performance (`performance.md`)

1. `P1a`: add an instruction-class breakdown to `--count-instructions`, and a seeded code layout mode, so timing changes under 5% can be judged.
2. `P6b`: add the small-callee size rule in `compiler/ir/inline.qdx`.
3. `P7`: build record unboxing (worker/wrapper, CPR, read-only record scalarization) and measure `sha256_records` against `sha256_parameters`.
4. `P8`: build dead record reuse, TRMC for list constructors, and loop-carried regions.
5. `P3b`: re-measure `region` exit zeroing (`rep stosb` or zeroing at allocation) and 3x scratch after `P7` and `P8` remove temporary records.
6. `P9`: generate x86-64 directly from ANF IR with SSA linear-scan register allocation, and remove `compiler/ir/raise.qdx`.
7. `P10`, then `P11`: condition-proven check removal (only if `P1a` numbers justify it), then deterministic fork-join parallelism.

### Track B: modules, cryptography and packages (`modules.md`)

1. `M0` and `M1`: make `tasks/docs.qdx:library_sources()` handle `std` submodules (`M0`), and build local library pinning (`qdx get/update/verify`, `build/libs/`, `qdx.lock`) with the existing `sha256` (`M1`).
2. `H2`, if chosen: add `std/crypto/blake2b` or `std/crypto/blake3`, or both, under the module layout in proposal 1. Leave `tasks/benchmarks/sha256_*` unchanged.
3. `M2`: add TLS 1.3 (X25519, ChaCha20-Poly1305), DNS and TCP (`std/sys`), HTTP/1.1, gzip and tar for GitHub sources. Note whether `M2` and `H2` show the streaming interface that `C1` would need.

### Track C: testing (`testing.md`)

1. `T1`: cache test results by hash, so `qdx test` skips unchanged reachable declarations and embedded files. It can start with `sha256` and switch to `H2` later.
2. `T2`: add `qdx test --mutants <program> <function>` over `compiler/checked/`, using `T1` for speed.
3. `T3`: add seeded generated inputs with shrinking after `E1` settles the engine's PRNG design.

### Track D: library, engine and language (`status.md`)

- Any time (`L1`): replace insertion sort in `std/list.qdx:sorted` with merge sort; in `std/bytes.qdx:contains`, jump between occurrences of the first byte; add `stdin` reading to `std/io.qdx`; report more than one compiler error, and handle stack overflow.
- Engine (`E1`, then `E2`): component queries, step skip reasons, seeded PRNG, a distinct `fixed` type (`status.md`), world freeing, then deterministic world hashing (`E2`, which can use `H2`) and serialization.
- Contracts (`C1`): revisit only after `H2`, `M2` streams and `fixed` exist and show which signatures are needed.

## Open proposals

None of these are decided. Each records options and limits found in the current compiler.

### Proposal 1: module layout for cryptography and fast hashing (`M0`, `H2`)

- Reasons not to add new algorithms as flat files in `std/`:
  - `compiler/workspace/workspace.qdx` (`library_tokens`) loads every `.qdx` file in root `std/` into every compilation. Crypto and compression code there adds parse, resolve and check time to every build, even though `compiler/ir/reach.qdx` removes unused code later.
  - Every `pub` name in root `std/` shares one namespace, which forces long prefixes such as `sha256_*` in `std/sha256.qdx`.
- Limit from `compiler/resolve/cycles.qdx`:
  - Subdirectories such as `std/crypto/blake3` (or `std/blake3`) already work in `compiler/workspace/workspace.qdx` (`directory_of`) and `compiler/lex/lexer.qdx` (`continues_address`). They load only when code addresses them with `@...`.
  - `is_outside_the_rule` in `cycles.qdx` exempts only the `<...>` internal modules (`<prelude>`, `<world runtime>`, `<test runtime>`), not `std`. So dependencies must go one way: `std/crypto/*` may call helpers in `std/` (`little_endian`, `hex_of`, `slice`, `reversed`) as long as `std/` never calls into `std/crypto/*`.
- Possible layout:
  - Root `std/` keeps core data types and system wrappers (`bytes`, `list`, `map`, `maybe`, `io`, `process`).
  - Hashes, MACs, ciphers and key exchange go under `std/crypto/<alg>/`, or flat `@std/<alg>` if short addresses matter more than grouping. Modules with the same role use the same names, for example `hash(...)`, `hasher`, `init(...)`, `with_bytes(...)`, `digest(...)` and `keyed(...)`.
  - `std/sha256.qdx` stays where it is. Moving it to `std/crypto/sha256` behind a wrapper in `std/` would create a cycle unless the moved module used no helpers from root `std/`. `tasks/benchmarks/sha256_*` stay unchanged as compiler baselines.
- Hash candidates:
  - BLAKE2b: 64-bit `int` arithmetic with no `& 0xffffffff` mask per operation (unlike `std/sha256.qdx`), `rotate_right_64` as one instruction (already built), little-endian byte order, 12 rounds over 128-byte blocks. It suits scalar single-core code, which is what qdx produces today.
  - BLAKE3: 7 rounds of 32-bit ARX and a Merkle tree over 1 KiB chunks. Slower per word than BLAKE2b without SIMD, but its tree splits across cores once `P11` lands. One function covers plain, keyed and extendable output.

### Proposal 2: static contracts (`C1`)

- Open question: build contracts now, before two concrete implementations exist, or wait until `H2` (two hashers) and `M2` (streams over files, `bytes`, TLS, gzip) show real shared signatures. Today the two constraints, `equatable` and `ordered`, are hardcoded in `compiler/check/instances.qdx`.
- Constraints a design would need to meet:
  1. Static monomorphization only, no vtables. `compiler/codegen/regions.qdx` (type-specific copy and scan) and structural `==` and `<` need every concrete type at compile time, and qdx has no function values (`docs/content/differences.md`). A user contract would extend `[T: ordered]` through the monomorphization in `compiler/check/instances.qdx`. That keeps calls direct and keeps the finite-instantiation rule (`docs/content/language.md`).
  2. Coherence. Following the module rule that collisions must be impossible, an implementation of contract `C` for type `T` would be legal only in the directory that defines `T` or the one that defines `C`, never a third. That would allow at most one implementation per type and contract pair in a workspace.
  3. Value signatures. qdx values are immutable and dot syntax reads fields only. Contract functions take and return values, for example `with_bytes(state: self, data: bytes) -> self` and `digest(state: self) -> bytes`, in the same way as `pub opaque ... ordered as map_entries` in `std/map.qdx`.
  4. Small contracts. Prefer narrow ones (`hasher`, `byte_source`, `shown`, and `numeric` if `fixed` becomes distinct) over large bundles. Where the set of choices is closed and small, keep using `union` and `match` (`differences.md`).

### Proposal 3: region exit overhead (`P3b`)

- Profiling during the compiler refactor: regions that return an `int` or `bool`, use about 8 to 500 KB and keep `0` bytes caused no regression. Regions around `checked_func` (`+5.72M` instructions) and `gen_program` (`+18.45M` instructions, `+2,983` page faults, `6.1 MB` used, `60 KB` kept) slow things down, because of `rep stosb` clearing on exit and the 3x scratch reservation.
- Until `P3b`, use regions only around multi-phase work with small kept outputs. When `P3b` runs, test `rep stosq` and zeroing at allocation (`raw_alloc`, `new_bytes`) as `performance.md` describes.

### Proposal 4: library and compiler fixes (`L1`)

- Replace the $O(n^2)$ insertion sort in `std/list.qdx:sorted` with merge sort (`docs/content/status.md`, Known problems).
- Speed up `std/bytes.qdx:contains` by jumping to each occurrence of the first byte with `index_of_byte` before calling `starts_at`.
- Close other gaps from `docs/content/status.md` when there is time: `stdin` reading in `std/io.qdx`, a distinct `opaque fixed` type with overflow handling in `engine/fixed.qdx`, and reporting more than one compiler error.
