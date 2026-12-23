# Exponentials

- **Source:** [`benches/exponentials`](../../benches/exponentials/exponentials.qdx)
- **Run:** `bootstrap/qdx bench benches/exponentials` (deterministic) / `bootstrap/qdx bench benches/exponentials --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `exponentials/exp2_f64/10000` | 1,360,016 | 136.0/op | 110,004 | 90,003 | 0 | 0 B |
| `exponentials/exp_m1_f64/10000` | 1,579,380 | 157.9/op | 109,964 | 109,961 | 0 | 0 B |
| `exponentials/log2_f64/10000` | 2,150,016 | 215.0/op | 130,004 | 120,003 | 10,000 | 0 B |
| `exponentials/log10_f64/10000` | 2,150,016 | 215.0/op | 130,004 | 120,003 | 10,000 | 0 B |
| `exponentials/ln_1p_f64/10000` | 2,429,398 | 242.9/op | 129,968 | 139,967 | 9,994 | 0 B |
| `exponentials/exp_f64/10000` | 1,280,000 | 128.0/op | 110,003 | 90,001 | 0 | 0 B |
| `exponentials/ln_f64/10000` | 1,980,016 | 198.0/op | 130,004 | 120,003 | 10,000 | 0 B |
| `exponentials/exp_f32/10000` | 940,016 | 94.0/op | 90,004 | 80,003 | 0 | 0 B |
| `exponentials/ln_f32/10000` | 1,330,016 | 133.0/op | 130,004 | 110,003 | 0 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp2_f64/10000` | 58.3 us | 1.7 us | 171.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_m1_f64/10000` | 71.4 us | 1.7 us | 140.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/log2_f64/10000` | 84.4 us | 4.1 us | 118.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/log10_f64/10000` | 86.6 us | 4.1 us | 115.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_1p_f64/10000` | 95.8 us | 2.8 us | 104.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_f64/10000` | 56.1 us | 1.4 us | 178.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_f64/10000` | 76.6 us | 3.3 us | 130.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_f32/10000` | 48.0 us | 1.4 us | 208.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_f32/10000` | 57.6 us | 795 ns | 173.7 Mops/s |

## Notes

- Sums the exponentials over 4,096 inputs from about -8 to 8, and the logarithms over 4,096 inputs up to about 16.
- Before integers were converted into a cleared register, each `f64` step waited for the one before, and `exp` took 136.4 us and `ln` 145.5 us.
- The logarithms share one core, which is a call since four functions use it.
