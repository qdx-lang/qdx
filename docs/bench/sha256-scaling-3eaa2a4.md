# SHA-256 Throughput, Region & Heap Scaling (`3eaa2a4`)

Measurements taken at commit `3eaa2a4` (**Step 5 + Step 6**: ANF IR, native `repe cmpsb` byte comparison, single-call-site inlining, and dead function elimination), prior to **Step 7** (record unboxing), **Step 8** (reuse and loop regions), and **Step 9** (registers). Compared with the initial baseline in `docs/design/performance.md` (`55,382,756` and `98,735,145` counted instructions at `64 KiB`), `3eaa2a4` reduces instruction counts by **2.78×** for `sha256_parameters` (`19,901,726`) and **1.58×** for `sha256_records` (`62,591,951`).

> **Temporary memory caveat (why a $2^n$-byte input currently faults $3 \times 2^n$ bytes and reserves $4 \times 2^n$):**  
> This benchmark exhibits an unusually large **$3\times$ physical / $4\times$ virtual** heap footprint (`12.00 GiB` RSS and `~16.00 GiB` `brk` reserve for a `4.0 GiB` input). **This is a temporary point-in-time artifact of missing compiler passes and benchmark input setup, not steady-state SHA-256 memory usage:**
> 1. **Input harness ($2 \times 2^n$):** `doubled(n, "a")` doubles from `1 B` to `2^n` on a single bump heap without freeing intermediate strings ($1 + 2 + \dots + 2^n$).
> 2. **Temporary pre–Step 7/8 `sha256_state` retention ($1 \times 2^n$):** `sha256_blocks` wraps each 64-byte block in `region { sha256_block(...) }`, evacuating the returned `64 B` `sha256_state` record on every block exit. Because loop-of-regions state reuse (**Step 8**) and record unboxing (**Step 7**) are not built yet, all $2^n / 64$ intermediate `sha256_state` records remain live across blocks (`64 B` per `64 B` block = another `1 × 2^n` bytes). Once Steps 7–8 land, per-block `sha256_state` overhead drops from $O(N)$ to $O(1)$.
> 3. **Doubling reserve ($4 \times 2^n$ virtual):** Because `compiler/codegen/codegen.qdx` doubles `sys_brk` on overflow (`0` `mmap` calls), crossing `2 × 2^n` triggers a virtual `brk` reservation of `4 × 2^n`; Linux demand-paging touches only the `3 × 2^n` bytes actually written.

All size and throughput units use binary prefixes ($1\text{ KiB} = 2^{10}\text{ B}$, $1\text{ MiB} = 2^{20}\text{ B}$, $1\text{ GiB} = 2^{30}\text{ B}$).

## Environment & Method

- **Environment:** Linux x86-64 (`6.18.58.1-microsoft-standard-WSL2`), `Intel(R) Core(TM) i7-14650HX` (24 logical CPUs), `15 GiB` RAM (`15,852 MiB`), `4.0 GiB` Swap, pinned to logical CPU 0 (`taskset -c 0` or `sched_setaffinity`).
- **Workload:** `tasks/benchmarks/sha256_parameters` and `tasks/benchmarks/sha256_records` invoked with folding count $n$, constructing a $2^n$-byte input via `doubled(n, "a")` and timing the full program end to end (`doubled` + kernel allocation/faults + `sha256`).
- **Deterministic vs Timed Measurements:**
  - Exact deterministic invariants (`--count-instructions`, `--profile-regions`, `heap_size()`, `ptrace` syscall tracing of `sys_brk`/`mmap`, `ru_maxrss`, `ru_minflt`). Note: `--count-instructions` charges repeated string instructions (`rep movsb` / `rep stosb` / `repe cmpsb`) once per byte handled.
  - Timed measurements report `tasks -- compare` (`30` alternating paired rounds, `ru_utime` user CPU time) and a pinned `taskset -c 0` Python harness (`perf_counter()` wall clock: median of `30` interleaved rounds at `64 KiB`, `21` at `1 MiB`, `3` at `128`–`256 MiB`, and single pinned runs at `1.0`–`4.0 GiB`).

## 1. Deterministic Counts & Region Profile (`64 KiB` – `16 MiB`)

Measured directly with `./bootstrap/qdx build --count-instructions` and `--profile-regions`:

| Input Size | Variant | Counted Instructions | Per Input Byte | Region Runs | Region Bytes Used | Peak Live in Region | Region Kept |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** (`n=16`) | `sha256_parameters` | 19,901,726 | 303.68 | 1,025 | 131,200 B | 128 B | 65,600 B |
| **64 KiB** (`n=16`) | `sha256_records` | 62,591,951 | 955.08 (**3.145×**) | 1,025 | 12,792,000 B | 12,480 B | 65,600 B |
| **1 MiB** (`n=20`) | `sha256_parameters` | 317,701,654 | 302.98 | 16,385 | 2,097,280 B | 128 B | 1,048,640 B |
| **1 MiB** (`n=20`) | `sha256_records` | 1,000,120,519 | 953.79 (**3.148×**) | 16,385 | 204,484,800 B | 12,480 B | 1,048,640 B |
| **16 MiB** (`n=24`) | `sha256_parameters` | 5,082,496,782 | 302.94 | 262,145 | 33,554,560 B | 128 B | 16,777,280 B |
| **16 MiB** (`n=24`) | `sha256_records` | 16,000,573,887 | 953.70 (**3.148×**) | 262,145 | 3,271,569,600 B | 12,480 B | 16,777,280 B |

At every scale, `sha256_records` allocates **97.5×** as many temporary region bytes (`12,480 B` vs `128 B` per 64-byte block) because `sha256_rounds` creates a fresh 8-field `sha256_state` and 16-field `sha256_window` record on each of the 64 rounds. Clearing that extra transient region storage via `rep stosb` on every block exit accounts for **29.7%** of the counted instruction difference (`(used_records - used_parameters) / (inst_records - inst_parameters)`). Both variants evacuate an identical `64 B` per block (`1 × 2^n + 64 B` kept).

## 2. Heap, `sys_brk` & Fault Scaling (`64 KiB` – `4.0 GiB`)

Measured on `sha256_parameters` via `heap_size()`, direct `ptrace` syscall inspection (without a wrapper binary), and `getrusage`:

| Input Size | Heap After `doubled` | Final Heap (`heap_size`) | `brk` Calls / Virtual Reserve | `mmap` Calls | Minor Faults (`ru_minflt`) | Peak RSS (`ru_maxrss`) |
| --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** (`n=16`) | 131,336 B | 212,944 B | 8 / **0.250 MiB** | 0 | 58 (`heap_size` bin) / 138 (`taskset`) | — |
| **1 MiB** (`n=20`) | 2,097,480 B | 3,162,160 B | 12 / **4.000 MiB** | 0 | 778 (`heap_size` bin) / 858 (`taskset`) | — |
| **128 MiB** (`n=27`) | 268,435,896 B | 402,669,808 B | 19 / **512.0 MiB** | 0 | 98,395 (`taskset`) | **384.0 MiB** (393,216 KiB) |
| **256 MiB** (`n=28`) | 536,871,368 B | 805,323,008 B | 20 / **1.00 GiB** | 0 | 196,629 (direct `ptrace`) | **768.0 MiB** (786,432 KiB) |
| **1.0 GiB** (`n=30`) | — | — | 22 / **4.00 GiB** | 0 | 786,455 (direct `ptrace`) | **3.00 GiB** (3,145,728 KiB) |
| **2.0 GiB** (`n=31`) | — | — | — / ~8.00 GiB *(doubling)* | — | 1,572,955 (`taskset`) | **6.00 GiB** (6,291,456 KiB) |
| **4.0 GiB** (`n=32`) | — | — | — / ~16.00 GiB *(doubling)* | — | 3,145,835 (`taskset`) | **12.00 GiB** (12,582,912 KiB) |

Notes:
- Directly traced via `ptrace` up through `1.0 GiB` (`n=30`): **0 `mmap` calls** occur during program execution; heap growth uses `sys_brk` doubling exclusively.
- Wrapping invocations with `taskset -c 0` adds a constant `~70–80` pre-exec minor faults (`taskset`'s dynamic linker/libc pages before `execve` — seen cleanly in `64 KiB`: `58` vs `138`, `1 MiB`: `778` vs `858`, and `256 MiB`: `196,629` vs `196,699`).
- At `4.0 GiB` (`n=32`), physical memory touched matches $3 \times 4.0\text{ GiB} = 12.00\text{ GiB}$ (`3,145,835` 4-KiB minor page faults), fitting in the `13.7 GiB` available RAM with **0 MiB swap used** (`free -m` before and after: `Swap used = 0`).

## 3. Throughput Comparison & Scaling

| Input Size | Method | `sha256_parameters` | `sha256_records` | Record Time Overhead |
| --- | --- | --- | --- | --- |
| **64 KiB** (`n=16`) | `tasks -- compare` (`ru_utime`, 30 rounds) | 0.978 ms (**63.9 MiB/s**) | 1.272 ms (**49.1 MiB/s**) | +30.1% CPU |
| **64 KiB** (`n=16`) | Pinned wall (`taskset -c 0`, 30 rounds) | 1.382 ms (**45.2 MiB/s**) | 1.689 ms (**37.0 MiB/s**) | +22.2% wall |
| **1 MiB** (`n=20`) | Pinned wall (`taskset -c 0`, 21 rounds) | 13.366 ms (**74.8 MiB/s**) | 17.541 ms (**57.0 MiB/s**) | +31.2% wall |
| **128 MiB** (`n=27`) | Pinned wall (`taskset -c 0`, 3 rounds) | 1.653 s (**77.4 MiB/s**) | 2.205 s (**58.1 MiB/s**) | +33.4% wall |
| **256 MiB** (`n=28`) | Pinned wall (`taskset -c 0`, 3 rounds) | 3.305 s (**77.5 MiB/s**) | 4.460 s (**57.4 MiB/s**) | +34.9% wall |
| **1.0 GiB** (`n=30`) | Pinned wall (`taskset -c 0`, single run) | 13.236 s (**77.4 MiB/s**) / 12.994 s (**78.8 MiB/s**) | — | — |
| **2.0 GiB** (`n=31`) | Pinned wall (`taskset -c 0`, single run) | 26.317 s (**77.8 MiB/s**) | — | — |
| **4.0 GiB** (`n=32`) | Pinned wall (`taskset -c 0`, single run) | 54.113 s (**75.7 MiB/s**) | — | — |

*(Notes: All wall-clock rates divide $2^n$ by end-to-end process time, which includes `doubled(n, "a")` input construction and kernel zero-fill page-faulting of $3 \times 2^n$ bytes—e.g. at `4.0 GiB`, `sys` kernel time is `5.178 s` out of `54.113 s`, or **~9.6%** of total runtime—so raw SHA-256 hashing alone runs faster than the end-to-end figure. In `tasks -- compare`, `sha256_parameters` median `0.978 ms` (`60` faults) and `sha256_records` median `1.272 ms` (`68` faults) reflect `ru_utime` user CPU only; process launch and initial `sys_brk` calls explain the gap to `1.382 ms` / `1.689 ms` Python subprocess wall time at `64 KiB`.)*

## Key Observations

1. **Linear $O(N)$ Work Across 4,096× Scale:** Deterministic instruction cost per input byte converges immediately to `302.9`–`303.7` (`sha256_parameters`) and `953.7`–`955.1` (`sha256_records`). Steady-state wall throughput stays within **74.8 – 78.8 MiB/s** from `1 MiB` to `4.0 GiB` (within **77.4 – 77.8 MiB/s** across `128 MiB`–`2.0 GiB`), with zero swap usage.
2. **Why `3.15×` Counted Instructions Costs Only `+31–35%` Wall Time:** Almost a third (`29.7%`) of the instruction gap comes from `rep stosb` clearing `12,480` vs `128` transient region bytes per block exit (`docs/design/performance.md` notes `--count-instructions` charges `rep` once per byte, while hardware ERMSB clears L1-hot region buffers many bytes per cycle). Remaining allocations (`sha256_state` / `sha256_window`) are sequential L1-resident bump allocations.
3. **Targets for Steps 7–9:** Eliminating the `64 B` per-block surviving `sha256_state` (**Step 8** loop regions / reuse) cuts SHA-256 heap overhead from `3 × 2^n` to `2 × 2^n` (removing `1 × 2^n` faulted pages); **Step 7** (record unboxing) targets the `97.5×` intra-block allocation and `3.15×` instruction gap; **Step 9** (registers) removes inner-loop stack spills across the 24 state/schedule words.

## Reproducing Deterministic Checks

```bash
./bootstrap/qdx run tasks -- check
./bootstrap/qdx run tasks -- bench
./bootstrap/qdx run tasks -- compare
./bootstrap/qdx build --count-instructions tasks/benchmarks/sha256_parameters -o /tmp/p_cnt && /tmp/p_cnt 20
./bootstrap/qdx build --profile-regions tasks/benchmarks/sha256_records -o /tmp/r_reg && /tmp/r_reg 20
```
