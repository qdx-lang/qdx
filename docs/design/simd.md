# First-class 256-bit SIMD vector family (`S2`) and multi-word values

Status: core built 25 November 2026 (`layout.qdx` at `a5961b3`, 8-type 256-bit family + VEX encoder + `ymm` register allocation/ABI at `677c81b`, `core/simd.qdx`, `u8x32` `bytes.contains`/`index_of_byte`, and 8-way AVX2 BLAKE3 at **2.03 GiB/s** / `6.29 insn/B` / `112 B` heap). Remaining follow-up: multi-word `ymm` fields stored inline in heap records, unions, lists and `vec[T]` (also serving `arrays.md`), plus deferred 128-bit vectors and float vectors awaiting deterministic scalar floats.

## Requirements

In order of importance:

1. **Full 256-bit integer vector family via one type constructor.** Mirroring `t_int(kind: int_kind)`, the compiler adds a single `t_simd(elem: int_kind)` type covering all eight 256-bit integer vector types: `u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`. Every vector type is a first-class 32-byte value: passed as parameters, returned from functions, stored in records, unions, lists and `vec[T]`, and usable with generics (`list[u32x8]`, `vec[u8x32]`, `maybe[i32x8]`).
2. **Zero boxing in hot loops.** Vector values live directly in `ymm0..ymm15` registers and emit single AVX2 instructions (`vpadd*`, `vpsub*`, `vpand`, `vpor`, `vpxor`, `vpandn`, `vpsll*`, `vpsrl*`, `vpsra*`, `vpmull*`, `vpcmpeq*`, `vpcmpgt*`, `vpmovmskb`, `vmovdqu`, `vpshufb`, `vpunpck*`, `vperm2i128`).
3. **General machine primitives, library algorithms.** The compiler knows only general vector types and AVX2 machine operations, never BLAKE3, SHA-256, ChaCha20 or byte-search routines.
4. **No regression on scalar code.** Programs that use no vector types keep the exact same 1-word register allocation, stack layout and instruction counts.
5. **Deterministic and portable across `x1`.** Every instruction belongs to `x86-64-v3` (AVX2 + BMI2). No AVX-512 or SHA-NI instructions are assumed.

## Breaking the "every value is 1 word" invariant

Today the backend assumes every value occupies 1 word (8 bytes) in a GPR, frame slot, record field or list cell (`docs/content/internals.md`). Making `t_simd(elem)` a **first-class 256-bit value type** generalizes value layout across the compiler:

- **Type layout (`size_of` and `align_of`):**
  - Scalar types (`i64`, `u32`, `bool`, pointers to `bytes`/`vec`/records/unions/closures): size = 8 B, align = 8 B, register class = `gpr`.
  - Every `t_simd(elem)` (`u8x32`..`i64x4`): size = 32 B, align = 32 B, register class = `ymm`.
  - Records, union cases, closures and `vec[T]` compute field/element byte offsets using `compiler/checked/layout.qdx` (`size_of`, `align_of`, `block_layout`), preserving 32-byte alignment automatically.
- **Generic monomorphization:**
  - Because qdx already monomorphizes every generic function and type (`list[u32x8]`, `vec[u8x32]`, `maybe[i32x8]`), each specialized copy knows the exact size, alignment and register class of its type arguments — no runtime type descriptors or uniform-word boxing are needed.
- **Region copying and scanning:**
  - `compiler/codegen/regions.qdx` copies blocks using byte sizes derived from `size_of` and skips scanning non-pointer multi-word fields (`t_simd` holds no pointers).

## Register allocation and ABI

- **Two register classes in linear scan (`compiler/codegen/emit.qdx`):**
  - `gpr`: existing 10 value registers (`rbx`, `rsi`, `rdi`, `r8..r12`, `rcx`, `rdx`) + `rax` accumulator.
  - `ymm`: `ymm0..ymm15` (16 registers = 512 bytes of register file; `ymm0` as accumulator/scratch when needed, leaving `ymm1..ymm15` or full 16-register direct emission for hot loops).
- **Calling convention:**
  - Up to 8 `ymm` arguments passed in `ymm0..ymm7`; return value of `t_simd` (or a record of up to 8 `ymm` fields under `P7`) returned in `ymm0..ymm7`.
  - Remaining vector arguments passed on a 32-byte-aligned stack region.
- **Stack alignment:**
  - Functions that spill `ymm` values align `rsp` / frame slots to 32 bytes (`and rsp, -32` in prologue, saving old `rbp`, using `vmovdqa` for spills and `vmovdqu` for unaligned `bytes` loads).
  - Functions with no `ymm` values keep their existing 8/16-byte frame with zero extra instructions.

## Primitives

General AVX2 primitive set across the 8-type family:

- **Construction, memory & zero-cost casts:**
  - `splat` (`u8x32_splat`, ..., `i64x4_splat`): `vpbroadcastb/w/d/q` from scalar element.
  - `le_at` (bounds-checked unaligned 32-byte load from `bytes` at `offset`): `vmovdqu`.
  - `to_bytes` / `store` (32-byte little-endian serialization into `bytes`): `vmovdqu`.
  - `lane(self, index: i64)` (bounds-checked lane extract): `vpextrb/w/d/q` + `vextracti128` for upper 128-bit half.
  - `bitcast` between any two 256-bit vector types (e.g. `u32x8` ↔ `u8x32` ↔ `u64x4`): zero instructions (same `ymm` register).
- **Arithmetic & bitwise (all 8 types):**
  - `+`, `-` (`vpaddb/w/d/q`, `vpsubb/w/d/q`, wrapping lane-wise).
  - `&`, `|`, `^`, `~` (`vpand`, `vpor`, `vpxor`, `vpandn`).
  - `mul` (`vpmullw` on 16-bit, `vpmulld` on 32-bit; AVX2 has no single-instruction 8-bit or 64-bit lane multiply).
- **Shifts & rotates:**
  - `shift_left(n)`, `shift_right(n)` (`vpsllw/d/q`, `vpsrlw/d/q`, `vpsraw/d`; logical on unsigned, arithmetic on signed where AVX2 supports it, with 8-bit and `i64x4` either synthesized cleanly or restricted to native widths).
  - `rotate_right(n)` on 32-bit and 64-bit lanes (special-cased to `vpshufb` for 8-bit and 16-bit rotations on `u32x8` — the exact BLAKE3 rotations — and `vpsrl` + `vpsll` + `vpor` otherwise).
- **Comparisons & bitmasks:**
  - `cmpeq` (`vpcmpeqb/w/d/q`, producing an all-1s/all-0s lane mask).
  - `cmpgt` (`vpcmpgtb/w/d/q` on signed lanes; sign-bit flip + `vpcmpgt*` on unsigned lanes).
  - `movemask` (`vpmovmskb` returning a `u32` 32-bit mask of each byte's top bit — enables 32-byte-per-iteration `bytes` search, lexer scanning and branchless filtering).
- **Lane shuffles & transpose:**
  - `shuffle_bytes` (`vpshufb` in-lane 16-byte lookup/shuffle).
  - `unpack_lo32`, `unpack_hi32`, `unpack_lo64`, `unpack_hi64`, `permute_128` (`vpunpckldq`, `vpunpckhdq`, `vpunpcklqdq`, `vpunpckhqdq`, `vperm2i128`) — sufficient for 8×8 `u32` and 4×4 `u64` matrix transpose needed by 8-way BLAKE3, 4-way/8-way SHA-256 and 4-way SHA-512.

## Deferred and prerequisites

- **128-bit SIMD vectors (`u8x16`, `u32x4`, `u64x2`, etc.):** Deferred. Starting with a single uniform 256-bit `ymm` width avoids introducing two vector layout sizes (`16 B` vs `32 B`) and partial-register tracking in `S2`. Once the `ymm` register class, 32-byte stack alignment and VEX encoder are in place, 128-bit `xmm` vectors can be added later with the same VEX encoding (`L = 0`) if a workload needs them.
- **Floating-point SIMD vectors (`f32x8`, `f64x4`):** Require deterministic scalar floating-point types (`f32`, `f64`) in the language as a prerequisite. qdx currently omits floating-point types in favour of fixed-width integers and fixed-point arithmetic to keep execution bit-for-bit deterministic; float vectors will follow only after deterministic scalar floats are designed and added.

## Expected impact

- **BLAKE3 (`std/crypto/blake3`):** 8-way parallel chunk compression using `u32x8` keeps all 16 state vectors (`v0..v15`) in `ymm0..ymm15` with zero spills; targets **1.5–2.5 GiB/s** on one core (up from 750 MiB/s scalar), and **10+ GiB/s** combined with `P11`.
- **Byte scanning (`core/bytes.qdx:contains` and lexing):** `u8x32` with `cmpeq` + `movemask` scans 32 bytes per iteration instead of 1 byte.
- **SHA-256 (`std/crypto/sha256`), SHA-512, ChaCha20-Poly1305 (`M2`) and `engine` fixed-point physics:** Directly reuse `u32x8`, `u64x4`, `i32x8` and `i64x4`.

## Rejected

- **Heap-boxed vectors with `P7` unboxing only inside functions.** Keeps the 1-word invariant, but forces heap allocations whenever vectors live in records, unions, lists or cross non-inlined function boundaries, and does not lay the multi-word foundation needed for fixed-size value arrays (`arrays.md`).
- **Auto-vectorization pass in the IR.** Fragile, hard to predict for agents, and requires loop dependence analysis that does not fit recursive functions.

## Order of work

1. **Built (`a5961b3`).** Generalize `size_of`, `align_of` and field byte offsets in `compiler/checked/layout.qdx`, `compiler/ir/trmc.qdx` and `compiler/codegen/` (`regions.qdx`, `emit.qdx`, `direct.qdx`), keeping 8-byte scalar layout bit-identical and verified `1.000` on all benchmarks.
2. **Built (`677c81b`).** Add `ymm` register class (`ymm1..ymm14`, `ymm0` accumulator, `ymm15` scratch), VEX instruction encoding (`compiler/codegen/vex.qdx`), 32-byte spills and `ymm0..ymm7` calling convention to `compiler/codegen/`.
3. **Built (`677c81b` + `core/simd.qdx`).** Add `t_simd(elem: int_kind)` (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`) and 29 AVX2 machine ops across `compiler/ast`, `compiler/parse`, `compiler/builtins`, `compiler/check`, `compiler/ir` and `compiler/codegen`, plus `core/simd.qdx` closed trait `simd`, helpers and tests.
4. **Built.** Write 8-way AVX2 chunk compression in `std/crypto/blake3/blake3_avx2.qdx` (**2,030 MiB/s**, `6.29 insn/B`, `112 B` heap, verified against official vectors and documented in `docs/bench/blake3-scaling.md`) and `u8x32` fast paths in `core/bytes.qdx` (`index_of_byte`, `contains`).
5. **Remaining follow-up.** Propagate `layout.qdx` byte offsets and `ymm` flags into `v_make`, `v_get`, `v_switch` and `vec[T]` so 256-bit vectors can also be stored inline as fields of heap records, unions, lists and `vec[T]`.
