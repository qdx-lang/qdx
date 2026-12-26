# Strings

- **Source:** [`bench/strings`](../../bench/strings/strings.qdx)
- **Run:** `bootstrap/qdx bench bench/strings` (deterministic) / `bootstrap/qdx bench bench/strings --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 26 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `strings/to_text_join/20000` | 8,079,437 | 404.0/op | 2,500,822 | 641,672 | 100,008 | 134.5 KB |
| `strings/replace/20000` | 10,841,088 | 78.7/B | 2,116,347 | 2,041,256 | 95,964 | 134.5 KB |
| `strings/split_parse/20000` | 8,077,034 | 403.9/op | 877,889 | 1,464,614 | 80,022 | 16 B |
| `strings/to_text_join/200000` | 80,796,829 | 404.0/op | 25,010,055 | 6,416,684 | 1,000,008 | 1.3 MB |
| `strings/replace/200000` | 108,455,170 | 78.7/B | 21,173,525 | 20,419,706 | 960,108 | 1.3 MB |
| `strings/split_parse/200000` | 80,239,377 | 401.2/op | 8,777,906 | 14,645,084 | 800,025 | 16 B |

## Notes

- Measures integer `to_text` + `join`, two `replace` passes (`"9"` <-> `"nine"`), and `split(",")` + `parse` in isolated `region` blocks.
- Recorded after numbers are written two digits at a time (`algorithms.md`) and after `1051c5b8` (single-buffer `to_text` and `replace`, direct `split`, and forwarding `string.byte_at`).
