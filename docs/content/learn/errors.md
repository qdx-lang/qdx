---
title: Errors and ?
weight: 5
---

qdx has no exceptions and no `null`. A function that can fail says so in its result type, and a value that may be absent says so in its type too, so every failure is a value the caller can see.

## Results

A function that can fail returns `result[T, E]`, which is either `ok(value: ...)` with a `T` or `err(error: ...)` with an `E`.

```qdx
fn half(n: i64) -> result[i64, bytes] {
  if n % 2 == 0 { ok(value: n / 2) } else { err(error: "odd") }
}

fn main() -> i64 {
  print(half(10).show() ++ " " ++ half(7).show() ++ "\n")
}
```

```output
ok(value: 5) err(error: "odd")
```

## Passing an error on

Writing `?` after a call takes the value out of an `ok`. On an `err`, it returns that error from the function at once, so a chain of steps that can each fail reads as plain code.

```qdx
fn half(n: i64) -> result[i64, bytes] {
  if n % 2 == 0 { ok(value: n / 2) } else { err(error: "odd") }
}

fn quarter(n: i64) -> result[i64, bytes] {
  let h = half(n)?;
  half(h)
}

fn main() -> i64 {
  print(quarter(12).show() ++ " " ++ quarter(6).show() ++ "\n")
}
```

```output
ok(value: 3) err(error: "odd")
```

When the error inside `?` has a different type from the function's own, and the function's error type is a union with one case that holds it, `?` wraps the error in that case by itself. The [tour]({{< relref "/learn/tour#errors-are-values" >}}) shows a parse error wrapped this way.

## A value that may be missing

`maybe[T]` is either `found(value: ...)` or `missing()`. Searching a list gives one, and `unwrap_or` gives a fallback for the missing case.

```qdx
fn main() -> i64 {
  let big = [3, 8, 12].first_where(|n| n > 5);
  let none = [3, 4].first_where(|n| n > 5);
  print(big.show() ++ " " ++ none.show() ++ " " ++ none.unwrap_or(0).to_text() ++ "\n")
}
```

```output
found(value: 8) missing() 0
```

`?` works on a `maybe` too, returning `missing()` from the function. Inside a function that returns a `result`, `.ok_or(error)` turns the `maybe` into a `result` first.

## When main fails

`main` can return `result[i64, E]`. An `ok` gives the exit status, and an `err` writes `error: ` and the shown error to standard error, then exits with status 1.

```qdx
fn half(n: i64) -> result[i64, bytes] {
  if n % 2 == 0 { ok(value: n / 2) } else { err(error: "odd") }
}

fn main() -> result[i64, bytes] {
  let n = half(7)?;
  ok(value: n)
}
```

```stops
error: "odd"
```

`panic("message")` stops the program for a mistake that should never happen, as opposed to a failure the caller can handle. [Errors and `?`]({{< relref "/language/records#errors-and-" >}}) in the reference has the full rules.
