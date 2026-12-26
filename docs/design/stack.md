# Stacks for branches and tasks (`D1`)

Status: decided 25 December 2026. The stack of the main thread is built on Linux and Windows and documented in `docs/content/internals/generated-code.md`, with the reasons in `docs/content/internals/reasons.md`. Left are the stacks of branches and tasks, and the return for more than 8,191 stack arguments.

Every branch of a `join` (`parallelism.md`) and every task (`tasks.md`) gets the stack the main thread has, 64 MB of addresses that never move. It costs only what is touched, and the same function stops at the same depth on every thread. Linux gives a new thread no stack at all, so the program reserves it. The handler that writes the message for a full stack needs a small stack of its own for each thread.

## Why 64 MB

A program has 128 TB of addresses, so the size decides how many tasks can exist at once.

| Size | Stacks in 128 TB | Items an ordinary recursion over a list reaches |
| --- | --- | --- |
| 32 MB | 4.2 million | 0.8 million |
| 64 MB | 2.1 million | 1.7 million |
| 256 MB | 0.5 million | 6.7 million |
| 1 GB | 0.13 million | 27 million |

- **Tasks.** The largest servers known hold about 2 million connections with one process or task for each, and real memory ends there too.
- **Depth.** An ordinary function that has work left after its call took about 40 bytes a call, measured on 25 December 2026, and the smallest took 16. The compiler building itself touches 2.8 MB. A call in last position uses no stack, so a loop has no limit.
- **What the writer can do.** Someone whose recursion goes too deep can write it so that the call comes last. Someone who needs more tasks than fit could do nothing, so the size leans towards tasks.

## Measurements

Measured on 25 December 2026 with a C program on Linux 6.18 under WSL2.

| | Result |
| --- | --- |
| Stacks of 64 MB that could be reserved | 2,094,997 |
| Reserving that many | 658 ms |
| Real memory of a stack with one page touched | 4.0 KB, and 4.3 KB of page tables |
| A copy of the compiler on a stack that never moves (23 December) | Reproduces itself, the same counts in the benchmarks |

Linux with strict overcommit is not tested. It may count reserved addresses as used memory.

## Many stack arguments

The callee removes its stack arguments with `ret 8n`, which takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

## Order of work

1. Stacks for branches and tasks, with `P11`. On a kernel before 6.7, `MAP_STACK` does not keep huge pages away, so a stack may need `madvise` to stay at one page of memory.
2. The return for more than 8,191 stack arguments, when a program first needs it.

## Sources

- Rust, [Let the OS handle stack growth](https://github.com/rust-lang/compiler-team/issues/1011) and [the change](https://github.com/rust-lang/rust/pull/160535)
- Go, [the stack limit](https://go.googlesource.com/go/+/757e0de89f80e89626cc8b7d6e670c0e5ea7f192)
- OCaml, [What is a good default stack size](https://github.com/ocaml/ocaml/issues/10795)
- Phoenix, [2 million connections](https://phoenixframework.org/blog/the-road-to-2-million-websocket-connections)
- Windows dispatch on the faulting stack and the TEB bounds, [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text)
