# Allocation

- **Source:** [`benches/allocation.qdx`](../../benches/allocation.qdx)
- **Run:** `bootstrap/qdx bench benches/allocation.qdx` (deterministic) / `bootstrap/qdx bench benches/allocation.qdx --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `a1fb9f8` (predates the `std/bench` + `opaque` harness migration in `f5b7d34`; re-run `qdx bench` to refresh).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `allocation/1000000` | 7,000,006 | 7.0/op | 1 | 2,000,001 | 0 | 0 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 7.0/op | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `allocation/1000000` | 198.7 us | 22.7 us | 5,033.5 Mops/s |

## Notes

- Constructs 1,000,000 8-field `cell` records in a tail-recursive loop and sums `c.a`; record unboxing keeps all fields in registers with `0 B` heap allocation.
