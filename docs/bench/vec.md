# Vec

- **Source:** [`benches/vec.qdx`](../../benches/vec.qdx)
- **Run:** `bootstrap/qdx bench benches/vec.qdx` (deterministic) / `bootstrap/qdx bench benches/vec.qdx --time` (wall-clock)

## Deterministic (machine-independent)

Updated in place on every change (`P10c`).

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `vec/push/1000` | 34,890 | 34.9/op | 11,045 | 3,063 | 12 | 16.2 KB |
| `vec/sum/1000` | 7,023 | 7.0/op | 1,006 | 2,002 | 1 | 0 B |
| `vec/pop/1000` | 36,068 | 36.1/op | 9,012 | 5,005 | 3 | 7.8 KB |
| `vec/push/10000` | 392,066 | 39.2/op | 110,061 | 30,091 | 16 | 256.2 KB |
| `vec/sum/10000` | 70,023 | 7.0/op | 10,006 | 20,002 | 1 | 0 B |
| `vec/pop/10000` | 360,068 | 36.0/op | 90,012 | 50,005 | 3 | 78.1 KB |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | ---: | ---: |
| `5f8546d` | Safe-copy baseline ($O(N^2)$ `push`) | 16,088/op (`N = 4,000`) | 82.4 MB |
| `26d0f3a` | Static uniqueness in-place updates (`V1`, `unique.qdx`) | 34.9/op (`push`, `N = 1,000`) | 16.2 KB |
| `fd55ff1` | `qdx bench` (`B1`, `measure`-only) | 24.0/op (`sum`) | 0 B |
| `1d8f300` | `P10a`: register `vec_at` + bounds-check elim + `len` LICM + SIB | 7.0/op (`sum`, `-70.8%`) | 0 B |
| `P10c` | Intra-function ephemeral union unboxing (`unions.qdx`) | 36.0/op (`pop`, `-40.0%`) | 0 B/pop |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `P10c` | `vec/push/1000` | 7.1 us | 562 ns | 140.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `P10c` | `vec/sum/1000` | 207 ns | 3 ns | 4,830.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `P10c` | `vec/pop/1000` | 4.0 us | 90 ns | 250.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `P10c` | `vec/push/10000` | 57.2 us | 1.5 us | 174.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `P10c` | `vec/sum/10000` | 1.9 us | 40 ns | 5,216.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `P10c` | `vec/pop/10000` | 39.3 us | 1.2 us | 254.2 Mops/s |

## Notes

- Static uniqueness (`compiler/ir/unique.qdx`) lowers `vec_pushed` in `push_loop` to amortized $O(1)$ in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec.qdx --size 1000000 --time`.
