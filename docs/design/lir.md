# Target-independent SSA LIR (`B2`)

Status: approved, 20 December 2026. On 2 January 2027 it was moved before step 6 of `O1` and made to start from MIR (`mir.md`) in place of the nested form in `compiler/qdx/src/ir`. What `O1` changes in memory then changes how MIR is lowered, in one place. It comes ahead of the remaining Stage 1 (`P10g`–`P10i`) and Stage 2 (`P12`–`P14`) performance passes.

## Problem

Today `compiler/codegen/function/` (~6,000 lines) translates high-level A-normal form (`compiler/ir/tree`) directly into raw x86-64 bytes (`CRaw`) in one monolithic pass. That creates four compounding problems:

1. **Low-level optimisations are interleaved with x86 emission.** Constant/copy cleanup, 32-bit mask narrowing, `andn` / `lea` fusion, compare-and-branch fusion, `vec.at` memory-operand fusion, jump-table / bitmask dispatch, loop-region analysis, liveness, register allocation, and raw byte encoding all live together in `codegen/function/`.
2. **ANF shadowing limits low-level passes.** Because ANF keeps source variable names and nested scopes, any name rebound in a different scope falls back to a frame slot (`docs/content/internals/generated-code.md`), and `compiler/ir/copies/` must bail out on rebound names.
3. **No target-independent low-level IR.** Classic SSA optimisations (SCCP, GVN/CSE, LICM, DCE, loop strength reduction, `P14` auto-vectorisation) have no clean home: `compiler/ir/` is too high-level (records, unions, nested expressions, regions), while `compiler/codegen/` is already tied to x86 registers and raw bytes.
4. **IPRA (`P12`) would otherwise need an x86 byte decoder.** Without structured machine instructions below a clean SSA layer, `abi.md` had to plan decoding emitted `CRaw` bytes back to recover clobber sets.

## Goal

Introduce **`qdx_lir`** as a **pure, target-independent, LLVM-style typed SSA IR** between `qdx_mir` and `qdx_codegen` (target ISel + regalloc + encoding). Where the text below says `compiler/ir/`, `compiler/lir/` and `compiler/codegen/`, it means these packages:

```text
qdx_mir            Blocks, places and owners (inline, unbox, trmc, unions, unique, known, unroll)
    │
    ▼  (mir → lir lowering: records/unions/vecs/regions → load/store + ptr + runtime calls)
qdx_lir            Pure LLVM-style typed SSA (flat CFG + phi + low-level SSA passes)
    │
    ▼  (ISel + critical-edge split + SSA destruction + unified linear-scan regalloc + IPRA)
qdx_codegen        Target machine code (structured x86_inst → bytes)
```

## Design

### Split of responsibilities: `compiler/ir/` vs `compiler/lir/`

- **`compiler/ir/` stays high-level and semantic.** It keeps passes that rely on qdx types, records, unions, closures, and static uniqueness: `reach`, `known`, `trmc`, `inline`, `unroll`, `unbox`, `unions`, `unique`. `rotate` is expected to go, since MIR keeps loops (`mir.md`).
- **`compiler/lir/` takes over classic low-level optimisations.** Passes that operate on values, control flow, and memory move into `compiler/lir/`: constant propagation / SCCP (replacing `ir/constants`), copy propagation (replacing late `ir/copies`), CSE / GVN (replacing `ir/common`), LICM / redundant check elimination (replacing `ir/checks`), DCE, CFG simplification, and `cold` block placement (replacing `ir/cold`), plus future `P14` loop auto-vectorisation.

### Representation (Pure LLVM-style SSA in immutable qdx)

`compiler/lir/` knows nothing about x86 registers, calling conventions, or qdx's high-level `record`, `union`, `Vec`, or `region` types.

- **Dense integer IDs:** Because qdx is pure and immutable, functions are represented as flat indexed vectors (`Vec[lir_block]`, `Vec[lir_inst]`) addressed by `val_id: i64` and `block_id: i64` rather than pointer-linked mutable graphs. Each pass runs inside a `region` and returns the next `lir_program`.
- **Types (`lir_type`):** `void`, `bool`, `i8`, `i16`, `i32`, `i64`, `f16`, `bf16`, `f32`, `f64`, `ptr`, `v256`, plus flat multi-value tuples (`tuple(List[lir_type])`) for unboxed multi-word returns (up to 11 words, matching LLVM first-class aggregate returns).
- **Instructions (`lir_inst`):**
  - **SSA merges:** `phi(ty, incoming: List[(val_id, block_id)])` at the top of a block.
  - **Constants & globals:** `const_int`, `const_float`, `const_vec`, `global_addr(sym)`, `fn_addr(sym)`.
  - **Arithmetic, bitwise, float, SIMD:** typed `add`, `sub`, `mul`, `sdiv`, `udiv`, `srem`, `urem`, `and`, `or`, `xor`, `not`, `shl`, `lshr`, `ashr`, `rotl`, `rotr`, `icmp`, `fcmp`, `fadd`/`fsub`/`fmul`/`fdiv`/`fsqrt`, `sext`/`zext`/`trunc`/`bitcast`/`itof`/`ftoi`, `simd_*`.
  - **Memory:** `load(ty, ptr, align)`, `store(ty, ptr, val, align)`, `gep(ptr, offset)` (byte/scaled pointer arithmetic), `memcpy`.
  - **Calls & multi-values:** `call(target, args)`, `call_indirect(fn_ptr, args)`, `extract(val, index)`, `pack(vals)`.
  - **Heap / stack / traps:** `heap_ptr()`, `set_heap_ptr(ptr)` (lowered directly to/from `r15` on x86), `trap(stop_label)`, and `may_trap` + stop-label metadata on trapping ops (`div`, overflow checks, `Watched` float ops) so no SSA pass can reorder or eliminate a trap (`performance.md` Requirement 2).
- **Terminators (`lir_term`):** `br(target)`, `cond_br(cond, then_bb, else_bb)`, `switch(val, default_bb, cases)`, `ret(vals)`, `tail_call(target, args)`, `tail_call_indirect(fn_ptr, args)`, `unreachable`.

### Pure lowering (`compiler/lir/lower/`)

Everything high-level is eliminated once at the `ir → lir` boundary using `compiler/check/checked/{layout,packing}.qdx`:

- **Records & unions:** Allocation becomes `call @qdx_alloc(size)` + explicit `store` at packed field byte offsets; field reads become `load` at offset; `match` becomes `switch` on tag/range with explicit field loads. Packed and nested union representations lower to shifts, masks, and range checks here.
- **`Vec[T]`:** `len`, `at`, `with_at`, `push`, `truncate` lower to explicit `[ptr + 0]` (`len`), `[ptr + 8]` (`cap`), `[ptr + 16 + idx * item_size]` loads/stores, bounds traps, and `@qdx_vec_grow` calls.
- **`region` and `loop_regions`:** A flat-result region lowers to `m = heap_ptr(); ...; set_heap_ptr(m)`. A pointer-result region lowers to `m = heap_ptr(); ...; res = call @qdx_evacuate(m, val, @copy_T)`. Loop-region marks are hoisted to the function entry block before the loop header during `ir → lir` lowering.
- **Loops:** a loop is blocks in MIR already, in the function it was written in, and becomes a header block with `phi` nodes here. A loop inside a loop then keeps the outer loop's values in registers, which a call to a function of its own does not, and one that uses more than eleven names no longer passes the others on the stack. The language does not change.
- **Closures & function values:** Descriptor loads, closure block allocations, and indirect calls lower to explicit `load` + `call_indirect`.
- **SSA from numbered variables:** a variable of MIR can be set in several blocks, and here each value is set once. Every loop and `if` of MIR comes from one in the source, so the blocks have no jump into the middle of a loop. Two ways are open. One makes each `phi` while it goes through the blocks, as Braun and others describe (2013), and needs no dominator tree. The other makes the tree first. The first is the plan, and the verifier checks the result. Passes that need the dominator tree (GVN, LICM) make it when they run.

### Verifier and text printer (`compiler/lir/verify/`, `compiler/lir/print/`)

- **Verifier:** Checks SSA dominance (every use dominated by its def), `phi` predecessor completeness, type consistency, and terminator placement. Runs in tests after every pass.
- **Text printer:** Emits readable LLVM-style text (`%2 = add i64 %0, %1`, `%x = phi i64 [ %0, %bb0 ], [ %3, %bb2 ]`), directly serving the optimizer inspection and miscompile-bisect tool in `roadmap.md`.

### Target codegen on `lir` (`compiler/codegen/`)

With `lir/` handling all target-independent low-level optimisations, `compiler/codegen/` becomes a clean, focused backend:

1. **Instruction selection (ISel):** Pattern-matches `lir` into structured target instructions (`x86_inst`, replacing opaque `CRaw` byte emission): `~a & b` → `andn`, `base + idx * scale + disp` → `lea`, `x & 0xffffffff` → 32-bit ops, `icmp + cond_br` → `cmp + jcc`, dense `switch` → jump table / `bt` bitmask, `small_floats` lowering.
2. **SSA destruction & unified register allocation:** Split critical edges, run one unified Wimmer–Franz linear scan over `GPR` and `YMM` virtual registers, lower `phi` edge copies via the existing parallel-move solver, and legalise x86 2-address operands.
3. **IPRA (`P12`) without a byte decoder:** Because `codegen/` emits structured `x86_inst` before final byte encoding, exact clobber sets, custom argument/result registers, leaf-frame elimination, and `--profile` read instruction operands directly instead of decoding raw bytes.

### Float code

The arithmetic of float code is already what gcc emits, and the instructions around it are not. Instruction selection, register allocation and LICM get four rules for it:

- **Compare and branch:** `fcmp + cond_br` → `vucomisd + jcc`, as for `icmp`. Today the comparison makes a 0 or 1 that is then tested, which takes five instructions.
- **Multiply-add:** the 132, 213 or 231 form is chosen by which operand is read for the last time, so the result takes that operand's register. Today it goes through `ymm0` with a copy on either side.
- **Constants as operands:** a float constant read once is the memory operand of the instruction that reads it.
- **Constants in loops:** LICM moves the loads of a loop's float constants before it while registers are free.

The baseline was taken on 24 December 2026 by stepping through 60,000 instructions of a loop that sums one function of `std/math`, against the same steps written in C and built by gcc with `-O2`. The numbers are instructions for each call, with the loop included.

| Function | qdx | gcc | Float arithmetic, qdx and gcc |
| --- | ---: | ---: | ---: |
| `exp` for `f64` | 130 | 59 | 31 and 31 |
| `sin` for `f64` | 262 | 112 | 67 and 67 |

In time, `exp` takes 1.15 times as long as the C version and `sin` about 1.4 times. The `sin` counted is the one of commit `cd98729c`. A finer table has since brought its float arithmetic down to 47.

A name bound in more than one branch lives in a stack slot today, so a small function copied into several branches keeps nearly every value there. It made `atan` twice as slow, and `std/math` avoids it by choosing the arguments first and calling once. SSA ends it.

## Order of work

1. **Core `compiler/lir/tree/`, `verify/`, and `print/`:** Define `lir_type`, `lir_inst`, `lir_term`, `lir_block`, `lir_func`, `lir_program`, SSA verifier, and readable text printer.
2. **`compiler/lir/lower/` (`mir → lir`):** Lower MIR, with the memory model of its day, to verified SSA `lir_program` with pure `load`/`store`/runtime calls.
3. **Initial `codegen/` backend consuming `lir`:** Structured `x86_inst` ISel, critical-edge splitting, unified `GPR`+`YMM` linear-scan regalloc, parallel-move SSA destruction, and byte encoding. Gate: full test suite green and `build/qdx2 == build/qdx3`.
4. **Migrate low-level passes into `compiler/lir/`:** Move `constants` (SCCP), `copies`, `common` (GVN/CSE), `checks` (LICM), DCE, CFG simplify, and `cold` into `compiler/lir/` passes; measure every pass against `qdx bench --compare` (`performance.md`).
   - LICM should put the setup of a loop behind the test that the loop runs at all. Today a loop over an empty `Vec` still pays for it. Counted on 26 December 2026, moving the checked tree from `List` to `Vec` left the compiler about 0.6% more instructions, most of it from walks over a `Vec` of no items or a few.
   - A branch inside a loop that changes more than 11 names has to become `phi` nodes. Today the branch packs them into a record on the heap each time round and the loop reads them back. Every ambient that a call in the branch may change counts as one of those names. The loop over the arguments of a call in the compiler's evaluator took 20 million more instructions this way than the same work in a function that calls itself, so `evaluate_into` in `compiler/qdx/src/check/macros/evaluate.qdx` stays such a function until then.
5. **Retire legacy ANF-to-x86 `codegen/function/` path:** Delete the old direct ANF emitter once `lir → codegen` matches or beats every benchmark, then build `P10g`–`P10i`, `P12` (IPRA), and `P14` directly on `compiler/lir/`.
