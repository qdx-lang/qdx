---
title: From a running program
weight: 14
---

A program that stops because of an error writes one line to standard error and exits with status 1.

## division by zero

```qdx
fn average(sum: i64, rounds: i64) -> i64 { sum / rounds }

fn main() -> i64 { average(17, 0) }
```

```stops
1:48: error: division by zero
```

Raised by `/` and `%` when the right side is zero, for integers and floats, where `-0.0` is zero too, and by `/` on `f32x8` and `f64x4` when any lane of the right side is zero. The position is the operator in the source. Check the divisor before dividing.

## the result is too large for ...

```qdx
fn scaled(value: f64, by: f64) -> f64 { value * by }

fn main() -> i64 { if scaled(1e200, 1e200) > 0.0 { 0 } else { 1 } }
```

```stops
1:47: error: the result is too large for f64
```

Raised by `+`, `-`, `*`, `/` and `float_mul_add` on floats, or on one lane of a float vector, when the result is past the largest value of the type, where other languages give infinity. The position is the operator or the call in the source. Converting a float that is too large, as with `f32(x)` from an `f64`, says `the float is too large for f32`, and converting an integer that is too large with `f16(n)` says `the integer is too large for f16`. `checked_add`, `checked_mul` and the others give `None()` instead. `exp`, `exp2`, `exp_m1`, `pow`, `hypot`, `sinh`, `cosh` and the `tan` of an `f16` say the same without a position, and their `checked_` forms give `None()`.

## the logarithm of a number that is not above zero

```qdx
fn growth(ratio: f64) -> f64 { ratio.ln() }

fn main() -> i64 { if growth(0.0) > 0.0 { 0 } else { 1 } }
```

```stops
the logarithm of a number that is not above zero
```

Raised by `ln`, `log2` and `log10` on zero or a float below zero, which have no logarithm, and by `ln_1p` on -1 or a float below it. Compare the value first, or call the `checked_` form, such as `checked_ln`.

## a negative number raised to a power that is not whole

```qdx
fn grown(base: f64, by: f64) -> f64 { base.pow(by) }

fn main() -> i64 { if grown(-8.0, 0.5) > 0.0 { 0 } else { 1 } }
```

```stops
a negative number raised to a power that is not whole
```

Raised by `pow`, since such a power is not a real number. The cube root of a number below zero is `x.cbrt()`. Zero raised to a power below zero stops with `division by zero`. `checked_pow` gives `None()` for both.

## the inverse sine of a number outside -1 to 1

```qdx
fn slope(rise: f64, along: f64) -> f64 { (rise / along).asin() }

fn main() -> i64 { if slope(3.0, 2.0) > 0.0 { 0 } else { 1 } }
```

```stops
the inverse sine of a number outside -1 to 1
```

Raised by `asin`, since no angle has such a sine. `acos` says `the inverse cosine of a number outside -1 to 1`. Rounding can push a quotient just past 1, so limit it first, as in `x.min(1.0).max(-1.0)`, or call `checked_asin` or `checked_acos`. For the angle of a point, `y.atan2(x)` needs no quotient and never stops.

## the inverse hyperbolic tangent of a number that is not between -1 and 1

```qdx
fn rapidity(speed: f64, limit: f64) -> f64 { (speed / limit).atanh() }

fn main() -> i64 { if rapidity(2.0, 2.0) > 0.0 { 0 } else { 1 } }
```

```stops
the inverse hyperbolic tangent of a number that is not between -1 and 1
```

Raised by `atanh`, also for -1 and 1 themselves, since a hyperbolic tangent only comes near them. `acosh` says `the inverse hyperbolic cosine of a number below 1`, because no hyperbolic cosine is smaller than 1. Compare the value first, or call `checked_atanh` or `checked_acosh`.

## the square root of a negative number

```qdx
fn side(area: f64) -> f64 { area.float_sqrt() }

fn main() -> i64 { if side(-4.0) > 0.0 { 0 } else { 1 } }
```

```stops
1:34: error: the square root of a negative number
```

Raised by `float_sqrt` on a float below zero, or on a float vector with such a lane, which has no square root. `sqrt` in `std/math/generic/number/float.qdx` is written on it, so there the position is in that file. The square root of `-0.0` is zero. Compare the value with zero first, or call `checked_sqrt`.

## the float does not fit in ...

```qdx
fn whole(value: f64) -> u8 { u8(value) }

fn main() -> i64 { i64(whole(256.0)) }
```

```stops
1:30: error: the float does not fit in u8
```

Raised by a conversion from a float to an integer type that cannot hold the part before the dot. Compare the value with the bounds of the type first.

## outside the bytes, outside the arguments

```qdx
fn last_byte(data: bytes) -> u8 { data.byte_at(data.len()) }

fn main() -> i64 { i64(last_byte("abc")) }
```

```stops
1:40: error: byte_at: index is outside the bytes
```

Raised by the built-ins that take a position or a byte value. The position is the call in the source.

| Message | From |
| --- | --- |
| `byte_at: index is outside the bytes` | `byte_at` on `bytes`, when the index is negative or not less than the length |
| `u16_le_at: index is outside the bytes`, and the same for `u32_le_at` and `u64_le_at` | the readers, when the index is negative or the bytes it reads run past the length |
| `u8x32_le_at: offset is outside the bytes`, and the same for each vector type's reader | the vector readers, when the offset is negative or the 32 bytes they read run past the length |
| `slice: range is outside the bytes` | `slice` on `bytes`, when `start` is negative, `start` is after `end`, or `end` is past the length |
| `position ... is outside a string of ... bytes` | `byte_at`, `slice`, `char_at` and `char_end` on a `string`, with no position in the source |
| `position ... is inside a character of the string` | `slice`, `char_at` and `char_end`, when a position is not between two characters |
| `a slice of a string cannot start at position ... and end before it at position ...` | `slice` on a `string`, when `start` is after `end` |
| `argument ... is not valid UTF-8, so it cannot be read as text` | `arg`, when the argument holds bytes that belong to no character |
| `arg: index is outside the arguments` | `arg`, when the index is negative or not less than `arg_count()` |
| `at: index is outside the vec`, `with_at: index is outside the vec` | `vec.at` and `vec.with_at`, when the index is negative or not less than the length |
| `truncate: length is outside the vec` | `vec.truncate`, when the new length is negative or greater than the length |
| `raw_vec: length is negative` | `raw_vec`, when the length is below zero |
| `vec_with_capacity: capacity is negative` | `vec_with_capacity`, when the capacity is below zero |
| `lane: index is outside the vector` | SIMD `lane`, when the lane index is negative or not less than the vector's lane count |
| `expect: the condition is false` | `expect`, when its argument is `false` |
| `function_at` / `function_hash_at` bounds or closure error | `function_at` or `function_hash_at`, when the index is out of range or `function_at` points at a closure |

Check the index against `len` or `arg_count()` first.

## out of memory

```text
error: out of memory
```

Raised when the program needs more heap and the kernel will not give it, for example because of a limit set with `ulimit -d`. It has no position, because any allocation can raise it. A `vec_with_capacity` whose items would not fit in the addresses a program has raises it without asking the kernel. Wrap temporary work in a [region]({{< relref "/reference/language/regions" >}}) so its memory is given back.

## this recursion is too deep for a stack of 64 MB

```qdx
fn len_of(items: List[i64]) -> i64 {
  match items { Nil() => 0, Cons(_, tail) => 1 + len_of(tail) }
}

fn numbers(n: i64, rest: List[i64]) -> List[i64] { if n == 0 { rest } else { numbers(n - 1, Cons(head: n, tail: rest)) } }

fn main() -> i64 { len_of(numbers(5000000, [])) }
```

```stops
error: this recursion is too deep for a stack of 64 MB
```

A function that still has work to do after it calls itself keeps its place on the stack until that call returns. `len_of` adds 1 after each call, so 5,000,000 items need 5,000,000 places. Carry the result in a parameter, so that the call is the last thing the function does. It then uses no stack, however long the list is.

```qdx
fn len_of(items: List[i64], sum: i64) -> i64 {
  match items { Nil() => sum, Cons(_, tail) => len_of(tail, sum + 1) }
}

fn main() -> i64 { print("{}", len_of([4, 5, 6], 0)) }
```

```output
3
```

A recursion that never ends stops with the same message. See [repetition]({{< relref "/reference/language/functions#calls-that-repeat" >}}).

## the system has no room for a stack of 64 MB

```text
error: the system has no room for a stack of 64 MB
```

A program reserves the addresses of its stack when it starts. The system refuses them when a limit such as `ulimit -v` is below that. The addresses take no memory by themselves, so raise the limit.

## this program needs an x86-64-v3 processor and Linux 5.14 or later

```text
error: this program needs an x86-64-v3 processor and Linux 5.14 or later
```

Raised when the processor executes an x86-64-v3 instruction it does not support (handled via `SIGILL`), or when a library call such as `image_command@std/os/exec` asks for a Linux 5.14+ system call the kernel lacks (`error_no_such_call@std/os/syscall/linux`). The text is `older_machine@std/os/syscall/linux`. A program built for `x86_64-windows` says `Windows 10 1809` in place of `Linux 5.14`, and stops with it when it starts on an older Windows build, or when the processor cannot run an AVX instruction.

## unknown target

```text
error: unknown target 'aarch64-linux'
qdx builds for x86_64-linux, x86_64-windows
```

Raised by `qdx build` and `qdx run` when `--target` names a target the compiler cannot build for, with exit status 2. The second line lists the ones it can.

## Messages from the library

A library function that cannot do what it was asked calls `panic`. These messages have no position.

| Message | From |
| --- | --- |
| `unwrap on err: ...` | `result.unwrap`, showing the unwrapped error |
| `unwrap on none` | `option.unwrap` |
| `error: ...` | `main` returning `Result[i64, E]` with `Err`, showing the error |
| `write failed` | `print` when writing to standard output fails |
| `slice: range is outside the vec` | `vec.slice`, when `start` or `end` is outside `0..len` |

```qdx
fn main() -> i64 { "12a".parse().unwrap() }
```

```stops
unwrap on err: InvalidDigit(at: 2)
```

## Stopping with no message

A wrong address given to a `raw_` function ends a program without a message, because the operating system stops it first.
