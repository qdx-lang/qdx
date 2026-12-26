# JSON

- **Source:** [`bench/json`](../../bench/json/json.qdx)
- **Run:** `bootstrap/qdx bench bench/json` (deterministic) / `bootstrap/qdx bench bench/json --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded on 26 December 2026. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `json/encode/1000` | 7,091,931 | 7091.9/op | 1,971,378 | 835,070 | 129,772 | 81.8 KB |
| `json/parse/1000` | 11,169,659 | 133.4/B | 2,120,365 | 1,748,268 | 299,443 | 639.9 KB |
| `json/decode/1000` | 12,764,811 | 12764.8/op | 2,700,046 | 1,995,822 | 361,476 | 132.0 KB |
| `json/encode/5000` | 36,577,535 | 7315.5/op | 9,943,870 | 4,218,700 | 648,727 | 417.4 KB |
| `json/parse/5000` | 56,082,384 | 131.2/B | 10,646,824 | 8,794,464 | 1,501,590 | 3.1 MB |
| `json/decode/5000` | 64,423,349 | 12884.7/op | 13,628,175 | 10,075,692 | 1,811,674 | 663.3 KB |

## Notes

- Encodes, parses to a tree of `Json`, and decodes `Vec[Item]` records (`i64`, `string`, `bool`, `f64`, `List[string]`) using `std/encoding/json`.
- Highlights high per-item call counts (~130 calls/item encode, ~361 calls/item decode) and ~7.5x DOM memory ratio as targets for future `std/encoding/json` optimisation.
