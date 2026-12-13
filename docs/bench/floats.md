# Floats

- **Source:** [`benches/floats`](../../benches/floats/floats.qdx)
- **Run:** `bootstrap/qdx bench benches/floats` (deterministic) / `bootstrap/qdx bench benches/floats --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `9d80a4c`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `floats/f64_dot/10000` | 170,021 | 17.0/op | 10,002 | 30,004 | 0 | 0 B |
| `floats/f32_dot/10000` | 170,021 | 17.0/op | 10,002 | 30,004 | 0 | 0 B |
| `floats/f64_poly/10000` | 260,012 | 26.0/op | 0 | 20,003 | 0 | 0 B |
| `floats/f64_dot/100000` | 1,700,021 | 17.0/op | 100,002 | 300,004 | 0 | 0 B |
| `floats/f32_dot/100000` | 1,700,021 | 17.0/op | 100,002 | 300,004 | 0 | 0 B |
| `floats/f64_poly/100000` | 2,600,012 | 26.0/op | 0 | 200,003 | 0 | 0 B |

## Notes

- Measures scalar `f64` and packed `f32` (`vec[f32]`, 4 bytes per element) dot products and a register-resident `f64` Horner polynomial loop (`0` memory ops, `0 B` heap).
- Values stay in XMM registers across the tail-recursive loop with hardware MXCSR checks for NaN and infinity.
