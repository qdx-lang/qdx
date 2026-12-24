# Map

- **Source:** [`benches/map`](../../benches/map/map.qdx)
- **Run:** `bootstrap/qdx bench benches/map` (deterministic) / `bootstrap/qdx bench benches/map --time --pin-cpu <core>` (wall-clock)

## Deterministic (machine-independent)

Recorded at `9d80a4c`. Re-run `qdx bench` to refresh.

| Benchmark | `insns` | `rate` | `mem` | `br` | `call` | `heap` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `map/hash_insert/1000` | 493,320 | 493.3/op | 166,676 | 50,037 | 5,691 | 176.4 KB |
| `map/hash_lookup/1000` | 123,547 | 123.5/op | 29,329 | 14,787 | 2,000 | 0 B |
| `map/hash_miss/1000` | 115,445 | 115.4/op | 26,199 | 14,431 | 2,000 | 0 B |
| `map/hash_remove/1000` | 214,008 | 214.0/op | 43,975 | 16,889 | 5,011 | 94.5 KB |
| `map/ordered_insert/1000` | 1,671,639 | 1671.6/op | 544,862 | 150,580 | 81,756 | 428.4 KB |
| `map/ordered_lookup/1000` | 118,715 | 118.7/op | 47,957 | 29,877 | 1,000 | 0 B |
| `map/hash_insert/10000` | 4,421,571 | 442.2/op | 1,491,009 | 437,152 | 52,534 | 1.6 MB |
| `map/hash_lookup/10000` | 1,317,595 | 131.8/op | 308,449 | 166,131 | 20,000 | 0 B |
| `map/hash_miss/10000` | 1,563,869 | 156.4/op | 337,759 | 235,303 | 20,000 | 0 B |
| `map/hash_remove/10000` | 2,176,752 | 217.7/op | 451,181 | 180,885 | 50,011 | 959.3 KB |
| `map/ordered_insert/10000` | 22,276,663 | 2227.7/op | 7,279,759 | 2,014,150 | 1,088,852 | 5.5 MB |
| `map/ordered_lookup/10000` | 1,532,211 | 153.2/op | 614,533 | 403,837 | 10,000 | 0 B |

## Wall-clock (`--time`, per machine)

| Machine | Commit | Benchmark | Median | IQR | Throughput |
| --- | --- | --- | ---: | ---: | ---: |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_insert/1000` | 22.2 us | 1.4 us | 45.0 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_lookup/1000` | 5.0 us | 219 ns | 198.4 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_miss/1000` | 4.0 us | 377 ns | 247.3 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_remove/1000` | 9.8 us | 1.1 us | 102.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/ordered_insert/1000` | 116.3 us | 6.0 us | 8.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/ordered_lookup/1000` | 18.7 us | 922 ns | 53.6 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_insert/10000` | 272.4 us | 15.4 us | 36.7 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_lookup/10000` | 110.2 us | 4.6 us | 90.8 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_miss/10000` | 156.1 us | 4.0 us | 64.1 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/hash_remove/10000` | 123.1 us | 4.7 us | 81.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/ordered_insert/10000` | 1.6 ms | 96.6 us | 6.2 Mops/s |
| Intel Core i7-14650HX (WSL2) | `2919bfe` | `map/ordered_lookup/10000` | 335.4 us | 14.1 us | 29.8 Mops/s |

## Notes

- Compares the default hash `map[i64, i64]` (`std/collections/map`) against the persistent AVL tree `ordered_map[i64, i64]` (`std/collections/ordered_map`).
- At 10,000 entries, `hash_insert` runs ~5× fewer instructions and uses ~3.4× less heap than `insert_in_order`.
- `hash_remove` starts from `hm.with_entry(n, 0)` so the loop receives a uniquely owned map and updates its buckets and slots in place.
