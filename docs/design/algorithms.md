# Newer algorithms for `std` (`S6`)

Status: decided on 26 December 2026 from measurements. Numbers as text and finding a text are built, with their measurements in `docs/bench/strings.md`. The rest is below.

## Why qdx can take them

- **A key is a function, not a comparison.** `sort_by` sees that a key is a whole number. The sorts of C and Rust take any comparison and often cannot.
- **Every machine has AVX2 and BMI2,** so no program carries a second version for older ones.
- **No program depends on how a hash or a sort works inside,** since nothing is released yet.

## How they were measured

All times are from an Intel Core i7-14650HX (WSL2), with one thread on one core. The methods were written in Rust 1.99.1 at `opt-level=3`, and the code of the authors was run where it exists. Rows marked "in qdx" are the same method written in qdx, in a copy of `std`. A claim from a paper counts only after it was seen here.

## Taken

The order in which they are built is further down.

### 1. Checking UTF-8

The method of Keiser and Lemire (2020) looks up three small tables for each byte, 32 bytes at a time, and has no branch for the kind of character.

| GB/s | Today | New | `std` of Rust |
| --- | ---: | ---: | ---: |
| Source, nearly all ASCII | 63 | 75 | 57 |
| One accent in 25 letters | 1.6 | 20 | 4.7 |
| Greek | 0.7 | 20 | 2.7 |
| Chinese | 1.0 | 20 | 2.5 |
| Emoji | 1.4 | 20 | 3.8 |

It agreed with Rust on 3 million texts, most of them damaged. It was measured only in Rust. `shuffle_bytes` does the lookups in qdx. The Rust version also uses `alignr` and a subtraction that stops at 0, which qdx does not have. Reading the text again from 1, 2 and 3 bytes earlier and `cmpgt` may do the same, which is tried first. When a text is wrong, today's way finds the place.

### 2. The hash of `Map`

Multiplying two words to 128 bits and folding the halves together, as rapidhash and foldhash do. It needs only `mul_high` and works in a `const fn`.

| ns to find a key in the `Map` of `collections.md` | 100 | 900 | 13,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: |
| Number, today's hash | 2.0 | 2.0 | 2.6 | 3.9 |
| Number, folded twice | 1.7 | 1.7 | 2.3 | 3.5 |
| Text, today's hash | 6.8 | 8.1 | 13.7 | 23.4 |
| Text, folded twice | 4.6 | 5.9 | 9.5 | 17.9 |

- **Folded twice, not once.** Once is faster still, and is what the "fast" forms of those libraries do. Keys such as `i * 64` then crowd together, and one bit of the key can leave a bit of the hash unchanged every time. Folded twice looked random on all 16 kinds of keys tried.
- **Today's hash gives some different texts the same 64 bits,** among them texts that repeat one letter. That is a fault whatever the speed.
- **AES instructions** were not faster than folding for keys up to 64 bytes when each hash waits for the last, and x86-64-v3 does not promise them.

### 3. Sorting

| ns for each of 1,000,000 | Today's method | New | `std` of Rust |
| --- | ---: | ---: | ---: |
| Random numbers | 19.4 | 14.0 | 17.5 |
| Random records of 16 bytes | 28.2 | 23.8 | 25.9 |
| Numbers, the last tenth out of order | 12.9 | 3.6 | 3.9 |
| Records, the last tenth out of order | 21.7 | 5.4 | 5.2 |

1. **Find what is sorted already.** A stretch that rises or falls is kept, what lies between is sorted, and the stretches are merged in the order of Powersort.
2. **A stretch counts from 1/16 of the length.** Rust counts from the square root, and then 10,000 numbers of which 1% moved take 13.1 ns each, more than twice what today's method takes. With 1/16 they take 5.1 ns. Lists of 1,000,000 records made of 50 sorted ones lose by it, at 31 ns against 21 ns.
3. **Ends of up to 32 items are sorted by merging** from both sides without a branch, in place of insertion.
4. **Plain numbers are split with vectors,** four at a time. For records sorted by a number this gained nothing and is not done.

At 1,000 numbers of which 1% moved, this takes about 6 ns where today's method takes 4 ns. It is measured again when it is built.

### 4. `BinaryHeap` with four children

One take and one put with the size kept, in ns.

| | 16 | 1,000 | 100,000 | 1,000,000 |
| --- | ---: | ---: | ---: | ---: |
| `BinaryHeap` of Rust, by key | 8.4 | 18.4 | 60.6 | 177.4 |
| Four children | 7.4 | 16.5 | 35.3 | 94.2 |
| SimdQuickHeap | 10.6 | 26.6 | 32.0 | 40.4 |

Four children work for every key that has an `Order`. SimdQuickHeap (2026) takes only whole numbers and is slower up to about 10,000 items.

### 5. `OrderedMap` with whole numbers as keys

Comparing all keys of a node at once, in the shared B-tree of `collections.md`.

| ns to find a key | 100 | 1,000 | 10,000 | 100,000 | 1,000,000 |
| --- | ---: | ---: | ---: | ---: | ---: |
| One key at a time | 3.3 | 5.5 | 40.0 | 65.0 | 172.2 |
| All at once | 3.5 | 5.9 | 11.9 | 24.5 | 57.3 |
| `BTreeMap` of Rust | 5.0 | 14.0 | 48.2 | 72.2 | 195.6 |
| `brie-tree`, not shared | 2.4 | 3.7 | 6.4 | 11.0 | 35.9 |

## Not taken

| What | Why |
| --- | --- |
| MultiTable (September 2026) | Its paper measures twice the speed of Rust's table on an Apple M2. Here its own code finds a key 3 to 18% faster at the same memory. A missing key is up to 2.5 times faster in the middle sizes and slower in the smallest table, and it cannot grow yet. Under a map that keeps its order it found keys more slowly than groups. |
| Elastic and funnel hashing (2025) | A missing key is found out quickly, but a key that is there takes 2 to 8 times as long as in Rust's table. |
| SotSort (November 2026) | The fastest stable sort of 1,000 or more random numbers here, by 3 to 7% over ours. Records by a number are slower than in Rust. |
| Laminar (2026) | It does not keep equal items in order, which `sort` promises. |
| Whole numbers to text with AVX-512 (2026) | x86-64-v3 has no AVX-512. |

## Order of work

1. **The hash** (2) goes with `Map` in groups and **the heap** (4) with `BinaryHeap`, both before `O1`.
2. **UTF-8** (1) can come at any time before `O1`, once it is known whether it needs new vector operations.
3. **Sorting** (3) waits for step 3 of `O1`. Records then lie side by side in a `Vec`, which changes what moving an item costs, so the sort would have to be tuned twice. Nearly all of it is changing items in place, which `O1` writes in a new way.
4. **The ordered map** (5) waits for `Rc[T]` of `O1`.

Each is checked against what it replaces on random input before that is taken out.

## What JSON gains

`bench/json` writes and reads records with one `f64` each, and more than half of that time went into the exact method for floats, until numbers were scaled by a table. The rows are 1,000 records, in qdx.

| ms | Before | With numbers scaled by a table |
| --- | ---: | ---: |
| Write records | 1.5 | 0.6 |
| Read text into records | 1.9 | 0.8 |
| Read text into a `Json` | 0.6 | 0.5 |

What is left is spread over many functions, and no newer algorithm takes away most of it.

- **Records go through a `Json` both ways,** so every object fills a `Map` that is read once. Writing from a record to text and reading from text to a record would leave that out. It is a change of `std/encoding/json/derive` and has not been measured.
- **Finding marks 64 bytes at a time,** as simdjson does, would help with `plain_end` and `after_space`. These are about a sixth of the instructions of reading into a `Json`, so it comes after the first.

## Sources

- Cox, "Floating-Point Printing and Parsing Can Be Simple And Fast", 2026. <https://research.swtch.com/fp>, with its proof at <https://research.swtch.com/fp-proof>
- Keiser and Lemire, "Validating UTF-8 In Less Than One Instruction Per Byte", 2020. <https://arxiv.org/abs/2010.03090>
- rapidhash. <https://github.com/Nicoshev/rapidhash>, and foldhash. <https://github.com/orlp/foldhash>
- driftsort. <https://github.com/Voultapher/sort-research-rs/blob/main/writeup/driftsort_introduction/text.md>
- Sotomayor, "SotSort", 2026. <https://arxiv.org/abs/2611.24786>
- Petkus, "MultiTable", 2026. <https://arxiv.org/abs/2609.39233>
- Farach-Colton, Krapivin and Kuszmaul, "Optimal Bounds for Open Addressing Without Reordering", 2025. <https://arxiv.org/abs/2501.02305>
- Breitling, Groot Koerkamp and Williams, "SimdQuickHeap", 2026. <https://doi.org/10.4230/LIPIcs.ESA.2026.16>
- brie-tree. <https://github.com/Amanieu/brie-tree>
