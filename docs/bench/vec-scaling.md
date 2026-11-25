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

## 2. Step 2 (static uniqueness — pending)

*To be filled in after `compiler/ir/unique.qdx` lands, comparing the exact same `N = 1,000 .. 16,000` workloads plus `N = 64,000`, `256,000` and `1,000,000`.*

Expected impact at `N = 16,000`:
- `push`: **1.29 GiB → ~256 KiB** heap (~5,000× less), **~285 ms → < 0.2 ms** (> 1,000× faster)
- `with_at`: **1.91 GiB → 0 B** heap, **~561 ms → < 0.2 ms** (> 2,500× faster)
- `pop`: **977 MiB → 0 B** heap, **~273 ms → < 0.1 ms** (> 2,500× faster)
- `sort_vec`: **3.82 GiB → ~2 MiB** heap (~1,900× less), **~775 ms → < 2.5 ms** (> 300× faster, beating `sort_list`'s 3.98 ms)
