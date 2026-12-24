# Small floats

- **Source:** [`benches/small_floats`](../../benches/small_floats/small_floats.qdx)
- **Run:** `bootstrap/qdx bench benches/small_floats` (deterministic) / `bootstrap/qdx bench benches/small_floats --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `small_floats/exp_f16/10000` | 1,030,016 | 103.0/op | 90,004 | 60,003 | 10,000 | 0 B |
| `small_floats/ln_f16/10000` | 1,400,016 | 140.0/op | 130,004 | 90,003 | 10,000 | 0 B |
| `small_floats/sin_f16/10000` | 1,350,016 | 135.0/op | 110,004 | 80,003 | 20,000 | 0 B |
| `small_floats/tan_f16/10000` | 1,980,016 | 198.0/op | 150,004 | 130,003 | 20,000 | 0 B |
| `small_floats/asin_f16/10000` | 1,434,568 | 143.5/op | 90,004 | 111,819 | 10,000 | 0 B |
| `small_floats/atan_f16/10000` | 1,126,944 | 112.7/op | 90,004 | 63,075 | 10,000 | 0 B |
| `small_floats/sinh_f16/10000` | 1,240,016 | 124.0/op | 110,004 | 70,003 | 0 | 0 B |
| `small_floats/tanh_f16/10000` | 1,130,016 | 113.0/op | 90,004 | 60,003 | 10,000 | 0 B |
| `small_floats/cbrt_f16/10000` | 1,030,016 | 103.0/op | 70,004 | 40,003 | 10,000 | 0 B |
| `small_floats/pow_f16/10000` | 2,403,612 | 240.4/op | 151,438 | 141,446 | 10,399 | 0 B |
| `small_floats/atan2_f16/10000` | 1,600,768 | 160.1/op | 90,004 | 110,003 | 10,000 | 0 B |
| `small_floats/hypot_f16/10000` | 710,016 | 71.0/op | 70,004 | 40,003 | 0 | 0 B |
| `small_floats/exp_bf16/10000` | 970,016 | 97.0/op | 90,004 | 60,003 | 10,000 | 0 B |
| `small_floats/ln_bf16/10000` | 1,340,016 | 134.0/op | 130,004 | 90,003 | 10,000 | 0 B |
| `small_floats/sin_bf16/10000` | 1,290,016 | 129.0/op | 110,004 | 80,003 | 20,000 | 0 B |
| `small_floats/tan_bf16/10000` | 1,830,016 | 183.0/op | 150,004 | 120,003 | 20,000 | 0 B |
| `small_floats/asin_bf16/10000` | 1,374,484 | 137.4/op | 90,004 | 111,847 | 10,000 | 0 B |
| `small_floats/atan_bf16/10000` | 1,066,932 | 106.7/op | 90,004 | 63,087 | 10,000 | 0 B |
| `small_floats/sinh_bf16/10000` | 1,180,016 | 118.0/op | 110,004 | 70,003 | 0 | 0 B |
| `small_floats/tanh_bf16/10000` | 1,070,016 | 107.0/op | 90,004 | 60,003 | 10,000 | 0 B |
| `small_floats/cbrt_bf16/10000` | 970,016 | 97.0/op | 70,004 | 40,003 | 10,000 | 0 B |
| `small_floats/pow_bf16/10000` | 2,300,016 | 230.0/op | 150,004 | 140,003 | 10,000 | 0 B |
| `small_floats/atan2_bf16/10000` | 1,510,792 | 151.1/op | 90,004 | 110,003 | 10,000 | 0 B |
| `small_floats/hypot_bf16/10000` | 650,016 | 65.0/op | 70,004 | 40,003 | 0 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `small_floats/exp_f16/10000` | 78.9 us | 2.6 us | 126.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/ln_f16/10000` | 86.9 us | 3.2 us | 115.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sin_f16/10000` | 95.3 us | 1.7 us | 105.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tan_f16/10000` | 129.8 us | 2.8 us | 77.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/asin_f16/10000` | 111.3 us | 5.4 us | 89.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan_f16/10000` | 104.4 us | 2.0 us | 95.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sinh_f16/10000` | 97.4 us | 2.1 us | 102.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tanh_f16/10000` | 90.1 us | 1.6 us | 111.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/cbrt_f16/10000` | 100.5 us | 520 ns | 99.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/pow_f16/10000` | 189.9 us | 8.3 us | 52.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan2_f16/10000` | 161.7 us | 6.5 us | 61.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/hypot_f16/10000` | 59.5 us | 581 ns | 168.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/exp_bf16/10000` | 55.4 us | 1.3 us | 180.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/ln_bf16/10000` | 62.3 us | 521 ns | 160.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sin_bf16/10000` | 69.2 us | 900 ns | 144.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tan_bf16/10000` | 94.2 us | 2.0 us | 106.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/asin_bf16/10000` | 86.1 us | 2.4 us | 116.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan_bf16/10000` | 77.1 us | 4.1 us | 129.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/sinh_bf16/10000` | 74.5 us | 1.7 us | 134.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/tanh_bf16/10000` | 64.8 us | 1.4 us | 154.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/cbrt_bf16/10000` | 70.3 us | 832 ns | 142.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/pow_bf16/10000` | 147.3 us | 1.9 us | 67.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/atan2_bf16/10000` | 124.4 us | 3.6 us | 80.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `small_floats/hypot_bf16/10000` | 42.2 us | 1.8 us | 237.1 Mops/s |

## Notes

- The functions take 4,096 inputs up to 4, and `asin` 4,096 below 1. `pow`, `atan2` and `hypot` take 1.75 as their second value.
- Every call also converts its input from `f64` and its result back, which is part of the counts.
