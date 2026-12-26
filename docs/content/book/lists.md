---
title: Lists
weight: 4
---

A game can have any number of rounds, so we can't use one variable for each. In this chapter you will store values in a `Vec`, loop over them, and transform them with `map` and `filter`.

## Creating a Vec

A `Vec` is a list of values that all have the same type.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  print("{rounds}");
  print("{} rounds", rounds.len())
}
```

```output
Vec[7, 20, 5]
3 rounds
```

`to_vec` turns the values in brackets into a `Vec`. The type of `rounds` is `Vec[i64]`, a `Vec` of integers. A `Vec` of strings has the type `Vec[string]`.

Use `at` to access an element by its index. Indexes start at 0.

```qdx
fn main() -> i64 {
  let players = ["mira", "tomas", "ines"].to_vec();
  print("{} goes first", players.at(0));
  print("{} goes last", players.at(players.len() - 1))
}
```

```output
mira goes first
ines goes last
```

If the index is out of range, the program stops with an error message.

## Looping over a Vec

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  let mut total = 0;
  for points in rounds {
    total = total + points;
  }
  print("{total} points")
}
```

```output
32 points
```

If you need the index too, loop over a range instead.

```qdx
fn main() -> i64 {
  let players = ["mira", "tomas", "ines"].to_vec();
  for i in 0..players.len() {
    print("{} {}", i + 1, players.at(i));
  }
  0
}
```

```output
1 mira
2 tomas
3 ines
```

## Adding elements

`push` adds an element at the end. It doesn't modify the `Vec` it is called on. It returns a new one, so you assign the result back to the variable.

```qdx
fn main() -> i64 {
  let mut rounds: Vec[i64] = empty_vec();
  for die in 1..4 {
    rounds = rounds.push(die * 2);
  }
  print("{rounds}")
}
```

```output
Vec[2, 4, 6]
```

`empty_vec` creates a `Vec` without elements. The compiler can't tell the type of the elements from that, so the variable needs a type annotation.

You might expect this to copy the whole `Vec` on every `push`. It doesn't. When the old `Vec` is no longer used, qdx adds the element in place.

## Sorting, joining and searching

The library has functions for the most common operations.

```qdx
fn main() -> i64 {
  let players = ["tomas", "mira", "ines"].to_vec();
  print("{}", players.sort());
  print("{}", players.sort().join(", "));
  print("{}", players.contains("mira"));
  print("{}", players.reverse().at(0))
}
```

```output
Vec["ines", "mira", "tomas"]
ines, mira, tomas
true
ines
```

`join` is also the best way to build a long string. Collect the parts in a `Vec` and join them at the end. Appending to a string with `++` in a loop copies the whole string each time.

## Closures

Many functions on lists take another function as an argument. `map` applies a function to every element, and `filter` keeps the elements for which a function returns `true`.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  print("{}", rounds.map(|points| points * 10));
  print("{}", rounds.filter(|points| points > 6))
}
```

```output
Vec[70, 200, 50]
Vec[7, 20]
```

`|points| points * 10` is a closure, a small function without a name. Its parameters are written between the bars, and its body follows.

A closure can use variables from the surrounding code.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  let bonus = 3;
  let better = rounds.map(|points| points + bonus);
  print("{better}")
}
```

```output
Vec[10, 23, 8]
```

Two more functions are worth knowing.

- `any` returns `true` if the closure returns `true` for at least one element.
- `fold` combines all elements into one value. It takes a start value and a closure, and calls the closure with the result so far and the next element.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  let total = rounds.fold(0, |sum, points| sum + points);
  let best = rounds.fold(0, |best, points| if points > best { points } else { best });
  print("{total} points, the best round had {best}");
  print("{}", rounds.any(|points| points > 15))
}
```

```output
32 points, the best round had 20
true
```

Loops and these functions can often do the same job. `map` and `filter` are shorter for simple transformations. A loop is easier to read when you stop early or update several variables.

## List and Vec

Without `to_vec`, the value `[7, 20, 5]` has the type `List`. It is a linked list, and it also supports `for`, `map`, `filter` and `fold`. Accessing elements by index and adding them at the end is much faster with a `Vec`, so use a `Vec` unless you have a reason not to. The [next chapter]({{< relref "/book/records#recursive-unions" >}}) shows how `List` is defined.

## Summary

- `Vec[T]` is a list of values of type `T`. Use `at` to read an element and `push` to add one.
- `for` loops over the elements of a `Vec`.
- Closures are small functions that you pass to `map`, `filter`, `any` and `fold`.

## Exercises

1. Count how many rounds in `[7, 20, 5, 11]` scored more than 6 points. You can use `filter` and `len`.
2. Write a function `average` that takes a `Vec[i64]`. What should it return for an empty `Vec`?
3. Print a list of players in alphabetical order, numbered from 1.

{{< answer "Answer to exercise 2" >}}
```qdx
fn main() -> i64 {
  print("{}", average([7, 20, 6].to_vec()));
  print("{}", average(empty_vec()))
}

fn average(rounds: Vec[i64]) -> i64 {
  if rounds.is_empty() { 0 }
  else { rounds.fold(0, |sum, points| sum + points) / rounds.len() }
}
```

```output
11
0
```

Dividing by zero stops the program, so the function checks for an empty `Vec` first. Returning 0 is not ideal, because it looks like a real average. Chapter 7 shows a better solution.
{{< /answer >}}
