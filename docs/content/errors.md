---
title: Errors
weight: 6
---

Every message the compiler can produce, each with a program that causes it and the way to fix it. Search this page for the words of the message you got.

When compilation fails, the compiler writes one line per error to standard error (reporting multiple independent type and signature errors together), writes no executable, and exits with status 1. Each line has this shape, where the numbers are the line and the column, counted from 1:

```text
file.qdx:2:7: error: right operand must be an integer type but is bool
```

On this page the file name is left out of each message.

A message writes each name the way the file it points at would, so a name from another directory carries its address, as in `box@shapes`, while a name from the file's own directory or `core` has none.

## Reading the source

### unexpected character

```qdx
fn main() -> i64 { 1 # 2 }
```

```error
unexpected character '#'
```

The character is not part of the language. Common causes are `!`, `#` and `$`. See [coming from other languages]({{< relref "differences" >}}).

### '&&' is written 'and'

```qdx
fn main() -> i64 { if true && false { 1 } else { 0 } }
```

```error
'&&' is written 'and'
```

The boolean operators are words: `and`, `or` and `not`. `||` gives `'||' is written 'or'`. `&` and `|` on their own are [bit operators]({{< relref "language#operators" >}}) and take two integers of one type.

### a number cannot be followed directly by a letter

```qdx
fn main() -> i64 { 12abc }
```

```error
a number cannot be followed directly by a letter
```

Put a space or an operator between them. Names cannot start with a digit, and there are no number suffixes. A hexadecimal literal starts with `0x` in lower case, so `0X10` gives this message too.

### 0x must be followed by hexadecimal digits

```qdx
fn main() -> i64 { 0x }
```

```error
0x must be followed by hexadecimal digits (0-9, a-f or A-F)
```

Write at least one digit after `0x`, as in `0xFF`.

### has more than 16 hexadecimal digits

```qdx
fn main() -> i64 { 0x10000000000000000 }
```

```error
number 0x10000000000000000 has more than 16 hexadecimal digits and does not fit in 64 bits
```

A hexadecimal literal gives the bits of its integer type (up to 64 bits), so it holds at most 16 digits. Leading zeros count too.

### number does not fit in its integer type

```qdx
fn main() -> i64 { 9223372036854775808 }
```

```error
number 9223372036854775808 does not fit in i64 (-9223372036854775808 to 9223372036854775807)
```

A decimal literal must fit the range of its integer type (from `-9223372036854775808` to `9223372036854775807` for `i64`, and up to `18446744073709551615` for `u64`). A hexadecimal literal must fit the type's width (`0xFF` for `u8`, up to 16 digits for 64-bit types).

### a bytes literal must end on the line it starts on

```qdx
fn main() -> i64 { "abc
".len() }
```

```error
a bytes literal must end on the line it starts on
```

Close the quote on the same line. For a line end inside the text, write `\n`.

### unknown escape

```qdx
fn main() -> i64 { "a\qb".len() }
```

```error
unknown escape '\q'
```

After a backslash only `n`, `t`, `\`, `x` and the literal's own quote are accepted: `"` in a bytes literal, `'` in a character literal. For a backslash itself, write `\\`.

### a character literal holds exactly one byte

```qdx
fn main() -> i64 { 'ab' }
```

```error
a character literal holds exactly one byte, as in 'a' or '\n'
```

A character literal is one byte or one escape. For text, use double quotes: `"ab"`. A letter outside ASCII, such as `é`, takes more than one byte, so it has no character literal; write its bytes with `\x`.

### \x must be followed by two hexadecimal digits

```qdx
fn main() -> i64 { "\x4".len() }
```

```error
\x must be followed by two hexadecimal digits (0-9, a-f or A-F)
```

Write exactly two digits: `\x04`, `\xff`.

### have no order between them

```qdx
fn main() -> i64 { 1 + 2 & 3 }
```

```error
'+' and '&' have no order between them: write (a + b) & c or a + (b & c)
```

A bit operator next to arithmetic, or next to a different bit operator, needs parentheses to say which comes first. The message shows both ways. `&`, `|` and `^` can repeat without parentheses, as in `a | b | c`.

### does not chain

```qdx
fn main() -> i64 { 1 << 2 << 3 }
```

```error
'<<' does not chain: write (a << b) << c or a << (b << c)
```

A shift takes one shift after another only with parentheses. Usually one shift by the sum is meant: `1 << (2 + 3)`.

### expected ... but found ...

The compiler expected one token and found another. The first part is what it expected.

```qdx
fn main() -> i64 { 1 + }
```

```error
expected an expression but found '}'
```

Common forms and their causes:

| Message | Usual cause |
| --- | --- |
| `expected an expression but found '}'` | An operator with nothing after it. |
| `expected a name but found ')'` | A comma after the last item of a list. |
| `expected a name but found number 3` | An arm or a declaration where a name is required. |
| `expected ')' but found ...` | A missing comma or closing parenthesis. |
| `expected '->' but found '{'` | A function without a result type. |
| `expected '}' but found ...` | Two expressions in a block with no semicolon between them. |
| `a statement that starts with 'if' ends at its block, so put it in parentheses to use its value with an operator, ...` | An `if`, `match`, `with`, `region` or block at the start of a line followed by an operator. |
| `expected 'fn', 'record', 'union', 'component', 'world', 'const', 'trait' or 'impl' but found ...` | Something other than a declaration at the top level of a file or in a branch of a `target os` block. |
| `expected 'os' after 'target' but found ...` | `target` at the start of an item without `os` after it, as in `target arch`. |

### a statement ending in a block must be ()

```qdx
fn main() -> i64 {
  if true { 1 } else { 2 }
  0
}
```

```error
a statement ending in a block with no ';' must be () but is i64
```

An `if`, `match`, `with`, `region` or block that starts a line and is not the block's last line is a statement on its own, so its value would be lost. Write `let` before it to keep the value, or end it with `;` to drop it on purpose.

### 'if' without 'else' produces ()

```qdx
fn main() -> i64 { if true { 1 } }
```

```error
'else' branch must be i64 but is ()
```

An `if` without an `else` has an implicit `else { () }`, so its `then` branch must also produce `()` (or `never`). Add an `else` branch when the `if` produces another type.

### a block ending with ';' produces ()

```qdx
fn main() -> i64 { let n = 1; }
```

```error
result of 'main' must be i64 but is ()
```

A block that ends with a semicolon produces `()`. Remove the semicolon after the last expression, or add the value the block should produce.

### expected '{' after 'with'

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { (point(x: 1, y: 2) with x: 3).x }
```

```error
expected '{' after 'with', as in value with { field: value }
```

### a record update must change at least one field

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { (point(x: 1, y: 2) with {}).x }
```

```error
a record update must change at least one field
```

### use ':' in a record update

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { (point(x: 1, y: 2) with { x = 3 }).x }
```

```error
use ':' in a record update, as in value with { field: value }
```

### unknown type

```qdx
fn main() -> float { 1 }
```

```error
unknown type 'float'; the known types are the integer types such as u8 and i64, bool, bytes, never, entity, vec[T], the vector types such as u32x8, tuples such as () and (i64, bytes), function types such as fn(i64) -> bool, and the records, unions and worlds a program declares
```

Use one of the built-in types or declare a record, union, component or world with that name. A function that succeeds with nothing to return gives `result[(), E]`, since `()` is the type with nothing in it. When exactly one directory the program already uses has a `pub` type with that name, the message names it instead of listing the known types, as in `unknown type 'point'; did you mean point@shapes?`.

### int is written i64

```qdx
fn main() -> int { 0 }
```

```error
'int' is written 'i64', which says its width
```

`int` means 32 bits in C, Java and C# and 64 in Go and Swift, so qdx writes the width. The same message answers `int(x)` when nothing named `int` is declared.

## Names

### is already ...

```qdx
record point { x: i64 }

fn point(x: i64) -> i64 { x }

fn main() -> i64 { 0 }
```

```error
3:1: error: 'point' is already a record
```

Every top-level name is declared once in its directory, and no directory can take a built-in name. A function that takes `self` holds its name only for its `self` type, so a second one for another type is fine, while a plain declaration of that name ends the message `a function that takes self`. The ending of the message names the kind of declaration that already holds the name, such as a record, a union case or a built-in function, and then gives where that declaration is, unless the name is built in. In a file `main.qdx`, the message above therefore ends `, declared at main.qdx:1:1`. A name that a world declaration makes ends with the world, as in `'w_new' is already a function of world 'w'`, and the place is the world's declaration. Rename one of them. A directory can still reuse `core`'s names, as [modules]({{< relref "language#modules" >}}) explains.

### field ... is declared more than once

```qdx
record point { x: i64, x: i64 }

fn main() -> i64 { 0 }
```

```error
field 'x' of 'point' is declared more than once
```

Give each field of a record or union case its own name.

### parameter ... is declared more than once

```qdx
fn add(a: i64, a: i64) -> i64 { a }

fn main() -> i64 { add(1, 2) }
```

```error
parameter 'a' of 'add' is declared more than once
```

### unknown name

```qdx
fn main() -> i64 { 1 + y }
```

```error
unknown name 'y'
```

No `let`, parameter or `match` pattern has introduced that name at this point. A name from a `let` exists only until the end of its block.

### unknown function

```qdx
fn main() -> i64 { nowhere(1) }
```

```error
unknown function 'nowhere'
```

Nothing with that name is declared in the file's own directory or `pub` in `core`. A name from another directory needs its address, as in `step@engine/physics`. When exactly one directory the program already uses has a `pub` name like it, including a name its world declaration makes, the message ends with `did you mean step@engine/physics?`.

### unknown record or union case

```qdx
fn main() -> i64 {
  let n = nothing(value: 1);
  0
}
```

```error
unknown record or union case 'nothing'
```

A value is being made with named fields, but no record or union case has that name.

### no 'main' function

```qdx
fn helper() -> i64 { 1 }
```

```error
no 'main' function (expected: fn main() -> i64)
```

This message has no position. Declare `main` in the program's directory or file.

### 'main' must take no parameters and return i64 or result[i64, E]

```qdx
fn main(n: i64) -> i64 { n }
```

```error
'main' must take no parameters and return i64 or result[i64, E]
```

Read command-line arguments with `arg_count()` and `arg(index)`. Returning `result[i64, E]` requires `E` to implement `shown` (or be `never`).

### 'main' error type '...' cannot be shown

```qdx
fn main() -> result[i64, entity] { ok(value: 0) }
```

```error
'main' error type 'entity' cannot be shown
```

When `main` returns `result[i64, E]` and returns `err(error)`, the program prints `error: ` followed by `error.show()`, so `E` must implement `shown` (such as a union deriving `shown`) or be `never`.

## Types

### operand must be ...

```qdx
fn main() -> i64 { 1 + true }
```

```error
right operand must be an integer type but is bool
```

An operator was given the wrong type, on its left or right side. Arithmetic takes two integers of one type (or two SIMD vectors of one type for `+`, `-`, and 16-/32-bit `*`). A comparison takes two values of one type, and its right side must have the type of its left. `and` and `or` take `bool`. `++` takes two `bytes`, and on any other type it calls that type's `appended`, as two lists or `vec`s of one type have; with a left side that has neither it says `left operand of '++' must be bytes or a type with 'appended', but is ...`.

### operand of 'not' or '-' must be ...

```qdx
fn main() -> i64 { if not 1 { 1 } else { 0 } }
```

```error
operand of 'not' must be bool but is i64
```

`not` takes a `bool`, `-` before a value takes an integer type, and `~` takes an integer or SIMD vector type; on a `bool`, `~` says `'~' works on i64, not bool: for truth values write 'not'`.

### works on i64, not bool

```qdx
fn main() -> i64 { if true & false { 1 } else { 0 } }
```

```error
'&' works on i64, not bool: for truth values write 'and'
```

The bit operators take integers or SIMD vectors of one type. For two `bool`s, `&` is `and`, `|` is `or`, and `^` is `!=`. `and` and `or` also skip their right side when the left decides the result.

### values of type ... cannot be compared

```qdx
record box[T] { value: T }

fn same[T](a: box[T], b: box[T]) -> bool { a == b }

fn main() -> i64 { 0 }
```

```error
values of type 'box[T]' cannot be compared with '==' or '!='; declare it as 'T: equatable'
```

`==` and `!=` on a record or union call its `equals`, which the trait `equatable` derives from the fields when there is no `impl`. They work on every type except a type parameter without `equatable` or `ordered`, an opaque type that gives no `compared as` or `ordered as`, and a record or union with a field of such a type. The message names the field or the type parameter that blocks the comparison, and ends with the fix when there is one.

### values of type ... cannot be ordered

```qdx
record entry { points: i64, seen: bool }

fn main() -> i64 {
  if entry(points: 1, seen: true) < entry(points: 2, seen: false) { 1 } else { 0 }
}
```

```error
values of type 'entry' cannot be ordered with '<', '<=', '>' or '>=': field 'seen' has type 'bool', which has no 'ordered'
```

`<`, `<=`, `>` and `>=` work on every integer type, `bytes`, function values, a type parameter declared `ordered`, and a record, tuple, union, list or `vec` whose fields are all of such types, through the `order` that the trait `ordered` derives. `bool`, `entity`, SIMD vectors and worlds have no order. To sort by some fields only, compare those fields.

### condition of 'if' must be bool

```qdx
fn main() -> i64 { if 1 { 1 } else { 0 } }
```

```error
condition of 'if' must be bool but is i64
```

Numbers are not truth values. Write the comparison: `if n != 0`.

### 'else' branch must be ...

```qdx
fn main() -> i64 { if true { 1 } else { false } }
```

```error
'else' branch must be i64 but is bool
```

All branches of an `if` produce the same type. The type named first is what the first branch produced.

### value of ... must be ...

```qdx
fn main() -> i64 {
  let n: i64 = true;
  0
}
```

```error
value of 'n' must be i64 but is bool
```

A `let` with a written type was given a value of another type.

### result of ... must be ...

```qdx
fn main() -> i64 { true }
```

```error
result of 'main' must be i64 but is bool
```

The last line of the function body does not have the declared result type.

### takes ... argument(s) but was given ...

```qdx
fn add(a: i64, b: i64) -> i64 { a + b }

fn main() -> i64 { add(1) }
```

```error
'add' takes 2 argument(s) but was given 1
```

### argument of ... must be ...

```qdx
fn twice(n: i64) -> i64 { n * 2 }

fn main() -> i64 { twice(true) }
```

```error
argument of 'twice' must be i64 but is bool
```

### ... takes self, so it is called with a dot

```qdx
fn doubled(self: i64) -> i64 { self * 2 }

fn main() -> i64 { doubled(4) }
```

```error
'doubled' takes self, so it is called with a dot, as in value.doubled()
```

A function whose first parameter is `self` is called as `4.doubled()`. See [calls with `self`]({{< relref "language#calls-with-self" >}}).

### ... takes no self, so it is called as ...

```qdx
fn twice(n: i64) -> i64 { n * 2 }

fn main() -> i64 { 4.twice() }
```

```error
'twice' takes no self, so it is called as twice(...)
```

Only a function whose first parameter is `self` is called with a dot.

### ... takes self of type ..., which has a field named ...

```qdx
record square { side: i64, area: i64 }

fn area(self: square) -> i64 { self.side * self.side }

fn main() -> i64 { 0 }
```

```error
'area' takes self of type 'square', which has a field named 'area'
```

Otherwise `s.area` and `s.area()` would both be written for one `square` and mean different things. Rename the function or the field.

### ... is found by the type of the value before the dot, so it takes no address

```qdx
fn main() -> i64 { sha256_start@std/crypto/sha256().finished@std/crypto/sha256().len() }
```

```error
'finished' is found by the type of the value before the dot, so it takes no address, as in value.finished()
```

A dot call looks first in the directory that declares the type of its value, and `digest` is declared in `std/crypto/sha256`, so `finished` is already found there. Write `sha256_start@std/crypto/sha256().finished()`. See [calls with `self`]({{< relref "language#calls-with-self" >}}).

### the value before ... takes its type from this call

Say a directory `shapes` declares `pub record point { x: i64, y: i64 }` and `pub fn moved(self: point, dx: i64) -> point`, and a program declares its own `fn moved(self: point@shapes, dx: i64) -> i64` and calls it on a bare case:

```text
fn main() -> i64 { point(x: 1, y: 2).moved(3) }
```

```text
the value before '.moved' takes its type from this call, and 'shapes' declares its own 'moved', so give the value its type, as in point@shapes(...).moved(...)
```

`point(x: 1, y: 2)` has no type of its own, so the call is found by name and the program's `moved` gives the value its type. That type's directory also declares `moved`, and a dot call looks there first, so the call could mean either. Write the value with its address, and `shapes`'s `moved` is called.

When the directory the call is found in declares the name for more than one `self` type, nothing says which one the value is, so the value must have a type of its own, and a bare case from another directory is reported as unknown with its address suggested, as in `box@shapes`.

### ... is not declared for ...

```qdx
record point { x: i64, y: i64 }

record box { width: i64, height: i64 }

fn size(self: box) -> i64 { self.width * self.height }

fn main() -> i64 { point(x: 1, y: 2).size() }
```

```error
'size' is not declared for 'point'
```

A function that takes `self` belongs to its `self` type, and no directory the call looks in declares `size` for `point`. Declare `fn size(self: point) -> i64` beside the other, or call a function that `point` has.

### '?' works on a result or maybe, not ...

```qdx
fn main() -> i64 { 1? }
```

```error
'?' works on a result or maybe, not i64
```

Postfix `?` unwraps `result[T, E]` or `maybe[T]`.

### '?' cannot turn ... into ...

```qdx
union first_error { bad_first() }
union second_error { bad_second() }

fn step() -> result[i64, first_error] { err(error: bad_first()) }

fn main() -> result[i64, second_error] { ok(value: step()?) }
```

```error
'?' cannot turn 'first_error' into 'second_error': add a case with one 'first_error' field to 'second_error'
```

When `?` passes on a different error type, the enclosing function's error union must have a single case whose only field has that inner error's type.

### '?' on 'maybe[...]' cannot be used in a function returning 'result[...]'

```qdx
fn main() -> result[i64, bytes] {
  let m: maybe[i64] = missing();
  ok(value: m?)
}
```

```error
'?' on 'maybe[i64]' cannot be used in a function returning 'result[i64, bytes]': turn it into a result with '.ok_or(...)' first
```

Call `.ok_or(error)` to attach an error before applying `?`.

## Records and unions

### fields of ... must be named

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(3, 4).x }
```

```error
fields of 'point' must be named, as in point(field: value)
```

Write `point(x: 3, y: 4)`.

### ... is made with its fields named, so it takes no value before a dot

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { 1.point(x: 1, y: 2).x }
```

```error
'point' is made with its fields named, as point(field: value), so it takes no value before a dot
```

A record or union case is constructed directly as `point(x: 1, y: 2)`, never after a dot.

### a list is made with a case that has the field ...

```qdx
union list[T] { nil(), cons(first: T, rest: list[T]) }

fn main() -> i64 {
  let xs = [1];
  0
}
```

```error
a list is made with a case that has the field 'head', but 'list[T]' has none
```

List literals stand for the bare names `nil` and `cons`. When a directory declares its own `cons` case, it must have fields named `head` and `tail`.

### ... has no field ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1, z: 2).x }
```

```error
'point' has no field 'z'
```

The name after the record or case lists the fields it takes. Fields can be named in any order.

### field ... of ... is given more than once

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1, x: 2).x }
```

```error
field 'x' of 'point' is given more than once
```

### ... is missing field ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1).x }
```

```error
'point' is missing field 'y'
```

Every field gets a value when the record or case is made. There are no default values.

### field ... of ... must be ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: true, y: 1).y }
```

```error
field 'x' of 'point' must be i64 but is bool
```

### record ... has no field ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1, y: 2).z }
```

```error
record 'point' has no field 'z'
```

### only records have fields

```qdx
fn main() -> i64 {
  let n = 1;
  n.x
}
```

```error
only records have fields, but this is i64
```

A dot reads a field of a record. To get at the fields of a union value, use `match`. For the length of bytes, use `len`.

### 'with' updates a record, but this is ...

```qdx
fn main() -> i64 { (1 with { x: 2 }).x }
```

```error
'with' updates a record, but this is i64
```

### all fields of ... are updated

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { (point(x: 1, y: 2) with { x: 3, y: 4 }).x }
```

```error
all fields of 'point' are updated; write point(...) instead
```

When every field changes, make the record by its name instead of `with`.

### only unions can be matched

```qdx
fn main() -> i64 {
  match 1 {
    one() => 1
  }
}
```

```error
only unions can be matched, but this is i64
```

`match` works on union values. To choose by a number or a truth value, use `if`.

### is not a case of ...

```qdx
union light { red(), green() }

union shape { circle(radius: i64) }

fn main() -> i64 {
  match red() {
    red() => 1,
    circle(radius) => radius
  }
}
```

```error
'circle' is not a case of 'light'
```

An arm names a case of another union, or a name that is no case at all. There is no catch-all arm.

### case ... is matched more than once

```qdx
union light { red(), green() }

fn main() -> i64 {
  match red() {
    red() => 1,
    red() => 2,
    green() => 3
  }
}
```

```error
case 'red' is matched more than once
```

### match on ... is missing

```qdx
union light { red(), green(), blue() }

fn main() -> i64 {
  match red() {
    red() => 1,
    green() => 2
  }
}
```

```error
match on 'light' is missing: blue
```

Add an arm for every case listed. This is the error you get at each `match` after adding a case to a union.

### has ... field(s) but the pattern names ...

```qdx
union maybe_pair { pair(first: i64, second: i64), none() }

fn main() -> i64 {
  match none() {
    pair(a) => a,
    none() => 0
  }
}
```

```error
'pair' has 2 field(s) but the pattern names 1
```

A pattern gives one name for each field of the case. Write `_` for a field the arm does not use: `pair(a, _)`.

### a match has no catch-all arm

```qdx
union light { red(), green() }

fn main() -> i64 {
  match red() {
    red() => 1,
    _ => 0
  }
}
```

```error
a match has no catch-all arm: give an arm for every case
```

Write an arm for each case, here `green() => 0`. Then adding a case to the union shows every `match` that needs a new arm.

### '_' is not a name

```qdx
fn main() -> i64 {
  let _ = 1;
  0
}
```

```error
'_' is not a name: it only stands for a field a pattern ignores
```

To run an expression only for what it does, write it as a line of its own ending in `;`, without `let`.

### pattern names ... more than once

```qdx
union maybe_pair { pair(first: i64, second: i64), none() }

fn main() -> i64 {
  match none() {
    pair(a, a) => a,
    none() => 0
  }
}
```

```error
pattern names 'a' more than once
```

### pattern for ... must bind the same names as ...

```qdx
union pair { left(val: i64), right() }

fn main() -> i64 {
  match left(val: 1) {
    left(x) | right() => x
  }
}
```

```error
pattern for 'right' must bind the same names as 'left': missing 'x'
```

Every alternative joined by `|` in an arm must bind the same names (outside `_`) so the arm's body can read every bound variable regardless of which case matched.

### binder ... has type ... in ..., but type ... in ...

```qdx
union item { number(val: i64), truth(val: bool) }

fn main() -> i64 {
  match number(val: 1) {
    number(x) | truth(x) => 0
  }
}
```

```error
binder 'x' has type bool in 'truth', but type i64 in 'number'
```

Each variable bound across an arm's `|` alternatives must have the same concrete type in every alternative.

### 'others' cannot be combined with '|'

```qdx
trait bumped {
  fn bump(self) -> self derived { self }
}

union light { red(), green() }

impl bumped for light {
  fn bump(self: light) -> light {
    match self {
      red() | others => self
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'others' cannot be combined with '|'; write it as its own arm at the end of the match
```

### arm must be ...

```qdx
union light { red(), green() }

fn main() -> i64 {
  match red() {
    red() => 1,
    green() => true
  }
}
```

```error
'green' arm must be i64 but is bool
```

All arms of a `match` produce the same type.

## Type parameters

### type parameter ... of ... is not known here

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn main() -> i64 {
  let nothing = done();
  0
}
```

```error
type parameter 'T' of 'done' is not known here; write it in brackets after 'done'
```

Nothing around `done()` says what its `T` is. Write `done[i64]()`, or give the `let` a type: `let nothing: seq[i64] = done();`.

### takes ... type argument(s) but was given ...

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn first_of(items: seq) -> i64 { 0 }

fn main() -> i64 { 0 }
```

```error
'seq' takes 1 type argument(s) but was given 0
```

A type with type parameters is always written with its arguments: `seq[i64]`. The same message comes from brackets after a record or case name with the wrong number of types.

### type parameter ... is declared more than once

```qdx
record pair[A, A] { first: A, second: A }

fn main() -> i64 { 0 }
```

```error
type parameter 'A' is declared more than once
```

A type parameter that names a type is refused with `is already ...`, as `union seq[bytes]` gives `'bytes' is already a built-in type`.

### type parameter ... takes no type arguments

```qdx
union seq[T] { done(), more(head: T[i64], tail: seq[T]) }

fn main() -> i64 { 0 }
```

```error
type parameter 'T' takes no type arguments
```

### the type of [] is not known here

```qdx
fn main() -> i64 {
  let items = [];
  0
}
```

```error
the type of [] is not known here; give the let a type, as in let items: list[i64] = []
```

An empty list takes its item type from where it stands. Here nothing says what it holds.

### item ... of the list must be ...

```qdx
fn main() -> i64 {
  let items = [1, true];
  0
}
```

```error
item 2 of the list must be i64 but is bool
```

All items of a list have one type: the type the list's position asks for, or else the type of the first item. The same message comes from `[1] ++ ["a"]`, where the right side must be a list of the left side's type.

### ... calls itself with type arguments that are not smaller

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn deeper[T](x: T) -> i64 { deeper(more(head: x, tail: done())) }

fn main() -> i64 { deeper(1) }
```

```error
'deeper' calls itself with type arguments that are not smaller; pass its type parameters on unchanged, or a part of them
```

Each call to a generic function with new type arguments makes another copy of it. `deeper[i64]` would need `deeper[seq[i64]]`, which would need `deeper[seq[seq[i64]]]`, without end. A generic function that calls itself, directly or through other generic functions, passes its own type parameters on as they are, or a part of them, as `impl[T: shown] shown for list[T]` does when it shows each item of a `list[list[i64]]` as a `list[i64]`.

### ... cannot put a constraint on a type parameter

```qdx
union box[T: ordered] { box_of(value: T) }

fn main() -> i64 { 0 }
```

```error
'box' cannot put a constraint on a type parameter: only a function can
```

A record or union only holds its values. The functions that compare them ask for `ordered` or `equatable`.

### ... is not a trait

```qdx
fn first[T: sortable](a: T) -> T { a }

fn main() -> i64 { first(0) }
```

```error
'sortable' is not a trait
```

A constraint names a trait, which is declared with `trait`, such as `equatable` and `ordered`.

### ... is a trait, not a type

```qdx
trait shown {
  fn show(self) -> bytes
}

fn twice(value: shown) -> bytes { "" }

fn main() -> i64 { 0 }
```

```error
'shown' is a trait, not a type; a generic function asks for it as [T: shown]
```

A value always has one concrete type. Take any type that has the trait with a type parameter, as in `fn twice[T: shown](value: T)`.

### ... needs ... to have ..., but ... has no impl of it

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

fn main() -> i64 { true.show().len() }
```

```error
'show' needs 'self' to have 'shown', but 'bool' has no impl of it
```

A trait function, or a generic function with a constraint, is called with a type that has no `impl` of the trait. Write one, beside the trait or beside the type.

### ... needs ... to have ...; declare it as ...

```qdx
trait shown {
  fn show(self) -> bytes
}

fn twice[T](value: T) -> bytes { value.show() ++ value.show() }

fn main() -> i64 { 0 }
```

```error
'show' needs 'self' to have 'shown'; declare it as 'T: shown'
```

A generic function uses a trait function on its type parameter, so the parameter needs the trait as a constraint.

### the impl of ... for ... has no ...

```qdx
trait shown {
  fn show(self) -> bytes
  fn width(self) -> i64
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
the impl of 'shown' for 'i64' has no 'width'
```

An `impl` gives every function of its trait.

### ... has no function ...

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
  fn width(self: i64) -> i64 { 1 }
}

fn main() -> i64 { 0 }
```

```error
'shown' has no function 'width'
```

An `impl` holds only the trait's functions. Declare any other function outside it.

### ... in this impl must be written ...

```qdx
trait shown {
  fn show(self, width: i64) -> bytes
}

impl shown for i64 {
  fn show(self: i64, width: bool) -> bytes { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
'show' in this impl must be written fn show(self: i64, width: i64) -> bytes
```

Each function of an `impl` has the trait's parameter types and result, with `self` replaced by the type. A trait function with type parameters of its own, such as `fn fed[M: mixer](self, state: M) -> M`, keeps them in the `impl` in the same order and with the same constraints, and the message shows them as the trait names them.

### ... already has an impl for ...

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

impl shown for i64 {
  fn show(self: i64) -> bytes { "int" }
}

fn main() -> i64 { 0 }
```

```error
'shown' already has an impl for 'i64'
```

A type has at most one `impl` of each trait, so every call names one function.

### an impl for a generic type takes the type's parameters

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for list[i64] {
  fn show(self: list[i64]) -> bytes { "list" }
}

fn main() -> i64 { 0 }
```

```error
an impl for a generic type takes the type's parameters, as in impl[T] shown for list[T], but this one is for 'list[i64]'
```

One `impl` serves every instance of a generic type, so `list[i64]` and `list[bytes]` cannot have different ones. Write `impl[T: shown] shown for list[T]`, with whatever constraints the functions need.

### each type parameter of an impl appears once in its type

```qdx
trait shown {
  fn show(self) -> bytes
}

impl[T, U] shown for list[T] {
  fn show(self: list[T]) -> bytes { "list" }
}

fn main() -> i64 { 0 }
```

```error
each type parameter of an impl appears once in its type, as in impl[K, V] shown for map[K, V]
```

### impl ... needs ... to have ...

```qdx
trait shown {
  fn show(self) -> bytes
}

impl[T: shown] shown for list[T] {
  fn show(self: list[T]) -> bytes { "list" }
}

fn main() -> i64 { [true].show().len() }
```

```error
'impl shown for list[T]' needs 'T' to have 'shown', but 'bool' has no impl of it
```

A generic `impl` has the trait for a type only when its type arguments meet the `impl`'s constraints.

### an impl of ... belongs in the directory that declares ...

An `impl` written in a third directory, neither the trait's nor the type's, is refused, as is an `impl` for a built-in type outside the trait's directory. This keeps two directories from giving the same type two versions of one function.

```text
an impl of 'shown@texts' for 'point@shapes' belongs in the directory that declares 'shown@texts' or the one that declares 'point@shapes'
```

### an impl takes no 'pub'

```qdx
trait shown {
  fn show(self) -> bytes
}

pub impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
an impl takes no 'pub': it is visible wherever its trait and type are
```

### A function with an untyped 'self' needs a derived body

```qdx
fn doubled(self) -> i64 { 2 }

fn main() -> i64 { 0 }
```

```error
a function whose 'self' has no type is written once for every type that has no function of its own, so it needs a derived body, as in fn f(self) -> bytes derived { ... }
```

### 'self' can only be the first parameter

```qdx
trait sized {
  fn size(base: i64, self) -> i64
}

fn main() -> i64 { 0 }
```

```error
'self' can only be the first parameter
```

### ... has no impl of it, and cannot derive one

```qdx
trait shown {
  fn show(self) -> bytes derived {
    fold field in self from text = "" { text ++ field.value.show() }
  }
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

record tag { label: bool, size: i64 }

fn main() -> i64 { tag(label: true, size: 1).show().len() }
```

```error
'show' needs 'self' to have 'shown', but 'tag' has no impl of it, and cannot derive one: field 'label' has type 'bool', which has no 'shown'
```

A derived function serves a record or union only when every field type has the trait. The message names the first field that lacks it. Other reasons are an opaque type that gives no view, and `build self`, which makes only records, on a union.

### ... needs each field to have ...; write 'derived needs ...'

```qdx
trait shown {
  fn show(self) -> bytes
}

trait listed {
  fn listing(self) -> bytes derived {
    fold field in self from text = "" { text ++ field.value.show() }
  }
}

fn main() -> i64 { 0 }
```

```error
'show' needs each field to have 'shown'; write 'derived needs shown'
```

A field in a derived body is known to have only the trait being derived. Name the others it needs after `derived needs`.

### this closure captures ..., a ... with no ..., and ... is used on ...

```qdx
pub opaque record secret { value: i64 }

fn hider(s: secret) -> fn(i64) -> i64 { |x| x + s.value }

fn main() -> i64 {
  if hider(secret(value: 2)) == hider(secret(value: 2)) { 0 } else { 1 }
}
```

```error
this closure captures 's', a 'secret' with no 'equatable', and 'equatable' is used on 'fn(i64) -> i64' at
```

A trait used on a function type goes through the captured values of every closure that can reach that use (or every closure of that type for a trait such as `decoded`, which can construct any of them), since two closures are equal only when their captured values are. Here `==` compares two closures that each hold a `secret`, an opaque type with no `compared as` view, so it has no `equatable`. Give the captured type the trait, or capture a value that has it, as `let v = s.value;` before the closure lets it use `v` instead of `s`, or keep such closures out of values that reach the trait, since calling, passing and keeping one needs nothing of what it captures.

### ... takes a value apart by its type, so it is only for a trait's functions, in its derived body or an impl

```qdx
record point { x: i64, y: i64 }

fn total(p: point) -> i64 { fold field in p from sum = 0 { sum } }

fn main() -> i64 { 0 }
```

```error
'fold' takes a value apart by its type, so it is only for a trait's functions, in its derived body or an impl
```

`fold` and `build` appear only in a trait's functions, in its derived body or in an `impl`, so code that reads a type's fields one by one stays with the trait that needs it. The shape functions such as `case_index` only ask which case a value holds, so they work in any function.

### 'fold' and 'build' take apart a record, a union or a function value, and ... is none of them

```qdx
trait counted {
  fn count(self) -> i64
}

impl counted for i64 {
  fn count(self: i64) -> i64 { fold field in self from n = 0 { n + 1 } }
}

fn main() -> i64 { 5.count() }
```

```error
'fold' and 'build' take apart a record, a union or a function value, and 'i64' is none of them
```

An integer, `bool` or `bytes` has no fields to walk, so its `impl` reads the value itself.

### ... looks at the cases of ..., which is opaque

```qdx
fn counted[T](value: T) -> i64 { case_count[T]() }

fn main() -> i64 {
  let m: map[i64, i64] = empty_map();
  counted(m)
}
```

```error
'case_count' looks at the cases of 'map[i64, i64]', which is opaque, so its cases are hidden
```

A shape function in a generic function is worked out for each type it is copied for, and an opaque type keeps its cases to its own directory. `type_name` and `type_notes` are still allowed. Ask the type's directory for what you need, or compare it through its view.

### 'fold' goes through the fields of a value of the type being derived

```qdx
trait sized {
  fn size(self) -> i64 derived {
    fold field in 5 from total = 0 { total }
  }
}

fn main() -> i64 { 0 }
```

```error
'fold' goes through the fields of a value of the type being derived, but this is i64
```

### 'field' here has ...

```qdx
trait sized {
  fn size(self) -> i64 derived {
    fold field in self from total = 0 { field.width }
  }
}

fn main() -> i64 { 0 }
```

```error
'field' here has name, index, notes and value, not 'width'
```

A one-value `fold` and a `build like` give `name`, `index`, `notes` and `value`, a two-value `fold` gives `left` and `right` in place of `value`, and the other forms of `build` give `name`, `index` and `notes`. `field.type` is a type, written where a type goes.

### ... needs an 'else' block, takes no 'else' block here

```qdx
trait same {
  fn matches(self, other: self) -> bool derived {
    fold field in self, other from ok = true { ok }
  }
}

fn main() -> i64 { 0 }
```

```error
'fold' needs an 'else' block for the case it cannot follow
```

A two-value `fold` and a `build self case` need an `else` block for when two values hold different cases or no case has that index. A one-value `fold`, `build self` and `build like` always have the fields they walk, so adding `else` there says `'fold' takes no 'else' block here` or `'build' takes no 'else' block here`.

### 'field.type' is a type, so it is written where a type goes

```qdx
trait read {
  fn read_from(input: bytes) -> part[self, bytes] derived {
    build self from rest = input {
      let t = field.type;
      part(value: decode[i64](rest).unwrap().value, state: rest)
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'field.type' is a type, so it is written where a type goes, as in decode[field.type](input)
```

`field.type` names the type of the field a `build` is making, so it goes only in type brackets or annotations, not as a value.

### 'others' is only the last arm of a match in an impl

```qdx
trait renamed {
  fn rename(self) -> self derived {
    let rebuilt = build like self from n = 0 { part(value: field.value.rename(), state: n) };
    rebuilt.value
  }
}

impl renamed for i64 {
  fn rename(self: i64) -> i64 { self }
}

union term { name(value: i64), number(value: i64) }

impl renamed for term {
  fn rename(self: term) -> term {
    match self {
      others => derived self.rename(),
      name(value) => self
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'others' is only the last arm of a match in an impl, where it calls the derived version of the function
```

### an 'others' arm calls the derived version of its function

```qdx
union term { name(text: bytes), number(value: i64) }

fn first(t: term) -> i64 {
  match t {
    number(value) => value,
    others => derived t.first()
  }
}

fn main() -> i64 { 0 }
```

```error
an 'others' arm calls the derived version of its function, but only a function in an impl has one
```

The same message, with its own reason, comes when the arm is written without `derived` and a call of the same function, when the type cannot have the derived version, for example because a field type lacks the trait, or when the `match` is on neither `self` nor a field of `self` whose type is a union.

### component ... cannot take type parameters

```qdx
component box[T] { value: T }

fn main() -> i64 { 0 }
```

```error
component 'box' cannot take type parameters
```

A world stores each component's fields as words of known kinds, so a component's field types are fixed.

## Modules

### ... is not pub

```qdx
fn main() -> i64 { create_file@std/io("out.txt", mode_plain@std/io) }
```

```error
'create_file' in std/io is not pub
```

The name exists in that directory, but only for that directory's own files. Mark the declaration `pub` if other directories should use it.

A dot call with an address finds the function for the type of its value, so the message names that type when only the function for it is private, as in `'size' for 'strip@sizes' in sizes is not pub`.

### ... is part of the language in core, so it takes no address

```qdx
fn fed[H: hasher@core](state: H) -> H { state }

fn main() -> i64 { 0 }
```

```error
'hasher' is part of the language in core, so it takes no address, as in hasher
```

A name in `core` is always written bare. A directory that declares the same name uses its own in its own code.

### ... is not declared in ...

```qdx
fn main() -> i64 { read_lines@std/io("a.txt").len() }
```

```error
'read_lines' is not declared in std/io
```

The directory in the address has no such name. Search it for the declaration: `pub fn read_file`.

### no root ... in this workspace

```qdx
fn main() -> i64 { step@nowhere/physics(1) }
```

```error
no root 'nowhere' in this workspace
```

An address is a path from the workspace, the directory the compiler runs in, and its first part must be a directory there. Run the compiler from the workspace, and check the spelling. `build` is never a root.

### no directory ... in ...

```qdx
fn main() -> i64 { step@std/nowhere(1) }
```

```error
no directory 'nowhere' in std
```

The root exists, but the rest of the path does not lead to a directory.

### ... is neither a directory nor a .qdx file

```text
'game.txt' is neither a directory nor a .qdx file
```

`qdx build`, `qdx run` and `qdx test` take a directory or one source file ending in `.qdx`.

### an address is a directory path of lowercase names

```qdx
fn main() -> i64 { step@Engine(1) }
```

```error
an address is a directory path of lowercase names after '@', as in step@engine/physics
```

Each part of an address starts with a lowercase letter and holds lowercase letters, digits and `_`. No space comes between the name, the `@` and the path.

### ... is pub, but uses the private type ...

```qdx
record secret { code: i64 }

pub fn opened() -> secret { secret(code: 7) }

fn main() -> i64 { opened().code }
```

```error
'opened' is pub, but uses the private type 'secret'
```

Another directory could call `opened` but could not name what it returns. Mark the type `pub` too, or keep the function private. The fields of a `pub opaque` type may use private types, because no other directory sees them.

### directories depend on each other

Say three directories `cycle_a`, `cycle_b` and `cycle_c` use each other in a circle, where `a` calls a function of `b`, `b` uses a record of `c`, and `c` calls a function of `a`. A program that uses `start@cycle_a` is refused with:

```text
directories depend on each other:
cycle_a uses 'step' from cycle_b at cycle_a/a.qdx:1:35
cycle_b uses 'carry' from cycle_c at cycle_b/b.qdx:5:1
cycle_c uses 'finish' from cycle_a at cycle_c/c.qdx:3:40
```

No directory may depend on itself, directly or through others. Each line names one use that makes a step. Move what both sides need into a directory of its own that both use, or move the declarations into one directory.

### expected 'fn', ... after 'pub'

```qdx
pub let answer = 42

fn main() -> i64 { 0 }
```

```error
expected 'fn', 'record', 'union', 'component', 'world', 'const' or 'trait' after 'pub' but found keyword 'let'
```

`pub` goes only before a top-level declaration.

### is declared in core, so the root of std cannot declare it too

```text
std/stop.qdx
  pub fn panic(message: bytes) -> never { raw_stop(message) }
```

```text
error: 'panic' is declared in core, so the root of std cannot declare it too
```

A bare name is looked up in `core` before the root of `std`, so a `pub` name there that repeats one in `core` would never be found. Give it another name, or move it into a subdirectory of `std`, where its address keeps it apart.

## Tests

### a test follows the function it checks

```qdx
record pair { left: i64 }

test lonely { 1 == 1 }

fn main() -> i64 { 0 }
```

```error
a test follows the function it checks
```

A [test]({{< relref "language#tests" >}}) belongs to the function just above it. Move it under that function's body or its other tests.

### test ... does not call ..., the function it belongs to

```qdx
fn double(n: i64) -> i64 { n * 2 }
test doubles { 2 == 2 }

fn main() -> i64 { 0 }
```

```error
test 'doubles' does not call 'double', the function it belongs to
```

A test checks its function, so its body calls it. A test that checks only the library or the language has no place in the program. If the test belongs to another function, move it under that one.

### the claim of test ... does not use the result of ...

```qdx
fn double(n: i64) -> i64 { n * 2 }
test ignores_it { let x = double(1); 2 == 2 }

fn main() -> i64 { 0 }
```

```error
the claim of test 'ignores_it' does not use the result of 'double'
```

The claim must depend on the call, directly or through `let`s, or it would hold whatever the function does.

### test ... must produce bool

```qdx
fn double(n: i64) -> i64 { n * 2 }
test counts { double(1) }

fn main() -> i64 { 0 }
```

```error
test 'counts' must produce bool, or be declared with stops "message"
```

Write what the value should be, as in `double(1) == 2`. For a function that should stop the program, declare the test with `stops` and the message.

### 'or' cannot join the parts of a claim

```qdx
fn double(n: i64) -> i64 { n * 2 }
test either { double(1) == 2 or double(2) == 4 }

fn main() -> i64 { 0 }
```

```error
'or' cannot join the parts of a claim; write one test for each case
```

A claim that holds one way or another does not pin a rule. Each case gets its own test and name.

### a claim is comparisons and calls joined with 'and'

```qdx
fn double(n: i64) -> i64 { n * 2 }
test branches { if double(1) == 2 { true } else { false } }

fn main() -> i64 { 0 }
```

```error
a claim is comparisons and calls joined with 'and'; move anything else into a let or a function
```

The claim has one shape so a failure can be reported part by part. Branches and other work go in a `let` before it, or in a function.

### a claim's parts are joined by 'and' without parentheses

```qdx
fn double(n: i64) -> i64 { n * 2 }
test grouped { double(1) == 2 and (double(2) == 4 and double(3) == 6) }

fn main() -> i64 { 0 }
```

```error
a claim's parts are joined by 'and' without parentheses; remove the parentheses
```

The parts of a claim are what stands between its `and`s, as written. Parentheses around some of them would make that group one part, and a failure inside it could not say which comparison failed. `and` gives the same result however it is grouped, so the parentheses add nothing.

### a test's claim is its value

```qdx
fn double(n: i64) -> i64 { n * 2 }
test checks { expect(double(1) == 2); double(1) == 2 }

fn main() -> i64 { 0 }
```

```error
a test's claim is its value; write the condition as the claim, not inside 'expect'
```

### ... is a test

```qdx
fn double(n: i64) -> i64 { n * 2 }
test doubles_one { double(1) == 2 }

fn main() -> i64 { if doubles_one() { 1 } else { 0 } }
```

```error
'doubles_one' is a test; tests are run by the test runner, not called
```

## Opaque types

### the cases of ... are not visible outside ...

```qdx
fn main() -> i64 {
  match empty_map[i64, i64]() {
    map_leaf() => 0,
    map_node(key, value, height, left, right) => 1
  }
}
```

```error
the cases of 'map' are not visible outside core, because it is opaque
```

An [opaque type]({{< relref "language#opaque-types" >}}) can be made, matched and read only in its own directory. The same message, with `fields`, comes from making, reading or updating an opaque record outside its directory. Use the functions its directory makes `pub`.

### ... is opaque and gives no 'compared as'

```qdx
pub opaque record reading { value: i64 }

fn main() -> i64 {
  if reading(value: 1) == reading(value: 1) { 1 } else { 0 }
}
```

```error
values of type 'reading' cannot be compared with '==' or '!=': 'reading' is opaque and gives no 'compared as' or 'ordered as' view
```

An opaque type is compared only the way its directory says. Without `compared as` or `ordered as`, it cannot be compared at all. With `compared as` but not `ordered as`, it can be compared but not ordered, and the message ends with `gives 'compared as' but no 'ordered as'`.

### 'compared as' needs a function ...

```qdx
pub opaque record reading compared as wrong { value: i64 }

fn wrong(a: i64) -> i64 { a }

fn main() -> i64 { 0 }
```

```error
'compared as' needs a function of this directory with no constraints, taking one 'reading' and returning a type with ==
```

The function after `compared as` or `ordered as` takes one value of the type, has the same type parameters as the type with no constraints, and returns a type that can be compared, or ordered for `ordered as`. When the name is not a function of the directory at all, the message is `'compared as' names 'nothing', which is not a function of this directory`.

### 'compared as' is only for an opaque type

```qdx
pub record reading compared as value_of_reading { value: i64 }

fn value_of_reading(r: reading) -> i64 { r.value }

fn main() -> i64 { 0 }
```

```error
'compared as' is only for an opaque type; a plain type is compared by its fields
```

### 'opaque' needs 'pub'

```qdx
opaque record reading { value: i64 }

fn main() -> i64 { 0 }
```

```error
'opaque' needs 'pub' before it: a private type is already hidden outside its directory
```

## Constants

### constant ... must be made of literals, other constants and operators

```qdx
const size = width()

fn width() -> i64 { 4 }

fn main() -> i64 { size }
```

```error
constant 'size' must be made of literals, other constants and operators
```

The compiler works out a constant without running the program, so it cannot call a function, build a record, or use `if` or `match`. Make it a function instead: `fn size() -> i64 { width() }`.

### constant ... is defined in terms of itself

```qdx
const a = b + 1

const b = a

fn main() -> i64 { a }
```

```error
constant 'a' is defined in terms of itself
```

Follow the names from the constant in the message. One of them must be a value that does not lead back to it.

### constant ... divides by zero

```qdx
const parts = 0

const share = 100 / parts

fn main() -> i64 { share }
```

```error
constant 'share' divides by zero
```

`%` by zero gives the same message.

### constant ... shifts by a negative count

```qdx
const step = 0 - 1

const moved = 1 << step

fn main() -> i64 { moved }
```

```error
constant 'moved' shifts by a negative count
```

`<<`, `>>` and `>>>` take a count of 0 or more. Constants are computed with arbitrary precision: `<<` computes exact results up to a shift count of 4096 and stops with `constant '...' shifts by too large a count` above that (for a non-zero left side); `>>` gives 0 or -1 once the count reaches the number's own bit length; and `>>>` on a negative constant stops with `constant '...' cannot use '>>>' on a negative number, because a constant has no width`.

### cannot embed ...

```qdx
const greeting = embed("greeting.txt")

fn main() -> i64 { greeting.len() }
```

```error
cannot embed 'greeting.txt': no such file
```

The path is relative to the directory of the file that holds the constant, not to where the compiler runs. A path that names a directory says `it is a directory` instead.

### embed path must stay inside the directory of its file

```qdx
const settings = embed("../settings.txt")

fn main() -> i64 { settings.len() }
```

```error
embed path must stay inside the directory of its file, but is '../settings.txt'
```

A path may not start with `/` or contain `..`. Move the file next to the source, or below it.

### embed takes one bytes value

```qdx
const page = embed(4096)

fn main() -> i64 { page.len() }
```

```error
embed takes one bytes value made of literals and constants: the file's path
```

### embed can only be used in a constant

```qdx
fn main() -> i64 { embed("greeting.txt").len() }
```

```error
embed can only be used in a constant
```

A file is read once, when the program is compiled. Name its contents with a `const`.

## Worlds

### field ... of component ... is ...; a component holds i64, bool and entity

```qdx
component tag { name: bytes }

fn main() -> i64 { 0 }
```

```error
field 'name' of component 'tag' is bytes; a component holds i64, bool and entity
```

Keep text and other records outside the world, and store an integer (`u8` to `u64`, `i8` to `i64`), `bool` or `entity` that leads to them.

### world ... names ..., which is not a component

```qdx
record pos { x: i64 }

world w keeps 2 { pos }

fn main() -> i64 { 0 }
```

```error
world 'w' names 'pos', which is not a component
```

A world lists components only. Declare `pos` with `component` instead of `record`.

### world ... names ... more than once

```qdx
component a { x: i64 }

world w keeps 2 { a, a }

fn main() -> i64 { 0 }
```

```error
world 'w' names 'a' more than once
```

### world ... must keep at least 1 version

```qdx
component a { x: i64 }

world w keeps 0 { a }

fn main() -> i64 { 0 }
```

```error
world 'w' must keep at least 1 version
```

### world ... can keep at most 110 versions

```qdx
component a { x: i64 }

world w keeps 111 { a }

fn main() -> i64 { 0 }
```

```error
world 'w' can keep at most 110 versions
```

The kept versions are listed in one page of the world's storage, which has room for 110.

### has more than 63 components, has more than 255 fields

A world lists at most 63 components, and a component listed by a world has at most 255 fields. The messages are `world 'w' has more than 63 components` and `component 'wide' has more than 255 fields`. Split the world or the component.

### ... is a world; make one with ..._new()

```qdx
component a { x: i64 }

world w keeps 2 { a }

fn main() -> i64 {
  let v = w();
  0
}
```

```error
'w' is a world; make one with w_new()
```

A world has no fields to fill in. `w_new()` makes an empty one.

## Ambients and mutability

### uses ambient ... which is not bound by any 'with'

```qdx
ambient depth: i64

fn main() -> i64 { depth }
```

```error
'main' uses ambient 'depth' which is not bound by any 'with'
```

Bind the ambient with `with depth = ... { ... }` (or `with mut` for an `ambient mut`) around the call. A `test` gets the same error for any ambient it uses without binding it, apart from a capability, which has its own message below.

### uses the capability ..., which a test is not given

```qdx
fn greet() -> i64 { print("hi\n") }

test greet_writes_nothing_back { greet() == 0 }

fn main() -> i64 { greet() }
```

```error
test 'greet_writes_nothing_back' uses the capability 'io', which a test is not given
```

A test reaches the OS through its subject, here through `print`, which asks for `io`. A test runs in a known state, so test the part of the subject that works on values, and keep the part that reads or writes in a function that `main` calls. A test that reaches `arg` or `arg_count` gets the same message for the capability `arguments`, since a test gives the same result on every run, so pass the value the function needs as a parameter instead.

### is a capability that only main is given, so 'with' cannot bind it

```qdx
fn shout() -> i64 { with io = () { print("granted\n") } }

fn main() -> i64 { shout() }
```

```error
'io' is a capability that only main is given, so 'with' cannot bind it
```

A capability such as `io` is a permission, so no code can grant it to itself. Declare it in `using` on a `pub fn` and let the call reach it from `main`, which holds every capability.

### runs code outside the program, so the ambient it names in 'using' must be a capability of type ()

```qdx
ambient depth: i64

extern qdx {
  fn raw_args() -> i64 using (depth)
}

fn main() -> i64 { with depth = 1 { raw_args() } }
```

```error
'raw_args' runs code outside the program, so the ambient it names in 'using' must be a capability of type ()
```

A function in an [`extern qdx` block]({{< relref "language#ambients-and-let-mut" >}}) gives a result that can change between two runs of the same program, so it has to stand behind a capability, which a test is never given. A test can bind an ambient such as `depth` itself, so naming one does not keep the call out of tests. Name a capability such as `io` or `arguments` instead. A function that names nothing in `using` is refused while parsing, with `'raw_args' runs code outside the program, so it must name the capability it needs in 'using'`, and so is one with a body or type parameters, since the compiler provides the body.

### is in an 'extern qdx' block, but the compiler provides no such primitive

```qdx
extern qdx {
  fn raw_poke(at: i64, value: i64) -> i64 using (io)
}

fn main() -> i64 { 0 }
```

```error
'raw_poke' is in an 'extern qdx' block, but the compiler provides no such primitive
```

An `extern qdx` block declares only the primitives whose result can change between runs, which are `raw_kernel_call`, `raw_args`, `raw_arg_count` and `raw_arg`. Every other built-in, `raw_poke` among them, computes only from its arguments and the memory the program made, so it needs no capability and is called directly.

### pub fn ... uses ambient ... without declaring 'using (...)'

```qdx
ambient depth: i64

pub fn current() -> i64 { depth }

fn main() -> i64 { with depth = 1 { current() } }
```

```error
pub fn 'current' uses ambient 'depth' without declaring 'using (depth)'
```

List every ambient a `pub fn` reaches and does not bind itself in `using (...)`. Conversely, declaring an ambient that is never used says `pub fn '...' declares unused ambient '...' in 'using'`, and an `impl` function cannot use an ambient not declared on its trait (`impl function '...' uses ambient '...' not declared on trait '...'`). A function that uses an ambient cannot be taken as a function value, and a closure cannot mutate an `ambient mut`.

### cannot assign to immutable binding / read-only ambient

```qdx
fn main() -> i64 {
  let x = 1;
  x = 2;
  x
}
```

```error
cannot assign to immutable binding 'x'; declare it with 'let mut'
```

Only `let mut` bindings and `ambient mut` declarations can be assigned with `=`. Assigning to a read-only `ambient` says `cannot assign to read-only ambient '...'`, binding an `ambient mut` with plain `with` says `mutable ambient '...' must be bound with 'with mut'` (and the reverse for a read-only ambient), and capturing a `let mut` variable in a closure says `a closure cannot capture mutable variable '...'`.

## Closures, tuples, notes, `?`, `refuse` and SIMD

### a closure takes its parameter and result types from the function type expected

```qdx
fn main() -> i64 {
  let f = |x| x + 1;
  f(1)
}
```

```error
a closure takes its parameter and result types from the function type expected where it is written
```

Give the `let` a function type, such as `let f: fn(i64) -> i64 = |x| x + 1;`, or pass the closure directly to a function parameter whose type is known. Calling a non-function value says `cannot call a value of type '...'`, and calling a function value with the wrong number of arguments says `function of type '...' takes ... argument(s) but was given ...`.

### tuple index out of range

```qdx
fn main() -> i64 {
  let pair = (1, 2);
  pair.2
}
```

```error
tuple '(i64, i64)' has 2 element(s), so it has no element .2
```

Tuple positions count from `.0`. Indexing a non-tuple with `.0` says `cannot index element .0 on non-tuple type '...'`. Writing `vec` without one type argument says `'vec' takes 1 type argument, as in vec[i64]`.

### notes and 'refuse'

```qdx
#[flag]
fn helper() -> i64 { 0 }

fn main() -> i64 { helper() }
```

```error
notes can only be attached to main, a record, a union, a union case or a field
```

`#[...]` cannot be empty (`a note list cannot be empty`), goes before `pub` (`notes go before 'pub', as in #[...] pub record ...`), and its integer values must fit in `i64`. `refuse(message)` is only allowed inside a derived body or an `impl` (`'refuse' can only be used in a derived body or an impl`), and its message must be known at compile time (`the message of 'refuse' must be known at compile time`).

### notes on main

```qdx
#[name = "mosaic", version = "1.2.beta"]
fn main() -> i64 { 0 }
```

```error
note 'version' on main is one to four numbers between dots, each at most 65535, as in 1.2.0
```

The notes on `main` name the program in its executable, and the compiler reads them. A note there is `name` or `version` (`a note on main is 'name' or 'version'`), each at most once (`'name' is noted twice on main`), both together (`main notes 'name' without 'version': give both`), and each bytes (`note 'name' on main is bytes, as in #[name = "..."]`). A name is printable ASCII without `"` or `\` (`note 'name' on main is printable ASCII, without '"' or '\'`). Only the program's own directory names it (`notes on main are read only in the program's own directory`).

### '?' requires this function to return a result or maybe

```qdx
fn main() -> i64 {
  let x = found(value: 1)?;
  x
}
```

```error
'?' on 'maybe[i64]' requires this function to return a maybe, but it returns i64
```

Change the enclosing function's return type to `result[T, E]` or `maybe[T]` to match the operand of `?`, or handle the `err`/`missing` case with `match`.

### values of type ... do not support ...

```qdx
fn main() -> i64 {
  let a = u8x32_splat(1);
  let b = a * a;
  i64(b.lane(0))
}
```

```error
values of type 'u8x32' do not support '*'
```

`*` works on 16-bit and 32-bit SIMD vectors, and shifts work on 16-, 32- and 64-bit SIMD vectors; `/` and `%` are not defined on SIMD vectors.

## Code for each OS

### a 'target os' block has no branch for ...

```qdx
target os { }

fn main() -> i64 { 0 }
```

```error
a 'target os' block has no branch for linux, windows: give a branch for every OS
```

A [`target os` block]({{< relref "language#code-for-each-os" >}}) has a branch for each OS the compiler builds for, and the message names the ones it lacks. Add a branch for each, holding that OS's version of the declarations.

### a 'target os' block has no catch-all branch

```qdx
target os {
  _ => {
    const path_separator = "/"
  }
}

fn main() -> i64 { 0 }
```

```error
a 'target os' block has no catch-all branch: give a branch for every OS
```

A branch for any other OS would hide the OSes that need code of their own. Name each OS.

### no OS named ...

```qdx
target os {
  linux => {
    const path_separator = "/"
  },
  macos => {
    const path_separator = "/"
  }
}

fn main() -> i64 { 0 }
```

```error
no OS named 'macos': the compiler targets linux, windows
```

The branch names an OS the compiler cannot build for. Remove it, or check the spelling against the OSes the message lists.

### has two branches in this 'target os' block

```qdx
target os {
  linux => {
    const path_separator = "/"
  },
  linux => {
    const line_end = "\n"
  }
}

fn main() -> i64 { 0 }
```

```error
'linux' has two branches in this 'target os' block
```

Each OS has one branch in a block. Put the declarations of both into one branch.

### a 'target os' block sits at the top level of a file

```qdx
target os {
  linux => {
    target os {
      linux => {
        const path_separator = "/"
      }
    }
  }
}

fn main() -> i64 { 0 }
```

```error
a 'target os' block sits at the top level of a file, not inside another
```

A branch already holds the declarations of one OS. Move the inner block's declarations into the branch.

### is declared only in a branch for ...

```qdx
target os {
  linux => {
    fn page_size_hint() -> i64 { 4096 }
  },
  windows => { }
}

fn main() -> i64 { page_size_hint() }
```

```error
'page_size_hint' is declared only in a branch for linux, so code outside such a branch cannot use it
```

Every build checks the program for every OS, so code outside a branch, or in a branch for another OS, can use only what that OS declares too. Declare the name in every branch, or call it only from the branch that declares it.

### runs a Linux system call, so it cannot be built for ...

```text
'raw_kernel_call' runs a Linux system call, so it cannot be built for x86_64-windows
```

Raised when a program built with `--target x86_64-windows` reaches `raw_kernel_call`, which has no meaning on Windows. The position is the call. A function of `std` that reaches the OS, such as `print` or `read_file@std/io`, uses the Windows branch of its `target os` block when built for Windows, so it never meets this. Until that branch is written it stops while running instead, as in `std/sys/fs: 'standard_output' is not built for Windows yet`.

### is not built for ... yet

```text
'raw_arg_count' is not built for x86_64-windows yet
```

Raised when a program built with `--target x86_64-windows` reaches `raw_arg_count` or `raw_arg`, directly or through `arg_count` and `arg`, since a Windows program cannot read its arguments yet. The position is the call.

## From a running program

A program that stops because of an error writes one line to standard error and exits with status 1.

### division by zero

```qdx
fn average(sum: i64, rounds: i64) -> i64 { sum / rounds }

fn main() -> i64 { average(17, 0) }
```

```stops
1:48: error: division by zero
```

Raised by `/` and `%` when the right side is zero. The position is the operator in the source. Check the divisor before dividing.

### shift count is negative

```qdx
fn moved(value: i64, by: i64) -> i64 { value << by }

fn main() -> i64 { moved(1, 0 - 3) }
```

```stops
1:46: error: shift count is negative
```

Raised by `<<`, `>>` and `>>>` when the count is below zero. The position is the operator in the source. A count of the left operand's bit width or more (8 for `u8`/`i8`, 16 for `u16`/`i16`, 32 for `u32`/`i32`, 64 for `u64`/`i64`) does not stop: it gives 0, or -1 for a negative signed value under `>>`.

### outside the bytes, outside the arguments

```qdx
fn main() -> i64 { i64("abc".byte_at(3)) }
```

```stops
1:30: error: byte_at: index is outside the bytes
```

Raised by the built-ins that take a position or a byte value. The position is the call in the source.

| Message | From |
| --- | --- |
| `byte_at: index is outside the bytes` | `byte_at`, when the index is negative or not less than the length |
| `u16_le_at: index is outside the bytes`, and the same for `u32_le_at` and `u64_le_at` | the readers, when the index is negative or the bytes it reads run past the length |
| `u8x32_le_at: offset is outside the bytes`, and the same for each vector type's reader | the vector readers, when the offset is negative or the 32 bytes they read run past the length |
| `slice: range is outside the bytes` | `slice`, when `start` is negative, `start` is after `end`, or `end` is past the length |
| `arg: index is outside the arguments` | `arg`, when the index is negative or not less than `arg_count()` |
| `at: index is outside the vec`, `with_at: index is outside the vec` | `vec.at` and `vec.with_at`, when the index is negative or not less than the length |
| `truncated: length is outside the vec` | `vec.truncated`, when the new length is negative or greater than the length |
| `vec_with_capacity: capacity is negative` | `vec_with_capacity`, when the capacity is below zero |
| `lane: index is outside the vector` | SIMD `lane`, when the lane index is negative or not less than the vector's lane count |
| `shift: count is negative` | SIMD shifts, when the shift count is below zero |
| `expect: the condition is false` | `expect`, when its argument is `false` |
| `function_at` / `function_hash_at` bounds or closure error | `function_at` or `function_hash_at`, when the index is out of range or `function_at` points at a closure |

Check the index against `len` or `arg_count()` first.

### out of memory

```text
error: out of memory
```

Raised when the program needs more heap and the kernel will not give it, for example because of a limit set with `ulimit -d`. It has no position, because any allocation can raise it. Keep less: wrap work in a [region]({{< relref "language#regions" >}}) so its memory is given back.

### this program needs an x86-64-v3 processor and Linux 5.14 or later

```text
error: this program needs an x86-64-v3 processor and Linux 5.14 or later
```

Raised when the processor executes an x86-64-v3 instruction it does not support (handled via `SIGILL`), or when a library call such as `run_image@std/process` asks for a Linux 5.14+ system call the kernel lacks (`error_no_such_call@std/os/linux`). The text is `older_machine@std/os/linux`. A program built for `x86_64-windows` says `Windows 10 1809` in place of `Linux 5.14`, and stops with it when it starts on an older Windows build, or when the processor cannot run an AVX instruction.

### unknown target

```text
error: unknown target 'aarch64-linux'
qdx builds for x86_64-linux, x86_64-windows
```

Raised by `qdx build` and `qdx run` when `--target` names a target the compiler cannot build for, with exit status 2. The second line lists the ones it can.

### Messages from the library

A library function that cannot do what it was asked calls `panic`. These messages have no position.

| Message | From |
| --- | --- |
| `unwrap on err: ...` | `result.unwrap`, showing the unwrapped error |
| `unwrap on missing` | `maybe.unwrap` |
| `error: ...` | `main` returning `result[i64, E]` with `err`, showing the error |
| `write failed` | `print` when writing to standard output fails |
| `sliced: range is outside the vec` | `vec.sliced`, when `start` or `end` is outside `0..len` |

```qdx
fn main() -> i64 { "12a".parse().unwrap() }
```

```stops
unwrap on err: invalid_digit(at: 2)
```

### Stopping with no message

Two mistakes end a program without a message, because the operating system stops it first.

- **A call chain too deep for the stack.** A function that calls itself other than in last position, a very large number of times. Carry the result in a parameter so the call is last. See [repetition]({{< relref "language#repetition" >}}).
- **A wrong address given to a `raw_` function.**
