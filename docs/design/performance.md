# Performance

Status: started 17 November 2026. The exact instruction count, `--count-instructions`, is built and documented in `docs/content/commands.md`, and the steps below say which of them are built.

## Requirements

1. Clean code is never slower than hand-flattened code. A program written with records costs no more instructions than the same program with the records' fields passed one by one.
2. No optimisation changes what a program does, writes or where it stops, on any machine.
3. Every decision is a function of the program alone. There is no profiling, no learned model and no number picked by feel, so any limit comes from a measured size or from the machine.
4. Everything is built here, as the rest of the compiler is.
5. Every step is measured before and after, and a step that does not pay is dropped.
6. Library code is never slower than the compiler's own code. `core.md` moves comparison, list literals and the rest out of the compiler into `core`, so a feature never stays in the compiler, or moves into it, for speed. When library code is slower, the optimiser is what changes.

## Measuring

- **The gate** is each benchmark's instruction count from `--count-instructions`. The count is exact, so one run is enough and any change in it is real.
- **The count misses** cache misses, branch prediction, page faults and slow instructions such as `div`, and it overstates `rep` instructions by charging them once per byte. Claims about time are therefore made only with the paired timing harness below.
- **Benchmarks** run with fixed arguments and must print their expected output. These are kept permanently:
  - SHA-256 of 64 KB, written three ways. The first version uses lists, the clean version uses a state record and a window record, and the version in `std` passes 24 parameters. Requirement 1 is met when the record version costs no more than the parameter version.
  - Allocating a million 8-field records without a region.
  - The compiler building `tasks`.
  - Later, a world step at two sizes, one that fits in cache and one that does not, along with ports of the Perceus benchmarks (red-black tree, deriv, nqueens and cfold).
- **Still to come in this stage** are three measuring tools.
  - Counts per class of instruction (push and pop, other loads and stores, branches, calls, `div` and `rep` bytes), so that a change in the count can be explained.
  - Paired timing written in qdx, where A and B run in a random order each round on one pinned CPU and the result is the median ratio with a bootstrap interval.
  - A seeded layout mode that pads and reorders functions, never the default build. Layout alone has moved results by 7 to 57% in published studies, so a time claim must beat the spread across seeds.

## Baseline, 17 November 2026

These counts come from `tasks -- bench`, which `docs/content/building.md` documents.

| Benchmark | Instructions |
| --- | --- |
| `sha256_lists` | 181,034,910 |
| `sha256_records` | 98,735,145 |
| `sha256_parameters` | 55,382,756 |
| `allocation` | 107,111,601 |
| `compiler_builds_tasks` | 153,977,710 |

A call to a small function such as `rotated(x, 7)` costs about 35 instructions. One rotation instruction does the same work.

## Results

| Step | `sha256_records` | `sha256_parameters` | `compiler_builds_tasks` |
| --- | --- | --- | --- |
| Baseline | 98,735,145 | 55,382,756 | 153,977,710 |
| Rotation built-ins | 76,431,145 | 33,078,756 | 153,041,572 |

Each entry below gives new/old ratios. Instruction ratios come from `tasks -- bench`, and CPU time ratios come from `tasks -- compare` with the 95% range in brackets.

**Direct IR backend with registers and register arguments (step 9),** replacing `compiler/ir/raise.qdx` and the stack-based expression compiler with `compiler/codegen/emit.qdx`, keeping values in eight registers (`rbx`, `rsi`, `rdi`, `r8` to `r12`) with linear scan and passing the first eleven arguments in registers with callee-removes-arguments, brought instructions to 0.666 for `allocation`, 0.908 for `sha256_parameters`, 0.923 for `sha256_lists`, 0.960 for `compiler_builds_tasks` and 0.984 for `sha256_records`. CPU time fell to 0.711 (0.677 to 0.798) for `allocation`, 0.888 (0.870 to 0.942) for `sha256_records`, 0.912 (0.904 to 0.922) for `sha256_lists` and 0.932 (0.881 to 0.964) for `sha256_parameters`, while `compiler_builds_tasks` rose to 1.030 (1.011 to 1.048) with 5,557 page faults against 5,259 because of the allocator's per-function analysis. `sha256_records` now runs 2.14 times the instructions of `sha256_parameters` (35,712,891 against 16,708,864), because register arguments helped the 24-parameter version more while `sha256_rounds` still returns its state as a record until constructed product results land.

**Reusing a dead record in place (step 8)** was built and dropped. A loop that passes itself a record made from its old one, as `sha256_rounds` does with its state, got a twin with one more parameter saying whether the record it holds was made by the loop and so held by nothing else; when it was, the new fields were written over the old ones, after every value that reads the old fields had been worked out into a `let`. `sha256_records` ran 0.839 of the instructions, because its block region used 128 bytes at most instead of 4,160 and so had less to zero, but 1.209 (1.150 to 1.243) of the CPU time; `sha256_lists` ran 1.055 of the instructions and 0.965 (0.949 to 0.974) of the time, with a seventh fewer page faults. The count charges the zeroing once per byte, which overstates it, while the values that must be worked out before the first write each cost a push and a load in the current emitter. It returns after step 9, when those values live in registers.

**Cells filled in place (step 8),** tail recursion modulo cons, made building and mapping a list of a million items need 23 KB of stack instead of 54.7 MB, so it no longer stops at the default 8 MB. It does not pay in speed with the current emitter, where the loop moves two more arguments and tests whether a cell exists yet, about what the call and return it replaces cost. The compiler building `tasks` ran 1.007 of the instructions and 1.019 to 1.029 of the CPU time across runs, with ranges reaching 1.0, and grew 7%; the other benchmarks did not change. It is kept because deep recursion is the language's only repetition, and register allocation (step 9) is what makes the loop cheaper than the calls. A first version kept the function and its twin whole, which ran 1.002 of the instructions but grew the compiler by 10%, and calling the twin from a one-call wrapper that inlining removes keeps one copy of each body.

**Records kept as their fields (step 7),** for a record read only through its fields and for a record parameter whose every call makes the record it passes, brought instructions to 0.240 for `allocation` and 0.583 for `sha256_records`, and left the others at 0.999 or 1.000. CPU time fell to 0.043 (0.041 to 0.046) for `allocation`, whose page faults went from 15,633 to 8 because the records are no longer made, and to 0.927 (0.916 to 0.967) for `sha256_records`, with no change shown for the others or the compiler. A first version also split a parameter whose calls passed a record made elsewhere, and the compiler building `tasks` rose to 1.017, because each such call read every field and pushed it where it had pushed one address; the rule that every call makes the record removed that. Another first version rebuilt every function and took 13% more instructions to build `tasks`; rebuilding only the functions a split or a field read touches brought the pass down to about 1.4%. `sha256_records` still runs 1.97 times the instructions of `sha256_parameters`, because `sha256_rounds` gives back its state whole when the rounds end, so the state stays a record that every round makes. Results that come back as their fields remove that.

**Inlining functions called from one place (step 6),** with unreached functions dropped before code generation, brought instructions down to 0.893 for `sha256_parameters`, 0.949 for `sha256_records` and 0.982 for `sha256_lists`. CPU time fell to 0.885 (0.870 to 0.899) for `sha256_parameters` and 0.897 (0.876 to 0.930) for `sha256_records`. The compiler now runs both passes and still builds `tasks` in 0.966 of the time (0.957 to 0.970), while an empty program takes 0.899 of the instructions because the unused library is no longer generated. Persistent maps keyed by names cost about a thousand instructions per operation, so the pass looks each call up in a table holding only the functions it can inline. The second rule is built in its exact form. A callee whose whole body is one call is inlined at every call site, because its code is that call and nothing is duplicated. It came with step 5 of `core.md`, when `len` on lists became a `core` function that forwards to a counting helper. At the same time an argument that is already a variable stopped being copied into a new one, unless the body binds that name or the variable is a temporary that the raise pass writes back as an expression. Together they took `sha256_parameters` to 0.914 of the instructions, `sha256_records` to 0.993, `sha256_lists` to 0.997 and the compiler building `tasks` to 0.992.

**Byte comparison with `repe cmpsb`** inside the comparison routines replaced `bytes_order` in the prelude, which had spent about 45 instructions per byte. Measuring step 6 exposed it, because every map in the compiler is keyed on names and most of the compiler's time went into those comparisons. `compiler_builds_tasks` dropped to 0.579 of its instructions, even though the count still charges `repe cmpsb` once per byte.

**The IR round trip (step 5)** leaves every benchmark byte for byte as it was. The compiler itself takes 5.3% longer (1.038 to 1.063) and about 340 more pages to build `tasks`, which is the price of lowering and raising every function before any pass pays it back.

**Keeping an operator's left side in `rdx`** while a right side that only uses `rax` and `rcx` runs (step 4) brought instructions to 0.933 for `sha256_parameters`, 0.972 for `sha256_records` and 0.987 for `sha256_lists`. CPU time went to 0.931 (0.876 to 0.975) for `sha256_records` and 0.949 (0.910 to 0.996) for `sha256_parameters`, but `sha256_lists` got slower at 1.010 (1.006 to 1.019) despite running fewer instructions, as it did with the fused comparisons. A general register stack is not built, because step 9 allocates registers on the IR and would replace it.

**Rotations and `byte_at` with their arguments in registers,** with a rotation by a written count emitted as one instruction (step 4), brought instructions to 0.870 for `sha256_parameters`, 0.901 for `compiler_builds_tasks` and 0.950 for `sha256_records`. CPU time fell to 0.869 (0.839 to 0.890) for `sha256_parameters`, 0.913 (0.875 to 0.947) for `sha256_records`, 0.973 (0.965 to 0.990) for `compiler_builds_tasks` and 0.977 (0.970 to 0.988) for `sha256_lists`.

**Moving failure code out of line (step 4)** left the instruction count unchanged, since a passing check now runs one jump not taken instead of one jump taken. CPU time fell to 0.990 for both `sha256_lists` (0.981 to 0.999) and `allocation` (0.986 to 0.998), with no change shown for the others.

**Jumping on the flags when a comparison decides an `if` (step 4),** instead of making a 0 or 1 and testing it, brought instructions to 0.912 for `compiler_builds_tasks`, 0.959 for `sha256_lists` and 0.961 for `allocation`, with the other two at 0.99 or above. CPU time fell to 0.968 (0.957 to 0.981) for `compiler_builds_tasks` and 0.986 (0.962 to 0.998) for `sha256_parameters`, but `sha256_lists` ran slower at 1.016 (1.011 to 1.021) with 4% fewer instructions. That difference is within what code layout alone can do to a program, which is why the layout mode is the next measuring tool to build.

**Simple operands in `rcx` with no push,** and no checks on written shift counts and divisors (step 4), brought instructions to 0.728 for `allocation`, 0.835 for `sha256_parameters`, 0.857 for `sha256_lists`, 0.935 for `sha256_records` and 0.941 for `compiler_builds_tasks`. CPU time fell to 0.882 (0.858 to 0.906) for `sha256_parameters`, 0.904 (0.886 to 0.914) for `sha256_records` and 0.950 (0.940 to 0.957) for `allocation`, with no change shown for `sha256_lists` or the compiler.

**Heap doubling** saved few instructions but a lot of time, bringing CPU time to 0.817 (0.808 to 0.827) for `allocation`, 0.869 (0.857 to 0.880) for `sha256_lists`, 0.927 (0.915 to 0.952) for `compiler_builds_tasks` and 0.983 (0.941 to 0.998) for `sha256_records`. Page faults did not change, because each page is still touched once.

The rotations saved 22,304,000 instructions in both SHA-256 versions, about 38 for each of the 590,400 rotations. The record version still costs 2.3 times the parameter version, which steps 6 and 7 are for.

## Order of work

Each step is its own set of commits, measured on every benchmark, with the full suite run and the compiler reseeded at the end. The benchmarks and `tasks -- bench` are built.

1. **The rest of the measuring.** Paired timing is built as `tasks -- compare`. Counts per class of instruction come with step 4, and the layout mode becomes necessary once a time claim is smaller than the spread `compare` shows with no change at all, which is 2 to 5% today. In this code instruction counts overstate the time saved, because the processor fuses and eliminates much of the push and pop traffic, so a loop of 30 counted instructions runs at about 6 per cycle.
2. **Bit built-ins.** A built-in is only ever an operation the machine has, which is what makes it one of the compiler's primitives in `core.md`, and anything that can be written from them is library code. The four rotations are built and `std/sha256.qdx` uses them. `byte_swap_32`, `byte_swap_64`, `leading_zeros`, `trailing_zeros` and `count_ones` will come when a program needs them, and in the same form, which means a count taken modulo the width where there is one, a result defined for every input including 0, a single instruction where the target has one, and a case whose expected values were worked out independently of qdx. qdx targets x1, which `backend.md` defines as x86-64-v3 with Linux 5.14, so `count_ones`, `leading_zeros` and `trailing_zeros` are each one instruction (`popcnt`, `lzcnt`, `tzcnt`), and each gives a defined result for 0, the width of the word. Recognising the hand-written shift-and-or form instead was rejected, because LLVM's rotate matching needed repeated miscompile fixes and qdx would also need to prove that the count lies between 1 and 31.
3. **The heap.** It is built as doubling with `brk`, which needs no reserved size picked in advance, and it now stops on out of memory where the kernel's refusal used to be ignored. Zeroing on region exit stays for now. Without it `sha256_records` counted half as many instructions but ran only about 10% faster, since `rep stosb` clears many bytes per cycle, and the other benchmarks did not move. Steps 7 and 8 remove most of the records those regions hold, so it gets measured again after them, bearing in mind that dropping it means `raw_alloc` and new bytes must clear whatever they rely on being zero.
4. **The current emitter.** Each expression is compiled for the place its value goes (destination-driven code generation), with constants and locals as direct operands and each comparison fused with its branch. The top of the operand stack lives in registers, failure code for checks sits after the function, and no check is emitted where an operand is a constant that cannot fail.
5. **An IR.** It is built as A-normal form in `compiler/ir`, lowered from the checked tree. It was originally raised back to the checked tree so code generation stayed unchanged until step 9, and the raise pass was deleted once step 9's direct emitter landed. Branches, blocks and regions remain nested terms, so no name needs renaming, and a value bound by `let` and computed by an `if` or `match` acts as the join point. Since values never change, this is already SSA without any construction algorithm.
6. **Inlining with two rules and no constant.** One rule inlines a function with a single call site, and the other inlines a function whose body is one call. Both are built.
7. **Unboxing records.** Records that are only read are kept as their fields, and a record parameter is passed as its fields (worker/wrapper) when every call makes the record it passes, both built. Left is record results that come back as their fields (constructed product results), which needs a function to return more than one word and is built with step 9. A record is unboxed only where doing so never adds an allocation or a read. Because qdx is strict and records have no identity, none of the safety analyses other compilers need for this apply.
8. **Reuse and loops.** Lists are built front to back in constant stack (tail recursion modulo cons), which is built. Left are a dead record overwritten in place wherever the compiler can prove no other name holds it, which was built and did not pay with the old stack emitter, so it returns after step 9, and a loop of regions that keeps only its newest state.
9. **Registers.** Partly built, as `backend.md` sets out: direct IR code generation, intra-function linear scan over eight value registers, register arguments and callee-removes-arguments are built, and `compiler/ir/raise.qdx` is deleted. Left are the x1 start-up check and instruction selection, full eleven-register allocation with fixed frames and join-point coalescing, constructed product results, and re-measuring in-place reuse.
10. **Checks.** A check that an enclosing condition already proves is removed, but only if the counts show that checks matter.
11. **Parallelism.** Deterministic fork-join gives each worker its own heap chunk and joins results in a fixed order, and a parallel reduction only accepts a combiner whose result does not depend on that order.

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
- Destination-driven code generation: Dybvig, Hieb and Butler 1990 <https://legacy.cs.indiana.edu/ftp/techreports/TR302.pdf>
- Join points: Maurer et al., PLDI 2017 <https://www.microsoft.com/en-us/research/publication/compiling-without-continuations/>
- Shrinking inlining: Appel and Jim 1997 <https://www.cs.princeton.edu/~appel/papers/shrink.pdf>
- Worker/wrapper: Gill and Hutton, JFP 2009 <https://www.cs.nott.ac.uk/~pszgmh/wrapper.pdf>; constructed product results: Baker-Finch, Glynn and Peyton Jones, JFP 2004
- Flattening arguments and results: Elsman 2025 <https://elsman.com/pdf/ml25-deep-flattening.pdf>
- Reuse without counts: Mazur et al. 2001 <https://ar5iv.labs.arxiv.org/html/cs/0110037>; tail recursion modulo cons: Bour, Clément and Scherer 2021 <https://arxiv.org/pdf/2102.09823>
- Linear scan on SSA: Wimmer and Franz, CGO 2010; small backends: <https://c9x.me/compile/>, MIR <https://developers.redhat.com/blog/2020/01/20/mir-a-lightweight-jit-compiler-project/>
- Deterministic parallelism: Westrick et al., POPL 2020; Blelloch et al., PPoPP 2012 <https://jshun.csail.mit.edu/determ.pdf>
- E-graph results in Cranelift: <https://www.cfallin.org/blog/2026/04/09/aegraph>; sea of nodes: <https://v8.dev/blog/leaving-the-sea-of-nodes>
