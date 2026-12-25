# The stack

Status: decided 25 December 2026, not built. It replaces the decision of 23 December 2026 to reserve as many addresses as the machine has memory. The stack built today grows on a fault and moves when it cannot grow in place. It is documented in `docs/content/internals/generated-code.md`, with its rules in `docs/content/internals/reasons.md`.

## One size everywhere

Every stack is 64 MB of addresses, reserved once. It never moves and never grows past that. This holds for the main thread, for every branch of a `join` (`parallelism.md`) and for every task (`tasks.md`).

- **It never moves,** so an address into it stays right. Under `O1` (`ownership.md`) records live on the stack and a borrow of a large one is its address.
- **It costs only what is touched.** The OS adds a page of memory at the first touch, so a call pays nothing.
- **The same function stops at the same depth** on every thread and on every computer, because nothing about the machine decides the size.
- **The program picks the size, not the OS.** Linux gives a new thread no stack at all. The 8 MB people know is the choice of the C library, which qdx does not use.

### Why 64 MB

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

### When it ends

The lowest page of a stack may not be touched. A call deep enough to reach it stops the program with an error that says the recursion is too deep, and the program exits with 1. Endless recursion reaches it in a fraction of a second.

- **On Linux** the `SIGSEGV` handler writes the message. It runs on a small stack of its own, one for each thread.
- **On Windows** the system raises `STATUS_STACK_OVERFLOW` and the handler writes the same message.
- **When the OS refuses 64 MB** at the start, the program stops with an error that says so. It does not go on with a smaller stack, since the same program would then stop somewhere else.

### Refused when compiling

A function whose every path calls itself before its last step can never finish, so it is refused, as in `fn count(n: i64) -> i64 { 1 + count(n - 1) }`. A call in last position is not counted, since a server may loop that way for ever. The compiler accepts such a function today.

### What stays and what goes

- **Goes.** Growing in place, copying to a larger stack, following the chain of saved `rbp`, and the rule that no address points into the stack.
- **Stays.** A frame of a page or more is reserved a page at a time, so the lowest page cannot be stepped over, and nothing is written below `rsp`.

## What others do

- **The Rust compiler** allocated a new piece of stack when one ran low, until August 2026. It now reserves a fixed 17 MB, because marking deep functions by hand was fragile, runaway recursion could use all memory, and the fixed stack was about 1% faster.
- **Go and OCaml 5** stop a stack at 1 GB. Both chose the number to stop only programs that would otherwise use up the machine. Their stacks are copied when they grow, so a task does not reserve that much.
- **OCaml with no limit** locked up its author's machine within seconds, which is why the size does not follow the memory of the machine.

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

1. The fixed stack for the main thread on Linux and Windows, with its message, right before `O1`.
2. The refusal of a function that can never finish.
3. Stacks for branches and tasks, with `P11`.
4. The return for more than 8,191 stack arguments, when a program first needs it.

## Sources

- Rust, [Let the OS handle stack growth](https://github.com/rust-lang/compiler-team/issues/1011) and [the change](https://github.com/rust-lang/rust/pull/160535)
- Go, [the stack limit](https://go.googlesource.com/go/+/757e0de89f80e89626cc8b7d6e670c0e5ea7f192)
- OCaml, [What is a good default stack size](https://github.com/ocaml/ocaml/issues/10795)
- Phoenix, [2 million connections](https://phoenixframework.org/blog/the-road-to-2-million-websocket-connections)
- Windows dispatch on the faulting stack and the TEB bounds, [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text)
