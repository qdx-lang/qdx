# BLAKE3

- **Source:** [`benches/blake3.qdx`](../../benches/blake3.qdx)
- **Run:** `bootstrap/qdx bench benches/blake3.qdx` (deterministic) / `bootstrap/qdx bench benches/blake3.qdx --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `a1fb9f8` (predates the `std/bench` + `opaque` harness migration in `f5b7d34`; re-run `qdx bench` to refresh).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `blake3/64` | 4,339 | 67.8/B | 1,134 | 171 | 138 | 48 B |
| `blake3/1024` | 26,808 | 26.2/B | 7,983 | 437 | 153 | 48 B |
| `blake3/16384` | 100,302 | 6.1/B | 9,313 | 1,378 | 149 | 48 B |
| `blake3/65536` | 397,344 | 6.1/B | 36,565 | 5,118 | 191 | 48 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 6.1/B (`64 KiB`) | 48 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/64` | 1.3 us | 31 ns | 50.3 MB/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/1024` | 2.2 us | 22 ns | 471.7 MB/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/16384` | 10.3 us | 208 ns | 1,598.1 MB/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `blake3/65536` | 36.3 us | 674 ns | 1,803.0 MB/s |

## Notes

- Uses 8-way AVX2 (`u32x8`) for inputs `>= 8 KiB` and scalar compression for smaller chunks; constant `48 B` heap is the returned 32-byte digest header + payload.
- Run larger sizes on demand with `bootstrap/qdx bench benches/blake3.qdx --size 1048576 --time --pin-cpu <core>`.
