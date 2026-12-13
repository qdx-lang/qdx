# Floating-point numbers (`N1`)

Status: 13 December 2026. `f32` and `f64` are built with their literals, operators, conversions, constants, stops, functions, text and traits, on Linux and Windows. They are documented in `docs/content/language/types.md`, `docs/content/library/bytes.md`, `docs/content/library/traits.md`, `docs/content/internals/generated-code.md` and `docs/content/internals/reasons.md`. This document holds what is left. The JSON library of `manifest.md` has the text and traits it waited for.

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

Reading and showing use one exact method on whole numbers of any size, in `core/num/read_float.qdx` and `core/num/show_float.qdx`. It takes a type's precision and exponent bits, so it serves the types below too. Faster methods (Lemire for reading, Ryu for showing) can replace it for `f32` and `f64` once a benchmark asks for them, checked against the exact one.

## Generics

- `float` and `number` in `core/marker/` gain each type as it is built, up to `f16 | bf16 | f32 | f64 | f128`.
- Every new type has `equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded` and `reported`, is read by `parse`, and has readers such as `f16_le_at`.

## The other types

| Type | Bits | Significant decimal digits | Largest value | How it is calculated |
| --- | --- | --- | --- | --- |
| `f16` | 16 | about 3 | 65,504 | In `f32`, then rounded once |
| `bf16` | 16 | about 2 | about 3.4e38 | In `f32`, then rounded once |
| `f128` | 128 | about 34 | about 1.2e4932 | By library code in qdx |

`f16` and `f128` are binary formats of IEEE 754. `bf16` is the upper half of an `f32`, which machine learning uses. In memory they take two, two and sixteen bytes. Rust still has `f16` and `f128` as experimental types.

**Small types through `f32`.** x86-64-v3, the processor level qdx needs, has no arithmetic for `f16` or `bf16`, only conversions between `f16` and `f32`. Calculating in `f32` and rounding once more gives exactly the result of rounding once, because an `f32` holds more than twice the digits of either type plus two (Figueroa, 1995). On 13 December 2026 a test of 224 million pairs, one in 37 of all pairs, found no wrong result for `+`, `-`, `*` and `/` in either type. The processor converts to `f16` by itself and raises the exception for a value too large. Rounding to `bf16` is done on the bits, since the processor's own instruction for it needs a later level and drops the smallest values, so `bf16` needs a test of its own for a result too large.

**`f128` in the library.** No x86-64 processor calculates with `f128`. Its operations are functions in `core`, on two `u64` words, so the compiler knows the type and its literals but not its arithmetic. They need the upper half of a 64-bit multiplication, which qdx has no operation for today, and tests of their own for the results that stop. `f128` will be many times slower than `f64`, and the documentation has to say so.

## Vectors

`f32x8` and `f64x4` join the integer vectors, with the same names for loading, storing and lanes, and the same rules for stopping and rounding. The exceptions caught one bad lane among eight when measured. `f16` and `bf16` vectors are left for later, since they would be converted to `f32x8` for every step.

## Calls

A function loses every `ymm` register at a call. Measured on 13 December 2026 on a Core i7-14650HX against `gcc -O2`, a loop of float arithmetic with no calls takes about 3% more time, while a recursion that keeps four floats across two calls takes 1.9 times as long. Each value live across a call is written to the frame as 32 bytes and read back. `P12` in `performance.md` is the pass that would keep them in registers.

## Tests

- **`f16` and `bf16`:** every pair of values, against the exact result.
- **`f32`:** every value, for functions of one argument. On 13 December 2026 square root, rounding, `abs`, the bits and the conversions to `f64`, `i64` and `i8` gave the results of a C program on all of them.
- **`f64` and `f128`:** the cases Berkeley TestFloat makes. They have not been run yet. On 13 December 2026 the operations on `f64` gave the results of a C program on 40 million sets of three values, half of them zeros, limits and values beside powers of two.
- **Text:** the collected hard cases for reading, and reading back what was shown. On 13 December 2026 `f32` and `f64` gave the right result for all 5.3 million numbers of `parse-number-fxx-test-data` that qdx accepts, and 39 million `f32` and 18 million `f64` values read back as themselves. The new types have to pass both.
- **Determinism:** one program that calculates with every type and hashes its results, with the hash written in the test, run on Linux and on Windows.

## Open questions

1. Whether code inside `ntdll.dll` can raise an exception with qdx's setting on, in which case the setting is put back around calls into Windows. Programs that print and grow the heap with it on have not raised one.
2. A later processor family may not be able to raise these exceptions. Such a target would need a test after each operation, which cost nothing measurable in an experiment.
3. Where the game engine's `fixed` stands now that floats are deterministic. Components of a world refuse floats, because worlds compare their fields word by word and would tell `0.0` from `-0.0`.

## Order of work

1. **`f16` and `bf16`.**
2. **`f128`,** with the upper half of a multiplication as a new operation.
3. **`f32x8` and `f64x4`.**
4. **`sin`, `cos`, `exp`, `log` and the rest,** in `std/math`.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each. The compiler's own source uses no floats until the seed knows them.

## Sources

- IEEE 754-2019, the standard for the formats and the operations.
- Figueroa, "When is double rounding innocuous?", 1995, for calculating small types in a larger one. <https://doi.org/10.1145/221332.221334>
- Adams, "Ryu: fast float-to-string conversion", PLDI 2018. <https://doi.org/10.1145/3192366.3192369>
- Lemire, "Number parsing at a gigabyte per second", 2021. <https://arxiv.org/abs/2101.11408>
- Berkeley TestFloat. <http://www.jhauser.us/arithmetic/TestFloat.html>
- Tao, `parse-number-fxx-test-data`, the collected numbers for reading. <https://github.com/nigeltao/parse-number-fxx-test-data>
