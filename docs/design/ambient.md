# Accumulating ambients and more capabilities (`C1`)

Status: partly built, and written before the decision of 24 December 2026 that ambients leave the language (`state.md`). What is not built here has not been designed again since, and `parallelism.md` proposes to gather by returning from a branch in place of `collect` and `reduce`. Read-only ambients, `ambient mut`, `let mut`, `with`, `using` and the `io` and `arguments` capabilities are built and documented in `docs/content/language/ambients.md`, with the reasons in `docs/content/internals/reasons.md`. What remains depends on `P11` (`parallelism.md`) and on the seeded random numbers of `E1`. It builds on the capability rules described under Capabilities are permissions in `docs/content/internals/reasons.md`.

## Accumulators

Code that gathers results along a walk, such as the errors a checker finds, can use an `ambient mut` holding a list today, but two branches of a `join` cannot both update one, since the result would depend on which finished first. An accumulator is an ambient that only grows, so the branches can each grow their own and the two can be joined in a fixed order.

```qdx
ambient collect errors: List[bytes]
ambient reduce total: i64 = 0 by add
```

`emit errors "missing field"` adds to a `collect` ambient, and `emit total 3` combines into a `reduce` ambient with its function. `with collect errors { ... }` starts one empty, and the block reads it like any ambient, so it can return it.

Inside `join(left, right)` each branch starts from the empty list or the stated starting value and builds its own, and after both finish the parent gets `combine(left, right)`, always with the left branch first. The answer is then the same on any number of cores, as long as the combining function is associative, which the compiler cannot check, so a `reduce` ambient's documentation must say it.

## Rules inside `join`

- A read-only ambient can be read by both branches.
- An `ambient mut` bound outside the `join` cannot be updated inside it, which is refused when compiling. A branch can open its own `with mut`.
- `io` cannot be used inside a branch, so the output of a program does not depend on the schedule.
- `collect` and `reduce` ambients work as described above.

## More capabilities

The engine and the tests of `T3` need time and random numbers that a test can replace. These are ambients like `io`, such as `ambient mut random: prng` and `ambient clock: fn() -> i64`, bound by `main` to the real sources and by a test to seeded ones. They wait for the seeded generator of `E1`.

## Lowering

An accumulator is lowered as an `ambient mut` is, as an extra parameter and an extra result. A `join` passes each branch the starting value and receives each branch's value beside its result, then combines them, so no locks are needed.

## Order of work

1. `collect` and `reduce` ambients with `emit` and `with collect`, usable without `join`.
2. The rules inside `join` and the combining, with `P11`.
3. The `random` and `clock` capabilities, with `E1`.
