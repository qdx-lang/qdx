# Map

- **Source:** [`bench/map`](../../bench/map/map.qdx)
- **Run:** `bootstrap/qdx bench bench/map` (deterministic) / `bootstrap/qdx bench bench/map --time --pin-cpu <core>` (wall-clock)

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

## Against Rust

Measured on 26 December 2026 on an Intel Core i7-14650HX (WSL2) with `python3 docs/bench/maps/compare.py`, which builds [the same work](maps) in each language. Rust is 1.99.1 with `opt-level=3` for `x86-64-v3`, Go is 1.26.10 for the same processors, and Chez Scheme runs at `(optimize-level 3)`. Keys are shuffled, and are asked for in another order. A text key is about 30 bytes long. Times are nanoseconds for each key, and for "change a copy" for each change that keeps the old map.

Beside the maps of `std` in Rust are our two maps written in Rust, which tells what the algorithm costs from what the compiler and the memory layout cost, and designs that were candidates for ours. `docs/design/collections.md` says what was decided.

- **Tagged** is our `Map` with half of the hash beside the number of each entry.
- **Grouped** is our `Map` with 7 bits of the hash for each bucket, compared 32 at a time.
- **Grouped, narrow** has the numbers of entries in 1, 2 or 4 bytes by the size of the table, as `dict` in Python.
- **Grouped, apart** keeps the hashes in a table of their own, so a lookup reads only keys and values.
- **Shared B-tree** has up to 15 keys in a node, and copies a node only when another map holds it.

**Find, number keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 5.2 | 5.0 | 7.2 | 15.9 | 20.4 |
| `HashMap` | 7.0 | 6.9 | 7.1 | 7.6 | 10.9 |
| `HashMap`, our hash | 1.8 | 1.8 | 1.9 | 2.1 | 3.2 |
| Go `map` | 2.8 | 4.0 | 4.4 | 4.9 | 7.2 |
| Chez hashtable | 6.0 | 3.7 | 3.5 | 4.4 | 9.3 |
| Our `Map` in Rust | 1.8 | 1.9 | 2.0 | 7.1 | 8.5 |
| Tagged | 2.1 | 2.2 | 2.4 | 6.5 | 7.2 |
| Grouped | 2.0 | 2.1 | 2.1 | 2.7 | 4.6 |
| Grouped, narrow | 2.4 | 2.5 | 2.5 | 3.2 | 5.5 |
| Grouped, apart | 1.9 | 2.0 | 2.0 | 2.4 | 3.9 |
| Qdx `OrderedMap` | 5.8 | 7.9 | 21.0 | 61.7 | 132.2 |
| Our `OrderedMap` in Rust | 1.6 | 3.4 | 24.6 | 69.6 | 145.4 |
| `BTreeMap` | 2.5 | 4.9 | 10.6 | 44.6 | 68.1 |
| Shared B-tree | 2.5 | 5.5 | 11.8 | 54.1 | 87.6 |

**Find, text keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 13.5 | 15.3 | 17.9 | 29.7 | 58.7 |
| `HashMap` | 13.3 | 12.9 | 14.7 | 21.7 | 38.1 |
| `HashMap`, our hash | 5.5 | 5.8 | 7.7 | 11.6 | 19.6 |
| Go `map` | 10.0 | 7.3 | 7.7 | 9.1 | 16.5 |
| Chez hashtable | 92.5 | 91.4 | 102.8 | 118.1 | 264.6 |
| Our `Map` in Rust | 5.3 | 5.5 | 7.6 | 18.2 | 32.0 |
| Tagged | 5.6 | 6.0 | 8.3 | 16.9 | 32.8 |
| Grouped | 6.6 | 6.8 | 8.6 | 14.0 | 26.0 |
| Grouped, narrow | 6.7 | 7.2 | 8.7 | 14.2 | 27.6 |
| Grouped, apart | 6.1 | 6.6 | 7.9 | 13.0 | 22.0 |
| Qdx `OrderedMap` | 13.3 | 20.9 | 60.2 | 108.5 | 334.2 |
| Our `OrderedMap` in Rust | 5.6 | 13.4 | 64.2 | 156.9 | 326.6 |
| `BTreeMap` | 8.6 | 21.9 | 55.0 | 111.0 | 176.1 |
| Shared B-tree | 8.0 | 21.3 | 56.7 | 131.1 | 225.3 |

**Miss, number keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 5.3 | 4.3 | 9.2 | 17.4 | 13.9 |
| `HashMap` | 6.8 | 7.0 | 7.4 | 7.9 | 12.2 |
| `HashMap`, our hash | 1.7 | 1.9 | 1.8 | 2.0 | 5.3 |
| Go `map` | 5.1 | 4.2 | 4.3 | 6.5 | 16.0 |
| Chez hashtable | 6.7 | 5.4 | 4.5 | 8.7 | 11.5 |
| Our `Map` in Rust | 2.2 | 1.4 | 1.7 | 12.8 | 8.7 |
| Tagged | 2.2 | 1.5 | 1.8 | 10.8 | 8.4 |
| Grouped | 1.8 | 1.9 | 1.7 | 2.7 | 5.1 |
| Grouped, narrow | 1.8 | 1.9 | 1.8 | 2.8 | 5.3 |
| Grouped, apart | 1.7 | 1.8 | 1.7 | 2.7 | 5.3 |
| Qdx `OrderedMap` | 4.8 | 3.5 | 10.2 | 11.1 | 15.6 |
| Our `OrderedMap` in Rust | 1.6 | 2.6 | 5.6 | 6.3 | 9.1 |
| `BTreeMap` | 3.9 | 9.4 | 16.4 | 21.7 | 23.8 |
| Shared B-tree | 4.0 | 9.9 | 16.4 | 17.6 | 23.7 |

**Build, number keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 13.8 | 18.0 | 17.4 | 27.8 | 46.5 |
| `HashMap` | 26.6 | 21.1 | 26.7 | 31.6 | 30.7 |
| `HashMap`, our hash | 20.7 | 11.2 | 12.2 | 17.3 | 18.6 |
| Go `map` | 13.4 | 26.8 | 33.9 | 31.7 | 30.9 |
| Chez hashtable | 11.4 | 12.7 | 12.4 | 26.0 | 78.2 |
| Our `Map` in Rust | 12.6 | 8.9 | 5.9 | 33.7 | 45.3 |
| Tagged | 13.2 | 9.4 | 6.3 | 33.6 | 43.1 |
| Grouped | 16.4 | 10.0 | 7.7 | 28.2 | 25.8 |
| Grouped, narrow | 21.4 | 10.6 | 8.9 | 22.5 | 26.7 |
| Grouped, apart | 23.4 | 13.4 | 9.6 | 25.7 | 33.5 |
| Qdx `OrderedMap` | 28.8 | 70.0 | 126.6 | 208.6 | 440.0 |
| Our `OrderedMap` in Rust | 38.7 | 86.1 | 190.0 | 303.1 | 491.6 |
| `BTreeMap` | 7.6 | 12.7 | 29.8 | 51.7 | 74.3 |
| Shared B-tree | 10.9 | 17.8 | 42.0 | 73.2 | 113.5 |

**Build, text keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 18.3 | 20.2 | 25.0 | 34.9 | 57.6 |
| `HashMap` | 38.1 | 28.8 | 38.4 | 48.9 | 57.2 |
| `HashMap`, our hash | 22.0 | 14.0 | 17.7 | 31.1 | 32.3 |
| Go `map` | 15.6 | 34.7 | 46.7 | 53.9 | 78.5 |
| Chez hashtable | 49.6 | 120.4 | 131.9 | 208.6 | 290.0 |
| Our `Map` in Rust | 17.5 | 10.5 | 9.0 | 39.3 | 38.6 |
| Tagged | 17.7 | 10.9 | 9.5 | 37.8 | 34.7 |
| Grouped | 20.7 | 12.0 | 11.6 | 29.2 | 34.8 |
| Grouped, narrow | 21.9 | 13.0 | 13.1 | 29.7 | 36.1 |
| Grouped, apart | 24.3 | 14.3 | 13.5 | 34.3 | 36.1 |
| Qdx `OrderedMap` | 30.0 | 79.5 | 157.0 | 254.1 | 573.5 |
| Our `OrderedMap` in Rust | 37.7 | 98.9 | 239.5 | 401.6 | 722.6 |
| `BTreeMap` | 10.9 | 24.1 | 66.0 | 128.9 | 177.9 |
| Shared B-tree | 13.7 | 30.3 | 74.9 | 158.9 | 233.4 |

**Build and remove, number keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 19.1 | 24.3 | 24.8 | 42.7 | 76.8 |
| `HashMap` | 36.1 | 36.1 | 35.4 | 42.3 | 47.6 |
| `HashMap`, our hash | 29.0 | 16.0 | 16.0 | 22.7 | 29.4 |
| Go `map` | 23.6 | 44.2 | 46.9 | 45.2 | 53.4 |
| Chez hashtable | 20.2 | 22.3 | 24.7 | 47.2 | 90.4 |
| Our `Map` in Rust | 15.0 | 10.9 | 7.8 | 41.7 | 50.3 |
| Tagged | 15.6 | 11.4 | 8.5 | 41.4 | 47.9 |
| Grouped | 23.2 | 16.1 | 12.2 | 31.2 | 29.5 |
| Grouped, narrow | 30.1 | 17.0 | 13.2 | 26.1 | 32.7 |
| Grouped, apart | 27.5 | 19.3 | 14.0 | 29.3 | 38.2 |
| `BTreeMap` | 14.0 | 24.0 | 63.6 | 109.9 | 155.6 |

**Walk, number keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 3.0 | 1.4 | 1.9 | 2.3 | 2.4 |
| `HashMap` | 0.4 | 0.4 | 0.4 | 0.4 | 0.7 |
| `HashMap`, our hash | 0.4 | 0.4 | 0.4 | 0.4 | 0.7 |
| Go `map` | 6.0 | 5.7 | 5.6 | 6.4 | 6.1 |
| Chez hashtable | 6.1 | 1.9 | 1.4 | 1.4 | 3.9 |
| Our `Map` in Rust | 0.4 | 0.3 | 0.2 | 0.2 | 0.4 |
| Tagged | 0.4 | 0.2 | 0.2 | 0.2 | 0.4 |
| Grouped | 0.4 | 0.3 | 0.2 | 0.2 | 0.4 |
| Grouped, narrow | 0.4 | 0.2 | 0.2 | 0.3 | 0.4 |
| Grouped, apart | 0.3 | 0.1 | 0.1 | 0.1 | 0.2 |
| Qdx `OrderedMap` | 4.2 | 3.0 | 2.9 | 6.2 | 14.0 |
| Our `OrderedMap` in Rust | 1.1 | 1.1 | 1.1 | 1.6 | 6.0 |
| `BTreeMap` | 0.8 | 0.8 | 0.8 | 1.0 | 2.4 |
| Shared B-tree | 0.3 | 0.3 | 0.3 | 0.3 | 1.2 |

**Change a copy, number keys**

| | 8 | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Qdx `Map` | 11.7 | 32.9 | 126.8 | 3,092.4 | 100,288.0 |
| `HashMap` | 20.0 | 36.0 | 579.1 | 4,217.9 | 74,880.8 |
| `HashMap`, our hash | 13.8 | 27.2 | 566.0 | 4,236.3 | 74,252.1 |
| Go `map` | 204.6 | 298.4 | 2,970.6 | 24,786.1 | 211,755.0 |
| Chez hashtable | 99.4 | 720.8 | 7,194.0 | 77,147.9 | 2,923,526.0 |
| Our `Map` in Rust | 24.5 | 86.2 | 801.1 | 7,132.7 | 200,809.4 |
| Tagged | 23.7 | 86.4 | 806.5 | 7,090.7 | 199,359.6 |
| Grouped | 31.3 | 84.0 | 723.3 | 6,350.1 | 139,891.0 |
| Grouped, narrow | 33.8 | 86.1 | 670.6 | 5,974.1 | 157,219.1 |
| Grouped, apart | 43.0 | 57.2 | 573.0 | 39,941.7 | 120,294.4 |
| Qdx `OrderedMap` | 28.0 | 63.1 | 127.5 | 195.3 | 370.1 |
| Our `OrderedMap` in Rust | 33.2 | 70.4 | 182.8 | 290.9 | 491.1 |
| `BTreeMap` | 46.2 | 516.5 | 5,239.5 | 102,822.0 | 1,349,173.0 |
| Shared B-tree | 35.7 | 85.9 | 173.0 | 275.3 | 389.6 |

- **Go and Chez** find a number faster than our `Map` in qdx at most sizes, and the grouped design finds a number faster than either at every size.
- **Go finds a text key fastest in large maps,** 16.5 ns at 100,000 entries against 26.0 ns for the grouped design. It hashes text with the AES instructions of the processor, and has no second table between the hash and the key. `HashMap` with our hash function takes 19.6 ns. Chez hashes text much more slowly than the others.
- **Our `Map` in Rust finds a number 2.6 to 3.6 times as fast as in qdx** at up to 1,000 entries. Each entry in qdx is a block of its own until step 3 of `O1`, so every lookup follows one more pointer. How much of the difference that explains has not been measured.
- **Above 1,000 entries the algorithm falls behind as well,** since every bucket has to look at its entry. Grouping them is worth 2.6 times at 10,000 entries.
- **`HashMap` as Rust sets it up is no faster than our `Map`** at up to 1,000 number keys, because of its hash function.
- **Narrow numbers** make a lookup slower. Choosing the width takes more than the smaller table saves.
- **Hashes apart** make a walk about twice as fast and a lookup in a large map up to 13% faster. A map of 8 numbers takes 43% longer to build, for the one more table. At 10,000 and more, most of the slower building and a copy of 10,000 numbers that takes 6 times as long are `malloc` giving memory back to the system each time. With `MALLOC_MMAP_THRESHOLD_` and `MALLOC_TRIM_THRESHOLD_` set so high that it keeps the memory, building is within 8% at 1,000 to 100,000 entries and a copy is 20 to 27% cheaper at 8,000 to 100,000.
- **Building is faster than `HashMap` as Rust sets it up** at up to 10,000 entries, and slower than with our hash function. Rust's times include `free`, and those of qdx the region that gives the memory back.

## Notes

- Compares the default hash `Map[i64, i64]` (`std/collections/map`) against the persistent AVL tree `OrderedMap[i64, i64]` (`std/collections/ordered_map`).
- At 10,000 entries, `hash_insert` runs ~5× fewer instructions and uses ~3.4× less heap than `insert_in_order`.
- `hash_remove` starts from `hm.with_entry(n, 0)` so the loop receives a uniquely owned map and updates its buckets and slots in place.
