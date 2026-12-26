---
title: Loops
weight: 7
---

`for` goes through a list or a range. `while` repeats on a condition. What changes from one round to the next is a [`let mut`]({{< relref "/reference/language/functions#let-mut" >}}) declared before the loop.

## Going through a list

```qdx
fn main() -> i64 {
  let mut sum = 0;
  for price in [3, 4, 5].to_vec() { sum = sum + price; }
  print("{}", sum)
}
```

```output
12
```

A `for` walks a `Vec`, a [slice]({{< relref "/reference/language/lists#slices" >}}) or a `List`. The item has a new name each round, which cannot be assigned.

A tuple is taken apart as in a `let`, and `_` leaves an item without a name.

```qdx
fn main() -> i64 {
  let scores = [("mira", 17), ("tomas", 16)];
  for (name, points) in scores { print("{name} has {points}"); }
  0
}
```

```output
mira has 17
tomas has 16
```

## Counting

A range `a..b` goes from `a` to the number before `b`.

```qdx
fn main() -> i64 {
  for i in 0..3 { print("{}", i); }
  0
}
```

```output
0
1
2
```

There are no rounds when `b` is not above `a`. To count down, use a `while`.

## Repeating on a condition

```qdx
fn main() -> i64 {
  let mut left = 100;
  let mut halvings = 0;
  while left > 1 {
    left = left / 2;
    halvings = halvings + 1;
  }
  print("{}", halvings)
}
```

```output
6
```

The condition is a `bool`, worked out before every round. `while true` repeats until something leaves it.

## Leaving early

`break` leaves the loop, and `continue` goes on with the next round. A loop has no value, so what it finds goes into a `let mut`.

```qdx
fn first_gap(marks: Vec[i64]) -> Option[i64] {
  let mut gap = None();
  for at in 0..marks.len() {
    if marks.at(at) < 0 { continue; }
    if marks.at(at) == 0 {
      gap = Some(value: at);
      break;
    }
  }
  gap
}

fn main() -> i64 { print("{}", first_gap([4, -1, 7, 0, 9].to_vec())) }
```

```output
Some(value: 3)
```

A `?` in a loop leaves the whole function.

## Two lists, and maps

Two lists are walked together through a range. A `Map` is walked through its `entries()`.

```qdx
fn main() -> i64 {
  let names = ["mira", "tomas"].to_vec();
  let points = [17, 16].to_vec();
  for i in 0..names.len() { print("{} {}", names.at(i), points.at(i)); }
  0
}
```

```output
mira 17
tomas 16
```

## Which form to use

| The work | What to write |
| --- | --- |
| Changes, picks or adds up items, and nothing else | `map`, `filter`, `fold`, `any`, `all` |
| Repeats, stops early or changes several things | `for` or `while` |
| Follows data that holds more of itself, such as a tree | a [function that calls itself]({{< relref "/reference/language/functions#calls-that-repeat" >}}) |

A loop takes as many instructions as a function that calls itself.

## Details

- **What a `for` walks** is worked out once, before the first round, and so are the ends of a range. A name being walked cannot be assigned or passed as `&mut` inside the loop.
- **A range** is written only after `in` and is not a value. Both ends have the same integer type.
- **`break` and `continue`** belong to the nearest loop and are the last statement of their block. There are no labels, so leaving two loops at once takes a function.
- **They leave a `region` or a `with` block** that stands between them and the loop. They do not work from inside a closure or a value, as in `let x = { if done { break; } 1 };`.
- **A `let` in the block** is made anew each round, so a closure can capture it.
- **Memory** a round makes stays until the function or the [`region`]({{< relref "/reference/language/regions" >}}) around it ends. A `region` in the block gives it back each round.
- **Loops run while compiling too,** in a `const fn` and in a macro.
