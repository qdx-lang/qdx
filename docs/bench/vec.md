# Vec

- **Source:** [`benches/vec.qdx`](../../benches/vec.qdx)
- **Run:** `bootstrap/qdx bench benches/vec.qdx` (deterministic) / `bootstrap/qdx bench benches/vec.qdx --time` (wall-clock)

## Deterministic (machine-independent)

Updated in place on every change (`1163792`).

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
| `5f8546d` | Safe-copy baseline ($O(N^2)$ `push`) | 16,088/op (`N = 4,000`) | 82.4 MB |
| `26d0f3a` | Static uniqueness in-place updates (`V1`, `unique.qdx`) | 34.9/op (`push`, `N = 1,000`) | 16.2 KB |
| `fd55ff1` | `qdx bench` (`B1`, `measure`-only) | 24.0/op (`sum`) | 0 B |
| `1d8f300` | `P10a`: register `vec_at` + bounds-check elim + `len` LICM + SIB | 7.0/op (`sum`, `-70.8%`) | 0 B |
| `2fb7ec2` | `P10c`: intra-function ephemeral union unboxing (`unions.qdx`) | 36.0/op (`pop`, `-40.0%`) | 0 B/pop |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `1163792` | `vec/push/1000` | 6.8 us | 184 ns | 146.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `vec/sum/1000` | 192 ns | 4 ns | 5,208.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `vec/pop/1000` | 3.8 us | 74 ns | 263.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `vec/push/10000` | 54.8 us | 913 ns | 182.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `vec/sum/10000` | 1.9 us | 39 ns | 5,387.9 Mops/s |
| Intel Core i7-14650HX (WSL2) | `1163792` | `vec/pop/10000` | 37.7 us | 1.2 us | 265.6 Mops/s |

## Notes

- Static uniqueness (`compiler/ir/unique.qdx`) lowers `vec_pushed` in `push_loop` to amortized $O(1)$ in-place growth (2× doubling) and `sum_vec` to `0 B` heap.
- Run larger sizes on demand with `bootstrap/qdx bench benches/vec.qdx --size 1000000 --time`.
