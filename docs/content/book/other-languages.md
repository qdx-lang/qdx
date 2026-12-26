---
title: Coming from other languages
weight: 14
appendix: true
---

What you know from another language, and how it is written in qdx. Python stands on the left, since most programmers can read it.

## A loop

{{< beside >}}
```python
total = 0
for n in range(1, 11):
    total += n
```

```qdx
~fn main() -> i64 {
let mut total = 0;
for n in 1..11 {
  total = total + n;
}
~total }
```

```status
55
```
{{< /beside >}}

There is no `for (init; test; step)`, and a loop gives no value. See [loops]({{< relref "/reference/language/loops" >}}).

## Changing a variable

{{< beside >}}
```python
count = 10
count += 5
```

```qdx
~fn main() -> i64 {
let mut count = 10;
count = count + 5;
~count }
```

```status
15
```
{{< /beside >}}

A plain `let` cannot be assigned. `x += 1` and `x++` do not exist. See [`let mut`]({{< relref "/reference/language/functions#let-mut" >}}).

## Changing a field

{{< beside >}}
```python
def add(player, n):
    player.points += n

add(mira, 7)
```

```qdx
~record Player { name: string, points: i64 }
fn add(self: &mut Player, n: i64) -> () {
  self.points = self.points + n;
}

~fn main() -> i64 {
~let mut mira = Player(name: "mira", points: 10);
mira.add(7);
~mira.points }
```

```status
17
```
{{< /beside >}}

A function changes a value of its caller only through `&mut`. A copy taken earlier keeps the old values, because no two names share a value.

## A comment

{{< beside >}}
```python
# a double scores twice
score = 6 * 2
```

```qdx
const points_for_a_double: i64 = 2

~fn main() -> i64 {
let score = 6 * points_for_a_double;
~score }
```

```status
12
```
{{< /beside >}}

qdx has no comments. A name says what a number or a step is for.

## Comparing objects by identity

{{< beside >}}
```python
a = [1, 2]
b = [1, 2]
a == b  # True
a is b  # False
```

```qdx
~fn main() -> i64 {
let a = [1, 2];
let b = [1, 2];
~if
a == b
~{ 1 } else { 0 } }
```

```status
1
```
{{< /beside >}}

`==` compares contents, and there is no `is` or `===`. A record or a union needs `#[derive(Equal)]` for it. See [comparing values]({{< relref "/reference/language/operators#comparing-values" >}}).

## Numbers inside text

{{< beside >}}
```python
n = 3
print(f"round {n} is over")
text = "a" + str(n)
```

```qdx
~fn main() -> i64 {
let n = 3;
print("round {n} is over");
let text = "a" ++ n.to_text();
~print("{text}") }
```

```output
round 3 is over
a3
```
{{< /beside >}}

`+` is for numbers and `++` joins text. A `{}` is filled only in a template, as in `print` and `format`.

## Printing a value on its own

{{< beside >}}
```python
total = 5
print(total)
```

```qdx
~fn main() -> i64 {
let total = 5;
print("{}", total)
~}
```

```output
5
```
{{< /beside >}}

The first argument of `print` is a template that the compiler reads, so it is written out.

## An if without else

{{< beside >}}
```python
if points < 0:
    print("negative")
```

```qdx
~fn main() -> i64 {
~let points = -1;
if points < 0 { print("negative"); }
~0 }
```

```output
negative
```
{{< /beside >}}

Every `if` is a value. Without an `else` it gives `()`, so its block ends with `;`.

## An early return

{{< beside >}}
```python
def share(sum, players):
    if players == 0:
        return 0
    return sum // players
```

```qdx
fn share(sum: i64, players: i64) -> i64 {
  if players == 0 { 0 }
  else { sum / players }
}
~fn main() -> i64 { share(12, 0) + share(12, 4) }
```

```status
3
```
{{< /beside >}}

There is no `return`. The early case is the first branch, and the rest goes in the `else`.

## A default case in match

{{< beside >}}
```python
match light:
    case "green":
        go = True
    case _:
        go = False
```

```qdx
~union Light { Red(), Amber(), Green() }
~fn may_go(light: Light) -> bool {
match light {
  Green() => true,
  Red() | Amber() => false
}
~}
~fn main() -> i64 { if may_go(Green()) { 1 } else { 0 } }
```

```status
1
```
{{< /beside >}}

There is no `_` arm. Every case is named, so a new case shows each `match` that has to change.

## An enum

Write a union whose cases have no fields, as `Light` above. Each case still takes parentheses.

## null, None or nil

There is no value that means "nothing". A function that may have nothing to return says so with a union. See [a value that may be missing]({{< relref "/book/errors#option" >}}).

## Exceptions

There is no `try`, `catch` or `throw`. For a failure the caller should handle, return `Result[T, E]` (or a union of your own) and propagate errors with `?`. See [errors and `?`]({{< relref "/reference/language/records#errors-and-" >}}). For a failure that means the program cannot go on, call `panic`, which writes a message and stops.

```qdx
fn main() -> i64 { panic("the score sheet is empty") }
```

```stops
the score sheet is empty
```

## A generic list, array or map

There are no fixed-size arrays. The generic linked list is built in as `List[T]`, and the generic contiguous dynamic array is `Vec[T]` with O(1) indexing. See [lists]({{< relref "/reference/language/lists#lists" >}}), [vectors]({{< relref "/reference/language/lists#vectors" >}}) and [walking a list]({{< relref "/book/lists#looping-over-a-vec" >}}). The library has a hash map, `Map[K, V]`, for any key type with `Equal` and `Hash`, and a balanced tree map, `OrderedMap[K, V]`, for any key type with [ordering]({{< relref "/reference/language/generics#type-parameters" >}}). See [maps]({{< relref "/reference/library/collections#maps" >}}).

## Passing a function

A named function or a closure written as `|a, b| a + b` is a value that can be passed, kept and called. There is one function type, `fn(A) -> B`, with no separate kinds for closures, and a closure captures the values it uses rather than references to them. See [function values]({{< relref "/reference/language/functions#function-values" >}}).

```qdx
fn applied(f: fn(i64, i64) -> i64, a: i64, b: i64) -> i64 { f(a, b) }

fn main() -> i64 {
  let offset = 1;
  print("{}", applied(|a, b| a + b, 6, 7) + applied(|a, b| a * b + offset, 6, 7))
}
```

```output
56
```

## A method

There are no classes and no methods inside a type. A function whose first parameter is named `self` is called with a dot, as a method is in Rust, Python or JavaScript, and it is still an ordinary `fn` found by searching for `fn name(`. Only such a function takes the dot. D, Nim and Koka let `x.f(y)` stand for `f(x, y)` for any function, but then every call has two spellings, and qdx keeps one form for each. See [calls with `self`]({{< relref "/reference/language/functions#calls-with-self" >}}).

```qdx
fn plus(self: i64, n: i64) -> i64 { self + n }

fn main() -> i64 { print("{}", 40.plus(1).plus(1)) }
```

```output
42
```

## An interface

There are no interfaces, abstract classes or virtual calls. A trait names functions, and an `impl` gives one type its version, as in Rust. Every call is settled when the program is compiled, so a trait cannot be used as a value's type. A function that takes any type with the trait uses a type parameter instead, as in `fn twice[T: Show](value: T)`. See [traits]({{< relref "/reference/language/generics#traits" >}}).

## Returning several values

Return a [tuple]({{< relref "/reference/language/types#tuples" >}}), as in `-> (i64, string)`, and take it apart with `let (count, rest) = ...;`. When the values need names to be understood, declare a record instead. See [more than one result]({{< relref "/book/records#tuples" >}}).

## A constant or a global

There are no global variables. A fixed value known when the program is compiled is declared with `const`, as described under [constants]({{< relref "/reference/language/functions#constants" >}}). A value that changes during a run is passed as a parameter, or declared as an [ambient]({{< relref "/reference/language/ambients" >}}) when many calls in a row need it, which the compiler then passes for you.

```qdx
const dice_sides: i64 = 6

fn main() -> i64 { print("{}", dice_sides * 2) }
```

```output
12
```

## Characters, and indexing text

A character literal such as `'a'` takes its type from where it is used, as a number does, so it is a `char` or the number of an ASCII character. There is no `text[i]` and no `.length`. Use `byte_at`, which gives a `u8`, and `len`.

```qdx
fn main() -> i64 { print("{}", i64("abc".byte_at(1) - 'a') + "abc".len()) }
```

```output
4
```

## && || !

The words are `and`, `or` and `not`. Chained comparisons like `a < b < c` are not accepted either, so write `a < b and b < c`.

## Bit operators and their order

`&`, `|`, `^`, `~`, `<<` and `>>` are the usual bit operators on any integer type, and `>>>` moves bits right with zeros coming in, as in Java. Languages disagree on where these go among the other operators: `a + b << c` is `(a + b) << c` in C and Rust but `a + (b << c)` in Go. qdx gives them no order with arithmetic or with each other, so `x >> 4 & 15` is refused and written `(x >> 4) & 15`. Unlike C, `x & 1 == 0` means `(x & 1) == 0`. A shift takes its count modulo the width of the type, as Java's do and Rust's `wrapping_shl` does, and it is never undefined as in C. A count written out that is not below the width is refused.

## Hexadecimal, fractions and digit separators

Whole numbers are written in decimal or as `0xFF`, with `_` allowed between digits as in `1_000` or `0xff_00`. A hexadecimal literal gives the bits of its integer type (up to 64 bits), so `0xFFFFFFFFFFFFFFFF` is -1 as an `i64`, as in Java. There is no `0b101`. A float has digits on both sides of its dot, so `1.` and `.5` are not accepted, and `1` is never a float. There is no NaN and no infinity, so `1.0 / 0.0` [stops the program]({{< relref "/reference/language/types#floating-point-types" >}}).

## import, modules and private

There is no `import`. A directory is a module, and its files share their names. A name from another directory is written with that directory's path after it, as in `step@engine/physics(w)`, and must be `pub` there. Everything else is private to its directory. See [modules]({{< relref "/reference/language/modules#modules" >}}).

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
