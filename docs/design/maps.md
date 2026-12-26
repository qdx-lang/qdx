# Map and set families for the standard library and compiler (`S4`)

Status: draft, revised 13 December 2026 after measuring its first step. Bare `Map[K, V]` is the flat hash map in `std/collections/map`, and `std/collections/ordered_map` holds the persistent balanced tree. An audit of `compiler/` shows about 1,800 map type annotations with distinct access patterns: single-owner tables, boolean sets, branching scope environments, dense integer tables, small local maps and ordered outputs. This document defines the structures needed so each workload uses a fitting one. The small nodes of the trie below depend on fields taking their own size, which is built.

The names of the types, what they offer and how they are built were decided in `collections.md` on 26 December 2026, after measuring them against Rust. Where the families below differ from it, `collections.md` holds. This document keeps what was measured on the compiler's own tables.

## Problem

After bare `Map` became a hash map, `tasks` builds about 9% faster, while `compiler/` still carries 1,233 `OrderedMap` annotations beside 566 `Map` annotations. Three issues remain:

1. **The tree does two jobs.** Most tables on `OrderedMap` need only its cheap copies, not its sorted order, and pay $O(\log N)$ steps of string comparison for them.
2. **Missing structures:** 478 annotations are `[K, bool]` membership sets, about 20 are dense integer-keyed maps (`i64` IDs and slots), and hundreds are branching scope environments that need structural sharing without sorted order.
3. **Byte-string keys everywhere:** Nearly all hot compiler maps key on `bytes`, so names are hashed and compared on every lookup. Giving names numbers is a larger change with its own document, `names.md`.

## What makes a flat hash map slow

A flat map is fast while one owner changes it in place, and it is copied whole otherwise. Two things cause that copy, and a table is only a candidate for `Map` when neither applies:

1. **Branching.** The program changes a map and then goes back to the earlier one, as with the names in scope of nested blocks.
2. **Regions.** The table is changed inside a `region` and handed out of it. The region copies everything that was made inside, which for a flat map is the whole table and for a tree only the new nodes. The compiler handles functions one at a time in such regions, so a program-wide table changed there is copied once for each function.

The second was missed by the first version of this document, which listed several such tables as immediate wins. Three groups were moved to `Map` in throwaway copies on 13 December 2026, and the compiler then built itself:

| Tables moved to `Map` | Time | Peak memory |
| --- | --- | --- |
| none | 4.63 s | 555 MiB |
| `check/hash`: `index_of`, `lowlink`, `done`, `by_func`, `type_hashes`, `scc_index` | 4.56 s | 1.19 GiB |
| `ir/unique`: `callers`, `unique_params`, `unique_param_fields`, `borrowed` | 4.69 s | 910 MiB |
| `ir/unbox`: `counts`, `made`, `plans` | 4.57 s | 554 MiB |

The differences in time are within the noise. Moving the rules of `ir/known` had been tried before, and the build then peaked at 2.3 GiB. So these tables stay on a persistent structure, and the way to make them faster is a better persistent structure.

## Families

### 1. Flat hash map (`std/collections/map`)

- **Complexity:** $O(1)$ average lookup and in-place update when uniquely owned, $O(N)$ copy if shared or handed out of a region.
- **Best for:** Tables with one owner, and tables that are built once and then read.
- **Compiler targets:** Already there: `check/context/symbols`, `check/declare`, `check/ambient`, `check/rounds`, `check/mono` (`generics`, `templates`, `call_variants`, `made`), `parse/names`, `resolve` (`suggestions`), `ir/inline` (`chosen`), `test/coverage` (`scans`), `test/cache` and `bench`. `ir/unroll/targets` (`kept`, `sites`, `before`) has not been measured.
- **Small maps:** Many maps hold 2 to 10 entries, such as type-parameter bindings, the field slots of a match arm and small rename tables, and scanning those is faster than hashing. `Map` does this by itself: while it holds at most 8 entries it keeps no buckets and compares the keys in order. A separate `small_map` was considered and left out, since everyone gains this way and nobody has to choose. The number 8 is what `Map` starts with today, and has to be measured.

### 2. Persistent hash trie (`std/collections/persistent_map`, CHAMP)

- **Complexity:** $O(\log_{32} N)$, 2 to 3 steps in practice, for lookup and update. A change makes only the nodes on one path, so branching and regions are both cheap. Keys are found by their hash, with one comparison at the end instead of one at every level.
- **Order:** Entries come in the order of their hashes, which is the same on every run and machine but means nothing. A table whose entries are read in order must stay on `OrderedMap` or be sorted once, and the test for each move is that the compiler still writes the same bytes.
- **Best for:** Scope environments and program-wide tables changed inside regions, where sorted order is not needed.
- **Compiler targets (on `OrderedMap` today):**
  - `codegen/function/*` (`registers`, `places`, `slots`)
  - `ir/unique/*` (`owned`, `owned_cases`, `owned_fields`, `aliases`, and the program-wide facts measured above)
  - `ir/unbox/*` (`cased`, `counts`)
  - `check/func/infer/*` (`env: [bytes, Itype]`)
  - `ir/checks/checks.qdx` (`nonneg`, `len_of`, `cmp_def`, `add_def`, `below`, `nonzero`, `once`)
  - `ir/known/known.qdx` and `ir/order/*` (`closures`, `table`, `made`, `Pending`, `last_fixed_reader`)
  - `ir/tree/renaming.qdx` (`renames`)
  - `check/hash/*`, where the order of the entries does not matter
- **Not certain:** Scopes are often small, where the tree is only a few levels deep and the trie still has to hash the key. The first table decides whether the rest follow.

### 3. Sets (`std/collections/set`, `std/collections/persistent_set`)

- **Best for:** Membership tables such as `seen`, `visited`, `done`, `keep`, `called`, `dirty`, `stops`, `on_stack` and `mut_locals`.
- **Gain:** Code that says what it means, as `seen.with(name)` in place of `seen.with_entry(name, true)`. It saves little memory, since fields take their own size: an entry of `Map[K, bool]` is its hash, its key and two one-byte values, which is 24 bytes with or without the `bool`.
- Both are thin layers over the map and the trie, not structures of their own.

### 4. Dense tables (`Vec[T]`)

- **Complexity:** $O(1)$ direct indexing, with no hashing. A `Vec` is copied whole in the same two cases as a flat map.
- **Best for:** Integer keys from 0 up with few gaps, in a table with one owner.
- **Not for inference variables.** `vars` and `holes` in `check/context/solver.qdx` were on `Map` and were copied on nearly every change, so checking a list of 4,000 numbers took 450 MB. They are on `OrderedMap` since 24 December 2026, and the compiler builds itself in the same time.
- **Compiler targets:** `obj_cases` and the inner maps of `params`, `fields` and `captures` in `check/mono/flow/flow.qdx`.
- **Bitsets** are left out until a table needs one. The candidate was `objs` in `flow.qdx`, but every flow value has its own small set of IDs taken from the whole program, so one bitset for each value could be larger than the set it replaces.

### 5. Ordered map (`std/collections/ordered_map`)

- **Complexity:** $O(\log N)$ lookup, update and structural sharing, with entries in key order.
- **Best for:** Work that needs sorted order or ranges, such as the canonical order in `check/hash` (`buckets`, `groups`, `found_views`). Where entries are sorted only once at the end, `Map` and `.entries().sort_by(...)` is enough.

## Order of work

1. **The trie, on one table.** Add `std/collections/persistent_map` with tests and a benchmark against `OrderedMap` at 8, 64, 1,000 and 10,000 entries, then move `env` in `check/func/infer`. Go on only if the compiler's own build gets faster with no more memory.
2. **The trie, for the rest** of its list, one module at a time, each with the same check.
3. **Small maps without buckets** inside `Map`.
4. **Dense tables** in `check/mono/flow/flow.qdx`.
5. **Sets,** once the structures below them have settled.

Every step is measured with `time compare` on the compiler building itself and building `tasks`, and dropped when it does not pay.
