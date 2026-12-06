# The stack on Windows and on workers

Status: decided 20 November 2026, partly built. The stack that grows on Linux and every call in last position running in constant stack are built and documented under The stack and Other tail calls in `docs/content/internals/generated-code.md`, with the rules the code generator keeps in `docs/content/internals/reasons.md`. Left are the stack on Windows, the stacks of worker threads, and the return for more than 8,191 stack arguments.

## Many stack arguments

The callee removes its stack arguments with `ret 8n`, which takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

## Windows

The rules the code generator keeps carry over unchanged, and Windows already demands that the stack be touched in order through `__chkstk`. Callee-removes-arguments is qdx's own convention, so the Windows x64 convention applies only at calls into system libraries, through wrappers as Linux system calls have today.

What differs is the signal. Windows has no `sigaltstack`. Instead, an exception is dispatched on the stack of the thread that faulted, and the stack pointer must lie within the bounds the thread's TEB records when execution resumes. The Linux handler cannot be used as it is.

Letting Windows grow each thread's stack from one large reservation does not fit either. One reservation as large as the system grants would leave no address space for worker threads, and a bounded one per thread is a fixed limit. So Windows grows its stacks the Linux way, with a vectored exception handler.

- **Bounds.** Every time a stack is made, grown or moved, the runtime writes its new limits into the TEB at `gs:[8]` (`StackBase`) and `gs:[16]` (`StackLimit`), as `SwitchToFiber` does.
- **Headroom.** The dispatcher runs below the faulting `rsp`, so below the guard page lies committed headroom for it, sized as `SetThreadStackGuarantee` sizes it, and only below that is the mapping's end. A fault in the guard page therefore always has room to be handled.
- **Growth.** As on Linux, in place when the addresses below are free and by copying otherwise, with the handler returning `EXCEPTION_CONTINUE_EXECUTION` after editing `Rsp` and `Rbp` in the `CONTEXT`.

None of this is measured yet; the `x86_64-windows` target currently uses a 1 GiB PE-reserved stack. A prototype must confirm the headroom the dispatcher needs and that the TEB bounds are all it checks before the Windows build relies on it. If it cannot be made to work, the check in every function's entry that was measured at 2.5% of the compiler's instructions is the fallback, and the rules support it unchanged.

## Workers

`rt_sigaction` is set once, by the start routine, before any worker exists, and never changed, so nothing races on it. Everything that differs between threads is reached from the faulting thread's own saved `r13`. Each worker will get a block with the same slots, its own stack mapping and its own `sigaltstack`, set up before the worker runs any qdx code. The kernel delivers `SIGSEGV` to the thread that faulted, so two workers growing at once each read and write only their own block, and no thread-local register such as `fs` is needed.

## Order of work

1. The return for more than 8,191 stack arguments, when a program first needs it.
2. Worker stacks, with `P11` in `roadmap.md`.
3. The Windows handler, with the Windows build.

## Sources

- Windows dispatch on the faulting stack and the TEB bounds: [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text), [Go issue 21382](https://go.googlesource.com/go/+/78561c4ae9b18e111ef0e25478f24e5e21dcff69), [Debugging a stack overflow](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debugging-a-stack-overflow).
