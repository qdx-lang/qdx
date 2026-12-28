---
title: SIMD vectors
weight: 9
---

A SIMD vector holds 256 bits as several numbers of one type, and one instruction works on all of them. [Lists and vectors]({{< relref "/reference/language/lists#simd-vectors" >}}) has the types.

## Built in

Provided by the compiler. No file is needed.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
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

## In the library

In `std/arch/simd/`. The closed trait `Simd` covers all eight 256-bit integer vector types (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`), implementing `Show`, `Hash`, `Clone` and `Report`, and `std/ops` gives them `Equal` and the operators they take.

| Function | Result | Meaning |
| --- | --- | --- |
| `b.read_simd[V](offset: i64)` | `V` | 32 bytes loaded little-endian from `b` at `offset` as any 256-bit SIMD type `V`. `V` is an `explicit` type parameter. |
| `v.as_simd[U]()` | `U` | Zero-cost bitcast from any 256-bit SIMD vector `v` to another SIMD type `U`. `U` is an `explicit` type parameter. |
| `x.splat()` | matching SIMD vector | A 256-bit SIMD vector with every lane set to `x` (`u8` → `u8x32`, ..., `i64` → `i64x4`). |
| `u32x8_from@std/arch/simd(a0..a7)`, `i32x8_from@std/arch/simd(a0..a7)` | `u32x8`, `i32x8` | Pack 8 scalar 32-bit lanes into a 256-bit vector. |
| `u64x4_from@std/arch/simd(a0..a3)`, `i64x4_from@std/arch/simd(a0..a3)` | `u64x4`, `i64x4` | Pack 4 scalar 64-bit lanes into a 256-bit vector. |
| `f32x8_from@std/arch/simd(a0..a7)`, `f64x4_from@std/arch/simd(a0..a3)` | `f32x8`, `f64x4` | Pack 8 `f32` or 4 `f64` lanes into a float vector. |
| `b.f32x8_le_at(offset: i64)`, `b.f64x4_le_at(offset: i64)` | `Option[f32x8]`, `Option[f64x4]` | 32 bytes loaded little-endian from `b` at `offset`, or `None()` when any lane holds the bits of an infinity or a NaN. Stops if outside `b`. |

The closed trait `FloatSimd` covers `f32x8` and `f64x4` and implements `Show`, `Hash`, `Clone` and `Report` the same way, with `-0.0` given as `0.0`, and `std/ops` gives them `Equal`, `Add`, `Subtract`, `Multiply`, `Divide` and `Negate`. `x.splat()` on an `f32` or `f64` gives the float vector with every lane set to `x`.
