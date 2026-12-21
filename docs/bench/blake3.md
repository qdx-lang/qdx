# BLAKE3

- **Source:** [`benches/blake3`](../../benches/blake3/blake3.qdx)
- **Run:** `bootstrap/qdx bench benches/blake3` (deterministic) / `bootstrap/qdx bench benches/blake3 --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `67b8b7da`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `blake3/64` | 4,288 | 67.0/B | 1,166 | 192 | 139 | 48 B |
| `blake3/1024` | 26,276 | 25.7/B | 8,150 | 458 | 154 | 48 B |
| `blake3/16384` | 78,413 | 4.8/B | 10,345 | 1,399 | 150 | 48 B |
| `blake3/65536` | 309,797 | 4.7/B | 40,693 | 5,139 | 192 | 48 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | --- | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 6.1/B (`64 KiB`) | 48 B |
| `7adc22c` | Direct loads and copies of temporaries removed (`P10f`) | 6.0/B (`64 KiB`) | 48 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/64` | 1.3 us | 31 ns | 50.3 MB/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/1024` | 2.2 us | 22 ns | 471.7 MB/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/16384` | 10.3 us | 208 ns | 1,598.1 MB/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/65536` | 36.3 us | 674 ns | 1,803.0 MB/s |

## Cross-language

`4732f69c` · `10,000 × 64 KiB` (640 MiB chained) · i7-14650HX (WSL2, pinned core 0) · `rustc 1.99.1 -C opt-level=3 -C target-feature=+avx2` · `gcc 13.3.0 -O3 -mavx2` (1 warm-up + 3 interleaved, median)

| Metric | qdx | Rust | C | Asm |
| --- | ---: | ---: | ---: | ---: |
| **Median** | **188.1 ms** | 160.8 ms | 177.8 ms | - |
| **vs C** | **1.06x** | 0.90x | 1.00x | - |
| **vs Rust** | **1.17x** | 1.00x | 1.11x | - |
| **Peak RSS** | 13 MB | 13 MB | 13 MB | - |

## Notes

- Uses 8-way AVX2 (`u32x8`) for inputs `>= 8 KiB` and scalar compression for smaller chunks. The constant `48 B` heap is the returned 32-byte digest header and payload.
- **Cross-language:** All three implementations use the same 8-way AVX2 chunk-hashing algorithm with scalar parent merges (~3.5 GB/s on `qdx` vs ~3.7 GB/s on C and ~4.1 GB/s on Rust), chaining `buf[0] ^= digest[0]` per iteration so each 64 KiB pass hashes a distinct input.
- Run larger sizes on demand with `bootstrap/qdx bench benches/blake3 --size 1048576 --time --pin-cpu <core>`.
