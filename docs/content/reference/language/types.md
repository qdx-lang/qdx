---
title: Types
weight: 2
---

| Type | Values |
| --- | --- |
| `u8` `u16` `u32` `u64` | Whole numbers from 0 that fit in 8, 16, 32 or 64 bits. |
| `i8` `i16` `i32` `i64` | Whole numbers with a sign that fit in 8, 16, 32 or 64 bits, from -128 to 127 for `i8` and from -9223372036854775808 to 9223372036854775807 for `i64`. |
| `f16` `bf16` `f32` `f64` `f128` | [Floating-point numbers]({{< relref "/reference/language/types#floating-point-types" >}}) of 16, 16, 32, 64 and 128 bits. |
| `u8x32` `u16x16` `u32x8` `u64x4` `i8x32` `i16x16` `i32x8` `i64x4` | 256-bit [SIMD vectors]({{< relref "/reference/language/lists#simd-vectors" >}}) holding 32, 16, 8 or 4 integer lanes. |
| `f32x8` `f64x4` | 256-bit [SIMD vectors]({{< relref "/reference/language/lists#simd-vectors" >}}) holding 8 `f32` or 4 `f64` lanes. |
| `bool` | `true` and `false`. |
| `bytes` | A fixed run of bytes, of any kind. |
| `string` | [Text]({{< relref "/reference/language/types#text" >}}), always as valid UTF-8. |
| `char` | One character, which is any Unicode code point but a surrogate. |
| `never` | No values. The type of an expression that does not finish. |
| a record | One value for each declared field. |
| `(A, B, ...)` | A [tuple]({{< relref "/reference/language/types#tuples" >}}) holding values by position (`()` for zero elements, `(T,)` for one). |
| a union | One of its declared cases, with that case's fields. |
| `name[type, ...]` | A record or union with [type parameters]({{< relref "/reference/language/generics#type-parameters" >}}), given its type arguments. |
| `List[T]` | A [list]({{< relref "/reference/language/lists#lists" >}}) of values of type `T`. |
| `Vec[T]` | A [vector]({{< relref "/reference/language/lists#vectors" >}}) (contiguous growable array) of values of type `T`. |
| `Box[T]` | A [box]({{< relref "/reference/library/collections#boxes" >}}), which holds one value of type `T` on the heap. |
| `fn(A, B) -> R` | A [function value]({{< relref "/reference/language/functions#function-values" >}}) taking an `A` and a `B` and giving an `R`. |

Nothing is converted automatically from one type to another, with three exceptions. `never` is accepted wherever any type is expected. A `Box[T]` is accepted where a `T` is expected, since reading what is inside changes nothing and allocates nothing, and so is a `&T`. The other way needs `box(x)`.

## Integer types

Arithmetic on every integer type wraps around past either end in every build. Code that needs overflow detection uses `checked_add`, `saturating_add` and the rest on [the library page]({{< relref "/reference/library/numbers#integers" >}}), which cost a check only where they are called. Two integer types never mix, so `+`, `==` and every other operator require two values of the same type, and an error names both.

A conversion is a call with the type's name, as in `u32(x)` or `i64(x)`. It keeps the lowest bits that fit the new type and reads them as that type, so `u8(300)` is 44 and `i8(u8(200))` is -56, and widening a signed value fills with copies of its sign. `x.try_into()` gives `None()` instead when the value does not fit the type its result goes to.

```qdx
fn main() -> i64 {
  let small: u8 = 200;
  let wrapped: u8 = small + 100;
  let fitted: Option[i8] = small.try_into();
  print("{}", if wrapped == 44 and i8(small) == -56 and fitted == None() { 0 } else { 1 })
}
```

```output
0
```

A number with no written type takes its type from how it is used across the function, so `let x = 5` followed by a use that needs a `u32` makes `x` a `u32`. If nothing constrains its type, a number defaults to `i64`. Before a dot, it takes the integer type that declares the called function, so `65.byte()` is a `u8`, or `i64` when several do. Counts and positions, such as `len()`, `slice` and `arg_count()`, stay `i64`.

## Floating-point types

| Type | Bits | Significant decimal digits | Largest value |
| --- | --- | --- | --- |
| `f16` | 16 | about 3 | 65,504 |
| `bf16` | 16 | about 2 | about 3.4e38 |
| `f32` | 32 | about 7 | about 3.4e38 |
| `f64` | 64 | about 16 | about 1.8e308 |
| `f128` | 128 | about 34 | about 1.2e4932 |

`f16`, `f32`, `f64` and `f128` are the binary formats of IEEE 754. `bf16` is the upper half of an `f32`, with its range and fewer digits, as machine learning uses it. `f16` and `bf16` take half the memory of an `f32` but more instructions, since each result is calculated as an `f32` and rounded once more. That gives the same bits as rounding once. No processor calculates with `f128`, so its operations are functions in `std/math/generic/number` written in qdx on two 64-bit words, and the compiler knows only the type, its literals and its 16 bytes. They round the same way, and they are many times slower than `f64`: an addition, a multiplication or a square root takes about 900 to 1,000 instructions and a division about 1,400. `+`, `-`, `*` and `/` give the representable value nearest to the exact result, with ties to the even one, so the same calculation gives the same bits on every machine and OS. `0.1 + 0.2` is therefore `0.30000000000000004` as an `f64`, as in other languages.

A float is always a number, because there is no NaN and no infinity. Dividing by zero, or a result too large for the type, stops the program with a message naming the place, or for `f128` with the message alone. A result too small for the type becomes one of the smallest values or zero, and does not stop. `0.0` and `-0.0` are equal and have the same order.

The float types never mix, and a float never mixes with an integer. `%` and the bit operators are not defined for floats. A conversion is a call with the type's name:

| Conversion | Result |
| --- | --- |
| `f128(x)` from any float, `f64(x)` from any float but `f128`, or `f32(x)` from an `f16` or a `bf16` | The same value. |
| Any other conversion between floats, such as `f16(x)` from an `f64` | The nearest value, rounded once, or a stop when it is too large. |
| `f64(n)` and the rest from an integer | The nearest value, rounded once. `f16(n)` stops when `n` is too large, and `f128(n)` is always exact. |
| `i64(x)`, `u8(x)` and the rest from a float | The part before the dot, so `i64(-2.7)` is -2, or a stop when the type cannot hold it. |

A float literal written as the argument of `f128` is read at the precision of `f128`, so `f128(0.1)` is the `f128` nearest to 0.1, not the `f64` nearest to it made wider.

```qdx
fn average(total: f64, count: i64) -> f64 { total / f64(count) }

fn main() -> i64 {
  let third: f32 = 1.0 / 3.0;
  print("{}", if average(10.0, 4) == 2.5 and i64(-2.7) == -2 and f64(third) != 1.0 / 3.0 { 0 } else { 1 })
}
```

```output
0
```

Code that must not stop uses `checked_add`, `checked_div`, `try_into` and the rest on [the library page]({{< relref "/reference/library/numbers#floats" >}}), which give `None()` instead, beside `sqrt`, `round` and the other functions on floats.

Floats are compared, ordered, hashed, shown and encoded like other values, so they work as map keys and inside records. `0.0` and `-0.0` are one value there too, and both are shown as `0.0`.

## Literals

A float literal has digits on both sides of a dot, an exponent after `e`, or both, as in `1.5`, `2e10`, `1.5e-3` and `1_000.25`. It takes its type from how it is used, and is an `f64` when nothing decides it. Its digits are rounded once, to that type, and a literal too large for the type is refused. `1` is always a whole number, so a float is written `1.0`. After a dot, digits are a position in a tuple, so `t.0.1` reads an element of an element.

An integer literal is decimal digits, or `0x` and 1 to 16 hexadecimal digits from `0`-`9`, `a`-`f` and `A`-`F`, with `_` allowed between digits (as in `1_000_000` or `0xff_00`), and its type comes from how it is used, as [integer types]({{< relref "/reference/language/types#integer-types" >}}) describes. A decimal literal must fit its type as it is written, and a `-` written right before it counts, so `-128` fits an `i8`. A hexadecimal literal gives the bits of its type and must fit its width, so `0xFF` is 255 as a `u8` and -1 as an `i8`, and `0xFFFFFFFFFFFFFFFF` is -1 as an `i64`. A literal between double quotes sits on one line. Inside it, `\n` is a line end, `\t` a tab, `\\` a backslash, `\"` a double quote, `\x41` the byte with that hexadecimal value, written with two hexadecimal digits, and `\u{e9}` the character with that hexadecimal number, written with one to six. It is a `string` or `bytes` by how it is used, and a `string` when nothing decides it.

```qdx
fn main() -> i64 { print("{}", "a\tb\n\\\"\x41".len()) }
```

```output
7
```

A literal between single quotes is one character. It is a `char`, unless its use needs a number, where it is the character's number, so `b.byte_at(i) == 'a'` compares two `u8`s. Only an ASCII character can be a number, because the number of any other is not a byte of it. It takes the same escapes, except that it writes its own quote as `\'` and a double quote as plain `"`, and that `\x` goes up to `\x7f`.

```qdx
fn main() -> i64 { print("{}", 'a' == 97 and '\n' == 10 and '\'' == 39 and '"' == 34) }
```

```output
true
```

## Text

A `string` holds text as UTF-8 and a `char` holds one character. A literal used as a `string` is checked when the program is compiled.

`++`, `==` and `<` work on two `string`s, and `==` and `<` on two `char`s, in the order of the characters' numbers. A `string` and `bytes` never mix. `s.to_bytes()` gives the bytes of `s` without copying, and `u32(c)` the number of `c`.

```qdx
const greeting: string = "Zoë"

fn main() -> i64 {
  let text = greeting;
  let data: bytes = "Zoë";
  let last = 'ë';
  print("{}", if text.to_bytes() == data and u32(last) == 235 { data.len() } else { 0 })
}
```

```output
4
```

A `string` takes the memory its `bytes` would, and a `char` one word, or 4 bytes as a field or an item. Their functions are on [the text page]({{< relref "/reference/library/text" >}}). The library takes and gives `string` for text, and `bytes` for data that may be anything, such as the content of a file or a digest.

## Tuples

A tuple groups unnamed values of any types in order. `()` is the empty tuple, `(T,)` holds one value and needs the trailing comma so it is not read as a value in parentheses, and `(A, B, ...)` holds any number of values. The same forms write a tuple's type and its value, and the values are worked out left to right.

An element is read by its position from 0, as in `t.0` and `t.1`, and a position past the end is refused when the program is compiled, naming the tuple's type and its size. A `let` takes a tuple apart with as many names as it has elements, as in `let (a, b) = t;`. `_` skips an element, a name can itself be a tuple of names, as in `let ((a, b), c) = t;`, and a type may follow the names, as in `let (a, b): (i64, bytes) = t;`. A `let` with the wrong number of names is refused.

A tuple has a trait of the library when all its elements have it, which gives it `==`, `<`, `show`, hashing, encoding and test reports, and reflection sees its elements as fields named `0`, `1` and so on. `show` writes it as it is written in source, so `(1, "hi")` shows as `(1, "hi")`.

```qdx
fn swap[A, B](p: (A, B)) -> (B, A) { (p.1, p.0) }

fn main() -> i64 {
  let (a, b) = swap((10, 32));
  print("{}", a + b)
}
```

```output
42
```

## never

A function that does not come back is declared to return `never`. The built-in `halt` is one, and the library's `panic` is another. Because `never` is accepted as any type, a branch that stops the program can sit next to a branch that produces a value.

```qdx
fn checked(self: i64) -> i64 {
  if self < 0 { halt(9) } else { self }
}

fn main() -> i64 { (-1).checked() }
```

```status
9
```
