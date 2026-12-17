# Recursion

- **Source:** [`benches/recursion`](../../benches/recursion/recursion.qdx)
- **Run:** `bootstrap/qdx bench benches/recursion` (deterministic) / `bootstrap/qdx bench benches/recursion --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `1051c5b8`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `recursion/fib/30` | 41,734,320 | 41734320.0/op | 12,116,416 | 2,692,539 | 2,692,536 | 0 B |
| `recursion/bintrees/30` | 8,649,872 | 132.0/op | 2,817,691 | 622,543 | 327,648 | 0 B |
| `recursion/fib/34` | 286,051,396 | 286051396.0/op | 83,047,180 | 18,454,931 | 18,454,928 | 0 B |
| `recursion/bintrees/34` | 34,602,160 | 132.0/op | 11,271,837 | 2,490,323 | 1,310,688 | 0 B |

## Notes

- Measures non-tail recursive call overhead (`fib`, ~15.5 instructions per call) and `region`-reclaimed binary tree construction/traversal (`bintrees`, `0 B` kept heap).
