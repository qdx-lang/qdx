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

## Against Rust

Measured on 25 December 2026 on an Intel Core i7-14650HX (WSL2) with `python3 docs/bench/vec_rust/compare.py`, which builds [the same work](vec_rust) in both languages. Rust is 1.99.1 with `opt-level=3` for `x86-64-v3`. "One at a time" is the same program without the vector loops its compiler makes. Rust's times include `malloc` and `free`, and those of qdx include the region that gives the memory back.

| ns for each `Vec` | 2 items, qdx | 2 items, Rust | 2 items, Rust, one at a time | 10 items, qdx | 10 items, Rust | 10 items, Rust, one at a time | 100 items, qdx | 100 items, Rust | 100 items, Rust, one at a time | 1,000 items, qdx | 1,000 items, Rust | 1,000 items, Rust, one at a time |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| make push | 3.0 | 12.5 | 12.6 | 21.4 | 35.7 | 38.5 | 68.4 | 77.4 | 89.7 | 456.8 | 419.2 | 464.3 |
| make sized | 2.2 | 10.6 | 10.5 | 4.6 | 11.2 | 12.0 | 38.5 | 41.9 | 43.2 | 375.9 | 382.3 | 393.0 |
| walk | 0.9 | 0.7 | 0.8 | 1.7 | 1.6 | 1.3 | 21.9 | 4.7 | 10.7 | 181.0 | 36.3 | 167.8 |
| fold | 1.0 | 0.6 | 0.7 | 2.2 | 1.6 | 1.1 | 22.5 | 3.9 | 10.0 | 197.5 | 30.9 | 170.6 |
| map | 2.1 | 7.8 | 7.9 | 3.7 | 8.0 | 8.4 | 28.3 | 9.4 | 17.0 | 195.3 | 66.0 | 125.1 |
| filter | 6.1 | 11.5 | 11.7 | 17.5 | 23.1 | 23.5 | 128.3 | 81.7 | 81.2 | 954.8 | 365.5 | 384.3 |
| append | 5.7 | 11.4 | 11.0 | 5.4 | 11.3 | 11.3 | 8.9 | 12.6 | 12.0 | 49.1 | 56.6 | 78.8 |
| records make | 7.0 | 10.3 | 10.7 | 25.9 | 36.8 | 38.1 | 175.8 | 95.8 | 104.8 | 1,338.5 | 629.9 | 648.3 |
| records walk | 1.3 | 1.1 | 1.1 | 3.6 | 3.0 | 1.7 | 39.0 | 16.7 | 24.9 | 376.0 | 157.9 | 361.3 |
| contains text | 2.3 | 1.0 | 1.0 | 14.5 | 3.3 | 2.6 | 86.5 | 28.6 | 27.3 | 1,383.1 | 1,629.1 | 1,687.8 |
| copy and set all | 3.2 | 9.1 | 9.7 | 6.6 | 10.5 | 9.9 | 48.9 | 16.4 | 20.0 | 403.2 | 82.7 | 170.0 |
| reverse | 2.5 | 7.8 | 7.4 | 5.3 | 8.5 | 8.8 | 40.5 | 10.6 | 16.5 | 317.9 | 58.9 | 107.3 |
| slice half | 3.2 | 10.3 | 10.2 | 3.5 | 9.2 | 9.4 | 7.9 | 12.6 | 11.2 | 35.2 | 31.2 | 28.4 |
| contains number | 1.1 | 0.9 | 0.8 | 2.6 | 1.1 | 1.5 | 36.0 | 6.1 | 11.8 | 205.2 | 52.3 | 111.4 |
| equal | 1.5 | 1.8 | 1.6 | 4.2 | 2.5 | 2.0 | 39.3 | 7.1 | 6.9 | 315.5 | 77.7 | 82.6 |
| bytes push | 3.0 | 10.8 | 10.3 | 14.7 | 17.9 | 17.6 | 129.7 | 92.1 | 65.5 | 452.4 | 431.0 | 446.8 |
| bytes walk | 1.0 | 0.9 | 0.7 | 2.1 | 1.6 | 1.2 | 22.3 | 6.1 | 8.0 | 187.1 | 53.1 | 88.3 |
| sort | 6.2 | 9.1 | 10.0 | 41.3 | 20.6 | 22.5 | 815.1 | 366.4 | 377.2 | 11,653.3 | 5,606.2 | 5,220.6 |

- qdx makes short vecs faster, because a region takes memory with an addition.
- Loops over many items take one item each time round. Rust takes 8 or more, and closing that needs the vector loops of `P14`.
- Records are blocks of their own until step 3 of `O1` puts them inside the `Vec`.

## Notes

- Static uniqueness (`compiler/ir/unique`) lowers `vec_push` in `push_loop` to amortized O(1) in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec --size 1000000 --time --pin-cpu <core>`.
