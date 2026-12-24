# JSON

- **Source:** [`benches/json`](../../benches/json/json.qdx)
- **Run:** `bootstrap/qdx bench benches/json` (deterministic) / `bootstrap/qdx bench benches/json --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `67b8b7da`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `json/encode/1000` | 23,526,587 | 23526.6/op | 5,621,509 | 2,149,062 | 744,985 | 81.8 KB |
| `json/parse/1000` | 12,704,507 | 151.8/B | 2,662,457 | 1,817,170 | 353,446 | 639.9 KB |
| `json/decode/1000` | 31,930,078 | 31930.1/op | 7,566,014 | 3,822,124 | 1,044,736 | 132.0 KB |
| `json/encode/5000` | 119,001,901 | 23800.4/op | 28,169,190 | 10,784,653 | 3,724,695 | 417.4 KB |
| `json/parse/5000` | 63,781,008 | 149.2/B | 13,375,104 | 9,139,360 | 1,771,593 | 3.1 MB |
| `json/decode/5000` | 160,283,336 | 32056.7/op | 37,955,008 | 19,208,488 | 5,227,998 | 663.3 KB |

## Notes

- Encodes, parses to a tree of `Json`, and decodes `Vec[Item]` records (`i64`, `string`, `bool`, `f64`, `List[string]`) using `std/encoding/json`.
- Highlights high per-item call counts (~746 calls/item encode, ~1,048 calls/item decode) and ~7.5x DOM memory ratio as targets for future `std/encoding/json` optimisation.
