# Floating-point numbers (`N1`)

Status: 13 December 2026. `f32` and `f64` are built with their literals, operators, conversions, constants and stops, on Linux and Windows. They are documented in `docs/content/language/types.md`, `docs/content/internals/generated-code.md` and `docs/content/internals/reasons.md`. This document holds what is left. The project manifest (`manifest.md`) waits for step 2, since its JSON library has to read and show numbers such as `1.5`.

## Requirements

They hold for what is built and for what is left, in order of importance:

1. **The same bits everywhere.** A program gives the same result on every machine and OS, whatever the optimiser does.
2. **No value that is not a number.** A calculation either gives a finite number or stops the program.
3. **Equal values cannot be told apart.** Floats are compared, ordered, hashed, shown and encoded like every other value, so they work as map keys and in sorted lists.
4. **They fit beside the integer types.** Conversions, generics and functions follow the rules the integer types have.
5. **Full speed for `f32` and `f64`.** Each operation is one processor instruction.

Three rules follow for later work. No function comes from the system, so `sin`, `exp` and the rest are written in qdx. Each worker thread of `P11` sets MXCSR as the start routine does. `P14` can only vectorise a float loop whose lanes the source names, because changing the order of a sum changes its result.

## Functions for `f32` and `f64`

**One exact answer.** `sqrt`, `abs`, `min`, `max`, `floor`, `ceil`, `trunc`, `round` and `mul_add`, which multiplies and adds with one rounding. `sqrt` of a negative number stops the program. A remainder can be a library function later.

**Without stopping.** `checked_add`, `checked_sub`, `checked_mul`, `checked_div` and `checked_sqrt` give a `maybe`, with `missing()` where the plain operation would stop. The first three have the names the integers use. Each turns the exceptions off for one instruction, turns them on again and tests the exponent of the result, which is all ones only for infinity and NaN. Measured on 13 December 2026 on a Core i7-14650HX, this added about 0.6 ns to an addition and nothing measurable to a division. Letting the exception happen and going on from the handler costs nothing when the operation succeeds, but about 0.9 µs each time it fails, against a few nanoseconds here, so it was not chosen.

**Conversions.** `x.try_into()` gives `missing()` where the conversion would stop. `x.to_bits()` gives the bits as an unsigned integer. The way back, `from_bits`, gives a `maybe`, with `missing()` for the bits of a NaN or an infinity, since files and other programs can hold them.

**Zero.** `0.0` and `-0.0` are one value, so `show`, `hash`, `encode` and `to_bits` all write `0.0`.

## Text

- **Reading** gives the nearest value to the digits, for any number of digits.
- **Showing** writes the shortest text that reads back as the same value of the same type, always with a dot or an exponent, so a float never looks like an integer. `f64(2.0)` shows as `2.0`.
- Both start with one exact method on whole numbers of any size, which works for all five types. The compiler already reads literals that way in `compiler/source/rounding.qdx`. Faster methods (Lemire for reading, Ryu for showing) can replace it for `f32` and `f64` once a benchmark asks for them, checked against the exact one.

## Generics

- `float` is a closed trait in `core`, as `integer` is: `pub trait float = f16 | bf16 | f32 | f64 | f128`, with each type joining as it is built.
- `number` covers both, for code such as a `sum` that only needs `+`, `-` and `*`.
- A type parameter whose trait lists only float types becomes `f64` when nothing decides it.
- Every float type has `equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded` and `reported`.
- Files and messages are read through `bytes`, with readers such as `f32_le_at` beside the integer ones.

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
- **`f32`:** every value, for functions of one argument.
- **`f64` and `f128`:** the cases Berkeley TestFloat makes.
- **Text:** the collected hard cases for reading, and reading back what was shown.
- **Determinism:** one program that calculates with every type and hashes its results, with the hash written in the test, run on Linux and on Windows.

## Open questions

1. Whether code inside `ntdll.dll` can raise an exception with qdx's setting on, in which case the setting is put back around calls into Windows. Programs that print and grow the heap with it on have not raised one.
2. A later processor family may not be able to raise these exceptions. Such a target would need a test after each operation, which cost nothing measurable in an experiment.
3. Where the game engine's `fixed` stands now that floats are deterministic. Components of a world refuse floats, because worlds compare their fields word by word and would tell `0.0` from `-0.0`.

## Order of work

1. **Functions for `f32` and `f64`,** then the compiler is reseeded.
2. **Text and traits:** exact reading and showing, the traits above, `float` and `number`. The JSON library of `manifest.md` needs this much.
3. **`f16` and `bf16`.**
4. **`f128`,** with the upper half of a multiplication as a new operation.
5. **`f32x8` and `f64x4`.**
6. **`sin`, `cos`, `exp`, `log` and the rest,** in `std/math`.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each. The compiler's own source uses no floats until the seed knows them.

## Sources

- IEEE 754-2019, the standard for the formats and the operations.
- Figueroa, "When is double rounding innocuous?", 1995, for calculating small types in a larger one. <https://doi.org/10.1145/221332.221334>
- Adams, "Ryu: fast float-to-string conversion", PLDI 2018. <https://doi.org/10.1145/3192366.3192369>
- Lemire, "Number parsing at a gigabyte per second", 2021. <https://arxiv.org/abs/2101.11408>
- Berkeley TestFloat. <http://www.jhauser.us/arithmetic/TestFloat.html>
