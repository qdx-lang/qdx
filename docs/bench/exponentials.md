# Exponentials

- **Source:** [`benches/exponentials`](../../benches/exponentials/exponentials.qdx)
- **Run:** `bootstrap/qdx bench benches/exponentials` (deterministic) / `bootstrap/qdx bench benches/exponentials --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `exponentials/exp_f64/10000` | 1,330,016 | 133.0/op | 110,004 | 90,003 | 0 | 0 B |
| `exponentials/ln_f64/10000` | 1,950,016 | 195.0/op | 130,004 | 120,003 | 0 | 0 B |
| `exponentials/exp_f32/10000` | 950,016 | 95.0/op | 90,004 | 80,003 | 0 | 0 B |
| `exponentials/ln_f32/10000` | 1,330,016 | 133.0/op | 130,004 | 110,003 | 0 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_f64/10000` | 52.9 us | 1.3 us | 188.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_f64/10000` | 64.9 us | 3.1 us | 154.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_f32/10000` | 43.9 us | 1.2 us | 227.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_f32/10000` | 50.8 us | 1.1 us | 196.9 Mops/s |

## Notes

- Sums `exp` over 4,096 inputs from about -8 to 8, and `ln` over 4,096 inputs up to about 16. None of them needs the exact path.
- Before integers were converted into a cleared register, each `f64` step waited for the one before, and `exp` took 136.4 us and `ln` 145.5 us.
