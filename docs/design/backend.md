# The backend

Status: partly built, 20 November 2026. This is step 9 of `performance.md`, written out. The code generator reads the IR directly, keeps values in eight registers by linear scan, and passes the first eleven arguments in registers with the callee removing stack arguments, as Generated code in `docs/content/internals.md` describes, and the reasons are under Reasons for the rules there. Left are three gaps in the first allocator, the x1 start-up check and x1 instructions, allocating across all eleven value registers with one frame reservation, join-point coalescing and a narrow clobber set for allocation, constructed product results, and reuse in place.

## Requirements

1. **Nothing a program does changes.** The same output, the same exit status, the same messages at the same places.
2. **The rules of `stack.md` hold.** Nothing holds an address inside the stack except `rsp`, `rbp` and the saved `rbp` chain, `rbp` is only the frame pointer, the stack is touched in order and never more than a page below the lowest address already touched, no stack memory goes to the kernel, and `r13` is reserved. The growing stack and general tail calls are built on these later and must find them true.
3. **Registers never need to be found.** Regions move values only when a region ends, and nothing made before a region points into it. A register or a frame slot that holds an address is never updated by a routine, so no routine needs to know where values live.
4. **Every number comes from the machine or the program.** How many registers there are, which ones an instruction needs and how large a frame is are facts, never choices.
5. **Each part is measured as it lands.** `tasks -- bench` and `tasks -- compare` after each step below, and a step that does not pay is reworked or dropped.

## The target, x1

qdx targets one level of machine, named by qdx itself so that it covers both the processor and the kernel. **x1** is an x86-64 processor of level x86-64-v3 (AVX2, BMI1, BMI2, FMA, LZCNT, MOVBE and what v2 holds, such as POPCNT) and Linux 5.14 or later. Older processors and kernels are not supported.

- **Why these floors.** Each is the newest thing qdx needs. The processor level gives three-operand shifts and rotations that leave the flags alone, `andn`, and single instructions for counting bits, below. The kernel version is the newest call qdx makes or plans: `pidfd_open` (5.3), which `std` already uses, `clone3` (5.3) for the workers of step 11, `MAP_FIXED_NOREPLACE` (4.17) and `AT_MINSIGSTKSZ` (5.14) for the growing stack of `stack.md`, whose fallbacks for older kernels then go.
- **The check.** The start routine checks both once, before `main`: `cpuid` for the processor's features, and `uname` for the kernel's version. A machine that falls short gets `error: this program needs an x1 machine: x86-64-v3 and Linux 5.14` and exit status 1, instead of an illegal instruction or a failed system call somewhere later. The compiler and the seed are qdx programs, so they need x1 too.
- **Later levels.** x2, x3 and so on are added only when a measured gain needs a newer floor, such as Intel's APX with its 32 general registers once machines have it. A level holds everything below it, so a program built for x1 runs on every later level. A program is built for one level, never for a choice of them.
- **What stays exact.** Every instruction x1 adds that qdx uses works on integers and gives one result on every machine, so the engine's rule that the same inputs give the same result everywhere still holds. If qdx ever uses the AVX registers, the check also asks the kernel, with `xgetbv`, whether it saves them.

## Instructions

x1 adds `andn` for `~a & b`, which SHA-256's `choose` is, and three-operand shifts and rotations, which need no copy of an operand that is still live. A shift by a count in a register is `shlx`, `shrx` or `sarx`, which take the count in any register, write a third and leave the flags alone, and a rotation by a written count is `rorx`, which writes a register of its own choosing.

That removes most of the places an instruction needs a particular register. What remains is a rotation by a count in a register, which needs the count in `cl`, division, which takes `rax` and `rdx`, `rep movsb`, which takes `rsi`, `rdi` and `rcx`, and `syscall`, which takes `rax`, `rdi`, `rsi`, `rdx`, `r10`, `r8` and `r9` and writes `rax`, `rcx` and `r11`. These are constraints the allocator sees at that instruction, as below.

## Registers

Today `rax`, `rcx` and `rdx` are scratch for the operations, and only `rbx`, `rsi`, `rdi` and `r8` to `r12` hold values. With the constraints above known at each instruction, all eleven become value registers.

| Registers | Use |
| --- | --- |
| `rsp`, `rbp` | The stack pointer and the frame pointer. |
| `r13` | The block of slots of the running thread, as `stack.md` describes. |
| `r14`, `r15` | The end of the heap's memory and the next free address. |
| `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11`, `rbx`, `r12` | Values. |

- **Fixed registers.** An instruction that needs a particular register takes it at that position, and a value holding it there is moved first.
- **Join points.** A `let` bound to an `if` or `match` gets one register, and the end of every branch moves its value there. The allocator prefers to give each branch's last value that same register, so most of these moves disappear.
- **The frame** is `push rbp`, `mov rbp, rsp`, and one `sub rsp, N` for the function's slots, where `N` is the number of slots it needs times eight, in place of a push for each local. When `N` is a page or more, the frame is reserved a page at a time with a write at `[rsp]` after each step, as `stack.md` rule 3 requires.
- **Allocation.** The allocation routine is the hottest call, so it states exactly what it writes, `rax`, `rcx`, `rsi`, `rdi` and `r11`, and a value in any other register lives across it. Every other routine and every function call ends every value register.

## Constructed product results

A function whose result is always a record made in tail position, as `sha256_round` makes its state, and whose callers only read the result's fields or pass it on to another call that does, returns the fields in registers instead of a record. Results come back in `rax`, then `rdx`, `rcx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11`, `rbx` and `r12`, so a record of at most eleven fields qualifies, which is the machine's limit. The caller then binds each field to a value, as step 7 of `performance.md` already does for a record made in scope. A function that calls itself last returns what its own call returns, so a loop like `sha256_rounds` that gives back its state passes the fields through. This is the part of step 7 that waited for this backend.

## Three gaps in the first allocator

A prototype measured in `docs/bench/sha256-scaling.md` found three places where the first allocator loses values it could keep, each general to every program and not only to SHA-256. Together they took `sha256_parameters` from 245 to 183 instructions a round, 0.80 of the instructions and 1.10 to 1.15 of the speed.

- **Live ranges by branch.** A range is a span in the order code is emitted, so a value read only in one arm of a `match` looks live across a call made in an arm before it. `sha256_rounds` ends with `nil() => sha256_state(...)`, which makes a record, and every parameter read in the `cons` arm was given a frame slot for it. A value is live across a point only when some path from its definition to a read passes that point, which in structured code means the arm that holds the point also reads the value, or the point comes before the arms.
- **Self tail calls with more than eleven arguments.** Today every argument is pushed, then popped back into the caller's slots and the registers. A self tail call writes the new stack arguments straight into the parameter slots, after the values that read the old ones are worked out, and moves the register arguments as a parallel move, as a call does.
- **32-bit masks.** `x & 0xffffffff` is a 10-byte `movabs` and an `and`. Writing a 32-bit register clears the upper half, so it is `mov eax, eax`, or nothing when the value was just made by a 32-bit operation.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed.

1. **Live ranges by branch, self tail calls and 32-bit masks,** as below.
2. **x1.** The start routine's check (`cpuid` and `uname`) and x1 instructions (`shlx`, `shrx`, `sarx`, `rorx`, `andn`).
3. **All eleven value registers**, with fixed-register constraints, join-point coalescing, one `sub rsp, N` frame and the narrow clobber set for allocation.
4. **Constructed product results.**
5. **Reuse in place,** from step 8 of `performance.md`, measured again now that its values live in registers.

## Sources

- Wimmer and Franz, Linear scan register allocation on SSA form, CGO 2010.
