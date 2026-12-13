# Standard Library Organization, Prelude, Hashing and Collections

Status: partly built, revised 13 December 2026. Steps 1 to 5 of the order of work are built and documented in `docs/content/library/collections.md`, `docs/content/library/traits.md` and `docs/content/internals/compiler.md`. Of step 6, `core/` is in folders with Rust's names and its bare names come from the prelude, which answers the third open question. Loading only the folders of `core/` a program uses, taking the names of `core/simd` and `core/reflect` out of the prelude, moving `core/report` into `std/testing` and moving the files directly in `std/` are open, and so is step 7. An `impl` for a built-in type may be in any folder of `core/`, not only beside its trait. The problem and design below describe the library as it was before that work.

This document records the planned reorganization of `core/` and `std/`, the replacement of the current flat prelude mechanism with a unified trigger-based curated prelude, and the design for non-cryptographic hashing and collections (`map` and `list`).

## Problem

Today, four tensions show up as the library grows beyond a handful of files:

1. **Directory layout is coupled to bare-name visibility.**
   - `core/` is a flat directory whose `pub` names are always bare and unconditionally loaded into every program.
   - `std/` root (`std/output.qdx`, `std/arguments.qdx`) is a second flat directory whose `pub` names are bare and loaded as one bundle.
   - Any structured subdirectory (`std/io`, `std/process`, `std/crypto/sha256`, `core/machine`) requires writing `@module/path` at every type annotation and constructor call.
   - As a result, adding an everyday collection either bloats flat `core/` (loaded by every program) or forces verbose `@std/collections` annotations on every function signature.

2. **The current prelude mechanism has structural quirks.**
   - `compiler/source/names.qdx` hardcodes `prelude_module = "std"`.
   - `compiler/resolve/resolve.qdx` only sets `prelude_missed = true` in `value_resolved`, not `name_resolved` — so bare **types** and **traits** in `std/` cannot trigger prelude loading at all.
   - `compiler/check/check.qdx` (`named_for`) uses a speculative two-pass retry: if any bare value name misses on pass 1 (for example `print`), it discards the entire parse and name-resolution pass, loads all of `std/` root, and re-parses and re-resolves the whole program from scratch.

3. **Traits and concrete algorithms have no clean non-crypto home.**
   - `core/hashed.qdx` deliberately defines `hasher` and `hashed` without choosing an algorithm.
   - `std/crypto/` holds cryptographic hashes (`blake3`, `sha256`), which are far too heavy for hash tables.
   - There is no `std/hash/` home for fast, deterministic, non-cryptographic hash algorithms.

4. **Bare collection names are occupied by slow pointer-chasing structures.**
   - `core/map.qdx` occupies the bare name `map` with an ordered persistent AVL tree (`K: ordered`). Profiling `qdx build compiler` shows AVL tree lookups + `@bytes_order` comparisons account for ~40–45% of total compile time.
   - `core/list.qdx` occupies the bare name `list` (and `[1, 2, 3]` literal syntax) with a singly-linked cons-list (`nil()`/`cons(head, tail)`), while the fast contiguous growable array is pushed to a separate name (`vec`).
   - In both cases, the easiest default to write is the slower pointer-chasing structure rather than the 90%-case contiguous/hashed default.

## Requirements

In order of importance:

1. **Clear `core/` vs `std/` boundary (Rust-style):** `core/` holds OS-free language primitives, built-in types, and traits; `std/` holds concrete algorithms, collections, and OS/tooling modules.
2. **Shallow, predictable paths (Go-style):** 1–2 level module paths (`std/collections`, `std/hash`, `std/crypto/blake3`, `std/io`) so both coding agents and humans can guess paths accurately without deep hierarchies.
3. **Zero-noise everyday names without flat directories:** common types, traits, and functions are usable bare via a curated prelude, while their source files live in structured subdirectories.
4. **Unified, single-pass, per-module lazy loading:** `core/` and `std/` use the exact same lazy-loading mechanism — referencing a bare prelude name or operator loads only the module that defines it, in one pass, with no speculative re-parse/re-resolve.
5. **Deterministic value semantics:** every collection and default hasher in the library is deterministic across runs and machines (matching QDX's reproducible build and `encoded`/`shown` guarantees).
6. **Measured performance:** every library and compiler migration step passes `tasks -- seed`, `qdx bench` (deterministic + wall-clock), and `time compare` (self-build wall-clock + peak RSS).

## Design

### 1. `core/` vs `std/` split

- **`core/`** is no longer required to be a flat directory. It is organized by topic, just like `std/`, and holds only language-level vocabulary:
  - primitives & machine facts (`integer`, `bytes`, `pointer`, `simd`, `machine`)
  - fundamental value types (`option`, `result`, `list`, `vec`, `stop`, `function`) and reflection (`reflect`)
  - traits (`compare`, `hashed`, `shown`, `encoded`) — **traits only, no concrete hash algorithms**
- **`std/`** holds concrete implementations, organized in shallow 1–2 level directories:
  - `std/collections/` — concrete map/set/container implementations (`map`, `ordered_map`, future `set`, `deque`, `heap`)
  - `std/hash/` — fast deterministic non-cryptographic hashers (e.g. Wyhash / FxHash)
  - `std/crypto/` — cryptographic hashers (`blake3`, `sha256`, future keyed/DoS-resistant hashes if needed)
  - `std/io/`, `std/process/`, `std/cli/`, `std/testing/`, `std/bench/`, `std/os/`, `std/sys/`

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
arguments                     -> std/sys/arguments
map, empty_map                -> std/collections/map
# Specialized modules (ordered_map@std/collections/ordered_map, put@std/io, @core/simd, @core/reflect, @std/testing) stay explicitly addressed, not bare.
```

How it works in the compiler:

- **Loading (`compiler/workspace`):** while scanning token streams for `@module/path` addresses, `loaded_program_at` also checks bare identifier tokens and syntax/operator triggers against the prelude table and queues only the referenced modules (and their transitive `@...` dependencies).
  - A minimal program like `fn main() -> i64 { 0 }` loads **zero** `core/` and **zero** `std/` files.
  - A program using `==` loads `core/compare` without loading `core/encoded`, `core/simd`, `std/io`, etc.
  - A program using `map` loads `std/collections/map` (and transitively `std/hash/...`, `core/hashed`, `core/compare`, `core/vec`) without loading `std/sys/fs`.
  - No `prelude_missed` ambient and no second parse/resolve pass in `compiler/check/check.qdx`.
- **Primitive `impl` invariant:** primitive trait `impl`s (for integers, `bool`, `bytes`) live in the **trait's own module** (which QDX already does in `core/compare`, `core/hashed`, `core/shown`, `core/encoded`). That guarantees that whenever a module requires `hashed` or `equatable`, transitive loading automatically brings in all primitive `impl`s with no special-case "always load `core`" rule.
- **Compiler-internal hooks (6 verified touchpoints):** the compiler only references 6 `core` names internally — `part` (`compiler/check/check.qdx`), `panic` & `appended` (`compiler/check/declare/entry.qdx`), `function` (`compiler/check/context/symbols.qdx`), `?` → `result`/`option` (`compiler/check/context/try.qdx`), operator/method lookup (`compiler/check/context/homes.qdx`, `compiler/check/func/infer/expressions.qdx`), and diagnostic name stripping (`compiler/source/names.qdx`). Each points to its specific `core/...` submodule rather than flat `"core"`.
- **Resolution (`compiler/resolve`):** `bare_resolved` checks in order:
  1. Current directory (`own`)
  2. Compiler builtins
  3. Curated prelude (`prelude_module_of(name)`) — applied uniformly to **both** values (`value_resolved`) and types/traits (`name_resolved`).
- **Local shadowing (accepted trade-off):** a local declaration in a program's directory still wins over any prelude name. Because token scanning happens before scoping, shadowing a prelude name (e.g. a local `let map = ...` or `fn print()`) will conservatively load that prelude module, and dead-code elimination drops it afterward. That is sound and much cheaper than a two-pass re-parse.
- **No duplicate prelude names:** because the prelude is an explicit `name -> module` map, duplicate bare names are structurally impossible.

### 3. Hashing

- `core/hashed` keeps `hasher` (`mixed`, `mixed_bytes`) and `hashed` (`hash[H: hasher]`) with zero algorithm choice.
- `std/hash/` provides a fast, deterministic 64-bit non-cryptographic hasher implementing `hasher`, plus a one-shot helper (e.g. `hash64[T: hashed](value: T) -> u64` or `i64`):
  - **Deterministic (unseeded):** same keys always produce the same hash and bucket layout, preserving reproducible builds and deterministic benchmarks.
  - **Fast on `bytes` and integers:** processes 64-bit chunks / multiply-xor-rotate mixing rather than byte-by-byte crypto rounds.
- `std/crypto/` continues to hold cryptographic digests (`blake3`, `sha256`). If DoS-resistant keyed hashing for untrusted network input is ever needed, a keyed hasher (e.g. SipHash) can live in `std/crypto/` without complicating the default deterministic table.

### 4. Collections: fast defaults bare, specialized variants explicit

Every bare collection name in the prelude is the **90%-case, cache-friendly default**; every specialized, persistent, tree, or linked variant is explicitly named and explicitly addressed under `std/collections/`:

| Bare default (in prelude) | Specialized variant (explicit `@std/collections/...`) |
| --- | --- |
| **`list[T]`** — contiguous growable array (what `vec` is today) | **`linked_list[T]`** — algebraic `nil()` / `cons(head, tail)` |
| **`map[K, V]`** — flat `IndexMap`-style hash map | **`ordered_map[K, V]`** — persistent AVL tree |
| **`set[K]`** *(future)* — hash set | **`ordered_set[K]`** *(future)* — persistent AVL tree set |

#### Sequences: `list[T]` (contiguous) vs `linked_list[T]` (cons-list)
- **Target model:** promote `vec[T]` to `list[T]` (with `[1, 2, 3]` literals building it directly and `unique` optimizing in-place `.pushed()` / `.with_at()`), remove the redundant `vec` name, and move the algebraic `nil()`/`cons(...)` union to `linked_list@std/collections/linked_list`.
- **Sequencing:** unlike `map` (which is already `opaque`), `compiler/` currently has hundreds of `match xs { nil() => ..., cons(h, t) => ... }` sites on `list[T]`. Promoting `vec` → `list` is therefore sequenced as **Track 2** (paired with clean iteration over contiguous `list`, see `docs/design/loops.md`) so it does not block the immediate prelude + `unique` + hash `map` wins in Track 1.

#### Maps (two-model strategy)

Different access patterns want different data structures; trying to force one map to solve all of them compromises both performance and semantics.

#### Default `map[K, V]` (build now): Flat `IndexMap` / Python 3.7+ `dict`-style hash map
- **Representation:** an opaque record in `std/collections/map` backed by two `vec`s:
  - a dense `vec` of entries `(hash, key, value)` stored in **insertion order**
  - a sparse power-of-two index `vec` (open addressing with linear probing) pointing into the dense `vec`
- **Load factor & growth:** pure integer 75% max load threshold (`(used + 1) * 4 > slots.len() * 3`), doubling capacity on rehash.
- **Deletion (`without`):**
  - **Option A (tombstone + compact on rehash):** $O(1)$ amortized, preserves exact insertion order.
  - **Option B (swap-remove):** $O(1)$, keeps `entries` dense with no tombstones, moves the last entry into the removed slot (changes order on delete).
- **Why it fits QDX:**
  - With in-place `vec` updates from `compiler/ir/unique/`, linear threading gives $O(1)$ amortized inserts and $O(1)$ lookups with zero pointer chasing, while copy-on-write preserves full value semantics if a map is shared.
  - Iteration (`.entries()`) is a sequential scan over the dense `vec` in **deterministic insertion order**, with $O(n)$ cost and high cache locality.
- **Bounds:** `K: equatable` and `K: hashed` (no `K: ordered` required).
- **Equality (`==`):** order-independent entry-set equality (same keys map to equal values regardless of insertion order), while `.entries()` preserves deterministic insertion order.

#### Prerequisite: `compiler/ir/unique/` through record fields
Checking `compiler/ir/unique/solve.qdx` revealed a critical prerequisite before `map[K, V]` can be fast:
- Currently, `v_get` (reading a record field like `self.entries`) returns `fresh: false` and drops `self` from `owned`.
- `v_make` only tracks per-slot freshness when `tagged == true` (unions), not records (`tagged == false`).
- `st_fields` only propagates `fresh_fields` from a direct `v_call`, not from an owned record parameter.

Without extending `unique` to track uniqueness through record fields (`v_make` with `tagged == false`, `v_get` on owned records, and unique record parameters), `self.entries.pushed(...)` and `self.slots.with_at(...)` inside `map.with_entry` would copy both `vec`s on every insert ($O(n^2)$). Extending `unique` fixes this generally for *every* QDX record wrapping a `vec`.

#### Ordered map (renamed from current `map`): `ordered_map[K, V]`
- The existing balanced AVL tree (`K: ordered`) is renamed to `ordered_map[K, V]` (`empty_ordered_map()`) under `std/collections/ordered_map`.
- **Not in the bare prelude** — called out explicitly (`ordered_map@std/collections/ordered_map`) when sorted iteration, range/order semantics, or cheap persistent path-sharing on ordered keys is specifically needed.

#### Persistent hash map (deferred, profile-gated): CHAMP / HAMT
- Only implemented if profiling *after* migrating linear/build-once compiler tables shows that branched/persistent scopes (where copy-on-write on a flat `vec` would copy too much) remain a measurable bottleneck.

#### Sets (deferred)
- Dedicated `set[K]` / `ordered_set[K]` types in `std/collections/` are deferred until after `map[K, V]` lands (existing `map[K, bool]` usage works cleanly in the meantime).

#### Shared method API
Because QDX dispatches methods by receiver type, `map[K, V]` and `ordered_map[K, V]` expose the same method vocabulary and reuse `map_entry[K, V]`:

| Method | Result | Notes |
| --- | --- | --- |
| `m.value_of(key)` | `option[V]` | $O(1)$ expected (`map`) / $O(\log n)$ (`ordered_map`) |
| `m.contains(key)` | `bool` | membership check |
| `m.with_entry(key, value)` | same map type | insert or replace |
| `m.with_first_entry(key, value)` | same map type | insert only if absent |
| `m.without(key)` | same map type | remove key if present |
| `m.len()` | `i64` | entry count |
| `m.entries()` | `list[map_entry[K, V]]` | insertion order (`map`) / key order (`ordered_map`) |

Switching a table between `map` and `ordered_map` is a 1–2 line change at its type/constructor site.

### 5. Audit of other `core/` and `std/` types

Checking the rest of the library for the same "specialized/slow type owning a bare name" mistake:

- **`bytes`** — already a contiguous byte buffer (`len`, indexing, slicing); fast by default, no competing type.
- **`option[T]`**, **`result[T, E]`**, **`integer`**, **`bool`**, **`pointer`**, **`function`** — minimal value/primitive representations, no competing variants.
- **Specialized items removed from bare scope (with concrete homes):**

| Item | Current location | Target location & visibility |
| --- | --- | --- |
| `reported`, `difference`, `outcome`, `report_file`, `claim_differs`, `claim_untrue`, `stop_missed` | `core/report.qdx` (bare) | Move out of `core/` into **`std/testing/`** (not bare; loaded only when compiling `test` blocks). |
| `simd`, `u32x8_from`, `i32x8_from`, `u64x4_from`, `i64x4_from` | `core/simd.qdx` (bare) | Move to **`core/simd/`** (not bare; called as `@core/simd`, matching `core/machine`). |
| `note`, `note_value`, `has_note`, `note_of`, ..., `case_named` | `core/note.qdx`, `core/cases.qdx` (bare) | Merge into **`core/reflect/`** (not bare; called as `@core/reflect`, matching `docs/design/reflection.md`). |
| `print`, `print_error`, `put` | `std/output.qdx` (all bare) | Move into **`std/io/`** and delete flat `std/output.qdx`. Keep `print` and `print_error` bare in the prelude; `put` is explicit `put@std/io(...)`. |

## Open questions for review

1. **Per-symbol prelude list:** each bare prelude name should be decided individually so the prelude stays small (e.g. `map` is bare, `ordered_map` is explicitly addressed). Finalize the exact list before Step 1 / Step 6.
2. **Deletion in `map[K, V]`:** preserve insertion order via tombstones + rehash compaction, or use $O(1)$ swap-remove (or provide `without` = order-preserving and `without_swap` if needed)?
3. **Exact `core/` directory layout:** group under shallow buckets (`core/traits/`, `core/types/`, `core/machine/`) or one directory per topic (`core/compare/`, `core/hashed/`, `core/list/`, `core/vec/`, ...)?
4. **Name for the renamed AVL tree:** `ordered_map[K, V]` (matches QDX's `ordered` trait) vs `tree_map[K, V]` (explicit about implementation).

## Order of work

### Track 1 — Prelude, `unique` for records, hashing, and hash `map`
1. **Unified trigger-based curated prelude** (`compiler/source`, `compiler/workspace`, `compiler/resolve`, `compiler/check`):
   - Replace `prelude_module = "std"` and the speculative `prelude_missed` two-pass retry with the single-pass trigger table covering both types and values.
   - Verify existing `std/output.qdx` (`print`, `print_error`, `put`) and `std/arguments.qdx` (`arguments`) through the new mechanism, plus unit tests and `tasks -- seed`.
2. **Extend `compiler/ir/unique/` for record fields**:
   - Propagate uniqueness through `v_make` (records), `v_get` on owned records, and unique record parameters so `vec` fields inside opaque records update in place.
   - Add unit tests and microbenchmarks verifying zero-copy in-place updates through record wrappers.
3. **Fast deterministic hasher (`std/hash/...`)**:
   - Implement a fast 64-bit non-cryptographic `hasher` in `std/hash/` with unit tests, benchmarks, and docs in `docs/content/library/traits.md`.
4. **Rename AVL to `ordered_map` and implement hash `map` (`std/collections/`)**:
   - Move/rename current `core/map.qdx` → `std/collections/ordered_map` (`ordered_map[K, V]`, explicitly addressed).
   - Implement `vec`-backed `IndexMap`-style `map[K, V]` in `std/collections/map` (bare in the curated prelude), add unit tests + `benches/` microbenchmarks, and update `docs/content/library/collections.md`.
5. **Migrate hot linear tables in `compiler/`**:
   - Convert high-traffic linear/build-once `ordered_map[bytes, ...]` tables in `compiler/` to `map[bytes, ...]` incrementally, gating each batch with `time compare -n 5 -w 1 --pin-cpu 0 -v` and `tasks -- seed`.
   - Re-profile `qdx build compiler` afterward to decide whether a persistent CHAMP/HAMT map is needed.
6. **Reorganize `core/` and `std/` subdirectories**:
   - Move flat `core/*.qdx` and `std/*.qdx` files into structured subdirectories backed by the unified trigger-based prelude, and update `docs/content/library/`.

### Track 2 — Unify `vec` → `list` and move cons-list to `linked_list`
7. **Promote contiguous `vec[T]` to bare `list[T]`**:
   - Move the existing cons-list (`nil()`/`cons(...)`) to `std/collections/linked_list` (`linked_list[T]`, explicitly addressed).
   - Promote `vec[T]` to `list[T]` with `[1, 2, 3]` literal lowering and clean iteration (paired with `docs/design/loops.md`), removing the redundant `vec` name.
