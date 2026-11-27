# `vec[T]` scaling benchmark (`5f8546d` safe-copy baseline → static uniqueness)

This report tracks `vec[T]` (`V1`) across five workloads from `N = 1,000` to `N = 16,000` (and up to `N = 1,000,000` once static uniqueness lands), comparing the Step 1 safe-copy baseline (`5f8546d`, where every `pushed`, `with_at` and `truncated` allocates and copies) against Step 2 (`compiler/ir/unique.qdx`, in-place updates when statically unique) and against `list[T]` merge sort.

Every time, heap and instruction figure below covers only the measured operation (setup and verification are excluded), pinned to logical processor 0 (`taskset -c 0`) on the same machine as [sha256-scaling.md](sha256-scaling.md) and [blake3-scaling.md](blake3-scaling.md).

## Workloads

1. **`push` (`build_vec`):** Build a `vec[i64]` of `N` items from `empty_vec()` via tail-recursive `acc.pushed(i)`.
2. **`with_at` (`update_vec`):** Perform `N` pseudo-random read-modify-write updates (`v.with_at(idx, v.at(idx) + 1)`) on a pre-built `vec[i64]` of length `N`.
3. **`pop` (`drain_vec`):** Drain a pre-built `vec[i64]` of length `N` to empty using `match v.pop() { vec_empty() => acc, vec_item(top, rest) => ... }`.
4. **`sort_vec` (`base.sorted()`):** Stable merge sort of `N` pseudo-random `i64` values in `core/vec.qdx` (`vec_sort_range` + `vec_merged_by` using `vec_with_capacity` and `pushed`).
5. **`sort_list` (`base.sorted_by(|x| x)`):** Stable merge sort of the exact same `N` pseudo-random `i64` values in `core/list.qdx`, as a linked-list reference.

## 1. Step 1 baseline (`5f8546d`, safe-copy)

### Wall-clock time and heap growth (`N = 1,000` to `16,000`)

In-process `clock_gettime(CLOCK_MONOTONIC)` medians of 15 runs at `1,000` and `4,000`, 7 runs at `8,000` and 5 runs at `16,000`, pinned to CPU 0.

| Workload | `N` | Wall time | `ns / op` | Heap allocated | Complexity observed |
| --- | ---: | ---: | ---: | ---: | --- |
| `push` | 1,000 | 1.240 ms | 1,240.3 | 5.16 MiB (5,411,864 B) | $O(N^2)$ (4× N → 16.5× time, 16.0× heap) |
| `push` | 4,000 | 20.411 ms | 5,102.7 | 82.39 MiB (86,396,824 B) | $O(N^2)$ |
| `push` | 8,000 | 74.657 ms | 9,332.1 | 329.46 MiB (345,459,096 B) | $O(N^2)$ |
| `push` | 16,000 | **285.174 ms** | **17,823.4** | **1.29 GiB** (1,381,580,184 B) | $O(N^2)$ |
| `with_at` | 1,000 | 2.125 ms | 2,125.4 | 7.64 MiB (8,016,064 B) | $O(N^2)$ (4× N → 16.5× time, 16.0× heap) |
| `with_at` | 4,000 | 35.142 ms | 8,785.6 | 122.13 MiB (128,064,064 B) | $O(N^2)$ |
| `with_at` | 8,000 | 136.209 ms | 17,026.1 | 488.40 MiB (512,128,064 B) | $O(N^2)$ |
| `with_at` | 16,000 | **561.459 ms** | **35,091.2** | **1.91 GiB** (2,048,256,064 B) | $O(N^2)$ |
| `pop` | 1,000 | 1.056 ms | 1,056.3 | 3.85 MiB (4,036,056 B) | $O(N^2)$ (4× N → 16.2× time, 15.9× heap) |
| `pop` | 4,000 | 17.127 ms | 4,281.7 | 61.17 MiB (64,144,056 B) | $O(N^2)$ |
| `pop` | 8,000 | 65.567 ms | 8,195.9 | 244.42 MiB (256,288,056 B) | $O(N^2)$ |
| `pop` | 16,000 | **273.008 ms** | **17,063.0** | **977.11 MiB** (1,024,576,056 B) | $O(N^2)$ |
| `sort_vec` | 1,000 | 3.948 ms | 3,947.6 | 15.53 MiB (16,288,368 B) | $O(N^2)$ (dominated by `pushed` in merge) |
| `sort_vec` | 4,000 | 48.702 ms | 12,175.5 | 245.42 MiB (257,345,328 B) | $O(N^2)$ |
| `sort_vec` | 8,000 | 168.460 ms | 21,057.5 | 979.31 MiB (1,026,882,608 B) | $O(N^2)$ |
| `sort_vec` | 16,000 | **774.683 ms** | **48,417.7** | **3.82 GiB** (4,102,149,168 B) | $O(N^2)$ (**195× slower** than `sort_list`) |
| `sort_list` | 1,000 | 0.169 ms | 168.5 | 451 KiB (461,848 B) | $O(N \log N)$ reference |
| `sort_list` | 4,000 | 0.810 ms | 202.5 | 2.13 MiB (2,231,488 B) | $O(N \log N)$ reference |
| `sort_list` | 8,000 | 1.802 ms | 225.2 | 4.62 MiB (4,846,448 B) | $O(N \log N)$ reference |
| `sort_list` | 16,000 | **3.977 ms** | **248.6** | **9.97 MiB** (10,459,360 B) | $O(N \log N)$ reference |

### Pure instruction counts and `P1a` class breakdown (`N = 1,000` and `4,000`)

Measured with `--count-instructions`, minus the matching setup-only run.

| Workload | `N` | Pure instructions | `inst / op` | `push_pop` | `mem` | `branch` | `call` | `div` | `rep` | `rep` share |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `push` | 1,000 | 4,088,633 | 4,088.6 | 22,074 | 21,061 | 7,109 | 1,008 | 0 | 4,012,018 | **98.13%** |
| `push` | 4,000 | 64,352,705 | 16,088.2 | 88,090 | 84,065 | 28,121 | 4,008 | 0 | 64,048,018 | **99.53%** |
| `with_at` | 1,000 | 8,099,935 | 8,099.9 | 24,006 | 21,993 | 5,978 | 1,000 | 1,000 | 8,015,988 | **98.96%** |
| `with_at` | 4,000 | 128,399,935 | 32,100.0 | 96,006 | 87,993 | 23,978 | 4,000 | 4,000 | 128,063,988 | **99.74%** |
| `pop` | 1,000 | 4,098,948 | 4,098.9 | 21,996 | 28,002 | 8,995 | 1,999 | 0 | 4,011,972 | **97.88%** |
| `pop` | 4,000 | 64,395,948 | 16,099.0 | 87,996 | 112,002 | 35,995 | 7,999 | 0 | 64,047,972 | **99.46%** |
| `sort_vec` | 1,000 | 9,317,256 | 9,317.3 | 294,390 | 398,018 | 100,525 | 14,973 | 999 | 8,128,148 | **87.24%** |
| `sort_vec` | 4,000 | 134,159,955 | 33,540.0 | 1,385,342 | 1,859,372 | 466,076 | 67,901 | 3,999 | 128,608,628 | **95.86%** |
| `sort_list` | 1,000 | 980,081 | 980.1 | 121,152 | 344,391 | 106,973 | 24,571 | 999 | 0 | 0.00% |
| `sort_list` | 4,000 | 4,673,691 | 1,168.4 | 580,668 | 1,658,321 | 512,024 | 114,306 | 3,999 | 0 | 0.00% |

### Diagnosis of the Step 1 baseline

The `P1a` breakdown makes the bottleneck unmistakable:

- **95.9% to 99.7% of every instruction** in all four `vec[T]` workloads is `rep movsb` copying the entire array on every single `pushed`, `with_at` and `truncated` call.
- Because every update allocates a fresh copy, `N = 16,000` allocates **1.29 GiB** (`push`), **1.91 GiB** (`with_at`), **977 MiB** (`pop`) and **3.82 GiB** (`sort_vec`) for data that only occupies **128 KiB** live.
- Look underneath `rep` in `sort_vec` vs `sort_list` at `N = 4,000`:
  - `sort_vec` already makes **41% fewer function calls** (`67,901` vs `114,306`) and **9% fewer branches** (`466,076` vs `512,024`) than `sort_list`, because `vec_sort_range` splits by index (`mid = start + n / 2`) in $O(1)$ instead of walking half the linked list (`take_split`).
  - Once Step 2 removes the `128.6M` `rep` copies in `vec_merged_by` and `sliced`, `sort_vec` will run in $O(N \log N)$ with contiguous cache-friendly blocks and ~3× less heap than `sort_list`.

## 2. Step 2: static uniqueness (`compiler/ir/unique.qdx`)

`compiler/ir/unique.qdx` runs after `P7` unboxing and copy elimination (`without_copies`), performs interprocedural optimistic fixed-point uniqueness analysis (with `region` boundary protection, `st_fields` return tracking, and inlined union-case ownership propagation), and lowers unique `vec_pushed`, `vec_with_at` and `vec_truncated` calls to in-place machine operations.

### Direct comparison at `N = 16,000` (Step 1 safe-copy vs Step 2 static uniqueness)

| Workload | Step 1 time | Step 2 time | Speedup | Step 1 heap | Step 2 heap | Heap reduction |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `push` | 285.174 ms | **0.073 ms** | **3,906×** | 1.29 GiB | **256 KiB** | **5,264×** |
| `with_at` | 561.459 ms | **0.038 ms** | **14,775×** | 1.91 GiB | **0 B** *(64 B timer)* | **∞ (zero alloc)** |
| `pop` | 273.008 ms | **0.107 ms** | **2,551×** | 977.11 MiB | **375 KiB** | **2,668×** |
| `sort_vec` | 774.683 ms | **1.964 ms** | **394×** | 3.82 GiB | **2.32 MiB** | **1,689×** |
| `sort_list` *(ref)* | 3.977 ms | 3.850 ms | 1.03× | 9.97 MiB | 9.97 MiB | 1.00× |

### Scaling from `N = 1,000` to `1,000,000` (Step 2)

| Workload | `N` | Wall time | `ns / op` | Heap allocated | Complexity observed |
| --- | ---: | ---: | ---: | ---: | --- |
| `push` | 1,000 | 0.006 ms | 6.2 | 16.2 KiB | Amortized $O(N)$ |
| `push` | 4,000 | 0.021 ms | 5.1 | 64.3 KiB | Amortized $O(N)$ |
| `push` | 16,000 | 0.073 ms | 4.5 | 256.3 KiB | Amortized $O(N)$ |
| `push` | 64,000 | 0.273 ms | 4.3 | 1.00 MiB | Amortized $O(N)$ |
| `push` | 256,000 | 1.077 ms | 4.2 | 4.00 MiB | Amortized $O(N)$ |
| `push` | 1,000,000 | **4.770 ms** | **4.8** | **16.00 MiB** | **210M pushes/s**, exact 2× doubling |
| `with_at` | 1,000 | 0.003 ms | 2.6 | 0 B *(64 B timer)* | $O(N)$, zero allocation |
| `with_at` | 16,000 | 0.038 ms | 2.4 | 0 B *(64 B timer)* | $O(N)$, zero allocation |
| `with_at` | 64,000 | 0.149 ms | 2.3 | 0 B *(64 B timer)* | $O(N)$, zero allocation |
| `with_at` | 256,000 | 0.682 ms | 2.7 | 0 B *(64 B timer)* | $O(N)$, zero allocation |
| `with_at` | 1,000,000 | **4.896 ms** | **4.9** | **0 B** *(64 B timer)* | **204M random updates/s** |
| `pop` | 1,000 | 0.007 ms | 6.9 | 23.5 KiB | $O(N)$ |
| `pop` | 16,000 | 0.107 ms | 6.7 | 375.1 KiB | $O(N)$ |
| `pop` | 64,000 | 0.422 ms | 6.6 | 1.46 MiB | $O(N)$ |
| `pop` | 256,000 | 2.000 ms | 7.8 | 5.86 MiB | $O(N)$ |
| `pop` | 1,000,000 | **8.013 ms** | **8.0** | **22.89 MiB** | **125M pops/s** *(24 B/iter inlined `vec_item`)* |
| `sort_vec` | 1,000 | 0.095 ms | 94.6 | 117.0 KiB | $O(N \log N)$ (**1.71× faster** than `sort_list`) |
| `sort_vec` | 4,000 | 0.428 ms | 106.9 | 530.5 KiB | $O(N \log N)$ (**1.80× faster** than `sort_list`) |
| `sort_vec` | 16,000 | 1.964 ms | 122.8 | 2.32 MiB | $O(N \log N)$ (**1.96× faster** than `sort_list`) |
| `sort_vec` | 64,000 | 8.977 ms | 140.3 | 10.24 MiB | $O(N \log N)$ (**2.09× faster** than `sort_list`) |
| `sort_vec` | 256,000 | **40.459 ms** | **158.0** | **44.87 MiB** | $O(N \log N)$ (**2.07× faster**, **4.60× less heap** than `sort_list`) |
| `sort_list` | 64,000 | 18.729 ms | 292.6 | 45.75 MiB | $O(N \log N)$ reference |
| `sort_list` | 256,000 | 83.835 ms | 327.5 | 206.46 MiB | $O(N \log N)$ reference |

### `P1a` instruction-class comparison at `N = 4,000` (Step 1 → Step 2)

| Workload | Total inst (Step 1 → Step 2) | `inst / op` | `call` | `rep` (Step 1 → Step 2) |
| --- | ---: | ---: | ---: | ---: |
| `push` | 64,352,705 → **223,860** (**287× fewer**) | 16,088 → **56.0** | 4,008 → **103** | 64,048,018 → **33,117** |
| `with_at` | 128,399,935 → **232,897** (**551× fewer**) | 32,100 → **58.2** | 4,000 → **42** | 128,063,988 → **58** |
| `pop` | 64,395,948 → **253,450** (**254× fewer**) | 16,099 → **63.4** | 7,999 → **4,067** | 64,047,972 → **94** |
| `sort_vec` | 134,159,955 → **4,211,237** (**31.9× fewer**) | 33,540 → **1,052.8** | 67,901 → **16,048** | 128,608,628 → **77** |
| `sort_list` | 4,673,691 → 4,702,803 | 1,175.7 | 114,359 | 85 |

### Takeaways

1. **Zero-copy `with_at` and `sort_vec`:** At `N = 4,000`, `rep` dropped from `128.1M` to `58` (`with_at`) and from `128.6M` to `77` (`sort_vec`) — confirming that `vec_merged_by` and `copy_range` write every merged element directly into the pre-allocated `vec_with_capacity(n)` buffer with zero reallocations.
2. **`vec` merge sort beats `list` merge sort decisively:** At `N = 256,000`, `sort_vec` runs in **40.5 ms** vs `sort_list`'s **83.8 ms** (**2.07× faster**), allocates **4.60× less heap** (`44.9 MiB` vs `206.5 MiB`), and makes **7.1× fewer calls** (`16,048` vs `114,359` at `N = 4,000`).
3. **Remaining `pop` observation:** In `drain_vec`, `pop` was single-call inlined into `drain_vec`, so `vec_item(top, rest)` was constructed and immediately matched inside `drain_vec` (costing 24 B per pop, `22.9 MiB` at `1M` pops, while `truncated` itself ran 100% in-place with zero array copies). Eliminating short-lived matched union allocations inside a single function (union unboxing of `let x = make_case(...); match x { ... }`) would drop `pop`'s heap to `0 B` as well.
4. **Zero regression on existing benchmarks:** Because `with_unique_vecs_in_place()` fast-paths out when a program has no `vec` updates, all 5 existing benchmarks and `compiler_builds_tasks` remain at `1.000`.

## 3. Current snapshot (27 November 2026, after `L2` + `C1` + compiler perf fixes)

Re-measured on the current seeded compiler (`taskset -c 0`, same workloads):

| Workload | `N = 16,000` | `N = 64,000` | `N = 256,000` | `N = 1,000,000` | Heap (`1M` / `256K`) |
| --- | ---: | ---: | ---: | ---: | ---: |
| `push` | 0.062 ms (3.9 ns/op) | 0.255 ms (4.0 ns/op) | 0.984 ms (3.8 ns/op) | **4.313 ms (4.3 ns/op)** | 16.00 MiB (`1M`) |
| `with_at` | 0.029 ms (1.8 ns/op) | 0.114 ms (1.8 ns/op) | 0.595 ms (2.3 ns/op) | **4.696 ms (4.7 ns/op)** | **0 B** (`1M`) |
| `pop` | 0.096 ms (6.0 ns/op) | 0.382 ms (6.0 ns/op) | 1.573 ms (6.1 ns/op) | **6.721 ms (6.7 ns/op)** | 22.89 MiB (`1M`) |
| `sort_vec` | 1.743 ms (109.0 ns/op) | 8.085 ms (126.3 ns/op) | **37.081 ms (144.8 ns/op)** | — | 44.87 MiB (`256K`) |
| `sort_list` *(ref)* | 3.294 ms (205.9 ns/op) | 16.793 ms (262.4 ns/op) | 74.609 ms (291.4 ns/op) | — | 206.46 MiB (`256K`) |

`push` runs at **232M pushes/s**, `with_at` at **213M random updates/s** with **0 B** heap, `pop` at **149M pops/s**, and `sort_vec` beats `sort_list` by **2.01×** with **4.60× less heap** at `N = 256,000`.
