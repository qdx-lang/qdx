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
| `circle/asin_f64/10000` | 2,875,012 | 287.5/op | 310,004 | 320,792 | 10,000 | 0 B |
| `circle/acos_f64/10000` | 3,413,926 | 341.4/op | 509,717 | 424,771 | 13,299 | 0 B |
| `circle/atan_f64/10000` | 2,183,856 | 218.4/op | 110,004 | 140,771 | 10,000 | 0 B |
| `circle/atan2_f64/10000` | 2,505,392 | 250.5/op | 110,005 | 183,078 | 10,000 | 0 B |
| `circle/asin_f32/10000` | 1,722,514 | 172.3/op | 190,004 | 225,677 | 0 | 0 B |
| `circle/acos_f32/10000` | 1,684,239 | 168.4/op | 190,004 | 232,838 | 0 | 0 B |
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
| Intel Core i7-14650HX (WSL2) | `circle/asin_f64/10000` | 113.0 us | 3.6 us | 88.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/acos_f64/10000` | 156.2 us | 4.0 us | 64.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan_f64/10000` | 117.4 us | 2.3 us | 85.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan2_f64/10000` | 127.7 us (noisy) | 7.3 us | 78.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/asin_f32/10000` | 100.9 us | 2.3 us | 99.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/acos_f32/10000` | 97.7 us | 2.3 us | 102.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan_f32/10000` | 71.4 us | 1.7 us | 140.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `circle/atan2_f32/10000` | 71.6 us | 1.8 us | 139.6 Mops/s |

## Notes

- `asin` and `acos` take 4,096 inputs from about -1 to 1, and `atan2` has the point 4.0 across.
- The others take 4,096 inputs up to about 16, and for `long_sin_f64` multiples of 1,000,000,007 up to about 4.1e12, which need the long reduction.
