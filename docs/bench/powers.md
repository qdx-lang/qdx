# Powers

- **Source:** [`benches/powers`](../../benches/powers/powers.qdx)
- **Run:** `bootstrap/qdx bench benches/powers` (deterministic) / `bootstrap/qdx bench benches/powers --time --pin-cpu <core>` (wall-clock)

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

## Notes

- Takes 4,096 bases up to about 16, raised to powers up to about 8.6 for `pow`, and with a second side of 0.0021 for `hypot`.
