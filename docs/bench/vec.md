# Vec

- **Source:** [`benches/vec.qdx`](../../benches/vec.qdx)
- **Run:** `bootstrap/qdx bench benches/vec.qdx` (deterministic) / `bootstrap/qdx bench benches/vec.qdx --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `a1fb9f8` (predates the `std/bench` + `opaque` harness migration in `f5b7d34`; re-run `qdx bench` to refresh).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `vec/push/1000` | 34,889 | 34.9/op | 11,045 | 3,061 | 12 | 16.2 KB |
| `vec/sum/1000` | 7,023 | 7.0/op | 1,006 | 2,002 | 1 | 0 B |
| `vec/pop/1000` | 36,068 | 36.1/op | 9,012 | 5,005 | 2 | 7.8 KB |
| `vec/push/10000` | 392,065 | 39.2/op | 110,061 | 30,089 | 16 | 256.2 KB |
| `vec/sum/10000` | 70,023 | 7.0/op | 10,006 | 20,002 | 1 | 0 B |
| `vec/pop/10000` | 360,068 | 36.0/op | 90,012 | 50,005 | 2 | 78.1 KB |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 39.2/op (`push`), 7.0/op (`sum`), 36.0/op (`pop`) | 256.2 KB / 0 B / 78.1 KB |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `vec/push/1000` | 1.2 us | 11 ns | 828.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `vec/sum/1000` | 211 ns | 2 ns | 4,739.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `vec/pop/1000` | 919 ns | 6 ns | 1,088.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `vec/push/10000` | 16.6 us | 110 ns | 603.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `vec/sum/10000` | 2.0 us | 25 ns | 4,950.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `vec/pop/10000` | 10.1 us | 382 ns | 990.1 Mops/s |

## Notes

- Static uniqueness (`compiler/ir/unique.qdx`) lowers `vec_pushed` in `push_loop` to amortized O(1) in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec.qdx --size 1000000 --time --pin-cpu <core>`.
