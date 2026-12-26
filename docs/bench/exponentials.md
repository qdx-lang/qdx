# Exponentials

- **Source:** [`bench/exponentials`](../../bench/exponentials/exponentials.qdx)
- **Run:** `bootstrap/qdx bench bench/exponentials` (deterministic) / `bootstrap/qdx bench bench/exponentials --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 24 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `exponentials/exp2_f64/10000` | 1,360,016 | 136.0/op | 110,004 | 90,003 | 0 | 0 B |
| `exponentials/exp_m1_f64/10000` | 1,671,664 | 167.2/op | 109,964 | 109,981 | 0 | 0 B |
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
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_m1_f64/10000` | 77.5 us | 524 ns | 129.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/log2_f64/10000` | 84.4 us | 4.1 us | 118.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/log10_f64/10000` | 86.6 us | 4.1 us | 115.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_1p_f64/10000` | 95.8 us | 2.8 us | 104.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_f64/10000` | 56.1 us | 1.4 us | 178.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_f64/10000` | 76.6 us | 3.3 us | 130.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/exp_f32/10000` | 48.0 us | 1.4 us | 208.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `exponentials/ln_f32/10000` | 57.6 us | 795 ns | 173.7 Mops/s |

## Against C

Measured on 24 December 2026 on an Intel Core i7-14650HX (WSL2) with `time compare`, five interleaved pairs pinned to one core. CORE-MATH also gives the nearest float every time, and the ratio is against it. glibc allows small errors. Both were built by gcc with `-O2 -mavx2 -mfma`. The times are nanoseconds for one call with the loop included, over 10 million calls on 1,048,576 different inputs. The sum of the results had the same bits in qdx and CORE-MATH for every function.

| Function | glibc `f64` | CORE-MATH `f64` | qdx `f64` | Ratio | glibc `f32` | CORE-MATH `f32` | qdx `f32` | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `exp` | 2.9 | 4.6 | 6.0 | 1.28 | 2.1 | 3.2 | 4.6 | 1.41 |
| `ln` | 2.7 | 3.8 | 6.2 | 1.64 | 2.2 | 2.9 | 5.0 | 1.75 |

The same for `f128`, without the loop and inside a region.

| Function | qdx | CORE-MATH | glibc |
| --- | ---: | ---: | ---: |
| `exp` | 33 | 21 | 523 |
| `exp2` | 33 | 19 | |
| `exp_m1` | 47 | 31 | 577 |
| `ln` | 34 | 29 | 484 |
| `log2` | 47 | | 551 |
| `ln_1p` | 49 | | 617 |

The exact path takes 8 to 10 microseconds.

## Notes

- Sums the exponentials over 4,096 inputs from about -8 to 8, and the logarithms over 4,096 inputs up to about 16.
- Before integers were converted into a cleared register, each `f64` step waited for the one before, and `exp` took 136.4 us and `ln` 145.5 us.
- The logarithms share one core, which is a call since four functions use it.
