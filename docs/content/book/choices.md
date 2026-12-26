---
title: Conditions and loops
weight: 3
---

Our game has a special rule. If both dice show the same number, the points count twice. A game also has several rounds. In this chapter you will use `if` for the rule, and loops for the rounds.

## if and else

```qdx
fn main() -> i64 {
  print("{}", round_points(4, 3));
  print("{}", round_points(5, 5))
}

fn round_points(first: i64, second: i64) -> i64 {
  let sum = first + second;
  if first == second { sum * 2 } else { sum }
}
```

```output
7
20
```

`first == second` is `true` if both are equal and `false` otherwise. The type of such a value is `bool`.

In qdx, `if` is an expression. It returns the value of the branch that runs, which is why `round_points` can end with it. You can also assign it to a variable. Both branches must have the same type.

```qdx
fn main() -> i64 {
  let points = 12;
  let word = if points > 10 { "great" } else { 0 };
  print("{word}")
}
```

```error
3:48: error: 'else' branch must be string but is i64
```

For more than two cases, chain them with `else if`. Conditions can be combined with `and`, `or` and `not`.

```qdx
fn main() -> i64 {
  print("{} {} {}", judge(3), judge(9), judge(20))
}

fn judge(points: i64) -> string {
  if points < 5 { "poor" }
  else if points >= 5 and points < 15 { "good" }
  else { "great" }
}
```

```output
poor good great
```

You can leave out `else` if there is nothing to do. The block then has to end with a `;`, because there is no value to return.

```qdx
fn main() -> i64 {
  let points = 20;
  if points > 15 { print("a new record"); }
  print("{points} points")
}
```

```output
a new record
20 points
```

## for loops

A `for` loop over a range runs once for each number. The end of the range is not included, so `1..4` covers 1, 2 and 3.

```qdx
fn main() -> i64 {
  for round in 1..4 {
    print("round {round}");
  }
  print("the end")
}
```

```output
round 1
round 2
round 3
the end
```

To calculate a sum, declare a mutable variable before the loop and update it inside.

```qdx
fn main() -> i64 {
  let mut total = 0;
  for die in 1..7 {
    total = total + die;
  }
  print("a die has {total} dots")
}
```

```output
a die has 21 dots
```

The variable has to be declared outside. Anything declared inside the loop body is created again on every iteration.

## while loops

A `while` loop runs as long as its condition is `true`. Use it when you don't know the number of iterations in advance.

```qdx
fn main() -> i64 {
  let mut points = 0;
  let mut rounds = 0;
  while points < 50 {
    points = points + round_points(6, 5);
    rounds = rounds + 1;
  }
  print("{points} points after {rounds} rounds")
}

fn round_points(first: i64, second: i64) -> i64 {
  let sum = first + second;
  if first == second { sum * 2 } else { sum }
}
```

```output
55 points after 5 rounds
```

If the condition never becomes `false`, the loop runs forever. You can stop the program with Ctrl+C.

## break and continue

`break` leaves a loop, and `continue` skips to the next iteration.

```qdx
fn main() -> i64 {
  for number in 1..20 {
    if number % 2 == 0 { continue; }
    if number > 7 { break; }
    print("{number}");
  }
  0
}
```

```output
1
3
5
7
```

This `main` ends with `0` because a loop doesn't return a value, and `main` has to return an integer.

## Summary

- `if` is an expression, and both of its branches need the same type.
- `for` iterates over a range, and `while` runs until its condition is `false`.
- Variables that keep a result across iterations are declared before the loop with `let mut`.

## Exercises

1. Print the points for every double, from two ones to two sixes.
2. Count down from 5 to 1 with a `while` loop, then print `go`.
3. Print the numbers from 1 to 20, but print `fizz` instead of every number that is divisible by 3.

{{< answer "Answer to exercise 3" >}}
```qdx
fn main() -> i64 {
  for number in 1..21 {
    if number % 3 == 0 { print("fizz"); } else { print("{number}"); }
  }
  0
}
```
{{< /answer >}}
