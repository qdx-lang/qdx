# Dynamic contiguous arrays (`vec[T]`, `V1`)

Status: built 25 November 2026 (`t_vec`, 7 primitives, region evacuation/scanning, `core/vec.qdx`, `compiler/ir/unique.qdx` static uniqueness in-place updates, and `docs/bench/vec-scaling.md`). Depends on `compiler/checked/layout.qdx` (`a5961b3`, built). Enables `Proposal 4` (moving worlds out of the compiler into `engine/`), `M2` codecs (`gzip`, `tar`, TLS), and $O(1)$-split parallel `par_mapped` / `par_folded` (`P11`).

## Requirements

In order of importance:

1. **Value semantics preserved.** `vec[T]` is an immutable value with structural `==`, `<`, `show`, `hash`, `encode`, `decode` and `report` over its elements `0..len-1` (never comparing capacity or pointer identity).
2. **Contiguous $O(1)$ layout.** Elements live in a single flat heap block `[len | cap | padding | elem_0 | ... | elem_{cap-1}]`, giving 1-load `len`, 1-load bounds-checked `at(i)` and cache-friendly iteration.
3. **Amortized $O(1)$ updates when unique.** `pushed`, `with_at` and `truncated` mutate in place when static uniqueness proves the receiver is not read again, with zero runtime reference counting.
4. **Minimal primitives, library algorithms.** The compiler knows only `t_vec(elem)` and 7 machine primitives; `pop`, `last`, `get`, `sliced`, `appended` (`++`), `mapped`, `filtered`, `folded`, `sorted_by` and all trait `impl`s live in `core/vec.qdx`.
5. **Region safety by construction.** Region evacuation copies only `header + len * stride` bytes (trimming slack capacity to `len`) and skips scanning when `T` holds no pointers. A `vec` bound outside a `region` is never mutated in place inside that `region`.
6. **Zero cost to programs without `vec`.** Existing benchmarks and `compiler_builds_tasks` stay at `1.000`.

## Memory layout

Using `compiler/checked/layout.qdx` (`size_of(T)`, `align_of(T)`):

- `header = (2 * word_size).aligned_up(align_of(T))` (`16` bytes for scalar/pointer `T`, `32` bytes for `u32x8`).
- `stride = size_of(T).aligned_up(align_of(T))` (`8` bytes for scalar/pointer `T`, `32` bytes for `u32x8`).
- Offset of element `i`: `header + i * stride`.
- Empty vector (`empty_vec()`): points to a static read-only `{ len: 0, cap: 0 }` block (0 heap bytes allocated; `len` needs no null check; `pushed` sees `len == cap` and allocates a fresh block).
- Capacity growth on `pushed`: `if cap == 0 { 1 } else { cap * 2 }` (no magic constants, overflow checked).

## Primitives vs `core/vec.qdx`

**Compiler primitives (7):**

- `empty_vec[T]() -> vec[T]`
- `vec_with_capacity[T](cap: i64) -> vec[T]`
- `len(self: vec[T]) -> i64`
- `at(self: vec[T], index: i64) -> T` (bounds-checked)
- `with_at(self: vec[T], index: i64, value: T) -> vec[T]` (bounds-checked; in-place when unique)
- `pushed(self: vec[T], value: T) -> vec[T]` (in-place when unique and `len < cap`)
- `truncated(self: vec[T], new_len: i64) -> vec[T]` (`0 <= new_len <= len`; in-place when unique, preserves `cap`)

**Library (`core/vec.qdx`):**

- `pub union vec_pop[T] { vec_empty(), vec_item(value: T, rest: vec[T]) }`
- `pop(self: vec[T]) -> vec_pop[T]` — reads `self.at(n - 1)` then calls `self.truncated(n - 1)` (last use stays unique; `P7` returns `vec_pop` in 3 registers with zero heap allocation).
- `last`, `get`, `is_empty`, `cleared` (`truncated(0)`), `without_last`, `sliced`, `appended` (`++`), `to_vec`, `to_list`, `reversed`.
- Higher-order & sorting: `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `contains`, `sorted`, `sorted_by`.
- Trait `impl`s: `equatable`, `ordered`, `hashed`, `shown`, `encoded`, `decoded`, `reported`.

## Static uniqueness (`compiler/ir/unique.qdx`)

Runs after `P7` unboxing (`compiler/ir/unbox.qdx`) so loop state records (`state with { items: state.items.pushed(x) }`) are already flattened to direct `vec[T]` parameters:

1. **Intraprocedural:** A `vec` created in the function (`empty_vec`, `vec_with_capacity`, or call result) is unique at `pushed`/`with_at`/`truncated` if it is not read on any subsequent path, not captured by a closure, not stored in an escaping aggregate, not aliased as another argument to the same call (e.g. `v.pushed(v)`), and not bound outside an enclosing `region`.
2. **Interprocedural:** A function parameter of type `vec[T]` is unique when every caller passes a unique `vec` (covering tail-recursive loops such as `range(i + 1, n, acc.pushed(i))`).

## Order of work

1. **Built.** **Type, safe-copy primitives, regions and `core/vec.qdx`:** Added `t_vec(elem)`, the 7 primitives (`empty_vec`, `vec_with_capacity`, `len`, `vec_at`, `vec_with_at`, `vec_pushed`, `vec_truncated`), `regions.qdx` evacuation/scanning (with capacity trimming), `core/vec.qdx` (`vec_pop`, `pop`, `at`, `with_at`, `pushed`, `truncated`, `get`, `last`, `sliced`, `appended`/`++`, `to_vec`, `to_list`, `reversed`, `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `contains`, `sorted`, `sorted_by`, and all 7 trait `impl`s) and inline tests, verified `1.000` on all benchmarks.
2. **Built.** **Static uniqueness (`compiler/ir/unique.qdx`):** Interprocedural optimistic fixed-point uniqueness analysis with `region` boundary protection, `st_fields` return tracking, and inlined union-case ownership propagation, lowering unique `vec_pushed`, `vec_with_at` and `vec_truncated` to in-place machine operations.
3. **Built.** **Benchmarks (`docs/bench/vec-scaling.md`):** Measured `push`, `with_at`, `pop`, `sort_vec` and `sort_list` up to 1,000,000 elements (`3,906×` faster `push`, `14,775×` faster zero-alloc `with_at`, `2,551×` faster `pop`, `394×` faster `sort_vec` beating `sort_list` by `2.07×` with `4.60×` less heap at `256,000`), and reseeded.
