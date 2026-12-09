# The stack on Windows and on workers

Status: decided 20 November 2026, partly built. The stack that grows on Linux and every call in last position running in constant stack are built and documented under The stack and Other tail calls in `docs/content/internals/generated-code.md`, with the rules the code generator keeps in `docs/content/internals/reasons.md`. The stack that grows on Windows is built too, as of 9 December 2026, and documented under The stack on Windows in the same file. Left are the stacks of worker threads and the return for more than 8,191 stack arguments.

## Many stack arguments

The callee removes its stack arguments with `ret 8n`, which takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

## Windows

The rules the code generator keeps carry over unchanged, and Windows already demands that the stack be touched in order through `__chkstk`. Callee-removes-arguments is qdx's own convention, so the Windows x64 convention applies only at calls into system libraries, through wrappers as Linux system calls have today.

What differs is the signal. Windows has no `sigaltstack`. Instead, an exception is dispatched on the stack of the thread that faulted, and the stack pointer must lie within the bounds the thread's TEB records when execution resumes. The Linux handler cannot be used as it is.

Letting Windows grow each thread's stack from one large reservation does not fit either. One reservation as large as the system grants would leave no address space for worker threads, and a bounded one per thread is a fixed limit. So Windows grows its stacks the Linux way, with a vectored exception handler.

- **Bounds.** Every time a stack is made, grown or moved, the runtime writes its new limits into the TEB at `gs:[8]` (`StackBase`), `gs:[16]` (`StackLimit`) and `gs:[0x1478]` (`DeallocationStack`), as `SwitchToFiber` does.
- **Headroom.** The dispatcher runs below the faulting `rsp`, so it needs committed room there. The plan was for the runtime to keep it below its own guard page, sized as `SetThreadStackGuarantee` sizes it. The prototype below found that Windows keeps it already, so the runtime does not.
- **Growth.** As on Linux, in place when the addresses below are free and by copying otherwise, with the handler returning `EXCEPTION_CONTINUE_EXECUTION` after editing `Rsp` and `Rbp` in the `CONTEXT`.

A prototype in C, built with mingw and run under WSL on 9 December 2026, settled what was left open, and the build follows it.

- **The TEB bounds are what Windows checks.** A handler that moved a stack and returned `EXCEPTION_CONTINUE_EXECUTION` without writing the new bounds ended the program. With them written, a 64 KiB stack moved 15 times to 2 GiB under a recursion 20,000,000 calls deep.
- **Windows makes the headroom itself.** Inside one reservation whose bottom the TEB records at `gs:[0x1478]` (`DeallocationStack`), Windows grows the stack page by page through its guard page, as for any thread, and raises `STATUS_STACK_OVERFLOW` only at the reservation's end, with about 12 KiB committed below `rsp` for the handler. A handler written in C ran 2,577 bytes below the faulting `rsp`. So the runtime acts only at the end of a reservation, and needs no guard pages or guarantee of its own.
- **Growth in place needs room below.** A first stack reserved bottom-up had another reservation just below it every time, and one reserved with `MEM_TOP_DOWN` grew in place all 15 times. Each part grown in place is a reservation of its own, as large as the stack it extends.
- **An old stack outlives its move.** The handler runs on the stack it moves away from, so it releases the parts above the one it runs in at once and the lowest at the next move.
- **Windows code must not see a move.** Windows functions keep addresses in the stack while they run, and a move inside one would leave them pointing at the old stack. Every call into Windows therefore first makes 64 KiB below `rsp` committed, more than three times the 16,920 bytes `CreateProcessW` was measured to use, so any growth or move happens in qdx code first.

## Workers

`rt_sigaction` is set once, by the start routine, before any worker exists, and never changed, so nothing races on it. Everything that differs between threads is reached from the faulting thread's own saved `r13`. Each worker will get a block with the same slots, its own stack mapping and its own `sigaltstack`, set up before the worker runs any qdx code. The kernel delivers `SIGSEGV` to the thread that faulted, so two workers growing at once each read and write only their own block, and no thread-local register such as `fs` is needed.

## Order of work

1. The return for more than 8,191 stack arguments, when a program first needs it.
2. Worker stacks, with `P11` in `roadmap.md`.
3. Built: the Windows handler, with the Windows build.

## Sources

- Windows dispatch on the faulting stack and the TEB bounds: [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text), [Go issue 21382](https://go.googlesource.com/go/+/78561c4ae9b18e111ef0e25478f24e5e21dcff69), [Debugging a stack overflow](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debugging-a-stack-overflow).
