#!/usr/bin/env python3
"""Generate std/math/generic/tables/power_of_ten.qdx using exact whole-number arithmetic.

For each integer p in [MIN_POWER, MAX_POWER]:
  k(p) = floor(p * log2(10)) - 127
       = (10^p).bit_length() - 1 - 127      for p >= 0
       = -(10^(-p)).bit_length() - 127      for p < 0  (since 10^r is never a power of 2 for r > 0)
  c_real(p) = 10^p * 2^(-k(p)) in [2^127, 2^128)
  C(p) = ceil(c_real(p)) in [2^127, 2^128 - 1]

For 0 <= p <= 55, c_real(p) = 5^p * 2^(127 - floor(p * log2(5))) is an exact 128-bit integer,
so C(p) == c_real(p). For p < 0 or p > 55, c_real(p) is non-integer, so C(p) = floor(c_real(p)) + 1.

Each entry is stored as 16 bytes in little-endian order: lo (u64), then hi (u64).
"""

from pathlib import Path

MIN_POWER = -342
MAX_POWER = 343
ENTRY_SIZE = 16
MASK64 = (1 << 64) - 1


def exact_k(p: int) -> int:
    if p >= 0:
        return (10**p).bit_length() - 1 - 127
    return -(10 ** (-p)).bit_length() - 127


def exact_c_ceil(p: int) -> int:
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
    c = q if rem == 0 else q + 1
    assert (1 << 127) <= c < (1 << 128), f"C({p}) out of [2^127, 2^128): {c:#x}"
    assert (rem == 0) == (0 <= p <= 55), f"Unexpected exactness at p={p}"
    return c


def format_entry(c: int) -> str:
    lo = c & MASK64
    hi = c >> 64
    raw = lo.to_bytes(8, "little") + hi.to_bytes(8, "little")
    return "".join(f"\\x{b:02X}" for b in raw)


def main() -> None:
    entries = [format_entry(exact_c_ceil(p)) for p in range(MIN_POWER, MAX_POWER + 1)]
    lines = [
        f"pub const min_power_of_ten: i64 = {MIN_POWER}",
        "",
        f"pub const max_power_of_ten: i64 = {MAX_POWER}",
        "",
        f"pub const power_of_ten_entry_size: i64 = {ENTRY_SIZE}",
        "",
        f'pub const power_of_ten_table: bytes = "{entries[0]}"',
    ]
    for entry in entries[1:]:
        lines.append(f'  ++ "{entry}"')
    out_path = Path(__file__).resolve().parents[3] / "std" / "math" / "generic" / "tables" / "power_of_ten.qdx"
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {len(entries)} entries ({len(entries) * ENTRY_SIZE} bytes) to {out_path}")


if __name__ == "__main__":
    main()
