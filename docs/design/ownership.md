# Ownership and freeing outside regions (`O1`)

Status: approved, 13 December 2026 (revised 16 December 2026 to replace explicit `take` with whole-program borrow/consume inference alongside `L4`). Replaces the assumption that long-lived mutable state belongs only in `world`, and gives general-purpose qdx programs deterministic memory reclamation outside `region` without a tracing GC or runtime reference counting.

## Problem

Today qdx reclaims memory in only two places:

1. **Inside a `region`**, which drops everything made in the block except its returned value (and replaces the previous round's state in a qualifying tail-recursive loop).
2. **Inside `world`**, which was designed for game-engine components and is slated to move into `engine/`.

Any value kept outside a `region` stays on the heap for the rest of the run. That works for short-lived CLI tools and the compiler itself, where each pass can sit in a `region`, but it stops general-purpose long-lived programs (servers, daemons, editors, caches, databases) from reclaiming memory as their persistent state evolves.

Adding a tracing GC would break `"nothing needs to find a register"` in `docs/content/internals/reasons.md` and add unpredictable pauses. Adding pervasive reference counting would add headers to compact records and unions (`S2`/`7a043ff`/`98abae1`) and atomic overhead under `P11` parallelism.

## Requirements

In order of importance:

1. **Deterministic freeing, no GC, no pervasive RC.** Every value kept outside a `region` is freed deterministically when its owner finishes with it, with zero per-object refcount headers and zero GC pauses.
2. **No lifetime parameters (`'a`) and no `&mut`.** Values remain immutable, so there is no mutable aliasing. Borrows are second-class (parameters only, never stored in records or returned), keeping the type system and error messages simple for both people and coding agents.
3. **No hidden copies.** Outside a `region`, duplicating an owned value that holds heap pointers or is larger than 32 bytes requires an explicit `.clone()` call so an $O(N)$ allocation never happens silently.
4. **No function coloring.** The same function works whether called from inside a `region` or outside it.
5. **Compact storage and `unique` preserved.** Object layouts stay header-free, and static uniqueness (`compiler/ir/unique`) becomes a language guarantee rather than a best-effort optimisation.
6. **Clean upgrade path to first-class immutable borrows.** Every rule is a strict subset of immutable first-class borrows, so lifting the restriction later requires no breaking changes and no runtime layout changes.

## Model

The language keeps two complementary memory regimes that share one set of functions:

| Workload | Regime | Allocation | Sharing | Reclamation |
| --- | --- | --- | --- | --- |
| Short-lived / garbage-heavy work whose result moves out | Inside `region` | Bump heap | Free (any value may be used multiple times) | Bulk reset on region exit (keeping only the returned value) |
| Long-lived / persistent state | Outside `region` | Freeable heap (slab / freelist + `mmap`) | Single owner (affine); read-only via borrow, duplicate via `.clone()` | Deterministic `drop` at last use / scope end |

### Inline (implicitly copied) vs owned values

- **Inline values** (integers, floats, `bool`, `entity`, fieldless union cases, and pointer-free records/tuples up to 32 bytes) hold no heap allocation and are copied implicitly by value, like scalars today.
- **Owned values** (`bytes`, `vec[T]`, `map[K, V]`, any record or union holding a heap pointer, and pointer-free values larger than 32 bytes) have a single owner outside a `region`.

### Parameter modes: `borrow` by default, whole-program `consume` inference

Parameters carry no ownership annotation (`take`, `var`, or `&T`). Because qdx is a whole-program compiler with monomorphised traits and source-only dependencies, the compiler classifies every parameter as **borrowed** (read-only, no copy, no ownership transfer) or **consumed** (stored into a returned structure, passed to another consumed parameter, or updated in place) by extending the interprocedural `borrowed_params` pass already in `compiler/ir/unique/borrow.qdx`:

```qdx
pub fn len(self: vec[T]) -> i64
pub fn find(self: list[T], key: K) -> option[i64]
pub fn push(mut self: vec[T], item: T) -> vec[T]
pub fn with_entry(mut self: map[K, V], key: K, value: V) -> map[K, V]
```

- **No `take` keyword:** Both private and `pub fn` parameters are inferred from their bodies. A `mut` parameter (`L4`, `records.md`) is purely a body-local permission to rebind or assign fields; a `mut` parameter that is modified and returned is automatically inferred as consumed, while a read-only parameter stays borrowed.
- **Function values (`fn(A) -> B`):** Indirect calls through function values borrow their arguments by default; a closure or function value that needs ownership of an owned argument clones it explicitly.
- **Incremental checking (`I1`):** Each `pub fn`'s cached check summary stores its inferred `consumed_params` bitmask alongside its hash; callers re-check only when that bitmask changes.

### Explicit `.clone()` outside regions

Outside a `region`:

- Passing an owned value to a borrowed parameter leaves ownership with the caller, so the value can be read any number of times.
- Passing an owned value to a consumed parameter (or placing it into a new record/union) moves ownership. At a value's last use, ownership transfers for free (and updates run in place). Using the value again after a move is a compile error whose message names the move site and suggests `.clone()`:

```qdx
let a = make_box(v);
let b = make_box(v.clone());
```

- Re-initialising a record field (`state.items = state.items.push(x)`) moves `state.items` out and immediately writes the returned value back without cloning, provided `state` is not read as a whole in between.
- Turning a borrowed value into an owned value (for instance to store it in a returned record) requires `.clone()`.
- Any owned value that is not moved out of its scope is freed deterministically after its last use (not merely at block end, reusing the liveness analysis of `compiler/ir/unique`).

### Plain verb names

With one value-returning form (and consumed `mut self` updating in place), past-participle method names disambiguate nothing and add friction for people and agents alike. As part of `O1`, `std/` moves from past participles to plain verb forms: `push`, `truncate`, `reverse`, `sort`, `sort_by`, `join`, `filter`, `fold`, `map_err`, and `clone`. Renaming `mapped` to `map` also separates `self`-function families from type names in the checker's symbol table so `xs.map(f)` does not collide with the bare `map[K, V]` type.

### Inside a `region`

Inside a `region`, allocations use the bump heap as today:

- Sharing is unrestricted: using the same value in multiple consumed positions inside a `region` requires no `.clone()` and emits no `drop`.
- A `region` may read values borrowed from outside it.
- The value returned by a `region` is moved out (copied/compacted out of the bump heap into owned memory if outside all regions, or into the enclosing region if nested) as a single owned value.
- **Zero-cost compile-time specialisation:** Functions called from inside a `region` do not need separate source definitions and pay no runtime branch on allocation origin. Just as `compiler/ir/unique/variants.qdx` generates `$own` copies today, a function called with bump-allocated consumed arguments gets a region-specialised `$reg` variant whose allocations stay on the bump heap and emit no `drop`.

## Runtime allocator

- **Inside `region`:** Unchanged bump allocator (`compiler/codegen/program/runtime/regions.qdx`).
- **Outside `region`:** A deterministic, header-free allocator:
  - Small fixed-size records, unions and nodes: size-class freelists / slabs (sizes are statically known from `compiler/check/checked/layout.qdx`, so `drop` passes the exact size and needs no per-object size header).
  - Large buffers (`vec`, `bytes`, hash tables): direct page-granularity allocator or `mmap`/`munmap` on Linux and `NtAllocateVirtualMemory`/`NtFreeVirtualMemory` on Windows.
- **No per-object refcount word.** Record and union layouts stay identical to compact storage (`7a043ff`, `98abae1`).

## Interaction with existing features

- **`compiler/ir/unique`:** Today `unique` is an optimistic optimisation that falls back to copying when ownership cannot be proved. Under `O1`, consumed parameters and `let mut` bindings outside a `region` are statically guaranteed unique, so `push`, `with_at`, `truncate`, `map` updates, and `L4` field assignments (`p.x = v`) run in place by construction, and old buffers or overwritten owned fields are freed immediately.
- **`P11` parallelism:** Because all values are immutable and there is no shared refcount, multiple worker threads can read the same owned value through borrows with zero atomic operations and zero synchronisation.
- **Worlds (`E1`):** Once long-lived data can be owned and freed outside regions, `world` no longer needs to be a compiler primitive for memory reclamation and can move cleanly into `engine/`.
- **Persistent shared structures (`S4`) and multi-owner data (`rc[T]` / `arc[T]`):** Persistent hash tries (`persistent_map`), shared DAGs and large read-only configs rely on structural sharing across owners. Inside a `region` they work with zero changes. Outside a `region`, shared ownership is opt-in through two explicit wrappers: `rc[T]` (single-thread non-atomic reference count) and `arc[T]` (atomic reference count for values shared across threads or async tasks). Because qdx values are immutable, reference cycles cannot form, so neither wrapper needs a `Weak` type or cycle collector, and ordinary types stay free of refcount headers. Cyclic graphs use indexed `vec[node]` / handle patterns rather than pointer cycles.
- **Future multi-thread / async concurrency (`std/sync`):** Second-class borrows cannot escape into a spawned task, so unscoped task/thread spawning naturally accepts only owned (consumed) or `arc[T]` values with no `'static` annotations and no data races. When concurrent mutable state is needed (e.g. a Tokio-style multi-thread runtime), `std/sync` (`channel`, `atomic`, `mutex[T]`) layers directly on top of `O1` and `arc[T]` without changing the memory model.
- **Automatic regions (`P15`):** Once `O1` frees memory outside regions deterministically, automatic region insertion (`P15`) becomes a pure speed optimisation for garbage-heavy functions (trading freelist drops for a bump reset) rather than a leak workaround.

## Upgrade path to first-class immutable borrows

Second-class borrows are a strict subset of first-class immutable borrows:

- Every program written under `O1` remains valid if `&T` is later allowed in record fields (`record view { text: &bytes }`) and return types (`fn pick(a: &bytes, b: &bytes) -> &bytes`).
- Because qdx has no `&mut`, first-class borrows would still need no aliasing rules, no variance, no `RefCell` and no `Pin` — only an outlives check.
- Because qdx is a whole-program compiler with `borrow.qdx` and `flow.qdx`, origin summaries (`ret <- {param[0].field[0]}`) can be inferred across function bodies without `'a` lifetime parameters (with optional `from param` clauses only on ambiguous `pub fn` signatures if `I1` ever needs them).
- Runtime representation and allocator design do not change at all.

## Order of work

1. **Plain verb names:** Convert past-participle methods in `std/` (`pushed` -> `push`, `truncated` -> `truncate`, `reversed` -> `reverse`, `sorted` -> `sort`, `sorted_by` -> `sort_by`, `joined` -> `join`, `filtered` -> `filter`, `folded` -> `fold`, `mapped` -> `map`, `mapped_err` -> `map_err`), separating `self`-function families from type names in the symbol table so `map` does not collide with `map[K, V]`, and update callers and docs.
2. **Audit `compiler/` and `std/`** to inspect inferred `borrow` vs `consume` counts across `pub fn` boundaries and verify the 32-byte inline copy threshold against real record sizes.
3. **Allocator runtime:** Add the size-class freelist + large-block free path for Linux and Windows with unit tests verifying zero memory growth in a long-running loop.
4. **Checker & borrow/move pass:** Implement whole-program `borrow`/`consume` inference (extending `compiler/ir/unique/borrow.qdx`), move-after-use errors with `.clone()` suggestions, field re-initialisation (`state.items = state.items.push(x)`), and region exemption.
5. **Deterministic `drop` & `$reg` specialisation:** Emit `drop` at last use in `compiler/ir` (reusing `compiler/ir/unique` liveness), specialise `$reg` variants for region calls with zero runtime checks, integrate with `vec`/`map` buffer freeing, and verify with `time compare` on the compiler building itself and on a long-running allocation stress test.
6. **Opt-in shared ownership (`rc[T]` and `arc[T]`):** Add `rc[T]` (non-atomic) and `arc[T]` (atomic) with $O(1)$ `.clone()` and deterministic `drop` when the count hits zero, enabling long-lived persistent structures (`S4`) and read-only cross-thread sharing.
7. **Reseed and measure:** Verify self-reproduction (`build/qdx2 == build/qdx3`) and measure whether `world` can now be moved to `engine/`.
8. **Future concurrency (`std/sync`, alongside `P11` / async runtime):** Layer `channel`, `atomic` and `mutex[T]` on top of `O1` + `arc[T]` for concurrent mutable state when multi-thread task runtimes are added.
