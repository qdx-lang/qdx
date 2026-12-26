# Powers

- **Source:** [`bench/powers`](../../bench/powers/powers.qdx)
- **Run:** `bootstrap/qdx bench bench/powers` (deterministic) / `bootstrap/qdx bench bench/powers --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `powers/pow_f64/10000` | 3,939,146 | 393.9/op | 179,974 | 259,958 | 20,000 | 0 B |
| `powers/cbrt_f64/10000` | 1,230,016 | 123.0/op | 70,004 | 80,003 | 10,000 | 0 B |
| `powers/hypot_f64/10000` | 1,110,016 | 111.0/op | 70,004 | 80,003 | 10,000 | 0 B |
| `powers/pow_f32/10000` | 2,120,016 | 212.0/op | 160,004 | 140,003 | 10,000 | 0 B |
| `powers/cbrt_f32/10000` | 1,120,016 | 112.0/op | 70,004 | 60,003 | 0 | 0 B |
| `powers/hypot_f32/10000` | 810,016 | 81.0/op | 70,004 | 80,003 | 0 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `powers/pow_f64/10000` | 180.6 us (noisy) | 10.8 us | 55.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `powers/cbrt_f64/10000` | 70.5 us | 835 ns | 141.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `powers/hypot_f64/10000` | 49.4 us | 2.0 us | 202.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `powers/pow_f32/10000` | 98.1 us | 1.7 us | 102.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `powers/cbrt_f32/10000` | 96.1 us | 2.1 us | 104.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `powers/hypot_f32/10000` | 47.1 us | 1.5 us | 212.5 Mops/s |

## Against C

Measured on 24 December 2026 on an Intel Core i7-14650HX (WSL2) with `time compare`, five interleaved pairs pinned to one core. CORE-MATH also gives the nearest float every time, and the ratio is against it. glibc allows small errors. Both were built by gcc with `-O2 -mavx2 -mfma`. The times are nanoseconds for one call with the loop included, over 10 million calls on 1,048,576 different inputs. The sum of the results had the same bits in qdx and CORE-MATH for every function.

| Function | glibc `f64` | CORE-MATH `f64` | qdx `f64` | Ratio | glibc `f32` | CORE-MATH `f32` | qdx `f32` | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `pow` | 8.0 | 12.2 | 19.2 | 1.60 | 4.7 | 9.4 | 10.7 | 1.17 |
| `cbrt` | 7.5 | 7.2 | 7.1 | 0.98 | 7.7 | 4.0 | 8.8 | 2.20 |
| `hypot` | 2.9 | 5.8 | 4.6 | 0.80 | 1.7 | 2.5 | 4.9 | 1.94 |

The same for `f128`, without the loop and inside a region.

| Function | qdx | CORE-MATH | glibc |
| --- | ---: | ---: | ---: |
| `pow` | 91 | | 1,339 |
| `cbrt` | 88 | 26 | 392 |
| `hypot` | 81 | 29 | 528 |

The exact path of `pow` takes about 30 microseconds. An `f32` `pow` with a base above zero and a result between e^-87 and e^87 skips every other test, since such a result can neither overflow nor lose digits near zero.

## Notes

- Takes 4,096 bases up to about 16, raised to powers up to about 8.6 for `pow`, and with a second side of 0.0021 for `hypot`.
