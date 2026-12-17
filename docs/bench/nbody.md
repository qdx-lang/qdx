# N-body

- **Source:** [`benches/nbody`](../../benches/nbody/nbody.qdx)
- **Run:** `bootstrap/qdx bench benches/nbody` (deterministic) / `bootstrap/qdx bench benches/nbody --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `1051c5b8`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `nbody/steps/50000` | 108,363,578 | 2167.3/op | 10,256,113 | 6,405,673 | 1,850,750 | 336 B |
| `nbody/steps/500000` | 1,083,634,178 | 2167.3/op | 102,561,013 | 64,056,523 | 18,507,500 | 336 B |

## Notes

- 5-body gravitational simulation with `vec[body]` (`body` holds 7 `f64` fields), batched 1,000 steps per `region`.
- Tracks record-in-`vec` overhead (`S3`), float/YMM codegen unification (`G1`), and value-semantics record updates (`L4`).
