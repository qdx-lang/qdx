# Roadmap and open proposals

Status: 27 December 2026. This file tracks only open and deferred work. Each item has its design in the file its row names. Completed features are documented under `docs/content/`, and their design files are deleted.

Every item follows the rule in `docs/content/internals/reasons.md`: the compiler knows a small, fixed set of primitives, and features live in `std`. The repository scope is strictly `compiler/` and `std/`.

## Open and deferred work

| ID | Status | Item | Design doc | Depends on | Enables |
| --- | --- | --- | --- | --- | --- |
| `B2` | Open | Target-independent LLVM-style typed SSA LIR (`compiler/lir/`) with pure `load`/`store`/runtime-call lowering, verifier, text printer, and low-level SSA passes; `codegen/` consumes `lir` via structured `x86_inst` | `lir.md` | `O1` | Clean home for SCCP/GVN/LICM/DCE/`cold`/`P14`, eliminates `CRaw` byte decoder for `P12` IPRA, enables future non-x86 backends |
| `N2` | Proposal | A number held as two `f64`, with about 31 digits, as a type of the library | none yet | none | More digits than `f64` at a small part of the cost of `f128` |
| `K2` | Deferred | `macro` for code the safe way cannot write (draft), and reading the code given to a macro (macros are built) | `macros.md` | none | `R2`, claims of `V1` about known values |
| `K3` | Partial | A smaller and clearer `std/reflect` (the folders, the names, `as_code`, `try_make` and `Vec`s of cases and notes are built) | `reflect.md` | none | Shorter macros for JSON, `Decode` and walks |
| `K4` | Proposal | Functions that belong to a type, as `Command.new(...)` and `T.decode(...)`, and functions that change one setting of a `Command` (draft) | `making.md` | none, built after `O1` | Shorter names for making values, a smaller prelude |
| `K5` | Proposal | Patterns for numbers in a `match`, and pattern types as `u32 is 1..`, a number type with some of its numbers left out (draft) | `pattern-types.md` | none, built after `O1` | Divisors that are never 0, `Option` of a number in the room of the number |
| `G1` | Partial | Traits as parameters, `trait C`, so that one function can take a function that works for every type with any trait (built, with `std/reflect` on it), and the static and `dyn` forms of stored ones | `trait-parameters.md` | `O1` | Calls of stored functions through a table instead of a `match` |
| `O1` | Partial | Ownership and deterministic freeing (written `T`/`&T`/`&mut T` modes, first-class borrows with written lifetimes, explicit `.clone()`, regions placed at compile time with no copy-out, inline per-thread freelists, plain verb names, opt-in `Rc[T]`/`Arc[T]`, zero GC, every clone written, with `Box[T]` and records of two words built, and the check of moves on for `std/` and next for `compiler/`) | `ownership.md`, `inline-records.md` | none | General-purpose long-lived programs without leaks, final memory model for `B2` (`lir.md`) |
| `O2` | Open | Owned regions (frame and request arenas as values) and a bump heap for each `P11` task | `ownership.md` (outline, own doc to come) | `O1`, `P11` for task regions | Freeing a frame's or request's memory in one reset, parallel memory without `arc` |
| `M3` | Partial | Project manifest `qdx.json` with a `src/` root, workspaces, and a lockfile that pins the compiler (`std/encoding/json` is built) | `manifest.md` | none | One shape for every project, reproducible builds across machines |
| `S4` | Open | The rest of the collections, as `Set`, `OrderedSet`, `VecDeque` and `BinaryHeap`, a `Map` that finds its entries in groups, and `OrderedMap` as a B-tree with shared nodes | `collections.md` | `O1` for `OrderedMap` | Queues and sets that say what they are, large maps found 2 to 3 times as fast, a faster compiler |
| `S6` | Partial | Newer algorithms in `std`, for checking UTF-8, hashing and sorting (numbers as text and finding a text are built) | `algorithms.md` | `S4` for the hash and the heap, `O1` for the sort and the ordered map | UTF-8 beyond ASCII checked 12 to 28 times as fast, a faster `Map`, nearly sorted lists sorted 3 to 4 times as fast |
| `S1` | Partial | `Vec` in place of the linked `List` (the layout of `std`, the prelude, the hash `Map`, the compiler's own tables, and `&[T]` with `[first, ..rest]` are built) | `library.md` | `A1` for the last step | Fast-by-default collections, `O1` |
| `S7` | Proposal | `SmallVec[T, N]`, whose first items are kept inside it, and short text kept inside a `string` or in a type of its own, whichever is measured to be better | none yet | step 3 of `O1`, `A1` for `N` | Short lists and texts without the heap |
| `M2` | Open | GitHub fetch (DNS, TCP, TLS 1.3 with X25519 + ChaCha20-Poly1305, HTTP/1.1, gzip, tar) | `modules.md` | `M1`, sockets in `std/os/sys` | Remote `qdx add`, drives streaming byte/hash traits |
| `T3` | Open | Seeded property tests with shrinking, and deterministic simulation testing (DST) | `testing.md` | `T5` | Automated fuzzing and DST for `std` and user programs |
| `T5` | Partial | `qdx fuzz` and more fuzzers (the engine in `std/test/fuzz` and the fuzzer of the compiler are built) | `fuzzing.md` | `M3` for the folder of a project | `T3`, safer work on `S1` and `O1` |
| `T4` | Partial | `.case` files in `cases/` run by `qdx test --cases` in every project (tests after the functions of a `trait` or an `impl` are built) | `testing.md`, `manifest.md` | `M3` | Tests of whole programs outside this repository |
| `T6` | Partial | A faster `--profile`, and line numbers with `--debug` (`--stats`, `--profile` and `--coverage` are built) | `measuring.md` | `B2` for `--debug` | Slow code found without hand-made tools, for the compiler too |
| `D1` | Partial | Stacks for the branches of `join` and for tasks, 64 MB each (general tail calls and the main stack built) | `stack.md` | none | `P11`, `C3` |
| `P11` | Open | `join(f, g)` over workers, with the automatic trait `Send`, and the same result as one thread for a function without permissions (draft) | `parallelism.md` | `O1`, `C2`, `D1` | Parallel `tasks -- check`, 10+ GiB/s BLAKE3, the workers of `C3` |
| `A1` | Open | Fixed-size value arrays (`[T; N]`), which `[1, 2, 3]` makes, with const generics and static uniqueness in-place updates | `arrays.md` | step 3 of `O1` | Flat O(1) inline buffers without heap indirection |
| `C2` | Open | Permissions written as `#[uses(fs.read)]`, typed `extern` blocks for Linux, Windows and x86, and names that belong to libraries, in place of `io` | `capabilities.md` | `O1`, `M3` | A function's use of the outside visible above it, `qdx add` showing what a library calls |
| `C4` | Partial | `static mut`, whose use a permission shows (plain `static` with `#[keep]` is built), and parameters and `&mut` in place of `ambient`, `with` and `using` | `state.md` | `C2` for `static mut`, `C2` and `O1` for ambients | State that a signature always shows |
| `C3` | Proposal | Tasks that wait, each on its own stack of 64 MB, which can borrow because their handles are `linear`, and `channel` (draft) | `tasks.md` | `P11` | Servers with many connections |
| `P10` | Active | Stage 1 general-purpose optimisations (`P10a` to `P10f`, the parity of `P10g` and `P10j` built, the loop state of `P10g`, `P10h` and `P10i` next, and `P10k`, inlining small functions that branch, and `P10l`, filling cells in place only where that pays, to be designed, ahead of Stage 2 `P12` to `P14`) | `performance.md` | none | Exhausts general-purpose headroom against `gcc -O2` before whole-program qdx passes |
| `V1` | Proposal | Proofs, with `Proof[P]` a caller has to supply, `prove(P)` and a prover in the compiler that starts with boolean algebra and order | `proofs.md` | `B2` | Calls that cannot go wrong, facts for the optimiser and `P14` |
| `X1` | Open | Calls from programs in other languages, through exported functions behind a thunk that takes the System V or Windows x64 convention, switches to a qdx stack and sets up `r13`, `r14` and `r15`, with a page under `docs/content` for their writers. A `panic` gives an error to the caller and does not end its program, the handler for a full stack passes on signals that are not qdx's, and a thread gets its stack and freelists at its first call | none yet | `P12` (`abi.md`) | Libraries and plugins written in qdx for C, Rust and other languages |
| `F1` | Open | Canonical formatter (`qdx fmt`) with minimal token bridge in `compiler/fmt` and BLAKE3-cached `std/fmt` | `fmt.md` | none | Zero-config canonical formatting, CI/editor integration, and live-editable `std/fmt` without rebuilding `bootstrap/qdx` |
| `I3` | Open | Less work in checking for each copy of a generic function, and generated programs of growing size in `tasks` | `incremental.md` | none | A compiler that builds itself faster, and a warning when a step grows faster than the program |
| `I1` | Open | Parsing once for every OS, then checking each declaration once by a hash of its source, in memory and later on disk | `incremental.md` | none | Cheaper cross-OS checking, incremental rebuilds |
| `I2` | Proposal | Numbers in place of text for names inside the compiler | `names.md` | `S4` | One-word keys in the compiler's hot tables |
| `R2` | Deferred | Reflection over declarations (finding functions by notes) | `reflection.md` | none | Library-driven discovery without special compiler lists |
| `P15` | Open | Automatic `region` insertion for discarded expressions, flat-returning functions and non-escaping tail-loop iterations | `performance.md` | `O1` placement analysis | Reclaims temporary bump-heap allocations automatically without GC or manual `region` placement |

## Suggested order

1. **`Vec` everywhere (`S1`, `library.md`).** Built, but for its last step. What stays linked in `compiler/` waits for `O1`, and `List` itself for `A1`. A record that still holds one only grows when `O1` stores records inline, so none of it holds `O1` back.
2. **Ownership and memory (`O1`).** The representation first, which puts records side by side in memory, then the allocator, written modes and lifetimes, which `&[T]` takes too, deterministic drops, region placement without copy-out, `update` and `get_mut` in `std`, and opt-in `Rc[T]`/`Arc[T]`. Comes right after step 1 and waits for nothing else. New ideas get a row in the table above and are built later. Comes ahead of `B2` (`lir.md`) so `ir → lir` lowers directly from the final memory model. Fixed arrays (`A1`), owned regions (`O2`) and automatic regions (`P15`) follow it directly, and task regions wait for `P11`. Records inside a `Vec` come with it.
3. **A faster compiler.** None of these waits for `O1`, and `O1` does not wait for them. They come after it, since it changes what is measured.
   1. **Parsing once for every OS (`I1`, `incremental.md`).** Parsing and checking are most of the build of a small program.
   2. **Cheaper copies of generic functions (`I3`, `incremental.md`).** The number of copies the compiler makes of `std` functions for itself went from 115 to 5,241 in December, and the steps that handle each copy took the time the build gained since 23 December.
   3. **Numbers for local names (`I2`, `names.md`),** which is the first step of that design and needs no shared table.
4. **The project manifest (`M3`).** Next is `qdx.json`, `src/`, workspaces and the pinned compiler, with `cases/` and `qdx test --cases` (`T4`) in the same step.
5. **Permissions and `extern` (`C2`).** After the manifest, which holds the words and the directories, and after `O1`, whose borrows an `extern` passes. Before remote packages, so that `qdx add` shows what a library calls from the start. **Keeping checked results (`I1`)** comes right after, since `O1` and `C2` change what checking a declaration records and nothing later does.
6. **Collections (`S4`, `collections.md`).** The hash and the heap of `S6` (`algorithms.md`) are built with the types they belong to. The sort waits for step 3 of `O1`. `Set`, `OrderedSet`, `VecDeque`, `Map` in groups and `BinaryHeap` do not wait for `O1`, but come after it, so that they are written once. `OrderedMap` as a shared B-tree waits for `Rc[T]`. It is then measured on the compiler's scope tables, which decides whether a hash trie is still needed.
7. **Target-independent SSA LIR (`B2`, `lir.md`).** Introduce `compiler/lir/` (pure LLVM-style typed SSA with `phi`, verifier, text printer), lower `ir` to explicit `load`/`store`/runtime calls on the settled `O1` memory model, move classic low-level passes (SCCP, copy prop, GVN/CSE, LICM, DCE, `cold`) into `lir/`, and have `codegen/` emit structured `x86_inst` via unified linear-scan regalloc. A loop then arrives as a loop instead of a function that calls itself, so loops inside loops share their registers.
8. **Performance Stage 1 (`P10g` to `P10k`).** Finish all remaining general-purpose optimisations first (a loop's record state kept in registers, a match on a case already decided, a match on a field read kept in a register and names bound to names, small functions that branch copied into their callers) on `ir/` + `lir/` so benchmarks remain apples-to-apples with `gcc -O2` / Rust before Stage 2 whole-program passes (`P12` to `P14`, `P11`). The small helpers of `std` are measured here too. They were written quickly and tested for what they do, not for speed, so `strip_prefix`, `strip_suffix`, `repeat`, `min`, `max`, `abs`, `clamp`, `args`, `index_of`, `vec_repeat` and `to_bytes` each get a benchmark beside Rust's and are tuned where they fall behind. Before LIR and `O1` the numbers would not last.
9. **Canonical formatter (`F1`).** Minimal token bridge in `compiler/fmt` + BLAKE3-cached Wadler-Lindig formatter in `std/fmt` (`qdx fmt`, `--check`, `--stdin`), keeping formatting rules out of the compiler binary.
10. **Proofs (`V1`).** After `B2`, whose values carry the facts, and before Stage 2, whose vectorisation can use them.
11. **Performance Stage 2 (`P12` -> `P13` -> `P14`).** Whole-program qdx passes built on `lir/` + structured `x86_inst`: the qdx calling convention of `abi.md` (IPRA), closed-world closure devirtualisation, unboxed/SoA `Vec[Record]` + pure loop auto-vectorisation.
12. **Calls from other languages (`X1`).** Once the convention inside a program is settled, exported functions get a thunk from the System V and Windows x64 conventions, and `docs/content` gets a page for programs that call qdx.
13. **Remote packages (`M2`).** Networking and TLS 1.3 for remote `qdx add`, on the local libraries of `M1`.
14. **Property testing & DST (`T3`).** Seeded property tests with shrinking and deterministic simulation testing for `std` and user programs.
15. **Parallelism & concurrency (`D1` -> `P11` -> `C3`).** Stacks for branches, workers and `join`. Then tasks, groups and `channel`, on the same workers.
16. **Proposals & deferred (`N2`, the rest of `I2`, `R2`).** Revisit once concrete workloads justify them. 128-bit SIMD remains deferred, and so do `f16` and `bf16` vectors.

## Open proposals

### Fixed-size value arrays (`A1`)

Tracked in `arrays.md`. `[1, 2, 3]` makes one, which was decided on 26 December 2026, and what is open is how large arrays are stored. Builds on the multi-word value layout (`compiler/check/checked/layout.qdx`) and static uniqueness (`compiler/ir/unique`), and motivates const generics `[T; N]`.

### A number held as two `f64` (`N2`)

One `f64` holds the number and a second one the part that did not fit, which gives about 31 digits in the range of an `f64`. The functions of `std/math/generic/pair` already calculate this way inside `sin` and `exp`, so a public type would be a record with the same steps. Measured in qdx on 24 December 2026 on a Core i7-14650HX, a multiplication and an addition in a chain take 1.4 ns for `f64`, 5.9 ns for two of them and about 140 ns for `f128`. It waits for a program that needs more digits than `f64` and cannot pay for `f128`.

`f80` was weighed for the same use and left out. It has 19 digits, only x86 has it, and its values cannot live in the registers the compiler uses, so through `extern x86` every step would load and store them. In C that took 4.4 ns, against 3.6 ns for two `f64`.

### Questions about floats

- Whether code inside `ntdll.dll` can raise an exception with qdx's setting on, in which case the setting is put back around calls into Windows. Programs that print and grow the heap with it on have not raised one.
- A later processor family may not be able to raise these exceptions. Such a target would need a test after each operation, which cost nothing measurable in an experiment.
- Each worker thread of `P11` has to set MXCSR as the start routine does.
