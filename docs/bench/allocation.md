# Allocation

- **Source:** [`benches/allocation`](../../benches/allocation/allocation.qdx)
- **Run:** `bootstrap/qdx bench benches/allocation` (deterministic) / `bootstrap/qdx bench benches/allocation --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `7adc22c`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `allocation/1000000` | 4,000,015 | 4.0/op | 1 | 1,000,004 | 0 | 0 B |

## History (machine-independent)

| Commit | Change | Metric | Heap |
| --- | --- | --- | ---: |
| `a1fb9f8` | Baseline (region-isolated `--time` harness) | 7.0/op | 0 B |
| `7adc22c` | Loop turned around, unread fields no longer keep `self` alive (`P10f`) | 4.0/op | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `a1fb9f8` | `allocation/1000000` | 198.7 us | 22.7 us | 5,033.5 Mops/s |

## Cross-language

`4732f69c` · `n = 2,000,000,000` · i7-14650HX (WSL2, pinned core 0) · `rustc 1.99.1 -C opt-level=3` · `gcc 13.3.0 -O3` · x86-64 GAS (1 warm-up + 3 interleaved, median)

| Metric | qdx | Rust | C | Asm |
| --- | ---: | ---: | ---: | ---: |
| **Median** | **382.5 ms** | 1.0 ms | 384.1 ms | 378.7 ms |
| **vs C** | **1.00x** | 0.003x | 1.00x | 0.99x |
| **vs Rust** | **368x** | 1.00x | 369x | 364x |
| **Peak RSS** | 12 MB | 12 MB | 12 MB | 12 MB |

## Notes

- Constructs 8-field `cell` records in a tail-recursive loop and sums `c.a`. Record unboxing keeps all fields in registers with `0 B` heap allocation, matching `gcc -O3` and hand-written x86-64 assembly (`~1.00x`).
- **Rust O(1) collapse:** LLVM recognizes the loop as an arithmetic progression and folds it to `n * (n + 1) / 2`, so the `1.0 ms` Rust result is process startup overhead rather than loop execution.