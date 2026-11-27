# BLAKE3

- **Source:** [`benches/blake3.qdx`](../../benches/blake3.qdx)
- **Run:** `bootstrap/qdx bench benches/blake3.qdx` (deterministic) / `bootstrap/qdx bench benches/blake3.qdx --time` (wall-clock)

## Deterministic (machine-independent)

Updated in place on every change (`fd55ff1`).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `blake3/64` | 4,365 | 68.2/B | 1,134 | 180 | 138 | 48 B |
| `blake3/1024` | 27,164 | 26.5/B | 7,983 | 461 | 153 | 48 B |
| `blake3/16384` | 104,324 | 6.4/B | 9,374 | 8,619 | 163 | 48 B |
| `blake3/65536` | 413,528 | 6.3/B | 36,842 | 34,061 | 247 | 48 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `6264cc3` | Initial scalar `std/crypto/blake3` (`H2`) | 30.3/B (`64 KiB`) | linear |
| `26d0f3a` | Zero-alloc scalar (`compress_words` + register `cv4`) | 25.3/B (`64 KiB`) | 48 B |
| `26d0f3a` | 8-way AVX2 chunk compression (`S2`, `u32x8`) | 6.3/B (`64 KiB`) | 48 B |
| `fd55ff1` | `qdx bench` (`B1`, `measure`-only) | 6.3/B (`64 KiB`) | 48 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `fd55ff1` | `blake3/64` | 1.2 us | 25 ns | 51.5 MB/s |
| Intel Core i7-14650HX (WSL2) | `fd55ff1` | `blake3/1024` | 2.3 us | 74 ns | 439.5 MB/s |
| Intel Core i7-14650HX (WSL2) | `fd55ff1` | `blake3/16384` | 10.1 us | 343 ns | 1,620.7 MB/s |
| Intel Core i7-14650HX (WSL2) | `fd55ff1` | `blake3/65536` | 36.3 us | 822 ns | 1,807.7 MB/s |

## Notes

- Uses 8-way AVX2 (`u32x8`) for inputs `>= 8 KiB` and scalar compression for smaller chunks; constant `48 B` heap is the returned 32-byte digest header + payload.
- Run larger sizes on demand with `bootstrap/qdx bench benches/blake3.qdx --size 1048576 --time`.
