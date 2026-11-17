# Testing

Status: mostly built, 17 November 2026. `test` declarations, the test executable and `qdx test <program>` are documented in `docs/content/language.md` under Tests and in `docs/content/tools.md`. What remains is below. This is the "Tests" part of "The qdx commands" in `modules.md`.

## Requirements still to meet

- **R8.** A failure report is enough to fix the problem without re-running or opening another file.
- **R9.** Output grows with the number of failures, not with the number of tests or the size of values.
- **R12.** One test, one function's tests, one directory or the whole workspace can be run on its own.
- **R16.** Everything is in-house, and no number is picked by feel.

## Findings that still apply

- Verbose test output is one of the largest token costs in agent loops. Several runners now have agent modes that print only failures and a summary. Microsoft's testfx RFC, Vitest's agent reporter and studies of SWE-bench trajectories all report reductions of 90% or more.
- An agent under pressure to make tests pass will sometimes rewrite or weaken the tests instead (ImpossibleBench, and work on reward hacking). Expected values are therefore never written by the tool.
- Mutation testing is the established check that a test can actually fail. Meta's ACH and recent agent workflows use surviving mutants as feedback.
- Unison caches test results by the hashes of the code a test depends on, which is sound because its tests cannot do IO.

## Decisions

### Large values in reports (R8, R9, R16)

Today a failing comparison prints both sides in full. A fixed print limit would be a number picked by feel, so a failing comparison will instead report where the two sides first differ, found by the same walk `==` makes:
- **Records, and union values with the same case:** the walk goes into the fields in declared order.
- **Lists:** item by item.
- **Bytes:** at the first differing byte, it shows the line holding it on each side.

The report gives the path to that point and both values there, one level deep, with deeper parts shown as `name(...)`. One level is the least that shows what differs, so it is not a tuning number:

```text
claim: sorted([3, 1, 3]) == [1, 3, 3]
differs at [2]: left has no item, right has 3
```

Both full values are written to the failing test's directory as `left.txt` and `right.txt`, so nothing needs a re-run to see them. The report's size depends on what differs, not on how big the values are.

### What stays outside

- **The compiler's own behaviour.** Programs that must compile, be rejected with a message, or stop at an exact position test the language itself. They are the compiler suite's cases, designed in `compiler-suite.md`, not `test` declarations. A world's generated functions are the language's own too; a program's tests check its own functions that use a world.
- **Doc pages.** The `output`, `status`, `error` and `stops` blocks stay as they are.
- **Printed output as a claim.** There is none. Code that prints returns its text to a function that prints it, and the test checks that text.

## `qdx test` with no program (R12)

Designed in `compiler-suite.md`: once the compiler suite's cases are data and not `.qdx` files, every directory that declares tests is real code, and `qdx test` with no program runs all of them.

## Later steps, designed for now

- **Cached results (R9, R12).** A test's result is kept with a hash of every declaration and embedded file it reaches, and is re-run only when that hash changes. Tests cannot read arguments or their environment, and start in an empty directory, so the hash covers everything that decides the result. This needs a hash in `std`, which the libraries step of `modules.md` already plans.
- **Mutation runs.** `qdx test --mutants <program> <function>` changes one operator, comparison or branch at a time in the checked tree of that function, runs its tests, and lists the changes no test caught. A test's subject says which tests to run. This is the built-in form of the rule "name the change that would make the test fail".
- **Generated inputs.** Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. They need their own design.

## Order of work

The compiler cannot use a feature in the same change that adds it, so each compiler step ends with a reseed.

1. Reports show the first difference of large values, with both full values written to the failing test's directory. Reseed.
2. Move the tests of `std`, `engine` and the compiler's own functions into declarations. Keep the tests of the language in the compiler suite.
3. `qdx test` with no program, after step 2 of `compiler-suite.md`.
4. Later: cached results, then mutation runs.

## Sources

- Unison test caching: <https://www.unison-lang.org/docs/usage-topics/testing>
- Agent-oriented test output: <https://github.com/microsoft/testfx/issues/8824>, <https://pvrlabs.xyz/articles/coding-agent-test-output.html>
- Tests rewritten to pass: <https://arxiv.org/pdf/2510.20270>
- Mutation testing for agent-written tests: <https://arxiv.org/html/2501.12862v1>
