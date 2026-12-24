# Hyperbolic

- **Source:** [`benches/hyperbolic`](../../benches/hyperbolic/hyperbolic.qdx)
- **Run:** `bootstrap/qdx bench benches/hyperbolic` (deterministic) / `bootstrap/qdx bench benches/hyperbolic --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `hyperbolic/sinh_f64/10000` | 2,293,632 | 229.4/op | 150,004 | 155,907 | 20,000 | 0 B |
| `hyperbolic/cosh_f64/10000` | 2,090,016 | 209.0/op | 150,004 | 140,003 | 10,000 | 0 B |
| `hyperbolic/tanh_f64/10000` | 2,453,632 | 245.4/op | 110,004 | 105,907 | 10,000 | 0 B |
| `hyperbolic/asinh_f64/10000` | 2,633,632 | 263.4/op | 130,004 | 145,907 | 20,000 | 0 B |
| `hyperbolic/acosh_f64/10000` | 2,490,016 | 249.0/op | 130,004 | 140,003 | 10,000 | 0 B |
| `hyperbolic/atanh_f64/10000` | 2,433,632 | 243.4/op | 130,004 | 125,907 | 20,000 | 0 B |
| `hyperbolic/sinh_f32/10000` | 1,331,824 | 133.2/op | 110,004 | 115,907 | 0 | 0 B |
| `hyperbolic/cosh_f32/10000` | 1,140,016 | 114.0/op | 110,004 | 90,003 | 0 | 0 B |
| `hyperbolic/tanh_f32/10000` | 1,181,824 | 118.2/op | 90,004 | 95,907 | 0 | 0 B |
| `hyperbolic/asinh_f32/10000` | 1,721,824 | 172.2/op | 130,004 | 135,907 | 10,000 | 0 B |
| `hyperbolic/acosh_f32/10000` | 1,580,016 | 158.0/op | 130,004 | 120,003 | 10,000 | 0 B |
| `hyperbolic/atanh_f32/10000` | 1,761,824 | 176.2/op | 130,004 | 135,907 | 10,000 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/sinh_f64/10000` | 94.0 us | 1.2 us | 106.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/cosh_f64/10000` | 92.9 us | 2.4 us | 107.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/tanh_f64/10000` | 134.4 us | 2.3 us | 74.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/asinh_f64/10000` | 128.4 us | 1.2 us | 77.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/acosh_f64/10000` | 126.5 us | 1.5 us | 79.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/atanh_f64/10000` | 97.6 us | 1.4 us | 102.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/sinh_f32/10000` | 70.3 us | 1.2 us | 142.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/cosh_f32/10000` | 61.3 us | 347 ns | 163.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/tanh_f32/10000` | 66.3 us | 2.4 us | 150.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/asinh_f32/10000` | 83.9 us | 1.6 us | 119.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/acosh_f32/10000` | 72.2 us | 1.4 us | 138.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `hyperbolic/atanh_f32/10000` | 81.6 us | 936 ns | 122.5 Mops/s |

## Notes

- `atanh` takes 4,096 inputs from about -1 to 1, and `acosh` 4,096 from 1 to about 17.
- The others take 4,096 inputs from about -8 to 8.
- `tanh` took 162.1 ms for 10 million `f64` calls as the quotient of `sinh` and `cosh`, and takes 138.7 ms on the core of `exp_m1`.
