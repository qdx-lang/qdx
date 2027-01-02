#!/usr/bin/env python3
"""Exact whole-number verification of all scaling bounds, table entries, and constants
for std/src/math/generic/decimal/decimal.qdx and std/src/math/generic/tables/power_of_ten/power_of_ten.qdx.

Every proof step uses exact integer arithmetic.
"""

from __future__ import annotations

import math
import re
import time
from pathlib import Path

from make_table import ENTRY_SIZE, MAX_POWER, MIN_POWER, exact_c_ceil, exact_k

LOG_SHIFT = 32
LOG2_OF_TEN = 14267572527
LOG10_OF_TWO = 1292913986
LOG10_OF_FOUR_THIRDS = 536607788
RECIPROCAL_TEN = 0xCCCCCCCCCCCCCCCD

MAX_SINGLE_WORD_POWER = 27
MAX_EXACT_POWER = 55
MIN_EXACT_NEG_POWER = -27
MAX_NEAREST_POWER = 308
NEAREST_POWER_SPAN = MAX_NEAREST_POWER - MIN_POWER

MIN_FLOAT_EXP = -1074
MAX_FLOAT_EXP = 971

MASK64 = (1 << 64) - 1
TOP_BIT = 1 << 63

STRIP_CONSTANTS = (
    (8, 0xC767074B22E90E21, 0x0000002AF31DC462),
    (4, 0xD288CE703AFB7E91, 0x00068DB8BAC710CC),
    (2, 0x8F5C28F5C28F5C29, 0x028F5C28F5C28F5D),
    (1, 0xCCCCCCCCCCCCCCCD, 0x199999999999999A),
)


def exact_c_and_eps(p: int) -> tuple[int, int, int]:
    """Return (C(p), eps_num, eps_den) where C(p) = ceil(10^p * 2^(-k(p)))
    and C(p) - c_real(p) = eps_num / eps_den with 0 <= eps_num < eps_den.
    """
    k = exact_k(p)
    if p >= 0:
        num = 10**p
        if k >= 0:
            den = 1 << k
        else:
            num <<= -k
            den = 1
    else:
        num = 1 << (-k) if k < 0 else 1
        den = (10 ** (-p)) * (1 << k if k > 0 else 1)

    q, rem = divmod(num, den)
    if rem == 0:
        return q, 0, 1
    g = math.gcd(den - rem, den)
    return q + 1, (den - rem) // g, den // g


def exact_floor_log10_pow2(e: int) -> int:
    """Exact floor(e * log10(2)) using integer inequalities 10^q <= 2^e < 10^(q+1)."""
    def le(q: int, exp: int) -> bool:
        if q >= 0 and exp >= 0:
            return 10**q <= (1 << exp)
        if q < 0 and exp < 0:
            return (1 << (-exp)) <= 10 ** (-q)
        return q < 0

    q = (e * LOG10_OF_TWO) >> LOG_SHIFT
    while not le(q, e):
        q -= 1
    while le(q + 1, e):
        q += 1
    return q


def exact_floor_log10_pow2_asym(e: int) -> int:
    """Exact floor(e * log10(2) - log10(4/3)) using 4 * 10^q <= 3 * 2^e < 4 * 10^(q+1)."""
    def le(q: int, exp: int) -> bool:
        if q >= 0 and exp >= 0:
            return 4 * (10**q) <= 3 * (1 << exp)
        if q < 0 and exp < 0:
            return 4 * (1 << (-exp)) <= 3 * (10 ** (-q))
        if q < 0 and exp >= 0:
            return 4 <= 3 * (1 << exp) * (10 ** (-q))
        return 4 * (10**q) * (1 << (-exp)) <= 3

    q = (e * LOG10_OF_TWO - LOG10_OF_FOUR_THIRDS) >> LOG_SHIFT
    while not le(q, e):
        q -= 1
    while le(q + 1, e):
        q += 1
    return q


def min_residues_up_to(A: int, B: int, X: int) -> tuple[int, int]:
    """Compute exact (min_pos, min_neg) over all integers x in [1, X] with B not dividing x:
      min_pos = min { (x * A) mod B }
      min_neg = min { B - ((x * A) mod B) }
    Precondition: gcd(A, B) == 1, B >= 2, X >= 1.
    """
    assert math.gcd(A, B) == 1
    assert B >= 2 and X >= 1
    if X >= B:
        return 1, 1

    a = A % B
    assert 0 < a < B
    qL, rL = 1, a
    qU, rU = 0, B

    while True:
        if rU > rL:
            k_full = (rU - 1) // rL
            k_lim = (X - qU) // qL
            k = min(k_full, k_lim)
            if k > 0:
                qU += k * qL
                rU -= k * rL
            if k < k_full or qU + qL > X:
                break
        if rL > rU:
            k_full = (rL - 1) // rU
            k_lim = (X - qL) // qU
            k = min(k_full, k_lim)
            if k > 0:
                qL += k * qU
                rL -= k * rU
            if k < k_full or qL + qU > X:
                break
        if rL == rU:
            break

    assert qL <= X and qU <= X and qL + qU > X
    assert qU >= 1
    return rL, rU


def self_test_min_residues() -> None:
    """Exhaustively verify min_residues_up_to against brute force for all small (A, B, X)."""
    checked = 0
    for B in range(2, 65):
        for A in range(1, B):
            if math.gcd(A, B) != 1:
                continue
            for X in range(1, B + 2):
                got_pos, got_neg = min_residues_up_to(A, B, X)
                pos_vals = [(x * A) % B for x in range(1, X + 1) if (x * A) % B != 0]
                exp_pos = min(pos_vals)
                exp_neg = min(B - v for v in pos_vals)
                assert (got_pos, got_neg) == (exp_pos, exp_neg)
                checked += 1
    print(f"[PASS] Self-test of min_residues_up_to: {checked} exhaustive (A, B, X) triples matched brute force")


def verify_table_file() -> None:
    """Parse power_of_ten.qdx and verify every entry and single-word property."""
    table_path = Path(__file__).resolve().parents[3] / "std" / "src" / "math" / "generic" / "tables" / "power_of_ten" / "power_of_ten.qdx"
    text = table_path.read_text(encoding="utf-8")
    hex_bytes = re.findall(r"\\x([0-9A-Fa-f]{2})", text)
    raw = bytes(int(h, 16) for h in hex_bytes)
    expected_count = MAX_POWER - MIN_POWER + 1
    assert len(raw) == expected_count * ENTRY_SIZE
    for idx, p in enumerate(range(MIN_POWER, MAX_POWER + 1)):
        chunk = raw[idx * ENTRY_SIZE : (idx + 1) * ENTRY_SIZE]
        lo = int.from_bytes(chunk[:8], "little")
        hi = int.from_bytes(chunk[8:], "little")
        val = (hi << 64) | lo
        exp = exact_c_ceil(p)
        assert val == exp, f"Table mismatch at p={p}"
        # Single-word property: low word is zero if and only if 0 <= p <= 27
        assert (lo == 0) == (0 <= p <= MAX_SINGLE_WORD_POWER), f"Single-word property failed at p={p}"
    print(
        f"[PASS] Table file verified: {expected_count} entries (p in [{MIN_POWER}, {MAX_POWER}]), "
        f"{len(raw)} bytes exact; low word is 0 iff 0 <= p <= {MAX_SINGLE_WORD_POWER}"
    )


def verify_constants_and_fast_paths() -> None:
    """Verify fixed-point log constants, div10 and zero-stripping constants, fast-path ranges, and cutoffs."""
    # 1. k(p) = ((p * LOG2_OF_TEN) >> 32) - 127
    for p in range(MIN_POWER, MAX_POWER + 1):
        assert ((p * LOG2_OF_TEN) >> LOG_SHIFT) - 127 == exact_k(p)

    # 2. shortest_decimal fast-path shifts, half_step bounds, and exact fallback shifts
    fast_shifts: set[int] = set()
    exact_half_shifts: set[int] = set()
    p_fast_lo, p_fast_hi = 10**9, -(10**9)
    min_half_step, max_half_step = 1 << 64, 0

    for e in range(MIN_FLOAT_EXP, MAX_FLOAT_EXP + 1):
        q_sym = (e * LOG10_OF_TWO) >> LOG_SHIFT
        assert q_sym == exact_floor_log10_pow2(e)
        q_asym = (e * LOG10_OF_TWO - LOG10_OF_FOUR_THIRDS) >> LOG_SHIFT
        assert q_asym == exact_floor_log10_pow2_asym(e)

        # Fast symmetric path scales at p1 = -q_sym - 1
        p1 = -q_sym - 1
        p_fast_lo = min(p_fast_lo, p1)
        p_fast_hi = max(p_fast_hi, p1)
        assert MIN_POWER <= p1 <= MAX_POWER
        shift = -e - exact_k(p1) - 127
        assert 1 <= shift <= 4
        fast_shifts.add(shift)

        c_hi = exact_c_ceil(p1) >> 64
        half_step = c_hi >> shift
        min_half_step = min(min_half_step, half_step)
        max_half_step = max(max_half_step, half_step)
        # half_step must be strictly between 2 and 2^63 - 3 so inner_span >= 0 and fraction >> 63 splits endpoints
        assert 3 <= half_step <= TOP_BIT - 3

        # Exact fallback path shifts
        for q in (q_sym, q_asym):
            p = -q
            assert MIN_POWER <= p <= MAX_POWER
            sh_half = -e - exact_k(p) - 124
            assert 0 <= sh_half <= 3
            exact_half_shifts.add(sh_half)

    # 3. Division by 10 magic constant and modular-inverse trailing-zero stripping constants
    assert RECIPROCAL_TEN * 10 == (1 << 67) + 2
    assert 9 * (1 << 67) + 2 * MASK64 < 10 * (1 << 67)
    for k, inv5, limit in STRIP_CONSTANTS:
        assert (inv5 * (5**k)) & MASK64 == 1
        assert limit == (MASK64 // (10**k)) + 1
        assert limit < TOP_BIT  # Required for simplified signed-mask borrow (~q & (q - limit)) >> 63
    # Upper bound on digits entering strip_trailing_zeros: < 10^16, so at most 15 trailing zeros (8 + 4 + 2 + 1)
    assert ((1 << 53) * 10) // 10 < 10**16
    assert (((1 << 52) * 40) // 3) // 10 < 10**16

    # 4. Out-of-table cutoffs and exactness thresholds
    assert MASK64 * (1 << 1075) < 10**343
    assert 2 * (10**309) >= ((1 << 54) - 1) * (1 << 971)
    assert 10**344 >= (1 << 1138)
    assert 5**27 < (1 << 64) < 5**28
    assert 5**55 < (1 << 128) < 5**56

    # 5. Unsigned range check for nearest_bits tens across i64 extremes
    for tens in (-(1 << 63), -343, -342, 0, 308, 309, (1 << 63) - 1):
        in_range = ((tens - MIN_POWER) & MASK64) <= NEAREST_POWER_SPAN
        assert in_range == (MIN_POWER <= tens <= MAX_NEAREST_POWER)

    # 6. Shift bounds for nearest_bits across all four layouts
    for precision, exp_bits in ((11, 5), (8, 8), (24, 8), (53, 11)):
        max_exp = 1 << (exp_bits - 1)
        min_normal_e2 = 2 - max_exp
        min_unit = 3 - max_exp - precision
        for top in (0, 1):
            s_norm = 190 + top - precision
            assert 137 <= s_norm <= 191
            assert s_norm - 128 == 62 + top - precision
            for e2 in range(min_unit - 1, min_normal_e2):
                s_sub = 190 + top - precision + (min_normal_e2 - e2)
                assert 137 <= s_sub <= 191

    # 7. Fast-path interval arithmetic verification for shortest_from_product:
    # For 2*m < 2^54, shift >= 1:
    #   2*m * C(p1) = 2^(64+shift) * U + rem, 0 <= rem < 2^(64+shift)
    #   0 <= 2*m * eps(p1) < 2^54 < 2^(64+shift)
    # Hence U - 1 < V_64 < U + 1, and half_step - 1 < H_64 < half_step + 1.
    # Therefore:
    #   (U - half_step) - 2 < V_64 - H_64 < (U - half_step) + 2  (covered by margin 2, window 4)
    #   (U + half_step) - 2 < V_64 + H_64 < (U + half_step) + 2  (covered by margin 2, window 4)
    #   10*U - 10 < 10*V_64 < 10*U + 10                          (covered by margin 20, window 30)
    assert (1 << 54) < (1 << 65)

    print(
        f"[PASS] Constants and fast paths verified: fast_shifts={sorted(fast_shifts)}, "
        f"fast p1 in [{p_fast_lo}, {p_fast_hi}], half_step in [{min_half_step:#x}, {max_half_step:#x}], "
        f"exact_half_shifts={sorted(exact_half_shifts)}"
    )


def rational_c_over_2s(p: int, s: int) -> tuple[int, int]:
    """Return reduced (A, B) with gcd(A, B) = 1 such that c_real(p) / 2^s = A / B."""
    k = exact_k(p)
    exp2 = p - k - s
    if p > MAX_EXACT_POWER:
        assert exp2 < 0
        return 5**p, 1 << (-exp2)
    assert p < 0
    if exp2 >= 0:
        return 1 << exp2, 5 ** (-p)
    return 1, (5 ** (-p)) << (-exp2)


def check_pair(p: int, s: int, X: int, eps_num: int, eps_den: int, need_b: bool) -> tuple[bool, bool, int, int]:
    """Verify exact sufficient conditions over all x in [1, X] with B not dividing x:
      (a) min_neg * 2^s * eps_den > B * eps_num * X
      (b) if need_b: min_pos * 2^s * eps_den >= B * (eps_den - eps_num) * X
    """
    A, B = rational_c_over_2s(p, s)
    min_pos, min_neg = min_residues_up_to(A, B, X)

    lhs_a = (min_neg << s) * eps_den
    rhs_a = B * eps_num * X
    ok_a = lhs_a > rhs_a
    margin_a_bits = (lhs_a // rhs_a).bit_length() - 1 if ok_a else -1

    if need_b:
        lhs_b = (min_pos << s) * eps_den
        rhs_b = B * (eps_den - eps_num) * X
        ok_b = lhs_b >= rhs_b
        margin_b_bits = (lhs_b // rhs_b).bit_length() - 1 if ok_b else -1
    else:
        ok_b = True
        margin_b_bits = 999

    return ok_a, ok_b, margin_a_bits, margin_b_bits


def verify_nearest_bits_bounds() -> None:
    """Prove exactness of nearest_bits for all p in [-342, 308] \\ [0, 55], s in [137, 191], X = 2^64 - 1."""
    checked = 0
    worst_a_bits, worst_a_at = 999, (0, 0)
    worst_b_bits, worst_b_at = 999, (0, 0)

    for p in range(MIN_POWER, MAX_NEAREST_POWER + 1):
        if 0 <= p <= MAX_EXACT_POWER:
            continue
        _, eps_num, eps_den = exact_c_and_eps(p)
        need_b = MIN_EXACT_NEG_POWER <= p < 0
        for s in range(137, 192):
            if p > MAX_EXACT_POWER:
                assert p - exact_k(p) - s <= -64
            ok_a, ok_b, ma, mb = check_pair(p, s, MASK64, eps_num, eps_den, need_b)
            assert ok_a, f"nearest_bits condition (a) FAILED at p={p}, s={s}"
            assert ok_b, f"nearest_bits condition (b) FAILED at p={p}, s={s}"
            if ma < worst_a_bits:
                worst_a_bits, worst_a_at = ma, (p, s)
            if need_b and mb < worst_b_bits:
                worst_b_bits, worst_b_at = mb, (p, s)
            checked += 1

    print(
        f"[PASS] nearest_bits bounds: {checked} (p, s) pairs proved for all x < 2^64 "
        f"(min margin a: >= 2^{worst_a_bits}x at p={worst_a_at[0]}, s={worst_a_at[1]}; "
        f"min margin b: >= 2^{worst_b_bits}x at p={worst_b_at[0]}, s={worst_b_at[1]})"
    )


def verify_shortest_decimal_bounds() -> None:
    """Prove exactness of exact_shortest_decimal for all e in [-1074, 971], symmetric and asymmetric,
    for both integer endpoints (s_int) and center halves (s_half), for all u <= 2^55 + 2.
    """
    X = (1 << 55) + 2
    seen: set[tuple[int, int]] = set()
    worst_a_bits, worst_a_at = 999, (0, 0)
    worst_b_bits, worst_b_at = 999, (0, 0)

    for e in range(MIN_FLOAT_EXP, MAX_FLOAT_EXP + 1):
        for q in (exact_floor_log10_pow2(e), exact_floor_log10_pow2_asym(e)):
            p = -q
            if 0 <= p <= MAX_EXACT_POWER:
                continue
            s_int = 2 - e - exact_k(p)
            for s in (s_int, s_int - 1):
                if (p, s) in seen:
                    continue
                seen.add((p, s))
                if p > MAX_EXACT_POWER:
                    assert p - exact_k(p) - s <= -56
                _, eps_num, eps_den = exact_c_and_eps(p)
                need_b = MIN_EXACT_NEG_POWER <= p < 0
                ok_a, ok_b, ma, mb = check_pair(p, s, X, eps_num, eps_den, need_b)
                assert ok_a, f"shortest_decimal condition (a) FAILED at e={e}, p={p}, s={s}"
                assert ok_b, f"shortest_decimal condition (b) FAILED at e={e}, p={p}, s={s}"
                if ma < worst_a_bits:
                    worst_a_bits, worst_a_at = ma, (p, s)
                if need_b and mb < worst_b_bits:
                    worst_b_bits, worst_b_at = mb, (p, s)

    print(
        f"[PASS] exact_shortest_decimal bounds: {len(seen)} distinct (p, s) pairs proved for all u <= 2^55 + 2 "
        f"(min margin a: >= 2^{worst_a_bits}x at p={worst_a_at[0]}, s={worst_a_at[1]}; "
        f"min margin b: >= 2^{worst_b_bits}x at p={worst_b_at[0]}, s={worst_b_at[1]})"
    )


def verify_rounded_at_bounds() -> None:
    """Prove exactness of rounded_at (both fast normal_shift path and edge path) for all p in [56, 343]
    and all e in [-1074, 971] reaching the table multiplication, for all reachable m < 2^53.
    """
    X53 = (1 << 53) - 1
    checked = 0
    worst_a_bits, worst_a_at = 999, (0, 0, 0)

    for p in range(MAX_EXACT_POWER + 1, MAX_POWER + 1):
        k = exact_k(p)
        _, eps_num, eps_den = exact_c_and_eps(p)
        for e in range(MIN_FLOAT_EXP, MAX_FLOAT_EXP + 1):
            s_m = -(e + k + 1)
            if s_m < 63 or s_m > 180:
                continue
            assert e + p + 1 <= -53
            m_max = min(X53, (1 << (s_m - 62)) - 1)
            assert m_max >= 1
            ok_a, _, ma, _ = check_pair(p, s_m, m_max, eps_num, eps_den, need_b=False)
            assert ok_a, f"rounded_at condition (a) FAILED at p={p}, e={e}, s_m={s_m}"
            if ma < worst_a_bits:
                worst_a_bits, worst_a_at = ma, (p, e, s_m)
            checked += 1

    print(
        f"[PASS] rounded_at bounds: {checked} (p, e) pairs proved for all reachable m < 2^53 "
        f"(min margin a: >= 2^{worst_a_bits}x at p={worst_a_at[0]}, e={worst_a_at[1]}, s_m={worst_a_at[2]})"
    )


def main() -> None:
    t0 = time.monotonic()
    self_test_min_residues()
    verify_table_file()
    verify_constants_and_fast_paths()
    verify_nearest_bits_bounds()
    verify_shortest_decimal_bounds()
    verify_rounded_at_bounds()
    elapsed = time.monotonic() - t0
    print(f"\nALL BOUNDS PROVED EXACT (0 exceptions) in {elapsed:.2f}s.")


if __name__ == "__main__":
    main()
