# SHA-256 Benchmark (`8fc9b42` → `3eaa2a4` → `56c2c61`)

This report tracks how qdx's compiler optimisations changed pure SHA-256 performance and memory use across three commits, from the first performance baseline to the direct IR register backend.

Unlike earlier end-to-end timings, **every time, instruction count, and memory figure below measures `sha256()` on its own**. The input buffer is created *before* the clock starts, and hex formatting and printing happen *after* it stops.

## Commits and variants

- **`8fc9b42` (17 Nov — Initial baseline):** Before the performance work. Manual shift-and-or rotations, page-by-page heap growth, stack-based code generator, no IR or inlining.
- **`3eaa2a4` (18 Nov — Midpoint):** After hardware rotation built-ins, doubling heap growth, stack-emitter optimisations, ANF IR, and single-call inlining.
- **`56c2c61` (20 Nov — Current):** After record unboxing (read-only records and worker/wrapper), constant-stack list building (TRMC), direct IR-to-x86-64 code generation, intra-function register allocation, and register argument passing.

Three implementations of the same SHA-256 algorithm are tested at each commit:

- **`sha256_parameters`** (`std/sha256.qdx`): Hand-flattened code that passes all 24 state and message-schedule words as separate parameters.
- **`sha256_records`**: Clean, idiomatic code written with `sha256_state` and `sha256_window` records. The compiler's goal (`docs/design/performance.md`) is for this clean version to run as fast as `sha256_parameters`.
- **`sha256_lists`**: Naive version that builds fresh lists each round without regions.

## Summary (1 MiB input, pure `sha256()`)

| Variant | `8fc9b42` (baseline) | `3eaa2a4` (midpoint) | `56c2c61` (current) | Speedup vs baseline | Speedup vs `3eaa2a4` |
| --- | --- | --- | --- | --- | --- |
| **`sha256_parameters`** | 33.30 ms (`30.0 MiB/s`)<br>842 inst/byte | 12.47 ms (`80.2 MiB/s`)<br>301 inst/byte | **10.48 ms (`95.4 MiB/s`)**<br>**252 inst/byte** | **3.18× faster**<br>(3.34× fewer inst) | **1.19× faster**<br>(1.19× fewer inst) |
| **`sha256_records`** | 39.14 ms (`25.6 MiB/s`)<br>1,503 inst/byte | 16.64 ms (`60.1 MiB/s`)<br>952 inst/byte | **13.75 ms (`72.7 MiB/s`)**<br>**542 inst/byte** | **2.85× faster**<br>(2.77× fewer inst) | **1.21× faster**<br>(1.76× fewer inst) |
| **`sha256_lists`** | 283.87 ms (`3.5 MiB/s`)<br>2,757 inst/byte | 247.73 ms (`4.0 MiB/s`)<br>2,193 inst/byte | **226.74 ms (`4.4 MiB/s`)**<br>**2,027 inst/byte** | **1.25× faster**<br>(1.36× fewer inst) | **1.09× faster**<br>(1.08× fewer inst) |

Key takeaways:

- **3× overall speedup:** Pure SHA-256 throughput jumped from ~30 MiB/s to **87–95 MiB/s** wall time (**97–100 MiB/s** pure user CPU) for `sha256_parameters`, and from ~25 MiB/s to **68–74 MiB/s** for `sha256_records`.
- **Clean records got much closer to hand-flattened code:** Record unboxing cut `sha256_records`'s temporary allocations per block by **3×** (`12,480 B → 4,160 B`) and cut its instruction gap vs `sha256_parameters` from **3.16× down to 2.15×**.
- **Linear scaling up to 4 GiB:** Per-byte work and throughput stay flat across a 65,536× input size range (`64 KiB` to `4 GiB`).
- **One real memory trade-off caught:** Wrapping `std/sha256.qdx` in an outer `region` at `56c2c61` leaves only **48 bytes** on the heap when `sha256()` finishes (instead of `1× input size`), *but* exiting that outer region currently triggers qdx's 3× scratch zeroing, peaking RAM higher than before. See [Memory scaling](#3-memory-and-region-scaling).

---

## 1. Pure SHA-256 speed (`64 KiB` to `4 GiB`)

All numbers are wall-clock time spent strictly inside `sha256(data)` on a single pinned CPU core (medians of 30 interleaved rounds at `64 KiB`, 21 at `1 MiB`, 3 at `128–256 MiB`, and single runs at `1–4 GiB`).

### `sha256_parameters` (`std/sha256.qdx`)

| Input size | `8fc9b42` | `3eaa2a4` | `56c2c61` (wall) | `56c2c61` (user CPU) | `56c2c61` vs `8fc9b42` | `56c2c61` vs `3eaa2a4` |
| --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** | 2.230 ms (`28.0 MiB/s`) | 0.791 ms (`79.0 MiB/s`) | **0.693 ms (`90.2 MiB/s`)** | 0.685 ms (`91.2 MiB/s`) | **3.22×** | **1.14×** |
| **1 MiB** | 33.30 ms (`30.0 MiB/s`) | 12.47 ms (`80.2 MiB/s`) | **10.48 ms (`95.4 MiB/s`)** | 10.55 ms (`94.8 MiB/s`) | **3.18×** | **1.19×** |
| **128 MiB** | 4.202 s (`30.5 MiB/s`) | 1.600 s (`80.0 MiB/s`) | **1.400 s (`91.4 MiB/s`)** | 1.288 s (`99.4 MiB/s`) | **3.00×** | **1.14×** |
| **256 MiB** | 8.787 s (`29.1 MiB/s`) | 3.227 s (`79.3 MiB/s`) | **2.893 s (`88.5 MiB/s`)** | 2.659 s (`96.3 MiB/s`) | **3.04×** | **1.12×** |
| **1 GiB** | 34.623 s (`29.6 MiB/s`) | 12.938 s (`79.1 MiB/s`) | **11.756 s (`87.1 MiB/s`)** | 10.527 s (`97.3 MiB/s`) | **2.95×** | **1.10×** |
| **2 GiB** | — | 26.116 s (`78.4 MiB/s`) | **22.807 s (`89.8 MiB/s`)** | 20.391 s (`100.4 MiB/s`) | — | **1.15×** |
| **4 GiB** | — | 51.252 s (`79.9 MiB/s`) | *skipped (20 GiB RAM)* | — | — | — |

At `128 MiB`–`2 GiB`, `56c2c61`'s hashing compute itself runs at **96–100 MiB/s** (`user CPU`), while kernel page-fault time during the outer region exit (`1.25 s` at `1 GiB`, `2.61 s` at `2 GiB`) brings wall speed to `87–91 MiB/s`.

### `sha256_records` (clean idiomatic code)

| Input size | `8fc9b42` | `3eaa2a4` | `56c2c61` | `56c2c61` vs `8fc9b42` | `56c2c61` vs `3eaa2a4` | Cost vs `sha256_parameters` at `56c2c61` |
| --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** | 2.563 ms (`24.4 MiB/s`) | 1.082 ms (`57.8 MiB/s`) | **0.912 ms (`68.5 MiB/s`)** | **2.81×** | **1.19×** | +31.6% |
| **1 MiB** | 39.14 ms (`25.6 MiB/s`) | 16.64 ms (`60.1 MiB/s`) | **13.75 ms (`72.7 MiB/s`)** | **2.85×** | **1.21×** | +31.2% |
| **128 MiB** | 5.197 s (`24.6 MiB/s`) | 2.192 s (`58.4 MiB/s`) | **1.837 s (`69.7 MiB/s`)** | **2.83×** | **1.19×** | +31.2% |
| **256 MiB** | 10.007 s (`25.6 MiB/s`) | 4.479 s (`57.2 MiB/s`) | **3.782 s (`67.7 MiB/s`)** | **2.65×** | **1.18×** | +30.7% |
| **1 GiB** | — | 17.116 s (`59.8 MiB/s`) | **13.842 s (`74.0 MiB/s`)** | — | **1.24×** | +17.7% |
| **2 GiB** | — | 33.900 s (`60.4 MiB/s`) | **29.488 s (`69.5 MiB/s`)** | — | **1.15×** | +29.3% |
| **4 GiB** | — | — | **58.849 s (`69.6 MiB/s`)** | — | — | — |

### `sha256_lists` (naive list version)

| Input size | `8fc9b42` | `3eaa2a4` | `56c2c61` | `56c2c61` vs `8fc9b42` |
| --- | --- | --- | --- | --- |
| **64 KiB** | 18.38 ms (`3.4 MiB/s`) | 15.78 ms (`4.0 MiB/s`) | **14.46 ms (`4.3 MiB/s`)** | **1.27×** |
| **1 MiB** | 283.87 ms (`3.5 MiB/s`) | 247.73 ms (`4.0 MiB/s`) | **226.74 ms (`4.4 MiB/s`)** | **1.25×** |

`sha256_lists` stays ~20× slower because it allocates ~501 MiB of list cells per 1 MiB of input with no regions, so nearly half its wall time is spent faulting fresh memory pages in the kernel.

---

## 2. Exact CPU instructions (pure `sha256()`)

Measured with `--count-instructions`, subtracting a setup-only binary that only creates the input buffer. Because qdx's instruction counter is exact, these figures have zero measurement noise. (Note: repeated string instructions such as `rep stosb` are charged once per byte.)

| Input size | Variant | `8fc9b42` | `3eaa2a4` | `56c2c61` | Per byte at `56c2c61` | Reduction vs `8fc9b42` |
| --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** | `sha256_parameters` | 55,230,492 | 19,750,616 | **16,559,020** | 252.67 | **3.34×** |
| **64 KiB** | `sha256_records` | 98,582,895 | 62,440,841 | **35,563,048** | 542.65 | **2.77×** |
| **64 KiB** | `sha256_lists` | 180,882,646 | 143,829,904 | **132,959,534** | 2,028.80 | **1.36×** |
| **1 MiB** | `sha256_parameters` | 882,721,452 | 315,584,216 | **264,484,780** | 252.23 | **3.34×** |
| **1 MiB** | `sha256_records` | 1,575,725,055 | 998,003,081 | **568,355,368** | 542.03 | **2.77×** |
| **1 MiB** | `sha256_lists` | 2,891,319,436 | 2,299,037,584 | **2,125,274,414** | 2,026.82 | **1.36×** |
| **16 MiB** | `sha256_parameters` | 14,122,576,812 | 5,048,921,816 | **4,231,296,940** | 252.20 | **3.34×** |
| **16 MiB** | `sha256_records` | 25,209,999,615 | 15,966,998,921 | **9,093,032,488** | 541.99 | **2.77×** |

How the instruction gap between `sha256_records` and `sha256_parameters` evolved:

- **`8fc9b42`:** `1.79×` (both were slowed heavily by software rotations).
- **`3eaa2a4`:** `3.16×` (hardware rotations and inlining sped up `sha256_parameters`, exposing the record allocations in `sha256_records`).
- **`56c2c61`:** **`2.15×`** (record unboxing eliminated all `sha256_window` allocations inside the inner loop; the remaining gap is `sha256_state`, which `sha256_rounds` still allocates on each round because functions currently return only one word).

---

## 3. Memory and region scaling

### Temporary allocations inside each 64-byte block (`--profile-regions`)

| Commit | Variant | Peak memory inside one block | Total temp bytes for `16 MiB` input | Kept per block |
| --- | --- | --- | --- | --- |
| `8fc9b42` / `3eaa2a4` | `sha256_parameters` | 128 B | 32.0 MiB | 64 B |
| `8fc9b42` / `3eaa2a4` | `sha256_records` | 12,480 B (97.5×) | 3.05 GiB | 64 B |
| **`56c2c61`** | **`sha256_parameters`** | **128 B** | **32.0 MiB** (+ outer region: 16.0 MiB → **48 B kept**) | **64 B** (freed at end) |
| **`56c2c61`** | **`sha256_records`** | **4,160 B (32.5×)** | **1.02 GiB** (**3× less**) | **64 B** |

In `sha256_records`, Step 7 unboxing completely eliminated the 16-field `sha256_window` record (128 B × 65 rounds = 8,320 B per block), leaving only the 8-field `sha256_state` record (64 B × 65 rounds = 4,160 B per block).

### Heap growth and OS memory behaviour during `sha256()`

| Input size | Commit & variant | OS `brk` calls during `sha256()` | Heap kept after `sha256()` | RAM newly touched by `sha256()` | Process peak RSS |
| --- | --- | --- | --- | --- | --- |
| **128 MiB** | `8fc9b42` `parameters` | **32,769** *(1 per 4 KiB page)* | 128.0 MiB | 128.0 MiB (`32,770` faults) | 384 MiB |
| **128 MiB** | `3eaa2a4` `parameters` | **0** *(heap already doubled)* | 128.0 MiB | 128.0 MiB (`32,770` faults) | 384 MiB |
| **128 MiB** | `56c2c61` `records` | **0** | 128.0 MiB | 128.0 MiB (`32,773` faults) | 384 MiB |
| **128 MiB** | `56c2c61` `parameters` | **1** | **48 B** | **384.0 MiB** (`98,307` faults) | 640 MiB |
| **1 GiB** | `3eaa2a4` `parameters` | 0 | 1.00 GiB | 1.00 GiB (`262,146` faults) | 3.00 GiB |
| **1 GiB** | `56c2c61` `records` | 0 | 1.00 GiB | 1.00 GiB (`262,149` faults) | 3.00 GiB |
| **1 GiB** | `56c2c61` `parameters` | 1 | **48 B** | **3.00 GiB** (`786,435` faults) | **5.00 GiB** |
| **2 GiB** | `3eaa2a4` `parameters` | — | 2.00 GiB | 2.00 GiB (`524,289` faults) | 6.00 GiB |
| **2 GiB** | `56c2c61` `records` | — | 2.00 GiB | 2.00 GiB (`524,293` faults) | 6.00 GiB |
| **2 GiB** | `56c2c61` `parameters` | — | **48 B** | **6.00 GiB** (`1,572,867` faults) | **10.00 GiB** |
| **4 GiB** | `3eaa2a4` `parameters` | — | 4.00 GiB | 4.00 GiB (`1,048,578` faults) | 12.00 GiB |
| **4 GiB** | `56c2c61` `records` | — | 4.00 GiB | 4.00 GiB (`1,048,582` faults) | 12.00 GiB |
| **4 GiB** | `56c2c61` `parameters` | — | *(skipped)* | *(would touch 12 GiB → 20 GiB total RSS)* | *(> 15.5 GiB RAM)* |

*(Zero `mmap` calls occurred in any run; all heap growth uses `sys_brk`. Zero swap was used during all runs up to 4 GiB.)*

### Why `56c2c61 sha256_parameters` frees memory down to 48 B yet peaks higher

Three things explain the memory table in plain terms:

1. **Heap doubling worked:** At `128 MiB`, `8fc9b42` asked the OS for one 4 KiB page at a time (**32,769** `brk` calls during `sha256()`). From `3eaa2a4` onward, doubling the heap cut that to **0 or 1** call.
2. **Each 64-byte block still keeps one 64-byte state record:** `sha256_blocks` runs one `region` per 64-byte block and keeps the returned 64-byte `sha256_state`. Over an input of size `S`, those states add up to `1 × S` bytes.
3. **The outer `region` trade-off in `std/sha256.qdx`:** Between `3eaa2a4` and `56c2c61`, `std/sha256.qdx` wrapped the whole `sha256()` function in an outer `region { ... }`.
   - **Benefit:** When `sha256()` returns, all `1 × S` intermediate state bytes are freed and only the **48-byte** digest stays on the heap.
   - **Current cost (`P3b`):** When a region that returns heap data exits, qdx's current evacuation routine allocates **3× scratch space** for everything allocated inside that region and zeroes the whole area before returning (`compiler/codegen/regions.qdx`). So exiting the outer region briefly touches `3 × S` bytes of RAM (for `2 GiB`, `6 GiB` inside `sha256()` plus `4 GiB` for the input buffer = `10 GiB` peak RSS; for `4 GiB`, that would require `20 GiB`, exceeding this machine's `15.5 GiB` RAM).
   - Meanwhile, `56c2c61 sha256_records` has no outer `region`, so it stays at `3 × S` total RSS (`12 GiB` at `4 GiB`) and finishes `4 GiB` cleanly in `58.85 s`.

---

## 4. Reality check: why `56c2c61` only gained 10–20% over `3eaa2a4`

On this exact CPU, plain scalar C (`gcc -O2 -march=x86-64-v3 -mno-sha`, with no SHA-NI hardware instructions and no SIMD) hashes `128 MiB` in **0.313 s (`408.9 MiB/s`)**. That puts `56c2c61`'s **`91–95 MiB/s`** (user CPU `~99 MiB/s`) roughly **4.3× behind scalar C**, and only **+10–19% faster** than `3eaa2a4` (`~80 MiB/s`) despite landing direct IR codegen, linear-scan register allocation, and register arguments.

Inspecting the generated x86-64 code of `sha256_rounds` at `56c2c61` — and testing fixes in an isolated scratchpad build — shows exactly why:

### What a scratchpad test proved (quick backend wins)

Three concrete limitations in `56c2c61`'s first pass of `compiler/codegen/emit.qdx` leave instructions on the table inside `sha256_rounds`:

1. **Branch-blind clobber analysis:** `sha256_rounds` ends in `match constants { nil() => sha256_state(...), cons(...) => ... }`. Because the `nil()` exit branch allocates a `sha256_state` record (a clobber) and is walked before `cons(...)`, the linear live range of all 10 register parameters (`a..h`, `w0`, `w1`) appeared to cross that clobber — spilling **every single one** to the stack on every round (`245` instructions/round, `75` `[rbp]` memory accesses).
2. **`>11`-argument self-tail-call traffic:** `sha256_rounds` takes 25 parameters. On every round, `56c2c61` pushed all 25 arguments to the stack, popped 14 back into `[rbp+...]`, popped 11 into registers, jumped to the top, and immediately pushed 10 of those registers back to the stack.
3. **32-bit masking (`& 0xffffffff`):** Emitted as a 10-byte `movabs rcx, 0xffffffff` + `and rax, rcx` five times per round instead of a single 2-byte `mov eax, eax`.

Testing all three fixes together in a scratchpad copy of the compiler (passing all 618/619 tests and 3-stage self-hosting):

| Metric | `56c2c61` | Scratchpad prototype | Change |
| --- | --- | --- | --- |
| `sha256_parameters` loop size | 245 inst/round | **183 inst/round** | **-25%** |
| `sha256_parameters` (`64 KiB` counted) | 16,708,864 (`252` inst/B) | **13,389,338 (`202` inst/B)** | **-19.9%** |
| `sha256_parameters` (`1 MiB` pure wall) | 10.10 ms (`99.0 MiB/s`) | **9.06 ms (`110.4 MiB/s`)** | **+11.5%** |
| `sha256_parameters` (`128 MiB` pure wall / user) | 95.8 / 99.3 MiB/s | **104.9 / 109.4 MiB/s** | **+9.5–10.2%** |
| `sha256_records` (`128 MiB` pure wall) | 71.3 MiB/s | **81.7 MiB/s** | **+14.6%** |

### Why ~110 MiB/s is still ~3.7× behind scalar C (`409 MiB/s`)

Even after cutting 20% of the loop's instructions, `sha256_parameters` still runs **~202 instructions/byte** vs roughly **~38 instructions/byte** in `gcc -O2`. Modern Intel out-of-order execution also hides much of L1 stack push/pop latency, so cutting 20% of push/pop instructions translates to ~10–14% wall time rather than 20%. The remaining ~3.7× gap splits across both the backend and the algorithm representation:

- **Remaining backend work (`backend.md` & `performance.md`):**
  1. **Only 8 allocated registers & dynamic `push` locals:** Once `a..g` stay in registers, only 1 value register stays free for intermediates, so temporaries inside each round still spill with `push`/`add rsp`. Opening `rax`/`rcx`/`rdx`, using fixed `sub rsp, N` frames, jumping directly into allocated registers on self-tail-calls (skipping the entry shuffle), and using x1 instructions (`rorx`, `shrx`, `andn`) will shrink the loop further.
  2. **Multi-register returns / CPR (`backend.md` Step 4):** Needed for `sha256_records` so `sha256_rounds` stops allocating a `sha256_state` record on every round, closing its remaining `~30%` gap against `sha256_parameters`.
  3. **Loop regions (`performance.md` Step 8) and region exit zeroing (`P3b`):** Removes both the `O(N)` heap growth across blocks and the `5×` peak RAM / ~10% kernel page-fault cost in `std/sha256.qdx`.
- **Algorithm & representation cost in qdx source (`std/sha256.qdx`):**
  - Passing a 16-word sliding window through 25 recursive parameters still copies 14 stack words every single round (`28` memory ops/round, `1,792`/block) — C indexes a flat `uint32_t w[64]` array with zero copies.
  - The 64 round constants are walked as a heap-allocated linked list (`cons`), input words are read byte-by-byte with bounds checks instead of 32-bit loads, and `next_word` runs on all 64 rounds instead of 48.

---

## 5. After step 1 of `backend.md` (20 Nov)

Step 1 of `backend.md` built the three fixes of the scratchpad test above into the compiler. A value read only in one arm of a `match` or `if` now keeps its register across a call in another arm, and a self tail call with more than eleven arguments moves them straight into place as one parallel move. `x & 0xffffffff` became one 32-bit move. The table measures hashing alone, against the commit before it.

| Variant | Instructions (`64 KiB`) | Per byte | `1 MiB` pure time | Throughput |
| --- | --- | --- | --- | --- |
| `sha256_parameters` | 16,708,864 → **13,411,436** (0.802) | 252 → **202** | 10.83 → 10.88 ms | ~95 MiB/s (unchanged) |
| `sha256_records` | 35,712,891 → **33,211,888** (0.929) | 543 → **504** | 14.10 → **12.78 ms** (0.906) | 71 → **78 MiB/s** |
| `sha256_lists` | 133,109,377 → **127,842,924** (0.960) | 2,029 → 1,949 | not timed | not timed |

Times are medians of 40 interleaved runs at `1 MiB` on one pinned core, minus a setup-only binary (1.96 ms). Page faults and region totals did not change.

`sha256_parameters` lost a fifth of its instructions but no time. Its tail call now moves the window slot to slot with `push`/`pop` on memory instead of pushing all 25 arguments, but the instructions removed were pushes and pops that the processor's stack engine already ran almost for free. Each round is bound by the dependency chain through `a` and `e` and by the reads of the window from memory, which x1 (`rorx`, `andn`) and all eleven registers (steps 2 and 3 of `backend.md`) address. `sha256_records` gained 9%, because its rounds kept values in registers across the record its `nil` arm makes.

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

The target in `docs/design/performance.md` is scalar C on this machine, about 38 instructions a byte and 409 MiB/s.

## 6. How we measured

- **Machine:** Linux x86-64 (`6.18.58.1-microsoft-standard-WSL2`), Intel Core i7-14650HX (24 logical CPUs), `15.5 GiB` RAM (`15,852 MiB`), `4.0 GiB` swap (unused during runs). Every run was pinned to logical CPU 0 via `sched_setaffinity`.
- **Clean timing & memory:** Each commit compiled a thin wrapper around its own `sha256()` implementation that builds the `2^n`-byte input (`"a"` doubled `n` times) first, then reads `clock_gettime(CLOCK_MONOTONIC)`, `getrusage(RUSAGE_SELF)`, and `heap_size()` immediately before and immediately after `sha256(data)`. Every run verified the exact SHA-256 digest.
- **Clean instruction counts:** Built with each commit's own `./bootstrap/qdx build --count-instructions`, subtracting a matching setup-only binary that only creates the input buffer.
- **Syscalls & regions:** OS `brk`/`mmap` counts during `sha256()` were captured with direct `ptrace` between the two `getrusage` markers; per-block region totals came from `--profile-regions`.

To reproduce the built-in suite counts and region profiles at the current commit:

```sh
./bootstrap/qdx run tasks -- check
./bootstrap/qdx run tasks -- bench
./bootstrap/qdx build --count-instructions tasks/benchmarks/sha256_parameters -o /tmp/p_cnt && /tmp/p_cnt 20
./bootstrap/qdx build --profile-regions tasks/benchmarks/sha256_records -o /tmp/r_reg && /tmp/r_reg 20
```
