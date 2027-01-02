---
title: Testing, benchmarking and fuzzing
weight: 8
---

What `std/test` gives to tests, benchmarks and fuzzers.

## Testing

In `std/test/report/`, the trait `Report`, `ReportFile`, the `Difference` and `Outcome` unions, and the claim helpers build test failure reports without IO. Every integer and float type, `bool`, `bytes`, `string`, `char`, `List[T]`, `Vec[T]`, `Simd` and `Function` has an `impl` of `Report`. A record or union that a test compares lists what the report needs, as in `#[derive(Equal, Show, Report)]`.

| Function | Result | Meaning |
| --- | --- | --- |
| `claim_differs(part: string, left: T, right: T)` | `Outcome` | Failure report for a comparison that did not hold, showing flat values in full and finding the first difference (with `left.txt` and `right.txt`) for larger values. |
| `claim_untrue(part: string, returned: bool)` | `Outcome` | Failure report for a call claim that returned `false` (or `true` after `not`). |
| `no_stop(returned: T)` | `Outcome` | Failure report for a `stops` test whose body returned instead of stopping (with `returned.txt` when non-flat). |

In `std/src/test/run/run.qdx` (re-exported from `std/src/test/test.qdx` as `run_tests@std/test`), `TestCase`, `listing_line@std/test/run`, `listing_text@std/test/run`, `failure_report@std/test/run`, `find_test@std/test/run`, `run_named_test@std/test/run`, `run_test_cases@std/test/run` and `run_tests@std/test` (over the compiler's `program_tests()`) list and run tests and write their report files through `std/os`.

## Benchmarking

In `std/test/bench/`, used by benchmark programs run with [`qdx bench`]({{< relref "/reference/commands#run-benchmarks" >}}).

```text
record BenchSnap { insns: i64, push_pop: i64, mem: i64, branch: i64, call: i64, div: i64, rep: i64, heap: i64 }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `chosen_size@std/test/bench(sizes: &[i64])` | `i64` | Returns the size requested by `qdx bench`, or the first item of `sizes` when the program is run on its own. Uses `io`. |
| `measure@std/test/bench[T](label: string, unit: string, scale: i64, f: fn() -> T)` | `T` | Runs `f` through `opaque`, measures its instruction counts and heap use (or wall-clock samples under `--time`) and returns `f`'s result. Uses `io`. |
| `verify@std/test/bench(right: bool)` | `i64` | Returns 0 when `right` is true, and stops the program with `the benchmark's result is wrong` otherwise. |
| `pattern_bytes@std/test/bench(n: i64)` | `bytes` | Deterministic `n`-byte input buffer for benchmarks. |
| `random_i64_vec@std/test/bench(n: i64, seed: i64)` | `Vec[i64]` | Deterministic `Vec[i64]` of `n` pseudo-random numbers from `seed`. |
| `random_i64_list@std/test/bench(n: i64, seed: i64)` | `List[i64]` | Deterministic `List[i64]` of `n` pseudo-random numbers from `seed`. |

## Fuzzing

In `std/test/fuzz/`. A fuzzer makes inputs at random and checks that something holds for each of them. It is an ordinary program, run with `qdx run`.

```qdx
fn numbers(random: &mut Random@std/test/fuzz) -> Vec[i64] {
  random.vec_of(20, |r| r.number(-1000, 1000))
}

fn main() -> i64 {
  fuzz@std/test/fuzz("sort keeps every item", 1000, numbers, |items| items.sort().len() == items.len())
}
```

```output
sort keeps every item held for 1000 tries from seed 1
```

| Function | Result | Meaning |
| --- | --- | --- |
| `fuzz@std/test/fuzz[T: Show](name: string, tries: i64, make: fn(&mut Random) -> T, holds: fn(T) -> bool)` | `i64` | Makes `tries` inputs with `make` and gives each to `holds`. Returns 0 when it is `true` for all, and 1 after reporting a failure. Uses `io` and `arguments`. |
| `random.number(low, high)` | `i64` | A number from `low` to `high`, both included. |
| `random.chance(part, whole)` | `bool` | `true` in `part` of `whole` cases. |
| `random.one_of(items: &Vec[T])` | `&T` | One of the items, borrowed from `items`. |
| `random.vec_of(most, make)` | `Vec[T]` | At most `most` items, each from `make`. |
| `random.place()` and `random.piece_from(start)` | `i64` and `()` | Say that the choices since `start` belong together, as one statement of a program does, so shrinking can leave them out at once. `vec_of` does this for each item. |
| `random.choice(most: u64)` | `u64` | A number from 0 to `most`, which the functions above are built on. |

A failure is shrunk to the simplest input that still fails, and is reported on standard error.

```text
no number is above 900 failed at try 4 of seed 1, and its input is now made simpler
no number is above 900
  input: Vec[901]
  the check is false, found by try 4 of seed 1
  repeat it with --repeat 1,901,0 "no number is above 900"
```

- **Seeds.** The same seed gives the same inputs on every computer and OS. A program uses seed 1 unless it is given another, as in `qdx run fuzz/sort -- --seed 7`. `--tries` changes how many inputs are made.
- **What fails.** A check that is `false`, one that stops the program, and one that runs for more than 10 seconds. The tries run in a process of their own, so a check that stops does not end the fuzzer. That process writes nothing to standard output.
- **Shrinking.** `Random` keeps every number it gave. Shrinking takes numbers out or makes them smaller, and calls `make` again with what is left, so an input is always one that `make` can give. A smaller number is simpler, so write the simplest option first in `one_of`. `number` counts away from the end of its range nearest to 0, and `chance` is simplest when `false`.
- **Every core is used** once something has failed. The simplest input is the same however many there are, since the first failure in a fixed order is taken.
- **`make` depends only on `random`.** An input that also depends on a clock or a file could not be made again.
- **Several fuzzers** can stand in one `main`, whose result is then the sum of theirs. `--repeat <choices> <name>` repeats one of them.
