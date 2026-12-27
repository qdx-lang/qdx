# Measuring programs (`T6`)

Status: decided on 27 December 2026. `--stats` and `--profile` are built and documented in `docs/content/reference/commands.md`. `--coverage` comes next, then `--debug`.

## A program writes a file, and `qdx` makes the report

A measured program writes only its counters when it ends, with the names they belong to, and `qdx` sorts and prints them. gcc, clang and Go split it the same way. A report inside the program would change what is measured, because a function of `std` that both the program and the report call has two callers and is no longer copied into one.

## `--coverage`

`qdx test --coverage` runs the tests and reports what they reached. It replaces the count that only follows calls and runs nothing.

- **What it counts.** Every function, and every branch of an `if` and a `match`, of the directory under test.
- **Where the counters go.** Into the checked program, before the optimiser, which joins, copies and drops branches. A counter is an effect, so no later step may remove it.
- **Generic functions count once.** All copies of a function share the counters of its place in the source.
- **Tests run one at a time in processes of their own,** so each writes its counters to a file, as with `--profile`, and the runner adds them up. A test whose result is cached did not run, so its counters are kept in the cache beside the result.
- **What it prints.** For each directory the share of functions and branches reached, and with a path given the place of each one that was not.
- **Cases are not included.** They run whole programs, and `check` reports only what the unit tests reach.

## `--debug`

Names and line numbers for debuggers and `perf`, in place of `--symbols`, as DWARF on Linux and in the program database on Windows. Every step of the optimiser has to keep the place each instruction came from. It waits for `B2`, which rebuilds the steps that would have to.

## A faster `--profile`

Every instruction raises its counters on its own, which made one build with the compiler about 50 times slower. Instructions in a row that nothing jumps into always run the same number of times, so one addition for the whole run would do.
