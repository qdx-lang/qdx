# Measuring programs (`T6`)

Status: decided on 27 December 2026. `qdx build --stats` is built and documented in `docs/content/reference/commands.md`. `--profile` comes next, then `--coverage`, then `--debug`.

## `--profile`

One report of where a program spends its work, for `qdx build` and `qdx run`. It replaces `--count-instructions` and `--profile-regions`.

- **What it shows.** The total number of instructions with their classes, then each function with its own instructions and calls, most instructions first, then each region with its runs and memory.
- **How it counts.** The linker already puts a counter before every instruction. Each one also adds to a counter of the function it lies in. Those counters lie in a block on the heap that the program makes at its start, as the counters of regions do now.
- **What it counts is what runs.** A function that was copied into its caller counts there, since that is where the processor spends the work.
- **The report is written in qdx.** The two reports of today are machine code written by hand, which cannot sort. The entry calls a function of `std/runtime` with the names and the counters instead, and the function sorts and prints them. It runs after the counters are read, so it does not count itself.
- **The instruction total stays exact,** since the cases that compare two programs depend on it.
- **`qdx bench` keeps its own build.** Its programs read the counters while they run, through `raw_count`, so they need the totals and neither the counters of functions nor the report.

## `--coverage`

`qdx test --coverage` runs the tests and reports what they reached. It replaces the count that only follows calls and runs nothing.

- **What it counts.** Every function, and every branch of an `if` and a `match`, of the directory under test.
- **Where the counters go.** Into the checked program, before the optimiser, which joins, copies and drops branches. A counter is an effect, so no later step may remove it.
- **Generic functions count once.** All copies of a function share the counters of its place in the source.
- **Tests run one at a time in processes of their own,** so each writes its counters to a file, and the runner adds them up. A test whose result is cached did not run, so its counters are kept in the cache beside the result.
- **What it prints.** For each directory the share of functions and branches reached, and with a path given the place of each one that was not.
- **Cases are not included.** They run whole programs, and `check` reports only what the unit tests reach.

## `--debug`

Names and line numbers for debuggers and `perf`, in place of `--symbols`, as DWARF on Linux and in the program database on Windows. Every step of the optimiser has to keep the place each instruction came from. It waits for `B2`, which rebuilds the steps that would have to.

## Order of work

1. The report in qdx, with the counters that exist.
2. Counters for each function, and `--profile` in place of the two old options.
3. Counters for branches, and `--coverage`.
4. `--debug`, after `B2`.
