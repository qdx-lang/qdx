# Floating-point numbers (`N1`)

Status: built, 24 December 2026. `f16`, `bf16`, `f32`, `f64` and `f128` are built with their literals, operators, conversions, constants, stops, functions, text and traits, on Linux and Windows, and so are the vectors `f32x8` and `f64x4`. They are documented in `docs/content/language/types.md`, `docs/content/library/bytes.md`, `docs/content/library/traits.md`, `docs/content/internals/generated-code.md` and `docs/content/internals/reasons.md`. This document holds the reasons behind the methods, the chosen numbers and the questions still open. The JSON library of `manifest.md` has the text and traits it waited for.

## Requirements

They hold for what is built and for what is left, in order of importance:

1. **The same bits everywhere.** A program gives the same result on every machine and OS, whatever the optimiser does.
2. **No value that is not a number.** A calculation either gives a finite number or stops the program.
3. **Equal values cannot be told apart.** Floats are compared, ordered, hashed, shown and encoded like every other value, so they work as map keys and in sorted lists.
4. **They fit beside the integer types.** Conversions, generics and functions follow the rules the integer types have.
5. **Full speed for `f32` and `f64`.** Each operation is one processor instruction.

Three rules follow for later work. No function comes from the system, so `sin`, `exp` and the rest are written in qdx. Each worker thread of `P11` sets MXCSR as the start routine does. `P14` can only vectorise a float loop whose lanes the source names, because changing the order of a sum changes its result.

A remainder can be a library function later.

## Mathematical functions

Every function gives the float nearest to the true result. That result is fixed by mathematics and not by the method, so a faster method can replace an old one without changing what a program gives, and a test has one right answer.

**Method.** A function calculates its result as a sum of two floats with a known error bound, and adds and subtracts the bound. When both round to the same float, that is the answer. Otherwise the exact path in `std/math/generic/exact/function.qdx` calculates with whole numbers of any size, 160 bits after the point at first and twice as many each time the rounding is not yet certain. It rounds straight to the type asked for, because going through `f64` rounds twice, which gave a wrong `f32` for five logarithms. No list of hardest cases is relied on, so it also serves `pow`, whose hardest cases are not known.

More precision never settles a result that lies exactly halfway. `pow` can give one, as in `3.0.pow(34.0)`, which has 54 bits. So its exact path first takes square roots of `x` for a power with a fraction, multiplies the odd part out as a whole number, and gives the even float when exactly one bit has to go. `cbrt` and `hypot` need no logarithm. They compare whole numbers with the middle of the two nearest floats, squared or cubed, which finds a half as well.

**Chosen numbers.** `power_table` holds 2^(j/128) in two floats, and `reciprocal_table` holds for each of 128 intervals a short reciprocal `c` and `-ln c` in two floats, all rounded to the nearest. With 128 steps the rest is below 2^-7, so a few terms reach the precision, and the tables take 5 KiB. `c` has so few bits that `m * c - 1` is exact. `exp_doubt` is 2^-67, about four times the calculated error of 2^-69. A logarithm is in doubt by `sum_doubt`, 2^-85 of the sum, plus `cube_doubt`, 2^-52 of the cube of the rest, whose rounding is the largest error. The largest error measured was 0.56 of that. `pow` multiplies this doubt by `y`, twice over for the products on the way. `exp_m1` keeps the square of the rest exactly below `near_one_exp_below`, 0.5, where subtracting 1 would keep the error of the larger number. `less_one_doubt` is 2^-69 of the result and `less_one_power_doubt` 2^-78 of the power, and the largest error measured was 0.07 of the two. `scaling_doubt` adds half to that for the multiplication that makes `log2` and `log10`. `narrow_exp_doubt` is 2^-47, since the `f32` path leaves out the low part of the step, worth up to 2^-48. `narrow_ln_doubt` is 2^-49, four times its rounding, and `narrow_scaled_doubt` twice that. `exp_m1` and `ln_1p` use a series of their own below `small_for_series`, 2^-7, and give `x` itself below 2^-54, where the next term is less than half a unit. The exact path starts at 160 bits, since the hardest `f64` cases of most functions need about 120, and takes the last 32 as uncertain, far more than its divisions and doublings lose. `pow` calculates its logarithm with 80 bits more, since `y` reaches 2^64. `cbrt` starts from a third of the bits of `x`, right to 3.5%, which two steps of Halley's method bring to about 2^-46 and one of Newton's to 2^-84, and `cbrt_doubt` is 2^-80. `hypot_doubt` is 2^-98, where the correction to its square root is right to about 2^-105. The `f32` forms allow 2^-50 and 2^-51. A result of -1 stands for one that is too large inside `pow` and `hypot`, since an `Option` would take memory on every call.

**The circle.** `sin`, `cos` and `tan` count `x` in steps of pi/256, and `circle_table` holds the sine at each of the 512 steps of a turn in two floats, which gives the cosine 128 steps further on. The table takes 8 KiB. The rest is at most pi/512, so three terms of each series reach the precision, and the first step (`circle_near`) needs two floats only for the sine at the step and the first term. Below `long_turn_from`, 2^27, the step is taken away in three floats, and the first product is exact. From there up only the part of 128/pi that matters for the exponent of `x` is multiplied, 256 bits out of `turn_table`, and everything above a whole turn falls off the top of the words. That leaves 183 bits past the point, while no `f64` comes nearer to a multiple of pi/2 than about 2^-61. The first step is in doubt by `circle_doubt`, 2^-70, plus `circle_square_doubt`, 2^-52 of the square of the rest, both of the terms it adds, and the largest error measured was 0.71 of that. It leaves about one call in 28,000 undecided. Those go to `circle_nearer`, which keeps the square in two floats as well. Its doubt is `circle_nearer_doubt`, 2^-74 of the sum, plus `circle_cube_doubt`, 2^-53 of the cube of the rest, and the largest error measured was 0.79 of that. Only what it leaves takes the exact path. `tangent_spare` adds a quarter for the division. `narrow_circle_doubt` is 2^-44, about three times the rounding where the sine is smallest. The exact path takes 80 bits more than it needs plus the exponent of `x`, and `tan` 100 more again, since a small cosine loses as many bits as it lacks.

**The inverses.** All four take a series around the nearest j/128, in `std/math/generic/series/arc.qdx`. A table holds its terms up to the ninth power for each j, the first two of them in two floats. `sine_arc_table` goes up to 0.5 and takes 6 KiB, and `tangent_arc_table` goes up to 1 and takes 12 KiB. Four terms are read at a time as one `u64x4`, since every read checks its bounds.

`asin` and `acos` need no root and no division up to `half_size`, 0.5. Above it, half the angle has the sine sqrt((1 - x) / 2), which is at most 0.5 again, and the low part of that root comes from a division that runs beside it. `atan` needs no division up to 1 and one above it, and `atan2` two that run side by side. The doubt is `arc_doubt`, 2^-69, plus `arc_square_doubt`, 2^-51 of the square of the rest, both of the terms the series adds, and the largest error measured was 0.85 of that.

For `f32` the same series serves `asin` and `acos`. `atan` and `atan2` were slower with it than with two divisions and only the first entry of the table, so they keep those. `narrow_arc_doubt` is 2^-43, eight times the rounding where the angle is smallest.

The exact path has no series for the inverses. With two neighbouring floats left, it calculates the sine and cosine of the middle between them and asks on which side the point lies. An `atan2` below `quotient_only_below`, 2^-60, is the quotient itself, because the angle is smaller than the quotient by less than any quotient comes near a half. Below the least normal float a quotient can lie exactly halfway, and then the lower float is the answer. `atan2` of zero and zero is 0, as in other languages, and a zero has no sign, so `0.0.atan2(-1.0)` is always pi.

**The hyperbolic functions.** `sinh` and `cosh` count `x` in the steps of `exp`, ln 2 / 128. The two functions at a step are half the difference and half the sum of two entries of `power_table`, so they need no table of their own, and the rest goes through the same two series as `sin`. Past `most_shrunk_steps`, 8,192 steps or an `x` of 44, the smaller entry is held where it is, since it is below 2^-127 of the larger one. The doubt is `hyperbolic_doubt`, 2^-72, plus `hyperbolic_square_doubt`, 2^-52 of the square of the rest, both of the terms the series adds, and the largest error measured was 0.77 of that. It leaves about one call in 110,000 undecided. An `x` above `quick_sinh_most`, 710, takes the exact path, because the scaling there would pass the largest exponent. `tanh` is m / (m + 2) with m = e^(2x) - 1, which needs the core of `exp_m1` once and two divisions side by side. Its doubt is `tanh_doubt`, 2^-70 of the result, and the largest error measured was 0.65 of that. From `all_one_tanh_f64`, 19.07, and `all_one_tanh_f32`, 9.02, the nearest float is 1. `narrow_hyperbolic_doubt` is 2^-44, and the largest error measured was 0.63 of it.

`asinh` and `acosh` are the logarithm of x + sqrt(x^2 + 1) and of x + sqrt(x^2 - 1), and `atanh` is half the logarithm of (1 + x) / (1 - x). That number is kept in two floats, and the low one goes into the logarithm as its share of the high one. From `all_lost_one_from`, 2^53, the 1 no longer counts, and the answer is the logarithm of 2x. The doubt is that of the logarithm plus `inverse_growth_doubt`, 2^-100, and the largest error measured was 0.72 of that. For `f32` it is `narrow_ln_doubt` plus `narrow_inverse_growth_doubt`, 2^-50, and the largest error measured was 0.19 of that.

The exact path calculates e^x and its reciprocal, whose first guess comes from the top 50 bits (`guess_fraction_bits`). The quotient for `tanh` gets `quotient_room_bits`, 4, since the sum of the two can be 8 times as large as one. The inverses again ask on which side of the middle between two neighbouring floats the number lies.

**Functions.** `exp`, `exp2`, `exp_m1`, `ln`, `log2`, `log10` and `ln_1p` are built for `f32` and `f64`, in the trait `Exponentials`, and `pow`, `cbrt` and `hypot` in the trait `Powers`, and `sin`, `cos`, `tan`, `asin`, `acos`, `atan` and `atan2` in the trait `Trigonometry`, and `sinh`, `cosh`, `tanh`, `asinh`, `acosh` and `atanh` in the trait `Hyperbolics`. Each one that can stop has a `checked_` form.

**Types.** All five have every function.

**`f128`.** An `f128` is two 64-bit words, and the functions calculate with whole numbers of two and three words (`std/math/generic/words`), as CORE-MATH does. A processor multiplies two words and keeps all 128 bits, so a step of multiplying and adding took 2.1 ns with two words and 4.1 ns with three, against 10.4 ns with three `f64`, which hold fewer digits. There is one step, in which only the products that set the precision use three words, and what it leaves takes the exact path in `std/math/generic/exact/quad.qdx`. A shorter first step for `exp` was tried and saved nothing.

A power is 2^n times three entries of `wide_power_table` (64 steps each, 5 KiB) times a series below 2^-18. A logarithm multiplies `x` by three short reciprocals from `wide_reciprocal_table` (11 KiB) without rounding, which leaves less than 2^-19 for the series, and adds their logarithms. Within 2^-19 of 1 the series alone gives it, so no digits cancel. A carry is calculated without a branch, because a function with one is not copied into its callers, which made `exp` four times as fast.

The doubts are in units of 2^-64 of the last digit. `exp_doubt` is 2^38, `beside_one_doubt` and `small_growth_doubt` are 2^52, and the others grow with the digits that cancelled, from `ln_doubt_bits`, 20, and `less_one_doubt_bits`, 37. A result below the least normal `f128` always takes the exact path.

Checked on 24 December 2026 against MPFR, all seven were right for 80.75 million inputs over their whole ranges and for 54.4 million more whose digits hold long runs of ones or zeros. The first version was wrong for one `ln_1p` in 14 million, just below a power of two, where a sum grew past its top word. Numbers with long runs of ones or zeros find such a mistake at once, so the tests use them.

`pow` raises two to `y` times the logarithm. Its doubt grows with that product, from `power_doubt_bits`, 20, or `near_one_power_bits`, 56, for an `x` within 2^-19 of 1, and past `most_doubt_bits`, 60, the exact path takes over at once. That path finds a power that lies exactly halfway by raising the middle itself. `cbrt` and `hypot` start just below the root of an `f64` and correct it twice, so that the first correction always adds and the second always subtracts, and no branch depends on a random sign. `square_root_doubt` is 2^42 and `cube_root_doubt` 2^47. On 24 December 2026 `pow` was right for 23.7 million pairs and the roots for 36 million against MPFR, with whole numbers, halves, long runs of digits and both ends of the range among them.

`sin`, `cos` and `tan` multiply `x` by 320 bits of 1/(2 pi), chosen by its exponent from `wide_turn_table` (2 KiB), which gives the part of a turn to 190 bits for every `x` without a branch. The top 10 bits find a sine and a cosine in `wide_circle_table` (6 KiB), and two series turn them by the rest. `atan2` divides once, by the longer side after both are turned back by the nearest step of `wide_arc_table` (6 KiB). `asin` and `acos` take the angle of the point with the other side sqrt((1 - x)(1 + x)). `sinh`, `cosh` and `tanh` come from e^x and its reciprocal, and the three inverses from the logarithm. Below 2^-9 each function has a series of its own in `wide_shares`, since the digits would cancel. A term is moved up to the top of its words before it is multiplied, because two words with zeros in front hold fewer digits, which made one `asin` in 5 million wrong at first. The doubts are `circle_doubt_bits`, 38, `arc_doubt`, 2^41, `root_arc_doubt`, 2^42, `hyperbolic_doubt_bits`, 40, and `inverse_growth_doubt_bits`, 26, the last three growing with the digits that cancel.

On 24 December 2026 the functions on angles were right for 78.1 million inputs against MPFR, among them the multiples of a right angle and the largest `f128`, and the hyperbolic functions for 40 million.

| Function | qdx | CORE-MATH | glibc |
| --- | ---: | ---: | ---: |
| `exp` | 33 | 21 | 523 |
| `exp2` | 33 | 19 | |
| `exp_m1` | 47 | 31 | 577 |
| `ln` | 34 | 29 | 484 |
| `log2` | 47 | | 551 |
| `ln_1p` | 49 | | 617 |
| `pow` | 91 | | 1,339 |
| `cbrt` | 88 | 26 | 392 |
| `hypot` | 81 | 29 | 528 |
| `sin`, `cos` | 73 | 55 | 374 |
| `tan` | 146 | 62 | 450 |
| `asin` | 167 | 50 | 533 |
| `acos` | 230 | 50 | 571 |
| `atan` | 106 | 38 | 383 |
| `atan2` | 102 | 40 | 396 |
| `sinh` | 49 | | 647 |
| `cosh` | 41 | | 598 |
| `tanh` | 65 | | 517 |
| `asinh` | 69 | | 1,124 |
| `acosh` | 130 | | 1,031 |
| `atanh` | 80 | | 792 |

The times are nanoseconds for one call without the loop, inside a region. An `f128` takes 90 bytes of heap for each call, which the inline records of `O1` remove. Outside a region that memory made a loop of `exp` take twice as long.

**The small types.** A function checks its rounding unless trying every input has proved that the error of the calculation cannot change the result. `f16` and `bf16` have 65,536 values each. On 24 December 2026 the 20 functions of one argument were compared with MPFR on all of them, and the result nearest to the middle of two floats was 2^-29.3 of its size away from it, apart from one exact half of `exp2` for each type, which the table gives exactly. They calculate in `f64` and round once, with no doubt to add and no exact path. In a loop with a short series, the second rounding and the comparison doubled the time of a call. `hypot` rounds once too, because the squares of such short numbers fit in an `f64`. `pow` and `atan2` keep the doubt and the exact path, since `pow` can lie exactly halfway and a very flat angle lies next to a quotient that does.

The calculation is one function for both types in `std/math/generic/series`, named `short_` and the function, and each type rounds it in its own file. The sums end two or three terms earlier than those of `f32`, and five functions read tables of their own. `short_ln_table` holds the logarithm for each of the 1,024 fractions of an `f16` and takes 8 KiB. `short_atan_table` (4 KiB), `short_asin_table` (2 KiB) and `short_tanh_table` (9 KiB) hold four terms of a curve around each step, with the fifth term spread over them, in steps of 1/128 and 1/64. `short_exp_table` (15 KiB) and `short_sinh_table` (12 KiB, which `cosh` reads too) cover the range of `f16`, so `bf16` uses the tables of the wider types there. A program holds only the tables of the functions it calls.

A table was kept only when it was faster both in a loop of calls and beside reads from a 64 KiB buffer with inputs in random order. There `ln` took 0.65 of its time without the table, `atan` 0.86, `sinh` 0.89, `asin` 0.90, `exp` 0.96 and `tanh` 0.97. A table of sines and cosines side by side gained nothing there for `sin`, and `tan` gained as much by reading each value of `circle_table` once, so neither has one.

`round_to_f16` and `round_to_bf16` round to `f32` first, which is cheaper than rounding an `f64` at once. That is right unless the `f32` lies exactly on a small float or in the middle of two, where its low bits are zero (`f16_middle_bits`, `bf16_middle_bits`), and then the `f64` is rounded instead. It made nine functions 2% to 14% faster. `zero_short_exp`, -94, and `zero_short_exp2`, -135, lie below the smallest `bf16`. `all_lost_short_exp_m1` is -10, since `tanh` doubles an `f16` up to 4.51 before it. `all_one_short_tanh` is 4.6, past the last `f16` whose `tanh` is not 1. Below `own_short_result_below`, 2^-6, `asinh` and `atanh` give `x` itself, since the next term is less than half a unit.

`largest_exp_f16`, 11.09, `largest_exp_bf16`, 88.72, `largest_sinh_f16`, 11.783, and `largest_sinh_bf16`, 89.41, lie between the last input whose result fits and the next one. `pow` tests for its limits only when the logarithm of the result passes `quick_narrow_power`, 9 for `f16` and 87 for `bf16`, inside which every result fits and none is near zero. `cbrt` leaves out the last step of the `f32` form, since two steps of Halley's method already give 2^-46.

`pow`, `atan2` and `hypot` were right on all 24.9 billion pairs of the two types, checked against a calculation in `f64` with MPFR for every result that it left undecided.

The tangent of 177.5 is -66,347, which no `f16` can hold, so `tan` stops there and at -177.5, and `checked_tan` gives `None()`. No other input of any type has a tangent too large for it.

**Checked on 24 December 2026 against MPFR 4.2.1.** The seven exponentials and logarithms were right for every `f32` whose result is not known in advance, 16.2 billion inputs in all, and each for at least 16 million `f64` values. Their exact path alone was right for 250,000 `f64` values of each. `cbrt` was right for every `f32` and 6 million `f64` values. `pow` was right for 10 million pairs of each type, and `hypot` for 12 million of `f64` and 16 million of `f32`. A quarter of those pairs were small whole numbers and halves, or sides of whole triangles, which give exact halves. `sin`, `cos` and `tan` were right for every `f32`, and each for 16 million `f64` values, a quarter of them within a rounding of a multiple of pi/2. With the first step made undecided for most of them, 4 million more were right, and the exact path alone for 40,000 of each. `asin`, `acos` and `atan` were right for every `f32` they take and for 16 million `f64` values each, and `atan2` for 12 million pairs of each type, a quarter of them quotients of the smallest floats that often lie exactly halfway. Their exact path alone was right for 100,000 of each. The six hyperbolic functions were right for every positive `f32` they take from 2^-13 up, for about 30 million or more of the negative and smaller ones each, which `acosh` does not take, and for 16 million `f64` values each. With their first step made undecided for a large part of the calls, 60,000 more of each were right.

**Speed.** Measured on 24 December 2026 on a Core i7-14650HX with `time compare`, five interleaved pairs pinned to one core. CORE-MATH is the fair opponent, since it also gives the nearest float every time, and the ratio is against it. glibc allows small errors. Both were built by gcc with `-O2 -mavx2 -mfma`. Each program makes 10 million calls over 1,048,576 different inputs, and the times are nanoseconds for one call with the loop included. The sum of the results had the same bits in qdx and CORE-MATH for every function. With only 4,096 inputs a single one that needs the exact path adds up to 5 ns to every call, so such a loop measures luck.

| Function | glibc `f64` | CORE-MATH `f64` | qdx `f64` | Ratio | glibc `f32` | CORE-MATH `f32` | qdx `f32` | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `exp` | 2.9 | 4.6 | 6.0 | 1.28 | 2.1 | 3.2 | 4.6 | 1.41 |
| `ln` | 2.7 | 3.8 | 6.2 | 1.64 | 2.2 | 2.9 | 5.0 | 1.75 |
| `pow` | 8.0 | 12.2 | 19.2 | 1.60 | 4.7 | 9.4 | 10.7 | 1.17 |
| `cbrt` | 7.5 | 7.2 | 7.1 | 0.98 | 7.7 | 4.0 | 8.8 | 2.20 |
| `hypot` | 2.9 | 5.8 | 4.6 | 0.80 | 1.7 | 2.5 | 4.9 | 1.94 |
| `sin` | 4.8 | 6.7 | 8.9 | 1.33 | 2.5 | 3.8 | 6.5 | 1.72 |
| `cos` | 5.3 | 6.6 | 8.9 | 1.33 | 2.6 | 3.7 | 5.5 | 1.48 |
| `tan` | 5.0 | 15.1 | 15.9 | 1.04 | 8.9 | 4.6 | 9.4 | 2.06 |
| `asin` | 3.8 | 6.5 | 11.3 | 1.75 | 3.1 | 4.9 | 8.7 | 1.76 |
| `acos` | 3.8 | 6.3 | 11.8 | 1.80 | 3.7 | 5.0 | 8.1 | 1.63 |
| `atan` | 4.0 | 6.4 | 10.4 | 1.64 | 3.9 | 4.5 | 7.6 | 1.68 |
| `atan2` | 7.5 | 7.3 | 12.9 | 1.76 | 5.7 | 5.8 | 7.9 | 1.35 |
| `sinh` | 8.0 | 6.6 | 9.7 | 1.48 | 8.6 | 3.7 | 7.1 | 1.91 |
| `cosh` | 3.7 | 6.5 | 9.5 | 1.46 | 3.4 | 3.7 | 6.2 | 1.68 |
| `tanh` | 7.2 | 8.1 | 13.9 | 1.71 | 8.0 | 2.9 | 6.7 | 2.32 |
| `asinh` | 5.9 | 7.0 | 13.1 | 1.85 | 5.1 | 3.9 | 8.8 | 2.22 |
| `acosh` | 5.3 | 7.0 | 12.9 | 1.83 | 4.5 | 4.0 | 7.2 | 1.80 |
| `atanh` | 6.4 | 7.0 | 10.1 | 1.45 | 7.2 | 4.2 | 8.5 | 2.05 |

For `f16`, measured the same way over 20 million calls on 4,096 inputs from 2^-4 to 1, with the sums equal again:

| Function | CORE-MATH `f16` | qdx `f16` | Ratio |
| --- | ---: | ---: | ---: |
| `exp` | 2.7 | 3.9 | 1.46 |
| `ln` | 2.5 | 2.9 | 1.15 |
| `sin` | 2.9 | 5.7 | 1.95 |
| `tan` | 3.5 | 7.5 | 2.18 |
| `asin` | 3.2 | 5.8 | 1.85 |
| `atan` | 3.5 | 6.4 | 1.83 |
| `sinh` | 2.6 | 4.9 | 1.85 |
| `tanh` | 3.4 | 4.8 | 1.43 |
| `cbrt` | 8.0 | 6.0 | 0.75 |
| `pow` | 18.4 | 15.3 | 0.84 |
| `atan2` | 13.4 | 13.2 | 0.99 |
| `hypot` | 9.1 | 3.9 | 0.43 |

CORE-MATH reads most of a result for one argument from tables and calculates in `f32`, with a few entries and inputs corrected by hand. qdx calculates in `f64`, which needs no corrections.

The other exponentials and logarithms are in `docs/bench/exponentials.md`. The arithmetic is what gcc emits for the same steps, and `lir.md` holds the rules for the instructions around it. An `f32` `pow` with a base above zero and a result between e^-87 and e^87 (`quick_narrow_power`) skips every other test, since such a result can neither overflow nor lose digits near zero. The exact path takes 8 to 10 microseconds, and about 30 for `pow`. An `x` whose `exp` is near the largest or the smallest `f64` always takes the exact path. A fast path for them waits for a program that needs it.

## Text

Reading and showing scale the number by a power of ten from a table, in `std/math/generic/decimal`, for every type up to `f64` (`algorithms.md`). An exact method on whole numbers of any size, in `std/text/parse/float.qdx` and `std/fmt/float/float.qdx`, serves `f128`, texts of more than 19 digits and more places than 64 bits hold, and tests compare the two. Both take a type's precision and exponent bits, so each is written once for all types.

## Generics

- `Float` and `Number` in `std/math/generic/number/` gain each type as it is built, up to `f16 | bf16 | f32 | f64 | f128`.
- Every new type has `Equal`, `Order`, `Show`, `Hash`, `Encode`, `Decode` and `Report`, is read by `parse`, and has readers such as `f16_le_at`.

## `f128`

`f128` is built as the design said: the compiler knows the type, its literals and its 16 bytes, and its arithmetic is qdx in `std/math/generic/number/f128.qdx` on two `u64` words. On 23 December 2026 its operations and its conversions to and from `f64` and to `f32` gave the results of Berkeley TestFloat, and `+`, `-`, `*`, `/` and `sqrt` gave those of Berkeley SoftFloat on 9 million more cases, many of them exact quotients and squares and their neighbours.

Division finds two digits of 58 bits from one reciprocal, and a square root starts from the root of an `f64` and corrects it twice. In instructions, against the software `__float128` of gcc 13 at `-O2`:

| Operation | qdx | gcc |
| --- | --- | --- |
| `+` | 916 | 134 |
| `*` | 893 | 201 |
| `/` | 1,378 | 190 |
| `sqrt` | 958 | 1,758 |

What is left is the cost of the records and calls of clear code, and the library stays as it is. An operation also takes 230 to 400 bytes of heap. `O1`'s inline small records remove the blocks, and `P10k` in `performance.md` the calls.

## Vectors

`f32x8` and `f64x4` are built as the design said, documented in `docs/content/language/lists.md`. A vector's type is `TSimd` with a lane that is an integer or a float kind, and its operations are one `SoFloat` case of the vector operations. Two details follow from Requirements 2 and 3. A reader gives an `Option`, since bytes can hold the bits of an infinity or a NaN, and `cmpeq` and `cmpgt` give an integer mask, since a lane of all ones is a NaN. The bit operators and the bitcasts are left out for the same reasons. `f16` and `bf16` vectors are left for later, since they would be converted to `f32x8` for every step.

Measured on 23 December 2026 with `bench/float_vectors`, in instructions for each vector, against the same loops written with AVX2 and FMA intrinsics in C and built by gcc 13 with `-O2 -mavx2 -mfma -ffp-contract=off`, counted by callgrind:

| Loop | qdx | gcc |
| --- | --- | --- |
| `f32x8` dot product with `float_mul_add` | 16 | 5 |
| `f64x4` axpy, updating a `Vec` in place | 27, 2 of them its copy | 6 |
| `f64x4` polynomial of degree 3 in registers | 15.3 | 10 |

The vector instructions are the same as gcc's. What is left is general code. Each `at(i)` computes its address with four instructions where gcc folds the index into the load, a `Vec` whose length the loop does not test is checked on every read, and a loop that counts down tests its counter again after subtracting. gcc also keeps the polynomial's constants in registers across the loop, where qdx loads each one in every round. Those belong to `B2` in `lir.md` and `P10` in `performance.md`, and the library stays as it is.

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

## Sources

- IEEE 754-2019, the standard for the formats and the operations.
- Figueroa, "When is double rounding innocuous?", 1995, for calculating small types in a larger one. <https://doi.org/10.1145/221332.221334>
- Adams, "Ryu: fast float-to-string conversion", PLDI 2018. <https://doi.org/10.1145/3192366.3192369>
- Lemire, "Number parsing at a gigabyte per second", 2021. <https://arxiv.org/abs/2101.11408>
- Berkeley TestFloat. <http://www.jhauser.us/arithmetic/TestFloat.html>
- Tao, `parse-number-fxx-test-data`, the collected numbers for reading. <https://github.com/nigeltao/parse-number-fxx-test-data>
