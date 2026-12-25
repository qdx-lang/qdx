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
| make push | 3.0 | 12.2 | 12.0 | 17.6 | 36.0 | 34.9 | 68.6 | 77.2 | 74.3 | 446.6 | 418.2 | 417.7 |
| make sized | 1.9 | 10.6 | 11.0 | 3.8 | 11.7 | 11.1 | 42.0 | 43.9 | 40.2 | 395.1 | 386.1 | 365.7 |
| walk | 1.4 | 0.7 | 0.7 | 2.1 | 1.4 | 1.2 | 6.7 | 4.6 | 10.1 | 42.0 | 27.0 | 169.6 |
| fold | 1.3 | 0.6 | 0.6 | 2.2 | 1.1 | 0.9 | 7.1 | 3.3 | 10.5 | 36.1 | 33.9 | 181.1 |
| map | 2.4 | 7.7 | 7.3 | 6.3 | 8.0 | 7.5 | 8.7 | 16.2 | 16.9 | 78.0 | 80.7 | 116.7 |
| filter | 4.8 | 11.7 | 11.4 | 15.6 | 26.2 | 23.3 | 120.4 | 114.8 | 85.8 | 706.9 | 424.5 | 396.8 |
| append | 4.8 | 11.3 | 11.1 | 4.9 | 11.3 | 11.4 | 10.8 | 14.0 | 16.2 | 49.9 | 56.7 | 55.8 |
| records make | 4.5 | 10.2 | 10.7 | 25.8 | 36.1 | 38.5 | 184.6 | 102.6 | 113.0 | 1,488.2 | 614.0 | 623.2 |
| records walk | 1.2 | 1.0 | 1.1 | 3.4 | 2.8 | 1.7 | 39.7 | 18.3 | 24.1 | 370.3 | 158.2 | 366.4 |
| contains text | 1.9 | 1.1 | 0.9 | 14.1 | 3.3 | 2.0 | 69.3 | 33.0 | 25.2 | 1,314.3 | 1,498.2 | 1,371.9 |
| copy and set all | 3.7 | 9.5 | 8.8 | 7.2 | 10.7 | 8.9 | 15.1 | 23.7 | 22.6 | 105.8 | 126.1 | 156.2 |
| reverse | 2.5 | 8.5 | 7.2 | 5.5 | 9.9 | 7.5 | 40.9 | 15.2 | 17.0 | 298.8 | 83.3 | 111.8 |
| slice half | 3.1 | 9.0 | 9.0 | 3.3 | 8.6 | 8.3 | 7.4 | 9.4 | 9.4 | 32.6 | 35.6 | 36.5 |
| contains number | 1.6 | 0.9 | 0.8 | 3.1 | 1.2 | 1.5 | 10.6 | 5.1 | 10.6 | 73.7 | 47.9 | 114.7 |
| equal | 2.0 | 1.4 | 1.2 | 8.8 | 1.8 | 1.8 | 10.6 | 7.3 | 7.9 | 69.8 | 69.8 | 71.4 |
| bytes push | 3.1 | 10.7 | 10.7 | 16.4 | 17.6 | 17.1 | 101.4 | 64.3 | 65.3 | 453.0 | 416.5 | 402.4 |
| bytes walk | 0.9 | 1.0 | 0.8 | 2.0 | 1.7 | 1.3 | 22.3 | 5.1 | 8.3 | 191.4 | 49.3 | 86.9 |
| sort random | 1.9 | 9.7 | 9.1 | 42.1 | 20.3 | 19.8 | 789.9 | 360.9 | 324.4 | 10,456.4 | 5,363.4 | 5,372.2 |
| sort sorted | 2.0 | 9.6 | 10.2 | 6.9 | 11.1 | 11.3 | 41.2 | 41.4 | 42.1 | 516.8 | 249.1 | 241.3 |
| sort repeated | 1.9 | 8.9 | 10.1 | 41.5 | 18.1 | 19.5 | 552.1 | 333.8 | 345.6 | 5,787.9 | 1,683.1 | 1,863.2 |

- qdx makes short vecs faster, because a region takes memory with an addition.
- Loops over whole numbers take up to 128 bytes each time round (`compiler/ir/wide`). Loops that count down, and that add items of one size to a total of another, still take one item each time.
- Records are blocks of their own until step 3 of `O1` puts them inside the `Vec`.

## Notes

- Static uniqueness (`compiler/ir/unique`) lowers `vec_push` in `push_loop` to amortized O(1) in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec --size 1000000 --time --pin-cpu <core>`.
