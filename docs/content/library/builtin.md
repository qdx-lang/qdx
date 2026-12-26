---
title: Built in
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
| `embed(path: string)` | `string` or `bytes` | The contents of the file at `path`, read when the program is compiled. Only in a [constant]({{< relref "/language/functions#constants" >}}), a `const fn` or a `$`. | |
| `u8x32_splat(v)` .. `i64x4_splat(v)` | `u8x32` .. `i64x4` | A 256-bit SIMD vector with every lane set to `v`. | One broadcast. |
| `b.u8x32_le_at(offset: i64)` .. `b.i64x4_le_at(offset: i64)` | `u8x32` .. `i64x4` | 32 bytes loaded little-endian from `b` at `offset`. Stops if outside `b`. | One `vmovdqu` and bounds check. |
| `v.to_bytes()` | `bytes` | A 32-byte `bytes` copy of `v` in little-endian lane order. | One 32-byte allocation. |
| `v.lane(index: i64)` | lane type | The scalar element at `index`. Stops if `index` is outside the vector. | |
| `v.as_u8x32()` .. `v.as_i64x4()` | target vector type | Zero-cost `as_` bitcast between any two 256-bit SIMD vector types (`as_u8x32`, `as_i8x32`, `as_u16x16`, `as_i16x16`, `as_u32x8`, `as_i32x8`, `as_u64x4`, `as_i64x4`). | Zero instructions. |
| `a.andn(b)` | same vector | Bitwise `(~a) & b` across all 256 bits. | One `vpandn`. |
| `a.cmpeq(b)`, `a.cmpgt(b)` | same vector | Lane-wise equality or greater-than mask (all 1s per true lane, 0 per false lane). | |
| `v.movemask()` | `u32` | 32-bit mask built from the most significant bit of each byte of `v`. | One `vpmovmskb`. |
| `v.simd_shl(n)`, `v.simd_shr(n)`, `v.simd_shr_zero(n)` | same vector | Lane-wise shifts on 16/32/64-bit SIMD vectors (also written `<<`, `>>`, `>>>`), by the count modulo the width of a lane. | |
| `v.rotate_right(count: i64)` | same vector | Lane-wise right rotation on 32-bit and 64-bit SIMD vectors (`u32x8`, `i32x8`, `u64x4`, `i64x4`). | |
| `v.shuffle_bytes(mask)` | same vector | In-lane 16-byte lookup/shuffle using `mask` (`vpshufb`). | One `vpshufb`. |
| `a.unpack_lo32(b)`, `a.unpack_hi32(b)`, `a.unpack_lo64(b)`, `a.unpack_hi64(b)` | same vector | Interleave low or high 32-bit or 64-bit lanes within each 128-bit half. | One `vpunpck*`. |
| `a.permute_lo128(b)`, `a.permute_hi128(b)` | same vector | Combine the low (`0x20`) or high (`0x31`) 128-bit halves of `a` and `b`. | One `vperm2i128`. |
| `f32x8_splat(v)`, `f64x4_splat(v)` | `f32x8`, `f64x4` | A float vector with every lane set to `v`. | One broadcast. |
| `v.lane(index: i64)` on `f32x8` or `f64x4` | `f32` or `f64` | The float at `index`. Stops if `index` is outside the vector. | One permute or less for a written index, a store and a load otherwise. |
| `v.float_sqrt()` .. `v.float_mul_add(w, u)` on `f32x8` or `f64x4` | same vector | The float functions above, lane by lane, with the same stops. | One instruction, or two with a constant for `float_abs`. |
| `v.float_to_bits()`, `v.to_bytes()` on `f32x8` or `f64x4` | `u32x8` or `u64x4`, `bytes` | The bits of every lane, with `-0.0` given as `0.0`. | One addition, and the copy for `to_bytes`. |
| `a.cmpeq(b)`, `a.cmpgt(b)` on `f32x8` or `f64x4` | `u32x8` or `u64x4` | Lane-wise equality or greater-than mask, all ones per true lane. | One `vcmpps` or `vcmppd`. |

```qdx
fn last_byte(data: bytes) -> u8 { data.byte_at(data.len()) }

fn main() -> i64 { i64(last_byte("abc")) }
```

```stops
1:40: error: byte_at: index is outside the bytes
```

## Dynamic arrays

In `std/collections/vec/`. `Vec[T]` is an immutable contiguous array with O(1) indexing, built on `empty_vec`, `vec_with_capacity`, `len`, `vec_at`, `vec_with_at`, `vec_push` and `vec_truncate`. `Vec[T]` implements `Equal`, `Order`, `Hash`, `Show`, `Encode`, `Decode` and `Report` when `T` does, and supports `++` through `append`. Its items lie side by side at the size of their type, so a `u8` or a `bool` takes one byte, a `u32` or a `char` four and an `i64` eight. A union whose cases have no fields takes one byte too, when it has at most 256 of them. Any other record, union value, `string` or `bytes` takes eight for its address.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `v.at(index: i64)` | `T` | The item at `index`. Stops if `index` is outside `v`. | One load and one bounds check. |
| `v.get(index: i64)` | `Option[T]` | `Some` with the item at `index`, or `None()` outside `v`. | |
| `v.with_at(index: i64, value: T)` | `Vec[T]` | A `Vec` with `value` at `index`. Stops if `index` is outside `v`. | |
| `v.push(value: T)` | `Vec[T]` | A `Vec` with `value` appended at the end. | |
| `v.truncate(new_len: i64)` | `Vec[T]` | A `Vec` shortened to `new_len` items. Stops if `new_len` is outside `0..len`. | |
| `v.pop()` | `VecPop[T]` | `VecEmpty()` when empty, or `vec_item(value, rest)` with the last item and the shortened `Vec`. | |
| `v.last()` | `Option[T]` | `Some` with the last item, or `None()` when empty. | |
| `v.is_empty()` | `bool` | Whether `v.len() == 0`. | |
| `v.clear()` | `Vec[T]` | An empty `Vec` (`v.truncate(0)`). | |
| `v.without_last()` | `Vec[T]` | `v` without its last item. Stops when empty. | |
| `v.slice(start: i64, end: i64)` | `Vec[T]` | A new `Vec` with items from `start` up to `end`. Stops if outside `v`. | Copies the range. |
| `v.append(back: Vec[T])` | `Vec[T]` | `v` followed by `back` (also written `v ++ back`). | |
| `vec_repeat(value: T, count: i64)` | `Vec[T]` | A `Vec` holding `value` `count` times. Stops if `count` is negative. | One allocation, filled by doubling. |
| `v.to_bytes()` | `bytes` | The items of a `Vec[u8]` as `bytes`. | One allocation, and a copy of each byte. |
| `items.to_vec()`, `v.to_list()` | `Vec[T]`, `List[T]` | Convert between `List[T]` and `Vec[T]`. | Linear. |
| `v.reverse()` | `Vec[T]` | The items of `v` in reverse order. | |
| `v.join(separator)` | `string` or `bytes` | The items of a `Vec[string]` or a `Vec[bytes]` in one run, with `separator` between each two. | One allocation, and one copy of each item. |
| `v.contains(item: T)` | `bool` | Whether `item` appears in `v`, for `T: Equal`. | |
| `v.index_of(item: T)` | `Option[i64]` | The first position holding `item`, or `None()`, for `T: Equal`. | Grows with the length. |
| `v.map(f: fn(T) -> U)` | `Vec[U]` | Each item transformed by `f`. | |
| `v.filter(keep: fn(T) -> bool)` | `Vec[T]` | Items for which `keep` is true. | One allocation, with room for every item of `v`. |
| `v.fold(start: S, step: fn(S, T) -> S)` | `S` | Reduces `v` from left to right. | |
| `v.any(holds: fn(T) -> bool)`, `v.all(holds: fn(T) -> bool)` | `bool` | Whether any or every item satisfies `holds`. | |
| `v.first_where(holds: fn(T) -> bool)` | `Option[T]` | The first item satisfying `holds`, or `None()`. | |
| `v.sort()`, `v.sort_by(key: fn(T) -> K)` | `Vec[T]` | Sorted by item order or by `key`, with equal items kept in their order. Items already in order are given back as they are. | O(n log n). Uses room for `2n` items while it works. |

## SIMD vectors

In `std/arch/simd/`. The closed trait `Simd` covers all eight 256-bit integer vector types (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`), implementing `Show`, `Hash` and `Report`, and `std/ops` gives them `Equal` and the operators they take.

| Function | Result | Meaning |
| --- | --- | --- |
| `b.read_simd[V](offset: i64)` | `V` | 32 bytes loaded little-endian from `b` at `offset` as any 256-bit SIMD type `V`. `V` is an `explicit` type parameter. |
| `v.as_simd[U]()` | `U` | Zero-cost bitcast from any 256-bit SIMD vector `v` to another SIMD type `U`. `U` is an `explicit` type parameter. |
| `x.splat()` | matching SIMD vector | A 256-bit SIMD vector with every lane set to `x` (`u8` → `u8x32`, ..., `i64` → `i64x4`). |
| `u32x8_from@std/arch/simd(a0..a7)`, `i32x8_from@std/arch/simd(a0..a7)` | `u32x8`, `i32x8` | Pack 8 scalar 32-bit lanes into a 256-bit vector. |
| `u64x4_from@std/arch/simd(a0..a3)`, `i64x4_from@std/arch/simd(a0..a3)` | `u64x4`, `i64x4` | Pack 4 scalar 64-bit lanes into a 256-bit vector. |
| `f32x8_from@std/arch/simd(a0..a7)`, `f64x4_from@std/arch/simd(a0..a3)` | `f32x8`, `f64x4` | Pack 8 `f32` or 4 `f64` lanes into a float vector. |
| `b.f32x8_le_at(offset: i64)`, `b.f64x4_le_at(offset: i64)` | `Option[f32x8]`, `Option[f64x4]` | 32 bytes loaded little-endian from `b` at `offset`, or `None()` when any lane holds the bits of an infinity or a NaN. Stops if outside `b`. |

The closed trait `FloatSimd` covers `f32x8` and `f64x4` and implements `Show`, `Hash` and `Report` the same way, with `-0.0` given as `0.0`, and `std/ops` gives them `Equal`, `Add`, `Subtract`, `Multiply`, `Divide` and `Negate`. `x.splat()` on an `f32` or `f64` gives the float vector with every lane set to `x`.
