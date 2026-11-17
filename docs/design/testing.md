# Testing

Status: partly built, 17 November 2026. `test` declarations, their rules and the leaving out of tests from executables are built and documented in `docs/content/language.md` under Tests. Running them is not, and is what remains below. This is the "Tests" part of "The qdx commands" in `modules.md`.

## Requirements

In order of importance. Each decision below names the requirements it serves.

- **R4.** No hidden setup: no fixtures, setup or teardown, shared state or mocking. Everything a test depends on is in its body or in functions it calls.
- **R5.** A test gives the same result on every run and in any order, and cannot affect another test.
- **R8.** A failure report is enough to fix the problem without re-running or opening another file.
- **R9.** Output grows with the number of failures, not with the number of tests.
- **R10.** Output is plain and stable: a fixed format and order, no colour, no timing.
- **R11.** One search finds a test, and a failure line leads straight to it.
- **R12.** One test, one function's tests, one directory or the whole workspace can be run on its own.
- **R13.** One run reports every failure.
- **R15.** A test can claim a value, or that the code stops with a given message.
- **R16.** Everything is in-house, and no number is picked by feel.

The other requirements, one rule per test, tests next to their code and checked on every build, are met by the built part.

## What other tools do

| Tool | What it shows |
| --- | --- |
| Swift Testing | The `#expect(a == b)` macro shows the value of each subexpression on failure: the compiler can turn an ordinary comparison into a detailed report. |
| Roc | A failing literal comparison printed nothing, and users reported that as a problem. |
| Pyret | A stop can be claimed with `raises`, and a failure shows both values. |
| Unison | Results are cached by the hashes of the code a test depends on. Tests cannot do IO, so caching is sound. |
| OCaml `ppx_expect` | The tool writes expected output into the source on request ("promote"), which makes wrong behaviour as cheap to accept as right behaviour. |

Findings about agents:

- Verbose test output is one of the largest token costs in agent loops. Several runners now have agent modes that print only failures and a summary. Microsoft's testfx RFC, Vitest's agent reporter and studies of SWE-bench trajectories all report reductions of 90% or more.
- An agent under pressure to make tests pass will sometimes rewrite or weaken the tests instead (ImpossibleBench, and work on reward hacking).
- Mutation testing is the established check that a test can actually fail. Meta's ACH and recent agent workflows use surviving mutants as feedback.

## Decisions

### Reports (R8, R15)

On failure of a value claim, the generated code reports:
- the test's position, subject and name
- the claim's source text
- the first failing part
- the value of each operand of that part

A stop claim fails when the body returns, or stops with another message, and the report says which.

Values are printed in qdx syntax, so an expected value can be copied into the test as written: `point(x: 3, y: 4)`, `[1, 3]`, `"a\n"`. The compiler writes one print routine for each type a claim compares, as it already writes a copy routine for each type a region keeps and a comparison routine for each type it compares.

How a value prints follows how it compares, so a report shows what `==` looked at:
- **A plain type** prints in qdx syntax.
- **An opaque type with `compared as f` or `ordered as f`** prints as `f` of its value: two failing maps show their entries, not two trees.
- **An opaque type without a view** prints its type name and nothing more. It has no `==`, so it can only appear as part of something else.
- **A world version** prints its tick and its live entity count. The report then names the first entity and component where the two versions differ.

### Large values in reports (R8, R9, R16)

A fixed print limit would be a number picked by feel, and printing a long list in full breaks R9. So a failing comparison reports where the two sides first differ, found by the same walk `==` makes:
- **Records, and union values with the same case:** the walk goes into the fields in declared order.
- **Lists:** item by item.
- **Bytes:** at the first differing byte, it shows the line holding it on each side.

The report gives the path to that point and both values there, one level deep, with deeper parts shown as `name(...)`. One level is the least that shows what differs, so it is not a tuning number:

```text
claim: sorted([3, 1, 3]) == [1, 3, 3]
differs at [2]: left has no item, right has 3
```

Both full values are written to the failing test's kept directory as `left.txt` and `right.txt`, so nothing needs a re-run to see them. The report's size depends on what differs, not on how big the values are.

### Tests are hermetic (R4, R5)

- Each test runs in its own process. qdx has no exceptions, so any stop ends the process, and this is the only way to keep a stop inside one test.
- The process starts in a new empty directory that belongs to that test, with an empty environment and no input. A file the test writes lands there. A passing test's directory is deleted. A failing test's directory is kept, and the report gives its path.
- Data a test needs comes from `embed` in a constant. It is read when the program is compiled and is part of the code, so it counts towards the test's dependencies.
- The language has no clock and no randomness, and tests cannot read the command line, so determinism needs nothing more.
- The test entry point picks the test to run from its first argument. Tests cannot read arguments, so the entry point's use of them never reaches a test.

### Output (R8, R9, R10, R13)

A fully passing run prints one line:

```text
241 passed
```

Each failure prints one header line, then indented details:

```text
FAIL std/list/list.qdx:48:1 sorted keeps_equal_items_in_order
  claim: sorted([3, 1, 3]) == [1, 3, 3]
  differs at [2]: left has no item, right has 3
FAIL engine/fixed.qdx:30:1 fixed_div dividing_by_zero_stops
  expected stop: "division by zero"
  returned: 0
2 failed, 239 passed
```

- **Order:** failures are listed by file path, then by line, whatever order the tests ran in.
- **The test's own output:** standard output and error are shown only for a failing test, after its details, labelled `stdout:` and `stderr:`.
- **Kept directory:** a failing test whose directory is not empty adds a line `files: <path>`.
- **Exit status:** 0 when everything passed, 1 otherwise. A compile error is reported as `qdx build` would report it.

### Running (R11, R12)

```text
qdx test                          every test in the workspace
qdx test <directory>              the tests of that directory
qdx test <directory> <name>       a function's tests, or one test
```

The header of a failure line holds the file and the name, which is all a re-run needs.

### A test that never ends (R16)

A fixed time limit would be a number picked by feel. Instead, `qdx test` handles SIGINT and SIGTERM by printing `HANG <file:line> <subject> <name>` for the running test and exiting with 1. An agent's tool timeout, or a person pressing Ctrl-C, then shows exactly which test hangs. This needs `rt_sigaction` in `std/sys`, which is an operating-system interface and so allowed.

### What stays outside

- **The compiler's own behaviour.** Programs that must compile, be rejected with a message, or stop at an exact position test the language itself. They stay data in `tasks/compiler_tests.qdx`, as `modules.md` says, including the `tests/stops/` group. A world's generated functions are the language's own too, so tests of them stay there; a program's tests check its own functions that use a world.
- **Doc pages.** The `output`, `status`, `error` and `stops` blocks stay as they are.
- **Printed output as a claim.** There is none. Code that prints returns its text to a function that prints it, and the test checks that text. This pushes printing to the edges of a program.
- **Promotion.** Expected values are not written by the tool. A failure shows the actual value in copyable form, so writing it in is one deliberate edit.

## Later steps, designed for now

- **Cached results (R9, R12).** Hermetic tests make Unison's scheme sound. A test's result is kept with a hash of every declaration and embedded file it reaches, and is re-run only when that hash changes. This needs a hash in `std`, which the libraries step of `modules.md` already plans.
- **Mutation runs.** `qdx test --mutants <directory> <function>` changes one operator, comparison or branch at a time in the checked tree of that function, runs its tests, and lists the changes no test caught. A test's subject says which tests to run. This is the built-in form of the rule "name the change that would make the test fail".
- **Generated inputs.** Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. They need their own design.

## Order of work

The compiler cannot use a feature in the same change that adds it, so each compiler step ends with a reseed.

1. Compiler: the test entry point, value claims with print routines, and stop claims. Reseed.
2. `qdx test`: one process per test, the test's own directory, the report, selection, and the SIGINT and SIGTERM handling. Reseed.
3. Move the tests of `std`, `engine` and the compiler's own functions into declarations. Keep the tests of the language in the compiler suite.
4. Later: cached results, then mutation runs.

## Sources

- Pyret testing: <https://pyret.org/docs/latest/testing.html>
- Swift Testing expectation capture: <https://sources.debian.org/src/swiftlang/6.2.3-1/swift-testing/Documentation/ExpectationCapture.md>
- Roc `expect` output: <https://roc-lang.github.io/zulip-export/stream/304641-ideas/topic/Pretty.20expect.html>
- Unison test caching: <https://www.unison-lang.org/docs/usage-topics/testing>
- `ppx_expect`: <https://ocaml.org/p/ppx_expect/v0.16.1/README.org.html>
- Agent-oriented test output: <https://github.com/microsoft/testfx/issues/8824>, <https://pvrlabs.xyz/articles/coding-agent-test-output.html>
- Tests rewritten to pass: <https://arxiv.org/pdf/2510.20270>
- Mutation testing for agent-written tests: <https://arxiv.org/html/2501.12862v1>
