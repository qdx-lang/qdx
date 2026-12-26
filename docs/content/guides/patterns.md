---
title: Patterns
weight: 2
---

The usual way to write the things qdx asks you to build yourself. Every program here is complete and can be copied and changed.

## Walking a list

A function over a [list]({{< relref "/language/lists#lists" >}}) is a `match` with two arms: one for the empty list, and one for an item and the rest.

```qdx
fn sum(self: List[i64], total: i64) -> i64 {
  match self {
    Nil() => total,
    Cons(head, tail) => tail.sum(total + head)
  }
}

fn doubled(self: List[i64]) -> List[i64] {
  match self {
    Nil() => [],
    Cons(head, tail) => Cons(head: head * 2, tail: tail.doubled())
  }
}

fn reversed_ints(self: List[i64], done: List[i64]) -> List[i64] {
  match self {
    Nil() => done,
    Cons(head, tail) => tail.reversed_ints(Cons(head: head, tail: done))
  }
}

fn text_of(self: List[i64], done: string) -> string {
  match self {
    Nil() => done,
    Cons(head, tail) => tail.text_of(done ++ " " ++ head.to_text())
  }
}

fn main() -> i64 {
  let rolls = [3, 5, 6];
  print_part("{} /{} /{}", rolls.sum(0), rolls.doubled().text_of(""), rolls.reversed_ints([]).text_of(""));
  print("")
}
```

```output
14 / 6 10 12 / 6 5 3
```

There are three ways to walk a list, and they differ in stack use.

- **Fold it into one value**, as `sum` does. The answer is carried in a parameter and the function calls itself last, so the length of the list costs no stack.
- **Build a new list in order**, as `doubled` does. Because the call to itself directly fills a field of the new `Cons` cell, the compiler turns it into a loop that fills each cell in place, so it also runs in constant stack.
- **Build a list backwards**, as `reversed_ints` does. It moves items onto a second list and calls itself last, which helps when building from an accumulator loop before reversing once at the end.

The library's `reverse` flips any list in constant stack.

## A value that may be missing

A function that may have nothing to return says so in its type, with the library's `Option[T]`: `None()`, or `Some(value: ...)`. The caller cannot reach the value without a `match`, and the `match` cannot leave out the missing case.

```qdx
record Result { player: string, points: i64 }

fn points_of(self: string, all: List[Result]) -> Option[i64] {
  match all {
    Nil() => None(),
    Cons(head, tail) =>
      if head.player == self { Some(value: head.points) }
      else { self.points_of(tail) }
  }
}

fn standing(self: string, all: List[Result]) -> string {
  match self.points_of(all) {
    None() => self ++ " has not played",
    Some(points) => self ++ " has " ++ points.to_text()
  }
}

fn main() -> i64 {
  let sheet = [Result(player: "mira", points: 17)];
  print("{}\n{}", "mira".standing(sheet), "ines".standing(sheet))
}
```

```output
mira has 17
ines has not played
```

Use `Option` when a missing value is an ordinary outcome, and `Result[T, E]` (propagated with `?`) when a missing or failing outcome needs to say why. Use `panic` when it means the program or its input is broken. When an outcome has several distinct shapes of its own, declare a union with a case for each reason.

To look values up by a key, keep them in a [map]({{< relref "/library/collections#maps" >}}) instead of a list.

## More than one result

A function returns one value, which can be a [tuple]({{< relref "/language/types#tuples" >}}) when it has several results, as `(i64, string)` is. When a reader would have to guess which position means what, such as two pieces of text, declare a record that names them.

```qdx
record Halves { before: string, after: string }

fn split_at_first(self: string, separator: string) -> Halves {
  match self.index_of(separator, 0) {
    None() => Halves(before: self, after: ""),
    Some(at) => Halves(before: self.slice(0, at), after: self.slice(at + separator.len(), self.len()))
  }
}

fn main() -> i64 {
  let parts = "mira=17".split_at_first("=");
  print("{} and {}", parts.before, parts.after)
}
```

```output
mira and 17
```

The same shape serves any function that uses up part of its input: return what it made together with what is left. The compiler's parser is written this way throughout. See `compiler/parse/`.

## Building text

Text is built with a [template]({{< relref "/library/io#templates" >}}), which `print` writes and `format` gives as a `string`. `++` joins two pieces that are already text, and `join` a list of pieces.

```qdx
fn main() -> i64 {
  let names = ["mira", "tomas", "ines"];
  print("players: {}", names.sort().join(", "));
  print("rounds: {}, best: {}", 4, 24)
}
```

```output
players: ines, mira, tomas
rounds: 4, best: 24
```

One template or chain of `++` copies each piece once. Growing text one piece at a time in a recursive function is different, because each step makes a new string and copies the whole prefix again, so the work grows with the square of the length. Collect the pieces in a list and call `join` once instead, or print each piece as you go and build nothing.

## Carrying state

Because repetition is written as a function calling itself, a running value is passed as a parameter. One parameter walks the data, another carries the result so far, and one branch stops. When a value only needs to be updated across local branches, use `let mut`. When many calls in a row share changing state, use `ambient mut`.

```qdx
fn highest(self: string, index: i64, best: u8) -> u8 {
  if index == self.len() { best }
  else if self.byte_at(index) > best { self.highest(index + 1, self.byte_at(index)) }
  else { self.highest(index + 1, best) }
}

fn main() -> i64 { print("{}", i64("\x03\x09\x04".highest(0, 0))) }
```

```output
9
```

When two running values are passed together through several functions, pass one record that holds both.

## Several files

A program is a directory, and every `.qdx` file in it is part of the program. A function in one file can call a function in any other file of the directory, with no import.

Say the directory `game` holds `dice.qdx`, which declares `fn round_score(first_die: i64, second_die: i64) -> i64`, and `main.qdx`, whose `main` calls it. Then:

```sh
bootstrap/qdx run game
```

- **Names.** The files of one directory share their names, and no other directory sees them unless they are `pub`. Names need no shared prefix because another directory's `round_score` is a different function.
- **Order.** A file can use something declared in any other file of its directory.
- **Only one `main`.** Exactly one file of the program's directory declares it.
- **More than one directory.** Put a part of the program in a subdirectory, mark what the rest needs as `pub`, and write those names with their address: `round_score@game/dice(3, 4)`. See [modules]({{< relref "/language/modules#modules" >}}).

## A program that checks itself

For checks that belong next to a function, write a [`test` declaration]({{< relref "/language/tests" >}}) and run it with [`qdx test`]({{< relref "/tools/commands#run-the-tests" >}}). A standalone test can also be a program whose exit status says whether the code does what you meant. Name each check after the rule it protects.

```qdx
fn round_score(first_die: i64, second_die: i64) -> i64 {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}

fn failure_of(rule: string, holds: bool) -> i64 {
  if holds { 0 } else {
    print("FAIL {}", rule);
    1
  }
}

fn main() -> i64 {
  print("{}", failure_of("a double scores twice the sum", round_score(6, 6) == 24)
    + failure_of("any other roll scores the sum", round_score(2, 5) == 7))
}
```

```output
0
```

A rule that does not hold is printed, and the exit status is the number of failures.

When stopping at the first broken rule is enough, `expect` does it in one line per check. A failing `expect` stops the program with status 1 and writes the file, line and column of the check, so the line itself says which rule broke.

```qdx
fn round_score(first_die: i64, second_die: i64) -> i64 {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}

fn main() -> i64 {
  expect(round_score(6, 6) == 24);
  print("{}", expect(round_score(2, 5) == 7))
}
```

```output
0
```

To keep code and checks apart, put the code in a directory of its own with `pub` on the declarations to check, and put the checking `main` in a separate file or directory that calls them with their address.

To test that a function stops with the right message, write a `test` with `stops "message"` (see [tests]({{< relref "/language/tests" >}})). To test a whole program from outside, run it as another process with `command_of@std/os/exec` and read what it wrote. The repository's own build program, `tasks/`, tests the compiler this way.
