---
title: Types
weight: 3
---

Messages about a value whose type does not fit where it is used, and about calls with the wrong arguments.

## operand must be ...

```qdx
fn main() -> i64 { 1 + true }
```

```error
right operand must be an integer type but is bool
```

An operator was given the wrong type, on its left or right side. Arithmetic takes two integers or two floats of one type (or two SIMD vectors of one type for `+`, `-`, and 16-/32-bit `*`), so `1.5 + 1` is refused and written `1.5 + 1.0`. An operator floats do not have, as in `1.5 % 1.0`, says `values of type 'f64' do not support '%'`. A comparison the machine makes takes two values of one type, and its right side must have the type of its left. `and` and `or` take `bool`. `++` takes two `bytes` or two `string`s, and on any other type it calls that type's `append`, as two lists or `Vec`s of one type have. With a left side that has neither, it says `left operand of '++' must be a string, bytes or a type with 'append', but is ...`. Where one of `string` and `bytes` is needed and the other is given, the message ends with the conversion to write.

## operand of 'not' or '-' must be ...

```qdx
fn main() -> i64 { if not 1 { 1 } else { 0 } }
```

```error
operand of 'not' must be bool but is i64
```

`not` takes a `bool`, `-` before a value takes an integer or float type or a type with `Negate`, and `~` takes an integer or SIMD vector type or a type with `BitNot`. On a `bool`, `~` says `'~' works on integers, not bool. For truth values write 'not'`.

## values of type ... cannot use ...

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { (Point(x: 1, y: 2) + Point(x: 3, y: 4)).x }
```

```error
values of type 'Point' cannot use '+': it has no impl of 'Add'
```

An operator on a type the machine does not handle calls the function of its trait in `std/ops`, and this type has no `impl` of it. Arithmetic and bit operators are never derived from the fields, so the type's directory writes the `impl`, as in `impl Add for Point`. On a type parameter the message ends with the constraint to declare.

## ... has no impl of ... with a right side of ...

```qdx
record Instant { at: i64 }

record Duration { length: i64 }

impl Add[Duration, Instant] for Instant {
  fn add(self: Instant, other: Duration) -> Instant { Instant(at: self.at + other.length) }
}

fn main() -> i64 { (Instant(at: 1) + Instant(at: 2)).at }
```

```error
'Instant' has no impl of 'Add' with a right side of 'Instant', so '+' cannot add two of them
```

The left side's type has `impl`s of the operator's trait, but none takes the type of the right side. Add an `impl` for that right side, or convert the right side to a type one of them takes. When the right side is a literal that more than one `impl` takes, the message says it fits them alike, and the literal needs a type, as in `f32(3.0)`.

## works on integers, not bool

```qdx
fn main() -> i64 { if true & false { 1 } else { 0 } }
```

```error
'&' works on integers, not bool. For truth values write 'and'
```

The bit operators take integers or SIMD vectors of one type. For two `bool`s, `&` is `and`, `|` is `or`, and `^` is `!=`. `and` and `or` also skip their right side when the left decides the result.

## values of type ... cannot be compared

```qdx
#[derive(Equal)]
record Box[T] { value: T }

fn same[T](a: Box[T], b: Box[T]) -> bool { a == b }

fn main() -> i64 { 0 }
```

```error
values of type 'Box[T]' cannot be compared with '==' or '!='. Declare it as 'T: Equal'
```

`==` and `!=` on a record or union call its `equals`, which comes from the trait `Equal`. A type gets it from `#[derive(Equal)]`, which compares the fields, or from an `impl` of its own. A type parameter needs the constraint `Equal`. The message names the field or the type parameter that blocks the comparison, and ends with the fix when there is one.

## values of type ... cannot be ordered

```qdx
record Entry { points: i64, seen: bool }

fn main() -> i64 {
  if Entry(points: 1, seen: true) < Entry(points: 2, seen: false) { 1 } else { 0 }
}
```

```error
values of type 'Entry' cannot be ordered with '<', '<=', '>' or '>=': it has no impl of 'Order'
```

`<`, `<=`, `>` and `>=` work on every integer and float type, `bytes`, `string`, `char`, function values, a type parameter declared `Order`, and a tuple, list or `Vec` whose items have an order. A record or a union needs `Order` too, usually from `#[derive(Order)]`, which compares the fields one after another. Every field then needs an order (`the field 'seen' has the type 'bool', which has no 'Order' for the macro used here`), and `bool` and SIMD vectors have none. To sort by some fields only, give those fields to `sort_by`.

## condition of 'if' must be bool

```qdx
fn main() -> i64 { if 1 { 1 } else { 0 } }
```

```error
condition of 'if' must be bool but is i64
```

Numbers are not truth values. Write the comparison: `if n != 0`.

## 'else' branch must be ...

```qdx
fn main() -> i64 { if true { 1 } else { false } }
```

```error
'else' branch must be i64 but is bool
```

All branches of an `if` produce the same type. The type named first is what the first branch produced.

## value of ... must be ...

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

## result of ... must be ...

```qdx
fn main() -> i64 { true }
```

```error
result of 'main' must be i64 but is bool
```

The last line of the function body does not have the declared result type.

## takes ... argument(s) but was given ...

```qdx
fn add(a: i64, b: i64) -> i64 { a + b }

fn main() -> i64 { add(1) }
```

```error
'add' takes 2 argument(s) but was given 1
```

When the function takes [the rest of the arguments]({{< relref "/reference/language/functions#the-rest-of-the-arguments" >}}), the message says `at least`.

## ... needs this argument when the program is compiled

```qdx
fn scaled(const by: i64, n: i64) -> i64 { n * by }

fn main() -> i64 {
  let by = 3;
  scaled(by, 2)
}
```

```error
'scaled' needs this argument when the program is compiled, so write it out or use a constant
```

A [`const` parameter]({{< relref "/reference/language/functions#parameters-known-when-compiling" >}}) takes a literal, a constant, or a `const` parameter of the calling function. A name bound with `let` is not one, even when its value is written out.

## a 'const' parameter is a number, a bool, a char, a string or bytes

```qdx
record Point { x: i64 }

fn moved(const by: Point) -> i64 { by.x }

fn main() -> i64 { 0 }
```

```error
a 'const' parameter is a number, a bool, a char, a string or bytes, but 'by' is 'Point'
```

## a char converts only to u32

```qdx
fn code(c: char) -> u8 { u8(c) }

fn main() -> i64 { i64(code('a')) }
```

```error
a char converts only to u32, which holds every character, so write u8(u32(...))
```

The second conversion then shows where a number beyond the smaller type is cut off.

## '..' takes the rest of the arguments, so it must be the last parameter

```qdx
fn first[T](..values: T, n: i64) -> i64 { n }

fn main() -> i64 { 0 }
```

```error
'..values' takes the rest of the arguments, so it must be the last parameter
```

When its type is neither a type parameter nor a tuple, the message says that instead. Fields and the functions of an `extern` block take none of `const`, `template` and `..`.

## a 'template' parameter is a string with the rest of the arguments right after it

```qdx
fn said(template text: string) -> string { text }

fn main() -> i64 { 0 }
```

```error
a 'template' parameter is a string with the rest of the arguments right after it, as in 'template text: string, ..values: T'
```

A variable named in a hole becomes one of those arguments, so there has to be a place for it. A function with `self`, or in a trait, takes `const` instead.

## ... has a 'const' or '..' parameter, so it can be called but not used as a function value

```qdx
fn scaled(const by: i64) -> i64 { by }

fn main() -> i64 {
  let f: fn(i64) -> i64 = scaled;
  f(1)
}
```

```error
'scaled' has a 'const' or '..' parameter, so it can be called but not used as a function value
```

A closure that calls it can be used instead, as in `|n| scaled(3)`.

## argument of ... must be ...

```qdx
fn twice(n: i64) -> i64 { n * 2 }

fn main() -> i64 { twice(true) }
```

```error
argument of 'twice' must be i64 but is bool
```

## ... takes self, so it is called with a dot

```qdx
fn doubled(self: i64) -> i64 { self * 2 }

fn main() -> i64 { doubled(4) }
```

```error
'doubled' takes self, so it is called with a dot, as in value.doubled()
```

A function whose first parameter is `self` is called as `4.doubled()`. See [calls with `self`]({{< relref "/reference/language/functions#calls-with-self" >}}).

## ... takes no self, so it is called as ...

```qdx
fn twice(n: i64) -> i64 { n * 2 }

fn main() -> i64 { 4.twice() }
```

```error
'twice' takes no self, so it is called as twice(...)
```

Only a function whose first parameter is `self` is called with a dot.

## ... takes self of type ..., which has a field named ...

```qdx
record Square { side: i64, area: i64 }

fn area(self: Square) -> i64 { self.side * self.side }

fn main() -> i64 { 0 }
```

```error
'area' takes self of type 'Square', which already has a field named 'area'
```

Otherwise `s.area` and `s.area()` would both be written for one `Square` and mean different things. Rename the function or the field.

## ... is found by the type of the value before the dot, so it takes no address

```qdx
fn main() -> i64 { sha256_start@std/crypto/sha256().finish@std/crypto/sha256().len() }
```

```error
'finish' is found by the type of the value before the dot, so it takes no address, as in value.finish()
```

A dot call looks first in the directory that declares the type of its value, and `Digest` is declared in `std/crypto/sha256`, so `finish` is already found there. Write `sha256_start@std/crypto/sha256().finish()`. See [calls with `self`]({{< relref "/reference/language/functions#calls-with-self" >}}).

## the value before ... takes its type from this call

Say a directory `shapes` declares `pub record Point { x: i64, y: i64 }` and `pub fn moved(self: Point, dx: i64) -> Point`, and a program declares its own `fn moved(self: Point@shapes, dx: i64) -> i64` and calls it on a bare case:

```text
fn main() -> i64 { Point(x: 1, y: 2).moved(3) }
```

```text
the value before '.moved' takes its type from this call, and 'shapes' declares its own 'moved', so give the value its type, as in point@shapes(...).moved(...)
```

`Point(x: 1, y: 2)` has no type of its own, so the call is found by name and the program's `moved` gives the value its type. That type's directory also declares `moved`, and a dot call looks there first, so the call could mean either. Write the value with its address, and `shapes`'s `moved` is called.

When the directory the call is found in declares the name for more than one `self` type, nothing says which one the value is, so the value must have a type of its own, and a bare case from another directory is reported as unknown with its address suggested, as in `Box@shapes`.

## ... is not declared for ...

```qdx
record Point { x: i64, y: i64 }

record Box { width: i64, height: i64 }

fn size(self: Box) -> i64 { self.width * self.height }

fn main() -> i64 { Point(x: 1, y: 2).size() }
```

```error
'size' is not declared for 'Point'
```

A function that takes `self` belongs to its `self` type, and no directory the call looks in declares `size` for `Point`. Declare `fn size(self: Point) -> i64` beside the other, or call a function that `Point` has.

## '?' works on a result or option, not ...

```qdx
fn main() -> i64 { 1? }
```

```error
'?' works on a result or option, not i64
```

Postfix `?` unwraps `Result[T, E]` or `Option[T]`.

## '?' cannot turn ... into ...

```qdx
union FirstError { BadFirst() }

#[derive(Show)]
union SecondError { BadSecond() }

fn step() -> Result[i64, FirstError] { Err(error: BadFirst()) }

fn main() -> Result[i64, SecondError] { Ok(value: step()?) }
```

```error
'?' cannot turn 'FirstError' into 'SecondError'. Add a case with one 'FirstError' field to 'SecondError'
```

When `?` passes on a different error type, the enclosing function's error union must have a single case whose only field has that inner error's type.

## '?' on 'Option[...]' cannot be used in a function returning 'Result[...]'

```qdx
fn main() -> Result[i64, string] {
  let m: Option[i64] = None();
  Ok(value: m?)
}
```

```error
'?' on 'Option[i64]' cannot be used in a function returning 'Result[i64, string]'. Turn it into a result with '.ok_or(...)' first
```

Call `.ok_or(error)` to attach an error before applying `?`.
