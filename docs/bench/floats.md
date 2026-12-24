# Floats

- **Source:** [`benches/floats`](../../benches/floats/floats.qdx)
- **Run:** `bootstrap/qdx bench benches/floats` (deterministic) / `bootstrap/qdx bench benches/floats --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `67b8b7da`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `floats/f64_dot/10000` | 160,025 | 16.0/op | 10,002 | 30,004 | 0 | 0 B |
| `floats/f32_dot/10000` | 160,025 | 16.0/op | 10,002 | 30,004 | 0 | 0 B |
| `floats/f64_poly/10000` | 250,016 | 25.0/op | 0 | 20,003 | 0 | 0 B |
| `floats/f64_dot/100000` | 1,600,025 | 16.0/op | 100,002 | 300,004 | 0 | 0 B |
| `floats/f32_dot/100000` | 1,600,025 | 16.0/op | 100,002 | 300,004 | 0 | 0 B |
| `floats/f64_poly/100000` | 2,500,016 | 25.0/op | 0 | 200,003 | 0 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `floats/f64_dot/10000` | 5.2 us | 214 ns | 1,915.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `floats/f32_dot/10000` | 5.2 us | 138 ns | 1,941.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `floats/f64_poly/10000` | 20.6 us | 512 ns | 484.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `floats/f64_dot/100000` | 52.2 us | 1.5 us | 1,914.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `floats/f32_dot/100000` | 51.6 us | 2.5 us | 1,937.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `floats/f64_poly/100000` | 205.2 us | 7.3 us | 487.3 Mops/s |

## Notes

- Measures scalar `f64` and packed `f32` (`Vec[f32]`, 4 bytes per element) dot products and a register-resident `f64` Horner polynomial loop (`0` memory ops, `0 B` heap).
- Values stay in XMM registers across the tail-recursive loop with hardware MXCSR checks for NaN and infinity.
