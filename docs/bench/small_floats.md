# Small floats

- **Source:** [`bench/small_floats`](../../bench/small_floats/small_floats.qdx)
- **Run:** `bootstrap/qdx bench bench/small_floats` (deterministic) / `bootstrap/qdx bench bench/small_floats --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `small_floats/exp_f16/10000` | 970,037 | 97.0/op | 90,004 | 70,003 | 10,000 | 0 B |
| `small_floats/ln_f16/10000` | 840,051 | 84.0/op | 90,004 | 60,003 | 10,000 | 0 B |
| `small_floats/sin_f16/10000` | 1,420,016 | 142.0/op | 110,004 | 90,003 | 30,000 | 0 B |
| `small_floats/tan_f16/10000` | 1,580,016 | 158.0/op | 110,004 | 100,003 | 30,000 | 0 B |
| `small_floats/asin_f16/10000` | 1,284,631 | 128.5/op | 80,004 | 101,819 | 20,000 | 0 B |
| `small_floats/atan_f16/10000` | 1,203,872 | 120.4/op | 80,004 | 73,075 | 20,000 | 0 B |
| `small_floats/sinh_f16/10000` | 1,120,093 | 112.0/op | 110,004 | 90,003 | 10,000 | 0 B |
| `small_floats/tanh_f16/10000` | 1,090,030 | 109.0/op | 80,004 | 70,003 | 20,000 | 0 B |
| `small_floats/cbrt_f16/10000` | 1,100,289 | 110.0/op | 70,004 | 50,003 | 20,000 | 0 B |
| `small_floats/pow_f16/10000` | 2,313,414 | 231.3/op | 151,417 | 141,446 | 381 | 0 B |
| `small_floats/atan2_f16/10000` | 1,600,768 | 160.1/op | 90,004 | 110,003 | 10,000 | 0 B |
| `small_floats/hypot_f16/10000` | 710,016 | 71.0/op | 70,004 | 40,003 | 0 | 0 B |
| `small_floats/exp_bf16/10000` | 1,050,016 | 105.0/op | 90,004 | 70,003 | 10,000 | 0 B |
| `small_floats/ln_bf16/10000` | 859,995 | 86.0/op | 90,004 | 60,003 | 10,000 | 0 B |
| `small_floats/sin_bf16/10000` | 1,440,016 | 144.0/op | 110,004 | 90,003 | 30,000 | 0 B |
| `small_floats/tan_bf16/10000` | 1,500,016 | 150.0/op | 110,004 | 90,003 | 30,000 | 0 B |
| `small_floats/asin_bf16/10000` | 1,304,475 | 130.4/op | 80,004 | 101,847 | 20,000 | 0 B |
| `small_floats/atan_bf16/10000` | 1,223,848 | 122.4/op | 80,004 | 73,087 | 20,000 | 0 B |
| `small_floats/sinh_bf16/10000` | 1,330,016 | 133.0/op | 110,004 | 80,003 | 10,000 | 0 B |
| `small_floats/tanh_bf16/10000` | 1,110,016 | 111.0/op | 80,004 | 70,003 | 20,000 | 0 B |
| `small_floats/cbrt_bf16/10000` | 1,119,919 | 112.0/op | 70,004 | 50,003 | 20,000 | 0 B |
| `small_floats/pow_bf16/10000` | 2,210,016 | 221.0/op | 150,004 | 140,003 | 0 | 0 B |
| `small_floats/atan2_bf16/10000` | 1,510,792 | 151.1/op | 90,004 | 110,003 | 10,000 | 0 B |
| `small_floats/hypot_bf16/10000` | 650,016 | 65.0/op | 70,004 | 40,003 | 0 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `small_floats/exp_f16/10000` | 67.2 us | 1.8 us | 148.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/ln_f16/10000` | 51.9 us | 902 ns | 192.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sin_f16/10000` | 87.2 us | 1.7 us | 114.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tan_f16/10000` | 102.7 us | 2.2 us | 97.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/asin_f16/10000` | 93.2 us | 3.3 us | 107.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan_f16/10000` | 90.8 us | 1.6 us | 110.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sinh_f16/10000` | 80.9 us | 2.7 us | 123.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tanh_f16/10000` | 79.8 us | 4.2 us | 125.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/cbrt_f16/10000` | 90.6 us | 3.1 us | 110.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/pow_f16/10000` | 187.1 us | 4.7 us | 53.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan2_f16/10000` | 164.3 us | 5.3 us | 60.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/hypot_f16/10000` | 62.2 us | 986 ns | 160.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/exp_bf16/10000` | 62.4 us | 1.2 us | 160.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/ln_bf16/10000` | 45.7 us | 352 ns | 218.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sin_bf16/10000` | 79.5 us | 1.1 us | 125.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tan_bf16/10000` | 88.6 us | 2.9 us | 112.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/asin_bf16/10000` | 83.9 us | 2.5 us | 119.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan_bf16/10000` | 82.4 us | 1.7 us | 121.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sinh_bf16/10000` | 82.1 us | 4.7 us | 121.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tanh_bf16/10000` | 69.2 us | 1.4 us | 144.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/cbrt_bf16/10000` | 79.5 us | 3.5 us | 125.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/pow_bf16/10000` | 151.0 us | 2.7 us | 66.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan2_bf16/10000` | 128.6 us | 4.4 us | 77.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/hypot_bf16/10000` | 43.7 us | 1.3 us | 229.0 Mops/s |

## Against C

Measured on 24 December 2026 on an Intel Core i7-14650HX (WSL2) with `time compare`, five interleaved pairs pinned to one core. CORE-MATH also gives the nearest float every time, and the ratio is against it. glibc allows small errors. Both were built by gcc with `-O2 -mavx2 -mfma`. The times are nanoseconds for one call with the loop included, over 20 million calls on 4,096 inputs from 2^-4 to 1. The sums were equal.

| Function | CORE-MATH `f16` | qdx `f16` | Ratio |
| --- | ---: | ---: | ---: |
| `exp` | 2.7 | 3.9 | 1.46 |
| `ln` | 2.5 | 2.9 | 1.15 |
| `sin` | 2.9 | 5.7 | 1.95 |
| `tan` | 3.5 | 7.5 | 2.18 |
| `asin` | 3.2 | 5.8 | 1.85 |
| `atan` | 3.5 | 6.4 | 1.83 |
| `sinh` | 2.6 | 4.9 | 1.85 |
| `tanh` | 3.4 | 4.8 | 1.43 |
| `cbrt` | 8.0 | 6.0 | 0.75 |
| `pow` | 18.4 | 15.3 | 0.84 |
| `atan2` | 13.4 | 13.2 | 0.99 |
| `hypot` | 9.1 | 3.9 | 0.43 |

CORE-MATH reads most of a result for one argument from tables and calculates in `f32`, with a few entries and inputs corrected by hand. qdx calculates in `f64`, which needs no corrections.

## Notes

- The functions take 4,096 inputs up to 4, and `asin` 4,096 below 1. `pow`, `atan2` and `hypot` take 1.75 as their second value.
- Every call also converts its input from `f64` and its result back, which is part of the counts.
