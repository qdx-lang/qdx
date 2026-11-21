# Tail calls and the stack on Windows

Status: decided 20 November 2026, partly built. The stack that grows on Linux is built and documented under The stack in `docs/content/internals.md`, with the rules the code generator keeps under Reasons for the rules there. The register calling convention with callee-removes-arguments (`ret 8n`) is built too, as Calls there describes. Left are general tail calls (including the right side of `and` and `or`), the fallback return for more than 8,191 stack arguments, and the stack on Windows.

qdx has no loops and no mutation, so recursion is the only way to repeat anything. That makes it part of the language that every call in tail position runs in constant stack: a state machine written as functions that call each other last is a loop, and it must be able to run forever. Today only a function calling itself last becomes a jump. This may cost nothing on a call that does not need it.

The compiler once kept a frame for every token of the program it read, in `tokens_declare_world`, written as `head is world or tail.tokens_declare_world()`. The right side of `or` is not in tail position for the code generator, so the walk kept a frame for every token. It was rewritten with `if`, but it shows that the guarantee is about more than calls a function makes to itself: code that looks like a loop, a walk ending in `or` or `and`, used stack for every step.

## The convention

A tail call cannot leave its caller to remove the stack arguments, because the caller is gone first, so the callee removes them, returning with `ret 8n` for `n` stack arguments. This is built. `ret` takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

A call is in tail position when it is the value of the function body, of a branch of an `if` or `match` in tail position, of the last part of a block in tail position, or the right side of `and` or `or` in tail position, since `a or b` means `if a { true } else { b }`. A call inside a `region` is not, because the region still evacuates its value afterwards. Self tail calls keep their loop, and today they miss the right side of `and` and `or`, which this step fixes as well.

## One sequence for any number of arguments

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

## With register arguments

The first eleven arguments are passed in registers, so the sequence counts only the arguments on the stack: `m` and `n` are the numbers past the registers, and `ret` removes only those. The register arguments are loaded last, after the copy, or the copy uses scratch registers that carry no arguments, whichever is cheaper. The qdx convention has no registers the callee must save, so a tail call has nothing to put back.

## Windows

The rules the code generator keeps carry over unchanged, and Windows already demands that the stack be touched in order through `__chkstk`. Callee-removes-arguments is qdx's own convention, so the Windows x64 convention applies only at calls into system libraries, through wrappers as Linux system calls have today.

What differs is the signal. Windows has no `sigaltstack`: an exception is dispatched on the stack of the thread that faulted, and the stack pointer must lie within the bounds the thread's TEB records when execution resumes. The Linux handler cannot be used as it is.

Letting Windows grow each thread's stack from one large reservation does not fit either. One reservation as large as the system grants would leave no address space for worker threads, and a bounded one per thread is a fixed limit. So Windows grows its stacks the Linux way, with a vectored exception handler.

- **Bounds.** Every time a stack is made, grown or moved, the runtime writes its new limits into the TEB at `gs:[8]` (`StackBase`) and `gs:[16]` (`StackLimit`), as `SwitchToFiber` does.
- **Headroom.** The dispatcher runs below the faulting `rsp`, so below the guard page lies committed headroom for it, sized as `SetThreadStackGuarantee` sizes it, and only below that is the mapping's end. A fault in the guard page therefore always has room to be handled.
- **Growth.** As on Linux: in place when the addresses below are free, by copying otherwise, with the handler returning `EXCEPTION_CONTINUE_EXECUTION` after editing `Rsp` and `Rbp` in the `CONTEXT`.

None of this is measured, since there is no Windows build. A prototype must confirm the headroom the dispatcher needs and that the TEB bounds are all it checks before the Windows build relies on it. If it cannot be made to work, the check in every function's entry that was measured at 2.5% of the compiler's instructions is the fallback, and the rules support it unchanged.

## Workers

`rt_sigaction` is set once, by the start routine, before any worker exists, and never changed, so nothing races on it. Everything that differs between threads is reached from the faulting thread's own saved `r13`: each worker will get a block with the same slots, its own stack mapping and its own `sigaltstack`, set up before the worker runs any qdx code. The kernel delivers `SIGSEGV` to the thread that faulted, so two workers growing at once each read and write only their own block. No thread-local register such as `fs` is needed.

## Rejected

- **Tail recursion modulo cons as the fix** does not reach calls to another function. It is built as step 8 of `performance.md` and keeps list building in constant stack.

## Order of work

1. Tail calls through callee-removes-arguments. Cases pin both directions: two functions calling each other last for 100,000,000 steps, one with more arguments than the other, run in constant memory, which breaks if either direction keeps a frame. A walk ending in `or` over a list of 10,000,000 items runs in constant stack, which breaks if the right side of `or` is left out of tail position.
2. Document the guarantee in `language.md`, take the known problem out of `status.md`, and cut this file down to Windows and workers.

## Sources

- Why a signal handler needs its own stack: [`sigaltstack(2)`](https://man7.org/linux/man-pages/man2/sigaltstack.2.html).
- The fault-driven design, as a Go-style runtime in Rust describes it: [go-lib `stack.rs`](https://docs.rs/crate/go-lib/0.5.0/source/src/runtime/stack.rs).
- OCaml 5's prologue check and copied fiber stacks: [Retrofitting Effect Handlers onto OCaml](https://arxiv.org/pdf/2104.00250).
- Windows dispatch on the faulting stack and the TEB bounds: [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text), [Go issue 21382](https://go.googlesource.com/go/+/78561c4ae9b18e111ef0e25478f24e5e21dcff69), [Debugging a stack overflow](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debugging-a-stack-overflow).
