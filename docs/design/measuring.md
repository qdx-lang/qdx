# Measuring programs (`T6`)

Status: decided on 27 December 2026. `--stats`, `--profile` and `--coverage` are built and documented in `docs/content/reference/commands.md`. What is left is below.

## A program writes a file, and `qdx` makes the report

A measured program writes only its counters when it ends, with the names they belong to, and `qdx` sorts and prints them. gcc, clang and Go split it the same way. A report inside the program would change what is measured, because a function of `std` that both the program and the report call has two callers and is no longer copied into one.

## A faster `--profile`

Every instruction raises its counters on its own, which made one build with the compiler about 50 times slower. Instructions in a row that nothing jumps into always run the same number of times, so one addition for the whole run would do.

## `--debug`

Names and line numbers for debuggers and `perf`, in place of `--symbols`, as DWARF on Linux and in the program database on Windows. Every step of the optimiser has to keep the place each instruction came from. It waits for `B2`, which rebuilds the steps that would have to.
