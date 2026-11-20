# Recursion and the stack

Status: decided 20 November 2026, to build after steps 7 to 9 of `performance.md`. The register calling convention with callee-removes-arguments (`ret 8n`) is built in the new backend (`backend.md`); the growing stack, general tail calls (including the right side of `and` and `or`) and the fallback return for more than 8,191 stack arguments are not built.

qdx has no loops and no mutation, so recursion is the only way to repeat anything. That makes two guarantees part of the language, and today it gives neither in full.

1. **Every call in tail position runs in constant stack.** A state machine written as functions that call each other last is a loop, and it must be able to run forever. Today only a function calling itself last becomes a jump.
2. **Recursion that is not in tail position is limited by memory, as the heap is, and by no size chosen in advance.** Today a program has the stack the kernel gives it, 8 MB unless the user raises `ulimit -s`, and running out ends it with no message and exit status 139.

Neither guarantee may cost anything on a call that does not need it.

## What was measured

Stack needed by real workloads, found by searching `ulimit -s` for the smallest value that still works:

| Workload | Stack needed |
| --- | --- |
| `sha256_records`, `sha256_parameters`, `allocation` | 15 KB |
| `sha256_lists` | 23 KB |
| The compiler building `tasks`, the `std` tests, the `engine` tests | 127 to 135 KB |
| The compiler building itself, the compiler tests | 583 to 591 KB |

Two things grew without bound on real input. The first was the compiler, at about 1.2 KB per function of a file, so 8000 one-line functions needed 9767 KB. A parse error at the first token needed as much as a full build, which placed the cause before parsing, in `tokens_declare_world`, written as `head is world or tail.tokens_declare_world()`. The right side of `or` is not in tail position for the code generator, so the walk kept a frame for every token of the program. Written with `if`, and with `parse_items` carrying the program it builds instead of building it after each call returns, 8000 functions need 599 KB, the compiler building `tasks` needs 47 KB instead of 127 KB, and building itself 479 KB instead of 583 KB, with every output byte for byte as before. The second is comparing two values deep through a field that is not their last, which takes 104 bytes of stack per level, about four times the heap the value takes, so the default stack ends near 80,000 levels. Raising `ulimit -s` to `unlimited` lets the same comparison run 3,000,000 levels deep and succeed.

The first case shows that the first guarantee is about more than calls a function makes to itself. Code that looks like a loop, a walk ending in `or` or `and`, used stack for every step.

A check in every function prologue, a compare of `rsp` with a limit and a branch, was built as a trial and adds 2.5% to the instructions of `compiler_builds_tasks`, 2.9% to `sha256_lists`, 0.46% to `sha256_parameters`, 0.14% to `sha256_records` and nothing to `allocation`. Wall-clock time stayed within noise. This design needs no such check.

## Rules the compiler keeps

The growth below is free because qdx keeps these rules. Each one holds in today's code generator, and each later step must keep it.

1. **Nothing holds an address inside the stack except `rsp`, `rbp` and the saved `rbp` chain.** No `lea` takes an address from `rsp` or `rbp`, no value on the heap points into the stack, and `raw_args` reads `r13`, which never points into the stack that grows. Record unboxing and register allocation keep this, so a record is never placed on the stack and passed by its address.
2. **`rbp` is only ever the frame pointer,** in generated functions and in runtime routines alike, and each frame saves the caller's `rbp` at `[rbp]`.
3. **The stack is touched in order, never more than a page below the lowest address already touched.** Pushes and calls do this by nature. A frame reserved with `sub rsp, N` must have `N` smaller than a page, or be reserved a page at a time with a write at `[rsp]` after each step, as Windows requires with `__chkstk` and GCC does with `-fstack-clash-protection`. Nothing is read or written below `rsp`.
4. **No memory on the stack is handed to the kernel.** A system call that touched the guard page would fail with `EFAULT` instead of faulting. Today every buffer passed to the kernel is on the heap or in the code.
5. **`r13` is reserved.** It addresses the block of slots of the running thread and no code changes it.

## The stack on Linux

### Layout

The start routine keeps the stack the kernel gave it for `argv`, the environment and the block of slots below `r13`, as now. It maps the stack `main` runs on separately, one page of guard and one page of stack to begin with. The page size is the machine's, as the comparison scratch area already uses.

```text
high  +---------------------------+  top
      |  frames of main and below |
      |            ...            |
      |  rsp                      |
      +---------------------------+  bottom + page
      |  guard page, PROT_NONE    |
low   +---------------------------+  bottom
```

The block below `r13` gains two words, and the instruction counter moves below them so every slot has one fixed place.

| Slot | Holds |
| --- | --- |
| `r13 - 1 word` | the start of the heap |
| `r13 - 2 words` | the profile counters' address, or 0 |
| `r13 - 3 to 5 words` | the comparison scratch area, while it exists |
| `r13 - 6 words` | `bottom`, the lowest address of the stack mapping, guard page included |
| `r13 - 7 words` | `size`, the length of the stack mapping |
| `r13 - 8 words` | the instruction counter, with `--count-instructions` |

The handler's own stack is set with `sigaltstack` before `main` starts. It is a buffer taken from the kernel's stack below the block, as large as the kernel says a signal frame needs (`AT_MINSIGSTKSZ` from the auxiliary vector, which every x1 kernel gives, as `backend.md` defines x1) plus the handler's own words, which the compiler knows. The handler is installed with `rt_sigaction` for `SIGSEGV` with `SA_SIGINFO | SA_ONSTACK | SA_RESTORER`, and its restorer is two instructions that call `rt_sigreturn`. Every handler qdx ever installs uses `SA_ONSTACK`, so no signal is delivered on a full stack.

### The handler

The kernel enters the handler with the signal number in `rdi`, the `siginfo` in `rsi` and the saved context in `rdx`. It reads the fault address at offset 16 of `siginfo`, and the saved `r13`, `rbp` and `rsp` from the context's registers (offsets 80, 120 and 160 of the `ucontext`, since the kernel saves `r8` to `r15`, `rdi`, `rsi`, `rbp`, `rbx`, `rdx`, `rax`, `rcx`, `rsp` and `rip` in that order from offset 40). Every register the program had is in that context, and the kernel puts them all back when the handler returns, so growth needs no register saved by hand, whatever was live when the fault came.

The handler reads `bottom` and `size` through the saved `r13`, and takes the fault for a full stack only when both of these hold.

- The address is inside the guard page, from `bottom` to `bottom + page`.
- The address is from `rsp - 8` to `rsp + page`, with `rsp` as saved. A push or a call faults at exactly `rsp - 8`, because `rsp` is saved before it moves. After register allocation, a frame reserved with `sub rsp, N` faults at or above the new `rsp` and below `rsp + N`, and rule 3 keeps `N` below a page. A probe faults at `rsp`.

Any other fault, such as `raw_peek` of a bad address, puts back the default action and returns, so the instruction faults again and the program ends as it does today.

### Growing in place

The handler first asks for the addresses just below the mapping with `mmap(bottom - size, size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE)`. When the kernel returns exactly that address, the stack has grown with nothing copied and nothing moved.

1. `mprotect(bottom - size, page, PROT_NONE)` makes the new guard page, the lowest page of the new part.
2. `mprotect(bottom, page, PROT_READ | PROT_WRITE)` makes the old guard page ordinary stack. It is promoted with `mprotect` and never with `MAP_FIXED`, which would replace whatever was mapped there.
3. `bottom` becomes `bottom - size` and `size` doubles.

The new guard page is made before the old one is opened, so the stack never has a moment with no guard. If the kernel refuses, because something already holds those addresses, the handler copies.

### Growing by copying

1. Map a new stack twice the size, and make its lowest page the guard page.
2. Copy the used part, from the saved `rsp` to `top`, so it ends at the new top. The distance between the tops is `delta`.
3. Add `delta` to the saved `rsp`, and to the saved `rbp` when it is inside the old mapping. Then follow the chain: while the word at the current frame is inside the old mapping, add `delta` to it and move to the frame it named. Rule 1 says these are the only addresses into the stack, and rule 2 says the chain is where they are.
4. Unmap the old stack at once, and store the new `bottom` and `size`.

When the kernel refuses the new mapping too, the handler writes `error: out of memory` and exits with the failure status, as the heap's allocation routine does. The limit is the memory the system gives, and no number of qdx's.

The kernel places mappings from the top of the address space down, so anything mapped after the stack lands right below it and stops growth in place. Once the comparison scratch area is gone with the rest of step 6 of `core.md`, the stack is the only mapping a program makes besides worker stacks, and growth in place is the usual case.

### Measured

A C prototype of this handler, compiled with frame pointers, ran recursion of each depth against the same recursion on the kernel's stack with no limit, three runs each:

| Depth | Kernel's stack | This design | Grown in place, copied |
| --- | --- | --- | --- |
| 1,000,000 | 16.3 ms | 14.8 ms | 10, 2 |
| 10,000,000 | 168 ms | 150 ms | 14, 2 |
| 50,000,000 | 810 ms | 760 ms | 16 or 17, 1 or 2 |

It is as fast as the kernel's own growth or slightly faster, because it doubles where the kernel grows a page at a time. Copying alone was 1.8 times slower at depth, which is why growth in place comes first.

### Workers

`rt_sigaction` is set once, by the start routine, before any worker exists, and never changed, so nothing races on it. Everything that differs between threads is reached from the faulting thread's own saved `r13`: each worker gets a block with the same slots, its own stack mapping and its own `sigaltstack`, set up before the worker runs any qdx code. The kernel delivers `SIGSEGV` to the thread that faulted, so two workers growing at once each read and write only their own block. No thread-local register such as `fs` is needed.

## Tail calls

### The convention

Before the new backend, the caller pushed the arguments left to right, called, and removed them afterwards. A tail call cannot work that way, because the caller is gone before the arguments are removed. The new backend now uses callee-removes-arguments, returning with `ret 8n` for `n` stack arguments, so a call site no longer adjusts `rsp` afterwards. `ret` takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

A call is in tail position when it is the value of the function body, of a branch of an `if` or `match` in tail position, of the last part of a block in tail position, or the right side of `and` or `or` in tail position, since `a or b` means `if a { true } else { b }`. A call inside a `region` is not, because the region still evacuates its value afterwards. Self tail calls keep their loop, and today they miss the right side of `and` and `or`, which this step fixes as well.

### One sequence for any number of arguments

`f` has `m` arguments and its frame is at `F`, so its arguments end at `top = F + 16 + 8m`. It calls `g` with `n` arguments in tail position.

```text
before                                     after
  top  +----------------+                    top  +----------------+
       | f's m args     |                         | g's n args     |
 F+8   | return address |                         |                |
  F    | saved rbp      |                         |                |
       | f's locals     |              top-8n-8   | return address |  <- rsp, then jmp g
       | g's n args     |  <- rsp                 |                |
       +----------------+                         +----------------+
```

1. Push `g`'s arguments, as for any call. These pushes are below everything else, so any page they need was touched by them first.
2. Load the return address `[F + 8]` and the saved `rbp` `[F]` into two scratch registers. This comes before any copy, because when `n > m` the arguments' new place covers both words.
3. Copy the `n` words from `rsp` to `top - 8n`, from the highest word down. The destination is always above the source, since it starts at or above `top - 8n` and the source ends below `F`. So a downward copy never overwrites a word it has yet to read, whether `n` is larger, smaller or equal to `m`.
4. Put the saved `rbp` back into `rbp`, set `rsp` to `top - 8n - 8`, store the return address at `[rsp]`, and `jmp g`.

When `g` returns with `ret 8n`, `rsp` is `top`, which is exactly where `f`'s caller expected `f` to leave it. The saved `rbp` is never stored again: it goes back into `rbp`, as an epilogue would put it. The return address is moved, which is the shift the case `n > m` needs, and the same steps serve `n <= m` with no second case.

### With register arguments

When register allocation passes the first few arguments in registers, the sequence counts only the arguments on the stack: `m` and `n` are the numbers past the registers, and `ret` removes only those. The register arguments are loaded last, after the copy, or the copy uses scratch registers that carry no arguments, whichever register allocation finds cheaper. The qdx convention has no registers the callee must save, so a tail call has nothing to put back; if register allocation ever adds some, the sequence restores them before the jump as an epilogue would.

## Windows

The three rules carry over unchanged, and Windows already demands rule 3 through `__chkstk`. Callee-removes-arguments is qdx's own convention, so the Windows x64 convention applies only at calls into system libraries, through wrappers as Linux system calls have today.

What differs is the signal. Windows has no `sigaltstack`: an exception is dispatched on the stack of the thread that faulted, and the stack pointer must lie within the bounds the thread's TEB records when execution resumes. The Linux handler cannot be used as it is.

Letting Windows grow each thread's stack from one large reservation does not fit either. One reservation as large as the system grants would leave no address space for worker threads, and a bounded one per thread is a fixed limit, which breaks the second guarantee. So Windows grows its stacks the Linux way, with a vectored exception handler.

- **Bounds.** Every time a stack is made, grown or moved, the runtime writes its new limits into the TEB at `gs:[8]` (`StackBase`) and `gs:[16]` (`StackLimit`), as `SwitchToFiber` does.
- **Headroom.** The dispatcher runs below the faulting `rsp`, so below the guard page lies committed headroom for it, sized as `SetThreadStackGuarantee` sizes it, and only below that is the mapping's end. A fault in the guard page therefore always has room to be handled.
- **Growth.** As on Linux: in place when the addresses below are free, by copying otherwise, with the handler returning `EXCEPTION_CONTINUE_EXECUTION` after editing `Rsp` and `Rbp` in the `CONTEXT`.

None of this is measured, since there is no Windows build. A prototype must confirm the headroom the dispatcher needs and that the TEB bounds are all it checks before the Windows build relies on it. If it cannot be made to work, the prologue check measured above is the fallback, and the rules support it unchanged.

## Rejected

- **A check in every prologue** costs 2.5% of the compiler's instructions for what the hardware detects for free. It stays the fallback for a target where fault handling cannot be made to work.
- **Segmented stacks** split hot: a call at the edge of a segment in a loop maps and frees a segment on every iteration. With every argument on the stack, each split also copies the arguments.
- **Frames on the heap, as continuation-passing style needs,** cost an allocation on every call that is not in tail position, lose the processor's return prediction, and tie every frame to regions and evacuation.
- **One large reserved region** is a fixed limit with a number in it, and fails at once under `ulimit -v` or strict overcommit.
- **Tail recursion modulo cons as the fix** covers neither failure that was measured. `parse_items` finishes its work with calls after the recursive call returns, and comparison through a first field is a walk down a tree. It is built as step 8 of `performance.md` and keeps list building in constant stack, but it does not reach these two.

## Order of work

This comes after steps 7 to 9 of `performance.md`, which change the frames it works on. The compiler's own walks that grew with its input are already fixed in qdx source.

1. Grow the stack on Linux as above. Cases pin each rule: a comparison 10,000,000 levels deep through a first field succeeds, which breaks if the handler is removed; `raw_peek` of an unmapped address still ends the program, which breaks if the window check is loosened; and a program under a small `ulimit -v` prints `error: out of memory`, which breaks if the refusal is ignored.
2. Tail calls through callee-removes-arguments. Cases pin both directions: two functions calling each other last for 100,000,000 steps, one with more arguments than the other, run in constant memory, which breaks if either direction keeps a frame. A walk ending in `or` over a list of 10,000,000 items runs in constant stack, which breaks if the right side of `or` is left out of tail position.
3. Document both guarantees in `language.md` and the layout in `internals.md`, take the known problem out of `status.md`, and delete this file.

## Sources

- The fault-driven design, as a Go-style runtime in Rust describes it: [go-lib `stack.rs`](https://docs.rs/crate/go-lib/0.5.0/source/src/runtime/stack.rs).
- Why the handler needs its own stack: [`sigaltstack(2)`](https://man7.org/linux/man-pages/man2/sigaltstack.2.html).
- OCaml 5's prologue check and copied fiber stacks: [Retrofitting Effect Handlers onto OCaml](https://arxiv.org/pdf/2104.00250).
- Windows dispatch on the faulting stack and the TEB bounds: [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text), [Go issue 21382](https://go.googlesource.com/go/+/78561c4ae9b18e111ef0e25478f24e5e21dcff69), [Debugging a stack overflow](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debugging-a-stack-overflow).
