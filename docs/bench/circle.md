# Circle

- **Source:** [`bench/circle`](../../bench/circle/circle.qdx)
- **Run:** `bootstrap/qdx bench bench/circle` (deterministic) / `bootstrap/qdx bench bench/circle --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `circle/sin_f64/10000` | 2,140,466 | 214.0/op | 150,024 | 150,025 | 20,002 | 0 B |
| `circle/cos_f64/10000` | 1,960,016 | 196.0/op | 150,004 | 140,003 | 10,000 | 0 B |
| `circle/tan_f64/10000` | 3,581,219 | 358.1/op | 280,067 | 220,057 | 20,003 | 0 B |
| `circle/long_sin_f64/10000` | 5,509,918 | 551.0/op | 510,004 | 519,995 | 70,000 | 0 B |
| `circle/sin_f32/10000` | 1,340,016 | 134.0/op | 110,004 | 110,003 | 10,000 | 0 B |
| `circle/cos_f32/10000` | 1,250,016 | 125.0/op | 110,004 | 100,003 | 10,000 | 0 B |
| `circle/tan_f32/10000` | 2,010,016 | 201.0/op | 150,004 | 150,003 | 10,000 | 0 B |
| `circle/asin_f64/10000` | 2,285,012 | 228.5/op | 100,004 | 140,792 | 10,000 | 0 B |
| `circle/acos_f64/10000` | 2,823,926 | 282.4/op | 299,717 | 244,771 | 13,299 | 0 B |
| `circle/atan_f64/10000` | 2,156,944 | 215.7/op | 100,004 | 120,771 | 10,000 | 0 B |
| `circle/atan2_f64/10000` | 2,605,391 | 260.5/op | 100,004 | 203,078 | 10,000 | 0 B |
| `circle/asin_f32/10000` | 1,472,514 | 147.3/op | 90,004 | 145,677 | 0 | 0 B |
| `circle/acos_f32/10000` | 1,434,239 | 143.4/op | 90,004 | 152,838 | 0 | 0 B |
| `circle/atan_f32/10000` | 1,252,320 | 125.2/op | 90,004 | 100,771 | 10,000 | 0 B |
| `circle/atan2_f32/10000` | 1,239,241 | 123.9/op | 90,004 | 103,078 | 10,000 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `circle/sin_f64/10000` | 84.2 us | 2.3 us | 118.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/cos_f64/10000` | 84.3 us | 1.5 us | 118.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/tan_f64/10000` | 156.5 us | 2.1 us | 63.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/long_sin_f64/10000` | 226.4 us | 8.6 us | 44.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/sin_f32/10000` | 64.2 us | 793 ns | 155.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/cos_f32/10000` | 55.9 us | 578 ns | 179.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/tan_f32/10000` | 92.4 us | 2.9 us | 108.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/asin_f64/10000` | 106.3 us | 1.8 us | 94.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/acos_f64/10000` | 153.0 us | 3.5 us | 65.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan_f64/10000` | 99.8 us | 2.1 us | 100.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan2_f64/10000` | 128.9 us | 1.8 us | 77.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/asin_f32/10000` | 104.8 us | 2.2 us | 95.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/acos_f32/10000` | 99.2 us | 2.3 us | 100.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan_f32/10000` | 74.8 us | 853 ns | 133.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan2_f32/10000` | 75.9 us | 473 ns | 131.7 Mops/s |

## Against C

Measured on 24 December 2026 on an Intel Core i7-14650HX (WSL2) with `time compare`, five interleaved pairs pinned to one core. CORE-MATH also gives the nearest float every time, and the ratio is against it. glibc allows small errors. Both were built by gcc with `-O2 -mavx2 -mfma`. The times are nanoseconds for one call with the loop included, over 10 million calls on 1,048,576 different inputs. The sum of the results had the same bits in qdx and CORE-MATH for every function.

| Function | glibc `f64` | CORE-MATH `f64` | qdx `f64` | Ratio | glibc `f32` | CORE-MATH `f32` | qdx `f32` | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `sin` | 4.8 | 6.7 | 8.9 | 1.33 | 2.5 | 3.8 | 6.5 | 1.72 |
| `cos` | 5.3 | 6.6 | 8.9 | 1.33 | 2.6 | 3.7 | 5.5 | 1.48 |
| `tan` | 5.0 | 15.1 | 15.9 | 1.04 | 8.9 | 4.6 | 9.4 | 2.06 |
| `asin` | 3.8 | 6.5 | 11.3 | 1.75 | 3.1 | 4.9 | 8.7 | 1.76 |
| `acos` | 3.8 | 6.3 | 11.8 | 1.80 | 3.7 | 5.0 | 8.1 | 1.63 |
| `atan` | 4.0 | 6.4 | 10.4 | 1.64 | 3.9 | 4.5 | 7.6 | 1.68 |
| `atan2` | 7.5 | 7.3 | 12.9 | 1.76 | 5.7 | 5.8 | 7.9 | 1.35 |

The same for `f128`, without the loop and inside a region.

| Function | qdx | CORE-MATH | glibc |
| --- | ---: | ---: | ---: |
| `sin`, `cos` | 73 | 55 | 374 |
| `tan` | 146 | 62 | 450 |
| `asin` | 167 | 50 | 533 |
| `acos` | 230 | 50 | 571 |
| `atan` | 106 | 38 | 383 |
| `atan2` | 102 | 40 | 396 |

## Notes

- `asin` and `acos` take 4,096 inputs from about -1 to 1, and `atan2` has the point 4.0 across.
- The others take 4,096 inputs up to about 16, and for `long_sin_f64` multiples of 1,000,000,007 up to about 4.1e12, which need the long reduction.
