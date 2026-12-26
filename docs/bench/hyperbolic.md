# Hyperbolic

- **Source:** [`bench/hyperbolic`](../../bench/hyperbolic/hyperbolic.qdx)
- **Run:** `bootstrap/qdx bench bench/hyperbolic` (deterministic) / `bootstrap/qdx bench bench/hyperbolic --time --pin-cpu <core>` (wall-clock)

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

## Against C

Measured on 24 December 2026 on an Intel Core i7-14650HX (WSL2) with `time compare`, five interleaved pairs pinned to one core. CORE-MATH also gives the nearest float every time, and the ratio is against it. glibc allows small errors. Both were built by gcc with `-O2 -mavx2 -mfma`. The times are nanoseconds for one call with the loop included, over 10 million calls on 1,048,576 different inputs. The sum of the results had the same bits in qdx and CORE-MATH for every function.

| Function | glibc `f64` | CORE-MATH `f64` | qdx `f64` | Ratio | glibc `f32` | CORE-MATH `f32` | qdx `f32` | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `sinh` | 8.0 | 6.6 | 9.7 | 1.48 | 8.6 | 3.7 | 7.1 | 1.91 |
| `cosh` | 3.7 | 6.5 | 9.5 | 1.46 | 3.4 | 3.7 | 6.2 | 1.68 |
| `tanh` | 7.2 | 8.1 | 13.9 | 1.71 | 8.0 | 2.9 | 6.7 | 2.32 |
| `asinh` | 5.9 | 7.0 | 13.1 | 1.85 | 5.1 | 3.9 | 8.8 | 2.22 |
| `acosh` | 5.3 | 7.0 | 12.9 | 1.83 | 4.5 | 4.0 | 7.2 | 1.80 |
| `atanh` | 6.4 | 7.0 | 10.1 | 1.45 | 7.2 | 4.2 | 8.5 | 2.05 |

The same for `f128`, without the loop and inside a region.

| Function | qdx | CORE-MATH | glibc |
| --- | ---: | ---: | ---: |
| `sinh` | 49 | | 647 |
| `cosh` | 41 | | 598 |
| `tanh` | 65 | | 517 |
| `asinh` | 69 | | 1,124 |
| `acosh` | 130 | | 1,031 |
| `atanh` | 80 | | 792 |

## Notes

- `atanh` takes 4,096 inputs from about -1 to 1, and `acosh` 4,096 from 1 to about 17.
- The others take 4,096 inputs from about -8 to 8.
- `tanh` took 162.1 ms for 10 million `f64` calls as the quotient of `sinh` and `cosh`, and takes 138.7 ms on the core of `exp_m1`.
