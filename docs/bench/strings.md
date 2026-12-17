# Strings

- **Source:** [`benches/strings`](../../benches/strings/strings.qdx)
- **Run:** `bootstrap/qdx bench benches/strings` (deterministic) / `bootstrap/qdx bench benches/strings --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `1051c5b8`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `strings/to_text_join/20000` | 14,348,633 | 717.4/op | 2,835,468 | 1,053,441 | 360,040 | 134.5 KB |
| `strings/replace/20000` | 11,606,083 | 84.2/B | 2,488,137 | 2,017,267 | 95,964 | 134.5 KB |
| `strings/split_parse/20000` | 10,124,676 | 506.2/op | 1,433,371 | 1,722,237 | 160,007 | 16 B |
| `strings/to_text_join/200000` | 148,100,348 | 740.5/op | 28,355,639 | 10,533,512 | 3,600,048 | 1.3 MB |
| `strings/replace/200000` | 116,109,875 | 84.3/B | 24,893,873 | 20,179,681 | 960,108 | 1.3 MB |
| `strings/split_parse/200000` | 101,249,626 | 506.2/op | 14,333,413 | 17,222,709 | 1,600,007 | 16 B |

## Notes

- Measures integer `to_text` + `joined`, two `replaced` passes (`"9"` <-> `"nine"`), and `split(",")` + `parse` in isolated `region` blocks.
- Recorded after `1051c5b8` (single-buffer `to_text` and `replaced`, direct `split`, and forwarding `string.byte_at`).
