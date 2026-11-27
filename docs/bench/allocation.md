# Allocation

- **Source:** [`benches/allocation.qdx`](../../benches/allocation.qdx)
- **Run:** `bootstrap/qdx bench benches/allocation.qdx` (deterministic) / `bootstrap/qdx bench benches/allocation.qdx --time` (wall-clock)

## Deterministic (machine-independent)

Updated in place on every change (`fd55ff1`).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `allocation/1000000` | 7,000,006 | 7.0/op | 1 | 2,000,001 | 0 | 0 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `8fc9b42` | Initial baseline (heap-allocated 8-field record per iter) | ~107.0 insns/op | 64.0 MB |
| `6264cc3` | Register backend + record unboxing (`P7`) | 7.0 insns/op | 0 B |
| `fd55ff1` | `qdx bench` (`B1`, `measure`-only) | 7.0 insns/op | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `fd55ff1` | `allocation/1000000` | 220.0 us | 9.7 us | 4,546.3 Mops/s |

## Notes

- Constructs 1,000,000 8-field `cell` records in a tail-recursive loop and sums `c.a`; record unboxing keeps all fields in registers with `0 B` heap allocation.
