---
title: Chosen numbers
weight: 6
---

Most numbers in the source are facts: instruction encodings, system call numbers, the layout of an ELF file or a kernel structure, the constants of SHA-256 and BLAKE3. A few are choices, where another value would also work and the code does not say why this one. Each such number is listed here with the reason for its value, or with "no reason recorded" when there is none yet, and with what would make it worth changing. A number derived from something else is listed when the derivation is not obvious from its name. A new chosen number adds a row.

| Number | Where | Value | Reason | Revisit when |
| --- | --- | --- | --- | --- |
| Time a mutant may run | `mutant_timeout_ms` in `compiler/test/mutants` | 1000 ms | A limit relative to each test's own time trades this number for a factor, and a limit counted in instructions costs about 40 times the run, since counting adds three instructions to every instruction, or needs the processor's counters, which WSL2 does not provide. | A test comes near 1 s, or `--mutants` spends noticeable time waiting on mutants that never end. |
| Exit code of a child killed at its time limit on Windows | `killed_status` in `std/sys/process` | 137 | The status Linux gives a child killed with `SIGKILL`, 128 plus 9, so a killed child reads the same on both OSes. Nothing reads it today, since `wait_watched` reports `watch_timed_out()` instead. | Something reads the status of a killed child. |
| Inlining passes | `with_single_calls_inlined` in `compiler/ir/inline` | 2 | Measured on 30 November 2026 against one pass, a bound on the size of a body copied to several callers, and repeating until a pass inlines nothing new. Each was slower than two passes on the compiler or on `blake3`. | Calls become cheap enough that copying large bodies stops paying. |
| Shortest timed sample | `min_timed_ns` in `std/bench` | 10 ms | No reason recorded. | Timed results vary between runs more than their IQR shows. |
| Most iterations in a sample | `auto_scale_iters` in `std/bench` | 100,000,000 | Stops the doubling for a body that takes no measurable time. The value has no reason recorded. | A real benchmark reaches it. |
| Warm-up runs | `default_warmup_runs` in `std/bench` | 3 | No reason recorded. | The first timed samples of a run are slower than the rest. |
| Timed samples | `default_timed_samples` in `std/bench` | 15 | No reason recorded. | The median moves between runs by more than a change being measured. |
| Rounds of an A/B comparison | `bench_compare_rounds` in `compiler/bench` | 30 | No reason recorded. | The interval it gives is too wide to decide a comparison. |
| Noisy timing | `format_timed_rows` in `compiler/bench` | IQR above 5% of the median | No reason recorded. | Results flagged as noisy are steady between runs, or the other way round. |
| Share of each tail | `bench_outside_share` in `compiler/bench` | 40 | Derived: 1/40 is 2.5% outside each end of the interval, which makes it a 95% interval. | Never, while the interval is 95%. |
| Fewest rounds for an interval | `compute_ratio_ci` and `compare_timed_seeds` in `compiler/bench` | 6 | Derived: a 95% interval needs both tails of the binomial distribution to fit within 2.5%, and with fewer than 6 rounds the smallest tail, 1/2 to the power of the rounds, is larger. | Never, while the interval is 95%. |
| Scale of a ratio | `bench_ratio_scale` in `compiler/bench` | 1,000,000 | No reason recorded. | A ratio needs more digits than it shows. |
| Rounds of colour refinement | `wl_max_rounds` in `compiler/check/hash/scc.qdx` | 64 | No reason recorded. | A group of functions that call each other needs more rounds to split. |
| Search for a canonical order | `canonical_budget_limit` in `compiler/check/hash/scc.qdx` | 4096 | No reason recorded. | Two equal groups of functions hash differently. |
| Largest constant shift | `max_const_shift` in `compiler/check/declare/consts/consts.qdx` | 4096 | No reason recorded. | A constant needs a larger shift. |
| Bits in a limb of an exact integer | `limb_bits` in `compiler/source/exact.qdx` | 30 | Derived: a product of two limbs takes 60 bits, so it fits in an `i64` with room for a carry. | Never, while limbs are multiplied in `i64`. |
| Pages of a new stack | `stack_start_pages` in `compiler/codegen/exec/memory/linux` | 2 | No reason recorded. | The stack grows on every run of a typical program. |
| Heap reservation on Windows | `heap_reservation` in `compiler/codegen/exec/memory/windows` | 1 TiB | Addresses cost nothing until committed, and 1 TiB fits comfortably in a 64-bit Windows process's address space. The size itself has no reason recorded. | A program needs a larger heap, or the heap can move to a new reservation. |
| Main stack on Windows | `main_stack_reserve` in `compiler/codegen/exec/memory/windows` | 1 GiB | Stands in for a growing Windows stack until its handler is built, and costs addresses only. The size has no reason recorded. | A growing Windows stack is built, or a program recurses deeper. |
| Where a Windows program is loaded | `image_base` in `compiler/codegen/exec/pe` | `0x140000000` | The address MSVC and LLD give a 64-bit program. The program asks to be moved, and its code holds no absolute address, so Windows may load it anywhere. | Never, while the code holds no absolute address. |
| Process heap on Windows | `process_heap_reserve` and `process_heap_commit` in `compiler/codegen/exec/pe` | 1 MiB and one page | What MSVC and LLD write. qdx code does not use the process heap, but `ntdll.dll` and Windows loader routines may. | A system call the runtime makes runs short of it. |
| One in fixed-point numbers | `fixed_one` in `engine/fixed.qdx` | 65,536 | Sixteen bits after the point. No reason is recorded for the split. | A game needs finer fractions or larger whole numbers. |
