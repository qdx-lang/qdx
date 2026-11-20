# The backend

Status: partly built, 20 November 2026. This is step 9 of `performance.md`, written out. Direct code generation from the IR (`compiler/codegen/emit.qdx`), intra-function linear-scan register allocation over eight value registers (`rbx`, `rsi`, `rdi` and `r8` to `r12`), passing the first eleven arguments in registers and callee-removes-arguments (`ret 8n`) are built, and `compiler/ir/raise.qdx` and the old expression compiler are deleted. Left are the x1 start-up check and x1 instruction selection, allocating across all eleven value registers (`rax`, `rcx` and `rdx` included) with one `sub rsp, N` frame, join-point register coalescing and a narrow allocation clobber set, constructed product results (step 4), and in-place reuse (step 5).

Before this backend, the IR was raised back to the checked tree and the old code generator compiled that tree. It kept every value on the stack: an expression left its value in `rax`, an operand waited in a push, a `let` was a push, and an argument was a push. Steps 7 and 8 showed what that cost. Reusing a dead record in place ran fewer instructions but more time, because the values it had to work out first each became a push and a load, and filling list cells in place did not pay because its loop moved two more arguments through memory. The round trip through the IR, lowering and raising together, cost 5.3% of the compiler's time when it was built, and raising was the half the new backend removes.

The new backend compiles the IR straight to machine code, keeps values in registers, and passes arguments and results in registers. It replaces `compiler/ir/raise.qdx` and the expression compiler in `compiler/codegen`, and keeps every routine the program uses at run time.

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

## Registers

| Registers | Use |
| --- | --- |
| `rsp`, `rbp` | The stack pointer and the frame pointer. |
| `r13` | The block of slots of the running thread, as `stack.md` describes. |
| `r14`, `r15` | The end of the heap's memory and the next free address. |
| `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11`, `rbx`, `r12` | Values. |

The eleven value registers are all saved by the caller. A function keeps nothing in them for its caller, so a call ends every value's register, and a tail call has nothing to put back, which general tail calls need. The evacuation routine and the comparison routines already use `rbx`, `r12` and `r8` to `r11` as scratch, and keep that right, because to the code that calls them they are calls.

x1 removes most of the places an instruction needs a particular register. A shift by a count in a register is `shlx`, `shrx` or `sarx`, which take the count in any register, write a third and leave the flags alone, and a rotation by a written count is `rorx`, which writes a register of its own choosing. What remains is a rotation by a count in a register, which needs the count in `cl`, division, which takes `rax` and `rdx`, `rep movsb`, which takes `rsi`, `rdi` and `rcx`, and `syscall`, which takes `rax`, `rdi`, `rsi`, `rdx`, `r10`, `r8` and `r9` and writes `rax`, `rcx` and `r11`. These are constraints the allocator sees at that instruction, as below.

## The calling convention

- **Arguments** go in registers in the order `rdi`, `rsi`, `rdx`, `r10`, `r8`, `r9`, `rax`, `rcx`, `r11`, `rbx`, `r12`, which starts with the kernel's own order, so a system call wrapper passes its arguments on without a move. Arguments past the eleventh go on the stack, pushed left to right, and **the callee removes them** with `ret 8n`, as `stack.md` decides for general tail calls, so the convention changes once.
- **Results** come back in `rax`, then `rdx`, `rcx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11`, `rbx` and `r12`. A function returns one word unless constructed product results apply, below.
- **The frame** is `push rbp`, `mov rbp, rsp`, and one `sub rsp, N` for the function's slots, where `N` is the number of slots it needs times eight. When `N` is a page or more, the frame is reserved a page at a time with a write at `[rsp]` after each step, as `stack.md` rule 3 requires.

The runtime routines keep their own conventions. The allocation routine is the hottest call, so it states exactly what it writes, `rax`, `rcx`, `rsi`, `rdi` and `r11`, and a value in any other register lives across it. Every other routine and every function call ends every value register.

## Constructed product results

A function whose result is always a record made in tail position, as `sha256_round` makes its state, and whose callers only read the result's fields or pass it on to another call that does, returns the fields in the result registers instead of a record. A record has at most as many fields as there are result registers, eleven, for this to apply, which is the machine's limit. The caller then binds each field to a value, as step 7 already does for a record made in scope. A function that calls itself last returns what its own call returns, so a loop like `sha256_rounds` that gives back its state passes the fields through. This is the part of step 7 that waited for this backend.

## The allocator

The IR is already in SSA form: every name is bound once, and a value bound by a `let` and computed by an `if` or `match` is the join point where the branches meet. The allocator works on it directly.

1. **Order.** Every value gets a position by walking the function in the order its code will be emitted, branches in place. Control flow is structured: branches jump only forward, and the only backward jump is a self tail call to the start of the body, where the parameters are bound again. So a value's live range is the span from its definition to its last use in that order, and a value used inside a branch is live across the whole branch.
2. **Ranges that cross a call.** No register survives a call, so a value live across a call or a region's end gets a frame slot. It is computed into a register, stored once, and loaded where it is used. A value that crosses no call stays in a register its whole life.
3. **Linear scan.** The remaining ranges get registers in order of their start, from the free registers, and when none is free the range that ends last moves to a frame slot. An instruction that needs a particular register takes it at that position, and a value holding it there is moved first.
4. **Join points.** A `let` bound to an `if` or `match` gets one register, and the end of every branch moves its value there. The allocator prefers to give each branch's last value that same register, so most of these moves disappear.
5. **Self tail calls.** The new arguments are a parallel move into the parameters' registers, done with the one scratch register a cycle needs, then a jump to the body.

Linear scan on SSA is chosen over graph colouring because it is one pass over the order above and colouring would need an interference graph for every function, which the compiler would pay for on every build.

## Instruction selection

What the current emitter learned carries over: a comparison deciding an `if` is fused with its jump, a number or a name is an operand rather than a value loaded first, a shift or division by a written number other than 0 and -1 needs no test, a rotation by a written count is one instruction, failure code sits after the function, and `byte_at` and the rotations take their operands in registers. With values in registers, an operation reads its operands where they are and writes its result to the register the allocator gave it, so the push, pop and move that wrap every operation today go away. x1 adds `andn` for `~a & b`, which SHA-256's `choose` is, and three-operand shifts and rotations, which need no copy of an operand that is still live.

## What stays

- **The code tree.** The new emitter builds the same tree of leaves, so the size of every jump is known when the code is made, and `--count-instructions` rewrites it as before.
- **The routines.** Allocation, the runtime error routine, the copy and scan routines of regions, the evacuation routine, the comparison routines, the world runtime calls and the region profile keep their code, called with the conventions above.
- **The start routine and the layout of the file.**

Deleted: `compiler/ir/raise.qdx`, the old expression compiler in `compiler/codegen/codegen.qdx`, `gen_append` in `bytes.qdx` and `gen_region` in `regions.qdx`, each replaced by its counterpart over the IR in `compiler/codegen/emit.qdx`. The checked tree now ends at lowering.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed.

1. **The IR straight to machine code** is built in `compiler/codegen/emit.qdx`, with comparison fusion for `if`, multi-piece `++` joining, and `compiler/ir/raise.qdx` and the old expression compiler deleted. Left from this step: the start routine's check for x1 (`cpuid` and `uname`) and x1 instruction selection (`shlx`, `shrx`, `sarx`, `rorx`, `andn`).
2. **Values in registers within a function** is built for eight value registers (`rbx`, `rsi`, `rdi`, `r8` to `r12`) with `rax`, `rcx` and `rdx` as scratch, linear scan over live ranges, frame slots for ranges that cross a clobber, single-use temporaries kept in `rax`, and unread temporary elimination. Left from this step: opening `rax`, `rcx` and `rdx` to the allocator with constraint handling, join-point register coalescing, one `sub rsp, N` frame reservation in place of pushing locals, and a narrow clobber set for allocation.
3. **Arguments in registers, with the callee removing stack arguments** (`ret 8n`), is built for the first eleven arguments in `rdi`, `rsi`, `rdx`, `r10`, `r8`, `r9`, `rax`, `rcx`, `r11`, `rbx` and `r12`, using parallel register moves and `xchg` for cycles. Multi-register results come with step 4.
4. **Constructed product results.**
5. **Reuse in place,** from step 8 of `performance.md`, measured again now that its values live in registers.

## Rejected

- **Keeping the checked tree as the backend's input** keeps the cost of raising and keeps the IR's names, scopes and join points out of reach of the allocator.
- **Callee-saved registers** would let a value live across a call without a store, but every tail call would have to restore them first, which general tail calls make a cost on every loop, and a function that uses one must save it whether or not its caller needed it.
- **Graph colouring** gives fewer moves on large functions at the cost of building and colouring an interference graph for each one, on every build.
- **A wider first step,** registers and the new path at once, would leave a failing case with two possible causes.

## Sources

- Poletto and Sarkar, Linear scan register allocation, TOPLAS 1999.
- Wimmer and Franz, Linear scan register allocation on SSA form, CGO 2010.
