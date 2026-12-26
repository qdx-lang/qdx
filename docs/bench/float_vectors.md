# Float vectors

- **Source:** [`bench/float_vectors`](../../bench/float_vectors/float_vectors.qdx)
- **Run:** `bootstrap/qdx bench bench/float_vectors` (deterministic) / `bootstrap/qdx bench bench/float_vectors --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 26 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `float_vectors/f32x8_dot/1000` | 16,029 | 16.0/op | 1,002 | 2,005 | 0 | 0 B |
| `float_vectors/f64x4_axpy/1000` | 416,713 | 26.0/op | 32,105 | 48,089 | 17 | 31.3 KB |
| `float_vectors/f64x4_poly/1000` | 17,569 | 17.6/op | 649 | 1,143 | 134 | 1.1 KB |
| `float_vectors/f32x8_dot/10000` | 160,029 | 16.0/op | 10,002 | 20,005 | 0 | 0 B |
| `float_vectors/f64x4_axpy/10000` | 4,160,713 | 26.0/op | 320,105 | 480,089 | 17 | 312.5 KB |
| `float_vectors/f64x4_poly/10000` | 152,569 | 15.3/op | 649 | 10,143 | 134 | 1.1 KB |

## Wall-clock (`--time`, per machine)

| Machine | Benchmark | Median | IQR | Throughput |
| --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `float_vectors/f32x8_dot/1000` | 804 ns | 20 ns | 1,243.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `float_vectors/f64x4_axpy/1000` | 15.5 us | 322 ns | 1,033.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `float_vectors/f64x4_poly/1000` | 1.9 us | 9 ns | 527.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `float_vectors/f32x8_dot/10000` | 8.1 us | 310 ns | 1,238.5 Mops/s |
| Intel Core i7-14650HX (WSL2) | `float_vectors/f64x4_axpy/10000` | 155.1 us | 7.1 us | 1,031.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `float_vectors/f64x4_poly/10000` | 8.6 us | 176 ns | 1,158.7 Mops/s |

## Against C

Measured on 23 December 2026 in instructions for each vector, against the same loops written with AVX2 and FMA intrinsics in C and built by gcc 13 with `-O2 -mavx2 -mfma -ffp-contract=off`, counted by callgrind.

| Loop | qdx | gcc |
| --- | --- | --- |
| `f32x8` dot product with `float_mul_add` | 16 | 5 |
| `f64x4` axpy, updating a `Vec` in place | 27, 2 of them its copy | 6 |
| `f64x4` polynomial of degree 3 in registers | 15.3 | 10 |

## Notes

- The vector instructions are the same as gcc's. What is left is general code. Each `at(i)` computes its address with four instructions where gcc folds the index into the load, a `Vec` whose length the loop does not test is checked on every read, and a loop that counts down tests its counter again after subtracting. gcc also keeps the polynomial's constants in registers across the loop, where qdx loads each one in every round. Those belong to `B2` and `P10` in `docs/design/`.
