---
title: Values and functions
weight: 3
---

This chapter covers what every qdx program is made of. It introduces values and their names, types, functions, choices and repetition. Each program here is complete, so you can put one in a file and run it with `bootstrap/qdx run`.

## Values and names

A value never changes once it is made. `let` gives a value a name for the rest of its block, and a later `let` can give the same name to a new value, which hides the old one.

```qdx
fn main() -> i64 {
  let price = 40;
  let price = price + 2;
  print("{}", price)
}
```

```output
42
```

`print` writes a line to standard output, with each value in the place of a `{}`. Text is a `string`, `++` joins two of them, and `format("{} of {}", 2, 5)` gives the text `print` would write.

When a name really has to change, as a counter does, `let mut` declares it and `=` gives it a new value. The change stays inside the function, since nothing outside it can see a `let mut`. A plain `let` refuses `=`, and the message says what to write instead. [`let mut`]({{< relref "/language/functions#let-mut" >}}) has the full rules.

```qdx
fn main() -> i64 {
  let count = 1;
  count = 2;
  count
}
```

```error
3:3: error: cannot assign to immutable binding 'count'. Declare it with 'let mut'
```

## Types

Every value has a type, and nothing turns into another type by itself. The everyday types are `i64` for whole numbers, `bool` for `true` and `false`, and `string` for text. Smaller integers such as `u8` exist too, so the compiler refuses a `u8` where an `i64` is expected.

```qdx
fn main() -> i64 {
  let small: u8 = 200;
  let big: i64 = small;
  big
}
```

```error
3:18: error: value of 'big' must be i64 but is u8
```

A conversion is a call with the name of the type it makes.

```qdx
fn main() -> i64 {
  let small: u8 = 200;
  let big: i64 = i64(small);
  print("{}", big + 100)
}
```

```output
300
```

[Types]({{< relref "/language/types" >}}) lists every type and what a conversion keeps.

## Functions

A function lists its parameters with their types, and its result type after `->`. Its body is a block, and the value of the block's last line is the result, so there is no `return`.

```qdx
fn square(n: i64) -> i64 { n * n }

fn sum_of_squares(a: i64, b: i64) -> i64 {
  let sum = square(a) + square(b);
  sum
}

fn main() -> i64 {
  print("{}", sum_of_squares(3, 4))
}
```

```output
25
```

A function whose first parameter is named `self` is called with a dot, on the value it works on. A chain of such calls reads in the order it runs.

```qdx
fn shout(self: string) -> string { self ++ "!" }

fn main() -> i64 {
  print("{}", "hello".shout().shout())
}
```

```output
hello!!
```

Each function is called in one way only, decided by its declaration. Writing `shout("hello")` is refused with `'shout' takes self, so it is called with a dot, as in value.shout()`. [Functions]({{< relref "/language/functions#calls-with-self" >}}) explains when a function takes `self`.

## Choosing

`if` gives a value. It runs one of its blocks and produces that block's value, so every branch produces the same type.

```qdx
fn sign(n: i64) -> string {
  if n < 0 { "negative" } else if n == 0 { "zero" } else { "positive" }
}

fn main() -> i64 {
  print("{} {} {}", sign(-3), sign(0), sign(8))
}
```

```output
negative zero positive
```

A `match` chooses between the cases of a union, which [records and unions]({{< relref "/language/records" >}}) introduces.

## Repetition

A `for` runs a block for each item of a list, or for each number of a range. What changes from one round to the next is a `let mut` declared before it.

```qdx
fn main() -> i64 {
  let mut total = 0;
  for price in [3, 4, 5] { total = total + price; }
  for i in 0..3 { print("{}", i); }
  print("{}", total);
  0
}
```

```output
0
1
2
12
```

A `while` repeats for as long as a condition holds. [Repetition]({{< relref "/language/functions#repetition" >}}) in the reference has the rules of both.

A function can also repeat by calling itself. Whatever would change from one round to the next is passed as an argument. When that call is the last thing the function does, it reuses the same stack frame, so it can repeat millions of times.

```qdx
fn sum_to(n: i64, total: i64) -> i64 {
  if n == 0 { total } else { sum_to(n - 1, total + n) }
}

fn main() -> i64 {
  print("{}", sum_to(100, 0))
}
```

```output
5050
```

Here `total` carries the running sum, which is the usual shape. The value a loop would update becomes a parameter. [Patterns]({{< relref "/guides/patterns#walking-a-list" >}}) uses the same shape to walk a list.
