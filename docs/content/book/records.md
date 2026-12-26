---
title: Records and unions
weight: 5
---

A score needs a player's name and a number of points. In this chapter you will define your own types, records for values that belong together and unions for values that can take different forms.

## Defining a record

A record is a type with named fields. Other languages call it a struct or a class.

```qdx
fn main() -> i64 {
  let score = Score(player: "mira", points: 12);
  print("{} has {} points", score.player, score.points)
}

record Score { player: string, points: i64 }
```

```output
mira has 12 points
```

You create a record by calling its name with a value for every field. The field names are required, and `score.player` reads a field.

Record names start with an uppercase letter. Names of functions, variables and fields start with a lowercase letter. The compiler enforces this.

## Functions for records

You can define functions with `self` for your own types too.

```qdx
fn main() -> i64 {
  let scores = [
    Score(player: "mira", points: 12),
    Score(player: "tomas", points: 7)
  ].to_vec();
  for score in scores {
    print("{}", score.describe());
  }
  0
}

record Score { player: string, points: i64 }

fn describe(self: Score) -> string {
  format("{} has {} points", self.player, self.points)
}
```

```output
mira has 12 points
tomas has 7 points
```

Closures work with records as well. For example, `scores.map(|s| s.points)` returns the points of all scores, and `scores.sort_by(|s| s.points)` sorts them from lowest to highest.

## Printing and comparing records

A new record can't be printed or compared yet.

```qdx
fn main() -> i64 {
  let a = Score(player: "mira", points: 12);
  print("{}", a.show())
}

record Score { player: string, points: i64 }
```

```error
3:17: error: 'show' needs 'self' to have 'Show', but 'Score' has no impl of it
```

`Show` is what a type needs to be converted to text. You can let the compiler write that code for you with `#[derive(...)]`.

```qdx
fn main() -> i64 {
  let a = Score(player: "mira", points: 12);
  let b = Score(player: "mira", points: 12);
  print("{}", a.show());
  print("{}", a == b)
}

#[derive(Equal, Show)]
record Score { player: string, points: i64 }
```

```output
Score(player: "mira", points: 12)
true
```

With `Show` you can call `show()`, and with `Equal` you can use `==`. Two records are equal if all of their fields are equal. You will learn more about `Show` and `Equal` in chapter 11.

## Changing a record

If a record is in a `let mut` variable, you can assign to its fields.

```qdx
fn main() -> i64 {
  let before = Score(player: "mira", points: 12);
  let mut after = before;
  after.points = after.points + 5;
  print("{} {}", before.points, after.points)
}

record Score { player: string, points: i64 }
```

```output
12 17
```

Assigning a record to another variable creates an independent copy. That is why `before.points` is still 12.

To let a function modify a record, mark the parameter with `&mut`.

```qdx
fn main() -> i64 {
  let mut score = Score(player: "mira", points: 12);
  score.add(5);
  score.add(3);
  print("{}", score.points)
}

record Score { player: string, points: i64 }

fn add(self: &mut Score, points: i64) -> () {
  self.points = self.points + points;
}
```

```output
20
```

Without `&mut` a function can't change its arguments. You can see from the signature whether a call might modify your data.

## Unions

A union is a type that has several cases. In our game a turn is either a roll of the dice, a pass, or a fall that costs 10 points. Other languages call this an enum or a sum type.

```qdx
fn main() -> i64 {
  print("{}", Roll(first: 5, second: 5).points());
  print("{}", Pass().points())
}

union Turn {
  Roll(first: i64, second: i64),
  Pass(),
  Fall()
}

fn points(self: Turn) -> i64 {
  match self {
    Roll(first, second) =>
      if first == second { (first + second) * 2 } else { first + second },
    Pass() => 0,
    Fall() => -10
  }
}
```

```output
20
0
```

`match` runs the branch for the case it finds. In the branch for `Roll`, `first` and `second` are variables with the values of the two dice.

A `match` has to cover every case. If you forget one, the program doesn't compile.

```qdx
fn main() -> i64 { Pass().points() }

union Turn {
  Roll(first: i64, second: i64),
  Pass(),
  Fall()
}

fn points(self: Turn) -> i64 {
  match self {
    Roll(first, second) => first + second,
    Pass() => 0
  }
}
```

```error
10:3: error: match on 'Turn' is missing: Fall
```

This is very useful when a program grows. If you add a case to `Turn` later, the compiler shows you every `match` that needs to handle it.

If several cases need the same code, combine them with `|`, as in `Pass() | Fall() => 0`.

## Recursive unions

A case of a union can contain a value of the same union. The `List` type from the previous chapter is defined like this.

```text
union List[T] { Nil(), Cons(head: T, tail: List[T]) }
```

`T` is a placeholder for the type of the elements, which chapter 11 explains. A list is either empty (`Nil`), or it has a first element (`head`) and the rest of the list (`tail`).

A function for such a type usually calls itself for the rest.

```qdx
fn main() -> i64 {
  print("{}", [7, 20, 5].count_above(6))
}

fn count_above(self: List[i64], limit: i64) -> i64 {
  match self {
    Nil() => 0,
    Cons(head, tail) =>
      if head > limit { 1 + tail.count_above(limit) } else { tail.count_above(limit) }
  }
}
```

```output
2
```

For a simple list, a `for` loop is easier. Recursion becomes useful for data that branches, such as a directory with subdirectories.

## Tuples

If a function needs to return two values and a record would be too much, use a tuple.

```qdx
fn main() -> i64 {
  let (low, high) = range_of([7, 20, 5].to_vec());
  print("from {low} to {high}")
}

fn range_of(rounds: Vec[i64]) -> (i64, i64) {
  let sorted = rounds.sort();
  (sorted.at(0), sorted.at(sorted.len() - 1))
}
```

```output
from 5 to 20
```

`let (low, high) = ...` assigns the two parts to two variables. If it isn't obvious what each part means, use a record.

## Summary

- A record groups named fields. A union has several cases, and `match` has to handle all of them.
- `#[derive(Equal, Show)]` adds `==` and `show()` to your types.
- `&mut` lets a function modify its argument.

## Exercises

1. Write a function `best` that takes a `Vec[Score]` and returns the name of the player with the most points. You can use `sort_by`.
2. Add a case `Bonus(points: i64)` to `Turn` and fix the errors the compiler reports.
3. Define a union for the four suits of a deck of cards, and a function that returns whether a suit is red.

{{< answer "Answer to exercise 1" >}}
```qdx
fn main() -> i64 {
  let scores = [
    Score(player: "mira", points: 12),
    Score(player: "ines", points: 14),
    Score(player: "tomas", points: 7)
  ].to_vec();
  print("{}", best(scores))
}

record Score { player: string, points: i64 }

fn best(scores: Vec[Score]) -> string {
  let sorted = scores.sort_by(|s| s.points);
  sorted.at(sorted.len() - 1).player
}
```

```output
ines
```
{{< /answer >}}
