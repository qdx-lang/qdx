# BLAKE3

- **Source:** [`benches/blake3.qdx`](../../benches/blake3.qdx)
- **Run:** `bootstrap/qdx bench benches/blake3.qdx` (deterministic) / `bootstrap/qdx bench benches/blake3.qdx --time` (wall-clock)

## Deterministic (machine-independent)

Updated in place on every change (`1163792`).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `blake3/64` | 4,339 | 67.8/B | 1,134 | 171 | 138 | 48 B |
| `blake3/1024` | 26,808 | 26.2/B | 7,983 | 437 | 153 | 48 B |
| `blake3/16384` | 100,302 | 6.1/B | 9,313 | 1,378 | 149 | 48 B |
| `blake3/65536` | 397,344 | 6.1/B | 36,565 | 5,118 | 191 | 48 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `6264cc3` | Initial scalar `std/crypto/blake3` (`H2`) | 30.3/B (`64 KiB`) | linear |
| `26d0f3a` | Zero-alloc scalar (`compress_words` + register `cv4`) | 25.3/B (`64 KiB`) | 48 B |
| `26d0f3a` | 8-way AVX2 chunk compression (`S2`, `u32x8`) | 6.3/B (`64 KiB`) | 48 B |
| `fd55ff1` | `qdx bench` (`B1`, `measure`-only) | 6.3/B (`64 KiB`) | 48 B |
| `1163792` | `P10d`: static `.rodata` constants (`to_const` + 32B-aligned `vmovdqu`) | 6.1/B (`64 KiB`) | 48 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `1163792` | `blake3/64` | 1.1 us | 5 ns | 56.0 MB/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `blake3/1024` | 2.0 us | 39 ns | 519.0 MB/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `blake3/16384` | 7.5 us | 130 ns | 2,177.6 MB/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `blake3/65536` | 33.2 us | 1.2 us | 1,973.4 MB/s |

## Notes

- Uses 8-way AVX2 (`u32x8`) for inputs `>= 8 KiB` and scalar compression for smaller chunks; constant `48 B` heap is the returned 32-byte digest header + payload.
- Run larger sizes on demand with `bootstrap/qdx bench benches/blake3.qdx --size 1048576 --time`.
