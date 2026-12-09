# Vec

- **Source:** [`benches/vec`](../../benches/vec/vec.qdx)
- **Run:** `bootstrap/qdx bench benches/vec` (deterministic) / `bootstrap/qdx bench benches/vec --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `40ceead`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `vec/push/1000` | 27,768 | 27.8/op | 4,017 | 3,031 | 11 | 16.2 KB |
| `vec/sum/1000` | 7,019 | 7.0/op | 1,002 | 2,004 | 0 | 0 B |
| `vec/pop/1000` | 23,062 | 23.1/op | 3,006 | 2,007 | 1 | 7.8 KB |
| `vec/push/10000` | 321,900 | 32.2/op | 40,025 | 30,047 | 15 | 256.2 KB |
| `vec/sum/10000` | 70,019 | 7.0/op | 10,002 | 20,004 | 0 | 0 B |
| `vec/pop/10000` | 230,062 | 23.0/op | 30,006 | 20,007 | 1 | 78.1 KB |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 39.2/op (`push`), 7.0/op (`sum`), 36.0/op (`pop`) | 256.2 KB / 0 B / 78.1 KB |
| `40ceead` | In-place updates keep registers, `pop` checks no bounds, `n - 1` worked out once (`P10e`) | 32.2/op (`push`), 7.0/op (`sum`), 23.0/op (`pop`) | 256.2 KB / 0 B / 78.1 KB |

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

- Static uniqueness (`compiler/ir/unique`) lowers `vec_pushed` in `push_loop` to amortized O(1) in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec --size 1000000 --time --pin-cpu <core>`.
