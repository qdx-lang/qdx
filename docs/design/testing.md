# Testing

Status: proposed, 17 November 2026. Nothing here is built. It is the "Tests" part of "The qdx commands" in `modules.md`. Claims compare values with `==` as "Comparing values" and "Opaque types" in `docs/content/language.md` describe.

## Requirements

In order of importance. R2 is confirmed by the owner. Each decision below names the requirements it serves.

**Clean tests by construction**

- **R1.** A test states one rule, and its name is that rule.
- **R2.** A test must exercise project code. A test that checks only `std`, a built-in or the language itself is rejected.
- **R3.** A test makes exactly one claim, through one construct.
- **R4.** No hidden setup: no fixtures, setup or teardown, shared state or mocking. Everything a test depends on is in its body or in functions it calls.
- **R5.** A test gives the same result on every run and in any order, and cannot affect another test.
- **R6.** Tests sit next to the code they check and see its private names.
- **R7.** Tests never go stale: they are checked on every build and are never part of an executable.

**Suited to agents and token use**

- **R8.** A failure report is enough to fix the problem without re-running or opening another file.
- **R9.** Output grows with the number of failures, not with the number of tests.
- **R10.** Output is plain and stable: a fixed format and order, no colour, no timing.
- **R11.** One search finds a test, and a failure line leads straight to it.
- **R12.** One test, one function's tests, one directory or the whole workspace can be run on its own.
- **R13.** One run reports every failure.
- **R14.** Each thing has one form, and a wrong form gets an error that names the right one.

**Expressiveness and project rules**

- **R15.** A test can claim a value, or that the code stops with a given message.
- **R16.** Everything is in-house, and no number is picked by feel.

## What other languages do

| Language | Form | What it shows |
| --- | --- | --- |
| Zig | `test "name" { ... }` anywhere in a file. Left out of normal builds. Assertions come from `std.testing`. | Built-in tests next to code are routine. Assertions as library functions give several forms. |
| D | `unittest { ... }` blocks next to code. Phobos uses them as its whole suite. | D users report that keeping tests next to the code makes a large difference. Critics find mixed files harder to read, and argue that one-line tests encourage weak ones. |
| Rust | `#[cfg(test)] mod tests` in the source file, plus `tests/` for integration tests. | The block exists to leave test code out of the build and to give helpers a home. |
| Go | `_test.go` files, found by suffix. | The suffix lets the build skip test files. The reason given is build performance, not readability. |
| Pyret | `where:` blocks attached to a function, plus separate `check:` blocks. Claims use the operators `is`, `satisfies` and `raises`. Failures show both values. | A test can belong to a function, and the tools know it. A stop can be claimed with `raises`. |
| Swift Testing | The `#expect(a == b)` macro shows the value of each subexpression on failure. | The compiler can turn an ordinary comparison into a detailed report. |
| Roc | `expect` at top level and inline. Named values in a failing expect are printed. | A literal comparison printed nothing, and users reported that as a problem. |
| Unison | Results are cached by the hashes of the code a test depends on. Tests cannot do IO, so caching is sound. | Determinism makes "run only what changed" safe. |
| OCaml `ppx_expect` | The tool writes the expected output into the source on request ("promote"). | Expected values are cheap to write, and wrong behaviour is just as cheap to accept. |

Findings about agents:

- Verbose test output is one of the largest token costs in agent loops. Several runners now have agent modes that print only failures and a summary. Microsoft's testfx RFC, Vitest's agent reporter and studies of SWE-bench trajectories all report reductions of 90% or more.
- An agent under pressure to make tests pass will sometimes rewrite or weaken the tests instead (ImpossibleBench, and work on reward hacking).
- Mutation testing is the established check that a test can actually fail. Meta's ACH and recent agent workflows use surviving mutants as feedback.

## Decisions

### A test belongs to a function (R1, R2, R6, R11)

Tests are part of a function's declaration. They come directly after its body, and that function is their subject.

```text
fn round_score(first_die: int, second_die: int) -> int {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}
test a_double_scores_twice_the_sum { round_score(6, 6) == 24 }
test any_other_roll_scores_the_sum { round_score(2, 5) == 7 }
```

- A test can appear only after a function's body, or after another test of the same function. It cannot appear anywhere else.
- A test name is a name in the directory's namespace, so the existing "is already declared" check keeps names unique (R1, R11). Names state the rule, as the repository's tests already do.
- Since qdx has no comments, a function's tests are its documentation, and the compiler checks them. Moving or deleting a function moves or deletes its tests in the same cut.
- Rust needs a block, and Go a file suffix, to leave tests out of the build. qdx does not: a production build includes only what `main` reaches, and no test is reachable (R7).

Why tests are attached to a function, not free-standing as in Zig and D:

- **R2 becomes structural.** "Exercises project code" becomes "calls its subject", which is a simple compile rule.
- **The report and the runner know the subject.** A failure line names the function. `qdx test <dir> round_score` runs exactly that function's tests (R12).
- **Later tools need the subject.** Mutation runs and cached results need to know which tests guard which function. Attachment gives that mapping directly.

### The claim is the test's value (R3, R8, R14, R15)

A test's body is a block: some `let`s, then the claim. A test has two forms.

- **A value claim.** The block's value is a `bool`, and it must be true.
- **A stop claim.** `test name stops "message" { ... }`. The block must stop the program with exactly that message, the text after `error:`. It passes only if the stop happens.

The claim has a fixed shape. This lets the compiler report it in detail, and stops a test from claiming two unrelated things or a vague one:

```text
claim = part { "and" part }
part  = comparison | [ "not" ] call
```

- **No `or` at the top level.** A claim that holds "one way or another" does not pin a rule. Write one test per case.
- **No `if` or `match` in the claim.** Branching goes into the `let`s or into a function.
- **No `expect` in a test body.** The claim is the only assertion form.

On failure, the generated code reports:
- the test's position, subject and name
- the claim's source text
- the first failing part
- the value of each operand of that part

Values are printed in qdx syntax, so an expected value can be copied into the test as written: `point(x: 3, y: 4)`, `[1, 3]`, `"a\n"`. The compiler writes one print routine for each type a claim compares, as it already writes a copy routine for each type a region keeps and a comparison routine for each type it compares (R8).

How a value prints follows how it compares, so a report shows what `==` looked at:
- **A plain type** prints in qdx syntax.
- **An opaque type with `compared as f` or `ordered as f`** prints as `f` of its value: two failing maps show their entries, not two trees.
- **An opaque type without a view** prints its type name and nothing more. It has no `==`, so it can only appear as part of something else.
- **A world version** prints its tick and its live entity count. The report then names the first entity and component where the two versions differ.

### The claim must depend on the subject (R2)

- The body must call the subject directly.
- The claim must use that call's result, directly or through `let`s. Values never change, so this is a lookup through the `let`s, not a data-flow analysis.
- `{ let x = round_score(1, 2); true }` is rejected.

### Tests are hermetic (R4, R5)

- Each test runs in its own process. qdx has no exceptions, so any stop ends the process, and this is the only way to keep a stop inside one test.
- The process starts in a new empty directory that belongs to that test, with an empty environment and no input. A file the test writes lands there. A passing test's directory is deleted. A failing test's directory is kept, and the report gives its path.
- A test cannot reach `arg`, `arg_count` or `raw_args`. The compiler follows calls from each test, as it already does for generic copies, and rejects one that reaches them.
- Data a test needs comes from `embed` in a constant. It is read when the program is compiled and is part of the code, so it counts towards the test's dependencies.
- The language has no clock and no randomness, so determinism needs nothing more.

### No helpers construct (R4, R7)

A helper that only tests call is an ordinary function. A production build drops it with every other function `main` does not reach. This removes the need for a test-only visibility or a test block.

### Output (R8, R9, R10, R13)

A fully passing run prints one line:

```text
241 passed
```

Each failure prints one header line, then indented details:

```text
FAIL std/list/list.qdx:48:1 sorted keeps_equal_items_in_order
  claim: sorted([3, 1, 3]) == [1, 3, 3]
  left: [1, 3]
  right: [1, 3, 3]
FAIL engine/fixed.qdx:30:1 fixed_div dividing_by_zero_stops
  expected stop: "division by zero"
  returned: 0
2 failed, 239 passed
```

- **Order:** failures are listed by file path, then by line, whatever order the tests ran in.
- **The test's own output:** standard output and error are shown only for a failing test, after its details, labelled `stdout:` and `stderr:`.
- **Kept directory:** a failing test whose directory is not empty adds a line `files: <path>`.
- **Exit status:** 0 when everything passed, 1 otherwise. A compile error is reported as `qdx build` would report it.

### Running (R12)

```text
qdx test                          every test in the workspace
qdx test <directory>              the tests of that directory
qdx test <directory> <name>       a function's tests, or one test
```

The header of a failure line holds the file and the name, which is all a re-run needs.

### A test that never ends (R16)

A fixed time limit would be a number picked by feel. Instead, `qdx test` handles SIGINT and SIGTERM by printing `HANG <file:line> <subject> <name>` for the running test and exiting with 1. An agent's tool timeout, or a person pressing Ctrl-C, then shows exactly which test hangs. This needs `rt_sigaction` in `std/sys`, which is an operating-system interface and so allowed.

### What stays outside

- **The compiler's own behaviour.** Programs that must compile, be rejected with a message, or stop at an exact position test the language itself. They stay data in `tasks/compiler_tests.qdx`, as `modules.md` says, including the `tests/stops/` group.
- **Doc pages.** The `output`, `status`, `error` and `stops` blocks stay as they are.
- **Printed output as a claim.** There is none. Code that prints returns its text to a function that prints it, and the test checks that text. This pushes printing to the edges of a program.
- **Promotion.** Expected values are not written by the tool. A failure shows the actual value in copyable form, so writing it in is one deliberate edit.

## Compiler messages

| Situation | Message |
| --- | --- |
| A test not after a function | `a test follows the function it checks` |
| The subject is not called | `test 'x' does not call 'round_score', the function it belongs to` |
| The claim ignores the call | `the claim of test 'x' does not use the result of 'round_score'` |
| A value claim that is not `bool` | `test 'x' must produce bool, or be declared with stops "message"` |
| `or` at the top of a claim | `'or' cannot join the parts of a claim; write one test for each case` |
| `if` or `match` as a claim part | `a claim is comparisons and calls joined with 'and'; move the branch into a let or a function` |
| `expect` in a test | `a test's claim is its value; write the condition as the claim, not inside 'expect'` |
| Arguments reached | `test 'x' reaches 'arg' through 'f'; a test cannot read command-line arguments` |

## Later steps, designed for now

- **Cached results (R9, R12).** Hermetic tests make Unison's scheme sound. A test's result is kept with a hash of every declaration and embedded file it reaches, and is re-run only when that hash changes. This needs a hash in `std`, which Step 4 of `modules.md` already plans.
- **Mutation runs (R2).** `qdx test --mutants <directory> <function>` changes one operator, comparison or branch at a time in the checked tree of that function, runs its tests, and lists the changes no test caught. Attachment says which tests to run. This is the built-in form of the rule "name the change that would make the test fail".
- **Generated inputs.** Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. They need their own design.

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

Both full values are written to the failing test's kept directory as `left.txt` and `right.txt`, so nothing needs a re-run to see them (R8). The report's size depends on what differs, not on how big the values are.

### Tests that use a world (R2)

A world's generated functions are written by the compiler, so testing them tests the language; those tests stay in the compiler suite. A program tests its own rules, which are ordinary functions that take or return a world, so they have a subject like any other:

```text
test moving_adds_the_velocity_to_the_position {
  let w = arena_step(arena_new(), [mover(0, 3)]);
  let e = arena_spawned(w, 0);
  arena_get_position(arena_step(w, [moved(w, e)]), e).x == 3
}
```

Each test runs in its own process, so a world made in one test never reaches another.

## Order of work

The compiler cannot use a feature in the same change that adds it, so each compiler step ends with a reseed.

1. Compiler: parse tests after functions, check the claim rules, the subject rule and the argument rule, and leave out of production builds what `main` does not reach. Reseed.
2. Compiler: the test entry point, value claims with print routines, and stop claims. Reseed.
3. `qdx test`: one process per test, the test's own directory, the report, selection, and the SIGINT and SIGTERM handling. Reseed.
4. Move the tests of `std`, `engine` and the compiler's own functions into declarations. Keep the tests of the language in the compiler suite.
5. Later: cached results, then mutation runs.

## Sources

- Zig test blocks: <https://pedropark99.github.io/zig-book/Chapters/03-unittests.html>
- D `unittest` discussion: <https://lists.puremagic.com/pipermail/digitalmars-d-announce/2018-March/048341.html>, <https://lists.puremagic.com/pipermail/digitalmars-d/2024-November/342956.html>
- Rust test organisation: <https://rust-lang.github.io/book/ch11-03-test-organization.html>
- Pyret testing: <https://pyret.org/docs/latest/testing.html>
- Swift Testing expectation capture: <https://sources.debian.org/src/swiftlang/6.2.3-1/swift-testing/Documentation/ExpectationCapture.md>
- Roc `expect` output: <https://roc-lang.github.io/zulip-export/stream/304641-ideas/topic/Pretty.20expect.html>
- Unison test caching: <https://www.unison-lang.org/docs/usage-topics/testing>
- `ppx_expect`: <https://ocaml.org/p/ppx_expect/v0.16.1/README.org.html>
- Agent-oriented test output: <https://github.com/microsoft/testfx/issues/8824>, <https://pvrlabs.xyz/articles/coding-agent-test-output.html>
- Tests rewritten to pass: <https://arxiv.org/pdf/2510.20270>
- Mutation testing for agent-written tests: <https://arxiv.org/html/2501.12862v1>
