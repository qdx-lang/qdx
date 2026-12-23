# Floating-point numbers (`N1`)

Status: 23 December 2026. `f16`, `bf16`, `f32`, `f64` and `f128` are built with their literals, operators, conversions, constants, stops, functions, text and traits, on Linux and Windows, and so are the vectors `f32x8` and `f64x4`. They are documented in `docs/content/language/types.md`, `docs/content/library/bytes.md`, `docs/content/library/traits.md`, `docs/content/internals/generated-code.md` and `docs/content/internals/reasons.md`. This document holds what is left. The JSON library of `manifest.md` has the text and traits it waited for.

## Requirements

They hold for what is built and for what is left, in order of importance:

1. **The same bits everywhere.** A program gives the same result on every machine and OS, whatever the optimiser does.
2. **No value that is not a number.** A calculation either gives a finite number or stops the program.
3. **Equal values cannot be told apart.** Floats are compared, ordered, hashed, shown and encoded like every other value, so they work as map keys and in sorted lists.
4. **They fit beside the integer types.** Conversions, generics and functions follow the rules the integer types have.
5. **Full speed for `f32` and `f64`.** Each operation is one processor instruction.

Three rules follow for later work. No function comes from the system, so `sin`, `exp` and the rest are written in qdx. Each worker thread of `P11` sets MXCSR as the start routine does. `P14` can only vectorise a float loop whose lanes the source names, because changing the order of a sum changes its result.

A remainder can be a library function later.

## Text

Reading and showing use one exact method on whole numbers of any size, in `std/text/parse/float.qdx` and `std/fmt/float/float.qdx`. It takes a type's precision and exponent bits, so it serves the types below too. Faster methods (Lemire for reading, Ryu for showing) can replace it for `f32` and `f64` once a benchmark asks for them, checked against the exact one.

## Generics

- `float` and `number` in `std/math/` gain each type as it is built, up to `f16 | bf16 | f32 | f64 | f128`.
- Every new type has `equality`, `ordering`, `shown`, `hashed`, `encoded`, `decoded` and `reported`, is read by `parse`, and has readers such as `f16_le_at`.

## `f128`

`f128` is built as the design said: the compiler knows the type, its literals and its 16 bytes, and its arithmetic is qdx in `std/math/f128.qdx` on two `u64` words. On 23 December 2026 its operations and its conversions to and from `f64` and to `f32` gave the results of Berkeley TestFloat, and `+`, `-`, `*`, `/` and `sqrt` gave those of Berkeley SoftFloat on 9 million more cases, many of them exact quotients and squares and their neighbours.

Division finds two digits of 58 bits from one reciprocal, and a square root starts from the root of an `f64` and corrects it twice. In instructions, against the software `__float128` of gcc 13 at `-O2`:

| Operation | qdx | gcc |
| --- | --- | --- |
| `+` | 916 | 134 |
| `*` | 893 | 201 |
| `/` | 1,378 | 190 |
| `sqrt` | 958 | 1,758 |

What is left is the cost of the records and calls of clear code, and the library stays as it is. An operation also takes 230 to 400 bytes of heap. `O1`'s inline small records remove the blocks, and `P10k` in `performance.md` the calls.

## Vectors

`f32x8` and `f64x4` are built as the design said, documented in `docs/content/language/lists.md`. A vector's type is `t_simd` with a lane that is an integer or a float kind, and its operations are one `so_float` case of the vector operations. Two details follow from Requirements 2 and 3. A reader gives an `option`, since bytes can hold the bits of an infinity or a NaN, and `cmpeq` and `cmpgt` give an integer mask, since a lane of all ones is a NaN. The bit operators and the bitcasts are left out for the same reasons. `f16` and `bf16` vectors are left for later, since they would be converted to `f32x8` for every step.

Measured on 23 December 2026 with `benches/float_vectors`, in instructions for each vector, against the same loops written with AVX2 and FMA intrinsics in C and built by gcc 13 with `-O2 -mavx2 -mfma -ffp-contract=off`, counted by callgrind:

| Loop | qdx | gcc |
| --- | --- | --- |
| `f32x8` dot product with `float_mul_add` | 16 | 5 |
| `f64x4` axpy, updating a `vec` in place | 27, 2 of them its copy | 6 |
| `f64x4` polynomial of degree 3 in registers | 15.3 | 10 |

The vector instructions are the same as gcc's. What is left is general code. Each `at(i)` computes its address with four instructions where gcc folds the index into the load, a `vec` whose length the loop does not test is checked on every read, and a loop that counts down tests its counter again after subtracting. gcc also keeps the polynomial's constants in registers across the loop, where qdx loads each one in every round. Those belong to `B2` in `lir.md` and `P10` in `performance.md`, and the library stays as it is.

## Calls

A function loses every `ymm` register at a call. Measured on 13 December 2026 on a Core i7-14650HX against `gcc -O2`, a loop of float arithmetic with no calls takes about 3% more time, while a recursion that keeps four floats across two calls takes 1.9 times as long. Each value live across a call is written to the frame as 32 bytes and read back. `P12` in `performance.md` is the pass that would keep them in registers.

## Tests

- **`f16` and `bf16`:** every pair of values, against the exact result.
- **`f32`:** every value, for functions of one argument. On 13 December 2026 square root, rounding, `abs`, the bits and the conversions to `f64`, `i64` and `i8` gave the results of a C program on all of them.
- **`f64` and `f128`:** the cases Berkeley TestFloat makes. `f128` passed its level 1 on 23 December 2026, and so did `f64` the same day, on 5.3 million cases of `+`, `-`, `*`, `/`, `float_sqrt`, `float_mul_add`, `float_floor`, `float_ceil`, `float_trunc`, the comparisons and the conversions to and from `f32` and the integer types, with the arithmetic also run four cases at a time in the lanes of `f64x4`. The cases left out were those with an infinity or a NaN in or out, and the conversions TestFloat marks invalid. qdx refused every such input when reading a float, and each of the 315,082 with finite inputs stopped with its message, scalar and in a lane. Level 2 passed the same way on 249 million cases of every function but `float_mul_add`, whose 181 billion cases are too many, and on 660 million of those, most of them random ones from 48 seeds. The readers refused the 186,600 inputs of level 2 that are not numbers, and its 4.7 million stops with finite inputs all gave their message, scalar and in a lane. The stops of `float_mul_add` were checked at level 1 only. On 13 December 2026 the operations on `f64` gave the results of a C program on 40 million sets of three values, half of them zeros, limits and values beside powers of two.
- **Text:** the collected hard cases for reading, and reading back what was shown. On 13 December 2026 `f32` and `f64` gave the right result for all 5.3 million numbers of `parse-number-fxx-test-data` that qdx accepts, and 39 million `f32` and 18 million `f64` values read back as themselves. The new types have to pass both.
- **Determinism:** one program that calculates with every type and hashes its results, with the hash written in the test, run on Linux and on Windows.

## Open questions

1. Whether code inside `ntdll.dll` can raise an exception with qdx's setting on, in which case the setting is put back around calls into Windows. Programs that print and grow the heap with it on have not raised one.
2. A later processor family may not be able to raise these exceptions. Such a target would need a test after each operation, which cost nothing measurable in an experiment.

## Order of work

1. **`sin`, `cos`, `exp`, `log` and the rest,** in `std/math`.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each. The compiler's own source uses no floats until the seed knows them.

## Sources

- IEEE 754-2019, the standard for the formats and the operations.
- Figueroa, "When is double rounding innocuous?", 1995, for calculating small types in a larger one. <https://doi.org/10.1145/221332.221334>
- Adams, "Ryu: fast float-to-string conversion", PLDI 2018. <https://doi.org/10.1145/3192366.3192369>
- Lemire, "Number parsing at a gigabyte per second", 2021. <https://arxiv.org/abs/2101.11408>
- Berkeley TestFloat. <http://www.jhauser.us/arithmetic/TestFloat.html>
- Tao, `parse-number-fxx-test-data`, the collected numbers for reading. <https://github.com/nigeltao/parse-number-fxx-test-data>
