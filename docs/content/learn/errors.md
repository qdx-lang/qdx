---
title: Errors and ?
weight: 5
---

qdx has no exceptions and no `null`. A function that can fail says so in its result type, and a value that may be absent says so in its type too, so every failure is a value the caller can see.

## Results

A function that can fail returns `Result[T, E]`, which is either `Ok(value: ...)` with a `T` or `Err(error: ...)` with an `E`.

```qdx
fn half(n: i64) -> Result[i64, string] {
  if n % 2 == 0 { Ok(value: n / 2) } else { Err(error: "odd") }
}

fn main() -> i64 {
  print("{} {}", half(10).show(), half(7).show())
}
```

```output
Ok(value: 5) Err(error: "odd")
```

## Passing an error on

Writing `?` after a call takes the value out of an `Ok`. On an `Err`, it returns that error from the function at once, so a chain of steps that can each fail reads as plain code.

```qdx
fn half(n: i64) -> Result[i64, string] {
  if n % 2 == 0 { Ok(value: n / 2) } else { Err(error: "odd") }
}

fn quarter(n: i64) -> Result[i64, string] {
  let h = half(n)?;
  half(h)
}

fn main() -> i64 {
  print("{} {}", quarter(12).show(), quarter(6).show())
}
```

```output
Ok(value: 3) Err(error: "odd")
```

When the error inside `?` has a different type from the function's own, and the function's error type is a union with one case that holds it, `?` wraps the error in that case by itself. The [tour]({{< relref "/learn/tour#errors-are-values" >}}) shows a parse error wrapped this way.

## A value that may be missing

`Option[T]` is either `Some(value: ...)` or `None()`. Searching a list gives one, and `unwrap_or` gives a fallback for the missing case.

```qdx
fn main() -> i64 {
  let big = [3, 8, 12].first_where(|n| n > 5);
  let none = [3, 4].first_where(|n| n > 5);
  print("{} {} {}", big.show(), none.show(), none.unwrap_or(0))
}
```

```output
Some(value: 8) None() 0
```

`?` works on an `Option` too, returning `None()` from the function. Inside a function that returns a `Result`, `.ok_or(error)` turns the `Option` into a `Result` first.

## When main fails

`main` can return `Result[i64, E]`. An `Ok` gives the exit status, and an `Err` writes `error: ` and the shown error to standard error, then exits with status 1.

```qdx
fn half(n: i64) -> Result[i64, string] {
  if n % 2 == 0 { Ok(value: n / 2) } else { Err(error: "odd") }
}

fn main() -> Result[i64, string] {
  let n = half(7)?;
  Ok(value: n)
}
```

```stops
error: "odd"
```

`panic("message")` stops the program for a mistake that should never happen, as opposed to a failure the caller can handle. [Errors and `?`]({{< relref "/language/records#errors-and-" >}}) in the reference has the full rules.
