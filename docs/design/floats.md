# Floating-point numbers (`N1`)

Status: draft, 13 December 2026. The owner chose the five types, that they must be deterministic, and that this comes before the project manifest (`manifest.md`), whose JSON library needs a type for numbers such as `1.5`. It comes after compact storage (`storage.md`), so that small types take their own size in memory.

## Requirements

In order of importance:

1. **The same bits everywhere.** A program gives the same result on every machine and OS, whatever the optimiser does.
2. **No value that is not a number.** A calculation either gives a finite number or stops the program, as dividing a whole number by zero does.
3. **Equal values cannot be told apart.** Floats are compared, ordered, hashed, shown and encoded like every other value, so they work as map keys and in sorted lists.
4. **They fit beside the integer types.** Conversions, generics and literals follow the rules the integer types have.
5. **Full speed for `f32` and `f64`.** Each operation is one processor instruction.

## The types

| Type | Bits | Significant decimal digits | Largest value | How it is calculated |
| --- | --- | --- | --- | --- |
| `f16` | 16 | about 3 | 65,504 | In `f32`, then rounded once |
| `bf16` | 16 | about 2 | about 3.4e38 | In `f32`, then rounded once |
| `f32` | 32 | about 7 | about 3.4e38 | By the processor |
| `f64` | 64 | about 16 | about 1.8e308 | By the processor |
| `f128` | 128 | about 34 | about 1.2e4932 | By library code in qdx |

`f16`, `f32`, `f64` and `f128` are the binary formats of IEEE 754. `bf16` is the upper half of an `f32`, which machine learning uses. Rust has `f32` and `f64` as finished types, with `f16` and `f128` still experimental.

**Small types through `f32`.** x86-64-v3, the processor level qdx needs, has no arithmetic for `f16` or `bf16`, only conversions between `f16` and `f32`. Calculating in `f32` and rounding once more gives exactly the result of rounding once, because an `f32` holds more than twice the digits of either type plus two (Figueroa, 1995). On 13 December 2026 a test of 224 million pairs, one in 37 of all pairs, found no wrong result for `+`, `-`, `*` and `/` in either type. The processor converts to `f16` by itself. Rounding to `bf16` is done on the bits, since the processor's own instruction for it needs a later level and drops the smallest values.

**`f128` in the library.** No x86-64 processor calculates with `f128`. Its operations are functions in `core`, on two `u64` words, so the compiler knows the type and its literals but not its arithmetic. They need the upper half of a 64-bit multiplication, which qdx has no operation for today. `f128` will be many times slower than `f64`, and the documentation has to say so.

## Literals

- `1.5`, `0.25`, `2e10` and `1.5e-3` are float literals. There are digits on both sides of the dot, and `_` is allowed between digits.
- A float literal takes its type from how it is used, and is an `f64` when nothing decides it.
- `1` stays a whole number. A float is written `1.0`, since nothing is converted automatically.
- The digits are rounded once, to the literal's own type, and never through `f64` first. A literal too large for its type is refused when the program is compiled.
- `t.0.1` still reads an element of an element, so after a dot the lexer reads a position and not a float.

## Operations

- `+`, `-`, `*`, `/`, unary `-` and the comparisons, each rounded to the nearest value, with ties to the even one.
- Functions with one exact answer, such as `sqrt`, `abs`, `min`, `max`, `floor`, `ceil`, `trunc`, `round` and `mul_add`, which multiplies and adds with one rounding.
- `%` and the bit operators are not defined for floats. A remainder can be a library function later.
- Two float types never mix, and a float never mixes with an integer.

### Stopping

Each of these stops the program with a message naming the place:

| Calculation | Usual result elsewhere |
| --- | --- |
| `0.0 / 0.0`, or `sqrt` of a negative number | NaN |
| `1.0 / 0.0` | infinity |
| A result too large for its type | infinity |

A result too small for its type becomes zero or one of the smallest values, as IEEE 754 says, and does not stop.

Integer arithmetic wraps instead of stopping, and the difference is deliberate. A wrapped integer is still an integer and the wrapping is useful, while infinity turns into NaN a step later, and NaN is not equal to itself, which would break requirement 3.

**The processor can check this by itself.** It raises an exception for exactly these cases when a setting called MXCSR asks for it. Measured on 13 December 2026 on a Core i7-14650HX, 600 million operations took 0.39 s with the exceptions on and 0.40 s without. The exceptions caught every case in the table for `f32` and `f64`, too large a conversion to `f16` or `i64`, and one bad lane among eight in a vector. On Linux the exception arrives as `SIGFPE`, and qdx already has a signal handler for its growing stack. The handler needs a table from the address of each float instruction to its place in the source. `bf16` and `f128` need tests of their own, because their last step is not a float instruction.

**A program that expects a stop can avoid it.** `checked_add`, `checked_sub`, `checked_mul`, `checked_div` and `checked_sqrt` give a `maybe`, with `missing()` where the plain operation would stop. The first three have the names the integers use. Each turns the exceptions off for one instruction, turns them on again and tests the exponent of the result, which is all ones only for infinity and NaN. Measured on the same machine, this added about 0.6 ns to an addition and nothing measurable to a division. Letting the exception happen and going on from the handler costs nothing when the operation succeeds, but about 0.9 µs each time it fails, against a few nanoseconds here, so it was not chosen.

### Zero

IEEE 754 has `0.0` and `-0.0`, which are equal but have different bits. In qdx they are one value: `==` says they are equal, and `show`, `hash`, `encode` and `to_bits` all write `0.0`. The usual way to tell them apart, dividing by them, stops the program.

### Conversions

Conversions are written as they are for integers.

| Conversion | Result |
| --- | --- |
| To a larger float type, as `f64(x)` from an `f32` | Exact |
| To a smaller float type, as `f32(x)` from an `f64` | The nearest value, or a stop when it is too large |
| From an integer, as `f64(n)` | The nearest value. `f16(n)` stops when `n` is too large |
| To an integer, as `i64(x)` | The part before the dot, so `i64(2.7)` is 2, or a stop when it does not fit |

`x.try_into()` gives `missing()` where the conversion would stop.

`x.to_bits()` gives the bits as an unsigned integer. The way back, `from_bits`, gives a `maybe`, with `missing()` for the bits of a NaN or an infinity, since files and other programs can hold them.

## What keeps the bits the same

1. **The operations run as written.** Every one is an SSE or AVX instruction of its own type, never the old x87 unit with its extra digits.
2. **The optimiser keeps the order and the grouping.** `(a + b) + c` is never turned into `a + (b + c)`, and `a * b + c` never into a single `mul_add`. A float operation can stop the program, so the passes treat it as they treat an integer division.
3. **The rounding setting is fixed.** The start routine sets MXCSR, and so will each worker thread of `P11`.
4. **No function comes from the system.** `sin`, `exp` and the rest will be written in qdx.
5. **Constants are calculated with the same operations** the program would have used.
6. **A vectorised loop gives what the loop gave.** `P14` must not change the order of a float sum, so it can only vectorise one whose lanes the source names.

## Text

- **Reading** gives the nearest value to the digits, for any number of digits.
- **Showing** writes the shortest text that reads back as the same value of the same type, always with a dot or an exponent, so a float never looks like an integer. `f64(2.0)` shows as `2.0`.
- Both start with one exact method on whole numbers of any size, which works for all five types. `compiler/source/exact.qdx` already has such numbers for integer literals. Faster methods (Lemire for reading, Ryu for showing) can replace it for `f32` and `f64` once a benchmark asks for them, checked against the exact one.

## Generics

- `float` is a closed trait in `core`, as `integer` is: `pub trait float = f16 | bf16 | f32 | f64 | f128`.
- `number` covers both, for code such as a `sum` that only needs `+`, `-` and `*`.
- A type parameter whose trait lists only float types becomes `f64` when nothing decides it.
- All five types have `equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded` and `reported`.

## Storage

- In a `vec` or a record, each type takes its own size, as `storage.md` describes: two bytes for `f16` and `bf16`, four for `f32`, eight for `f64` and sixteen for `f128`.
- Files and messages are read through `bytes`, with readers such as `f32_le_at` beside the integer ones.
- In functions, floats are kept in the `ymm` registers, which already hold SIMD values. Today a function with SIMD values loses all of them at a call, and floats make that cost common enough to measure.

## Vectors

`f32x8` and `f64x4` join the integer vectors, with the same names for loading, storing and lanes, and the same rules for stopping and rounding. `f16` and `bf16` vectors are left for later, since they would be converted to `f32x8` for every step.

## Tests

- **`f16` and `bf16`:** every pair of values, against the exact result.
- **`f32`:** every value, for functions of one argument.
- **`f64` and `f128`:** the cases Berkeley TestFloat makes.
- **Text:** the collected hard cases for reading, and reading back what was shown.
- **Determinism:** one program that calculates with every type and hashes its results, with the hash written in the test, run on Linux and on Windows.

## Open questions

1. Whether code inside `ntdll.dll` can raise an exception with qdx's setting on, in which case the setting is put back around calls into Windows.
2. A later processor family may not be able to raise these exceptions. Such a target would need a test after each operation, which cost nothing measurable in the same experiment.
3. Where the game engine's `fixed` stands once floats are deterministic. It stays as it is until then.

## Order of work

1. **`f64` and `f32`:** literals, types, operations, conversions, stopping and registers, on Linux and Windows.
2. **Text and traits:** exact reading and showing, `hashed`, `encoded`, `float` and `number`. The JSON library of `manifest.md` needs this much.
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
