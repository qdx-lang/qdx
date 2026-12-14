# Deterministic fork-join parallelism (`P11`)

Status: decided 24 November 2026, not yet built. Depends on `F1b` (closures, built), `D1` (Linux growing stack is built, while worker stacks in `stack.md` land with this track) and shared atomic heap chunking below.

## Requirements

In order of importance:

1. **Bit-for-bit determinism.** A parallel program produces the exact same value, output and stop behaviour as its sequential equivalent, on any core count and under any thread schedule.
2. **No data races.** Values in qdx are immutable, so parallelism exposes no shared mutable memory, no locks to user code and no raw thread spawning.
3. **Zero copy on join.** Returning a large record, list or `bytes` value from a parallel branch copies nothing, because only the result word (or words) crosses back to the parent.
4. **No cost to sequential programs.** A program that never calls a parallel primitive runs with one thread, no worker pool and no atomic instructions on the heap path.
5. **Library API over minimal primitives.** The compiler and runtime provide one fork-join primitive (`join`), while higher-level patterns (`par_map`, `par_fold`, parallel BLAKE3 Merkle hashing, parallel test/case execution) live in `std`.
6. **Everything in-house, no arbitrary magic numbers.** Worker count comes from the machine's CPU affinity mask (`sched_getaffinity`), not a hard-coded constant.

## API model

User code sees only deterministic fork-join, never raw threads or channels:

- **Primitive:** `join[A, B](left: fn() -> A, right: fn() -> B) -> pair[A, B]`
  - Runs `left()` and `right()` potentially in parallel and returns both results once both complete.
  - If either branch stops (`panic` or runtime error), the program stops deterministically (if both stop, `left`'s stop wins so the error message does not depend on scheduling).
  - Because `F1b` closures capture immutable values, `join(|| tree_cv(left), || tree_cv(right))` in `std/crypto/blake3` is a one-line change.
- **Library operations (in `std`):**
  - `par_mapped[T, U](self: list[T], f: fn(T) -> U) -> list[U]` (divide-and-conquer over `join`, preserving exact element order).
  - `par_folded[T, R](self: list[T], empty: R, leaf: fn(T) -> R, combine: fn(R, R) -> R) -> R` (fixed binary reduction tree, so `combine` is evaluated in a fixed tree shape independent of scheduling).

### Purity / side-effect boundary

- `join` branches must not perform conflicting external I/O or depend on evaluation order. The `io` ambient capability check (`compiler/check/ambient/ambient.qdx`) is already built, so `join` refuses `io` inside its branches (as `ambient.md` specifies).

## Memory model: shared atomic heap chunks

Instead of copying results out of isolated worker heaps on `join`, all threads share one address space and allocate from **atomic heap chunks**:

- **Global chunk arena:** A shared `mmap`-backed arena (or linked list of large `mmap` segments) hands out fixed-size chunks (sized to a multiple of `page_size`) using a single atomic `lock xadd` on the arena cursor.
- **Lock-free fast path per worker:** Each worker keeps its own bump pointer (`r15`) and chunk end (`r14`) in registers, identical to the single-threaded allocator today. Every normal allocation inside a chunk is still `add r15, rax; cmp r15, r14` with **zero atomics and zero locks**.
- **Slow path:** Only when a worker exhausts its chunk (or allocates a block larger than a chunk) does it request a new chunk from the shared arena atomically.
- **Zero-copy join:** Because every chunk lives in the shared address space and qdx values are immutable, a value allocated by a worker is immediately readable by the parent and sibling workers after `join` with **zero copying**.
- **Regions inside workers:** A `region` opened inside a worker allocates from that worker's current chunk (or a worker-local region stack) and reclaims only what that worker allocated inside the region, without touching any other worker's chunks.
- **Single-threaded fast path:** Programs that never reach `join` keep the existing single-threaded `brk` allocator with zero overhead.

## Worker runtime and stacks (`stack.md`)

- **Thread creation and parking (`std/os/syscall/linux`):** `sys_clone` (with `CLONE_VM | CLONE_FS | CLONE_FILES | CLONE_SIGHAND | CLONE_THREAD`) and `sys_futex` (`FUTEX_WAIT` / `FUTEX_WAKE`) for sleeping idle workers without busy-spinning.
- **Per-worker `r13` block:** As specified in `stack.md`, each worker gets its own `r13` control block, its own growing stack mapping and its own `sigaltstack` before running any qdx code. `SIGSEGV` stack growth stays per-thread and lock-free.
- **Work-stealing deque (Chase-Lev):** Each worker pushes the right thunk of `join(left, right)` onto its local deque, runs `left` directly on its own stack, and pops `right` on return. Idle workers steal from the top of other workers' deques, so deep recursion (such as BLAKE3's Merkle tree) incurs almost no synchronization when all cores are busy.

## Rejected

- **Exposed threads, mutexes and channels (`std/thread`).** Allows data races and non-deterministic scheduling, violating requirement 1.
- **Per-worker private heaps with copy-on-join.** Avoids atomics on chunk refills, but forces `O(size)` evacuation copies whenever a parallel branch returns a large list or buffer.

## Dependencies

- `F1b` (closures) is built.
- `D1` (the Linux growing stack) is built, and worker stacks (`stack.md`) land in step 1 below.
- `H2` (BLAKE3) is built and serves as the main scaling benchmark, with a target of 10 GiB/s or more on 24 threads.

## Order of work

1. Add `sys_clone`, `sys_futex` and `sys_sched_getaffinity` to `std/os/syscall/linux`.
2. Build shared atomic heap chunks and per-worker `r13` + growing stack + `sigaltstack` initialization in `compiler/codegen/`.
3. Implement the work-stealing worker pool and the `join` primitive in the runtime, keeping sequential programs untouched when `join` is unreached.
4. Add `par_mapped` / `par_folded` to `std/collections/vec` and wire `join` into `std/crypto/blake3` (`tree_cv`) and `tasks/` (`suite.qdx` / `docs.qdx`), measuring scaling from 1 to 24 threads.

## Sources

- Westrick et al., *Disentanglement in Nested-Parallel Programs* (POPL 2020)
- Blelloch et al., *Internally Deterministic Parallel Algorithms Can Be Fast* (PPoPP 2012): <https://jshun.csail.mit.edu/determ.pdf>
- Chase and Lev, *Dynamic Circular Work-Stealing Deque* (SPAA 2005)
