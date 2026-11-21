# Performance

Status: started 17 November 2026, revised 20 November. `--count-instructions` is documented in `docs/content/commands.md`, `tasks -- bench` and `tasks -- compare` in `docs/content/building.md`, and the IR, its passes and the code generator in `docs/content/internals.md`. What is left is below.

## Requirements

1. Clean code is never slower than hand-flattened code. A program written with records costs no more instructions than the same program with the records' fields passed one by one.
2. No optimisation changes what a program does, writes or where it stops, on any machine.
3. Every decision is a function of the program alone. There is no profiling, no learned model and no number picked by feel, so any limit comes from a measured size or from the machine.
4. Everything is built here, as the rest of the compiler is.
5. Every step is measured before and after, and a step that does not pay is dropped.
6. Library code is never slower than the compiler's own code. Comparison, list literals and the rest live in `core`, so a feature never stays in the compiler, or moves into it, for speed. When library code is slower, the optimiser is what changes.

## Measuring

- **The gate** is each benchmark's instruction count from `--count-instructions`. The count is exact, so one run is enough and any change in it is real.
- **The count misses** cache misses, branch prediction, page faults and slow instructions such as `div`, and it overstates `rep` instructions by charging them once per byte. Claims about time are therefore made only with `tasks -- compare`, which gives the median ratio of 30 paired runs with its 95% range.
- **Benchmarks** run with fixed arguments and must print their expected output. These are kept permanently:
  - SHA-256 of 64 KB, written three ways. The first version uses lists, the clean version uses a state record and a window record, and the version in `std/crypto/sha256` passes 24 parameters. Requirement 1 is met when the record version costs no more than the parameter version.
  - Allocating a million 8-field records without a region.
  - The compiler building `tasks`.
  - Later, a world step at two sizes, one that fits in cache and one that does not, along with ports of the Perceus benchmarks (red-black tree, deriv, nqueens and cfold).
- **Still to come** are two measuring tools.
  - Counts per class of instruction (push and pop, other loads and stores, branches, calls, `div` and `rep` bytes), so that a change in the count can be explained.
  - A seeded layout mode that pads and reorders functions, never the default build. Layout alone has moved results by 7 to 57% in published studies, so a time claim must beat the spread across seeds.

## Where it stands

After steps 1 to 4 of `backend.md`, `tasks -- bench` counts these.

| Benchmark | Instructions |
| --- | --- |
| `sha256_lists` | 113,981,454 |
| `sha256_records` | 10,136,699 |
| `sha256_parameters` | 10,537,971 |
| `allocation` | 8,001,501 |
| `compiler_builds_tasks` | 150,272,589 |

`sha256_records` runs 0.96 of the instructions of `sha256_parameters` in this count, and 0.94 of the instructions and 0.86 of the cycles on hashing 16 MiB alone, so requirement 1 is met. The direct backend made the compiler building `tasks` take 1.030 (1.011 to 1.048) of its CPU time, with 5,557 page faults against 5,259, because of the allocator's analysis of each function, while every other benchmark got faster.

**Dropping copies** brought `sha256_records` to 0.872 of the instructions, 158 a byte, and 0.952 of the cycles on hashing 16 MiB alone, with `tasks -- compare` at 0.956 (0.933 to 0.974), and `allocation` to 0.888 of the instructions and 0.927 (0.870 to 0.989) of the time. Each round stored the eight words of the state at its start and read them back into registers under the names that inlining and unboxing had given them, sometimes twice, where reading the state's own names lets the code read them from where they are. `sha256_parameters` ran 0.998 of the instructions in the same cycles. A first version counted every name bound in each function to find the ones bound once, which made the compiler run 1.044 of the instructions building `tasks`. Counting only the names some copy reads brought that to 1.004.

**Slot copies through a free register, and no move from a register to itself,** brought `sha256_records` to 0.933 of the instructions, 181 a byte, and 0.833 of the cycles on hashing 16 MiB alone, and `tasks -- compare` showed 0.773 (0.713 to 0.804). Dropping the moves alone ran 0.933 of the instructions but 1.17 of the cycles. Replacing the same moves with `nop`s of the same size kept the old cycles, and moving all the code by whole cache lines left every placement slow, so the cause was how the loop's own instructions fell, not where the loop sat. The round copied its window between stack slots with 14 pairs of `push` and `pop` on memory, several micro-operations each, and copying each word with one load and one store through a register that the tail call fills later took that sensitivity away. With the register copies, keeping the moves cost 1.10 of the cycles of dropping them. `sha256_parameters` had no free register at that point, so it still copied with `push` and `pop`, and it ran 0.994 of the instructions in the same cycles. Storing one register's value in a frame slot to free it then gave `sha256_parameters` 1.013 of the instructions and 0.899 of the cycles, with `tasks -- compare` at 0.883 (0.863 to 0.906). The others did not change outside noise in either step.

**Records returned as fields (step 4 of `backend.md`)** stopped `sha256_rounds` making a state record each round, because it now gives back the state's eight fields in registers. Hashing 16 MiB alone, `sha256_records` ran 0.847 of the instructions, 194 a byte instead of 230, and 0.928 of the cycles, which puts it at 0.963 of the cycles of `sha256_parameters` while it still runs 1.16 times the instructions. `tasks -- bench` showed 0.456, because the old code ran about 186 bytes of repeated string instructions for each byte hashed, and the count charges each of those bytes as an instruction. `sha256_parameters` ran 0.996 of the instructions in the same cycles, and `sha256_lists` and `allocation` did not change. The first version of the pass made the compiler run 1.081 of the instructions building `tasks` and take 1.077 (1.060 to 1.086) of the time. It judged every function again on each round of its fixed point, started that fixed point over whenever it dropped a function, and repeated its pruning until nothing changed. Judging only functions whose every result could be a record, keeping the counts already found, and making a caller's record only where something needs it whole brought the compiler to 1.023 of the instructions and 1.019 (0.993 to 1.031) of the time, with no more page faults.

**Values computed straight into their register, and making a record or joining bytes losing only five registers (second part of step 3 of `backend.md`),** brought instructions to 0.862 for `sha256_records`, 0.887 for `sha256_parameters`, 0.833 for `allocation`, 0.959 for `sha256_lists` and 0.991 for the compiler building `tasks`. Hashing 1 MiB alone, `sha256_records` fell from 12.12 ms to 10.25 ms (0.846, about 98 MiB/s) and `sha256_parameters` from 9.19 ms to 8.66 ms (0.942, about 116 MiB/s). `tasks -- compare` showed 0.850 (0.815 to 0.945) for `sha256_records`, 0.924 (0.898 to 0.970) for `sha256_parameters`, 0.755 (0.662 to 0.884) for `allocation` and 0.984 (0.968 to 0.996) for `sha256_lists`. The narrow clobber set alone made `sha256_records` run 1.010 of the instructions, because values it kept in registers moved between them, and computing values straight into their register removed those moves with the rest.

**`rcx` and `rdx` for values, and giving up the register of the name that ends last (first part of step 3 of `backend.md`),** brought instructions to 0.974 for `sha256_parameters` and 1.002 for `sha256_records`, leaving the others unchanged. It is the first step that sped up `sha256_parameters`. Hashing 1 MiB alone, it fell from 10.26 ms to 8.88 ms (0.866, about 113 MiB/s), and `tasks -- compare` showed 0.857 (0.825 to 0.886). Before it, every register in a round held a parameter that lives across the whole round, so each short temporary was pushed and read straight back, a store and a load on the chain every round waits for. Now those parameters are read from their frame slots and the temporaries stay in registers. `sha256_records` did not move, because its round makes a state record each time, which constructed product results remove.

**x1 (step 2 of `backend.md`),** with `rorx`, `andn`, `shlx`, `shrx` and `sarx`, brought instructions to 0.941 for `sha256_parameters`, 0.976 for `sha256_records` and 0.989 for `sha256_lists`, and left `allocation` and the compiler unchanged. Hashing 1 MiB alone, `sha256_records` fell from 12.75 ms to 12.16 ms (0.954, about 82 MiB/s) and `tasks -- compare` showed 0.919 (0.885 to 0.929), while `sha256_parameters` again stayed at 10.9 ms. A first version checked the machine before `main` with four `cpuid`, three `brk`, a `uname` and a page fault, an estimated 5 to 10 µs that every run paid for a message only an older machine needs. A `SIGILL` handler replaced it, installed with one `rt_sigaction` measured at 64 ns, and a system call an older kernel lacks reports the same message where it is made.

**Live ranges by branch, self tail calls and 32-bit masks (step 1 of `backend.md`)** brought instructions to 0.802 for `sha256_parameters`, 0.929 for `sha256_records`, 0.960 for `sha256_lists`, and 0.999 for `allocation` and the compiler building `tasks`. Hashing 1 MiB alone, timed as the bench report does with 40 interleaved runs on one core, `sha256_records` fell from 14.10 ms to 12.78 ms (0.906, about 78 MiB/s), while `sha256_parameters` stayed at 10.8 ms (about 95 MiB/s) despite running 202 instructions a byte instead of 252. The instructions it lost were pushes and pops that the processor's stack engine already ran almost for free, and its round is bound by the chain through `a` and `e` and the reads of the window from memory, which steps 2 and 3 address. `tasks -- compare` showed 0.924 (0.896 to 0.946) for `sha256_records` and no change outside noise for the others, and page faults did not move.

## Target

SHA-256 is the benchmark with a known floor. On the machine `docs/bench/sha256-scaling.md` describes, scalar C built with `gcc -O2 -march=x86-64-v3 -mno-sha`, which uses neither SHA instructions nor SIMD and so runs at the level qdx calls x1, hashes 128 MiB at 409 MiB/s in about 38 instructions a byte. That is what the algorithm costs on this machine when nothing is wasted, so it is the target: `sha256_records`, the clean version, at about 40 instructions a byte and within the range `tasks -- compare` shows of 409 MiB/s. The C figure is a measuring stick, taken with the method of the bench report, and nothing of it enters qdx.

Measured on hashing alone, with the input made before the clock starts, `sha256_records` runs 542 instructions a byte at about 70 MiB/s and `sha256_parameters` 252 at about 95 MiB/s. The milestones on the way are these.

1. **The three gaps in the first allocator** (step 1 of `backend.md`) are built. `sha256_parameters` runs 202 instructions a byte at an unchanged 95 MiB/s, and `sha256_records` 504 at about 78 MiB/s, as the result above sets out.
2. **x1** (step 2 of `backend.md`) is built, and brought `sha256_parameters` to 190 instructions a byte and `sha256_records` to 493 at about 82 MiB/s. **All eleven registers** (step 3), most of it built, kept a round's temporaries out of the stack and computes values straight into their registers, bringing `sha256_parameters` to 165 instructions a byte at about 116 MiB/s and `sha256_records` to 426 at about 98 MiB/s.
3. **Records cost what parameters cost,** requirement 1, is met. Records returned as fields (step 4 of `backend.md`) stopped `sha256_rounds` making a state record each round, copying slots through a free register took its loop's time off where its code fell, and dropping copies let the round read the state where it is. `sha256_records` runs 158 instructions a byte at 0.86 of the cycles of `sha256_parameters`, which runs 168.
4. **Scalar C.** The fastest integer code, OpenSSL's, writes its rounds out, so the state moves between registers by renaming and the window sits in 16 stack slots at fixed offsets, and it runs about 43 instructions a byte by its own source and about 555 MB/s on this machine. A copy of `sha256_records` whose block was written out by hand as 64 rounds of plain `let`s, with no window record and no list, ran 149 instructions a byte at 64 KiB against 155, because its small helpers, now called from many places, were no longer inlined and the block made 382 calls. With the helpers written in place it ran 96, of which the block took 56 and the reading of input words 28. The compiler work this calls for comes in three steps, in this order, since each pays only once the one before it is built. The first is the third inlining rule of step 6, then unrolling in step 8, and then fewer register moves, step 6 of `backend.md`. One more is compiler work and stands alone. Every sum is cut to 32 bits by a zero-extending move, 304 of them in each block, and 47 round constants are loaded whole because a 64-bit add cannot take them as 32-bit numbers, where working a masked sum out in 32-bit instructions needs neither, which is step 5 of `backend.md`. The rest of the gap is not compiler work. Input words are read a byte at a time with a bounds check on each byte, which needs the language to say more and is designed apart from this document.

**Reusing a dead record in place (step 8)** was built and dropped. A loop that passes itself a record made from its old one, as `sha256_rounds` does with its state, got a twin with one more parameter saying whether the record it holds was made by the loop and so held by nothing else; when it was, the new fields were written over the old ones, after every value that reads the old fields had been worked out into a `let`. `sha256_records` ran 0.839 of the instructions, because its block region used 128 bytes at most instead of 4,160 and so had less to zero, but 1.209 (1.150 to 1.243) of the CPU time; `sha256_lists` ran 1.055 of the instructions and 0.965 (0.949 to 0.974) of the time, with a seventh fewer page faults. The count charges the zeroing once per byte, which overstates it, while the values that must be worked out before the first write each cost a push and a load in the old stack emitter. It returns as step 7 of `backend.md`, now that those values live in registers.

**Zeroing on region exit** stays for now. Without it `sha256_records` counted half as many instructions but ran only about 10% faster, since `rep stosb` clears many bytes per cycle, and the other benchmarks did not move.

## Order of work

Each step is its own set of commits, measured on every benchmark, with the full suite run and the compiler reseeded at the end. Steps 4, 5 and 6 are built.

1. **The rest of the measuring.** Counts per class of instruction, and the layout mode once a time claim is smaller than the spread `tasks -- compare` shows with no change at all, which is 2 to 5% today.
2. **Bit built-ins.** A built-in is only ever an operation the machine has, which is what makes it one of the compiler's primitives, and anything that can be written from them is library code. The four rotations are built and `std/crypto/sha256` uses them. `byte_swap_32`, `byte_swap_64`, `leading_zeros`, `trailing_zeros` and `count_ones` will come when a program needs them, and in the same form, which means a count taken modulo the width where there is one, a result defined for every input including 0, a single instruction where the target has one, and a case whose expected values were worked out independently of qdx. qdx targets x1, which `docs/content/internals.md` defines as x86-64-v3 with Linux 5.14, so `count_ones`, `leading_zeros` and `trailing_zeros` are each one instruction (`popcnt`, `lzcnt`, `tzcnt`), and each gives a defined result for 0, the width of the word. Recognising the hand-written shift-and-or form instead was rejected, because LLVM's rotate matching needed repeated miscompile fixes and qdx would also need to prove that the count lies between 1 and 31.
3. **The heap.** Doubling with `brk` is built. Zeroing on region exit is measured again once steps 7 and 8 have removed most of the records those regions hold, comparing `rep stosq` and zeroing at allocation with today's `rep stosb`, bearing in mind that dropping it means `raw_alloc` and new bytes must clear whatever they rely on being zero. The 3x scratch the evacuation routine reserves is measured at the same time.
4. **The first emitter.** Built, and replaced by step 9.
5. **An IR.** Built.
6. **Inlining with no constant.** Two rules are built. Left is a third, which inlines a function at every call when its body is no larger than the call that replaces it, measured on the code the code generator makes for each, so the rule still needs no constant. A block whose rounds are written out calls each small helper from many places, so neither built rule applies to them, and without this one unrolling in step 8 gains almost nothing.
7. **Unboxing records.** Records that are only read, record parameters (worker/wrapper) and record results that come back as their fields are built. A record is unboxed only where doing so never adds an allocation or a read. Because qdx is strict and records have no identity, none of the safety analyses other compilers need for this apply.
8. **Reuse and loops.** Filling cells in place is built. Left are, in this order, unrolling, a dead record overwritten in place wherever the compiler can prove no other name holds it, which is step 7 of `backend.md`, and a loop of regions that keeps only its newest state. Unrolling applies to a function that calls itself last and decides whether to go on by matching on a value whose every case the compiler knows, as `sha256_rounds` matches on the 64 round constants. The body is copied once for each case, so a list of 64 gives 64 copies with no test between them, the constant becomes a number in the code, and the record each copy passes to the next, such as the window, is unboxed into names the next copy reads. The list reaches `sha256_rounds` through the parameters of `sha256_block` and `sha256_blocks`, so the compiler must follow a value that every call passes alike through those calls. The number of copies is the length of the value, so no limit is picked. It needs the third rule of step 6 first, without which each copy calls its helpers.
9. **Registers.** Partly built, as `backend.md` sets out.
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
- Constructed product results: Baker-Finch, Glynn and Peyton Jones, JFP 2004
- Flattening arguments and results: Elsman 2025 <https://elsman.com/pdf/ml25-deep-flattening.pdf>
- Reuse without counts: Mazur et al. 2001 <https://ar5iv.labs.arxiv.org/html/cs/0110037>
- Deterministic parallelism: Westrick et al., POPL 2020; Blelloch et al., PPoPP 2012 <https://jshun.csail.mit.edu/determ.pdf>
- E-graph results in Cranelift: <https://www.cfallin.org/blog/2026/04/09/aegraph>; sea of nodes: <https://v8.dev/blog/leaving-the-sea-of-nodes>
