# Performance

Status: active roadmap (revised 11 December 2026). Completed passes are documented in `docs/content/internals/generated-code.md`, benchmark commands in `docs/content/tools/commands.md`, and current numbers in `docs/bench/`.

## Requirements

1. Clean code is never slower than hand-flattened code. A program written with records costs no more instructions than the same program with the records' fields passed one by one.
2. No optimisation changes what a program does, writes or where it stops, on any machine.
3. Every decision is a function of the program alone. There is no profiling, no learned model and no number picked by feel, so any limit comes from a measured size or from the machine.
4. Everything is built here, as the rest of the compiler is.
5. Every step is measured before and after, and a step that does not pay is dropped.
6. Library code is never slower than the compiler's own code. When library code is slower, the optimiser is what changes.

## Measuring

- **Deterministic gate:** `bootstrap/qdx bench benches/ --save before` before a change and `--compare before --fail-on-regression` after. Instruction counts, `P1a` classes (`push_pop`, `mem`, `branch`, `call`, `div`, `rep`), and `heap` bytes are exact and machine-independent (0.00% noise).
- **Wall-clock gate:** `bootstrap/qdx bench benches/ --time --pin-cpu <core> --compare before --layout-seeds 3` runs 30 interleaved A/B pairs pinned to one core with 95% binomial confidence intervals across seeded code layouts (`--layout-seed`).
- **Benchmarks:** Programs in `benches/`, one directory each (`allocation`, `blake3`, `circle`, `closures`, `exponentials`, `floats`, `json`, `map`, `nbody`, `powers`, `recursion`, `sha256`, `strings`, `vec`), with current machine-independent and per-machine numbers in `docs/bench/`.

## Roadmap

**Priority rule:** General-purpose optimisations (**Stage 1**) take priority while concrete general-purpose headroom remains (identified via `qdx bench` and `--symbols` disassembly). Once qdx-specific whole-program passes (**Stage 2**: IPRA, closure devirtualisation, automatic SoA/auto-vectorisation, fork-join parallelism) land, apples-to-apples comparisons against reference compilers (`gcc -O2`, Rust) lose their baseline meaning. Finish Stage 1 first, then start Stage 2.

None of these passes preclude a future C ABI: `extern "C"` / `#[repr(C)]` / `using (ffi)` isolates the ABI boundary via thin trampolines while keeping internal calls unconstrained.

### Stage 1, general-purpose passes that match and beat `gcc -O2`

`P10a` to `P10f`, the parity of `P10g` and the constant arguments of `P10i` are built and documented in `docs/content/internals/generated-code.md` and `docs/content/internals/compiler.md`. `P10f` left the block loops of `std/crypto` unrotated, because they keep their values in frame slots across calls, and turning such a loop around measured as more instructions with no branch saved. Their branches wait for `P12`.

1. **`P10g`, parity between records and flattened parameters.**
   - Parity was reached on 11 December 2026, when SHA-256 written with records and written with separate parameters ran the same 3,004,148 instructions with the same memory accesses. Numbers put in, field reads read once and steps put in order, described in `docs/content/internals/compiler.md`, made the two sources compile alike.
   - `std/crypto/sha256` has used records since 13 December 2026, and the two benchmarks became one, `sha256`. It runs 3,128,521 instructions, 4.1% more than both ran before. The cause has not been found, and nothing compares the two styles any more.
   - The state is made on the heap once a block, because `blocks` carries it as one parameter and would need 12 registers to carry its fields. A region around each block costs 229 instructions a block more. Its value is the state, passed whole to the next round, so the region copies it out with the evacuation routine instead of giving its eight fields back in registers.
   - *Target:* a loop that carries a record of numbers, through a region or not, keeps its fields in registers, so `sha256` does not make its state on the heap.
2. **`P10h`, a match on a case already decided, and small closures inlined into the copy that takes them.**
   - When a closure given to a library function such as `fold` is inlined, its `match` on a value is followed by the library's `match` on the same value, and the second one tests the case again because the first one's arms join before it. Pushing the second `match` into each arm of the first leaves one arm in each, as functional compilers do with case-of-case and a known case. Copying a `match` into each arm grows the code, so it is done only where the size it adds is measured from the arms that survive.
   - A closure that copying for known arguments has made a direct call is still called once per item, because the inliner leaves it as a call.
   - *Target:* a walk written with a library function and a closure costs what the walk written by hand costs, for the compiler (Requirement 6) and for any library.
3. **`P10i`, a `match` on a field read kept in a register, and names bound to names.**
   - `match self.kind` keeps the field it reads in the frame and loads it again for each case it tests, while `let k = self.kind; match k` keeps `k` in a register. On a tree walk of 2^16 nodes the second form ran 3.5% fewer instructions, so the temporary a `match` reads should be kept as a named value is.
   - A `let` whose value is another name, such as the start of a derived `fold` (`let s = total`), is copied through a frame slot and read back, three instructions where reading `total` would be one. A derived `fold` also keeps its state in a frame slot between fields, storing each field's result and reading it back before the next field. On a tree of about 32,000 nodes shaped like the checked tree, a derived walk ran 6.6% more instructions than the same walk written by hand, with the same calls and fewer branches, and the whole difference was 159,000 more memory operations from these copies. Moving seven walks in `check/` to derived functions built `tasks` in 0.059% more instructions in all. Reading the original name, when neither is bound again while the copy is in use, removes the copy, and passing the state from one field's call to the next in a register removes the rest.
   - A `match` tests its cases one after another in the order they are declared, so a case declared late, such as `VSwitch` among the 17 cases of `ValueKind`, pays a compare and a branch for each case before it. Moving the IR walkers from closure traversals to derived functions, which list every case in declaration order, built `tasks` in 4,112 more instructions, with the added branches and reads where the cases are tested. Jumping through a table indexed by the case number costs the same for every case, and the chain stays only where it is measured to cost less.
   - A name bound in several arms of one function stays in the frame in all of them. Comparing two values of a union of 5 cases ran 12.4% more instructions with `p`, `q`, `r` and `s` in every arm than with other names in each, measured on 25 December 2026. Giving each binding a name of its own before registers are chosen removes the difference.
   - *Target:* `match self.kind` costs what `match k` costs, a `match` costs the same for every case, and a derived walk costs no more than the same walk written by hand on the same tree.
4. **`P10j`, division by a written number.**
   - `x / 2`, `x / 10` and `%` by a written number run the processor's division. A written divisor only saves the test for zero. Found on 23 December 2026, when a search for the highest set bit in `std/math` halved its step with `/ 2` and ran six divisions a call.
   - For an unsigned number, a power of two is a shift, and its remainder an `and`. A signed one adds the divisor less one to a negative number first, since `/` rounds towards zero. Any other divisor is a multiplication by a reciprocal worked out while compiling and a shift, after Granlund and Montgomery (PLDI 1994).
   - *Target:* no `div` for a written divisor, with the same result for every value of each integer type.
5. **`P10k`, small functions that branch, called from several places.**
   - Inlining copies a function with several callers only when it neither branches nor calls. Clear code is made of small helpers that do branch, such as `move_left` in `std/math/generic/number/f128.qdx`, so an `f128` addition makes 35 calls. That breaks Requirement 1.
   - Copying every body under a size was measured on 30 November 2026 and was slower (`docs/content/internals/numbers.md`), so size alone is not the rule.
   - Not designed yet. One rule to measure first is to copy a function where the numbers written in a call decide its branches, as `move_left(58)` decides all three of its own, since only the arm that runs is left in the copy. It is best measured after step 3 of `O1`, which changes what a call that passes a record costs.
   - *Target:* `f128` operations within reach of gcc's software `__float128`, listed in `floats.md`, with the library unchanged.

### Stage 2, qdx-specific passes beyond what C and Rust can do

Start only after Stage 1 general-purpose opportunities are exhausted:

4. **`P12`, interprocedural register allocation (IPRA) with internal calls free of any ABI.** Compute exact clobber sets per internal function so callers never spill untouched registers, pass 8 to 12 arguments in registers, and return multi-word values directly in registers across internal calls.
   - *Design:* `abi.md`, which also gives cycles of the call graph one shared set, places each function's arguments and results for its callers, and drops the frame of leaf functions.
   - *Target:* 15 to 25% fewer instructions/spills across non-inlined hot calls and self-compilation.
   - *Measured on 30 November 2026:* loads and stores relative to `rbp` were 83.8 million of the 570 million instructions the compiler ran to build `tasks` (14.7%), half of all its memory accesses. Every value register is lost at a call, so a value live across one lives in a frame slot, and that is the main source of this traffic and the ceiling for this pass. An extra call into `compress_words` in `blake3` costs about 28 instructions, 5 of them memory accesses.
   - *Design notes:* derive what a function writes from its emitted code, one instruction per `CRaw`, with a decoder that knows the destination of each instruction the emitter writes and treats anything else, any call, any indirect jump and any `rep` instruction as writing every register, so a gap in the decoder can only lose the gain and never corrupt a value. The allocator already loses a set of registers at a point (`partly_lost_at`), so a direct call loses the callee's set, plus the argument registers the caller fills and `rax`, after the arguments are read. The `ymm` allocator ignores partial losses, so a function with vector values keeps losing everything at a call. Generating leaves first is enough for a first step, and callees before callers in post-order over the call graph for the rest, with a call into a cycle losing everything.
5. **`P13`, closed-world closure devirtualisation.** Use `compiler/check/mono/flow/flow.qdx`'s closed callee sets to lower 1 to 2 target `VCallIndirect` sites into direct `VCall` + inlining.
   - *Target:* `map`/`fold`/`sort_by` matching hand-written loops with no indirect-call overhead.
6. **`P14`, unboxed and automatic SoA `Vec[Record]` with auto-vectorisation of pure loops.** With no interior pointers and zero aliasing, store `Vec[Record]` unboxed inline (and SoA for hot field-subset loops), and auto-vectorise simple pure tail-loops (`vec/sum`, `vec/map`) to AVX2 (`u64x4`/`u32x8`).
   - *Built on 25 December 2026, ahead of `B2`:* loops over whole numbers in a `Vec`, as the pass `compiler/ir/wide` on the present form. `vec/sum` takes 73% fewer instructions. Loops over floats, items of two sizes and loops that count down are still one item at a time.
    - *Target:* `vec/sum` from `~4` to `~1.5 insns/op` (~15 to 20 Gops/s, 3 to 4× faster than scalar C).
7. **`P11`, lock-free deterministic fork-join (`join(f, g)`).** Run pure divide-and-conquer calls across cores with compile-time data-race freedom and freelists for each worker (designed in `parallelism.md`).
    - *Target:* `blake3` from `~2.0 GB/s` (1 core) to `10 to 15 GB/s` (multi-core RAM ceiling).
8. **`P15`, automatic region insertion for non-escaping allocations (follows `O1`, on its placement analysis in `ownership.md`).** Because qdx is pure with no global mutable state, temporary heap allocations inside discarded expressions (`f();`), functions whose return type carries no heap pointers (flat scalars/records), and tail-loop iterations whose temporary allocations do not escape into the accumulator cannot survive past the boundary. Inserting a `region` automatically at those boundaries (only when the body can allocate) avoids forgotten `region` wrappers without adding a garbage collector, leaving explicit `region` as an optional fine-grained control.
    - *Target:* Zero leaked scratch pages in pure loops and discarded calls without requiring manual `region` wrappers.

## Rejected

- **Reference counting** (Perceus, Lean) needs a count in every block and a test at run time, which works against the bump heap and regions.
- **E-graphs** gained about 0.1% in Cranelift, where several forms of each value were kept.
- **Sea of nodes** was abandoned by V8 in favour of a plain control-flow graph, which halved its compile time.
- **Graph colouring and backtracking register allocators** give 10 to 20% more than linear scan for thousands of extra lines.
- **Copy-and-patch, learned inlining and superoptimisation** in the compiler would each need a tool from outside.
- **Inline assembly** ties a program to one target, and the compiler cannot check it.

## Sources

- Instruction counts as the gate: <https://sqlite.org/cpu.html>, <https://www.npopov.com/2020/05/10/Make-LLVM-fast-again.html>
- Layout bias: Mytkowicz et al., ASPLOS 2009; Curtsinger and Berger, ASPLOS 2013 <https://people.cs.umass.edu/~emery/pubs/stabilizer-asplos13.pdf>
- Rigorous timing: Kalibera and Jones <https://ar5iv.labs.arxiv.org/html/2007.10899>
- Constructed product results: Baker-Finch, Glynn and Peyton Jones, JFP 2004
- Flattening arguments and results: Elsman 2025 <https://elsman.com/pdf/ml25-deep-flattening.pdf>
- Reuse without counts: Mazur et al. 2001 <https://ar5iv.labs.arxiv.org/html/cs/0110037>
- Deterministic parallelism: Westrick et al., POPL 2020; Blelloch et al., PPoPP 2012 <https://jshun.csail.mit.edu/determ.pdf>
- E-graph results in Cranelift: <https://www.cfallin.org/blog/2026/04/09/aegraph>; sea of nodes: <https://v8.dev/blog/leaving-the-sea-of-nodes>
