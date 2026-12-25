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
| make push | 2.9 | 12.7 | 12.9 | 19.7 | 38.1 | 37.9 | 72.9 | 85.2 | 101.3 | 465.4 | 412.2 | 488.1 |
| make sized | 2.2 | 11.9 | 11.1 | 4.2 | 12.1 | 12.4 | 38.3 | 42.3 | 42.4 | 381.0 | 387.3 | 380.4 |
| walk | 1.4 | 0.8 | 0.7 | 2.6 | 1.6 | 1.2 | 6.1 | 3.8 | 9.1 | 33.5 | 29.8 | 179.7 |
| fold | 1.4 | 0.6 | 0.6 | 2.5 | 1.3 | 1.1 | 6.9 | 2.7 | 7.9 | 34.2 | 28.8 | 177.0 |
| map | 2.8 | 7.8 | 7.2 | 3.5 | 8.2 | 8.0 | 8.6 | 16.6 | 17.0 | 81.1 | 84.9 | 110.9 |
| filter every other | 2.5 | 12.1 | 11.7 | 5.7 | 23.5 | 23.6 | 49.1 | 84.8 | 84.3 | 391.8 | 406.3 | 406.9 |
| filter random | 3.4 | 7.0 | 6.3 | 7.9 | 24.7 | 24.7 | 46.9 | 103.2 | 100.5 | 394.6 | 688.2 | 716.1 |
| filter few | 2.6 | 2.4 | 2.3 | 7.3 | 5.1 | 5.0 | 48.1 | 35.8 | 34.4 | 390.3 | 321.2 | 340.9 |
| append | 4.7 | 11.5 | 11.9 | 5.5 | 11.7 | 11.6 | 11.9 | 14.0 | 12.7 | 48.3 | 67.8 | 59.8 |
| records make | 5.0 | 10.4 | 11.4 | 28.3 | 35.5 | 38.0 | 174.4 | 101.7 | 104.2 | 1,538.5 | 652.2 | 639.9 |
| records walk | 1.3 | 1.1 | 1.1 | 3.6 | 2.9 | 2.0 | 40.7 | 19.2 | 25.3 | 387.6 | 176.7 | 359.0 |
| contains text | 1.6 | 0.9 | 0.9 | 11.5 | 2.9 | 3.4 | 46.1 | 28.7 | 27.1 | 1,673.6 | 1,696.0 | 1,486.0 |
| copy and set all | 3.8 | 10.1 | 10.0 | 7.0 | 11.3 | 10.4 | 15.6 | 25.8 | 21.7 | 93.1 | 132.2 | 150.3 |
| reverse | 2.6 | 7.8 | 7.9 | 6.3 | 8.7 | 7.9 | 44.5 | 17.2 | 16.3 | 321.0 | 87.0 | 118.5 |
| slice half | 3.2 | 9.8 | 10.1 | 3.4 | 8.9 | 9.6 | 6.9 | 10.3 | 11.4 | 26.5 | 61.3 | 39.5 |
| contains number | 1.9 | 0.9 | 0.7 | 2.7 | 1.3 | 1.5 | 6.6 | 5.5 | 10.8 | 53.4 | 50.7 | 115.4 |
| equal | 2.0 | 1.3 | 1.4 | 2.9 | 1.8 | 1.9 | 10.7 | 8.0 | 7.9 | 59.3 | 77.9 | 66.4 |
| bytes push | 3.2 | 11.4 | 10.6 | 15.4 | 18.3 | 19.0 | 119.1 | 71.7 | 71.8 | 486.1 | 487.0 | 460.9 |
| bytes walk | 1.4 | 1.4 | 1.0 | 2.6 | 2.3 | 1.6 | 7.1 | 5.9 | 10.5 | 57.9 | 55.4 | 95.2 |
| sort random | 2.3 | 9.5 | 9.6 | 44.5 | 22.9 | 23.6 | 815.3 | 392.2 | 335.5 | 10,998.0 | 5,445.0 | 5,531.1 |
| sort sorted | 2.1 | 9.6 | 9.1 | 6.5 | 10.3 | 11.8 | 48.7 | 46.8 | 46.1 | 482.8 | 285.0 | 273.3 |
| sort repeated | 2.0 | 9.3 | 10.1 | 43.0 | 23.9 | 23.4 | 601.0 | 345.2 | 378.3 | 5,995.5 | 1,870.5 | 1,973.8 |

- qdx makes short vecs faster, because a region takes memory with an addition.
- Loops over whole numbers take up to 128 bytes each time round (`compiler/ir/wide`). Loops that count down still take one item each time.
- Records are blocks of their own until step 3 of `O1` puts them inside the `Vec`.

## Notes

- Static uniqueness (`compiler/ir/unique`) lowers `vec_push` in `push_loop` to amortized O(1) in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec --size 1000000 --time --pin-cpu <core>`.
