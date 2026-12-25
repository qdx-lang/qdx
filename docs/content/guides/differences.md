---
title: Coming from other languages
weight: 1
---

qdx leaves out many features that other languages have. This page lists them, each with what to write instead. These are the usual mistakes when qdx is written like another language.

## A loop

`for` walks a list or a range and `while` repeats on a condition. There is no `for (init; test; step)`, no `loop` and no `do`, and a loop gives no value. What changes from one round to the next is a `let mut` declared before it.

```qdx
fn sum_to(limit: i64) -> i64 {
  let mut total = 0;
  for next in 1..limit + 1 { total = total + next; }
  total
}

fn main() -> i64 { sum_to(10) }
```

```status
55
```

A function that calls itself last costs the same as a loop. See [repetition]({{< relref "/language/functions#repetition" >}}).

## Changing a variable

A `let` binding cannot be assigned to, and `x += 1` and `x++` do not exist. Give the new value a name with another `let`, which may reuse the same name, or declare the binding `let mut` when a local variable needs `x = x + 1` across branches. See [`let mut`]({{< relref "/language/functions#let-mut" >}}).

```qdx
fn main() -> i64 {
  let total = 10;
  let total = total + 5;
  total
}
```

```status
15
```

## Changing a field

A field of a `let mut` or a `&mut` parameter is assigned with `p.x = v`. A copy taken earlier keeps the old values, because no two names share a value.

```qdx
record Player { name: string, points: i64, rounds: i64 }

fn after_round(self: &mut Player, scored: i64) -> () {
  self.points = self.points + scored;
  self.rounds = self.rounds + 1;
}

fn main() -> i64 {
  let mut mira = Player(name: "mira", points: 10, rounds: 1);
  mira.after_round(7);
  mira.points
}
```

```status
17
```

## A comment

qdx has no comment syntax (`//`, `#` or `/* */`). Use descriptive names instead, and turn any number that needs explaining into a [constant]({{< relref "/language/functions#constants" >}}) or a function.

```qdx
const points_for_a_double: i64 = 2

fn main() -> i64 { 6 * points_for_a_double }
```

```status
12
```

## Comparing objects by identity

`==` never asks whether two values are the same object in memory. It compares contents, so two records made apart with the same fields are equal, and so are two lists with the same items. There is no `is` or `===`. `<` orders records, unions and lists field by field, so `sort` works on them too. See [comparing values]({{< relref "/language/operators#comparing-values" >}}).

```qdx
#[derive(Equal)]
record Player { name: string, points: i64 }

fn main() -> i64 {
  if Player(name: "mira", points: 3) == Player(name: "mi" ++ "ra", points: 3) { 1 } else { 0 }
}
```

```status
1
```

## Joining text with +, and numbers inside text

`+` is for numbers. `print` and `format` put values of any type in the `{}` of a template, as in Rust. Join strings with `++`, as in Haskell, and a list of them with `join`. Outside a template a number never turns into text by itself, so convert it with `to_text`. A `{round}` is filled only in a template, so other text with braces is left as it is.

```qdx
fn main() -> i64 {
  print("round {} is over", 3)
}
```

```output
round 3 is over
```

## Printing a value on its own

The first argument of `print` is a template that the compiler reads, so it is written out.

```qdx
fn main() -> i64 {
  let total = 5;
  print(total)
}
```

```error
'print' needs this argument when the program is compiled, so write it out or use a constant
```

Write `print("{}", total)`.

## An if without else

Every `if` produces a value. An `if` without `else` produces `()`, the empty tuple, so its branch must produce `()` too, which a block ending in `;` does. When the branch produces something else, write the `else`. As in Rust, such an `if` on a line of its own needs no `;` after its brace.

```qdx
fn warned(self: i64) -> i64 {
  if self < 0 { print("negative points"); }
  self
}

fn main() -> i64 { (-1).warned() + 1 }
```

```output
negative points
```

## An early return

There is no `return`. The result of a function is the value of its body, so the early case becomes the first branch and the rest goes in the `else`.

```qdx
fn share(total: i64, players: i64) -> i64 {
  if players == 0 { 0 } else {
    let each = total / players;
    each
  }
}

fn main() -> i64 { share(12, 0) + share(12, 4) }
```

```status
3
```

## A default case in match

There is no `_` or `default` arm. A `match` names every case, and cases that share an answer can be joined with `|` in one arm.

```qdx
union Light { Red(), Amber(), Green() }

fn may_go(self: Light) -> bool {
  match self {
    Red() | Amber() => false,
    Green() => true
  }
}

fn main() -> i64 { if Green().may_go() { 1 } else { 0 } }
```

```status
1
```

## An enum

Write a union whose cases have no fields, as `Light` above. Each case still takes parentheses.

## null, None or nil

There is no value that means "nothing". A function that may have nothing to return says so with a union. See [a value that may be missing]({{< relref "/guides/patterns#a-value-that-may-be-missing" >}}).

## Exceptions

There is no `try`, `catch` or `throw`. For a failure the caller should handle, return `Result[T, E]` (or a union of your own) and propagate errors with `?`. See [errors and `?`]({{< relref "/language/records#errors-and-" >}}). For a failure that means the program cannot go on, call `panic`, which writes a message and stops.

```qdx
fn main() -> i64 { panic("the score sheet is empty") }
```

```stops
the score sheet is empty
```

## A generic list, array or map

There are no fixed-size arrays. The generic linked list is built in as `List[T]`, and the generic contiguous dynamic array is `Vec[T]` with O(1) indexing. See [lists]({{< relref "/language/lists#lists" >}}), [vectors]({{< relref "/language/lists#vectors" >}}) and [walking a list]({{< relref "/guides/patterns#walking-a-list" >}}). The library has a hash map, `Map[K, V]`, for any key type with `Equal` and `Hash`, and a balanced tree map, `OrderedMap[K, V]`, for any key type with [ordering]({{< relref "/language/generics#type-parameters" >}}). See [maps]({{< relref "/library/collections#maps" >}}).

## Passing a function

A named function or a closure written as `|a, b| a + b` is a value that can be passed, kept and called. There is one function type, `fn(A) -> B`, with no separate kinds for closures, and a closure captures the values it uses rather than references to them. See [function values]({{< relref "/language/functions#function-values" >}}).

```qdx
fn applied(f: fn(i64, i64) -> i64, a: i64, b: i64) -> i64 { f(a, b) }

fn main() -> i64 {
  let offset = 1;
  applied(|a, b| a + b, 6, 7) + applied(|a, b| a * b + offset, 6, 7)
}
```

```status
56
```

## A method

There are no classes and no methods inside a type. A function whose first parameter is named `self` is called with a dot, as a method is in Rust, Python or JavaScript, and it is still an ordinary `fn` found by searching for `fn name(`. Only such a function takes the dot. D, Nim and Koka let `x.f(y)` stand for `f(x, y)` for any function, but then every call has two spellings, and qdx keeps one form for each. See [calls with `self`]({{< relref "/language/functions#calls-with-self" >}}).

```qdx
fn plus(self: i64, n: i64) -> i64 { self + n }

fn main() -> i64 { 40.plus(1).plus(1) }
```

```status
42
```

## An interface

There are no interfaces, abstract classes or virtual calls. A trait names functions, and an `impl` gives one type its version, as in Rust. Every call is settled when the program is compiled, so a trait cannot be used as a value's type. A function that takes any type with the trait uses a type parameter instead, as in `fn twice[T: Show](value: T)`. See [traits]({{< relref "/language/generics#traits" >}}).

## Returning several values

Return a [tuple]({{< relref "/language/types#tuples" >}}), as in `-> (i64, string)`, and take it apart with `let (count, rest) = ...;`. When the values need names to be understood, declare a record instead. See [more than one result]({{< relref "/guides/patterns#more-than-one-result" >}}).

## A constant or a global

There are no global variables. A fixed value known when the program is compiled is declared with `const`, as described under [constants]({{< relref "/language/functions#constants" >}}). A value that changes during a run is passed as a parameter, or declared as an [ambient]({{< relref "/language/ambients" >}}) when many calls in a row need it, which the compiler then passes for you.

```qdx
const dice_sides: i64 = 6

fn main() -> i64 { dice_sides * 2 }
```

```status
12
```

## Characters, and indexing text

A character literal such as `'a'` takes its type from where it is used, as a number does, so it is a `char` or the number of an ASCII character. There is no `text[i]` and no `.length`. Use `byte_at`, which gives a `u8`, and `len`.

```qdx
fn main() -> i64 { i64("abc".byte_at(1) - 'a') + "abc".len() }
```

```status
4
```

## && || !

The words are `and`, `or` and `not`. Chained comparisons like `a < b < c` are not accepted either, so write `a < b and b < c`.

## Bit operators and their order

`&`, `|`, `^`, `~`, `<<` and `>>` are the usual bit operators on any integer type, and `>>>` moves bits right with zeros coming in, as in Java. Languages disagree on where these go among the other operators: `a + b << c` is `(a + b) << c` in C and Rust but `a + (b << c)` in Go. qdx gives them no order with arithmetic or with each other, so `x >> 4 & 15` is refused and written `(x >> 4) & 15`. Unlike C, `x & 1 == 0` means `(x & 1) == 0`. A shift takes its count modulo the width of the type, as Java's do and Rust's `wrapping_shl` does, and it is never undefined as in C. A count written out that is not below the width is refused.

## Hexadecimal, fractions and digit separators

Whole numbers are written in decimal or as `0xFF`, with `_` allowed between digits as in `1_000` or `0xff_00`. A hexadecimal literal gives the bits of its integer type (up to 64 bits), so `0xFFFFFFFFFFFFFFFF` is -1 as an `i64`, as in Java. There is no `0b101`. A float has digits on both sides of its dot, so `1.` and `.5` are not accepted, and `1` is never a float. There is no NaN and no infinity, so `1.0 / 0.0` [stops the program]({{< relref "/language/types#floating-point-types" >}}). Fractions in the engine are fixed-point numbers from the [engine library](https://github.com/qdx-lang/engine).

## import, modules and private

There is no `import`. A directory is a module, and its files share their names. A name from another directory is written with that directory's path after it, as in `step@engine/physics(w)`, and must be `pub` there. Everything else is private to its directory. See [modules]({{< relref "/language/modules#modules" >}}).

## Positional fields

A record or union case is made with every field named once, in any order.

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(3, 4).x }
```

```error
fields of 'Point' must be named, as in Point(field: value)
```

Write `Point(x: 3, y: 4)`.

## A comma after the last item

A trailing comma is not accepted in parameters, arguments, fields, cases, arms or tuples. The only exception is a tuple of one element, as in `(i64,)`, where it tells the tuple apart from a value in parentheses.

```qdx
fn add(a: i64, b: i64,) -> i64 { a + b }

fn main() -> i64 { add(1, 2) }
```

```error
expected a name but found ')'
```

## A semicolon after the last line

The last line of a block is its value and takes no semicolon. With a trailing semicolon, the block produces `()`.

```qdx
fn main() -> i64 { 42; }
```

```error
result of 'main' must be i64 but is ()
```

## A function that returns nothing

Every function returns a value. There is no `void`. A function called only for what it does can return `()` (the empty tuple), `i64` (with 0 for "done", as `print` does), or `Result[(), E]` when it can fail.

## main with parameters

`main` takes no parameters and returns `i64` or `Result[i64, E]`. Command-line arguments come from `arg_count()` and `arg(index)`.
