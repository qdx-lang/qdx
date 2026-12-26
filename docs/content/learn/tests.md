---
title: Tests
weight: 6
---

A test sits right under the function it checks. qdx has no comments, so a function's tests are also the description of what it does, and moving or deleting the function takes its tests along.

## Writing a test

A test has a name that states one rule, and a claim that must be true. The compiler checks every test each time it compiles the program, and never puts one in the executable.

```qdx
fn clamped(n: i64, low: i64, high: i64) -> i64 {
  if n < low { low } else if n > high { high } else { n }
}
test below_the_range_gives_the_low_end { clamped(-5, 0, 10) == 0 }
test above_the_range_gives_the_high_end { clamped(99, 0, 10) == 10 }
test inside_the_range_is_unchanged { clamped(4, 0, 10) == 4 }

fn main() -> i64 {
  print("{}", clamped(12, 0, 10))
}
```

```output
10
```

Put the program in `clamp.qdx` and run its tests with `bootstrap/qdx test clamp.qdx`, which runs each test in a process of its own and prints how many passed. A failing test is reported with the values its claim compared.

## One rule to a test

A claim is comparisons, calls, names and fields joined with `and`. It cannot use `or`, `if` or `match`, so each case gets a test and a name of its own.

```qdx
fn clamped(n: i64, low: i64, high: i64) -> i64 {
  if n < low { low } else if n > high { high } else { n }
}
test stays_in_range { clamped(-5, 0, 10) == 0 or clamped(99, 0, 10) == 10 }

fn main() -> i64 { 0 }
```

```error
4:47: error: 'or' cannot join the parts of a claim. Write one test for each case
```

A test must call the function it sits under and use the result, so a test that checks only the language or the library is refused.

## Tests that expect a stop

A test can check that its function stops the program. It writes `stops` and the message the program would write.

```qdx
fn checked(points: i64) -> i64 {
  if points < 0 { panic("negative score") } else { points }
}
test negative_points_stop stops "negative score" { checked(-1) }
test other_points_pass_through { checked(5) == 5 }

fn main() -> i64 { print("{}", checked(5)) }
```

```output
5
```

## Tests cannot reach the machine

A test gets no capabilities, so it cannot print, read a file or read the command line. Its result depends only on its code, which is why `qdx test` can keep a passing result and skip the test until that code changes. [Capabilities]({{< relref "/learn/capabilities" >}}) explains what a capability is, and [Tests]({{< relref "/language/tests" >}}) in the reference has every rule.
