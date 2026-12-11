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
- **Benchmarks:** Programs in `benches/`, one directory each (`allocation`, `blake3`, `sha256_parameters`, `sha256_records`, `sha256_lists`, `vec`), with current machine-independent and per-machine numbers in `docs/bench/`.

## Roadmap

**Priority rule:** General-purpose optimisations (**Stage 1**) take priority while concrete general-purpose headroom remains (identified via `qdx bench` and `--symbols` disassembly). Once qdx-specific whole-program passes (**Stage 2**: IPRA, closure devirtualisation, automatic SoA/auto-vectorisation, fork-join parallelism) land, apples-to-apples comparisons against reference compilers (`gcc -O2`, Rust) lose their baseline meaning. Finish Stage 1 first, then start Stage 2.

None of these passes preclude a future C ABI: `extern "C"` / `#[repr(C)]` / `using (ffi)` isolates the ABI boundary via thin trampolines while keeping internal calls unconstrained.

### Stage 1, general-purpose passes that match and beat `gcc -O2`

`P10a` to `P10f` are built and documented in `docs/content/internals/generated-code.md` and `docs/content/internals/compiler.md`. `P10f` left the block loops of `std/crypto` unrotated, because they keep their values in frame slots across calls, and turning such a loop around measured as more instructions with no branch saved. Their branches wait for `P12`.

1. **`P10g`, parity between records and flattened parameters (`sha256_records` against `sha256_parameters`).**
   - `sha256_records` is written as the library is, with no region around each block, its zero padding sliced from a constant and the whole hash in one region, so it differs from `sha256_parameters` only in using records. On 11 December 2026 it ran 3,366,994 instructions, 0.15% fewer than `sha256_parameters`, with the same calls, branches and heap. *Target:* the two within 0.001% of each other.
   - The sources state independent steps in different orders. `sha256_round` makes the next state before `sha256_slid` works out the next word, where the library works out the next word first and adds the state in its call. Written in one order, the two ran 3,342,394 and 3,343,419 instructions with the same memory accesses. Reaching the target needs field reads numbered so each field is read once, and the steps of straight-line code put in one order whatever order the source used.
   - The two still differ in memory accesses, 545,392 against 647,892. Each round of the record version reads the fields it needs from the state again, so its values live briefly and stay in registers, while the library passes each word on as one name live across four rounds, and with 24 such names some go to frame slots. Reading a value again from where it came from, instead of storing it in a frame slot, would make the two the same. Moving each field read down to its first reader was measured and dropped, because it saved one instruction a block and cost the compiler 0.64% more instructions to build `tasks`.
   - Both benchmarks make the state on the heap once a block, because `blocks` carries it as one parameter and would need 12 registers to carry its fields. A region around each block, as `sha256_records` had until 11 December 2026, costs 229 instructions a block more. Its value is the state, passed whole to the next round, so the region copies it out with the evacuation routine instead of giving its eight fields back in registers.
   - *Target:* a loop that carries a record of numbers, through a region or not, keeps its fields in registers, so neither benchmark makes its state on the heap.
2. **`P10h`, a match on a case already decided, and small closures inlined into the copy that takes them.**
   - When a closure given to a library function such as `folded` is inlined, its `match` on a value is followed by the library's `match` on the same value, and the second one tests the case again because the first one's arms join before it. Pushing the second `match` into each arm of the first leaves one arm in each, as functional compilers do with case-of-case and a known case. Copying a `match` into each arm grows the code, so it is done only where the size it adds is measured from the arms that survive.
   - A closure that copying for known arguments has made a direct call is still called once per item, because the inliner leaves it as a call.
   - *Target:* a walk written with a library function and a closure costs what the walk written by hand costs, for the compiler (Requirement 6) and for any library.
3. **`P10i`, a `match` on a field read kept in a register, and names bound to names.**
   - `match self.kind` keeps the field it reads in the frame and loads it again for each case it tests, while `let k = self.kind; match k` keeps `k` in a register. On a tree walk of 2^16 nodes the second form ran 3.5% fewer instructions, so the temporary a `match` reads should be kept as a named value is.
   - A `let` whose value is another name, such as the start of a derived `fold` (`let s = total`), is copied through a frame slot and read back, three instructions where reading `total` would be one. A derived `fold` also keeps its state in a frame slot between fields, storing each field's result and reading it back before the next field. On a tree of about 32,000 nodes shaped like the checked tree, a derived walk ran 6.6% more instructions than the same walk written by hand, with the same calls and fewer branches, and the whole difference was 159,000 more memory operations from these copies. Moving seven walks in `check/` to derived functions built `tasks` in 0.059% more instructions in all. Reading the original name, when neither is bound again while the copy is in use, removes the copy, and passing the state from one field's call to the next in a register removes the rest.
   - A `match` tests its cases one after another in the order they are declared, so a case declared late, such as `v_switch` among the 17 cases of `value_kind`, pays a compare and a branch for each case before it. Moving the IR walkers from closure traversals to derived functions, which list every case in declaration order, built `tasks` in 4,112 more instructions, with the added branches and reads where the cases are tested. Jumping through a table indexed by the case number costs the same for every case, and the chain stays only where it is measured to cost less.
   - Inlining a call binds each argument that is a constant to a name with a `let`, where an argument that is a name is renamed into the body, and no later pass puts the constant back. The name then takes a register. When `std/os/linux` began declaring `raw_kernel_call` in an `extern qdx` block on 6 December 2026, the three zeros `kernel_call` passes it took `rdi`, `r8` and `r9`, which moved a later value out of `rsi`, so every write through `print` ran one more instruction. Putting a constant argument into the body as the atom it is removes the name and the move.
   - *Target:* `match self.kind` costs what `match k` costs, a `match` costs the same for every case, a derived walk costs no more than the same walk written by hand on the same tree, and inlining a call costs nothing for its constant arguments.

### Stage 2, qdx-specific passes beyond what C and Rust can do

Start only after Stage 1 general-purpose opportunities are exhausted:

4. **`P12`, interprocedural register allocation (IPRA) with internal calls free of any ABI.** Compute exact clobber sets per internal function so callers never spill untouched registers, pass 8 to 12 arguments in registers, and return multi-word values directly in registers across internal calls.
   - *Target:* 15 to 25% fewer instructions/spills across non-inlined hot calls and self-compilation.
   - *Measured on 30 November 2026:* loads and stores relative to `rbp` were 83.8 million of the 570 million instructions the compiler ran to build `tasks` (14.7%), half of all its memory accesses. Every value register is lost at a call, so a value live across one lives in a frame slot, and that is the main source of this traffic and the ceiling for this pass. An extra call into `compress_words` in `blake3` costs about 28 instructions, 5 of them memory accesses.
   - *Design notes:* derive what a function writes from its emitted code, one instruction per `c_raw`, with a decoder that knows the destination of each instruction the emitter writes and treats anything else, any call, any indirect jump and any `rep` instruction as writing every register, so a gap in the decoder can only lose the gain and never corrupt a value. The allocator already loses a set of registers at a point (`partly_lost_at`), so a direct call loses the callee's set, plus the argument registers the caller fills and `rax`, after the arguments are read. The `ymm` allocator ignores partial losses, so a function with vector values keeps losing everything at a call. Generating leaves first is enough for a first step, and callees before callers in post-order over the call graph for the rest, with a call into a cycle losing everything.
5. **`P13`, closed-world closure devirtualisation.** Use `compiler/check/mono/flow/flow.qdx`'s closed callee sets to lower 1 to 2 target `v_call_indirect` sites into direct `v_call` + inlining.
   - *Target:* `mapped`/`folded`/`sorted_by` matching hand-written loops with no indirect-call overhead.
6. **`P14`, unboxed and automatic SoA `vec[Record]` with auto-vectorisation of pure loops.** With no interior pointers and zero aliasing, store `vec[Record]` unboxed inline (and SoA for hot field-subset loops), and auto-vectorise simple pure tail-loops (`vec/sum`, `vec/map`) to AVX2 (`u64x4`/`u32x8`).
    - *Target:* `vec/sum` from `~4` to `~1.5 insns/op` (~15 to 20 Gops/s, 3 to 4× faster than scalar C).
7. **`P11`, lock-free deterministic fork-join (`join(f, g)`).** Run pure divide-and-conquer calls across cores over atomic heap chunks with compile-time data-race freedom (designed in `parallelism.md`).
    - *Target:* `blake3` from `~2.0 GB/s` (1 core) to `10 to 15 GB/s` (multi-core RAM ceiling).
8. **`P15`, automatic region insertion for non-escaping allocations (deferred).** Because qdx is pure with no global mutable state, temporary heap allocations inside discarded expressions (`f();`), functions whose return type carries no heap pointers (flat scalars/records), and tail-loop iterations whose temporary allocations do not escape into the accumulator cannot survive past the boundary. Inserting a `region` automatically at those boundaries (only when the body can allocate) avoids forgotten `region` wrappers without adding a garbage collector, leaving explicit `region` as an optional fine-grained control.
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
