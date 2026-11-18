# SHA-256 throughput, region and heap scaling (`3eaa2a4`)

Measured at commit `3eaa2a4`, which has Steps 5 and 6 (ANF IR, native `repe cmpsb` byte comparison, single-call-site inlining, dead function removal) and not yet Step 7 (record unboxing), Step 8 (reuse and loop regions) or Step 9 (registers). Against the first baseline in `docs/design/performance.md` (`55,382,756` and `98,735,145` counted instructions at `64 KiB`), `3eaa2a4` runs 2.78x fewer instructions for `sha256_parameters` (`19,901,726`) and 1.58x fewer for `sha256_records` (`62,591,951`).

> Why a $2^n$-byte input currently faults $3 \times 2^n$ bytes and reserves $4 \times 2^n$:
> The heap reaches 3x the input in physical memory and 4x in virtual (`12.00 GiB` RSS and about `16.00 GiB` of `brk` reserve for a `4.0 GiB` input). This comes from the benchmark's input setup and from compiler passes not built yet. It is not what SHA-256 needs.
> 1. Input setup ($2 \times 2^n$): `doubled(n, "a")` doubles a string from `1 B` to `2^n` on one bump heap and never frees the intermediate strings ($1 + 2 + \dots + 2^n$).
> 2. Kept `sha256_state` records ($1 \times 2^n$): `sha256_blocks` wraps each 64-byte block in `region { sha256_block(...) }`, which evacuates the returned `64 B` `sha256_state` record at every block exit. Without state reuse across loop regions (Step 8) and record unboxing (Step 7), all $2^n / 64$ intermediate records stay live, `64 B` per `64 B` block, so another `1 × 2^n` bytes. After Steps 7 and 8 this per-block cost drops from $O(N)$ to $O(1)$.
> 3. Doubling reserve ($4 \times 2^n$ virtual): `compiler/codegen/codegen.qdx` doubles the `sys_brk` size on overflow and makes no `mmap` calls, so passing `2 × 2^n` reserves `4 × 2^n`. Linux faults in only the `3 × 2^n` bytes that are written.

Sizes and rates use binary prefixes ($1\text{ KiB} = 2^{10}\text{ B}$, $1\text{ MiB} = 2^{20}\text{ B}$, $1\text{ GiB} = 2^{30}\text{ B}$).

## Environment and method

- Machine: Linux x86-64 (`6.18.58.1-microsoft-standard-WSL2`), `Intel(R) Core(TM) i7-14650HX` (24 logical CPUs), `15 GiB` RAM (`15,852 MiB`), `4.0 GiB` swap, pinned to logical CPU 0 (`taskset -c 0` or `sched_setaffinity`).
- Workload: `tasks/benchmarks/sha256_parameters` and `tasks/benchmarks/sha256_records` take a doubling count $n$, build a $2^n$-byte input with `doubled(n, "a")`, and are timed end to end (`doubled`, kernel allocation and faults, `sha256`).
- Two kinds of measurement:
  - Exact counts: `--count-instructions`, `--profile-regions`, `heap_size()`, `ptrace` tracing of `sys_brk` and `mmap`, `ru_maxrss`, `ru_minflt`. `--count-instructions` charges repeated string instructions (`rep movsb`, `rep stosb`, `repe cmpsb`) once per byte.
  - Timings: `tasks -- compare` (`30` alternating paired rounds, `ru_utime` user CPU time), and a Python harness pinned with `taskset -c 0` (`perf_counter()` wall clock; median of `30` interleaved rounds at `64 KiB`, `21` at `1 MiB`, `3` at `128`–`256 MiB`, and one pinned run each at `1.0`–`4.0 GiB`).

## 1. Exact counts and region profile (`64 KiB` to `16 MiB`)

Measured directly with `./bootstrap/qdx build --count-instructions` and `--profile-regions`:

| Input Size | Variant | Counted Instructions | Per Input Byte | Region Runs | Region Bytes Used | Peak Live in Region | Region Kept |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** (`n=16`) | `sha256_parameters` | 19,901,726 | 303.68 | 1,025 | 131,200 B | 128 B | 65,600 B |
| **64 KiB** (`n=16`) | `sha256_records` | 62,591,951 | 955.08 (**3.145×**) | 1,025 | 12,792,000 B | 12,480 B | 65,600 B |
| **1 MiB** (`n=20`) | `sha256_parameters` | 317,701,654 | 302.98 | 16,385 | 2,097,280 B | 128 B | 1,048,640 B |
| **1 MiB** (`n=20`) | `sha256_records` | 1,000,120,519 | 953.79 (**3.148×**) | 16,385 | 204,484,800 B | 12,480 B | 1,048,640 B |
| **16 MiB** (`n=24`) | `sha256_parameters` | 5,082,496,782 | 302.94 | 262,145 | 33,554,560 B | 128 B | 16,777,280 B |
| **16 MiB** (`n=24`) | `sha256_records` | 16,000,573,887 | 953.70 (**3.148×**) | 262,145 | 3,271,569,600 B | 12,480 B | 16,777,280 B |

At every size, `sha256_records` allocates 97.5x the temporary region bytes (`12,480 B` vs `128 B` per 64-byte block), because `sha256_rounds` builds a new 8-field `sha256_state` and a 16-field `sha256_window` record in each of the 64 rounds. Clearing those extra bytes with `rep stosb` at each block exit is 29.7% of the counted instruction difference (`(used_records - used_parameters) / (inst_records - inst_parameters)`). Both variants evacuate the same `64 B` per block (`1 × 2^n + 64 B` kept).

## 2. Heap, `sys_brk` and fault scaling (`64 KiB` to `4.0 GiB`)

Measured on `sha256_parameters` with `heap_size()`, `ptrace` on the program itself (no wrapper binary), and `getrusage`. "n/a" means not measured.

| Input Size | Heap After `doubled` | Final Heap (`heap_size`) | `brk` Calls / Virtual Reserve | `mmap` Calls | Minor Faults (`ru_minflt`) | Peak RSS (`ru_maxrss`) |
| --- | --- | --- | --- | --- | --- | --- |
| **64 KiB** (`n=16`) | 131,336 B | 212,944 B | 8 / **0.250 MiB** | 0 | 58 (`heap_size` bin) / 138 (`taskset`) | n/a |
| **1 MiB** (`n=20`) | 2,097,480 B | 3,162,160 B | 12 / **4.000 MiB** | 0 | 778 (`heap_size` bin) / 858 (`taskset`) | n/a |
| **128 MiB** (`n=27`) | 268,435,896 B | 402,669,808 B | 19 / **512.0 MiB** | 0 | 98,395 (`taskset`) | **384.0 MiB** (393,216 KiB) |
| **256 MiB** (`n=28`) | 536,871,368 B | 805,323,008 B | 20 / **1.00 GiB** | 0 | 196,629 (direct `ptrace`) | **768.0 MiB** (786,432 KiB) |
| **1.0 GiB** (`n=30`) | n/a | n/a | 22 / **4.00 GiB** | 0 | 786,455 (direct `ptrace`) | **3.00 GiB** (3,145,728 KiB) |
| **2.0 GiB** (`n=31`) | n/a | n/a | n/a / ~8.00 GiB *(doubling)* | n/a | 1,572,955 (`taskset`) | **6.00 GiB** (6,291,456 KiB) |
| **4.0 GiB** (`n=32`) | n/a | n/a | n/a / ~16.00 GiB *(doubling)* | n/a | 3,145,835 (`taskset`) | **12.00 GiB** (12,582,912 KiB) |

Notes:
- Traced with `ptrace` up to `1.0 GiB` (`n=30`): the program makes no `mmap` calls. The heap grows only by doubling with `sys_brk`.
- Running under `taskset -c 0` adds about 70 to 80 minor faults before `execve`, from `taskset`'s own dynamic linker and libc pages. Compare `64 KiB`: `58` vs `138`, `1 MiB`: `778` vs `858`, `256 MiB`: `196,629` vs `196,699`.
- At `4.0 GiB` (`n=32`), touched memory is $3 \times 4.0\text{ GiB} = 12.00\text{ GiB}$ (`3,145,835` minor faults of 4 KiB). It fits in the `13.7 GiB` of free RAM, and no swap was used (`free -m` before and after: `Swap used = 0`).

## 3. Throughput

| Input Size | Method | `sha256_parameters` | `sha256_records` | Record Time Overhead |
| --- | --- | --- | --- | --- |
| **64 KiB** (`n=16`) | `tasks -- compare` (`ru_utime`, 30 rounds) | 0.978 ms (**63.9 MiB/s**) | 1.272 ms (**49.1 MiB/s**) | +30.1% CPU |
| **64 KiB** (`n=16`) | Pinned wall (`taskset -c 0`, 30 rounds) | 1.382 ms (**45.2 MiB/s**) | 1.689 ms (**37.0 MiB/s**) | +22.2% wall |
| **1 MiB** (`n=20`) | Pinned wall (`taskset -c 0`, 21 rounds) | 13.366 ms (**74.8 MiB/s**) | 17.541 ms (**57.0 MiB/s**) | +31.2% wall |
| **128 MiB** (`n=27`) | Pinned wall (`taskset -c 0`, 3 rounds) | 1.653 s (**77.4 MiB/s**) | 2.205 s (**58.1 MiB/s**) | +33.4% wall |
| **256 MiB** (`n=28`) | Pinned wall (`taskset -c 0`, 3 rounds) | 3.305 s (**77.5 MiB/s**) | 4.460 s (**57.4 MiB/s**) | +34.9% wall |
| **1.0 GiB** (`n=30`) | Pinned wall (`taskset -c 0`, single run) | 13.236 s (**77.4 MiB/s**) / 12.994 s (**78.8 MiB/s**) | n/a | n/a |
| **2.0 GiB** (`n=31`) | Pinned wall (`taskset -c 0`, single run) | 26.317 s (**77.8 MiB/s**) | n/a | n/a |
| **4.0 GiB** (`n=32`) | Pinned wall (`taskset -c 0`, single run) | 54.113 s (**75.7 MiB/s**) | n/a | n/a |

Wall-clock rates divide $2^n$ by the whole process time. That time includes building the input with `doubled(n, "a")` and the kernel zero-filling $3 \times 2^n$ bytes on page faults. At `4.0 GiB`, kernel `sys` time is `5.178 s` of `54.113 s`, about 9.6%. Hashing alone is therefore faster than these rates. In `tasks -- compare`, the medians of `0.978 ms` for `sha256_parameters` (`60` faults) and `1.272 ms` for `sha256_records` (`68` faults) are `ru_utime` user CPU only. Process start and the first `sys_brk` calls account for the gap to the `1.382 ms` and `1.689 ms` Python wall times at `64 KiB`.

## Observations

1. Work is linear in input size across a 4,096x range. Counted instructions per input byte stay at `302.9` to `303.7` for `sha256_parameters` and `953.7` to `955.1` for `sha256_records` from the smallest size up. Wall throughput stays between 74.8 and 78.8 MiB/s from `1 MiB` to `4.0 GiB`, and between 77.4 and 77.8 MiB/s from `128 MiB` to `2.0 GiB`, with no swap used.
2. `sha256_records` counts 3.15x the instructions but takes only 31% to 35% more wall time. 29.7% of the instruction gap is `rep stosb` clearing `12,480` vs `128` region bytes per block exit. `--count-instructions` charges `rep` once per byte (`docs/design/performance.md`), while ERMSB hardware clears many bytes of an L1-resident buffer per cycle. The other allocations (`sha256_state`, `sha256_window`) are sequential bump allocations that stay in L1.
3. What Steps 7 to 9 should change: removing the `64 B` `sha256_state` kept per block (Step 8, loop regions and reuse) cuts the heap from `3 × 2^n` to `2 × 2^n`, `1 × 2^n` fewer faulted bytes. Step 7 (record unboxing) targets the 97.5x allocation inside each block and the 3.15x instruction gap. Step 9 (registers) removes stack spills of the 24 state and schedule words in the inner loop.

## Reproducing the exact counts

```bash
./bootstrap/qdx run tasks -- check
./bootstrap/qdx run tasks -- bench
./bootstrap/qdx run tasks -- compare
./bootstrap/qdx build --count-instructions tasks/benchmarks/sha256_parameters -o /tmp/p_cnt && /tmp/p_cnt 20
./bootstrap/qdx build --profile-regions tasks/benchmarks/sha256_records -o /tmp/r_reg && /tmp/r_reg 20
```
