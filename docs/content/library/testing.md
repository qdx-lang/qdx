---
title: Testing and benchmarking
weight: 6
---

## Testing

In `std/test/report/`, the trait `Report`, `ReportFile`, the `Difference` and `Outcome` unions, and the claim helpers build test failure reports without IO. Every integer and float type, `bool`, `bytes`, `string`, `char`, `List[T]`, `Vec[T]`, `Simd` and `Function` has an `impl` of `Report`. A record or union that a test compares lists what the report needs, as in `#[derive(Equal, Show, Report)]`.

| Function | Result | Meaning |
| --- | --- | --- |
| `claim_differs(part: string, left: T, right: T)` | `Outcome` | Failure report for a comparison that did not hold, showing flat values in full and finding the first difference (with `left.txt` and `right.txt`) for larger values. |
| `claim_untrue(part: string, returned: bool)` | `Outcome` | Failure report for a call claim that returned `false` (or `true` after `not`). |
| `no_stop(returned: T)` | `Outcome` | Failure report for a `stops` test whose body returned instead of stopping (with `returned.txt` when non-flat). |

In `std/test/run/run.qdx` (re-exported from `std/test/test.qdx` as `run_tests@std/test`), `TestCase`, `listing_line@std/test/run`, `listing_text@std/test/run`, `failure_report@std/test/run`, `find_test@std/test/run`, `run_named_test@std/test/run`, `run_test_cases@std/test/run` and `run_tests@std/test` (over the compiler's `program_tests()`) list and run tests and write their report files through `std/os`.

## Benchmarking

In `std/test/bench/`, used by benchmark programs run with [`qdx bench`]({{< relref "/tools/commands#run-benchmarks" >}}).

```text
record BenchSnap { insns: i64, push_pop: i64, mem: i64, branch: i64, call: i64, div: i64, rep: i64, heap: i64 }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `chosen_size@std/test/bench(sizes: List[i64])` | `i64` | Returns the size requested by `qdx bench`, or the first item of `sizes` when the program is run on its own. Uses `io`. |
| `measure@std/test/bench[T](label: string, unit: string, scale: i64, f: fn() -> T)` | `T` | Runs `f` through `opaque`, measures its instruction counts and heap use (or wall-clock samples under `--time`) and returns `f`'s result. Uses `io`. |
| `verify@std/test/bench(right: bool)` | `i64` | Returns 0 when `right` is true, and stops the program with `the benchmark's result is wrong` otherwise. |
| `pattern_bytes@std/test/bench(n: i64)` | `bytes` | Deterministic `n`-byte input buffer for benchmarks. |
| `random_i64_vec@std/test/bench(n: i64, seed: i64)` | `Vec[i64]` | Deterministic `Vec[i64]` of `n` pseudo-random numbers from `seed`. |
| `random_i64_list@std/test/bench(n: i64, seed: i64)` | `List[i64]` | Deterministic `List[i64]` of `n` pseudo-random numbers from `seed`. |
