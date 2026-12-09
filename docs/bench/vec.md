# Vec

- **Source:** [`benches/vec`](../../benches/vec/vec.qdx)
- **Run:** `bootstrap/qdx bench benches/vec` (deterministic) / `bootstrap/qdx bench benches/vec --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `7adc22c`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `vec/push/1000` | 17,817 | 17.8/op | 4,017 | 2,043 | 11 | 16.2 KB |
| `vec/sum/1000` | 4,023 | 4.0/op | 1,002 | 1,005 | 0 | 0 B |
| `vec/pop/1000` | 15,067 | 15.1/op | 3,006 | 1,008 | 1 | 7.8 KB |
| `vec/push/10000` | 221,965 | 22.2/op | 40,025 | 20,063 | 15 | 256.2 KB |
| `vec/sum/10000` | 40,023 | 4.0/op | 10,002 | 10,005 | 0 | 0 B |
| `vec/pop/10000` | 150,067 | 15.0/op | 30,006 | 10,008 | 1 | 78.1 KB |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 39.2/op (`push`), 7.0/op (`sum`), 36.0/op (`pop`) | 256.2 KB / 0 B / 78.1 KB |
| `40ceead` | In-place updates keep registers, `pop` checks no bounds, `n - 1` worked out once (`P10e`) | 32.2/op (`push`), 7.0/op (`sum`), 23.0/op (`pop`) | 256.2 KB / 0 B / 78.1 KB |
| `7adc22c` | Loops turned around, arguments made in place, items read by the addition (`P10f`) | 22.2/op (`push`), 4.0/op (`sum`), 15.0/op (`pop`) | 256.2 KB / 0 B / 78.1 KB |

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
