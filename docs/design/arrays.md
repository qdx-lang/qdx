# Fixed-size value arrays and in-place updates (`A1`)

Status: draft proposal, 24 November 2026. Not yet approved or scheduled. Builds on multi-word value layout (`S2`, built) and motivates const generics + compile-time uniqueness analysis.

## Motivation

SHA-256 (`std/crypto/sha256`), BLAKE3 (`std/crypto/blake3`), future `M2` codecs (`gzip` sliding windows, Huffman tables, TLS/ChaCha20 state) and `engine` grids all need small, fixed-size indexed buffers such as 16 `u32` words. Today a qdx author has only two choices:

1. **Flatten by hand into 16–25 function parameters** (as `std/crypto/sha256` does with `w0..w15`, copying 14 stack slots every round, or `std/crypto/blake3` packing `u32` pairs into `u64`).
2. **Use `list[T]`** (heap-allocated linked list with O(n) indexing, ~11× more instructions and ~12.5× slower wall-clock in `sha256_lists`).

Neither satisfies requirement 1 of `performance.md` (clean code is never slower than hand-flattened code).

## Requirements

In order of importance:

1. **Value semantics preserved.** Arrays are immutable values with structural `==`, `<`, `show`, `hash`, `encode` and `decode` via existing traits.
2. **Flat memory layout.** `[T; N]` occupies `N * size_of(T)` contiguous bytes with no per-element heap allocation and $O(1)$ indexed reads (`a.at(i)`).
3. **Zero-copy update when unique.** Updating an element (`a.with_at(i, v)`) mutates in place whenever the compiler proves `a` is not read again after the update, costing one store instead of copying `N` elements.
4. **No runtime reference counting.** Uniqueness is proved statically at compile time (consistent with `performance.md`'s rejection of reference counting).

## Language prerequisites

Three language/compiler features underpin `[T; N]` (two are already built):

1. **Multi-word value layout (`S2`, built):** Records, stack frames, calling conventions and monomorphized generics support values larger than 1 word (8 bytes).
2. **Static uniqueness / linear-use analysis (built for `vec` in `compiler/ir/unique.qdx`):** An IR pass over ANF that marks in-place updates when a value has no subsequent reads on any control-flow path and does not escape to an outer scope; needs extending to fixed-size array `with_at` (falling back to copying `N * size_of(T)` bytes when uniqueness cannot be proved).
3. **Const generic length parameters (not yet built):** A type such as `array[T, N]` (or `[T; N]`) requires integer constants `N` as type parameters, checked at compile time and specialized during monomorphization alongside type parameters.

## Open questions (to decide before implementation)

1. **Syntax:** `[u32; 16]` (Rust-style, familiar to coding agents) vs `array[u32, 16]` (uniform with `list[T]` and `map[K, V]`).
2. **Stack vs heap threshold:** Small arrays (e.g. `[u32; 16]` = 64 B) live inline on the stack/in records; should very large arrays (e.g. `[u8; 32768]` for `gzip`) also live inline or be heap-allocated?
3. **Interaction with `P10`:** Fixed `N` makes `i & (N - 1)` provably in-bounds for power-of-two `N` (such as SHA-256's `w[i & 15]`), eliminating bounds checks with zero runtime cost.

## Order of work (when approved)

1. **Built (`a5961b3`).** Land multi-word value layout (`compiler/check/checked/layout.qdx`).
2. Add const integer parameters to `compiler/source`, `compiler/parse` and `compiler/check`.
3. Add `[T; N]` / `array[T, N]` with `at`, `with_at`, `len` and derived traits (`equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded`).
4. Extend static uniqueness in `compiler/ir/unique.qdx` to lower array `with_at` in place, and measure on `sha256` and `gzip`.
