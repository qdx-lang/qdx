---
title: Built-in functions
weight: 1
---

Provided by the compiler. No file is needed. Positions count from zero. A built-in that "stops the program" writes the file, line and column of the call and the message to standard error, and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `halt(status: i64)` | `never` | Ends the program with that exit status. | |
| `raw_stop(message: string)` | `never` | Writes `message` to standard error and exits with status 1. | |
| `expect(holds: bool)` | `i64` | Returns 0 if `holds` is true. Otherwise stops the program with `expect: the condition is false`. | |
| `b.len()` | `i64` | The number of bytes in `b`. Given a `Vec`, the number of its items. Given a list, the number of its items. | For a list, grows with its length. |
| `empty_vec[T]()` | `Vec[T]` | An empty dynamic array of `T`. | Allocates nothing. |
| `vec_with_capacity[T](cap: i64)` | `Vec[T]` | An empty dynamic array with space reserved for `cap` items. Stops if `cap` is negative, or more than memory can hold. | One allocation. |
| `raw_vec[T](length: i64)` | `Vec[T]` | A `Vec` of `length` items that hold nothing yet. Every item must be written with `with_at` or `raw_vec_copy` before it is read. Stops if `length` is negative, or more than memory can hold. | One allocation. |
| `raw_vec_copy[T](to: Vec[T], at: i64, from: Vec[T], start: i64, count: i64)` | `Vec[T]` | `to`, after the `count` items of `from` that begin at `start` are written over its items from `at`. It changes `to` where it is and checks no range, so `to` must be a `Vec` from `raw_vec` that nothing else holds. | One block copy. |
| `raw_vec_at[T](v: Vec[T], index: i64)` | `T` | The item of `v` at `index`, which must be inside `v`, since nothing checks it. | One load. |
| `v.vec_at(index: i64)` | `T` | The item of `v` at `index`. Stops if `index` is outside `v`. | One load and one bounds check. |
| `v.vec_with_at(index: i64, value: T)` | `Vec[T]` | A `Vec` with `value` at `index`. Stops if `index` is outside `v`. | |
| `v.vec_push(value: T)` | `Vec[T]` | A `Vec` with `value` appended at the end. | |
| `v.vec_truncate(new_len: i64)` | `Vec[T]` | A `Vec` shortened to `new_len` items. Stops if `new_len` is outside `0..len`. | |
| `heap_size()` | `i64` | The number of bytes the program's values take on the heap now. 0 when `main` starts. | |
| `opaque[T](value: T)` | `T` | `value` unchanged. The compiler assumes nothing about what comes out, so it cannot work the result out while compiling, call a function value it hides directly, or remove the work that made `value`. `std/test/bench` uses it to keep a measured body from being optimized away. | A push and a pop, or one vector move. |
| `value.byte()` | `bytes` | One byte holding the `u8` `value`. | |
| `b.byte_at(index: i64)` | `u8` | The byte of `b` at `index`. Stops the program if `index` is outside `b`. | |
| `b.u16_le_at(index: i64)`, `b.u32_le_at(index: i64)`, `b.u64_le_at(index: i64)` | `u16`, `u32`, `u64` | The number in the 2, 4 or 8 bytes of `b` from `index`, lowest byte first. Stops the program if any of them is outside `b`. | One load and one bounds check. |
| `b.slice(start: i64, end: i64)` | `bytes` | The bytes of `b` from `start` up to, not including, `end`. Stops the program if the range is outside `b`. | Copies the range. |
| `s.to_bytes()` | `bytes` | The bytes of the `string` `s`. | None. |
| `x.rotate_right(count: i64)` | the type of `x` | The bits of `x` rotated right by `count` modulo the width of its type, so a `u32` rotates 32 bits and a `u64` 64. | One instruction, or two for a signed type narrower than 64 bits. |
| `x.rotate_left(count: i64)` | the type of `x` | The bits of `x` rotated left by `count` modulo the width of its type. | As `rotate_right`. |
| `a.add_overflows(b)`, `a.sub_overflows(b)`, `a.mul_overflows(b)` | `bool` | Whether `a + b`, `a - b` or `a * b` would wrap in the type of `a` and `b`, which must be the same integer type. | The operation in that width and a read of the processor's flag. |
| `x.swap_bytes()` | the type of `x` | The bytes of `x` in reverse order, for every integer type from 16 bits up. | As `rotate_right`. |
| `a.mul_high(b)` | the type of `a` | The upper 64 bits of the 128-bit product of `a` and `b`, both `u64` or both `i64`, signed for `i64`. | One `mul` or `imul`, which also writes `rdx`. |
| `x.leading_zeros()` | `i64` | The number of zero bits above the highest set bit of `x`, within the width of its type, which is the whole width when `x` is 0. For every integer type. | One `lzcnt`, or three instructions for a type narrower than 32 bits. |
| `x.compare_with(y)` | `i64` | -1, 0 or 1 as `x` is less than, equal to or greater than `y`, both of one integer type, comparing an unsigned type by its unsigned value. The `order` of every integer type is written with it. | One comparison. |
| `b.compare_with(other: bytes)` | `i64` | -1, 0 or 1 as the bytes `b` sort before, equal or after `other`, byte by byte and then by length. The `order` of `bytes` is written with it. | Grows with the common length. |
| `x.float_sqrt()` | the type of `x` | The value nearest to the square root of the float `x`. Stops if `x` is below zero. | One instruction, and the rounding of an `f16` or `bf16`. |
| `x.float_abs()` | the type of `x` | The float `x` without its sign. | One instruction and one load. |
| `x.float_min(y)`, `x.float_max(y)` | the type of `x` | The smaller or the larger of two floats of one type. | One instruction. |
| `x.float_floor()`, `x.float_ceil()`, `x.float_trunc()` | the type of `x` | The nearest whole number at or below the float `x`, at or above it, or toward zero, so `-2.5` gives `-3.0`, `-2.0` and `-2.0`. | One instruction. |
| `x.float_mul_add(y, z)` | the type of `x` | `x * y + z` on three floats of one type, `f32` or `f64`, rounded once. Stops if the result is too large for the type. | One instruction. |
| `x.float_to_bits()` | `u16`, `u32` or `u64` | The bits of the float `x` as an unsigned integer of its size. `0.0` and `-0.0` both give 0. | Three to five instructions. |
| `embed(path: string)` | `string` or `bytes` | The contents of the file at `path`, read when the program is compiled. Only in a [constant]({{< relref "/reference/language/functions#constants" >}}), a `const fn` or a `$`. | |

A rotation takes any count, negative or large, modulo the width of its type, as the processor's own rotation instruction does, so it gives the same result on every machine and is one instruction where the machine has one. Writing it with shifts, as `(x >> n) | (x << (32 - n))` on a `u32`, needs `n` from 1 to 31 and costs several operations.

```qdx
fn last_byte(data: bytes) -> u8 { data.byte_at(data.len()) }

fn main() -> i64 { i64(last_byte("abc")) }
```

```stops
1:40: error: byte_at: index is outside the bytes
```
