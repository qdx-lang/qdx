# The qdx calling convention (`P12`)

Status: approved, 18 December 2026. Designs `P12` of `performance.md`, interprocedural register allocation with internal calls free of any outside ABI, and keeps its place in Stage 2 after `P10g` to `P10i`. Calls from programs written in other languages are a separate item, `X1`, which comes after this one.

## Problem

Every value register is lost at a call (`docs/content/internals/generated-code.md`), so a value live across a call lives in a frame slot. On 30 November 2026 loads and stores relative to `rbp` were 83.8 million of the 570 million instructions the compiler ran to build `tasks` (14.7%), half of all its memory accesses, and this is their main source. An extra call into `compress_words` in `blake3` costs about 28 instructions, 5 of them memory accesses.

`docs/content/internals/reasons.md` gives two reasons against registers a callee must save. Every tail call would have to restore them first, which makes a cost on every loop, and a function that used one would save it whether its caller needed it or not. Both reasons hold against a fixed convention. Neither holds against one worked out for each function from the whole program, which is what this design does.

## Goal

Runtime speed. Nothing outside the program calls a qdx function through this convention, so it follows no standard and changes whenever a faster form is found. The convention at the edge of a program, where the OS or another language is involved, is unchanged here and belongs to `X1`.

## Design

### Exact clobber sets

Each function records the registers it writes, its clobber set. A direct call loses only the callee's set, plus the argument registers the caller fills and the registers results come back in. Every other register keeps its value across the call, so a caller holds a value in a register the callee does not touch instead of a frame slot.

- **Taken from structured machine instructions (`B2`).** Once `B2` (`lir.md`) lands, `codegen/` emits structured `x86_inst` instructions before final byte encoding, so each instruction's destination and clobber set are read directly from the IR rather than decoding raw `c_raw` bytes. Any indirect call, indirect jump, or `rep` instruction still counts as writing every register, preserving the conservative safety guarantee.
- **Calls and tail calls.** A function's set includes the sets of every function it calls or jumps to, so a tail call restores nothing and a loop costs nothing extra.
- **Order.** Functions are generated callees first, in post-order over the call graph, so each callee's set is known when its callers are allocated. The allocator already loses a set of registers at a point (`partly_lost_at`), so a call loses the callee's set through the same path.

No register is saved by a callee. A register is kept only where the caller needs it and the callee leaves it alone, so nobody saves a register that is not in conflict.

### Recursion

The compiler's hottest code is recursive walks over trees, and a call into a cycle of the call graph would otherwise lose everything. The functions of each strongly connected group of the call graph share one clobber set, worked out by fixpoint. It starts from the registers each member writes itself, adds the sets of every callee in and out of the group, and repeats until it stops growing. It converges within one round per register, since there are 16. Each member is then allocated with the shared set as the loss at every call inside the group.

### Arguments placed for each function

Each function's parameters go in the registers its callers already hold the values in, chosen over all its direct call sites. Where callers disagree, the choice is the one that needs the fewest moves over all of them. This removes most of the moves before a call.

A function whose value is taken keeps its chosen registers, and its value points to a bridge that moves the arguments there from where a call through a value leaves them, as a function with more than six parameters has today. A call through a value keeps the fixed convention, since its callee is not known, and loses every register.

### Results

Results come back in registers as today, up to 11 words. A callee's result registers are chosen like its parameters, so a result lands where its callers use it next.

### Vectors

The `ymm` allocator learns partial losses as the general allocator has, so a function with vector values keeps its vectors across a call to a function that leaves those `ymm` registers alone. `blake3` and `sha256` keep their state in registers between rounds.

### Leaf functions

A function that calls nothing and needs no frame slot has no frame. It does not push `rbp`, set it, or pop it. The `rbp` chain the growing stack relies on (`reasons.md`) stays whole, because a leaf adds no link to it, and a fault in a leaf is handled as a fault in its caller would be.

### What stays as it is

- General tail calls, and the callee removing its stack arguments.
- Nothing below `rsp`, so no red zone, since a fault below `rsp` cannot grow the stack.
- No value placed on the stack and passed by its address.
- `r13` as the runtime block, and `r14` and `r15` for the heap.
- The fixed convention for calls through function values.

## Measures

- Instruction counts of the compiler's own build and of `qdx bench`, with `--count-instructions`, against the build before each step.
- Time with `command time compare` on the same.
- `P12`'s target in `performance.md`: 15 to 25% fewer instructions and spills across non-inlined hot calls and the compiler's own build.

## Order of work

1. **Clobber sets for leaves.** Add the decoder, record each leaf's set, and lose only that set at calls to leaves.
2. **Every direct call.** Generate in post-order over the call graph, losing everything at calls into a cycle for now.
3. **Recursion.** Share one set across each strongly connected group by fixpoint.
4. **Vectors.** Teach the `ymm` allocator partial losses.
5. **Arguments and results for each function.** Choose parameter and result registers from the call sites, with bridges for function values.
6. **Leaf functions without frames.**
7. **Docs and reseed.** Describe the convention in `docs/content/internals/generated-code.md` and the reasons in `docs/content/internals/reasons.md`, replacing "No register survives a call", and check that `build/qdx2 == build/qdx3`.
