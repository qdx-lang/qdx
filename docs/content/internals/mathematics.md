---
title: Mathematical functions
weight: 6
---

How `std/math` calculates, how numbers become text and back, and how both were checked. [Floats]({{< relref "/reference/library/numbers#floats" >}}) lists the functions, and [the reasons]({{< relref "/internals/reasons" >}}) say why each gives the nearest float.

## The method

Every function works in two steps.

1. **A quick step** gives the result as a sum of two floats, with a known bound on its error. The bound is called the doubt. The step adds the doubt to the sum and subtracts it. When both round to the same float, that float is the answer.
2. **An exact path** takes over when they do not. It calculates with whole numbers of any size, 160 bits after the point at first and twice as many each time the rounding is still open.

- **The exact path is rare.** `sin` needs it for less than one call in 28,000.
- **It rounds once,** straight to the type asked for. Going through `f64` rounds twice, which gave a wrong `f32` for five logarithms.
- **No list of hardest cases is used.** So the method also serves `pow`, whose hardest cases are not known.
- **Tables are calculated from formulas** with exact arithmetic, and each entry is rounded to the nearest.

More digits never settle a result that lies exactly halfway between two floats, as `3.0.pow(34.0)` does with its 54 bits. `pow` finds such a result by multiplying it out as a whole number, and then gives the even float. `cbrt` and `hypot` compare whole numbers with the middle of the two nearest floats, squared or cubed.

The goal is that of the CORE-MATH project, with other tables and other code.

## Exponentials, logarithms and powers

`exp` splits `x` into steps of ln 2 / 128 and a rest. The step is read from `power_table`, which holds 2^(j/128), and a short series gives the rest. `ln` multiplies `x` by a short reciprocal from `reciprocal_table`, which leaves a number near 1 for the series. The reciprocal has so few bits that this product is exact. Both tables hold their values in two floats and take 5 KiB together.

- **`exp_m1` and `ln_1p`** have a series of their own near zero, below `small_for_series`, 2^-7. Below 2^-54 they give `x` itself.
- **`log2` and `log10`** are `ln` with one more multiplication.
- **`pow`** is `exp` of `y` times the logarithm, so its doubt grows with `y`. Its exact path takes 80 bits more for the logarithm.
- **`cbrt`** starts from a third of the bits of `x`, which is right to 3.5%. Two steps of Halley's method bring it to 2^-46 and one of Newton's to 2^-84.

| Doubt | Size | Of what |
| --- | --- | --- |
| `exp_doubt` | 2^-67 | the result, about four times the calculated error |
| `sum_doubt`, `cube_doubt` | 2^-85, 2^-52 | the sum and the cube of the rest, for logarithms |
| `less_one_doubt`, `less_one_power_doubt` | 2^-69, 2^-78 | the result and the power, for `exp_m1` |
| `scaling_doubt` | half as much again | the logarithm, for `log2` and `log10` |
| `cbrt_doubt`, `hypot_doubt` | 2^-80, 2^-98 | the result |
| `narrow_exp_doubt`, `narrow_ln_doubt` | 2^-47, 2^-49 | the result for `f32` |

The largest error seen in a logarithm was 0.56 of its doubt, and in `exp_m1` 0.07.

## Angles

`sin`, `cos` and `tan` count `x` in steps of pi/256. `circle_table` holds the sine at each of the 512 steps of a turn in 8 KiB, and the cosine is the same table 128 steps further on. Two short series turn the point by the rest.

- **A long `x`,** from `long_turn_from`, 2^27, is multiplied only by the 256 bits of 128/pi that matter for its exponent, out of `turn_table`. That leaves 183 bits after the point. No `f64` comes nearer to a multiple of pi/2 than about 2^-61.
- **A second quick step,** `circle_nearer`, takes the one call in 28,000 the first leaves open. Only what it leaves takes the exact path.

`asin`, `acos`, `atan` and `atan2` take a series around the nearest j/128. `sine_arc_table` (6 KiB) and `tangent_arc_table` (12 KiB) hold its terms up to the ninth power.

- **`asin` and `acos`** need no root and no division up to 0.5. Above it they use half the angle, whose sine is sqrt((1 - x) / 2).
- **`atan`** needs a division only above 1, and `atan2` two that run side by side. For `f32` two divisions and a shorter table were faster.
- **The exact path has no series for them.** It takes the middle between the two floats that are left, calculates its sine and cosine and asks on which side the point lies.
- **`atan2` of zero and zero is 0,** as in other languages. A zero has no sign, so `0.0.atan2(-1.0)` is always pi.

| Doubt | Size | Of what | Largest error seen |
| --- | --- | --- | --- |
| `circle_doubt`, `circle_square_doubt` | 2^-70, 2^-52 | the terms added and the square of the rest | 0.71 |
| `circle_nearer_doubt`, `circle_cube_doubt` | 2^-74, 2^-53 | the sum and the cube of the rest | 0.79 |
| `arc_doubt`, `arc_square_doubt` | 2^-69, 2^-51 | the terms added and the square of the rest | 0.85 |
| `narrow_circle_doubt`, `narrow_arc_doubt` | 2^-44, 2^-43 | the result for `f32` | |

## Hyperbolic functions

`sinh` and `cosh` are half the difference and half the sum of two entries of `power_table`, turned by the same two series as `sin`. They need no table of their own. An `x` above `quick_sinh_most`, 710, takes the exact path, because the scaling would pass the largest exponent.

- **`tanh`** is m / (m + 2) with m = e^(2x) - 1. From 19.07 for `f64` and 9.02 for `f32` the nearest float is 1.
- **`asinh`, `acosh` and `atanh`** are logarithms of a number kept in two floats. From 2^53 the 1 in x^2 + 1 no longer counts, and the answer is the logarithm of 2x.

| Doubt | Size | Of what | Largest error seen |
| --- | --- | --- | --- |
| `hyperbolic_doubt`, `hyperbolic_square_doubt` | 2^-72, 2^-52 | the terms added and the square of the rest | 0.77 |
| `tanh_doubt` | 2^-70 | the result | 0.65 |
| `inverse_growth_doubt` | 2^-100 | added to the doubt of the logarithm | 0.72 |
| `narrow_hyperbolic_doubt` | 2^-44 | the result for `f32` | 0.63 |
| `narrow_inverse_growth_doubt` | 2^-50 | added to the doubt of the logarithm for `f32` | 0.19 |

## `f128`

An `f128` is two words of 64 bits, and its functions calculate with whole numbers of two and three words (`std/math/generic/words`). The processor multiplies two words and keeps all 128 bits, so a step took 4.1 ns with three words, against 10.4 ns with three `f64`, which hold fewer digits. There is one quick step, and `std/src/math/generic/exact/quad.qdx` is the exact path.

- **A power** is 2^n times three entries of `wide_power_table` (5 KiB) times a series below 2^-18.
- **A logarithm** multiplies `x` by three short reciprocals from `wide_reciprocal_table` (11 KiB) and adds their logarithms. Within 2^-19 of 1 the series alone gives it, so no digits cancel.
- **`sin`, `cos` and `tan`** multiply `x` by 320 bits of 1/(2 pi) from `wide_turn_table` (2 KiB). The top 10 bits find a sine and a cosine in `wide_circle_table` (6 KiB).
- **`atan2`** divides once, after turning both sides back by the nearest step of `wide_arc_table` (6 KiB). `asin` and `acos` come from it.
- **`cbrt` and `hypot`** start just below the root of an `f64` and correct it twice. The first correction always adds and the second always subtracts, so no branch depends on a random sign.
- **Below 2^-9** each function on angles has a series of its own in `wide_shares.qdx`, since the digits would cancel.
- **A result below the least normal `f128`** always takes the exact path.

The doubts are in units of 2^-64 of the last digit. Those whose name ends in `bits` are powers of two that grow with the digits that cancelled.

| Doubt | Size |
| --- | --- |
| `exp_doubt` | 2^38 |
| `beside_one_doubt`, `small_growth_doubt` | 2^52 |
| `ln_doubt_bits`, `less_one_doubt_bits` | 20, 37 |
| `power_doubt_bits`, `near_one_power_bits` | 20, and 56 for an `x` within 2^-19 of 1 |
| `square_root_doubt`, `cube_root_doubt` | 2^42, 2^47 |
| `circle_doubt_bits` | 38 |
| `arc_doubt`, `root_arc_doubt` | 2^41, 2^42 |
| `hyperbolic_doubt_bits`, `inverse_growth_doubt_bits` | 40, 26 |

Its arithmetic is qdx too, in `std/src/math/generic/number/f128.qdx`. Division finds two digits of 58 bits from one reciprocal, and a square root starts from the root of an `f64` and corrects it twice.

## `f16` and `bf16`

These types have 65,536 values each, so every input was tried. The functions of one argument calculate in `f64` and round once, with no doubt and no exact path. The result nearest to the middle of two floats was still 2^-29.3 of its size away from it. `hypot` rounds once too. `pow` and `atan2` keep the doubt and the exact path, since their results can lie exactly halfway or next to it.

One function serves both types. It is in `std/math/generic/series` and is named `short_` and the function. Some read tables of their own.

| Table | Size | Time of the function against one without it |
| --- | --- | ---: |
| `short_ln_table` | 8 KiB | 0.65 |
| `short_atan_table` | 4 KiB | 0.86 |
| `short_sinh_table`, which `cosh` reads too | 12 KiB | 0.89 |
| `short_asin_table` | 2 KiB | 0.90 |
| `short_exp_table` | 15 KiB | 0.96 |
| `short_tanh_table` | 9 KiB | 0.97 |

A table was kept only when it was faster both in a loop of calls and beside other reads in random order. `sin` and `tan` gained nothing there. A program holds only the tables of the functions it calls.

- **Rounding goes through `f32`,** which is cheaper. It is right unless the `f32` lies exactly on a small float or in the middle of two (`f16_middle_bits`, `bf16_middle_bits`), and then the `f64` is rounded instead.
- **The tangent of 177.5 is -66,347,** which no `f16` can hold, so `tan` stops there and at -177.5. No other input of any type has a tangent too large for it.

## Limits

Where a function takes another way, and why the limit lies there.

| Limit | Value | Why |
| --- | --- | --- |
| `near_one_exp_below` | 0.5 | Below it `exp_m1` keeps the square of the rest exactly, since subtracting 1 would keep the error of the larger number. |
| `quotient_only_below` | 2^-60 | An `atan2` this small is the quotient itself. |
| `most_shrunk_steps` | 8,192 | From there, an `x` of 44, the smaller half of `sinh` and `cosh` is below 2^-127 of the larger one and is held where it is. |
| `all_lost_one_from` | 2^53 | The 1 in x^2 + 1 no longer counts. |
| `most_doubt_bits` | 60 | Past it `pow` of `f128` takes the exact path at once. |
| `quick_narrow_power` | 9 for `f16`, 87 for `bf16` and `f32` | Inside it every `pow` fits and none is near zero, so nothing else is tested. |
| `largest_exp_f16`, `largest_exp_bf16` | 11.09, 88.72 | Between the last input whose result fits and the next one. |
| `largest_sinh_f16`, `largest_sinh_bf16` | 11.783, 89.41 | The same for `sinh` and `cosh`. |
| `zero_short_exp`, `zero_short_exp2` | -94, -135 | The result is below the smallest `bf16`. |
| `all_lost_short_exp_m1` | -10 | `tanh` doubles an `f16` up to 4.51 before it. |
| `all_one_short_tanh` | 4.6 | Past the last `f16` whose `tanh` is not 1. |
| `own_short_result_below` | 2^-6 | `asinh` and `atanh` give `x` itself, since the next term is less than half a unit. |

## Text of a float

Up to `f64`, showing and reading multiply the digits once by a power of ten from a table (`std/math/generic/decimal`). The product has 192 bits, and its error is less than one unit of the lowest word that counts. The table takes 11 KB.

- **Showing** looks at the numbers between the middles to the two neighbouring floats, all of which read back as the same float. A usual one is decided from the top two words of one product. One near a border, and every power of two, takes all three words.
- **Reading** and showing with a fixed number of places round once, with ties to the even number.
- **It is proved exact.** `docs/tables/power_of_ten/check_bounds.py` checks each row of the table and proves, for every power and every shift the code uses, that the error can never reach a border. It runs in a second, and is run again when the table or a constant changes. `make_table.py` beside it makes the table.

An exact method on whole numbers of any size serves `f128`, texts of more than 19 digits and more places than 64 bits hold. It is in `std/src/text/parse/float.qdx` and `std/src/fmt/float/float.qdx`. Tests compare the two at every exponent of an `f64` and every power of ten.

Both methods take a type's precision and exponent bits, so each is written once for all types.

## How it was checked

The functions were compared with MPFR 4.2.1 on 24 December 2026. All results were right.

| Functions | `f32` | `f64` | `f128` |
| --- | --- | --- | --- |
| Exponentials and logarithms | every input whose result is not known in advance | 16 million each | 135 million |
| `pow` | 10 million pairs | 10 million pairs | 23.7 million pairs |
| `cbrt` | every input | 6 million | 36 million with `hypot` |
| `hypot` | 16 million pairs | 12 million pairs | |
| `sin`, `cos`, `tan` | every input | 16 million each | 78 million with the inverses |
| `asin`, `acos`, `atan` | every input | 16 million each | |
| `atan2` | 12 million pairs | 12 million pairs | |
| Hyperbolic functions and inverses | every positive input from 2^-13 up, and about 30 million others each | 16 million each | 40 million |

- **`f16` and `bf16`** were right for every input of one argument and for all 24.9 billion pairs of `pow`, `atan2` and `hypot`.
- **Hard inputs were chosen on purpose.** Among them were whole numbers and halves, sides of whole triangles, multiples of pi/2 and quotients that lie exactly halfway.
- **Long runs of ones or zeros** find a sum that grows past its top word. The first `ln_1p` of `f128` was wrong for one input in 14 million because of one, so the tests use such numbers.
- **The exact path was also run alone,** on 250,000 values of each exponential and logarithm and 40,000 to 100,000 of each function on angles.
- **The arithmetic of `f128`** gave the results of Berkeley TestFloat, and those of Berkeley SoftFloat on 9 million more cases.
- **Text.** Every positive `f32` and 4 billion random `f64` were shown as another published method shows them, and read back as themselves. 4 billion random numbers of up to 20 digits were read, and as many rounded to a fixed number of places, as that method does it. 1.5 million rounds of random numbers of four types and random texts, right and wrong ones, gave what the exact method gives.
