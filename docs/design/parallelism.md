# Fork and join (`P11`)

Status: draft, rewritten 25 December 2026 for ownership (`ownership.md`), permissions (`capabilities.md`) and the fixed stack (`stack.md`). It replaces the design of 24 November 2026, which was older than all three. Nothing is built.

`join` spreads heavy calculation over the processor. `tasks.md` is about waiting for many things at once. Both run on the same workers and stacks.

## The rule

**Many can read a value, or one can change it, and never both at once.** It is the rule of `ownership.md`, and it holds the same between threads as inside one. It is checked when compiling, so it costs nothing while the program runs.

Threads add one thing to check, which is whether a value can be changed without its writer seeing it. The trait `Send` says that it cannot.

- **A type has `Send`** when everything it holds has it. The compiler works this out, and nobody writes it on a type. It is the one trait a type has without an `impl`, because it follows from what the type holds.
- **`Rc[T]` has no `Send`,** since copying one changes a count that others use. `Arc[T]` has it when `T` does.
- **A closure has `Send`** when all it holds has it and it uses no `static mut`.
- **A generic function asks for it,** as in `par[T: Send]`, so its signature shows that it passes values to other threads.
- **Rust needs a second trait, `Sync`,** for types such as `Cell` that change while others only read them. qdx has none, so what can move to another thread can also be read by several.

## Requirements

In order of importance:

1. **No data races,** refused when compiling.
2. **The same result as one thread** for a function without a permission. It gives the same value and stops in the same way on any number of cores and under any schedule. Running out of memory is the one exception, since it depends on the machine already.
3. **Nothing is copied at a join.** A value made in a branch is moved to the parent as its words.
4. **No cost to a program without it.** Such a program has no workers and no atomic instruction.
5. **One primitive.** The compiler and the runtime know `join`, and everything else is written in `std`.
6. **No number picked by feel.** The number of workers is the number of processor threads the OS lets the program use.

## Writing it

```text
pub fn join[A: Send, B: Send, L: Send + once fn() -> A, R: Send + once fn() -> B](left: L, right: R) -> (A, B)

let (low, high) = join(|| sum(&prices.slice(0, half)), || sum(&prices.slice(half, count)));
```

- **A branch can borrow from its parent.** The parent waits, so everything it holds stays alive, and the stack never moves. Both branches may read one value. Two branches may change two parts of one `Vec` through `split_at_mut`, and the ownership rules already refuse two that change the same part.
- **A branch may use what its writer may use.** A closure's permission counts for the function that writes it (`capabilities.md`), so two files can be read side by side in a function with `#[uses(fs.read)]`. The signature already tells the reader that the result depends on the outside. When both branches print, their lines come in any order.
- **Gathering** is returning. A branch that finds errors returns them beside its value, and the parent puts the left ones first. The `collect` and `reduce` ambients that `ambient.md` planned for this are not needed, and ambients leave the language (`state.md`).

### In `std`

The target is everything Rayon does. All of it is written in `std` over `join`.

```text
let total = prices.par().map(|p| p.with_tax()).filter(|p| p > 100).sum();
```

- **`.par()` starts a chain** that runs in parallel. Nothing runs until the last step, and the items are then gone through once, with no list made between two steps. Each step keeps the type of its closure, so the whole chain can be inlined.
- **Steps** are `map`, `filter`, `flat_map`, `zip`, `enumerate` and `chunks`.
- **Ends** are `to_vec`, `fold`, `reduce`, `sum`, `min`, `max`, `count`, `any`, `all`, `find` and `each`.
- **In place** it starts with `.par_mut()`, which gives each item or chunk to one branch as `&mut`, through `split_at_mut`. `par_sort` and `par_sort_by` work in place too.
- **The order is kept.** `to_vec` gives the items in their order, and `find` gives the first match.
- **Adding floats gives the same sum every time,** because the tree in which parts are combined depends only on the number of items. It can differ from a `fold` on one thread, which adds from left to right.
- **Stopping early.** Once `find`, `any` or `all` has its answer in one part, the parts after it end. The parts before it still finish, since one thread would have gone through them first.
- **No size to choose.** Work is split further only while some worker has nothing to do.

These are for tuning or for special programs, and come last.

- **`at_least(n)`** in a chain keeps parts from getting smaller than `n` items. It changes speed and no result.
- **`find_any`** gives whichever match comes first, which can be faster than `find`. Its result differs between runs, so it needs the permission `tasks` (`tasks.md`), and a function without permissions keeps its promise.
- **A pool of its own.** `workers(4).run(|| ...)` runs everything inside on four workers of its own, so that one part of a program cannot take all of them.

Starting any number of jobs that are not items of a list is what the groups of `tasks.md` are for. Rayon has `scope` and `spawn` for it.

## Stopping

A stop takes effect when every branch before it, in the order one thread would run them, has finished.

- **The left branch stops.** The program stops at once and does not wait for the right one.
- **The right branch stops.** The stop is kept until the left branch has finished. If the left one stops too, its message is the one written. If the left one never ends, neither does the program, as on one thread.
- **What was done stays done.** A file the right branch wrote is there, even when the left one stops.
- **What counts.** This covers `panic`, a division by zero, an index outside a `Vec` and a recursion that is too deep.
- **How.** A branch that stops on another worker writes its message into the `join` it belongs to and gives its worker back. Nothing on its stack is dropped, because the program is about to end.

## Stacks

A branch that another worker takes runs on a fresh stack, and it starts at the depth where the parent called `join`.

- **Why the depth counts.** On one thread the right branch runs on the parent's stack, below everything the parent has there. Given a whole empty stack it would reach deeper, so a program could stop on one run and pass on the next. Starting lower in the fresh stack gives it exactly the same room. The pages above are never touched and cost nothing.
- **Why a fresh one.** A waiting worker that ran other work on top of its own stack would have less room than one thread has, and the program could stop only because of the schedule.
- **Waiting.** A worker whose left branch is done, while the right one is still running elsewhere, leaves the parent's stack as it is and takes other work. Whichever branch finishes last goes on with the parent. Moving to another stack took about 6 ns in a trial.

## Workers

- **Taking work.** Each worker keeps the right branches it has not started in a queue of its own. It takes back the newest, and a worker with nothing to do takes the oldest of another. When nobody takes a branch, a `join` is a few instructions and two calls.
- **Sleeping.** A worker with nothing to do sleeps in the kernel, with `futex` on Linux and `NtWaitForAlertByThreadId` on Windows. It never waits by spinning for long.
- **Starting.** The workers start at the first `join` or task the program reaches.

## Memory

| Belongs to a worker | Belongs to a stack |
| --- | --- |
| The freelists of the allocator | The bump heap of its regions |
| The queue of branches | How deep it started |
| The small stack for the fault handler | |

- **Why the bump heap goes with the stack.** A parent may go on with another worker after a `join`, while a region it opened is still open. The region has to find its own memory there.
- **What crosses a join** is in owner memory, never in a bump heap, so a branch never allocates in a region of its parent. Regions a branch opens itself are its own. `O2` may later give a branch a region whose results move up.
- **A block freed by another worker** goes back to the worker that made it, as `ownership.md` describes.

## Shared ownership

`Rc[T]` counts with a plain number and `Arc[T]` with an atomic one (`ownership.md`). Two threads that change a plain count at once can lose a change, so an `Rc` stays on one thread.

- **A closure given to `join` that holds or borrows an `Rc`** has no `Send`. It is refused, and the error names the `Rc` and suggests `Arc`.
- **A branch can make and use an `Rc` of its own,** and cannot return it.

## Rejected

- **Threads in the language.** Their order differs between runs. Tasks cover the programs that need to wait.
- **A heap for each worker, copied at a join.** Every large result would be copied.
- **A smaller stack for branches.** The program would then stop or not depending on who ran the branch.
- **Running other work on top of a waiting stack.** Simpler, as no stack is ever left waiting, but it changes how deep a branch can go.

## Open

- **Counting instructions and `qdx bench`** need a count for each worker, added at the end.
- **Memory of many regions.** How large the bump heap of a stack starts.
- **What a `join` costs when nobody takes the branch.** It is measured first, because `.par()` depends on it.
- **A chain on one thread.** The same steps without `.par()` would serve ordinary code too. Whether `std` gets them, and in place of what, is for `library.md`.
- **The names** of the steps, ends and special forms.

## Order of work

After `O1` and `C2`.

1. Several stacks and moving between them, on Linux and Windows, in the runtime.
2. Workers, their queues, sleeping and waking, and freelists for each worker.
3. `join`, with the rule for stopping. Its test runs every program with 1, 2 and many workers and with a schedule that is shuffled on purpose, and compares value, message and exit status.
4. `.par()` with `map`, `filter`, `fold`, `sum` and `to_vec`, then BLAKE3 (`tree_cv`) and `tasks -- check`, measured from 1 to 24 threads, with 10 GiB/s or more for BLAKE3 as the target.
5. The other steps and ends, `.par_mut()` and sorting, each measured against Rayon on the same work.
6. `at_least`, `find_any` and pools.

## Sources

- Westrick et al., *Disentanglement in Nested-Parallel Programs* (POPL 2020)
- Blelloch et al., *Internally Deterministic Parallel Algorithms Can Be Fast* (PPoPP 2012), <https://jshun.csail.mit.edu/determ.pdf>
- Chase and Lev, *Dynamic Circular Work-Stealing Deque* (SPAA 2005)
- Tzannes et al., *Lazy Binary-Splitting* (PPoPP 2010), for splitting without a size
- [Rayon](https://github.com/rayon-rs/rayon), for the target
