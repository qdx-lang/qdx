# Strings

- **Source:** [`bench/strings`](../../bench/strings/strings.qdx)
- **Run:** `bootstrap/qdx bench bench/strings` (deterministic) / `bootstrap/qdx bench bench/strings --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 26 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `strings/to_text_join/20000` | 8,079,437 | 404.0/op | 2,500,822 | 641,672 | 100,008 | 134.5 KB |
| `strings/replace/20000` | 10,454,776 | 75.9/B | 2,430,877 | 1,552,390 | 95,966 | 134.5 KB |
| `strings/split_parse/20000` | 7,483,364 | 374.2/op | 877,889 | 1,206,858 | 80,022 | 16 B |
| `strings/to_text_join/200000` | 80,796,829 | 404.0/op | 25,010,055 | 6,416,684 | 1,000,008 | 1.3 MB |
| `strings/replace/200000` | 104,593,208 | 75.9/B | 24,320,119 | 15,529,698 | 960,110 | 1.3 MB |
| `strings/split_parse/200000` | 74,301,317 | 371.5/op | 8,777,906 | 12,066,954 | 800,025 | 16 B |

## Finding a text

Measured on 26 December 2026, before and after `index_of` compared the first and the last byte at 32 places at once.

| Searching 280 KB of source | Before | Now |
| --- | ---: | ---: |
| `"e_x_y_z"` | 1.3 GB/s | 16 GB/s |
| `"const fn missing"` | 8.7 GB/s | 15 GB/s |
| `"  let nothing = 0"` | 0.6 GB/s | 15 GB/s |
| `"zq"`, whose first byte is rare | 52 GB/s | 15 GB/s |

- **A text shorter than 32 bytes and the wanted text** is searched as before, and takes at most 5% longer.
- **A rare first byte is slower than before.** Choosing the two rarest bytes would help and needs a table of how often each byte occurs. It is left out until a program needs it.
- **A wanted text whose two bytes fit everywhere,** such as `"aaaa"` in many `a`, still compares at every place, as before.
- **It finds what the old search finds** on 3.6 million random texts, and a test compares the two at every part of a text.

## Numbers as text

In ns for each, measured on 26 December 2026, by the exact method that all floats took before and by the scaling that floats up to `f64` take now.

| | Exact method | Scaling |
| --- | ---: | ---: |
| Show an `f64` of 17 digits | 4,400 | 54 |
| Show an `f64` of few digits | 1,900 | 55 |
| Show an `f64` with two places | 1,450 | 48 |
| Read an `f64` of 16 digits | 3,000 | 66 |
| Read an `f64` of few digits | 2,600 | 50 |

`std` of Rust shows an `f64` in 47 to 60 ns, reads one in 9 to 11 ns and shows an `i64` in 12 ns, which takes 34 ns here. Reading goes over the digits twice, one byte at a time. Eight at a time is open.

## Notes

- Measures integer `to_text` + `join`, two `replace` passes (`"9"` <-> `"nine"`), and `split(",")` + `parse` in isolated `region` blocks.
- Recorded after numbers are written two digits at a time and after `1051c5b8` (single-buffer `to_text` and `replace`, direct `split`, and forwarding `string.byte_at`).
