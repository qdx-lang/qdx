# Closures

- **Source:** [`benches/closures`](../../benches/closures/closures.qdx)
- **Run:** `bootstrap/qdx bench benches/closures` (deterministic) / `bootstrap/qdx bench benches/closures --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `1051c5b8`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `closures/indirect_call/20000` | 160,025 | 8.0/op | 20,003 | 20,005 | 0 | 0 B |
| `closures/vec_pipeline/20000` | 1,243,076 | 62.2/op | 280,033 | 180,063 | 20 | 0 B |
| `closures/indirect_call/100000` | 800,025 | 8.0/op | 100,003 | 100,005 | 0 | 0 B |
| `closures/vec_pipeline/100000` | 5,949,610 | 59.5/op | 1,400,035 | 900,069 | 22 | 0 B |

## Notes

- Measures higher-order closure calls (`apply_all` over `vec[i64]`) and `mapped` -> `filtered` -> `folded` pipelines inside a `region`.
- `ir/known` specialises the known closure in `indirect_call` down to `0` calls (`8.0 insns/op`).
