# Records inside a `vec` (`S3`)

Status: 13 December 2026. The rest of compact storage is built: `vec` items and fields take the size of their type, and a union spends memory on its case number only where it needs one. `docs/content/internals/generated-code.md` documents it. This step is open and has to be measured first. On 18 December 2026 it was folded into step 3 of `O1` (`ownership.md`), which makes small records inline values and stores them in a `vec` themselves. Large records stay heap blocks, so the problem below remains only for them. Building this step apart from `O1` would do the work twice.

## Problem

A `vec` of records holds addresses, with a block for each record. Holding the records themselves would save the address and keep them side by side in memory.

| Type | Bytes per item today | With this design |
| --- | --- | --- |
| `vec` of a record of three `u8` and a `bool` | 16 | 4 |
| `vec` of a record of `u8`, `i64`, `u8` | 24 | 16 |

It has a cost that the built steps did not have. Code that needs a whole record out of the `vec` has to build a block for it, where today it gets the address for free. Reading single fields, which is the common case, needs no block.

This is the first half of `P14` in `performance.md`. The second half, one `vec` for each field and automatic SIMD, stays there.

## Requirements

1. **Nothing a program calculates changes.** Only `heap_size()` and region profiles show a difference.
2. **No slower.** The step is measured with `qdx bench` and the compiler's own build, and dropped if it does not pay.
3. **One place decides.** `compiler/check/checked/layout.qdx` gives every type its size and every field its offset, and the rest of the compiler asks it.

## What has to follow

- **The copy and scan routines of regions,** which would walk the fields of each item where they now follow one address.
- **Reading, replacing and pushing an item,** in place and not.
- **The unboxing passes** in `compiler/ir`, so that reading one field of an item builds no block.

A mistake here corrupts memory instead of failing a check. The step therefore extends the generated test that fills every shape of record and union with known values, takes it through regions and `vec`s, and compares the result.

## Order of work

1. Count how often the compiler and the benchmarks take a whole record out of a `vec`, and how often they read single fields.
2. Build it if the counts support it, as its own set of commits, with the memory and time of the compiler's own build compared and the compiler reseeded at the end.

## Open questions

1. Whether `vec[bool]` should use one bit an item. It would be 8 times smaller again, but changing an item means reading its neighbours, so an item takes a byte today.
2. Whether worlds should store components packed, which belongs with the question of moving worlds into `engine/`.
