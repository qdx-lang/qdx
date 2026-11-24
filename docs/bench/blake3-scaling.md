# BLAKE3 benchmark (`6264cc3`)

This report measures `std/crypto/blake3` (`H2`, scalar `u32` with BMI2 `rorx` and `u64_le_at` loads) from 64 B to 1 GiB on the same machine and commit as [sha256-scaling.md](sha256-scaling.md), and compares it directly against `std/crypto/sha256` (`sha256_parameters`) and `sha256_records`.

Every time, instruction count and memory figure below covers the call to `blake3()` alone. The input buffer is made before the clock starts, and the digest is formatted and printed after it stops.

## Summary

- **Small inputs (`64 B` to `4 KiB`):** BLAKE3 is **1.53× faster** than SHA-256 at 64 B (1.29 µs vs 1.97 µs) and **2.11× faster at 1 KiB** (**429.9 MiB/s** vs 203.5 MiB/s) — the exact size range of checked-AST content hashes (`F1a`, `T1`, `E2`).
- **Instruction count:** **30.37 instructions/byte** — **1.96× fewer instructions** than SHA-256 (`59.66/B`) and below scalar C SHA-256 (`38/B`).
- **Large inputs (`64 KiB` to `1 GiB`):** Flat **265–279 MiB/s** scalar throughput (1 GiB in 3.67 s). Despite running half the instructions of SHA-256, scalar BLAKE3 trails scalar SHA-256 (314 MiB/s) by ~12% on large inputs because its 16-word state + 16-word message schedule spills more heavily in 10 value registers (`mem` is 29.0% of instructions vs 18.0% in `sha256_parameters`) and its Merkle stack currently grows linearly on the heap (64 B per 1 KiB chunk).

## 1. Small-input latency (`64 B` to `4 KiB`)

Medians of 11 runs on logical processor 0 (`taskset -c 0`), each averaging 5,000 iterations at 64 B, 2,000 at 1 KiB and 1,000 at 4 KiB inside a region.

| Input | `blake3` | `sha256_parameters` | BLAKE3 speedup |
| --- | --- | --- | --- |
| 64 B | **1,286.6 ns** (47.4 MiB/s) | 1,970.8 ns (31.0 MiB/s) | **1.53×** |
| 1 KiB | **2,271.6 ns** (429.9 MiB/s) | 4,798.4 ns (203.5 MiB/s) | **2.11×** |
| 4 KiB | **12,531.5 ns** (311.7 MiB/s) | 14,471.8 ns (269.9 MiB/s) | **1.15×** |

At 1 KiB (one full BLAKE3 chunk), BLAKE3 runs in a single chunk with no parent chaining and peaks at **430 MiB/s**.

## 2. Large-input scaling (`64 KiB` to `1 GiB`)

Pure `blake3(data)` wall-clock time on logical processor 0 (`taskset -c 0`), medians of 21 interleaved runs at 64 KiB, 15 at 1 MiB, 7 at 16 MiB, 3 at 128 and 256 MiB, and a single run at 1 GiB.

| Input | `blake3` wall | `blake3` rate | `sha256_parameters` rate | `sha256_records` rate | `blake3` heap kept |
| --- | ---: | ---: | ---: | ---: | ---: |
| 64 KiB | 0.235 ms | 265.5 MiB/s | 304.9 MiB/s | 289.2 MiB/s | 4,176 B |
| 1 MiB | 3.697 ms | 270.5 MiB/s | 311.0 MiB/s | 297.1 MiB/s | 65,616 B |
| 16 MiB | 59.382 ms | 269.4 MiB/s | 304.6 MiB/s | 298.1 MiB/s | 1.00 MiB |
| 128 MiB | 473.059 ms | 270.6 MiB/s | 316.4 MiB/s | 301.1 MiB/s | 8.00 MiB |
| 256 MiB | 923.588 ms | 277.2 MiB/s | 314.6 MiB/s | 304.9 MiB/s | 16.00 MiB |
| 1 GiB | 3.672 s | 278.8 MiB/s | 314.1 MiB/s | 309.9 MiB/s | 64.00 MiB |

Throughput is completely flat from 64 KiB to 1 GiB (266 → 279 MiB/s).

## 3. Pure instruction counts and `P1a` class breakdown

Measured with `--count-instructions`, minus a setup-only binary that only builds the input.

| Input | Variant | Pure instructions | Per byte | `push_pop` | `mem` | `branch` | `call` | `div` | `rep` |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 KiB | `blake3` | **1,986,221** | **30.31** | 39,774 | 577,015 | 39,951 | 18,552 | 64 | 29,024 |
| 64 KiB | `sha256_parameters` | 3,918,496 | 59.79 | 80,638 | 707,355 | 44,356 | 22,801 | 3 | 139,819 |
| 1 MiB | `blake3` | **31,841,237** | **30.37** | 640,734 | 9,248,695 | 641,863 | 298,872 | 1,024 | 466,784 |
| 1 MiB | `sha256_parameters` | 62,562,976 | 59.66 | 1,278,718 | 11,290,395 | 704,836 | 360,721 | 3 | 2,228,779 |
| 16 MiB | `blake3` | **509,521,853** | **30.37** | 10,256,094 | 147,995,575 | 10,272,575 | 4,783,992 | 16,384 | 7,470,944 |
| 16 MiB | `sha256_parameters` | 1,000,874,656 | 59.66 | 20,447,998 | 180,619,035 | 11,272,516 | 5,767,441 | 3 | 35,652,139 |

## 4. Memory, regions, and why scalar large-input throughput trails instruction ratio

`--profile-regions` on 16 MiB of input:

```text
std/crypto/blake3/blake3.qdx:208:3: region runs 1, bytes used 1104, most at once 1104, kept 48
std/crypto/blake3/blake3.qdx:194:3: region runs 16383, bytes used 36435792, most at once 2224, kept 524256
```

Three clear optimisation opportunities show up in the `P1a` breakdown and region profile:

1. **Register pressure in `compress_block`:** BLAKE3's compression function keeps 16 state words (`v0..v15`) plus 16 message words (`m0..m15`) live across 7 rounds in 10 value registers, making `mem` **29.0%** of its instructions (148M at 16 MiB) compared to 18.0% for `sha256_parameters`.
2. **Linear heap retention (64 B per 1 KiB chunk):** `blake3()` runs a `region` per 1 KiB chunk (line 194, 2,224 B peak per chunk, 32 B kept per chunk = 524 KiB at 16 MiB) plus Merkle stack cells outside a loop region, totalling 64 B/KiB (1 MiB at 16 MiB, 64 MiB at 1 GiB). Wrapping the outer chunk loop in a loop region (as `sha256_parameters` does) will bring kept heap down to constant ~112 B.
3. **One `div` per 1 KiB chunk:** `16,384` divisions at 16 MiB (likely from chunk-counter/stack-merge arithmetic), easily replaced with bit shifts/masks.
4. **Vectorisation and parallelism:** BLAKE3's 1 KiB Merkle-tree chunk structure is designed for 8-way AVX2 SIMD and multi-core fork-join (`P11`), which will multiply large-input throughput well past scalar SHA-256 once `P11` lands.

## 5. How it was measured

Same machine and methodology as [sha256-scaling.md](sha256-scaling.md): Linux x86-64 (`6.18.58.1-microsoft-standard-WSL2`) on an Intel Core i7-14650HX, pinned to logical processor 0 with `taskset -c 0`, timing `blake3()` alone with `clock_gettime(CLOCK_MONOTONIC)` and `heap_size()` before and after the call, and counting pure instructions with `--count-instructions` minus a setup-only binary.
