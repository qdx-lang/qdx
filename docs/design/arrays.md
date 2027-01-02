# Fixed-size value arrays and in-place updates (`A1`)

Status: draft of 24 November 2026. What `[1, 2, 3]` makes and when arrays are built were decided on 26 December 2026, and the rest is still open. Builds on multi-word value layout (`S2`, built) and motivates const generics + compile-time uniqueness analysis.

## Motivation

SHA-256 (`std/crypto/sha256`), BLAKE3 (`std/crypto/blake3`), future `M2` codecs (`gzip` sliding windows, Huffman tables, TLS/ChaCha20 state) and the grids of simulations all need small, fixed-size indexed buffers such as 16 `u32` words. Today a qdx author has only two choices:

1. **Name every word by hand** (as `std/crypto/sha256` does with the fields `w0` to `w15` of its `Window` record, or `std/crypto/blake3` packing `u32` pairs into `u64`).
2. **Use a `Vec[T]`,** which takes a heap block and checks an index against a length known only when the program runs.

Neither satisfies requirement 1 of `performance.md` (clean code is never slower than hand-flattened code).

## Requirements

In order of importance:

1. **Value semantics preserved.** Arrays are immutable values with structural `==`, `<`, `show`, `hash`, `encode` and `decode` via existing traits.
2. **Flat memory layout.** `[T; N]` occupies `N * size_of(T)` contiguous bytes with no per-element heap allocation and O(1) indexed reads (`a.at(i)`).
3. **Zero-copy update when unique.** Updating an element (`a.with_at(i, v)`) mutates in place whenever the compiler proves `a` is not read again after the update, costing one store instead of copying `N` elements.
4. **No runtime reference counting.** Uniqueness is proved statically at compile time (consistent with `performance.md`'s rejection of reference counting).

## What `[1, 2, 3]` makes

Decided on 26 December 2026. `[1, 2, 3]` always makes a fixed array, of type `[i64; 3]`, as it does in Rust. A `Vec` is always asked for, with `[1, 2, 3].to_vec()` or `empty_vec()`. The type a value is used as never turns one into the other.

- **No hidden heap use.** `ownership.md` keeps a value of a fixed size off the heap. A literal that made a `Vec` would allocate without the source saying so.
- **The length is known.** An index can be checked while compiling, and a walk over a table of constants can be written out. `std/crypto/sha256` needs that for its round constants.
- **Reading takes either.** A function that only reads takes a `&[T]`, which an array and a `Vec` both give, so few calls need a conversion.
- **What it costs.** Code that wants a `Vec` says `.to_vec()`, and the branches of an `if` cannot give arrays of different lengths.

Until arrays are built `[1, 2, 3]` goes on making a `List`. It then changes once, from `List` to an array, and never makes a `Vec` in between. The code moved to `Vec` already says `.to_vec()`, so it stays as it is.

## Language prerequisites

Three language/compiler features underpin `[T; N]` (two are already built):

1. **Multi-word value layout (`S2`, built):** Records, stack frames, calling conventions and monomorphized generics support values larger than 1 word (8 bytes).
2. **Static uniqueness / linear-use analysis (built for `Vec` in `compiler/ir/unique`):** An IR pass over ANF that marks in-place updates when a value has no subsequent reads on any control-flow path and does not escape to an outer scope. It needs extending to fixed-size array `with_at`, falling back to copying `N * size_of(T)` bytes when uniqueness cannot be proved.
3. **Const generic length parameters (not yet built):** A type such as `[T; N]` requires integer constants `N` as type parameters, checked at compile time and specialized during monomorphization alongside type parameters.

## Open questions (to decide before implementation)

1. **Stack vs heap threshold:** Small arrays (e.g. `[u32; 16]` = 64 B) live inline on the stack or in records. Should very large arrays (e.g. `[u8; 32768]` for `gzip`) also live inline or be heap-allocated?
2. **Interaction with `P10`:** Fixed `N` makes `i & (N - 1)` provably in-bounds for power-of-two `N` (such as SHA-256's `w[i & 15]`), eliminating bounds checks with zero runtime cost.

## Order of work

Changed on 2 January 2027. Arrays waited for the representation of `O1`, so that their storage would not be written twice. They are now stored only by the new middle form (`mir.md`, `lir.md`) and never by the `ir` of today, which keeps no record of more than two words inline. The types and the trees are made with room for them while they are rewritten (`packages.md`).

1. **Built (`a5961b3`).** Land multi-word value layout (`compiler/qdx/src/check/checked/layout.qdx`).
2. The table of types has arrays, and a number can be an argument of a type. `qdx_thir` has an array of written items and one value repeated. No program can write one yet.
3. After `qdx_thir`, the parser and the checker learn `[T; N]` and numbers as type parameters. It stays off until step 4.
4. Storage and access in `qdx_mir`, `qdx_lir` and the new code generator, with `at`, `with_at`, `len` and derived traits (`Equal`, `Order`, `Show`, `Hash`, `Encode`, `Decode`), and `with_at` in place when nothing reads the array after it. Measured on `sha256` and `gzip`.
5. Make `[1, 2, 3]` an array. `List` is then gone (step 3 of `library.md`).
