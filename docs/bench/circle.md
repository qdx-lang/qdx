# Circle

- **Source:** [`benches/circle`](../../benches/circle/circle.qdx)
- **Run:** `bootstrap/qdx bench benches/circle` (deterministic) / `bootstrap/qdx bench benches/circle --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `circle/sin_f64/10000` | 2,710,016 | 271.0/op | 150,004 | 150,003 | 20,000 | 0 B |
| `circle/cos_f64/10000` | 2,540,016 | 254.0/op | 150,004 | 140,003 | 10,000 | 0 B |
| `circle/tan_f64/10000` | 4,610,016 | 461.0/op | 230,004 | 230,003 | 10,000 | 0 B |
| `circle/long_sin_f64/10000` | 6,080,298 | 608.0/op | 510,004 | 520,033 | 70,000 | 0 B |
| `circle/sin_f32/10000` | 1,380,016 | 138.0/op | 110,004 | 110,003 | 10,000 | 0 B |
| `circle/cos_f32/10000` | 1,290,016 | 129.0/op | 110,004 | 100,003 | 10,000 | 0 B |
| `circle/tan_f32/10000` | 2,090,016 | 209.0/op | 150,004 | 150,003 | 10,000 | 0 B |
| `circle/asin_f64/10000` | 3,067,814 | 306.8/op | 150,004 | 182,912 | 10,000 | 0 B |
| `circle/acos_f64/10000` | 3,781,076 | 378.1/op | 349,717 | 278,321 | 23,299 | 0 B |
| `circle/atan_f64/10000` | 2,183,856 | 218.4/op | 110,004 | 140,771 | 10,000 | 0 B |
| `circle/atan2_f64/10000` | 2,505,392 | 250.5/op | 110,005 | 183,078 | 10,000 | 0 B |
| `circle/asin_f32/10000` | 1,425,834 | 142.6/op | 90,004 | 125,907 | 10,000 | 0 B |
| `circle/acos_f32/10000` | 1,287,803 | 128.8/op | 90,004 | 111,800 | 10,000 | 0 B |
| `circle/atan_f32/10000` | 1,371,552 | 137.2/op | 90,004 | 100,003 | 20,000 | 0 B |
| `circle/atan2_f32/10000` | 1,356,166 | 135.6/op | 90,004 | 100,003 | 20,000 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `circle/sin_f64/10000` | 135.2 us | 5.0 us | 74.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/cos_f64/10000` | 116.4 us | 4.1 us | 85.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/tan_f64/10000` | 224.3 us (noisy) | 23.9 us | 44.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/long_sin_f64/10000` | 273.7 us | 6.6 us | 36.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/sin_f32/10000` | 69.8 us | 1.6 us | 143.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/cos_f32/10000` | 61.9 us | 622 ns | 161.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/tan_f32/10000` | 96.6 us (noisy) | 7.9 us | 103.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/asin_f64/10000` | 202.9 us | 4.4 us | 49.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/acos_f64/10000` | 229.3 us | 2.8 us | 43.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan_f64/10000` | 117.3 us | 3.0 us | 85.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan2_f64/10000` | 127.4 us | 1.8 us | 78.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/asin_f32/10000` | 102.7 us | 1.6 us | 97.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/acos_f32/10000` | 87.4 us | 3.4 us | 114.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan_f32/10000` | 75.5 us | 2.0 us | 132.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan2_f32/10000` | 76.7 us | 2.7 us | 130.4 Mops/s |

## Notes

- `asin` and `acos` take 4,096 inputs from about -1 to 1, and `atan2` has the point 4.0 across.
- The others take 4,096 inputs up to about 16, and for `long_sin_f64` multiples of 1,000,000,007 up to about 4.1e12, which need the long reduction.
