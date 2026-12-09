# The stack on workers

Status: decided 20 November 2026, partly built. The stack that grows on Linux and on Windows and every call in last position running in constant stack are built and documented under The stack, The stack on Windows and Other tail calls in `docs/content/internals/generated-code.md`, with the rules the code generator keeps in `docs/content/internals/reasons.md`. Left are the stacks of worker threads and the return for more than 8,191 stack arguments.

## Many stack arguments

The callee removes its stack arguments with `ret 8n`, which takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

## Workers

`rt_sigaction` is set once, by the start routine, before any worker exists, and never changed, so nothing races on it. Everything that differs between threads is reached from the faulting thread's own saved `r13`. Each worker will get a block with the same slots, its own stack mapping and its own `sigaltstack`, set up before the worker runs any qdx code. The kernel delivers `SIGSEGV` to the thread that faulted, so two workers growing at once each read and write only their own block, and no thread-local register such as `fs` is needed.

On Windows each worker gets a reservation of its own, made top-down as the main stack's is, with its bounds written into its own TEB, since Windows checks the faulting thread's TEB when the vectored handler returns. One reservation as large as the system grants, shared out among threads, would leave no address space for more workers, and a bounded one per thread would be a fixed limit, so each worker's stack grows and moves as the main stack does.

## Order of work

1. The return for more than 8,191 stack arguments, when a program first needs it.
2. Worker stacks, with `P11` in `roadmap.md`.

## Sources

- Windows dispatch on the faulting stack and the TEB bounds: [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text), [Go issue 21382](https://go.googlesource.com/go/+/78561c4ae9b18e111ef0e25478f24e5e21dcff69).
