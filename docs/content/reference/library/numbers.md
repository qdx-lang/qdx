---
title: Numbers
weight: 3
---

The functions of integers and floats, and the whole numbers of any size that exact calculation uses.

## Integers

In `std/math/generic/number/`, which also declares the trait `Integer`, with `to_text` in `std/fmt/`, `parse` in `std/text/parse/`, and the functions between integers and bytes in `std/encoding/binary/`. `Integer` is the [closed trait]({{< relref "/reference/language/generics#closed-traits" >}}) `u8 | u16 | u32 | u64 | i8 | i16 | i32 | i64`, and each function below is written once over it, so it works for every integer type and its checked copy for one type is that type's own code. Every integer type has `Equal`, `Order`, `Show`, `Hash`, `Encode` and `Decode`, and `encode` writes as many bytes as the type is wide, lowest first.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `largest[T]()`, `smallest[T]()` | `T` | The largest and smallest value of the integer type `T`. | A few instructions. |
| `a.checked_add(b)`, `a.checked_sub(b)`, `a.checked_mul(b)` | `Option[T]` | `Some` with the result, or `None()` where the operator would wrap. | One overflow check. |
| `a.saturating_add(b)`, `a.saturating_sub(b)`, `a.saturating_mul(b)` | `T` | The result, or the largest or smallest value of `T` where the operator would wrap. | One overflow check. |
| `x.try_into()` | `Option[U]` | `Some` with `x` as the integer type `U` its result goes to, or `None()` when the value does not fit `U`. `f32`, `f64` and `bf16` always give `Some`, with the nearest value; `f16` gives `None()` when `x` is too large. | Two conversions and two comparisons. |
| `x.abs()` | `T` | `x` without its sign. The smallest value of a signed type has no positive partner, so it stays as it is, as `-x` does. | A few instructions. |
| `x.min(y)`, `x.max(y)` | `T` | The smaller or the larger of two integers of one type. | A few instructions. |
| `x.clamp(low, high)` | `T` | `low` if `x` is below it, `high` if `x` is above it, and `x` otherwise. Stops if `low` is above `high`. | A few instructions. |
| `x.to_text()` | `string` | `x` in decimal, with `-` in front if negative. | |
| `text.parse()` | `Result[T, ParseError]` | The number written in `text` as decimal digits, as the integer type `T` its result goes to. Where nothing says the type, write it, as in `text.parse[i64]()`. A `-` in front is allowed for a signed type. Gives `ParseError`: `Empty()`, `InvalidDigit(at: i64)`, `TooLarge()` or `TooSmall()`, the last two meaning outside the range of `T`. It reads [floats]({{< relref "/reference/library/numbers#floats" >}}) and [big integers]({{< relref "/reference/library/numbers#big-integers" >}}) too, and any type with an `impl` of `Parse@std/text/parse`, whose one function is `from_text(text: &string) -> Result[self, ParseError]`. | |
| `x.to_le_bytes()`, `x.to_be_bytes()` | `bytes` | The bytes of `x`, as many as its type is wide, lowest first or highest first, for every type from 16 bits up. | |
| `x.byte_count()` | `i64` | How many bytes the type of `x` is wide, from 1 to 8. | |
| `b.read_le[T](index: i64)`, `b.read_be[T](index: i64)` | `T` | The integer of type `T` in the bytes of `b` from `index`, lowest or highest byte first, for every integer type from `u8` to `i64`. `T` is an `explicit` type parameter and must be written at the call. | One load, one bounds check and, for big-endian multi-byte reads, one byte swap. |

```qdx
fn main() -> i64 {
  let small: u8 = 250;
  let wide: i64 = 300;
  let fitted: Option[u8] = wide.try_into();
  let port: u16 = "8080".parse().unwrap();
  let word: u32 = 0x01020304;
  print("largest: {}", largest[u16]());
  print("checked_add: {}", small.checked_add(10).show());
  print("saturating_add: {}", small.saturating_add(10));
  print("try_into: {}", fitted.show());
  print("parse: {}", port);
  print("to_be_bytes: {}", word.to_be_bytes().hex_of());
  print("read_be[u32]: {}", "\x01\x02\x03\x04".read_be[u32](0));
  0
}
```

```output
largest: 65535
checked_add: None()
saturating_add: 255
try_into: None()
parse: 8080
to_be_bytes: 01020304
read_be[u32]: 16909060
```

## Floats

In `std/math/`, whose folder `generic/number/` holds the functions every number type has, with `parse` in `std/text/parse/`, writing of numbers as text in `std/fmt/`, and the readers from bytes in `std/encoding/binary/`, for `f16`, `bf16`, `f32`, `f64` and `f128`. Every function gives the same bits on every machine. `sqrt`, `mul_add`, `parse`, `pow`, `cbrt`, `hypot`, the exponentials, the logarithms and the functions on angles round once, to the nearest value, and the others are exact.

The closed trait `Float` is `f16 | bf16 | f32 | f64 | f128`, and `Number` is every integer type and every float type, for code such as a sum that needs only `+`, `-` and `*`. `MachineFloat` and `MachineNumber` are the same without `f128`, for code built on what the processor calculates, such as the bits in one word. All five float types have `Equal`, `Order`, `Show`, `Hash`, `Encode`, `Decode` and `Report`. `show` writes the shortest text that reads back as the same value of the same type, with the even digit when two are as near. It has a dot or an exponent, so a float never looks like an integer. The exponent is used from `1e16` up and below `0.0001`.

The mathematical functions, from `exp` to `atanh` below, are for every float type. For an `f128` they take about 750 to 3,500 instructions. The costs given are for `f64` unless they name a type. For `f16` and `bf16` they take about 60 to 240 instructions, and only `pow` and `atan2` can need exact arithmetic.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `x.sqrt()` | the type of `x` | The square root of `x`. Stops if `x` is below zero. | One instruction. |
| `x.abs()` | the type of `x` | `x` without its sign. | One instruction and one load. |
| `x.min(y)`, `x.max(y)` | the type of `x` | The smaller or the larger of two floats of one type. | One instruction. |
| `x.clamp(low, high)` | the type of `x` | `low` if `x` is below it, `high` if `x` is above it, and `x` otherwise. Stops if `low` is above `high`. | A few instructions. |
| `x.floor()`, `x.ceil()`, `x.trunc()` | the type of `x` | The nearest whole number at or below `x`, at or above it, or toward zero. | One instruction. |
| `x.round()` | the type of `x` | The nearest whole number, with a half going away from zero, so `2.5` gives `3.0` and `-2.5` gives `-3.0`. | A few instructions. |
| `x.mul_add(y, z)` | the type of `x` | `x * y + z`, rounded once where the two operators round twice. Stops if the result is too large. | One instruction. |
| `x.exp()` | the type of `x` | The value nearest to e raised to `x`. Stops if the result is too large, and gives `0.0` when it is too close to zero. | About 100 instructions. About one `f64` in 16,000, and every `x` above 709 or below -708, takes exact arithmetic on whole numbers instead, about 8 microseconds. |
| `x.ln()` | the type of `x` | The value nearest to the natural logarithm of `x`. Stops if `x` is not above zero. | About 160 instructions, and rarely the exact arithmetic of `exp`. |
| `x.exp2()` | the type of `x` | The value nearest to 2 raised to `x`, which is exact for a whole `x`. Stops and gives `0.0` as `exp` does. | As `exp`. |
| `x.exp_m1()` | the type of `x` | The value nearest to e raised to `x`, less 1. For an `x` near zero it keeps the digits that `x.exp() - 1.0` loses. Stops if the result is too large. | About 130 instructions, and rarely the exact arithmetic of `exp`. |
| `x.log2()`, `x.log10()` | the type of `x` | The value nearest to the logarithm of `x` to base 2 or 10, which is exact for a power of the base. Stops if `x` is not above zero. | About 190 instructions, and rarely the exact arithmetic of `exp`. |
| `x.ln_1p()` | the type of `x` | The value nearest to the natural logarithm of `1 + x`. For an `x` near zero it keeps the digits that `(1.0 + x).ln()` loses. Stops if `x` is not above -1. | About 220 instructions, and rarely the exact arithmetic of `exp`. |
| `x.pow(y)` | the type of `x` | The value nearest to `x` raised to `y`, with the even one when two are as near. An `x` below zero needs a whole `y`. Anything raised to zero is 1, zero included. Stops if the result is too large, if zero is raised to a power below zero, or if a negative `x` is raised to a power that is not whole. | About 370 instructions for `f64` and 190 for `f32`, and rarely exact arithmetic, about 30 microseconds. |
| `x.cbrt()` | the type of `x` | The value nearest to the cube root of `x`. It has the sign of `x`. | About 100 instructions, with three divisions. |
| `x.hypot(y)` | the type of `x` | The value nearest to the square root of `x * x + y * y`, with nothing lost when a square alone would be too large or too small. Stops if the result is too large. | About 90 instructions, and 60 for `f32`. |
| `x.checked_pow(y)`, `x.checked_hypot(y)` | `Option` of the type | `Some` with the result, or `None()` where the plain function would stop. | One comparison more. |
| `x.sin()`, `x.cos()`, `x.tan()` | the type of `x` | The value nearest to the sine, cosine or tangent of `x` in radians, for every `x`, however large. Only `tan` on an `f16` can stop, at 177.5 and -177.5, whose tangents are past the largest `f16`. No float lies exactly where the tangent has no value. | About 180 instructions for `f64`, twice that for `tan`, and 110 for `f32`. From 134,217,728 up about 340 more. Very rarely exact arithmetic, about 20 microseconds, or 50 for `tan`. |
| `x.asin()`, `x.acos()` | the type of `x` | The angle in radians nearest to the one whose sine or cosine is `x`. `asin` gives -pi/2 to pi/2 and `acos` 0 to pi. Stops if `x` is below -1 or above 1. | About 220 instructions, or 130 for `f32`, with a square root above 0.5 or below -0.5. Rarely exact arithmetic, about 8 microseconds. |
| `x.atan()` | the type of `x` | The angle nearest to the one whose tangent is `x`, from -pi/2 to pi/2. | About 190 instructions, or 110 for `f32`, with one division above 1 or below -1, or two for `f32`. Rarely exact arithmetic, as `asin`. |
| `y.atan2(x)` | the type of `y` | The angle nearest to that of the point `x` across and `y` up, from -pi to pi. The point at zero gives 0, and `-0.0` counts as `0.0`, so `0.0.atan2(-1.0)` is pi either way. | About 220 instructions, or 110 for `f32`. Rarely exact arithmetic, as `asin`. |
| `x.checked_tan()`, `x.checked_asin()`, `x.checked_acos()` | `Option` of the type | `Some` with the result, or `None()` where the plain function would stop. | One comparison more. |
| `x.sinh()`, `x.cosh()` | the type of `x` | The value nearest to the hyperbolic sine or cosine of `x`. Stops if the result is too large, which it is from about 710.5 for `f64` and 89.4 for `f32`. | About 200 instructions, or 120 for `f32`. Rarely, and for every `f64` above 710 or below -710, exact arithmetic, about 15 microseconds. |
| `x.tanh()` | the type of `x` | The value nearest to the hyperbolic tangent of `x`, from -1 to 1. | About 230 instructions, or 110 for `f32`, with two divisions or one. Rarely exact arithmetic, about 30 microseconds. |
| `x.asinh()`, `x.acosh()`, `x.atanh()` | the type of `x` | The number nearest to the one whose hyperbolic sine, cosine or tangent is `x`. `acosh` gives the one that is not below zero, and stops if `x` is below 1. `atanh` stops if `x` is not between -1 and 1. | About 240 instructions, or 160 for `f32`, with a square root and a division, or two divisions for `atanh`. Rarely exact arithmetic, about 10 microseconds. |
| `x.checked_sinh()`, `x.checked_cosh()`, `x.checked_acosh()`, `x.checked_atanh()` | `Option` of the type | `Some` with the result, or `None()` where the plain function would stop. | One comparison more. |
| `x.checked_exp()`, `x.checked_exp2()`, `x.checked_exp_m1()`, `x.checked_ln()`, `x.checked_log2()`, `x.checked_log10()`, `x.checked_ln_1p()` | `Option` of the type | `Some` with the result, or `None()` where the plain function would stop. | One comparison more. |
| `a.checked_add(b)`, `a.checked_sub(b)`, `a.checked_mul(b)`, `a.checked_div(b)`, `x.checked_sqrt()` | `Option` of the type | `Some` with the result, or `None()` where the plain operation would stop. | The operation, and turning the processor's float exceptions off and on around it. |
| `x.try_into()` | `Option[U]` | `Some` with `x` converted to the number type `U` its result goes to, or `None()` where the conversion would stop. | A few instructions. |
| `x.show()` | `string` | `x` in decimal, as described above. | About 55 nanoseconds up to `f64`. An `f128` takes exact arithmetic on whole numbers as long as the value needs, which is microseconds. |
| `text.parse()` | `Result[T, ParseError]` | The float nearest to the number in `text`, for any number of digits, with ties to the even one. The text is digits with an optional `-` in front, an optional dot with digits on both sides, and an optional exponent such as `e5`, `E+5` or `e-5`. The type is the float type the result goes to, so write it where nothing else says it. Gives `InvalidDigit(at: i64)` with the position where a digit or the end was expected, and `TooLarge()` or `TooSmall()` past the largest value. A value too close to zero gives `0.0`. | As `show`, and grows with the digits. |
| `b.read_float_le[T](index: i64)`, `b.read_float_be[T](index: i64)` | `Option[T]` | The float of type `T` (`f16`, `bf16`, `f32`, `f64` or `f128`) in the 2, 4, 8 or 16 bytes of `b` from `index`, lowest or highest byte first, or `None()` for the bits of an infinity or a NaN. `T` is an `explicit` type parameter. Stops if any of the bytes is outside `b`. | As the integer readers and `from_bits`. |
| `x.to_bits()` | `u16`, `u32` or `u64` | The bits of `x` in its binary format. `0.0` and `-0.0` both give 0, since they are one value. | Three instructions. |
| `bits.from_bits()` | `Option` of the float type | The float with the bits of a `u16`, `u32` or `u64`, or `None()` for the bits of an infinity or a NaN, which files and other programs can hold. For a `u16`, the result type chooses between `f16` and `bf16`. | One comparison. |

`f128` has `sqrt`, `abs`, `min`, `max`, `floor`, `ceil`, `trunc`, `round`, `try_into`, `show`, `parse` and the readers, which read 16 bytes. It has no `mul_add`, `checked_add` and its like, `to_bits` or `from_bits`, since no whole number type holds its 128 bits. Its operators come from `impl`s in `std/ops` that call these functions of `std/math/generic/number`, which a program can call as well:

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `a.plus(b)`, `a.minus(b)`, `a.times(b)`, `a.divide_by(b)` | `f128` | `a + b`, `a - b`, `a * b` and `a / b`. | About 900 to 1,000 instructions for the first three and 1,400 for a division. |
| `x.square_root()`, `x.negate()` | `f128` | The square root of `x`, which stops below zero, and `-x`. | About 1,000 instructions, and two. |
| `a.size_against(b)` | `i64` | -1, 0 or 1 as `a` is below, equal to or above `b`. | About 230 instructions. |
| `f128_of(value: T)`, `f128_to[T](value: f128)` | `f128`, `T` | The conversions that `f128(x)` and `T(x)` call, for any number type `T`. | As the operations. |
| `quad_from_bits(bits: Natural)` | `Option[f128]` | The `f128` with those 128 bits, or `None()` for an infinity or a NaN. | A comparison. |
| `x.split_bits()` | `FloatSplit` | The exponent field and the fraction bits of any float, for the exact text methods. | A few instructions, and a `Natural` for `f128`. |

`checked_add`, `checked_sub` and `checked_mul` belong to the trait `Checked` and `try_into` to the trait `Convert`, both in `std/src/math/generic/number/traits.qdx`, so one name serves integers and floats. A type is a target of `try_into` through the trait `ConversionTarget`, with its functions `from_integer` and `from_float`.

```qdx
fn half_of[T: Float](self: T) -> T { self * 0.5 }

fn main() -> i64 {
  let side = 6.25.sqrt();
  let level: Option[u8] = 300.5.try_into();
  let narrow: Result[f32, ParseError] = "1e-1".parse();
  print("round: {}", side.round().show());
  print("half_of: {}", side.half_of().show());
  print("checked_div: {}", side.checked_div(0.0).show());
  print("checked_mul: {}", side.checked_mul(4.0).show());
  print("try_into: {}", level.show());
  print("parse: {}", narrow.show());
  print("show: {}", (0.1 + 0.2).show());
  print("to_bits: {}", side.to_bits().to_be_bytes().hex_of());
  0
}
```

```output
round: 3.0
half_of: 1.25
checked_div: None()
checked_mul: Some(value: 10.0)
try_into: None()
parse: Ok(value: 0.1)
show: 0.30000000000000004
to_bits: 4004000000000000
```

## Big integers

A `BigInt` in `std/math/big/` is a whole number of any size, with a sign. It never wraps and never runs out of range, and it takes more memory as it grows. Use it where an `i64` is too small, since each operation on it takes many times as long as one on an `i64`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `big@std/math/big(value: i64)` | `BigInt` | `value` as a `BigInt`. A literal such as `5` is never one by itself. | One allocation. |
| `text.parse[BigInt@std/math/big]()` | `Result[BigInt, ParseError]` | The number written in `text`, with an optional `-` in front. Gives `Empty()` or `InvalidDigit(at: i64)`, and never `TooLarge()`. | Grows with the square of the digits. |
| `a + b`, `a - b`, `-a` | `BigInt` | The exact result. | Grows with the digits. |
| `a * b` | `BigInt` | The exact result. | Grows with the digits of `a` times those of `b`. |
| `a / b`, `a % b` | `BigInt` | The quotient, rounded toward zero, and what is left, as for an `i64`. Stops if `b` is zero. | As `a * b`. |
| `a.divide(&b)` | `DividedBig` | Both at once, in `quotient` and `rest`. | As one of them. |
| `a.to_i64()` | `Option[i64]` | `a` as an `i64`, or `None()` when it does not fit. | A few instructions. |
| `a.low_word()` | `u64` | The lowest 64 bits of `a`, as an `i64` that wrapped would hold them. | A few instructions. |
| `a.bit_length()` | `i64` | How many bits `a` takes without its sign, and 0 for zero. | A few instructions. |
| `a.is_zero()`, `a.is_negative()`, `a.abs()` | `bool`, `bool`, `BigInt` | | A few instructions. |
| `big_of_natural@std/math/big(value: Natural)` | `BigInt` | A [natural number]({{< relref "/reference/library/numbers#natural-numbers" >}}) as a `BigInt`. | None. |

It is compared, ordered, hashed and shown as other numbers are. An operator takes its two sides, so give a `.clone()` of one that is used again.

```qdx
fn factorial(n: i64) -> BigInt@std/math/big {
  let mut product = big@std/math/big(1);
  for i in 1..n + 1 { product = product * big@std/math/big(i); }
  product
}

fn main() -> i64 {
  print("{}", factorial(30));
  print("{}", factorial(30) / factorial(28));
  print("{}", "123456789012345678901234567890".parse[BigInt@std/math/big]().unwrap() % big@std/math/big(97));
  0
}
```

```output
265252859812191058636308480000000
870
52
```

## Natural numbers

Arbitrary-precision whole numbers (`Natural`) in `std/math/generic/natural/`, and IEEE-754 layout descriptors (`FloatLayout`) in `std/math/generic/number/`, shared by the exact path of the mathematical functions and by exact float formatting in `std/fmt/` and exact float parsing in `std/text/parse/`.

| Function | Result | Meaning |
| --- | --- | --- |
| `natural_of@std/math/generic/natural(value: u64)` | `Natural` | Makes a `Natural` from a `u64`. |
| `n.is_zero()`, `n.is_odd()`, `n.low_word()`, `n.bit_length()` | `bool`, `bool`, `u64`, `i64` | Queries zero/parity, low 64 bits, and bit width. |
| `n.word_at(index: i64)` | `u64` | The 64 bits from bit `64 * index` up, so `word_at(0)` is `low_word()`. |
| `n.plus(other)`, `n.minus(smaller)`, `n.size_against(other)` | `Natural`, `Natural`, `i64` | Addition, subtraction (`n >= smaller`), and three-way comparison. |
| `n.times(factor)`, `n.times_plus(factor, plus)`, `n.times_power_of_ten(power)`, `n.times_power_of_two(power)` | `Natural` | Scaling by a `u64` or by powers of 10 or 2. |
| `n.divide(divisor: &Natural)` | `Divided` | The whole part of the quotient in `quotient` and what is left in `rest`. Stops if the divisor is zero. |
| `n.product(other)`, `n.divide_by(divisor: u64)`, `n.without_low_bits(count: i64)` | `Natural` | The product of two naturals, the whole part of a quotient, and the value without its lowest `count` bits. |
| `x.layout()`, `l.exponent_past_largest()`, `l.smallest_unit()`, `l.infinity_bits()` | `FloatLayout`, `i64`, `i64`, `Natural` | Precision, exponent range and infinity bit pattern for `f16`, `bf16`, `f32`, `f64` and `f128`. |
