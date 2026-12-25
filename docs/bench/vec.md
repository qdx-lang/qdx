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
| make push | 2.8 | 12.2 | 12.0 | 18.3 | 36.3 | 35.3 | 78.8 | 82.5 | 70.7 | 427.2 | 423.4 | 439.9 |
| make sized | 1.9 | 10.2 | 10.3 | 4.0 | 12.5 | 10.6 | 38.9 | 44.3 | 39.6 | 367.0 | 400.6 | 370.4 |
| walk | 1.4 | 0.8 | 0.7 | 2.4 | 1.5 | 1.1 | 5.5 | 4.2 | 9.8 | 33.4 | 29.2 | 162.8 |
| fold | 1.4 | 0.5 | 0.6 | 2.5 | 1.1 | 1.0 | 5.6 | 3.9 | 9.2 | 30.9 | 28.8 | 164.9 |
| map | 2.6 | 7.5 | 7.1 | 3.3 | 8.0 | 7.5 | 8.4 | 16.5 | 15.9 | 86.1 | 85.0 | 111.6 |
| filter | 4.9 | 11.3 | 10.9 | 14.7 | 24.8 | 22.7 | 103.2 | 109.7 | 85.1 | 615.6 | 412.8 | 395.6 |
| append | 4.6 | 10.8 | 10.7 | 4.7 | 10.9 | 11.0 | 9.1 | 12.2 | 12.5 | 49.4 | 55.2 | 51.6 |
| records make | 4.7 | 9.8 | 10.7 | 26.2 | 34.6 | 36.7 | 166.7 | 101.3 | 102.5 | 1,270.9 | 601.0 | 594.8 |
| records walk | 1.2 | 1.2 | 1.0 | 3.3 | 2.7 | 1.7 | 37.2 | 16.5 | 23.4 | 362.0 | 153.8 | 348.7 |
| contains text | 2.1 | 1.0 | 0.9 | 13.4 | 2.4 | 3.0 | 71.5 | 29.4 | 25.1 | 1,200.3 | 1,483.9 | 1,372.0 |
| copy and set all | 3.5 | 9.2 | 8.7 | 6.5 | 10.5 | 8.7 | 14.0 | 22.4 | 22.9 | 87.6 | 117.4 | 164.3 |
| reverse | 2.5 | 8.3 | 7.1 | 5.9 | 9.7 | 7.4 | 39.6 | 13.8 | 19.0 | 314.0 | 89.3 | 109.3 |
| slice half | 3.1 | 8.8 | 8.9 | 3.1 | 8.5 | 8.6 | 6.0 | 9.9 | 9.9 | 26.6 | 37.7 | 36.5 |
| contains number | 1.7 | 0.9 | 0.8 | 2.5 | 1.3 | 1.4 | 5.7 | 5.2 | 10.5 | 50.5 | 53.4 | 105.7 |
| equal | 2.0 | 1.4 | 1.4 | 2.8 | 1.9 | 1.9 | 10.0 | 7.4 | 6.3 | 54.3 | 63.6 | 66.1 |
| bytes push | 3.0 | 10.6 | 10.5 | 12.5 | 17.8 | 17.1 | 113.1 | 61.4 | 65.2 | 432.4 | 408.1 | 423.7 |
| bytes walk | 1.4 | 1.0 | 0.7 | 2.5 | 1.6 | 1.2 | 6.6 | 5.3 | 7.6 | 59.1 | 44.5 | 87.2 |
| sort random | 2.0 | 9.9 | 9.1 | 42.2 | 18.4 | 19.3 | 787.2 | 357.7 | 314.8 | 10,038.2 | 5,164.7 | 5,119.3 |
| sort sorted | 2.0 | 9.8 | 9.8 | 5.7 | 10.6 | 11.4 | 46.3 | 40.7 | 46.0 | 488.9 | 262.5 | 230.2 |
| sort repeated | 1.9 | 9.6 | 9.8 | 42.2 | 17.1 | 18.2 | 547.5 | 321.2 | 335.4 | 5,550.9 | 1,604.1 | 1,811.8 |

- qdx makes short vecs faster, because a region takes memory with an addition.
- Loops over whole numbers take up to 128 bytes each time round (`compiler/ir/wide`). Loops that count down still take one item each time.
- Records are blocks of their own until step 3 of `O1` puts them inside the `Vec`.

## Notes

- Static uniqueness (`compiler/ir/unique`) lowers `vec_push` in `push_loop` to amortized O(1) in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec --size 1000000 --time --pin-cpu <core>`.
