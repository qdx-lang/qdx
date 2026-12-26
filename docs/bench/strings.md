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

## Notes

- Measures integer `to_text` + `join`, two `replace` passes (`"9"` <-> `"nine"`), and `split(",")` + `parse` in isolated `region` blocks.
- Recorded after numbers are written two digits at a time (`algorithms.md`) and after `1051c5b8` (single-buffer `to_text` and `replace`, direct `split`, and forwarding `string.byte_at`).
