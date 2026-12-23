# Tasks and waiting

Status: draft, 23 December 2026. Nothing here is built or tested in qdx. One part is decided, that a started task is `linear`. Everything else is a proposal.

`join` (`parallelism.md`) splits heavy calculation over the processor. This note is about the other need, a program such as a server that waits for many things at once.

## Tasks

A task is a function that runs on a stack of its own, as a goroutine does in Go. When it waits, for example in a `read` with no data yet, the thread leaves its stack as it is and runs another task.

- **One kind of function.** Any function can wait, because its variables stay on the task's stack. `std` needs one version of `read`, which switches to another task inside a task and simply waits outside one. Rust's `async` makes a second kind of function, needs a `box` at each level of a recursion, and needs `Pin` to borrow across a wait.
- **Nothing for programs that start no task.** The scheduler is in the program only when it is reached.

## Starting and waiting

The names are not decided.

```text
let a = start(move || save(first, "a.txt"));
let b = start(move || save(second, "b.txt"));

let saved_a = a.wait();
let saved_b = b.wait();
```

**Decided.** A started task is `linear` (`ownership.md`), so one that is never waited for does not compile. In Zig, whose `std.Io` is close to this design, that is a mistake the compiler does not report.

## Threads

- One thread accepts connections and hands them to about one worker thread for each processor thread. Each worker runs many tasks.
- A task holds only what is safe on any thread, so one that holds an `rc` is refused and the error suggests `arc`. The compiler checks this without anything written in signatures. Two tasks can never change the same value, since a `&mut` is exclusive and there is no global that changes.
- Under that rule a program cannot tell whether a task stays on its worker or moves to a free one, so it is a question of speed, to be measured.

## Sharing data that changes

- **`channel`** comes first. It moves a value to another task, so one task owns it at a time.
- **`mutex`** may come later, if a real server is too slow without it. It would hold its value and give it only to a closure, as in `online.change(|n| n = n + 1)`, so locking and unlocking cannot be forgotten. Deadlock stays possible, and so would a cycle of `arc` values that is never freed.
- The order in which tasks arrive differs between runs, so both need a capability and neither can be used in a `join` branch.

## Stacks

Each task reserves addresses for a stack that never moves, as in `stack.md`.

- **64 MB each**, as a first number. It is the most that leaves room for a million tasks, since 128 TB of addresses hold about two million. Zig 0.17 reserves 60 MB for each task on Linux.
- **Real memory** is about 8 KB for a small task, by estimate, 4 KB of stack and about 4 KB the system needs to map it.
- **The guard page.** With `mprotect` each stack takes two memory areas, and Linux allows 65,530 for each process by default, which stops a program near 32,000 tasks. `MADV_GUARD_INSTALL`, from Linux 6.13, needs no area of its own. The first task tries it and falls back to `mprotect`, so the floor stays Linux 5.14.

## Open

- A closure cannot take a `linear` value (`ownership.md`), and a task starts from a closure, so a task cannot be given one, such as a file being written.
- A task still running has to be finished before `?` leaves early. Zig cancels it with `defer`. Whether and how a task can be cancelled is open.
- Waiting for many tasks at once needs a group.
- How the workers wait on Linux and on Windows.

## First tests

1. 100,000 stacks of 64 MB, their real memory and the guard pages, on Linux and Windows.
2. The cost of switching between two tasks.
3. A small server with tasks that stay on their worker and with tasks that move.

## Sources

- [Zig's New Async I/O](https://kristoff.it/blog/zig-new-async-io/), [Asynchrony is not Concurrency](https://kristoff.it/blog/asynchrony-is-not-concurrency/), and `std/Io.zig` and `std/Io/Uring.zig` of Zig 0.17.0
- Guard pages and the limit on memory areas: [kaikai issue 3327](https://github.com/lnds/kaikai/issues/3327), [Linux 6.13 guard pages](https://lwn.net/Articles/1011366)
