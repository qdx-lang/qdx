# SHA-256 benchmark (`8fc9b42`, `3eaa2a4`, `56c2c61`, `6264cc3`)

This report follows how the compiler's optimisations changed SHA-256 speed and memory use, from the first performance baseline at `8fc9b42` to the register backend at `56c2c61`, and through the finished backend, `u32` types, loop regions and `P3b` at `6264cc3`.

Every time, instruction count and memory figure below covers the call to `sha256()` alone. The input buffer is made before the clock starts, and the digest is formatted and printed after it stops.

## Commits and variants

- `8fc9b42`, 17 November, is the baseline before the performance work. Rotations were written as shifts and ors, the heap grew a page at a time, and the code generator worked on a stack, with no IR and no inlining.
- `3eaa2a4`, 18 November, added rotation built-ins, a heap that doubles, faster stack code, the ANF IR and inlining of functions called once.
- `56c2c61`, 20 November, added record unboxing for read-only records with a worker and wrapper, list building in constant stack (TRMC), code generation straight from the IR, register allocation inside a function, and arguments passed in registers.

Each commit runs three versions of the same algorithm.

- `sha256_parameters` in `std/sha256.qdx` passes all 24 words of state and message schedule as separate parameters, flattened by hand.
- `sha256_records` keeps them in `sha256_state` and `sha256_window` records, as the code would be written without tuning. `docs/design/performance.md` sets the goal that it runs as fast as `sha256_parameters`.
- `sha256_lists` builds new lists on every round and uses no regions.

## Summary at 1 MiB

| Variant | `8fc9b42` | `3eaa2a4` | `56c2c61` | Against `8fc9b42` | Against `3eaa2a4` |
| --- | --- | --- | --- | --- | --- |
| `sha256_parameters` | 33.30 ms (30.0 MiB/s)<br>842 inst/byte | 12.47 ms (80.2 MiB/s)<br>301 inst/byte | 10.48 ms (95.4 MiB/s)<br>252 inst/byte | 3.18× faster<br>3.34× fewer inst | 1.19× faster<br>1.19× fewer inst |
| `sha256_records` | 39.14 ms (25.6 MiB/s)<br>1,503 inst/byte | 16.64 ms (60.1 MiB/s)<br>952 inst/byte | 13.75 ms (72.7 MiB/s)<br>542 inst/byte | 2.85× faster<br>2.77× fewer inst | 1.21× faster<br>1.76× fewer inst |
| `sha256_lists` | 283.87 ms (3.5 MiB/s)<br>2,757 inst/byte | 247.73 ms (4.0 MiB/s)<br>2,193 inst/byte | 226.74 ms (4.4 MiB/s)<br>2,027 inst/byte | 1.25× faster<br>1.36× fewer inst | 1.09× faster<br>1.08× fewer inst |

`sha256_parameters` went from about 30 MiB/s to 87 to 95 MiB/s of wall time, or 97 to 100 MiB/s of user time, and `sha256_records` went from about 25 MiB/s to 68 to 74 MiB/s. Record unboxing cut the temporary bytes `sha256_records` allocates in each block by three, from 12,480 to 4,160, which brought its instruction count from 3.16 to 2.15 times that of `sha256_parameters`. The work per byte stays flat from 64 KiB to 4 GiB.

One change cost memory. At `56c2c61`, `std/sha256.qdx` wraps the whole hash in a `region`, so only 48 bytes stay on the heap when `sha256()` returns, where the input's size stayed before. Leaving that region zeroes scratch space three times the size of what it holds, though, so the peak is higher than before, as [section 3](#3-memory-and-regions) shows.

## 1. Speed from 64 KiB to 4 GiB

Times are wall-clock time inside `sha256(data)` on one pinned core. They are medians of 30 interleaved runs at 64 KiB, 21 at 1 MiB and 3 at 128 and 256 MiB, and single runs from 1 to 4 GiB.

### `sha256_parameters`

| Input | `8fc9b42` | `3eaa2a4` | `56c2c61` wall | `56c2c61` user | `56c2c61` against `8fc9b42` | `56c2c61` against `3eaa2a4` |
| --- | --- | --- | --- | --- | --- | --- |
| 64 KiB | 2.230 ms (28.0 MiB/s) | 0.791 ms (79.0 MiB/s) | 0.693 ms (90.2 MiB/s) | 0.685 ms (91.2 MiB/s) | 3.22× | 1.14× |
| 1 MiB | 33.30 ms (30.0 MiB/s) | 12.47 ms (80.2 MiB/s) | 10.48 ms (95.4 MiB/s) | 10.55 ms (94.8 MiB/s) | 3.18× | 1.19× |
| 128 MiB | 4.202 s (30.5 MiB/s) | 1.600 s (80.0 MiB/s) | 1.400 s (91.4 MiB/s) | 1.288 s (99.4 MiB/s) | 3.00× | 1.14× |
| 256 MiB | 8.787 s (29.1 MiB/s) | 3.227 s (79.3 MiB/s) | 2.893 s (88.5 MiB/s) | 2.659 s (96.3 MiB/s) | 3.04× | 1.12× |
| 1 GiB | 34.623 s (29.6 MiB/s) | 12.938 s (79.1 MiB/s) | 11.756 s (87.1 MiB/s) | 10.527 s (97.3 MiB/s) | 2.95× | 1.10× |
| 2 GiB | not run | 26.116 s (78.4 MiB/s) | 22.807 s (89.8 MiB/s) | 20.391 s (100.4 MiB/s) | not run | 1.15× |
| 4 GiB | not run | 51.252 s (79.9 MiB/s) | not run, needs 20 GiB of RAM | not run | not run | not run |

From 128 MiB to 2 GiB, `56c2c61` hashes at 96 to 100 MiB/s of user time. Page faults in the kernel when the outer region ends, 1.25 s at 1 GiB and 2.61 s at 2 GiB, bring the wall rate down to 87 to 91 MiB/s.

### `sha256_records`

| Input | `8fc9b42` | `3eaa2a4` | `56c2c61` | `56c2c61` against `8fc9b42` | `56c2c61` against `3eaa2a4` | Extra time over `sha256_parameters` at `56c2c61` |
| --- | --- | --- | --- | --- | --- | --- |
| 64 KiB | 2.563 ms (24.4 MiB/s) | 1.082 ms (57.8 MiB/s) | 0.912 ms (68.5 MiB/s) | 2.81× | 1.19× | 31.6% |
| 1 MiB | 39.14 ms (25.6 MiB/s) | 16.64 ms (60.1 MiB/s) | 13.75 ms (72.7 MiB/s) | 2.85× | 1.21× | 31.2% |
| 128 MiB | 5.197 s (24.6 MiB/s) | 2.192 s (58.4 MiB/s) | 1.837 s (69.7 MiB/s) | 2.83× | 1.19× | 31.2% |
| 256 MiB | 10.007 s (25.6 MiB/s) | 4.479 s (57.2 MiB/s) | 3.782 s (67.7 MiB/s) | 2.65× | 1.18× | 30.7% |
| 1 GiB | not run | 17.116 s (59.8 MiB/s) | 13.842 s (74.0 MiB/s) | not run | 1.24× | 17.7% |
| 2 GiB | not run | 33.900 s (60.4 MiB/s) | 29.488 s (69.5 MiB/s) | not run | 1.15× | 29.3% |
| 4 GiB | not run | not run | 58.849 s (69.6 MiB/s) | not run | not run | not run |

### `sha256_lists`

| Input | `8fc9b42` | `3eaa2a4` | `56c2c61` | `56c2c61` against `8fc9b42` |
| --- | --- | --- | --- | --- |
| 64 KiB | 18.38 ms (3.4 MiB/s) | 15.78 ms (4.0 MiB/s) | 14.46 ms (4.3 MiB/s) | 1.27× |
| 1 MiB | 283.87 ms (3.5 MiB/s) | 247.73 ms (4.0 MiB/s) | 226.74 ms (4.4 MiB/s) | 1.25× |

`sha256_lists` stays about 20 times slower because it allocates about 501 MiB of list cells for each MiB of input with no regions, and nearly half its time goes to the kernel faulting in new pages.

## 2. Instructions

These counts come from `--count-instructions`, minus a binary that only builds the input. The counter gives the same number on every run, so they carry no noise. It charges a repeated string instruction such as `rep stosb` once per byte.

| Input | Variant | `8fc9b42` | `3eaa2a4` | `56c2c61` | Per byte at `56c2c61` | Against `8fc9b42` |
| --- | --- | --- | --- | --- | --- | --- |
| 64 KiB | `sha256_parameters` | 55,230,492 | 19,750,616 | 16,559,020 | 252.67 | 3.34× |
| 64 KiB | `sha256_records` | 98,582,895 | 62,440,841 | 35,563,048 | 542.65 | 2.77× |
| 64 KiB | `sha256_lists` | 180,882,646 | 143,829,904 | 132,959,534 | 2,028.80 | 1.36× |
| 1 MiB | `sha256_parameters` | 882,721,452 | 315,584,216 | 264,484,780 | 252.23 | 3.34× |
| 1 MiB | `sha256_records` | 1,575,725,055 | 998,003,081 | 568,355,368 | 542.03 | 2.77× |
| 1 MiB | `sha256_lists` | 2,891,319,436 | 2,299,037,584 | 2,125,274,414 | 2,026.82 | 1.36× |
| 16 MiB | `sha256_parameters` | 14,122,576,812 | 5,048,921,816 | 4,231,296,940 | 252.20 | 3.34× |
| 16 MiB | `sha256_records` | 25,209,999,615 | 15,966,998,921 | 9,093,032,488 | 541.99 | 2.77× |

`sha256_records` ran 1.79 times the instructions of `sha256_parameters` at `8fc9b42`, when rotations written in software slowed both. At `3eaa2a4` the ratio grew to 3.16, because rotation built-ins and inlining sped up `sha256_parameters` and left the record allocations of `sha256_records` exposed. At `56c2c61` it fell to 2.15, because unboxing removed every `sha256_window` allocation from the inner loop. What remains is the `sha256_state` that `sha256_rounds` allocates on each round, since a function returns only one word.

## 3. Memory and regions

### Temporary bytes in each 64-byte block

Measured with `--profile-regions`.

| Commit | Variant | Peak inside one block | Total temporary bytes for 16 MiB | Kept per block |
| --- | --- | --- | --- | --- |
| `8fc9b42`, `3eaa2a4` | `sha256_parameters` | 128 B | 32.0 MiB | 64 B |
| `8fc9b42`, `3eaa2a4` | `sha256_records` | 12,480 B (97.5×) | 3.05 GiB | 64 B |
| `56c2c61` | `sha256_parameters` | 128 B | 32.0 MiB, and 16.0 MiB in the outer region, of which 48 B are kept | 64 B, freed at the end |
| `56c2c61` | `sha256_records` | 4,160 B (32.5×) | 1.02 GiB | 64 B |

Unboxing removed the 16-field `sha256_window` record from `sha256_records`, 128 B over 65 rounds or 8,320 B a block, which leaves the 8-field `sha256_state`, 64 B over 65 rounds or 4,160 B a block.

### Heap growth during `sha256()`

| Input | Commit and variant | `brk` calls | Heap kept after | RAM newly touched | Peak RSS of the process |
| --- | --- | --- | --- | --- | --- |
| 128 MiB | `8fc9b42` `parameters` | 32,769, one per 4 KiB page | 128.0 MiB | 128.0 MiB (32,770 faults) | 384 MiB |
| 128 MiB | `3eaa2a4` `parameters` | 0, the heap had already doubled | 128.0 MiB | 128.0 MiB (32,770 faults) | 384 MiB |
| 128 MiB | `56c2c61` `records` | 0 | 128.0 MiB | 128.0 MiB (32,773 faults) | 384 MiB |
| 128 MiB | `56c2c61` `parameters` | 1 | 48 B | 384.0 MiB (98,307 faults) | 640 MiB |
| 1 GiB | `3eaa2a4` `parameters` | 0 | 1.00 GiB | 1.00 GiB (262,146 faults) | 3.00 GiB |
| 1 GiB | `56c2c61` `records` | 0 | 1.00 GiB | 1.00 GiB (262,149 faults) | 3.00 GiB |
| 1 GiB | `56c2c61` `parameters` | 1 | 48 B | 3.00 GiB (786,435 faults) | 5.00 GiB |
| 2 GiB | `3eaa2a4` `parameters` | not traced | 2.00 GiB | 2.00 GiB (524,289 faults) | 6.00 GiB |
| 2 GiB | `56c2c61` `records` | not traced | 2.00 GiB | 2.00 GiB (524,293 faults) | 6.00 GiB |
| 2 GiB | `56c2c61` `parameters` | not traced | 48 B | 6.00 GiB (1,572,867 faults) | 10.00 GiB |
| 4 GiB | `3eaa2a4` `parameters` | not traced | 4.00 GiB | 4.00 GiB (1,048,578 faults) | 12.00 GiB |
| 4 GiB | `56c2c61` `records` | not traced | 4.00 GiB | 4.00 GiB (1,048,582 faults) | 12.00 GiB |
| 4 GiB | `56c2c61` `parameters` | not run | not run | would touch 12 GiB, for 20 GiB of RSS | more than the 15.5 GiB of RAM |

No run called `mmap`, since all heap growth goes through `brk`, and no run up to 4 GiB used swap.

### Why `sha256_parameters` at `56c2c61` keeps 48 B but peaks higher

The doubling heap removed the page-at-a-time growth, so the 32,769 `brk` calls at `8fc9b42` became 0 or 1 from `3eaa2a4` on. `sha256_blocks` still runs one `region` for each 64-byte block and keeps the 64-byte `sha256_state` it returns, so over an input of `S` bytes the kept states add up to `S` bytes.

Between `3eaa2a4` and `56c2c61`, `std/sha256.qdx` wrapped the whole of `sha256()` in an outer `region`, which frees those `S` bytes when the hash returns and keeps only the 48-byte digest. When a region that returns heap data ends, though, the routine that copies the result out allocates scratch space three times the size of what the region allocated and zeroes all of it (`compiler/codegen/regions.qdx`, item `P3b`). Leaving the outer region therefore touches `3 × S` bytes. At 2 GiB that is 6 GiB inside `sha256()` and 4 GiB for the input, a 10 GiB peak, and at 4 GiB it would need 20 GiB, more than the machine's 15.5 GiB. `sha256_records` has no outer region, so it peaks at `3 × S` in all, 12 GiB at 4 GiB, and finishes 4 GiB in 58.85 s.

## 4. Why `56c2c61` gained only 10 to 20% over `3eaa2a4`

On the same processor, scalar C built with `gcc -O2 -march=x86-64-v3 -mno-sha`, which uses neither the SHA instructions nor SIMD, hashes 128 MiB in 0.313 s, or 408.9 MiB/s. `56c2c61` runs at 91 to 95 MiB/s, about 99 MiB/s of user time, which is about 4.3 times slower than that C and only 10 to 19% faster than the 80 MiB/s of `3eaa2a4`, although it added code generation from the IR, linear-scan allocation and register arguments. Reading the machine code of `sha256_rounds` and trying fixes in a separate copy of the compiler showed three causes in the first version of `compiler/codegen/emit.qdx`.

1. Clobbers were found without regard to branches. `sha256_rounds` ends in `match constants { nil() => sha256_state(...), cons(...) => ... }`, and the `nil()` arm allocates a `sha256_state`, which clobbers registers. That arm is walked before `cons(...)`, so the live ranges of all 10 register parameters (`a` to `h`, `w0` and `w1`) seemed to cross the clobber, and each was spilled to the stack on every round, giving 245 instructions and 75 `[rbp]` accesses a round.
2. A self tail call with more than eleven arguments went through the stack. `sha256_rounds` takes 25 parameters, and on every round `56c2c61` pushed all 25, popped 14 into `[rbp+...]` and 11 into registers, jumped to the top and pushed 10 of those registers again.
3. `x & 0xffffffff` became a 10-byte `movabs rcx, 0xffffffff` and an `and rax, rcx`, five times a round, where a 2-byte `mov eax, eax` does the same.

The copy with all three fixes passed the test suite, recorded at the time as 618/619, and built itself in three stages.

| Measure | `56c2c61` | Copy with the fixes | Change |
| --- | --- | --- | --- |
| `sha256_parameters` loop | 245 inst/round | 183 inst/round | -25% |
| `sha256_parameters` at 64 KiB, counted | 16,708,864 (252 inst/B) | 13,389,338 (202 inst/B) | -19.9% |
| `sha256_parameters` at 1 MiB, wall | 10.10 ms (99.0 MiB/s) | 9.06 ms (110.4 MiB/s) | +11.5% |
| `sha256_parameters` at 128 MiB, wall and user | 95.8 and 99.3 MiB/s | 104.9 and 109.4 MiB/s | +9.5 to 10.2% |
| `sha256_records` at 128 MiB, wall | 71.3 MiB/s | 81.7 MiB/s | +14.6% |

### The gap to scalar C at that point

With the fixes, `sha256_parameters` still ran about 202 instructions a byte, where `gcc -O2` runs about 38. The processor hides much of the cost of pushes and pops to the stack, so removing 20% of them saved only 10 to 14% of the time. The remaining gap of about 3.7 times came from both the backend and the way the qdx source represents the algorithm.

In the backend, only 8 registers were allocated, and with `a` to `g` held in them a single register was left for temporaries, which were spilled with `push` and `add rsp`. The plan was to give values `rax`, `rcx` and `rdx`, use fixed frames made with `sub rsp, N`, jump into the allocated registers on a self tail call, and use the x1 instructions `rorx`, `shrx` and `andn`. `sha256_records` needs returns in several registers (the register backend, step 4) so that `sha256_rounds` stops allocating a `sha256_state` on every round. Loop regions (`performance.md`, step 8) and the zeroing on region exit (`P3b`) account for the heap growth across blocks, the fivefold peak RAM and about 10% of time in page faults.

In the source, a 16-word window passed through 25 recursive parameters copies 14 stack words on every round, 28 memory operations a round and 1,792 a block, where C indexes a flat `uint32_t w[64]` and copies nothing. The 64 round constants are walked as a linked list on the heap, input words are read a byte at a time with bounds checks instead of with 32-bit loads, and `next_word` runs on all 64 rounds instead of 48.

## 5. After step 1 of the register backend (20 Nov)

Step 1 of the register backend built the three fixes tried in section 4 into the compiler. A value read only in one arm of a `match` or `if` now keeps its register across a call in another arm, and a self tail call with more than eleven arguments moves them straight into place as one parallel move. `x & 0xffffffff` became one 32-bit move. The table measures hashing alone, against the commit before it.

| Variant | Instructions (`64 KiB`) | Per byte | `1 MiB` pure time | Throughput |
| --- | --- | --- | --- | --- |
| `sha256_parameters` | 16,708,864 → **13,411,436** (0.802) | 252 → **202** | 10.83 → 10.88 ms | ~95 MiB/s (unchanged) |
| `sha256_records` | 35,712,891 → **33,211,888** (0.929) | 543 → **504** | 14.10 → **12.78 ms** (0.906) | 71 → **78 MiB/s** |
| `sha256_lists` | 133,109,377 → **127,842,924** (0.960) | 2,029 → 1,949 | not timed | not timed |

Times are medians of 40 interleaved runs at `1 MiB` on one pinned core, minus a setup-only binary (1.96 ms). Page faults and region totals did not change.

`sha256_parameters` lost a fifth of its instructions but no time. Its tail call now moves the window slot to slot with `push`/`pop` on memory instead of pushing all 25 arguments, but the instructions removed were pushes and pops that the processor's stack engine already ran almost for free. Each round is bound by the dependency chain through `a` and `e` and by the reads of the window from memory, which x1 (`rorx`, `andn`) and all eleven registers (steps 2 and 3 of the register backend) address. `sha256_records` gained 9%, because its rounds kept values in registers across the record its `nil` arm makes.

### Step 2, x1

Step 2 made programs need an x1 machine, stopping with a message from a `SIGILL` handler on an older one, and use `rorx` for rotations by a written count, `andn` for `~a & b`, and `shlx`, `shrx` and `sarx` for shifts by a count in a register.

| Variant | Instructions (`64 KiB`) | Per byte | `1 MiB` pure time | Throughput |
| --- | --- | --- | --- | --- |
| `sha256_parameters` | 13,411,436 → **12,624,236** (0.941) | 202 → **190** | 10.88 → 10.91 ms | ~95 MiB/s (unchanged) |
| `sha256_records` | 33,211,888 → **32,424,688** (0.976) | 504 → **493** | 12.75 → **12.16 ms** (0.954) | 78 → **82 MiB/s** |
| `sha256_lists` | 127,842,924 → **126,530,924** (0.989) | 1,949 → 1,929 | not timed | not timed |

Measured as above. Installing the handler costs each process one `rt_sigaction`, 64 ns. `sha256_parameters` again lost instructions but no time, which points at the same limit, the chain through `a` and `e` and the window kept in memory.

### Step 3, first part

The allocator gave `rcx` and `rdx` to values wherever no operation needs them as scratch, and when the registers run out, the value whose life ends last now gives up its register instead of the newest one.

| Variant | Instructions (`64 KiB`) | Per byte | `1 MiB` pure time | Throughput |
| --- | --- | --- | --- | --- |
| `sha256_parameters` | 12,624,236 → **12,298,286** (0.974) | 190 → **186** | 10.26 → **8.88 ms** (0.866) | 97 → **113 MiB/s** |
| `sha256_records` | 32,424,688 → 32,490,288 (1.002) | 493 → 494 | 11.58 → 11.64 ms | ~86 MiB/s (unchanged) |

Measured as above, against the commit before it on the same day. The machine ran these old builds faster than in the earlier sections, so the ratios matter more than the absolute times. This is the first step that sped up `sha256_parameters`. Every register in a round had held a parameter live across the whole round, so each short temporary was pushed and read straight back, a store and a load on the chain the round waits for. Now those parameters are read from their frame slots and the temporaries stay in registers.

### Step 3, second part

Most values are now computed straight into the register they were given instead of in `rax` and moved, and making a record or joining bytes loses only the five registers the allocation routine writes.

| Variant | Instructions (`64 KiB`) | Per byte | `1 MiB` pure time | Throughput |
| --- | --- | --- | --- | --- |
| `sha256_parameters` | 12,298,286 → **10,920,517** (0.888) | 186 → **165** | 9.19 → **8.66 ms** (0.942) | 109 → **116 MiB/s** |
| `sha256_records` | 32,490,288 → **28,029,319** (0.863) | 494 → **426** | 12.12 → **10.25 ms** (0.846) | 83 → **98 MiB/s** |
| `sha256_lists` | 126,530,924 → **121,394,473** (0.959) | 1,929 → 1,850 | not timed | not timed |

Measured as above, against the commit before it. `sha256_records` gained the most, because each of its rounds read fields and made values that all passed through `rax` before.

### Step 3, third part

Every branch of an `if` or `match` whose value has a register now ends with its value in that register, and the fields an arm binds take registers. That put the new window word of `sha256_parameters` in `rcx`, which closed its tail call's moves into one circle through `rcx`, the window slots, `r12` and `r11`. The move code broke the circle by saving `rcx`, whose value goes to a slot, so each round paid a store and a memory to memory copy and ran 5% slower with no fewer instructions. It now saves a register whose value goes only to registers, which costs one store and one load.

| Variant | Instructions (`64 KiB`) | Time, `tasks -- compare` |
| --- | --- | --- |
| `sha256_parameters` | 10,920,517 → **10,854,059** (0.994) | 1.013 and 1.006, both intervals including 1 |
| `sha256_records` | 28,029,319 → **27,569,261** (0.984) | **0.959** and **0.960** |
| `sha256_lists` | 121,394,473 → **117,720,013** (0.970) | **0.973** and **0.974** |

The times are new over old from two runs of `tasks -- compare` against the commit before it, which times the suite's own input sizes, not the 1 MiB wrapper of the earlier sections. Building `tasks` took 1.5% fewer instructions and the same time.

### Step 3, the circle without memory

Hardware counters showed what `tasks -- compare` could not resolve. The round still saved `r11` with a push and read it back into `rcx`, which carries the next round's `h`, and `h` is the first value that round adds. The move code now leaves for last a move into a register that no other move reads from a slot that no other move writes, here `rdx`, and breaks the circle through that register, with two register moves and no memory. The instruction count is the same as before, since a push and a load became two moves.

| Variant, 16 MiB | Cycles before the third part | Cycles after the third part | Cycles now |
| --- | --- | --- | --- |
| `sha256_parameters` | 869.5M (867.5 to 873.0M) | 895.1M (891.3 to 897.4M) | **868.6M** (845.9 to 881.6M) |
| `sha256_records` | 951.3M (941.8 to 952.5M) | 905.8M (892.4 to 936.0M) | **901.7M** (893.2 to 959.1M) |

These are medians of 7 interleaved runs of each build at 16 MiB, with the least and greatest in brackets, read from the processor's own counters. The third part had made `sha256_parameters` 2.9% slower in cycles, with fewer instructions retired, and the change gives that back while `sha256_records` keeps its 5% gain.

### One frame per function

Each function now reserves its slots with one `sub rsp` at entry and stores its locals there, so a self tail call jumps past the reservation and no block removes anything when it ends. The instructions are `tasks -- bench` at 64 KiB, against the commit before it, and the cycles are medians of interleaved runs read from the processor's counters as in the last section, at 16 MiB for `sha256_parameters`, 4 MiB for `sha256_records` and 128 KiB for `sha256_lists`.

| Variant | Instructions (`64 KiB`) | Cycles before | Cycles after |
| --- | --- | --- | --- |
| `sha256_parameters` | 10,854,059 → **10,719,410** (0.987) | 879.7M (858.7 to 887.6M) | 864.5M (860.0 to 873.7M) |
| `sha256_records` | 27,569,261 → **27,434,613** (0.995) | 227.2M (224.2 to 228.5M) | 231.0M (229.2 to 232.4M) |
| `sha256_lists` | 117,720,013 → **114,440,665** (0.972) | 251.0M (242.3 to 253.2M) | 254.9M (245.6 to 257.5M) |

`sha256_records` ran 1.7 to 2.1% more cycles in three recordings, although its loop does the same work, with stores in place of pushes. Giving every frame offset its one-byte form, which changed nothing but the encoding, made `sha256_parameters` 25% slower, so on this machine where the loop's code lands can matter more than the change measured, and that experiment was not kept. The allocation benchmark gained the most, 10% of its instructions and 12 to 23% of its cycles.

### Loops on a cache line

The code now starts on a cache line, and each function that calls itself last is placed so that the point its tail call jumps to starts one, with padding that never runs. No instruction count changed. Cycles are medians of 9 interleaved runs at the sizes of the section before.

| Variant | Cycles before | Cycles after |
| --- | --- | --- |
| `sha256_parameters` | 852.5M (845.5 to 860.7M) | 855.6M (849.5 to 869.9M) |
| `sha256_records` | 231.1M (228.6 to 237.9M) | **226.1M** (223.7 to 227.4M) |
| `sha256_lists` | 255.9M (244.4 to 258.9M) | 252.5M (245.5 to 253.3M) |

`sha256_records` got back the 2% that the frame had cost it, and the others moved within their spread. The compiler grew by 2%, from 1,000,750 to 1,021,422 bytes.

### Frame offsets in one byte

With the loops on a cache line, every frame offset within 128 bytes of `rbp` now takes one byte instead of four, the change that had made `sha256_parameters` 25% slower before the alignment. No benchmark moved outside its spread, `sha256_parameters` ran 861.6M cycles against 862.2M, and the compiler shrank by 9%, from 1,021,422 to 930,863 bytes. So the earlier loss came from where the loop fell, not from the encoding.

The target in `docs/design/performance.md` is scalar C on this machine, about 38 instructions a byte and 409 MiB/s.

## 6. Current state at `6264cc3` (24 Nov)

Between `56c2c61` and `6264cc3`, the compiler landed the rest of the register backend (records returned as fields, masked 32-bit sums, fewer register moves, matching in place, union results in registers, stopping paths last, general tail calls), the third inlining rule, unrolling over fixed values and written shapes, loop regions, `P3b` (no clearing on region exit and 2x scratch), fixed-width `u32` integers with `u32_be_at` and `rotate_right`, and `P1a` instruction-class counts.

### Speed from 64 KiB to 1 GiB

Pure `sha256(data)` wall-clock time on logical processor 0 (`taskset -c 0`), medians of 21 interleaved runs at 64 KiB, 15 at 1 MiB, 7 at 16 MiB, 3 at 128 and 256 MiB, and single runs at 1 GiB.

| Input | `sha256_parameters` | `sha256_records` | `sha256_lists` | `parameters` vs `8fc9b42` | `records` vs `8fc9b42` |
| --- | --- | --- | --- | --- | --- |
| 64 KiB | 0.205 ms (304.9 MiB/s) | 0.216 ms (289.2 MiB/s) | 3.088 ms (20.2 MiB/s) | 10.9× | 11.9× |
| 1 MiB | 3.216 ms (311.0 MiB/s) | 3.365 ms (297.1 MiB/s) | 49.607 ms (20.2 MiB/s) | 10.4× | 11.6× |
| 16 MiB | 52.527 ms (304.6 MiB/s) | 53.674 ms (298.1 MiB/s) | not run | — | — |
| 128 MiB | 404.580 ms (316.4 MiB/s) | 425.176 ms (301.1 MiB/s) | not run | 10.4× | 12.2× |
| 256 MiB | 813.716 ms (314.6 MiB/s) | 839.671 ms (304.9 MiB/s) | not run | 10.8× | 11.9× |
| 1 GiB | 3.260 s (314.1 MiB/s) | 3.305 s (309.9 MiB/s) | not run | 10.6× | — |

Both `sha256_parameters` (314–316 MiB/s) and `sha256_records` (301–310 MiB/s) now hold flat throughput all the way to 1 GiB, reaching **77% of scalar C** (`408.9 MiB/s` with `gcc -O2 -march=x86-64-v3 -mno-sha`) and over **10× to 12×** faster than the `8fc9b42` baseline. `sha256_lists` jumped 4.6× over `56c2c61` (from 4.4 to 20.2 MiB/s) thanks to unrolling over written shapes and matching in place.

### Pure instruction counts and `P1a` class breakdown

Measured with `--count-instructions`, minus a setup-only binary that only builds the input.

| Input | Variant | Pure instructions | Per byte | `push_pop` | `mem` | `branch` | `call` | `div` | `rep` |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 64 KiB | `sha256_parameters` | 3,918,496 | 59.79 | 80,638 | 707,355 | 44,356 | 22,801 | 3 | 139,819 |
| 64 KiB | `sha256_records` | 3,893,533 | 59.41 | 80,944 | 889,319 | 44,567 | 22,961 | 3 | 141,152 |
| 64 KiB | `sha256_lists` | 38,793,641 | 591.94 | 1,079,280 | 8,332,842 | 7,147,820 | 351,982 | 2 | 67,288 |
| 1 MiB | `sha256_parameters` | 62,562,976 | 59.66 | 1,278,718 | 11,290,395 | 704,836 | 360,721 | 3 | 2,228,779 |
| 1 MiB | `sha256_records` | 62,107,933 | 59.23 | 1,279,024 | 14,191,079 | 705,047 | 360,881 | 3 | 2,230,112 |
| 1 MiB | `sha256_lists` | 620,000,681 | 591.28 | 17,238,000 | 133,178,922 | 114,253,100 | 5,620,462 | 2 | 1,050,328 |
| 16 MiB | `sha256_parameters` | 1,000,874,656 | 59.66 | 20,447,998 | 180,619,035 | 11,272,516 | 5,767,441 | 3 | 35,652,139 |
| 16 MiB | `sha256_records` | 993,538,333 | 59.22 | 20,448,304 | 227,019,239 | 11,272,727 | 5,767,601 | 3 | 35,653,472 |

`sha256_records` now runs **fewer instructions per byte (59.22)** than hand-flattened `sha256_parameters` (**59.66**), meeting requirement 1 of `docs/design/performance.md`. Branches are down to 1.1% of total instructions and divisions to 3 across the entire run.

### Memory at `6264cc3`

Loop regions and `P3b` completely eliminated the linear heap growth and 3× scratch peak of `56c2c61`:

| Variant | Heap kept after `sha256()` (64 KiB → 1 GiB) | Peak inside one 64 B block (`--profile-regions` at 16 MiB) |
| --- | --- | --- |
| `sha256_parameters` | **112 B** (constant) | 192 B (outer region: 3,248 B used, 48 B kept) |
| `sha256_records` | **5,472 B** (constant) | 192 B |
| `sha256_lists` | 59.1 MiB at 1 MiB (linear, no regions) | — |

## 7. Current snapshot (27 November 2026, after dropping redundant per-block region)

Removing the redundant per-block `region` in `std/crypto/sha256` cut 1 MiB `rep` from `2,228,779` to **`33,236`** (67× fewer), lowering pure instructions from `59.66/B` to **`56.12/B`** and raising sustained throughput to **324–333 MiB/s** (`taskset -c 0`):

| Input | `std/crypto/sha256` wall | Throughput | Heap kept |
| --- | ---: | ---: | ---: |
| 64 B | 1,835 ns | 33.3 MiB/s | — |
| 1 KiB | 4,291 ns | 227.6 MiB/s | — |
| 4 KiB | 12,546 ns | 311.4 MiB/s | — |
| 64 KiB | 0.193 ms | **323.6 MiB/s** | **48 B** |
| 1 MiB | 3.073 ms | **325.4 MiB/s** | **48 B** |
| 16 MiB | 48.089 ms | **332.7 MiB/s** | **48 B** |

- **1 MiB pure instructions:** **58,844,376 (`56.12 inst/B`)**, `push_pop` 1,049,410, `mem` 11,192,242, `branch` 590,207, `call` 295,214, `div` 19, `rep` 33,236.

## 8. How it was measured

The machine runs Linux x86-64 (`6.18.58.1-microsoft-standard-WSL2`) on an Intel Core i7-14650HX with 24 logical processors, 15.5 GiB of RAM and 4.0 GiB of swap that no run used. Every run was pinned to logical processor 0 with `sched_setaffinity`.

Each commit compiled a small wrapper around its own `sha256()`. The wrapper builds the input of `2^n` bytes, `"a"` doubled `n` times, and then reads `clock_gettime(CLOCK_MONOTONIC)`, `getrusage(RUSAGE_SELF)` and `heap_size()` just before and just after `sha256(data)`. Every run checked the digest. Instruction counts come from each commit's own `./bootstrap/qdx build --count-instructions`, minus a matching binary that only builds the input. The `brk` and `mmap` calls during `sha256()` were traced with `ptrace` between the two `getrusage` calls, and the totals per block came from `--profile-regions`.

WSL2 gives its virtual machine no performance counters on this processor, so the cycle counts in the last section come from running the benchmark programs themselves under WSL1, which runs them as ordinary Windows processes, while Windows' own tracer counted cycles and instructions retired at every context switch. They cover the whole program, input building included, run on logical processor 2, a performance core. Their instruction counts include kernel work done during the program's time slices, which put them about 2% above `--count-instructions`.

These commands give the suite's counts and region profiles at the current commit.

```sh
./bootstrap/qdx run tasks -- check
./bootstrap/qdx run tasks -- bench
./bootstrap/qdx build --count-instructions tasks/benchmarks/sha256_parameters -o /tmp/p_cnt && /tmp/p_cnt 20
./bootstrap/qdx build --profile-regions tasks/benchmarks/sha256_records -o /tmp/r_reg && /tmp/r_reg 20
```
