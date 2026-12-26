# Standard Library Organization, Prelude, Hashing and Collections

Status: partly built, revised 13 December 2026. Steps 1 to 5 of the order of work are built and documented in `docs/content/library/collections.md`, `docs/content/library/traits.md` and `docs/content/internals/compiler.md`. Step 6 was settled differently on 15 December 2026. There is one library, `std`, and one prelude, `std/prelude`, which lists the modules every program has and the few loaded on use. `core/` is gone, and its folders are directly in `std`, as `docs/content/internals/reasons.md` explains. Loading only the folders a program uses and taking the names of `std/simd` and `std/reflect` out of the prelude are open, and so is step 7. The problem and design below describe the library as it was before that work.

This document records the planned reorganization of `core/` and `std/`, the replacement of the current flat prelude mechanism with a unified trigger-based curated prelude, and the design for non-cryptographic hashing and collections (`Map` and `List`).

## Problem

Today, four tensions show up as the library grows beyond a handful of files:

1. **Directory layout is coupled to bare-name visibility.**
   - `core/` is a flat directory whose `pub` names are always bare and unconditionally loaded into every program.
   - `std/` root (`std/output.qdx`, `std/arguments.qdx`) is a second flat directory whose `pub` names are bare and loaded as one bundle.
   - Any structured subdirectory (`std/io`, `std/process`, `std/crypto/sha256`, `core/machine`) requires writing `@module/path` at every type annotation and constructor call.
   - As a result, adding an everyday collection either bloats flat `core/` (loaded by every program) or forces verbose `@std/collections` annotations on every function signature.

2. **The current prelude mechanism has structural quirks.**
   - `compiler/source/names.qdx` hardcodes `prelude_module = "std"`.
   - `compiler/resolve/resolve.qdx` only sets `prelude_missed = true` in `value_resolved`, not `resolve_name` — so bare **types** and **traits** in `std/` cannot trigger prelude loading at all.
   - `compiler/check/check.qdx` (`named_for`) uses a speculative two-pass retry: if any bare value name misses on pass 1 (for example `print`), it discards the entire parse and name-resolution pass, loads all of `std/` root, and re-parses and re-resolves the whole program from scratch.

3. **Traits and concrete algorithms have no clean non-crypto home.**
   - `core/hashed.qdx` deliberately defines `Hasher` and `Hash` without choosing an algorithm.
   - `std/crypto/` holds cryptographic hashes (`blake3`, `sha256`), which are far too heavy for hash tables.
   - There is no `std/hash/` home for fast, deterministic, non-cryptographic hash algorithms.

4. **Bare collection names are occupied by slow pointer-chasing structures.**
   - `core/map.qdx` occupies the bare name `Map` with an ordered persistent AVL tree (`K: ordered`). Profiling `qdx build compiler` shows AVL tree lookups + `@bytes_order` comparisons account for ~40–45% of total compile time.
   - `core/list.qdx` occupies the bare name `List` (and `[1, 2, 3]` literal syntax) with a singly-linked cons-list (`Nil()`/`Cons(head, tail)`), while the fast contiguous growable array is pushed to a separate name (`Vec`).
   - In both cases, the easiest default to write is the slower pointer-chasing structure rather than the 90%-case contiguous/hashed default.

## Requirements

In order of importance:

1. **Clear `core/` vs `std/` boundary (Rust-style):** `core/` holds OS-free language primitives, built-in types, and traits; `std/` holds concrete algorithms, collections, and OS/tooling modules.
2. **Shallow, predictable paths (Go-style):** 1–2 level module paths (`std/collections`, `std/hash`, `std/crypto/blake3`, `std/io`) so both coding agents and humans can guess paths accurately without deep hierarchies.
3. **Zero-noise everyday names without flat directories:** common types, traits, and functions are usable bare via a curated prelude, while their source files live in structured subdirectories.
4. **Unified, single-pass, per-module lazy loading:** `core/` and `std/` use the exact same lazy-loading mechanism — referencing a bare prelude name or operator loads only the module that defines it, in one pass, with no speculative re-parse/re-resolve.
5. **Deterministic value semantics:** every collection and default hasher in the library is deterministic across runs and machines (matching QDX's reproducible build and `Encode`/`Show` guarantees).
6. **Measured performance:** every library and compiler migration step passes `tasks -- seed`, `qdx bench` (deterministic + wall-clock), and `time compare` (self-build wall-clock + peak RSS).

## Design

### 1. `core/` vs `std/` split

- **`core/`** is no longer required to be a flat directory. It is organized by topic, just like `std/`, and holds only language-level vocabulary:
  - primitives & machine facts (`Integer`, `bytes`, `pointer`, `Simd`, `machine`)
  - fundamental value types (`Option`, `Result`, `List`, `Vec`, `stop`, `Function`) and reflection (`reflect`)
  - traits (`compare`, `Hash`, `Show`, `Encode`) — **traits only, no concrete hash algorithms**
- **`std/`** holds concrete implementations, organized in shallow 1–2 level directories:
  - `std/collections/` — concrete map/set/container implementations (`Map`, `OrderedMap`, future `set`, `deque`, `heap`)
  - `std/hash/` — fast deterministic non-cryptographic hashers (e.g. Wyhash / FxHash)
  - `std/crypto/` — cryptographic hashers (`blake3`, `sha256`, future keyed/DoS-resistant hashes if needed)
  - `std/io/`, `std/process/`, `std/cli/`, `std/test/`, `std/os/`

### 2. Unified trigger-based curated prelude (`token / name -> module`)

Instead of treating flat `core/` as always-loaded and flat `std/` root as a special retry bundle, **both `core/` and `std/` use one uniform lazy-loading mechanism** driven by a curated trigger table:

```text
# Syntax / operator triggers (examples)
==, !=, <, <=, >, >=          -> core/compare
[, list, nil, cons            -> core/list
++                            -> core/list, core/bytes
?                             -> core/result, core/option

# Bare identifier triggers (examples — final list to be confirmed)
equatable, ordered            -> core/compare
hashed, hasher, hash          -> core/hashed
shown, show                   -> core/shown
encoded, decoded              -> core/encoded
option, some, none            -> core/option
result, ok, err               -> core/result
vec, empty_vec                -> core/vec
panic                         -> core/stop
print, print_error            -> std/io
arguments                     -> std/os/sys/arguments
map, empty_map                -> std/collections/map
# Specialized modules (ordered_map@std/collections/ordered_map, put@std/io, @core/simd, @core/reflect, @std/test) stay explicitly addressed, not bare.
```

How it works in the compiler:

- **Loading (`compiler/workspace`):** while scanning token streams for `@module/path` addresses, `loaded_program_at` also checks bare identifier tokens and syntax/operator triggers against the prelude table and queues only the referenced modules (and their transitive `@...` dependencies).
  - A minimal program like `fn main() -> i64 { 0 }` loads **zero** `core/` and **zero** `std/` files.
  - A program using `==` loads `core/compare` without loading `core/encoded`, `core/simd`, `std/io`, etc.
  - A program using `Map` loads `std/collections/map` (and transitively `std/hash/...`, `core/hashed`, `core/compare`, `core/vec`) without loading `std/os/sys/fs`.
  - No `prelude_missed` ambient and no second parse/resolve pass in `compiler/check/check.qdx`.
- **Primitive `impl` invariant:** primitive trait `impl`s (for integers, `bool`, `bytes`) live in the **trait's own module** (which QDX already does in `core/compare`, `core/hashed`, `core/shown`, `core/encoded`). That guarantees that whenever a module requires `Hash` or `equatable`, transitive loading automatically brings in all primitive `impl`s with no special-case "always load `core`" rule.
- **Compiler-internal hooks (6 verified touchpoints):** the compiler only references 6 `core` names internally — `Part` (`compiler/check/check.qdx`), `panic` & `append` (`compiler/check/declare/entry.qdx`), `Function` (`compiler/check/context/symbols.qdx`), `?` → `Result`/`Option` (`compiler/check/context/try.qdx`), operator/method lookup (`compiler/check/context/homes.qdx`, `compiler/check/func/infer/expressions.qdx`), and diagnostic name stripping (`compiler/source/names.qdx`). Each points to its specific `core/...` submodule rather than flat `"core"`.
- **Resolution (`compiler/resolve`):** `resolve_bare` checks in order:
  1. Current directory (`own`)
  2. Compiler builtins
  3. Curated prelude (`prelude_module_of(name)`) — applied uniformly to **both** values (`value_resolved`) and types/traits (`resolve_name`).
- **Local shadowing (accepted trade-off):** a local declaration in a program's directory still wins over any prelude name. Because token scanning happens before scoping, shadowing a prelude name (e.g. a local `let map = ...` or `fn print()`) will conservatively load that prelude module, and dead-code elimination drops it afterward. That is sound and much cheaper than a two-pass re-parse.
- **No duplicate prelude names:** because the prelude is an explicit `name -> module` map, duplicate bare names are structurally impossible.

### 3. Hashing

- `core/hashed` keeps `Hasher` (`mix`, `mix_bytes`) and `Hash` (`hash[H: Hasher]`) with zero algorithm choice.
- `std/hash/` provides a fast, deterministic 64-bit non-cryptographic hasher implementing `Hasher`, plus a one-shot helper (e.g. `hash64[T: Hash](value: T) -> u64` or `i64`):
  - **Deterministic (unseeded):** same keys always produce the same hash and bucket layout, preserving reproducible builds and deterministic benchmarks.
  - **Fast on `bytes` and integers:** processes 64-bit chunks / multiply-xor-rotate mixing rather than byte-by-byte crypto rounds.
- `std/crypto/` continues to hold cryptographic digests (`blake3`, `sha256`). If DoS-resistant keyed hashing for untrusted network input is ever needed, a keyed hasher (e.g. SipHash) can live in `std/crypto/` without complicating the default deterministic table.

### 4. Collections: fast defaults bare, specialized variants explicit

Every bare collection name in the prelude is the **90%-case, cache-friendly default**; every specialized, persistent, tree, or linked variant is explicitly named and explicitly addressed under `std/collections/`:

| Bare default (in prelude) | Specialized variant (explicit `@std/collections/...`) |
| --- | --- |
| **`Vec[T]`**, items side by side in one block that grows | **`LinkedList[T]`**, a chain of `Nil()` and `Cons(head, tail)` |
| **`Map[K, V]`** — flat `IndexMap`-style hash map | **`OrderedMap[K, V]`** — persistent AVL tree |
| **`Set[T]`**, a set on top of `Map` (`collections.md`) | **`OrderedSet[T]`**, a set on top of `OrderedMap` (`collections.md`) |

#### Sequences: `Vec[T]` and `LinkedList[T]`

Decided 25 December 2026. It replaces the plan to give the name `List` to what `Vec` is.

- **`Vec[T]` is the everyday type,** and `[1, 2, 3].to_vec()` makes one. `[1, 2, 3]` alone makes a fixed array once those are built (`arrays.md`). The chain moves to `LinkedList@std/collections/linked_list`, for the few programs that need it. The name `List` goes away, so nobody takes the slow one by accident.
- **Why `Vec`.** Ownership takes `Box`, `Rc`, `Arc` and `Send` from Rust, and people and agents who know those expect `Vec` beside them. The two types also exist side by side today, so code moves from one to the other a file at a time. A `List` that changed its meaning would change 5,300 places at once.
- **Why before the representation of `O1`.** A record holds its fields inline, so one with a chain in it would hold the whole first item (`ownership.md`, The audit).

Most code goes through a `Vec` with a `for` (`loops.md`). Of the 1,802 places that take a list apart today, 77% go through every item, 14% read the first one, and 8% need the rest of the list.

Those 8% get a pattern with `&[T]`, which comes before `O1` (`roadmap.md`), and stay as they are until then.

```text
fn sum(items: &[i64], total: i64) -> i64 {
  match items {
    [] => total,
    [first, ..rest] => sum(rest, total + first)
  }
}
```

- **`rest` copies no item.** It is a borrowed `&[T]`, which is where the rest starts and how many items it has. `items` is lent for as long as `rest` is used.
- **It waits for `O1`.** Before that it would need a rule of its own, such as that `rest` cannot be returned or stored, which `O1` would then replace.
- **How `rest` is held was measured** on 25 December 2026. As two plain values it walks 1,000 items in 224 ns, and as a record made each round in 1,430 ns, against 935 ns for a `List`.
- **The parser waits too.** It passes its remaining tokens through 146 functions, so it keeps `LinkedList` until `&[T]` is built.
- **Building** changes more than walking. Putting an item at the front of a `Vec` moves all the others, so code that collects at the front and reverses at the end becomes a `push` at the end.

| In `compiler/`, `std/` and `tasks/` on 25 December 2026 | Places |
| --- | --- |
| Take a list apart with `Cons(first, rest) =>` | about 1,700 |
| Make one from the front with `Cons(head: ...)` | about 1,100 |
| Turn one around with `.reverse()` | about 220 |

#### Maps (two-model strategy)

Different access patterns want different data structures; trying to force one map to solve all of them compromises both performance and semantics.

#### Default `Map[K, V]` (build now): Flat `IndexMap` / Python 3.7+ `dict`-style hash map
- **Representation:** an opaque record in `std/collections/map` backed by two `Vec`s:
  - a dense `Vec` of entries `(hash, key, value)` stored in **insertion order**
  - a sparse power-of-two index `Vec` (open addressing with linear probing) pointing into the dense `Vec`
- **Load factor & growth:** pure integer 75% max load threshold (`(used + 1) * 4 > slots.len() * 3`), doubling capacity on rehash.
- **Deletion (`without`):**
  - **Option A (tombstone + compact on rehash):** $O(1)$ amortized, preserves exact insertion order.
  - **Option B (swap-remove):** $O(1)$, keeps `entries` dense with no tombstones, moves the last entry into the removed slot (changes order on delete).
- **Why it fits QDX:**
  - With in-place `Vec` updates from `compiler/ir/unique/`, linear threading gives $O(1)$ amortized inserts and $O(1)$ lookups with zero pointer chasing, while copy-on-write preserves full value semantics if a map is shared.
  - Iteration (`.entries()`) is a sequential scan over the dense `Vec` in **deterministic insertion order**, with $O(n)$ cost and high cache locality.
- **Bounds:** `K: equatable` and `K: Hash` (no `K: ordered` required).
- **Equality (`==`):** order-independent entry-set equality (same keys map to equal values regardless of insertion order), while `.entries()` preserves deterministic insertion order.

#### Prerequisite: `compiler/ir/unique/` through record fields
Checking `compiler/ir/unique/solve.qdx` revealed a critical prerequisite before `Map[K, V]` can be fast:
- Currently, `VGet` (reading a record field like `self.entries`) returns `fresh: false` and drops `self` from `owned`.
- `VMake` only tracks per-slot freshness when `tagged == true` (unions), not records (`tagged == false`).
- `StFields` only propagates `fresh_fields` from a direct `VCall`, not from an owned record parameter.

Without extending `unique` to track uniqueness through record fields (`VMake` with `tagged == false`, `VGet` on owned records, and unique record parameters), `self.entries.push(...)` and `self.slots.with_at(...)` inside `map.with_entry` would copy both `Vec`s on every insert ($O(n^2)$). Extending `unique` fixes this generally for *every* QDX record wrapping a `Vec`.

#### Ordered map (renamed from current `Map`): `OrderedMap[K, V]`
- The existing balanced AVL tree (`K: ordered`) is renamed to `OrderedMap[K, V]` (`empty_ordered_map()`) under `std/collections/ordered_map`.
- **Not in the bare prelude** — called out explicitly (`OrderedMap@std/collections/ordered_map`) when sorted iteration, range/order semantics, or cheap persistent path-sharing on ordered keys is specifically needed.

#### Persistent hash map (deferred, profile-gated): CHAMP / HAMT
- Only implemented if profiling *after* migrating linear/build-once compiler tables shows that branched/persistent scopes (where copy-on-write on a flat `Vec` would copy too much) remain a measurable bottleneck.

#### Sets
- `Set[T]`, `OrderedSet[T]`, `VecDeque[T]` and `BinaryHeap[T]` are designed in `collections.md`, with what changes inside `Map` and `OrderedMap`.

#### Shared method API
Because QDX dispatches methods by receiver type, `Map[K, V]` and `OrderedMap[K, V]` expose the same method vocabulary and reuse `MapEntry[K, V]`:

| Method | Result | Notes |
| --- | --- | --- |
| `m.value_of(key)` | `Option[V]` | $O(1)$ expected (`Map`) / $O(\log n)$ (`OrderedMap`) |
| `m.contains(key)` | `bool` | membership check |
| `m.with_entry(key, value)` | same map type | insert or replace |
| `m.with_first_entry(key, value)` | same map type | insert only if absent |
| `m.without(key)` | same map type | remove key if present |
| `m.len()` | `i64` | entry count |
| `m.entries()` | `List[MapEntry[K, V]]` | insertion order (`Map`) / key order (`OrderedMap`) |

Switching a table between `Map` and `OrderedMap` is a 1–2 line change at its type/constructor site.

### 5. Audit of other `core/` and `std/` types

Checking the rest of the library for the same "specialized/slow type owning a bare name" mistake:

- **`bytes`** — already a contiguous byte buffer (`len`, indexing, slicing); fast by default, no competing type.
- **`Option[T]`**, **`Result[T, E]`**, **`Integer`**, **`bool`**, **`pointer`**, **`Function`** — minimal value/primitive representations, no competing variants.
- **Specialized items removed from bare scope (with concrete homes):**

| Item | Current location | Target location & visibility |
| --- | --- | --- |
| `Report`, `Difference`, `Outcome`, `ReportFile`, `claim_differs`, `claim_untrue`, `no_stop` | `core/report.qdx` (bare) | Move out of `core/` into **`std/test/`** (not bare; loaded only when compiling `test` blocks). |
| `Simd`, `u32x8_from`, `i32x8_from`, `u64x4_from`, `i64x4_from` | `core/simd.qdx` (bare) | Move to **`core/simd/`** (not bare; called as `@core/simd`, matching `core/machine`). |
| `Note`, `NoteValue`, `has_note`, `note_of`, ..., `find_case` | `core/note.qdx`, `core/cases.qdx` (bare) | Merge into **`core/reflect/`** (not bare; called as `@core/reflect`, matching `docs/design/reflection.md`). |
| `print`, `print_error`, `put` | `std/output.qdx` (all bare) | Move into **`std/io/`** and delete flat `std/output.qdx`. Keep `print` and `print_error` bare in the prelude; `put` is explicit `put@std/io(...)`. |

## Open questions for review

1. **Per-symbol prelude list:** each bare prelude name should be decided individually so the prelude stays small (e.g. `Map` is bare, `OrderedMap` is explicitly addressed). Finalize the exact list before Step 1 / Step 6.
2. **Deletion in `Map[K, V]`:** preserve insertion order via tombstones + rehash compaction, or use $O(1)$ swap-remove (or provide `without` = order-preserving and `without_swap` if needed)?
3. **Exact `core/` directory layout:** group under shallow buckets (`core/traits/`, `core/types/`, `core/machine/`) or one directory per topic (`core/compare/`, `core/hashed/`, `core/list/`, `core/vec/`, ...)?
4. **Name for the renamed AVL tree:** `OrderedMap[K, V]` (matches QDX's `ordered` trait) vs `tree_map[K, V]` (explicit about implementation).

## Order of work

### Track 1 — Prelude, `unique` for records, hashing, and hash `Map`
1. **Unified trigger-based curated prelude** (`compiler/source`, `compiler/workspace`, `compiler/resolve`, `compiler/check`):
   - Replace `prelude_module = "std"` and the speculative `prelude_missed` two-pass retry with the single-pass trigger table covering both types and values.
   - Verify existing `std/output.qdx` (`print`, `print_error`, `put`) and `std/arguments.qdx` (`arguments`) through the new mechanism, plus unit tests and `tasks -- seed`.
2. **Extend `compiler/ir/unique/` for record fields**:
   - Propagate uniqueness through `VMake` (records), `VGet` on owned records, and unique record parameters so `Vec` fields inside opaque records update in place.
   - Add unit tests and microbenchmarks verifying zero-copy in-place updates through record wrappers.
3. **Fast deterministic hasher (`std/hash/...`)**:
   - Implement a fast 64-bit non-cryptographic `Hasher` in `std/hash/` with unit tests, benchmarks, and docs in `docs/content/library/traits.md`.
4. **Rename AVL to `OrderedMap` and implement hash `Map` (`std/collections/`)**:
   - Move/rename current `core/map.qdx` → `std/collections/ordered_map` (`OrderedMap[K, V]`, explicitly addressed).
   - Implement `Vec`-backed `IndexMap`-style `Map[K, V]` in `std/collections/map` (bare in the curated prelude), add unit tests + `bench/` microbenchmarks, and update `docs/content/library/collections.md`.
5. **Migrate hot linear tables in `compiler/`**:
   - Convert high-traffic linear/build-once `OrderedMap[bytes, ...]` tables in `compiler/` to `Map[bytes, ...]` incrementally, gating each batch with `time compare -n 5 -w 1 --pin-cpu 0 -v` and `tasks -- seed`.
   - Re-profile `qdx build compiler` afterward to decide whether a persistent CHAMP/HAMT map is needed.
6. **Reorganize `core/` and `std/` subdirectories**:
   - Move flat `core/*.qdx` and `std/*.qdx` files into structured subdirectories backed by the unified trigger-based prelude, and update `docs/content/library/`.

### Track 2, `Vec` everywhere

7. **As fast as Rust's `Vec`.** Built on 25 December 2026, and compared in `docs/bench/vec.md`. Records are the exception, which wait for step 3 of `O1`.
8. **Loops** (`loops.md`), so that a walk is rewritten once.
9. **Moving the code,** a directory at a time, each step measured as Track 1 was. The parser stays on `LinkedList`. Begun on 26 December 2026 with `std/crypto/blake3`. `std/bytes`, `std/fmt` and `std/encoding/json` followed, with a `join` that allocates once. `split`, `lines` and `file_names` then gave a `Vec`. `entries` of both maps followed, with about 50 helpers in `compiler/` that walked them. The steps of the program tree followed, and every pass and the code generator work on that `Vec` itself. What each pass makes was compared byte for byte with the compiler before it, on this repository's programs and on 600 random ones. The functions of a program, the arms of a match, the cases of an arm, the arguments of a call, the fields of a record and their places, and the parameters and names a step or a match binds followed in the same way. The only chains left in the tree are the types in a call and the stored data of a program. What is left in `compiler/ir` are the lists its passes collect as they go. `compiler/check` goes by type and not by directory, since its lists are used in nearly all of them. Its block layouts and the checked tree are done, down to its functions and the lists that gather them. So are the values of the macro evaluator. Next is what else each check collects, and last the types and the parsed program.
   - `std/crypto/sha256` keeps its list of round constants for now. The optimiser writes out all 64 rounds when a list of known numbers is passed to a function that calls itself, and it does not do so for a `Vec` or a `for`, which makes hashing take 2.3 times the instructions. The constants become a fixed array, whose length is known (`arrays.md`), and unrolling a walk over one belongs to the LIR. That has to be there before this list goes.
10. **The end.** The chain moves to `std/collections/linked_list`, `[1, 2, 3]` makes a fixed array, and `List` is gone. This waits for `A1` (`arrays.md`), and so for the representation and the `&[T]` of `O1`. Until then `[1, 2, 3]` makes a `List`, so that its meaning changes only once.
