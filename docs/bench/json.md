# JSON

- **Source:** [`benches/json`](../../benches/json/json.qdx)
- **Run:** `bootstrap/qdx bench benches/json` (deterministic) / `bootstrap/qdx bench benches/json --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `1051c5b8`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `json/encode/1000` | 23,556,720 | 23556.7/op | 5,617,508 | 2,164,065 | 745,985 | 81.8 KB |
| `json/parse/1000` | 12,752,011 | 152.3/B | 2,662,457 | 1,832,172 | 353,446 | 639.9 KB |
| `json/decode/1000` | 31,993,735 | 31993.7/op | 7,580,014 | 3,824,124 | 1,047,736 | 132.0 KB |
| `json/encode/5000` | 119,152,530 | 23830.5/op | 28,149,189 | 10,859,656 | 3,729,695 | 417.4 KB |
| `json/parse/5000` | 64,018,512 | 149.8/B | 13,375,104 | 9,214,362 | 1,771,593 | 3.1 MB |
| `json/decode/5000` | 160,610,493 | 32122.1/op | 38,025,008 | 19,218,488 | 5,242,998 | 663.3 KB |

## Notes

- Encodes, parses to `json` DOM, and decodes `vec[item]` records (`i64`, `string`, `bool`, `f64`, `list[string]`) using `std/encoding/json`.
- Highlights high per-item call counts (~746 calls/item encode, ~1,048 calls/item decode) and ~7.5x DOM memory ratio as targets for future `std/encoding/json` optimisation.
