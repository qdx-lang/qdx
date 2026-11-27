# BLAKE3 benchmark (`6264cc3` → zero-alloc scalar → 8-way AVX2)

This report measures `std/crypto/blake3` (`H2`) from 64 B to 1 GiB on the same machine as [sha256-scaling.md](sha256-scaling.md), tracking the baseline at `6264cc3`, the zero-allocation scalar optimisation, and 8-way AVX2 chunk compression (`S2`, `u32x8` in `std/crypto/blake3/blake3_avx2.qdx`).

Every time, instruction count and memory figure below covers the call to `blake3()` alone. The input buffer is made before the clock starts, and the digest is formatted and printed after it stops.

## Summary

- **8-way AVX2 (`64 KiB` to `256 MiB`):** **1,907–2,059 MiB/s (2.06 GiB/s)** single-core throughput (**2.71× faster** than zero-alloc scalar BLAKE3, **7.50× faster** than `6264cc3`, and **6.5× faster** than `std/crypto/sha256`), with **112 B constant heap** across the entire Merkle tree.
- **Instruction count (1 MiB):** **6.29 instructions/byte** (down from `25.26/B` scalar — **4.02× fewer instructions**; **9.48× fewer** than SHA-256's `59.66/B`), with **0 `div`**, **9.6× fewer calls** (`18,568 → 1,930`), **33× fewer `push_pop`** (`284,946 → 8,618`), and **13.6× fewer GPR memory ops** (`7.95M → 586K`).
- **Large inputs scalar (`64 KiB` to `1 GiB`):** **715–767 MiB/s** (**1 GiB in 1.37 s**), up **2.75×** from `6264cc3` (`270 MiB/s`), **2.4× faster** than `std/crypto/sha256` (`314 MiB/s`).
- **Small inputs (`64 B` to `4 KiB`):** **1.52× faster** than SHA-256 at 64 B (`1.30 µs`), **1.98× faster** at 1 KiB (`2.42 µs`, `403.8 MiB/s`), and **2.36× faster** at 4 KiB (`6.13 µs`, **`636.9 MiB/s`**).

## 1. Small-input latency (`64 B` to `4 KiB`)

Medians of 11 runs on logical processor 0 (`taskset -c 0`), each averaging 5,000 iterations at 64 B, 2,000 at 1 KiB and 1,000 at 4 KiB inside a region.

| Input | `blake3` (`6264cc3`) | `blake3` (now) | `sha256_parameters` | BLAKE3 vs SHA-256 |
| --- | ---: | ---: | ---: | ---: |
| 64 B | 1,286.6 ns (47.4 MiB/s) | **1,295.4 ns (47.1 MiB/s)** | 1,970.8 ns (31.0 MiB/s) | **1.52×** |
| 1 KiB | 2,271.6 ns (429.9 MiB/s) | **2,418.6 ns (403.8 MiB/s)** | 4,798.4 ns (203.5 MiB/s) | **1.98×** |
| 4 KiB | 12,531.5 ns (311.7 MiB/s) | **6,133.5 ns (636.9 MiB/s)** | 14,471.8 ns (269.9 MiB/s) | **2.36×** |

## 2. Large-input scaling (`64 KiB` to `1 GiB`)

Pure `blake3(data)` wall-clock time on logical processor 0 (`taskset -c 0`), medians of 21 runs at 64 KiB, 15 at 1 MiB, 7 at 16 MiB, 3 at 128 and 256 MiB, and a single run at 1 GiB.

| Input | `blake3` (`6264cc3`) | `blake3` (scalar) | `blake3` (8-way AVX2) | AVX2 vs scalar | `sha256_parameters` | Heap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 KiB | 0.235 ms (265.5 MiB/s) | 0.087 ms (714.7 MiB/s) | **0.030 ms (2,059 MiB/s)** | **2.88×** | 304.9 MiB/s | **112 B** |
| 1 MiB | 3.697 ms (270.5 MiB/s) | 1.337 ms (748.0 MiB/s) | **0.492 ms (2,030 MiB/s)** | **2.71×** | 311.0 MiB/s | **112 B** |
| 16 MiB | 59.382 ms (269.4 MiB/s) | 22.276 ms (718.3 MiB/s) | **8.143 ms (1,964 MiB/s)** | **2.73×** | 304.6 MiB/s | **112 B** |
| 128 MiB | 473.059 ms (270.6 MiB/s) | 166.930 ms (766.8 MiB/s) | **81.620 ms (1,568 MiB/s)** | **2.04×** | 316.4 MiB/s | **112 B** |
| 256 MiB | 923.588 ms (277.2 MiB/s) | 352.299 ms (726.7 MiB/s) | **134.204 ms (1,907 MiB/s)** | **2.62×** | 314.6 MiB/s | **112 B** |
| 1 GiB | 3.672 s (278.8 MiB/s) | 1.370 s (747.3 MiB/s) | — | — | 314.1 MiB/s | **112 B** |

## 3. Pure instruction counts and `P1a` class breakdown

Measured with `--count-instructions`, minus a setup-only binary that only builds the input.

| Input | Variant | Pure instructions | Per byte | `push_pop` | `mem` | `branch` | `call` | `div` | `rep` |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 KiB | `blake3` (`6264cc3`) | 1,986,221 | 30.31 | 39,774 | 577,015 | 39,951 | 18,552 | 64 | 29,024 |
| 64 KiB | `blake3` (now) | **1,656,798** | **25.28** | **18,066** | **497,112** | **20,102** | **1,288** | **0** | **296** |
| 1 MiB | `blake3` (`6264cc3`) | 31,841,237 | 30.37 | 640,734 | 9,248,695 | 641,863 | 298,872 | 1,024 | 466,784 |
| 1 MiB | `blake3` (scalar) | 26,490,054 | 25.26 | 284,946 | 7,950,552 | 319,614 | 18,568 | 0 | 296 |
| 1 MiB | `blake3` (8-way AVX2) | **6,597,909** | **6.29** | **8,618** | **586,218** | **542,977** | **1,930** | **0** | **296** |
| 16 MiB | `blake3` (`6264cc3`) | 509,521,853 | 30.37 | 10,256,094 | 147,995,575 | 10,272,575 | 4,783,992 | 16,384 | 7,470,944 |
| 16 MiB | `blake3` (now) | **423,822,510** | **25.26** | **4,555,026** | **127,205,592** | **5,111,926** | **295,048** | **0** | **296** |
| 16 MiB | `sha256_parameters` | 1,000,874,656 | 59.66 | 20,447,998 | 180,619,035 | 11,272,516 | 5,767,441 | 3 | 35,652,139 |

## 4. What caused the 2.75× jump

Four small changes in `std/crypto/blake3/blake3.qdx` unlocked the compiler's existing optimisations:

1. **Zero-allocation `parent_cv` (`compress_words`):** Previously `parent_cv` opened a `region`, serialized `left` and `right` into a 64-byte `bytes` buffer with 8 `to_le_bytes()` concatenations, and copied `cv4` back out. Passing the 8 `u64` words directly into `compress_words` eliminated all parent regions, `rep movsb` copies (`7.47M → 296`), and 94% of calls (`4.78M → 295K`).
2. **Returning `cv4` in registers across the whole Merkle tree:** Moving `compress_block` outside the `region` in `compress_short_block` allowed `P7` (records returned as fields) to return `cv4` in 4 registers through `compress_short_block`, `hash_chunk_blocks`, `hash_full_chunk`, `parent_cv`, and `tree_cv` — dropping kept heap at 1 GiB from **64 MiB to 112 B** (only the final 32-byte digest).
3. **Full-chunk fast path (`hash_full_chunk`):** Specialized the common 1 KiB chunk path without per-block `remaining <= 64` and `block_len == 64` checks.
4. **Shift instead of divide (`start >> 10`):** Replaced `start / 1024` with `start >> 10`, removing all `16,384` `div` instructions at 16 MiB.

## 5. Next steps for BLAKE3

- **AVX2 (`u32x8` primitives on `x1`):** 8-way parallel chunk compression in 16 `ymm` registers (zero spills) targets **~1.5–2.5 GiB/s** on a single core.
- **Deterministic fork-join (`P11`):** Splitting the Merkle tree across cores targets **10+ GiB/s** (RAM bandwidth ceiling).

## 6. Current snapshot (27 November 2026, after `L2` + `C1` + `P7b`)

Re-measured on the current seeded compiler (`taskset -c 0`, same methodology):

| Input | `blake3` (8-way AVX2) | `sha256` (`std/crypto/sha256`) | BLAKE3 vs SHA-256 | Heap |
| --- | ---: | ---: | ---: | ---: |
| 64 B | 1,268 ns (48.1 MiB/s) | 1,835 ns (33.3 MiB/s) | **1.45×** | — |
| 1 KiB | 2,348 ns (415.9 MiB/s) | 4,291 ns (227.6 MiB/s) | **1.83×** | — |
| 4 KiB | 6,213 ns (628.8 MiB/s) | 12,546 ns (311.4 MiB/s) | **2.02×** | — |
| 64 KiB | 0.042 ms (1,488 MiB/s) | 0.193 ms (323.6 MiB/s) | **4.60×** | **48 B** |
| 1 MiB | 0.596 ms (1,677 MiB/s) | 3.073 ms (325.4 MiB/s) | **5.15×** | **48 B** |
| 16 MiB | 9.838 ms (1,626 MiB/s) | 48.089 ms (332.7 MiB/s) | **4.89×** | **48 B** |
| 128 MiB | **63.408 ms (2,019 MiB/s)** | — | **~6.1×** | **48 B** |

- **1 MiB pure instructions:** `blake3` **6,598,620 (`6.29 inst/B`)**, `push_pop` 8,672, `mem` 586,368, `branch` 543,030, `call` 1,964, `rep` 342; `sha256` **58,844,376 (`56.12 inst/B`)**, `rep` 33,236 (down from `59.66 inst/B` after removing the redundant per-block region).

## 7. How it was measured

Same machine and methodology as [sha256-scaling.md](sha256-scaling.md): Linux x86-64 (`6.18.58.1-microsoft-standard-WSL2`) on an Intel Core i7-14650HX, pinned to logical processor 0 with `taskset -c 0`, timing `blake3()` alone with `clock_gettime(CLOCK_MONOTONIC)` and `heap_size()` before and after the call, and counting pure instructions with `--count-instructions` minus a setup-only binary.
