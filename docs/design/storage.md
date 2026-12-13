# Compact storage (`S3`)

Status: steps 1 to 3 built on 13 December 2026, step 4 open. Packed `vec` items, the new unions and packed fields are documented in `docs/content/internals/generated-code.md`, and "today" below means before step 1. The owner asked for this before the floating-point types (`floats.md`), so that `f16`, `bf16` and `f32` take the space their names promise from the start.

## Problem

Every value takes one 64-bit word in memory, whatever its type, except the SIMD vectors. Measured on 13 December 2026 with `heap_size()`, for 4,096 distinct items:

| Type | Bytes per item today | With this design |
| --- | --- | --- |
| `vec[u8]` | 8 | 1 |
| `vec` of a union whose cases have no fields | 8 | 1 |
| `vec` of a record of three `u8` and a `bool` | 40 | 16, or 4 with step 4 |
| `vec` of a record of `u8`, `i64`, `u8` | 32 | 24, or 16 with step 4 |
| `vec` of a union whose one case with fields holds a `u8` | 24 | 16 |
| `list[u8]` | 24 | 16 |
| `list[i64]` | 24 | 16 |

Two causes are behind it:

1. **Small values are stored as whole words.** A `u8` uses 8 bytes in a `vec`, a record or a list.
2. **Every union value is a block that starts with its case number.** Each item of a list spends a word on saying that it is not the end, and a union with no fields at all, such as `red()`, `green()` and `blue()`, is the address of a word that holds the number, so a `match` reads memory to learn it.

## Requirements

In order of importance:

1. **Nothing a program calculates changes.** Only `heap_size()` and region profiles show a difference.
2. **A type takes its own size.** One byte for `u8`, `i8` and `bool`, two for `u16`, `i16`, `f16` and `bf16`, four for `u32`, `i32` and `f32`, eight for the rest, and sixteen for `f128`.
3. **No slower.** Each step is measured with `qdx bench` and the compiler's own build, and one that does not pay is dropped.
4. **One place decides.** `compiler/check/checked/layout.qdx` already gives every type a size and an alignment and every field an offset. Today it answers one word for everything but vectors, and the rest of the compiler asks it or assumes a word.

## Design

### Registers stay as they are

In a register or a frame slot, a value keeps its 64-bit form, extended with zeros or with its sign. Only the heap and the constants in the executable change. A load widens the value and a store writes its low bytes. Both are one instruction, as they are today, so arithmetic does not change.

### `vec`

The items are packed at the size of their type. The processor can multiply an index by 1, 2, 4 or 8 inside the load itself, so `at` stays one load. A block is rounded up to a whole word, and the room that leaves counts as capacity, so a `vec[u8]` starts with room for 8 items.

A `vec[u32]` then has the layout a `u32x8` is loaded from, so SIMD code can read a `vec` directly instead of going through `bytes`.

### Records

Fields are placed from the largest to the smallest. That leaves no gaps between them, and the block is rounded up to a whole word. The order in memory is the compiler's own business: building, matching, showing, comparing and encoding all follow the declaration as before.

### Unions

- **A case without fields is its number, kept in the word itself.** Nothing is allocated and a `match` reads no memory. The numbers are far below any heap address, so a word that holds one is never mistaken for a block, and a region passes it through unchanged, as it does any address outside itself.
- **A union with no fields in any case is stored like a small number,** in one byte up to 256 cases.
- **A single case with fields needs no case number.** `nil()` is the number 0 and `cons` is an address, so a list item is its value and the next item. The same goes for `maybe`, where `found` is a block with only its value.
- **With several such cases,** the block starts with the case number in one byte, and small fields fill the rest of that first word.

### Records inside a `vec`

Today a `vec` of records holds addresses, with a block for each record. Holding the records themselves would save the address and keep them side by side in memory. It is the only part with a cost: code that needs a whole record out of the `vec` has to build a block for it, where today it gets the address for free. Reading single fields, which is the common case, needs no block.

This is the first half of `P14` in `performance.md`. The second half, one `vec` for each field and automatic SIMD, stays there.

## What has to follow

- **The copy and scan routines of regions.** They walk fields at their offsets, skip words that hold a case number, and learn a union's size from the new form. The forwarding address is written over a block's first word, so no block may be smaller than a word.
- **Constants** in the executable, which are laid out like heap blocks.
- **The unboxing passes** in `compiler/ir`, where they count fields as words.
- **Code that assumes 8 bytes.** 28 files in `compiler/codegen` name the word size, and each has to be read.
- **Tests and examples that print memory use,** such as the region profile in `docs/content/tools/commands.md`.

Worlds and their components, the captured values of closures, and frame slots keep whole words for now. `bytes` is already packed.

## Risks

- **Reading back a wider value than was written.** When a program stores four bytes one at a time and then loads them as one word, the processor waits for the stores to finish. Copying a record just after it was made can do this, so the copy routine is the place to measure. Step 3 measured it, and writing the small fields of a new record as whole words made no difference. What was slow was `rep movsb` on blocks under 32 bytes, whatever their fields, so regions now copy small blocks a word at a time.
- **An extra instruction.** `add rax, [field]` works for a whole word, while a small field has to be loaded first. Tight loops over small fields may grow by one instruction.
- **A mistake here corrupts memory** instead of failing a check. Each step therefore gets a test program that fills every shape of record and union with known values, takes it through regions and `vec`s, and compares the result, with the shapes generated and not chosen by hand.

## Expected gain

The compiler keeps most of its data in lists and unions, so step 2 should matter most. In a C program with the same two list layouts, summing 10 million items took 1.21 ns an item without the case word and 1.49 ns with it, on a Core i7-14650HX. With 1,000 items, which fit in the cache, there was no difference. What the compiler itself saves is recorded with each step below.

## Order of work

1. **Packed `vec` items** for integers and `bool`. Built on 13 December 2026. Pushing 4 million `u8` items went from 64 MB to 8 MB with 40% fewer instructions, and reading them kept its count. The compiler building itself kept its time and its peak of 555 MiB.
2. **Unions:** cases without fields as numbers, and no case number where one case has fields. Built on 13 December 2026. The compiler building itself went from a peak of 555 MiB to 539 MiB with the first half and 473 MiB with both, and takes about 5% less time.
3. **Record fields** at their own size, and the one-byte case number. Built on 13 December 2026. A record of three `u8` and a `bool` takes 8 bytes in place of 32. The compiler building the same source takes the same time and 0.8% less memory, since few of its records hold several small fields. Keeping a 16-byte record out of a region takes 67% less time, because of the new way to copy small blocks.
4. **Records inside a `vec`,** after measuring how often the compiler and the benchmarks take a whole record out.

`floats.md` needs steps 1 and 3, so `f32` is packed from its first day. Each step is its own set of commits, with the full suite run, the memory and time of the compiler's own build compared, and the compiler reseeded at the end.

## Open questions

1. Whether `vec[bool]` should use one bit an item. It would be 8 times smaller again, but changing an item means reading its neighbours, so this design uses a byte.
2. Whether worlds should store components packed, which belongs with the question of moving worlds into `engine/`.
