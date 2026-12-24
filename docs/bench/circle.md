# Circle

- **Source:** [`benches/circle`](../../benches/circle/circle.qdx)
- **Run:** `bootstrap/qdx bench benches/circle` (deterministic) / `bootstrap/qdx bench benches/circle --time --pin-cpu <core>` (wall-clock)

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

## Notes

- `asin` and `acos` take 4,096 inputs from about -1 to 1, and `atan2` has the point 4.0 across.
- The others take 4,096 inputs up to about 16, and for `long_sin_f64` multiples of 1,000,000,007 up to about 4.1e12, which need the long reduction.
