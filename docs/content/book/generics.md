---
title: Generics and traits
weight: 11
---

`Vec[i64]`, `Vec[string]` and `Vec[Score]` all have a `len` function, but it was only written once. In this chapter you will write functions and types that work with many types.

## Generic functions

This function returns the last element of a `Vec`, or a default value if the `Vec` is empty. It works for elements of any type.

```qdx
fn main() -> i64 {
  print("{}", last_or([7, 20, 5].to_vec(), 0));
  print("{}", last_or(empty_vec(), "nobody"))
}

fn last_or[T](items: Vec[T], fallback: T) -> T {
  if items.is_empty() { fallback } else { items.at(items.len() - 1) }
}
```

```output
5
nobody
```

`[T]` declares a type parameter. `T` stands for a type that is decided by each call. In the first call it is `i64`, and in the second it is `string`. The name `T` is only a convention.

`T` has to be the same type everywhere in a call. For example, you can't pass a `Vec[i64]` with a `string` as the default value.

## Generic types

Records and unions can have type parameters too. `Option[T]` and `Result[T, E]` are defined this way in the library.

```qdx
fn main() -> i64 {
  let best = Ranked(place: 1, value: "mira");
  let round = Ranked(place: 3, value: 20);
  print("{} {}", best.show(), round.value)
}

#[derive(Show)]
record Ranked[T] { place: i64, value: T }
```

```output
Ranked(place: 1, value: "mira") 20
```

## Constraints

Inside a generic function, you can't assume anything about `T`. This function fails to compile, because not every type can be compared with `>`.

```qdx
fn main() -> i64 {
  print("{}", larger(7, 20))
}

fn larger[T](a: T, b: T) -> T {
  if a > b { a } else { b }
}
```

```error
values of type 'T' cannot be ordered
```

You can require that `T` supports what you need. This is called a constraint.

```qdx
fn main() -> i64 {
  print("{} {}", larger(7, 20), larger("mira", "ines"))
}

fn larger[T: Order](a: T, b: T) -> T {
  if a > b { a } else { b }
}
test the_larger_one_wins { larger(7, 20) == 20 }
```

```output
20 mira
```

`T: Order` means that `T` can be any type that implements `Order`. `Order` is a trait. A trait is a set of functions that a type can implement, similar to an interface in other languages. `Equal` and `Show`, which you derived in chapter 5, are traits as well.

Constraints are checked when you write the function. If `larger` compiles, it works with every type that implements `Order`.

## Defining a trait

Suppose we want to support a second game, darts. It has different rules, but every game has a number of points. We can describe that with a trait.

```qdx
fn main() -> i64 {
  print("{}", report(Dice(first: 5, second: 5)));
  print("{}", report(Darts(hits: 3, ring: 20)))
}

trait Scored {
  fn points(self) -> i64
}

record Dice { first: i64, second: i64 }

impl Scored for Dice {
  fn points(self: Dice) -> i64 {
    let sum = self.first + self.second;
    if self.first == self.second { sum * 2 } else { sum }
  }
  test a_double_counts_twice { Dice(first: 5, second: 5).points() == 20 }
}

record Darts { hits: i64, ring: i64 }

impl Scored for Darts {
  fn points(self: Darts) -> i64 { self.hits * self.ring }
}

fn report[T: Scored](game: T) -> string {
  format("{} points", game.points())
}
```

```output
20 points
60 points
```

`trait Scored` declares the function `points`. Each `impl` block implements it for one type. `report` accepts any type that implements `Scored`, so it will also work with games you add later.

If a type doesn't implement the trait, the call is an error.

```qdx
fn main() -> i64 {
  print("{}", report(Chess(won: true)))
}

trait Scored {
  fn points(self) -> i64
}

record Chess { won: bool }

fn report[T: Scored](game: T) -> string {
  format("{} points", game.points())
}
```

```error
'report' needs 'T' to have 'Scored', but 'Chess' has no impl of it
```

## Trait or union?

Traits and unions can both represent "one of several things". Here is how to choose.

- Use a union if you know all the cases, such as the possible turns in a game. `match` then makes sure that you handle each one.
- Use a trait if others should be able to add their own types.

If you are not sure, start with a union. It is usually simpler.

## Summary

- Type parameters let a function or type work with many types.
- A constraint such as `T: Order` requires that a type implements a trait.
- `trait` declares functions, and `impl` implements them for a type. `#[derive(...)]` writes common implementations for you.

## Exercises

1. Write a function `largest` that takes a `Vec[T]` and returns an `Option[T]`. Use `larger`.
2. Define a record `Pair[A, B]` and a function `swap` that exchanges the two values.
3. Add a third game to the program above. Do you have to change `report`?

{{< answer "Answer to exercise 1" >}}
```qdx
fn main() -> i64 {
  print("{}", largest([7, 20, 5].to_vec()))
}

fn largest[T: Order](items: Vec[T]) -> Option[T] {
  let mut best = None();
  for item in items {
    best = match best {
      None() => Some(value: item),
      Some(value) => Some(value: larger(value, item))
    };
  }
  best
}

fn larger[T: Order](a: T, b: T) -> T {
  if a > b { a } else { b }
}
```

```output
Some(value: 20)
```
{{< /answer >}}
