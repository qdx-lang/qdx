# The stack

Status: decided 20 November 2026, partly built. Updated 23 December 2026 with a stack that never moves, which is decided and not built. The stack that grows on Linux and on Windows and every call in last position running in constant stack are built and documented under The stack, The stack on Windows and Other tail calls in `docs/content/internals/generated-code.md`, with the rules the code generator keeps in `docs/content/internals/reasons.md`. Left are the stack that never moves, the stacks of worker threads and the return for more than 8,191 stack arguments.

## A stack that never moves

Before `main` starts, the start routine reserves as many addresses for the stack as the machine has memory. The stack never moves.

- **Why.** The stack built today moves when something else holds the addresses below it, so nothing may point into it. Under `O1` (`ownership.md`) records live in registers and on the stack, and without an address a large one is copied each time it is borrowed. In a stack that never moves an address stays right, so a borrow can be one pointer, as in C and Rust.
- **Cost.** Reserving addresses takes almost no memory. The OS adds a page the first time it is touched, so a call pays nothing.
- **Size.** The total memory of the machine is the same on every run and is not a number picked by qdx. qdx has no loops, so a correct program may recurse once for each item it holds, and a smaller fixed size would stop it on long data.
- **When the OS refuses.** The start routine asks for half, and half again, until it is granted. A program that fills a stack smaller than the free memory stops with an error.

### Runaway recursion

A program that recurses without end fills the memory before it reaches the end of the stack. It never goes on with a wrong result, but the writer should learn why it stopped. Three things tell them, and none adds an instruction to a call.

- **Refused when compiling.** A function whose every path calls itself before its last step can never finish, so it is refused, as in `fn count(n: i64) -> i64 { 1 + count(n - 1) }`. A call in last position is not counted, since it uses no stack and a server may loop that way for ever. The compiler accepts such a function today.
- **A stop page on Linux.** The call that gives the total memory also gives how much is free, so the start routine places the guard page by that. A program that never gets so deep pays nothing. When the page is touched, the handler reads the free memory again. It moves the page further down if there is room, which moves no data, and otherwise writes that memory ran out because the recursion is too deep, and exits with 1.
- **A message on Windows.** Windows raises `STATUS_STACK_OVERFLOW` by itself when it cannot add a page, and the handler writes the same message.

The last two are a best effort. Another program, or the program's own heap, can take the memory before the page is reached, and Linux may then slow down or kill the program with no message. Where the page goes and how little free memory counts as none are to be settled when it is built. The trial used half of the free memory, and 16 MB.

### Measurements

Measured on 23 December 2026 with a C program outside qdx, on one machine:

| | Linux (WSL2) | Windows |
| --- | --- | --- |
| Reserved | 15,852 MB in 0.001 ms | 32,488 MB in 0.012 ms |
| 50,000,000 calls deep, a record borrowed at the start still right | Yes | Yes |
| 200 threads with a stack of that size each | Yes | Yes |
| Addresses limited to about 4 GB | 1,981 MB after halving three times | Not tested |

Endless recursion, with the page placed at half of the free memory:

| | Without | With |
| --- | --- | --- |
| Linux, limited to 1 GB | Killed with no message after 0.66 s | Message after 0.65 s |
| Linux, about 14 GB free and swap on | Still running after 40 s, another program stalled for 2 s | Message after 9.8 s, no stall |
| Windows, limited to 1 GB | Ended with no message after 11.8 s | Message after about 2.6 s |

### Trial in the compiler

On 23 December 2026 a copy of the compiler was changed to this stack. It builds itself on it and reproduces itself. 1,273 checks passed and 2 failed. Both test the stack built today, one that it is copied when it cannot grow and one that a recursion 100,000,000 calls deep runs out of memory, which now succeeds. The benchmarks ran the same counts.

| | Today | Never moves |
| --- | --- | --- |
| Program that does nothing, Linux | 0.105 ms | 0.106 ms |
| Compiler builds `tasks`, Linux | 304 ms | 302 ms |
| 50,000,000 calls deep, Linux | 514 ms | 516 ms |
| 10,000,000 calls deep, Windows | 760 ms | 710 ms |
| Endless recursion, whole memory, Linux | Killed with no message after 6.7 s | Message after 10.8 s, another program stalled for 2.4 s |
| Endless recursion, 1 GB for each process, Windows | Message | Message |
| Endless recursion, 1 GB control group, Linux | Killed with no message | Killed with no message |

- **Containers.** The last row is a gap. The handler reads the free memory of the machine and not the limit of the control group, so it has to read that too.
- **Passing a record.** Reading a record of 20 fields took 1.83 ns a call with each field passed and 1.36 ns with its address. Up to 8 fields there was no difference. The address was one on the heap, since records cannot be on the stack yet.

Linux with strict overcommit is not tested. Until this is built, the rules in `reasons.md` hold.

## Many stack arguments

The callee removes its stack arguments with `ret 8n`, which takes 16 bits, so a function with more than 8,191 stack arguments will return with `pop rcx`, `add rsp, 8n`, `jmp rcx`. That is the machine's limit, not a number of qdx's, and no function has that many.

## Workers

`rt_sigaction` is set once, by the start routine, before any worker exists, and never changed, so nothing races on it. Everything that differs between threads is reached from the faulting thread's own saved `r13`. Each worker will get a block with the same slots, its own stack mapping and its own `sigaltstack`, set up before the worker runs any qdx code. The kernel delivers `SIGSEGV` to the thread that faulted, so two workers growing at once each read and write only their own block, and no thread-local register such as `fs` is needed.

On Windows each worker gets a reservation of its own, made top-down as the main stack's is, with its bounds written into its own TEB, since Windows checks the faulting thread's TEB when the vectored handler returns. A worker's stack must not move either, since the same function runs on both. How much each worker reserves is open. As much as the machine's memory for each fits on most machines, but 256 threads with 512 GB each would take all 128 TB of addresses a program has.

## Order of work

1. The stack that never moves, right before `O1`, whose records on the stack depend on it.
2. The return for more than 8,191 stack arguments, when a program first needs it.
3. Worker stacks, with `P11` in `roadmap.md`.

## Sources

- Windows dispatch on the faulting stack and the TEB bounds: [Go's `signal_windows.go`](https://go.dev/src/runtime/signal_windows.go?m=text), [Go issue 21382](https://go.googlesource.com/go/+/78561c4ae9b18e111ef0e25478f24e5e21dcff69).
