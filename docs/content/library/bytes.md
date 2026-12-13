---
title: Bytes and integers
weight: 2
---

## Bytes

In `core/bytes/`, built on the built-ins `byte`, `byte_at` and `slice` and the operators `++`, `==` and `<`. Positions count from zero. A function that "stops the program" writes a message to standard error and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `text.starts_at(part: bytes, at: i64)` | `bool` | Whether `part` appears in `text` at position `at`. | |
| `text.ends_with(ending: bytes)` | `bool` | Whether `text` ends with `ending`. | |
| `text.contains(part: bytes)` | `bool` | Whether `part` appears anywhere in `text`. | Up to length of `text` times length of `part`. |
| `text.index_of_byte(wanted: u8, from: i64)` | `i64` | The first position at or after `from` holding the byte `wanted`. The length of `text` if there is none. | |
| `text.with_byte_replaced(old: u8, new: u8)` | `bytes` | A copy with every byte `old` changed to `new`. | Copies `text`. |
| `data.hex_of()` | `bytes` | Two lower-case hexadecimal digits for each byte, as published digests are written. | Twice the length of `data`. |
| `text.quoted()` | `bytes` | `text` as a bytes literal: between double quotes, with `\n`, `\t`, `\\`, `\"`, and `\x` and two lower-case digits for any other byte outside printable ASCII. | |

```qdx
fn shown(holds: bool) -> bytes { if holds { "true" } else { "false" } }

fn main() -> i64 {
  print("hex_of: " ++ "\x01\x02".hex_of() ++ "\n");
  print("quoted: " ++ "a\tb\x01".quoted() ++ "\n");
  print("slice: " ++ "hello".slice(1, 4) ++ "\n");
  print("byte_at: " ++ i64("A".byte_at(0)).to_text() ++ "\n");
  print("byte: " ++ 65.byte() ++ "\n");
  print("contains: " ++ shown("hello".contains("ell")) ++ "\n");
  print("ends_with: " ++ shown("game.qdx".ends_with(".qdx")) ++ "\n");
  print("index_of_byte: " ++ "a=b".index_of_byte('=', 0).to_text() ++ "\n");
  print("to_text: " ++ (-45).to_text() ++ "\n");
  print("parse: " ++ ("120".parse().unwrap() + 3).to_text() ++ "\n");
  print("with_byte_replaced: " ++ "a-b-c".with_byte_replaced('-', '+') ++ "\n")
}
```

```output
hex_of: 0102
quoted: "a\tb\x01"
slice: ell
byte_at: 65
byte: A
contains: true
ends_with: true
index_of_byte: 1
to_text: -45
parse: 123
with_byte_replaced: a+b+c
```

## Integers

In `core/num/`, with `to_text` in `core/fmt/` and the trait `integer` in `core/marker/`. `integer` is the [closed trait]({{< relref "/language/generics#closed-traits" >}}) `u8 | u16 | u32 | u64 | i8 | i16 | i32 | i64`, and each function below is written once over it, so it works for every integer type and its checked copy for one type is that type's own code. Every integer type has `equatable`, `ordered`, `shown`, `hashed`, `encoded` and `decoded`, and `encode` writes as many bytes as the type is wide, lowest first.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `largest[T]()`, `smallest[T]()` | `T` | The largest and smallest value of the integer type `T`. | A few instructions. |
| `a.checked_add(b)`, `a.checked_sub(b)`, `a.checked_mul(b)` | `option[T]` | `some` with the result, or `none()` where the operator would wrap. | One overflow check. |
| `a.saturating_add(b)`, `a.saturating_sub(b)`, `a.saturating_mul(b)` | `T` | The result, or the largest or smallest value of `T` where the operator would wrap. | One overflow check. |
| `x.try_into()` | `option[U]` | `some` with `x` as the integer type `U` its result goes to, or `none()` when the value does not fit `U`. `f32`, `f64` and `bf16` always give `some`, with the nearest value; `f16` gives `none()` when `x` is too large. | Two conversions and two comparisons. |
| `x.to_text()` | `bytes` | `x` in decimal, with `-` in front if negative. | |
| `text.parse()` | `result[T, parse_error]` | The number written in `text` as decimal digits, as the integer type `T` its result goes to, or `i64` when nothing says. A `-` in front is allowed for a signed type. Gives `parse_error`: `empty()`, `invalid_digit(at: i64)`, `too_large()` or `too_small()`, the last two meaning outside the range of `T`. It reads [floats]({{< relref "/library/bytes#floats" >}}) too. | |
| `x.to_le_bytes()`, `x.to_be_bytes()` | `bytes` | The bytes of `x`, as many as its type is wide, lowest first or highest first, for every type from 16 bits up. | |
| `b.u16_be_at(index: i64)`, `b.u32_be_at(index: i64)`, `b.u64_be_at(index: i64)` | `u16`, `u32`, `u64` | The number in the bytes of `b` from `index`, highest byte first, as network formats and SHA-256 write numbers. | One load, one bounds check and one byte swap. |
| `b.i16_le_at(index: i64)`, `b.i32_le_at(index: i64)`, `b.i64_le_at(index: i64)`, `b.i16_be_at(index: i64)`, `b.i32_be_at(index: i64)`, `b.i64_be_at(index: i64)` | `i16`, `i32`, `i64` | The signed number in the bytes of `b` from `index`, lowest or highest byte first. | As the unsigned readers. |

```qdx
fn main() -> i64 {
  let small: u8 = 250;
  let wide: i64 = 300;
  let fitted: option[u8] = wide.try_into();
  let port: u16 = "8080".parse().unwrap();
  let word: u32 = 0x01020304;
  print("largest: " ++ largest[u16]().to_text() ++ "\n");
  print("checked_add: " ++ small.checked_add(10).show() ++ "\n");
  print("saturating_add: " ++ small.saturating_add(10).to_text() ++ "\n");
  print("try_into: " ++ fitted.show() ++ "\n");
  print("parse: " ++ port.to_text() ++ "\n");
  print("to_be_bytes: " ++ word.to_be_bytes().hex_of() ++ "\n");
  print("u32_be_at: " ++ "\x01\x02\x03\x04".u32_be_at(0).to_text() ++ "\n");
  0
}
```

```output
largest: 65535
checked_add: none()
saturating_add: 255
try_into: none()
parse: 8080
to_be_bytes: 01020304
u32_be_at: 16909060
```

## Floats

In `core/num/`, for `f16`, `bf16`, `f32` and `f64`. Every function gives the same bits on every machine. `sqrt`, `mul_add` and `parse` round once, to the nearest value, and the others are exact.

The closed trait `float` is `f16 | bf16 | f32 | f64`, and `number` is every integer type and every float type, for code such as a sum that needs only `+`, `-` and `*`. All four float types have `equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded` and `reported`. `show` writes the shortest text that reads back as the same value of the same type, with the even digit when two are as near. It has a dot or an exponent, so a float never looks like an integer. The exponent is used from `1e16` up and below `0.0001`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `x.sqrt()` | the type of `x` | The square root of `x`. Stops if `x` is below zero. | One instruction. |
| `x.abs()` | the type of `x` | `x` without its sign. | One instruction and one load. |
| `x.min(y)`, `x.max(y)` | the type of `x` | The smaller or the larger of two floats of one type. | One instruction. |
| `x.floor()`, `x.ceil()`, `x.trunc()` | the type of `x` | The nearest whole number at or below `x`, at or above it, or toward zero. | One instruction. |
| `x.round()` | the type of `x` | The nearest whole number, with a half going away from zero, so `2.5` gives `3.0` and `-2.5` gives `-3.0`. | A few instructions. |
| `x.mul_add(y, z)` | the type of `x` | `x * y + z`, rounded once where the two operators round twice. Stops if the result is too large. | One instruction. |
| `a.checked_add(b)`, `a.checked_sub(b)`, `a.checked_mul(b)`, `a.checked_div(b)`, `x.checked_sqrt()` | `option` of the type | `some` with the result, or `none()` where the plain operation would stop. | The operation, and turning the processor's float exceptions off and on around it. |
| `x.try_into()` | `option[U]` | `some` with `x` converted to the number type `U` its result goes to, or `none()` where the conversion would stop. | A few instructions. |
| `x.show()` | `bytes` | `x` in decimal, as described above. | Exact arithmetic on whole numbers as long as the value needs, about 2 microseconds for `0.1 + 0.2` and 14 for the largest `f64`. |
| `text.parse()` | `result[T, parse_error]` | The float nearest to the number in `text`, for any number of digits, with ties to the even one. The text is digits with an optional `-` in front, an optional dot with digits on both sides, and an optional exponent such as `e5`, `E+5` or `e-5`. The type is the float type the result goes to, so write it where nothing else says it. Gives `invalid_digit(at: i64)` with the position where a digit or the end was expected, and `too_large()` or `too_small()` past the largest value. A value too close to zero gives `0.0`. | As `show`, and grows with the digits. |
| `b.f16_le_at(index: i64)`, `b.f16_be_at(index: i64)`, `b.bf16_le_at(index: i64)`, `b.bf16_be_at(index: i64)`, `b.f32_le_at(index: i64)`, `b.f64_le_at(index: i64)`, `b.f32_be_at(index: i64)`, `b.f64_be_at(index: i64)` | `option` of the type | The float in the 2, 4 or 8 bytes of `b` from `index`, lowest or highest byte first, or `none()` for the bits of an infinity or a NaN. Stops if any of the bytes is outside `b`. | As the integer readers and `from_bits`. |
| `x.to_bits()` | `u16`, `u32` or `u64` | The bits of `x` in its binary format. `0.0` and `-0.0` both give 0, since they are one value. | Three instructions. |
| `bits.from_bits()` | `option` of the float type | The float with the bits of a `u16`, `u32` or `u64`, or `none()` for the bits of an infinity or a NaN, which files and other programs can hold. For a `u16`, the result type chooses between `f16` and `bf16`. | One comparison. |

`checked_add`, `checked_sub` and `checked_mul` belong to the trait `checked` and `try_into` to the trait `convertible`, both in `core/num/checked.qdx`, so one name serves integers and floats. A type is a target of `try_into` through the trait `conversion_target`, with its functions `from_integer` and `from_float`.

```qdx
fn half_of[T: float](self: T) -> T { self * 0.5 }

fn main() -> i64 {
  let side = 6.25.sqrt();
  let level: option[u8] = 300.5.try_into();
  let narrow: result[f32, parse_error] = "1e-1".parse();
  print("round: " ++ side.round().show() ++ "\n");
  print("half_of: " ++ side.half_of().show() ++ "\n");
  print("checked_div: " ++ side.checked_div(0.0).show() ++ "\n");
  print("checked_mul: " ++ side.checked_mul(4.0).show() ++ "\n");
  print("try_into: " ++ level.show() ++ "\n");
  print("parse: " ++ narrow.show() ++ "\n");
  print("show: " ++ (0.1 + 0.2).show() ++ "\n");
  print("to_bits: " ++ side.to_bits().to_be_bytes().hex_of() ++ "\n");
  0
}
```

```output
round: 3.0
half_of: 1.25
checked_div: none()
checked_mul: some(value: 10.0)
try_into: none()
parse: ok(value: 0.1)
show: 0.30000000000000004
to_bits: 4004000000000000
```
