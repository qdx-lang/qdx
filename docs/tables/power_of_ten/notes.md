# Decimal Scaling of Binary Floats

This note explains how `make_table.py`, `power_of_ten.qdx`, `decimal.qdx`, and `check_bounds.py` were derived and why every case is exact.

## 1. Power-of-ten table

For each integer $p$ from `-342` to `343`, we write:

$$10^p = c_{\text{real}}(p) \cdot 2^{k(p)}, \qquad k(p) = \lfloor p \log_2 10 \rfloor - 127.$$

Because $k(p) + 127 \le p \log_2 10 < k(p) + 128$, the real significand satisfies $2^{127} \le c_{\text{real}}(p) < 2^{128}$.

`make_table.py` computes $k(p)$ with whole numbers only:
- For $p \ge 0$, $\lfloor p \log_2 10 \rfloor = \text{bit\_length}(10^p) - 1$.
- For $p < 0$, $10^{-p}$ is never a power of two, so $\lfloor p \log_2 10 \rfloor = -\text{bit\_length}(10^{-p})$.

The table stores the 128-bit ceiling $C(p) = \lceil c_{\text{real}}(p) \rceil = c_{\text{real}}(p) + \varepsilon(p)$ with $0 \le \varepsilon(p) < 1$:
- For $0 \le p \le 55$, $5^{55} < 2^{128} < 5^{56}$, so $c_{\text{real}}(p)$ is an exact 128-bit whole number and $\varepsilon(p) = 0$.
- For $0 \le p \le 27$, $5^{27} < 2^{64}$, so the low 64 bits of $C(p)$ are zero. Scaling by $C(p)$ needs only a single 64-by-64 product with the high word.
- For $p < 0$ or $p > 55$, $c_{\text{real}}(p)$ is not a whole number, so $C(p) = \lfloor c_{\text{real}}(p) \rfloor + 1$ and $0 < \varepsilon(p) < 1$.

The table holds 686 entries of 16 bytes each (10,976 bytes total), stored little-endian as `low` then `high`. `check_bounds.py` checks every byte of `power_of_ten.qdx` against exact integer arithmetic, confirms $2^{127} \le C(p) < 2^{128}$ for every entry, and confirms the low word is zero if and only if $0 \le p \le 27$.

## 2. Whole-number constants and cutoffs

All constants in `decimal.qdx` are derived from exact integer inequalities and checked in `check_bounds.py`:

- `log_shift = 32` and `log2_of_ten = 14267572527`: `((p * log2_of_ten) >> 32) - 127` equals $k(p)$ for all $p \in [-342, 343]$.
- `log10_of_two = 1292913986`: `(e * log10_of_two) >> 32` equals $\lfloor e \log_{10} 2 \rfloor$ for all $e \in [-1074, 971]$.
- `log10_of_four_thirds = 536607788`: `(e * log10_of_two - log10_of_four_thirds) >> 32` equals $\lfloor e \log_{10} 2 - \log_{10}(4/3) \rfloor$ for all $e \in [-1074, 971]$.
- `reciprocal_ten = 0xCCCCCCCCCCCCCCCD`: equals $(2^{67} + 2) / 10$. For every `u64` $n = 10q + r$ with $0 \le r \le 9$, we have $r \cdot 2^{67} + 2n < 10 \cdot 2^{67}$, so `n.mul_high(reciprocal_ten) >> 3` equals $q$.
- Trailing-zero stripping constants for $10^8$, $10^4$, $10^2$, and $10^1$: for each $k$, `inverse` is $(5^k)^{-1} \bmod 2^{64}$ and `limit` is $\lfloor (2^{64} - 1) / 10^k \rfloor + 1$. Because $n \mapsto (n \cdot \text{inverse}).\text{rotate\_right}(k)$ is a bijection on 64-bit words mapping multiples of $10^k$ onto $[0, \text{limit} - 1]$, a word is divisible by $10^k$ if and only if the rotated result is below `limit`. Because `limit < 2^63`, the borrow bit of `quotient - limit` simplifies to the sign bit of `~quotient & (quotient - limit)`. Since the digits passed to `strip_trailing_zeros` are below $10^{16}$, there are at most 15 trailing zeros, so steps of 8, 4, 2, and 1 strip all of them without a loop.
- Table cutoffs:
  - `(2^64 - 1) * 10^(-343) < 2^(-1075)`, so `nearest_bits` returns `0` for `tens < -342`.
  - `10^309 >= (2^53 - 1/2) * 2^971`, so `nearest_bits` returns `None()` for `tens > 308`.
  - `2^(-1074) * 10^344 >= 2^64`, so `rounded_at` returns `None()` for `places > 343`.
  - `5^27 < 2^64 < 5^28`, so $5^{-p}$ cannot divide any positive 64-bit integer when $p < -27$.

## 3. Exactness of 192-bit scaling

Given a whole number $x \in [1, X]$, power of ten $p$, and shift $s$, let $T = x \cdot c_{\text{real}}(p)$ and $P = x \cdot C(p) = T + x \varepsilon(p)$. Write $q' = \lfloor P / 2^s \rfloor$ and $\text{rem} = P \bmod 2^s$.

1. For $0 \le p \le 55$, $\varepsilon(p) = 0$ and $P = T$. Thus $q' = \lfloor T / 2^s \rfloor$, and $2^s \mid T$ holds if and only if $\text{rem} = 0$.
2. For $p < 0$ or $p > 55$, $0 < \varepsilon(p) < 1$:
   - If $T = q \cdot 2^s$ is an exact multiple of $2^s$, then $P = q \cdot 2^s + x \varepsilon(p)$ with $0 < x \varepsilon(p) < x \le 2^s$. So $q' = q$ with no carry adjustment, and $0 < \text{rem} < x$.
   - For $p < -27$, $5^{-p} > 2^{64} > x$, so $T$ is never a multiple of $2^s$.
   - For $p > 55$, the power of two in the denominator of $T / 2^s$ exceeds $x$ in all three functions, so $T$ is never a multiple of $2^s$.
   - If $T = q \cdot 2^s + \alpha$ is not a multiple of $2^s$ ($0 < \alpha < 2^s$, $\beta = 2^s - \alpha$), our rule gives the exact quotient and exactness flag provided:
     - Condition (a): $\beta(x) > x \varepsilon(p)$ for all $x \in [1, X]$ with $2^s \nmid T$.
     - Condition (b) (for $-27 \le p \le -1$): $\alpha(x) \ge x (1 - \varepsilon(p))$ for all $x \in [1, X]$ with $2^s \nmid T$.

Write $c_{\text{real}}(p) / 2^s = A / B$ in lowest terms. For any $x$ with $B \nmid x$:

$$\alpha(x) = 2^s \cdot \frac{(x A) \bmod B}{B}, \qquad \beta(x) = 2^s \cdot \frac{B - ((x A) \bmod B)}{B}.$$

`check_bounds.py` finds the exact minimums $r_L = \min_{1 \le x \le X,\, B \nmid x} ((x A) \bmod B)$ and $r_U = \min_{1 \le x \le X,\, B \nmid x} (B - ((x A) \bmod B))$ by a unimodular Stern-Brocot reduction on $a = A \bmod B$. Starting from $(p_L, q_L) = (0, 1)$ and $(p_U, q_U) = (1, 0)$ with $p_U q_L - p_L q_U = 1$, $r_L = q_L a - p_L B > 0$, and $r_U = p_U B - q_U a > 0$, any $(p, q) \in \mathbb{Z}^2$ writes as $c_1(p_L, q_L) + c_2(p_U, q_U)$. Any positive $q$ with $0 < q a - p B < r_L$ or $0 < p B - q a < r_U$ forces $c_1 \ge 1$ and $c_2 \ge 1$, so $q \ge q_L + q_U$. Stepping until $q_L + q_U > X$ yields the exact minimums over $[1, X]$. `check_bounds.py` then verifies the stronger inequalities $r_U \cdot 2^s \cdot \varepsilon_{\text{den}} > B \cdot \varepsilon_{\text{num}} \cdot X$ and $r_L \cdot 2^s \cdot \varepsilon_{\text{den}} \ge B \cdot (\varepsilon_{\text{den}} - \varepsilon_{\text{num}}) \cdot X$ in exact integer arithmetic.

## 4. Design of the three functions

`unpack_float` extracts `(significand, exponent, is_closer_below)` without branches, so it inlines into both `shortest_decimal` and `rounded_at`. `multiply_top` and `multiply_high` compute the top 128 bits of the table product without branches and inline into all callers. `split_halves` extracts `(quotient, half, is_possible_tie)` without branches, so `round_possible_tie` is called only when all remaining bits in the top 128 bits are zero, `half == 1`, and `quotient` is even.

### `shortest_decimal`

For symmetric floats (`not is_closer_below`), the fast path scales by $p_1 = -q - 1$ where $q = \lfloor e \log_{10} 2 \rfloor$. At scale $p_1$, the rounding interval width $2^e \cdot 10^{p_1}$ lies in $[0.1, 1)$, so the interval contains at most one integer.

The shift `shift = -e - k(p1) - 127` always lies in `{1, 2, 3, 4}`. Scaling `2 * significand` by $C(p_1)$ gives a 128-bit fixed-point value `U = whole * 2^64 + fraction`, and `half_step = entry_high >> shift` approximates $2^{64} \cdot \tfrac{1}{2} \cdot 2^e \cdot 10^{p_1}$. Because $2m < 2^{54}$ and `shift >= 1`:

$$U - 1 < V_{64} < U + 1, \qquad \text{half\_step} - 1 < H_{64} < \text{half\_step} + 1.$$

Thus $V_{64} - H_{64}$ lies within 2 of $U - \text{half\_step}$, and $V_{64} + H_{64}$ lies within 2 of $U + \text{half\_step}$. Also `3 <= half_step <= 2^63 - 3` for all exponents in `[-1074, 971]`.

1. One unsigned range check `fraction - (half_step + 2) <= largest_word - 4 - (half_step << 1)` tests whether neither `whole` nor `whole + 1` lies in the scaled interval and neither boundary is ambiguous. On this path, no shorter decimal exists. Multiplying `fraction` by 10 gives `next_digit` and `next_fraction` within 10 of the true value. Outside the 31-value window around $2^{63}$, `whole * 10 + next_digit + (next_fraction >> 63)` is exact.
2. Outside that range, if neither endpoint is within 2 of a boundary, the unique integer in the interval is `whole` when `fraction < half_step` and `whole + 1` otherwise. Because `half_step < 2^63`, this is simply `whole + (fraction >> 63)` with no branch. `strip_trailing_zeros` then strips any remaining factors of 10.
3. Asymmetric floats (`is_closer_below`) and any value falling inside the tiny ambiguity windows call `exact_shortest_decimal`, which computes the 192-bit center, upper, and lower products at scale $p = -q$ using one table multiplication and exact shifts.

### `rounded_at`

For `0 <= places <= 343`, the fast path uses the constant shift `normal_shift = 64 - layout.precision` instead of `leading_zeros`. Whenever `top_shift = shift - 128` is in `[0, 63]`, `round_normal_at` multiplies `significand << normal_shift` by the table entry (using `multiply_high` alone when `places <= 27`) and rounds with `split_halves`. Subnormals with `shift < 128` and wide products with `shift` in `{126, 127}` fall through to `round_edge_at`, which normalizes with `leading_zeros` and rounds exactly or returns `None()` on `u64` overflow.

### `nearest_bits`

`nearest_bits` checks `digits == 0` and checks `-342 <= tens <= 308` with a single unsigned subtraction `u64(tens) - u64(-342) > 650`. It normalizes `digits` with `leading_zeros`, computes the top 128 bits with `multiply_top`, and extracts `top_bit = product.high >> 63`. Because Condition (a) holds at $s = 191$, `product.high` never crosses $2^{63}$, so `value_exponent` is exact. One unsigned check selects normal floats, where `top_shift = 62 + top_bit - layout.precision` and `biased_exponent` packs directly with `rounded`. Subnormals, underflow, and overflow go to `nearest_subnormal_or_limit`.

## 5. Verification results (`check_bounds.py`)

Running `python3 check_bounds.py` finished in 0.79 seconds with 0 exceptions:

```text
[PASS] Self-test of min_residues_up_to: 55325 exhaustive (A, B, X) triples matched brute force
[PASS] Table file verified: 686 entries (p in [-342, 343]), 10976 bytes exact; low word is 0 iff 0 <= p <= 27
[PASS] Constants and fast paths verified: fast_shifts=[1, 2, 3, 4], fast p1 in [-293, 323], half_step in [0xccccccccccccccc, 0x7fdde7f4ca72e30f], exact_half_shifts=[0, 1, 2, 3]
[PASS] nearest_bits bounds: 32725 (p, s) pairs proved for all x < 2^64 (min margin a: >= 2^0x at p=199, s=137; min margin b: >= 2^10x at p=-27, s=137)
[PASS] exact_shortest_decimal bounds: 2654 distinct (p, s) pairs proved for all u <= 2^55 + 2 (min margin a: >= 2^10x at p=243, s=125; min margin b: >= 2^14x at p=-27, s=125)
[PASS] rounded_at bounds: 31796 (p, e) pairs proved for all reachable m < 2^53 (min margin a: >= 2^1x at p=107, e=-345, s_m=116)

ALL BOUNDS PROVED EXACT (0 exceptions) in 0.79s.
```
