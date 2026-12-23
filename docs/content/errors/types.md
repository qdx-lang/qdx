---
title: Types
weight: 3
---

## operand must be ...

```qdx
fn main() -> i64 { 1 + true }
```

```error
right operand must be an integer type but is bool
```

An operator was given the wrong type, on its left or right side. Arithmetic takes two integers or two floats of one type (or two SIMD vectors of one type for `+`, `-`, and 16-/32-bit `*`), so `1.5 + 1` is refused and written `1.5 + 1.0`. An operator floats do not have, as in `1.5 % 1.0`, says `values of type 'f64' do not support '%'`. A comparison the machine makes takes two values of one type, and its right side must have the type of its left. `and` and `or` take `bool`. `++` takes two `bytes` or two `string`s, and on any other type it calls that type's `appended`, as two lists or `vec`s of one type have. With a left side that has neither, it says `left operand of '++' must be a string, bytes or a type with 'appended', but is ...`. Where one of `string` and `bytes` is needed and the other is given, the message ends with the conversion to write.

## operand of 'not' or '-' must be ...

```qdx
fn main() -> i64 { if not 1 { 1 } else { 0 } }
```

```error
operand of 'not' must be bool but is i64
```

`not` takes a `bool`, `-` before a value takes an integer or float type or a type with `negation`, and `~` takes an integer or SIMD vector type or a type with `bitwise_not`. On a `bool`, `~` says `'~' works on integers, not bool. For truth values write 'not'`.

## values of type ... cannot use ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { (point(x: 1, y: 2) + point(x: 3, y: 4)).x }
```

```error
values of type 'point' cannot use '+': it has no impl of 'addition'
```

An operator on a type the machine does not handle calls the function of its trait in `std/ops`, and this type has no `impl` of it. Arithmetic and bit operators are never derived from the fields, so the type's directory writes the `impl`, as in `impl addition for point`. On a type parameter the message ends with the constraint to declare.

## ... has no impl of ... with a right side of ...

```qdx
record instant { at: i64 }

record duration { length: i64 }

impl addition[duration, instant] for instant {
  fn add(self: instant, other: duration) -> instant { instant(at: self.at + other.length) }
}

fn main() -> i64 { (instant(at: 1) + instant(at: 2)).at }
```

```error
'instant' has no impl of 'addition' with a right side of 'instant', so '+' cannot add two of them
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
record box[T] { value: T }

fn same[T](a: box[T], b: box[T]) -> bool { a == b }

fn main() -> i64 { 0 }
```

```error
values of type 'box[T]' cannot be compared with '==' or '!='. Declare it as 'T: equality'
```

`==` and `!=` on a record or union call its `equals`, which the trait `equality` derives from the fields when there is no `impl`. They work on every type except a type parameter without `equality`, an opaque type that gives no `compared as` or `ordered as`, and a record or union with a field of such a type. The message names the field or the type parameter that blocks the comparison, and ends with the fix when there is one.

## values of type ... cannot be ordered

```qdx
record entry { points: i64, seen: bool }

fn main() -> i64 {
  if entry(points: 1, seen: true) < entry(points: 2, seen: false) { 1 } else { 0 }
}
```

```error
values of type 'entry' cannot be ordered with '<', '<=', '>' or '>=': field 'seen' has type 'bool', which has no 'ordering'
```

`<`, `<=`, `>` and `>=` work on every integer and float type, `bytes`, `string`, `char`, function values, a type parameter declared `ordering`, and a record, tuple, union, list or `vec` whose fields are all of such types, through the `order` that the trait `ordering` derives. `bool` and SIMD vectors have no order. To sort by some fields only, compare those fields.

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

When the function takes [the rest of the arguments]({{< relref "/language/functions#the-rest-of-the-arguments" >}}), the message says `at least`.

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

A [`const` parameter]({{< relref "/language/functions#parameters-known-when-compiling" >}}) takes a literal, a constant, or a `const` parameter of the calling function. A name bound with `let` is not one, even when its value is written out.

## a 'const' parameter is a number, a bool, a char, a string or bytes

```qdx
record point { x: i64 }

fn moved(const by: point) -> i64 { by.x }

fn main() -> i64 { 0 }
```

```error
a 'const' parameter is a number, a bool, a char, a string or bytes, but 'by' is 'point'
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

A function whose first parameter is `self` is called as `4.doubled()`. See [calls with `self`]({{< relref "/language/functions#calls-with-self" >}}).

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
record square { side: i64, area: i64 }

fn area(self: square) -> i64 { self.side * self.side }

fn main() -> i64 { 0 }
```

```error
'area' takes self of type 'square', which already has a field named 'area'
```

Otherwise `s.area` and `s.area()` would both be written for one `square` and mean different things. Rename the function or the field.

## ... is found by the type of the value before the dot, so it takes no address

```qdx
fn main() -> i64 { sha256_start@std/crypto/sha256().finished@std/crypto/sha256().len() }
```

```error
'finished' is found by the type of the value before the dot, so it takes no address, as in value.finished()
```

A dot call looks first in the directory that declares the type of its value, and `digest` is declared in `std/crypto/sha256`, so `finished` is already found there. Write `sha256_start@std/crypto/sha256().finished()`. See [calls with `self`]({{< relref "/language/functions#calls-with-self" >}}).

## the value before ... takes its type from this call

Say a directory `shapes` declares `pub record point { x: i64, y: i64 }` and `pub fn moved(self: point, dx: i64) -> point`, and a program declares its own `fn moved(self: point@shapes, dx: i64) -> i64` and calls it on a bare case:

```text
fn main() -> i64 { point(x: 1, y: 2).moved(3) }
```

```text
the value before '.moved' takes its type from this call, and 'shapes' declares its own 'moved', so give the value its type, as in point@shapes(...).moved(...)
```

`point(x: 1, y: 2)` has no type of its own, so the call is found by name and the program's `moved` gives the value its type. That type's directory also declares `moved`, and a dot call looks there first, so the call could mean either. Write the value with its address, and `shapes`'s `moved` is called.

When the directory the call is found in declares the name for more than one `self` type, nothing says which one the value is, so the value must have a type of its own, and a bare case from another directory is reported as unknown with its address suggested, as in `box@shapes`.

## ... is not declared for ...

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

## '?' works on a result or option, not ...

```qdx
fn main() -> i64 { 1? }
```

```error
'?' works on a result or option, not i64
```

Postfix `?` unwraps `result[T, E]` or `option[T]`.

## '?' cannot turn ... into ...

```qdx
union first_error { bad_first() }
union second_error { bad_second() }

fn step() -> result[i64, first_error] { err(error: bad_first()) }

fn main() -> result[i64, second_error] { ok(value: step()?) }
```

```error
'?' cannot turn 'first_error' into 'second_error'. Add a case with one 'first_error' field to 'second_error'
```

When `?` passes on a different error type, the enclosing function's error union must have a single case whose only field has that inner error's type.

## '?' on 'option[...]' cannot be used in a function returning 'result[...]'

```qdx
fn main() -> result[i64, string] {
  let m: option[i64] = none();
  ok(value: m?)
}
```

```error
'?' on 'option[i64]' cannot be used in a function returning 'result[i64, string]'. Turn it into a result with '.ok_or(...)' first
```

Call `.ok_or(error)` to attach an error before applying `?`.
