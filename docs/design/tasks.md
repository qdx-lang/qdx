# Tasks and waiting (`C3`)

Status: draft, rewritten 25 December 2026 for ownership (`ownership.md`), permissions (`capabilities.md`) and the fixed stack (`stack.md`). Nothing here is built. Three parts are decided, that a started task is `linear`, that its stack is 64 MB and that `cancel` ends one early.

`join` (`parallelism.md`) spreads calculation over the processor and gives the same result as one thread. A task is for a program that waits for many things, such as a server. What such a program does depends on what arrives first.

## The rule

**Many can read a value, or one can change it, and never both at once.** It is the rule of `ownership.md`, and it holds the same between threads as inside one. It is checked when compiling, so it costs nothing while the program runs. `parallelism.md` describes `Send`, the trait that keeps it between threads.

## The target

Everything Tokio does, except how little memory a waiting task takes there.

| First version | Later |
| --- | --- |
| `start`, `wait`, groups and `cancel` | `Mutex`, `RwLock` and `Semaphore` |
| `channel` | Channels for one message, from one to many, and for the latest value only |
| `sleep`, `within` and `first_of` | A timer that repeats |
| Network | Signals |

**No `async` and no `.await`.** Every task has a stack of its own, so a function that waits needs no mark and there is one kind of function. The price is memory. A waiting task takes about 8 KB, where one of Tokio needs 64 bytes and what it stores itself. A million idle connections take about 8 GB. Go makes the same choice with stacks that start at 2 KB, which it can do because it copies a stack that grows.

## A task

A task is a function that runs on a stack of its own. When it waits, for example in a `read` with no data yet, its worker leaves that stack as it is and runs another task.

- **One kind of function.** Any function can wait, because its variables stay on the task's stack. `std` needs one `read`, which moves to another task inside a task and simply waits outside one. Rust's `async` makes a second kind of function, needs a `Box` at each level of a recursion, and needs `Pin` to borrow across a wait.
- **Nothing for a program without tasks.** The code that switches is in the program only when it is reached.

## Starting and waiting

The names are not decided.

```text
let a = start(move || save(first, "a.txt"));
let b = start(move || save(second, "b.txt"));

let saved_a = a.wait();
let saved_b = b.wait();
```

- **A started task is `linear`,** so one that is never waited for does not compile. In Zig, whose `std.Io` is close to this design, that is a mistake the compiler does not report.
- **A task can borrow from the function that starts it.** Rust has to refuse this, because the handle of a task can be forgotten there while the task goes on. Here the handle cannot be forgotten. It carries the lifetime of what the task borrows, so it is waited for before that value ends. Such a handle cannot be sent through a `channel`, because two tasks that hold each other's handles could keep both from ever being waited for.

```text
let config = read_config()?;
let a = start(|| serve(&config, first));
let b = start(|| serve(&config, second));
```

- **Giving a task a `linear` value.** A closure cannot take one, since it would be lost if the closure were never called. `start_with(file, |file| copy(file))` takes the value as an argument and passes it on, so an open file can be given to a task.
- **A stop in a task** stops the whole program with its message, as anywhere else. A failure the program should survive is a `Result`, and `wait` returns it.

### Leaving early

```text
let a = start(|| fetch(&first));
let b = start(|| fetch(&second));
let one = a.wait()?;
```

The `?` would leave while `b` is still running, and `b` is `linear`, so this does not compile. The writer waits for both first, or cancels one.

**Decided.** `b.cancel()` asks the task to end and waits until it has. Whatever the task is waiting for then returns an error that says it was cancelled, and the task leaves through its ordinary `?`. Files are closed and values are dropped as always. A task that only calculates is not interrupted.

A task that is cancelled while it waits for a `channel` has taken nothing from it, so no message is lost.

### Time and the first to finish

```text
let page = within(seconds(5), || fetch(&url))?;

match first_of(|| fetch(&main), || fetch(&backup)) {
  First(page) => page,
  Second(page) => page
}
```

- **`within`** gives an error when the time runs out, after it has cancelled what was running.
- **`first_of`** gives the result that comes first and cancels the other. The loser leaves through its ordinary error path, so its files are closed. Tokio's `select!` drops it in the middle of its work.
- **Permissions.** `sleep` and `within` use `clock`. `first_of` uses `tasks`, since its result differs between runs.

### Many tasks

A server starts a task for each connection and cannot keep a name for each. A `Tasks` group holds any number of them and is itself `linear`. Starting one in the group, taking the next finished one and waiting for all the rest are enough for a server.

## Sharing data that changes

- **A `channel` comes first.** It moves a value from one task to another, so one task owns it at a time. It has a fixed length, and sending to a full one waits. A fast sender can then not fill the memory.
- **A `Mutex` may come later,** if a real server is too slow without it. It would hold its value and give it only to a closure, as in `online.change(|n| n = n + 1)`, so unlocking cannot be forgotten.
- **A `static mut` is refused in a task,** since two tasks could change it at once. A closure that uses one has no `Send`, which `start` asks for. Only code outside every task can use one.
- **A task may hold an `Arc[T]`** and never an `Rc[T]`, for the reason in `parallelism.md`. The error for an `Rc` suggests `Arc`.

## What a reader sees

The order in which tasks arrive differs between runs, so a function that receives from a channel or takes the next finished task has a permission, `tasks`, and says so in `#[uses(tasks)]`. Tests and `const fn` have none.

Starting a task and waiting for it by name gives the same result every time, as long as the task itself does. That needs no permission of its own, and what the task uses counts for the function that writes it.

## When nothing can go on

When every task waits for another one, and none waits for the OS, the program can never go on. The runtime sees this and stops with an error that names where each waits, up to a few. Go does the same.

## Stacks and workers

- **The stack of a task** is 64 MB of addresses, like every stack. It always starts empty, so a task stops at the same depth every time. About 2 million fit in the addresses of a program.
- **Real memory** was 8.3 KB for a stack with one page touched, which is 4 KB of stack and 4.3 KB of page tables. 100,000 tasks take about 830 MB.
- **A stack that is done** goes back to a pool and is used again. How much of its touched memory is given back to the OS first is to be measured.
- **The guard page** makes two memory areas of each stack on Linux when it is set with `mprotect`. The usual limit of 65,530 areas would stop a program near 32,000 tasks. `MADV_GUARD_INSTALL`, from Linux 6.13, needs no area of its own, and 100,000 stacks took as long with either. The first task tries it and falls back to `mprotect`, so the floor stays Linux 5.14.
- **Work that blocks,** such as reading a large file where the OS has no way to wait for it, runs on an extra thread by itself. The other tasks go on, and the writer marks nothing. Tokio has `spawn_blocking` for it.
- **Workers** are those of `join`. A task may go on with another worker after it waited. A program cannot see that, because nothing in it belongs to a thread, so it is only a question of speed.

## Open

- **How a worker waits for the OS.** `io_uring` or `epoll` on Linux and completion ports on Windows.
- **A task that calculates for long** keeps its worker, and the others wait. Go interrupts such a task. Whether qdx has to is not known.
- **The size of a `channel`** and whether one without a length exists.

## Order of work

After `join`, whose stacks and workers it uses.

1. `start`, `wait` and `cancel` with borrowing and `linear` handles, on the workers of `join`.
2. Waiting for the OS on Linux, then on Windows, with `sleep`, `within` and `first_of`.
3. Groups and `channel`.
4. A small server, measured with tasks that stay on their worker and with tasks that move, and against Tokio and Go.
5. The later column of the target.

## Sources

- [Tokio, spawning](https://tokio.rs/tokio/tutorial/spawning), for the target and the size of a task
- [Zig's New Async I/O](https://kristoff.it/blog/zig-new-async-io/), [Asynchrony is not Concurrency](https://kristoff.it/blog/asynchrony-is-not-concurrency/), and `std/Io.zig` and `std/Io/Uring.zig` of Zig 0.17.0
- Guard pages and the limit on memory areas, [kaikai issue 3327](https://github.com/lnds/kaikai/issues/3327) and [Linux 6.13 guard pages](https://lwn.net/Articles/1011366)
- Why Rust cannot let a task borrow, [the scoped task trilemma](https://without.boats/blog/the-scoped-task-trilemma/)
