---
title: Patterns
weight: 4
---

The usual way to write the things qdx asks you to build yourself. Every program here is complete and can be copied and changed.

## A list of your own

A list is a union with two cases: one for the empty list, and one holding an item and the rest. Every function over it is a `match` with an arm for each.

```qdx
union int_list { no_ints(), int_then(first: int, rest: int_list) }

fn sum(items: int_list, total: int) -> int {
  match items {
    no_ints() => total,
    int_then(first, rest) => sum(rest, total + first)
  }
}

fn doubled(items: int_list) -> int_list {
  match items {
    no_ints() => no_ints(),
    int_then(first, rest) => int_then(first: first * 2, rest: doubled(rest))
  }
}

fn reversed_ints(items: int_list, done: int_list) -> int_list {
  match items {
    no_ints() => done,
    int_then(first, rest) => reversed_ints(rest, int_then(first: first, rest: done))
  }
}

fn text_of(items: int_list, done: bytes) -> bytes {
  match items {
    no_ints() => done,
    int_then(first, rest) => text_of(rest, done ++ " " ++ int_to_text(first))
  }
}

fn main() -> int {
  let rolls = int_then(first: 3, rest: int_then(first: 5, rest: int_then(first: 6,
    rest: no_ints())));
  print(int_to_text(sum(rolls, 0)) ++ " /" ++ text_of(doubled(rolls), "") ++ " /"
    ++ text_of(reversed_ints(rolls, no_ints()), ""));
  print("\n")
}
```

```output
14 / 6 10 12 / 6 5 3
```

There are three ways to walk a list, and they differ in stack use.

- **Fold it into one value**, as `sum` does. The answer is carried in a parameter and the function calls itself last, so the length of the list costs no stack.
- **Build a new list in order**, as `doubled` does. The call to itself is not last, because its result still has to be wrapped, so stack use grows with the length. This is fine for thousands of items.
- **Build a list backwards**, as `reversed_ints` does. It moves items onto a second list and calls itself last.

For a very long list, build the result backwards and reverse it once at the end.

Case names are shared by the whole program, so put the item type in them, as `no_ints` and `int_then` do.

## A value that may be missing

A function that may have nothing to return says so in its type, with a union of two cases. The caller cannot reach the value without a `match`, and the `match` cannot leave out the missing case.

```qdx
record result { player: bytes, points: int }

union results { no_results(), result_then(first: result, rest: results) }

union lookup { missing(), found(points: int) }

fn points_of(player: bytes, all: results) -> lookup {
  match all {
    no_results() => missing(),
    result_then(first, rest) =>
      if bytes_equal(first.player, player) { found(points: first.points) }
      else { points_of(player, rest) }
  }
}

fn standing(player: bytes, all: results) -> bytes {
  match points_of(player, all) {
    missing() => player ++ " has not played",
    found(points) => player ++ " has " ++ int_to_text(points)
  }
}

fn main() -> int {
  let sheet = result_then(first: result(player: "mira", points: 17), rest: no_results());
  print(standing("mira", sheet) ++ "\n" ++ standing("ines", sheet) ++ "\n")
}
```

```output
mira has 17
ines has not played
```

Use a union when a missing value is an ordinary outcome. Use `panic` when it means the program or its input is broken.

Each kind of value needs its own union, with its own case names: `lookup` holds an `int`, and a lookup that returned bytes would need another.

## More than one result

A function returns one value. When it has two things to say, declare a record for the pair.

```qdx
record halves { before: bytes, after: bytes }

fn split_at_first(text: bytes, separator: int) -> halves {
  let at = index_of_byte(text, separator, 0);
  if at == len(text) { halves(before: text, after: "") }
  else { halves(before: slice(text, 0, at), after: slice(text, at + 1, len(text))) }
}

fn main() -> int {
  let parts = split_at_first("mira=17", '=');
  print(parts.before ++ " and " ++ parts.after ++ "\n")
}
```

```output
mira and 17
```

The same shape serves any function that uses up part of its input: return what it made together with what is left. The compiler's parser is written this way throughout. See `compiler/parser.qdx`.

## Building text

Text is built by joining pieces into new bytes: pieces written in the code with `++`, and a list of pieces with `joined`.

```qdx
fn main() -> int {
  let names = bytes_cons(head: "mira", tail: bytes_cons(head: "tomas", tail: one_bytes("ines")));
  print("players: " ++ joined(sorted(names), ", ") ++ "\n");
  print("rounds: " ++ int_to_text(4) ++ ", best: " ++ int_to_text(24) ++ "\n")
}
```

```output
players: ines, mira, tomas
rounds: 4, best: 24
```

One chain of `++` copies each piece once. Growing a text one piece at a time in a function that calls itself is different: each step makes a new text and copies the long part again, so the work grows with the square of the length. Collect the pieces in a list and call `joined` once instead, or print each piece as you reach it and build nothing.

## Carrying state

There is nothing to store a running value in, so it travels as a parameter. One parameter walks the data, another carries the result so far, and one branch stops.

```qdx
fn highest(scores: bytes, index: int, best: int) -> int {
  if index == len(scores) { best }
  else if byte_at(scores, index) > best { highest(scores, index + 1, byte_at(scores, index)) }
  else { highest(scores, index + 1, best) }
}

fn main() -> int { highest("\x03\x09\x04", 0, 0) }
```

```status
9
```

When two running values travel together through several functions, carry one record that holds both.

## Several files

A program is every file named on the command line. A function in one file can call a function in any other, with no import.

Say `dice.qdx` declares `fn dice_round_score(first_die: int, second_die: int) -> int`, and `game.qdx` has a `main` that calls it. Then:

```sh
bootstrap/qdx run std/*.qdx dice.qdx game.qdx
```

- **Names.** Every top-level name is shared by all files and the standard library, and nothing is private. Start the names in a file with the same word, as `dice_` does.
- **Order.** Files can be given in any order, and a file can use something declared in a later one.
- **Which file is the program.** With `run`, the program's own name, `arg(0)`, is the last file given. Put the file with `main` last.
- **Only one `main`.** Exactly one of the files may declare it.

## A program that checks itself

A test is a program whose exit status says whether the code does what you meant. Name each check after the rule it protects.

```qdx
fn round_score(first_die: int, second_die: int) -> int {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}

fn failure_of(rule: bytes, holds: bool) -> int {
  if holds { 0 } else {
    print("FAIL " ++ rule ++ "\n");
    1
  }
}

fn main() -> int {
  failure_of("a double scores twice the sum", round_score(6, 6) == 24)
    + failure_of("any other roll scores the sum", round_score(2, 5) == 7)
}
```

```status
0
```

A rule that does not hold is printed, and the exit status is the number of failures.

When stopping at the first broken rule is enough, `expect` does it in one line per check. A failing `expect` stops the program with status 1 and writes the file, line and column of the check, so the line itself says which rule broke.

```qdx
fn round_score(first_die: int, second_die: int) -> int {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}

fn main() -> int {
  expect(round_score(6, 6) == 24);
  expect(round_score(2, 5) == 7)
}
```

```status
0
```

To keep code and checks apart, put the code in its own file and give the compiler a different last file for each purpose: one with the real `main`, one with the checking `main`.

To test that a program stops with the right message, run it as another process with `run_program` and read what it wrote. The repository's own build program, `build.qdx`, tests the compiler this way.
