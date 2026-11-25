# First-class SIMD vectors (`u32x8`) and multi-word values (`S2`)

Status: started 25 November 2026 (step 1 — `size_of`, `align_of` and `block_layout` — built at `a5961b3`). Targets `x1` (`x86-64-v3`, which guarantees AVX2 and 16 256-bit `ymm0..ymm15` registers). Also lays the multi-word value foundation needed by fixed-size value arrays (`arrays.md`).

## Requirements

In order of importance:

1. **First-class 256-bit value type.** `u32x8` (and later `u64x4`, `i32x8`, `u8x32`) behaves like any other value type: passed as parameters, returned from functions, stored in records, unions and lists, and usable with generics (`list[u32x8]`, `maybe[u32x8]`).
2. **Zero boxing in hot loops.** Operations on `u32x8` live directly in `ymm0..ymm15` registers and emit single AVX2 instructions (`vpaddd`, `vpxor`, `vpsrld`, `vpslld`, `vmovdqu`, `vpshufb`, `vperm2i128`).
3. **General machine primitives, library algorithms.** The compiler knows only general vector types and AVX2 machine operations, never BLAKE3, SHA-256 or ChaCha20.
4. **No regression on scalar code.** Programs that use no vector types keep the exact same 1-word register allocation, stack layout and instruction counts.
5. **Deterministic and portable across `x1`.** Every instruction belongs to `x86-64-v3` (AVX2 + BMI2). No AVX-512 or SHA-NI instructions are assumed.

## Breaking the "every value is 1 word" invariant

Today the backend assumes every value occupies 1 word (8 bytes) in a GPR, frame slot, record field or list cell (`docs/content/internals.md`). Making `u32x8` a **first-class 256-bit value type** generalizes value layout across the compiler:

- **Type layout (`size_of` and `align_of`):**
  - Scalar types (`i64`, `u32`, `bool`, pointers to `bytes`/records/unions/closures): size = 8 B, align = 8 B, register class = `gpr`.
  - `u32x8`: size = 32 B, align = 32 B, register class = `ymm`.
  - Records and union cases compute field byte offsets using each field's size and alignment (sorted or padded to preserve alignment), instead of `index * 8`.
- **Generic monomorphization:**
  - Because qdx already monomorphizes every generic function and type (`list[u32x8]`, `maybe[u32x8]`), each specialized copy knows the exact size, alignment and register class of its type arguments — no runtime type descriptors or uniform-word boxing are needed!
- **Region copying and scanning:**
  - `compiler/codegen/regions.qdx` copies blocks using byte sizes derived from `size_of` and skips scanning non-pointer multi-word fields (`u32x8` holds no pointers).

## Register allocation and ABI

- **Two register classes in linear scan (`compiler/codegen/emit.qdx`):**
  - `gpr`: existing 10 value registers (`rbx`, `rsi`, `rdi`, `r8..r12`, `rcx`, `rdx`) + `rax` accumulator.
  - `ymm`: `ymm0..ymm15` (16 registers = 512 bytes of register file; `ymm15` or `ymm0` as scratch when needed).
- **Calling convention:**
  - Up to 8 `ymm` arguments passed in `ymm0..ymm7`; return value of `u32x8` (or a record of up to 8 `u32x8` fields under `P7`) returned in `ymm0..ymm7`.
  - Remaining vector arguments passed on a 32-byte-aligned stack region.
- **Stack alignment:**
  - Functions that spill `ymm` values align `rsp` / frame slots to 32 bytes (`and rsp, -32` in prologue, saving old `rbp`, using `vmovdqa` for spills and `vmovdqu` for unaligned `bytes` loads).
  - Functions with no `ymm` values keep their existing 8/16-byte frame with zero extra instructions.

## Primitives

Minimal AVX2 primitive set on `u32x8`:

- **Construction & memory:**
  - `u32x8_splat(v: u32) -> u32x8` (`vpbroadcastd`)
  - `u32x8_le_at(self: bytes, offset: i64) -> u32x8` (bounds-checked `vmovdqu`)
  - `u32x8_from(a0..a7: u32) -> u32x8`, `u32x8_lane(self: u32x8, index: i64) -> u32`
- **Arithmetic & bitwise:**
  - `+`, `-`, `&`, `|`, `^`, `~` (`vpaddd`, `vpsubd`, `vpand`, `vpor`, `vpxor`, `vpandn`)
  - `shift_left(n)`, `shift_right(n)` (`vpslld`, `vpsrld`)
  - `rotate_right(n)` (special-cased to `vpshufb` for 8 and 16 bits — the exact BLAKE3 rotations! — and `vpsrld` + `vpslld` + `vpor` otherwise)
- **Lane shuffles / transpose:**
  - `unpack_lo32`, `unpack_hi32`, `unpack_lo64`, `unpack_hi64`, `permute_128` (`vpunpckldq`, `vpunpckhdq`, `vpunpcklqdq`, `vpunpckhqdq`, `vperm2i128`) — sufficient for 8×8 `u32` matrix transpose needed by 8-way BLAKE3 and 4-way/8-way SHA-256.

## Expected impact

- **BLAKE3 (`std/crypto/blake3`):** 8-way parallel chunk compression keeps all 16 state vectors (`v0..v15`) in `ymm0..ymm15` with zero spills; targets **1.5–2.5 GiB/s** on one core (up from 750 MiB/s scalar), and **10+ GiB/s** combined with `P11`.
- **SHA-256 (`std/crypto/sha256`):** Vectorized message schedule (`w[16..63]`) targets **550–650 MiB/s** on one core.
- **Future `M2` (ChaCha20-Poly1305) and `engine` physics:** Directly reuse `u32x8` primitives.

## Rejected

- **Heap-boxed `u32x8` with `P7` unboxing only inside functions.** Keeps the 1-word invariant, but forces heap allocations whenever vectors live in records, unions, lists or cross non-inlined function boundaries, and does not lay the multi-word foundation needed for fixed-size value arrays (`arrays.md`).
- **Auto-vectorization pass in the IR.** Fragile, hard to predict for agents, and requires loop dependence analysis that does not fit recursive functions.

## Order of work

1. **Built (`a5961b3`).** Generalize `size_of`, `align_of` and field byte offsets in `compiler/checked/layout.qdx`, `compiler/ir/trmc.qdx` and `compiler/codegen/` (`regions.qdx`, `emit.qdx`, `direct.qdx`), keeping 8-byte scalar layout bit-identical and verified `1.000` on all benchmarks.
2. Add `ymm` register class, 32-byte aligned spills and `ymm0..ymm7` calling convention to `compiler/codegen/`.
3. Add `u32x8` type and AVX2 machine ops to `compiler/ast`, `compiler/builtins`, `compiler/check`, `compiler/ir` and `compiler/codegen`.
4. Write 8-way AVX2 chunk compression in `std/crypto/blake3` (verified against all official vectors and benchmarked in `docs/bench/blake3-scaling.md`).
