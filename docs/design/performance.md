# Performance

Status: started 17 November 2026. The exact instruction count, `--count-instructions`, is built and documented in `docs/content/tools.md`. Everything below is not built yet.

## Requirements

1. Clean code is never slower than hand-flattened code. A program written with records costs no more instructions than the same program with the records' fields passed one by one.
2. No optimisation changes what a program does, writes or where it stops, on any machine.
3. Every decision is a function of the program alone. No profiling, no learned model, and no number picked by feel: a limit comes from a measured size or from the machine.
4. Everything is built here, as the rest of the compiler is.
5. Every step is measured before and after, and a step that does not pay is dropped.

## Measuring

- **The gate:** the instruction count of each benchmark, from `--count-instructions`. It is exact, so one run is enough and any change is real.
- **What the count misses:** cache misses, branch prediction, page faults and slow instructions such as `div`. `rep` instructions count once per byte, which overstates them. A claim about time is made only with the paired timing harness below.
- **Benchmarks:** each runs with fixed arguments and must print its expected output. Kept permanently:
  - SHA-256 of 64 KB written three ways: with lists (the first version), with a state record and a window record (the clean version), and with 24 parameters (the version in `std`). Requirement 1 is met when the record version costs no more than the parameter version.
  - Allocating a million 8-field records without a region.
  - The compiler building `tasks`.
  - Later: a world step at two sizes, one that fits in cache and one that does not, and ports of the Perceus benchmarks (red-black tree, deriv, nqueens, cfold).
- **Later in this stage:**
  - Counts per class of instruction (push and pop, other loads and stores, branches, calls, `div`, `rep` bytes), so a change in the count can be explained.
  - Paired timing, written in qdx: A and B run in random order per round on one pinned CPU, with the median ratio and a bootstrap interval.
  - A seeded layout mode that pads and reorders functions, never the default build. Layout alone has moved results by 7 to 57% in published studies, so a time claim must beat the spread across seeds.

## Baseline, 17 November 2026

From `tasks -- bench`, documented in `docs/content/tools.md`:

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

Inlining functions called from one place, step 6, with unreached functions dropped before code generation: instructions `sha256_parameters` 0.893, `sha256_records` 0.949, `sha256_lists` 0.982. CPU time `sha256_parameters` 0.885 (0.870 to 0.899), `sha256_records` 0.897 (0.876 to 0.930). The compiler, which now runs both passes, builds `tasks` in 0.966 of the time (0.957 to 0.970), and an empty program in 0.899 of the instructions, since the unused library is no longer generated. Persistent maps keyed by names cost about a thousand instructions an operation, so the pass looks a call up in a table of only the functions it can inline. The second rule, a call whose callee's code is no larger than the call, is not built: the benchmarks' small helpers are each called from one place.

Bytes compared by the comparison routines' own step, with `repe cmpsb`, instead of `bytes_order` in the prelude, which spent about 45 instructions a byte. Found while measuring step 6: every map in the compiler keys on names, so most of its time went there. `compiler_builds_tasks` ran 0.579 of its instructions, and the count still charges `repe cmpsb` once per byte.

The IR round trip, step 5: every benchmark builds byte for byte as before. The compiler itself takes 5.3% longer (1.038 to 1.063) and about 340 more pages to build `tasks`, the price of lowering and raising every function before any pass pays for it.

The left side of an operator kept in `rdx` while a right side that uses only `rax` and `rcx` runs, from step 4: instructions `sha256_parameters` 0.933, `sha256_records` 0.972, `sha256_lists` 0.987. CPU time `sha256_records` 0.931 (0.876 to 0.975), `sha256_parameters` 0.949 (0.910 to 0.996), and `sha256_lists` 1.010 (1.006 to 1.019), slower again with fewer instructions, as with the fused comparisons. A general register stack is not built: step 9 allocates registers on the IR and would replace it.

Rotations and `byte_at` with their arguments in registers, and rotations by a written count as one instruction, from step 4: instructions `sha256_parameters` 0.870, `compiler_builds_tasks` 0.901, `sha256_records` 0.950. CPU time `sha256_parameters` 0.869 (0.839 to 0.890), `sha256_records` 0.913 (0.875 to 0.947), `compiler_builds_tasks` 0.973 (0.965 to 0.990), `sha256_lists` 0.977 (0.970 to 0.988).

Failure code moved out of line, from step 4: the same instruction count, since a passing check now runs one jump not taken where it ran one jump taken. CPU time `sha256_lists` 0.990 (0.981 to 0.999), `allocation` 0.990 (0.986 to 0.998), the others no change shown.

A comparison that decides an `if` jumps on the flags, with no 0 or 1 made and tested, from step 4: instructions new/old `compiler_builds_tasks` 0.912, `sha256_lists` 0.959, `allocation` 0.961, the other two 0.99 or more. CPU time: `compiler_builds_tasks` 0.968 (0.957 to 0.981), `sha256_parameters` 0.986 (0.962 to 0.998), and `sha256_lists` 1.016 (1.011 to 1.021), slower with 4% fewer instructions. That is inside the range code layout alone moves a program, so the layout mode is the next measuring tool to build.

Simple operands in `rcx` with no push, and no checks on written shift counts and divisors, from step 4: instructions new/old `allocation` 0.728, `sha256_parameters` 0.835, `sha256_lists` 0.857, `sha256_records` 0.935, `compiler_builds_tasks` 0.941. CPU time new/old: `sha256_parameters` 0.882 (0.858 to 0.906), `sha256_records` 0.904 (0.886 to 0.914), `allocation` 0.950 (0.940 to 0.957), and no change shown for `sha256_lists` and the compiler.

Heap doubling saved few instructions but much time. CPU time new/old from `tasks -- compare`, with the 95% range: `allocation` 0.817 (0.808 to 0.827), `sha256_lists` 0.869 (0.857 to 0.880), `compiler_builds_tasks` 0.927 (0.915 to 0.952), `sha256_records` 0.983 (0.941 to 0.998). Page faults did not change: each page is still touched once.

The rotations saved 22,304,000 instructions in both SHA-256 versions, about 38 for each of the 590,400 rotations. The record version still costs 2.3 times the parameter version, which steps 6 and 7 are for.

## Order of work

Each step is its own set of commits, measured on every benchmark, with the full suite run and the compiler reseeded at the end. The benchmarks and `tasks -- bench` are built.

1. **Measuring, the rest:** paired timing is built as `tasks -- compare`. Counts per class of instruction come with step 4, and the layout mode when a time claim is smaller than the spread `compare` shows with no change, which is 2 to 5% today. Instruction counts overstate time saved in this code: a loop of 30 counted instructions runs at about 6 per cycle, because the processor fuses and eliminates much of the push and pop traffic.
2. **Bit built-ins:** the four rotations are built, and `std/sha256.qdx` uses them. `byte_swap_32`, `byte_swap_64`, `leading_zeros`, `trailing_zeros` and `count_ones` come when a program needs them, in the same form: a count modulo the width where there is one, a result defined for every input including 0, one instruction where the target has one, and a case whose expected values are worked out apart from qdx. `count_ones` and `leading_zeros` have no instruction in baseline x86-64, so they need a plain sequence until a target level is chosen at build time. Recognising the written shift-and-or form instead was rejected: LLVM's rotate matching needed repeated miscompile fixes, and in qdx it would need a proof that the count is between 1 and 31.
3. **The heap:** built as doubling with `brk`, which needs no reserved size picked in advance, and with a stop on out of memory where the kernel's refusal used to be ignored. Zeroing on region exit stays for now. Without it, `sha256_records` counted half its instructions but ran only about 10% faster, since `rep stosb` clears many bytes per cycle, and the other benchmarks did not change. Steps 7 and 8 remove most of the records those regions hold, so it is measured again after them. Dropping it means `raw_alloc` and new bytes must clear what they rely on being zero.
4. **The current emitter:** each expression compiled for where its value goes (destination-driven code generation), constants and locals as direct operands, a comparison fused with its branch, the top of the operand stack kept in registers, failure code for checks placed after the function, and no check where an operand is a constant that cannot fail.
5. **An IR:** built as A-normal form in `compiler/ir`, lowered from the checked tree and raised back to it, so code generation is unchanged until step 9. The raise is exact: with no pass in between, every program builds byte for byte as before, which is how the lowering is checked. Branches, blocks and regions stay nested terms, so no name needs renaming; a value bound by `let` and computed by an `if` or `match` is the join point, and step 9 makes it explicit as blocks with parameters. Values never change, so that is already SSA without a construction algorithm.
6. **Inlining with two rules and no constant:** a function with one call site, and a call whose callee's code is no larger than the call sequence it replaces, both measured by the emitter.
7. **Unboxing records:** record parameters passed as their fields (worker/wrapper), record results returned in registers (constructed product results), and records that are only read kept as their fields. A record is unboxed only where that never adds an allocation. qdx is strict and records have no identity, so the analyses other compilers need for safety are not needed.
8. **Reuse and loops:** a dead record overwritten in place where the compiler can prove no other name holds it, lists built front to back in constant stack (tail recursion modulo cons), and a loop of regions that keeps only its newest state.
9. **Registers:** arguments in registers, then linear scan on the IR.
10. **Checks:** remove a check that an enclosing condition proves, only if the counts show checks matter.
11. **Parallelism:** deterministic fork-join with a heap chunk per worker and results joined in a fixed order. A parallel reduction accepts only a combiner whose result does not depend on the order.

## Rejected

- **Reference counting** (Perceus, Lean): it needs a count in every block and a test at run time, against the bump heap and regions.
- **E-graphs:** in Cranelift, keeping several forms of a value gained about 0.1%.
- **Sea of nodes:** V8 left it for a plain control-flow graph and halved its compile time.
- **Graph colouring and backtracking register allocators:** 10 to 20% more for thousands of lines more than linear scan.
- **Copy-and-patch, learned inlining, superoptimisation in the compiler:** each needs a tool from outside.
- **Inline assembly:** it ties a program to one target, and the compiler cannot check it.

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
