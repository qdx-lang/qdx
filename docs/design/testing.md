# Testing

Status: mostly built, 17 November 2026. `test` declarations, the test executable, its reports and `qdx test`, with or without a program, are documented in `docs/content/language.md` under Tests and in `docs/content/commands.md`. What remains is below. This is the "Tests" part of "The qdx commands" in `modules.md`.

## Requirements still to meet

- **R9.** Output grows with the number of failures, not with the number of tests or the size of values.
- **R16.** Everything is in-house, and no number is picked by feel.

## Findings that still apply

- An agent under pressure to make tests pass will sometimes rewrite or weaken the tests instead (ImpossibleBench, and work on reward hacking). Expected values are therefore never written by the tool.
- Mutation testing is the established check that a test can actually fail. Meta's ACH and recent agent workflows use surviving mutants as feedback.
- Unison caches test results by the hashes of the code a test depends on, which is sound because its tests cannot do IO.

## Decisions

### What stays outside

- **The compiler's own behaviour.** Programs that must compile, be rejected with a message, or stop at an exact position test the language itself. They are the compiler suite's cases in `tasks/cases/`, not `test` declarations. A world's generated functions are the language's own too; a program's tests check its own functions that use a world.
- **Doc pages.** The `output`, `status`, `error` and `stops` blocks stay as they are.
- **Printed output as a claim.** There is none. Code that prints returns its text to a function that prints it, and the test checks that text.

## Tests as library code

Decided 20 November 2026, not built. It is the last step of splitting the library into `core` and `std`.

The compiler holds three parts of testing that are not primitives. It writes a printer for each type a report shows (`compiler/check/runner.qdx`), it rewrites each claim into calls that build a report, and it adds `compiler/runtime/tests.qdx`, 255 lines that flatten values, walk them to their first difference and write the report. Under the rule that the compiler knows only primitives, what a test does when it runs is library code, and the compiler keeps only what is syntax or needs the compiler.

### Who holds what

The split follows the one between `core` and `std`, as hashing does, where `core` says how a value is hashed and `std/crypto` supplies the algorithm.

- **The compiler** keeps the `test` declaration and its rules, and the claim's text and its parts. It gives the library the program's tests as a list of function values (Function values in `language.md`), and a claim stands for calls to bare names looked up from the test's file, as `==` stands for `equals`. It has no test build and writes no code that chooses, runs or reports tests.
- **`core`** holds what is pure and what the syntax stands for. That is the report trait, which says how two values differ as `shown` says how a value is shown, and the names a claim stands for, which give a test's outcome as a value. Nothing in it reads arguments, prints or writes files.
- **`std/testing`** holds the harness, which is what a test run asks of the system. `run_tests` lists the tests, runs the one an argument names, prints its report with the `FAIL` and `claim:` lines, writes the report's files through `std/io` and gives the exit status.
- **`qdx test`** stays as it is. It builds the test executable, asks it for its tests, starts each in its own process and directory, judges `stops` messages, passes on what the test wrote, adds the `files:` line, reports a hang and counts the results.

### Finding the tests

The compiler has no test build. It builds a program from the root it is given, a function that takes nothing and returns the exit status, and checks that root as it checks `main` today. The root is an ordinary name, so `qdx build` gives the bare `main` and `qdx test` gives `run_tests@std/testing`, which is loaded only because that address names it, as any root under `std` is. So the compiler loses its `--tests` mode, its `<tests>` root and its own list of a program's tests, and `qdx build --tests` goes. Tests are still checked in every build, and since only `program_tests()` reaches them, an executable built from `main` holds none.

`run_tests` gets the program's tests as data from the built-in `program_tests()`, a list of `test_case` records that the compiler writes as a list literal, with `test_case` looked up from `std/testing`, the file that calls it, as a list literal's names are. Each record holds the test's name, its subject, its place as `file:line:col`, its claim's text, its `stops` message as a `maybe[bytes]`, and `run`, the test as a function value of type `fn() -> outcome` (Function values in `language.md`). This is the one thing the compiler gives the library about tests, as Zig's compiler gives its runner `builtin.test_functions`.

- **With no argument** it prints one line per test in source order, in the form the test executable lists them today.
- **With a test's name** it runs that test and gets its outcome. When the claim held it exits with 0. Otherwise it prints the `FAIL` line, the `claim:` line, or `expected stop:` for a `stops` test that returned, and the outcome's lines, writes the outcome's files, and exits with 1. A test whose body stops ends the process with its own message, for `qdx test` to judge, as now.
- **With any other name** it stops with `no test named` and the name.

`run_tests` walks the list as an ordinary list and calls `run` through the value, so running a test costs a comparison of names for each test before it. Reflection over declarations (`reflection.md`) could later give the same list, and `std/testing` would not change, because it only reads `test_case` records.

### What the claim stands for

| In a test | Stands for |
| --- | --- |
| a claim whose parts all hold | `held()` |
| a comparison part `a op b` that does not hold | `claim_differs(part: "...", left: a, right: b)` |
| a call part that does not hold, with or without `not` | `claim_untrue(part: "...", returned: false)`, or `true` after `not` |
| a `stops` test whose body returns `v` | `stop_missed(returned: v)` |

Each gives a test's outcome, a union of `core` that is either `held()` or a failure holding the report's lines and the files to write, each a name and its text, such as `left.txt` with the left value. The parts run in order and stop at the first that does not hold, and each side of a comparison is worked out once, left before right, as today. Both sides are bound with the type the comparison was checked at, so a side such as `[]` still takes its type from the other one. `part` is the part's text when the claim has more than one part, and empty otherwise.

These names are ordinary bare names, so `core`'s are found unless the program's directory declares its own, as with `equals`.

### Reports in core

`core` declares a trait whose derived functions give a type's report, beside `shown` and `equatable`, which it needs.

- **The first difference** walks two values with the paired `fold` and gives a `difference`, which is either the same or the path to the first field that differs with both values there one level deep. When the two values hold different cases, the difference is at the value itself.
- **One level deep** shows a record or union as its case name and each field's outline, as `spot(at: point(...))`.
- **Flat** is true for a value whose fields are all numbers, truth values or one line of text, so it is printed in full as `left:` and `right:`.

`int`, `bool`, `bytes` and `list[T]` have their own `impl`s. `bytes` finds the line where two texts first differ, and a list walks its items by index and reports `has no item` past its end. An opaque type is reported through its view, as every derived trait sees it, and one without a view needs an `impl` beside it, which its directory can write. A type that wants a different report writes its own `impl`, as it can for `shown`.

The output stays byte for byte as `docs/content/commands.md` describes under Values in reports, and the cases in `tasks/cases/tools/` pin it.

### Worlds and entities

A world declaration gives its world `impl`s of `shown` and of the report trait, as it already gives it `equatable`. Its value is shown as its tick and entity count, and two versions that show alike but differ give `differs only in parts a report cannot show`. Showing a version that is no longer kept stops the test as reading it anywhere does, and the runner reports how the test stopped. This lasts until Proposal 4 of `roadmap.md` moves worlds into `engine/`.

`entity` gets no `impl`. Showing one needs the number inside a handle, which the language does not expose, and `E2` decides what an entity is outside its world. No test in the workspace compares entities, and one that does is refused with the ordinary message that `entity` lacks the trait.

### Rejected

- **An image with a root for each test,** which `qdx test` would start by setting the entry point of the file header. It keeps the harness out of the executable only by splitting it between the compiler and the tool, so listing, choosing and framing a report would stay outside the library.
- **Sending `show` text to `qdx test` and reading it back there.** It reverses `show`, it misreads any `impl shown` that does not write qdx syntax, and it needs a function in `core` for each comparison operator.
- **Making the whole report in `qdx test`.** The runner is another process and never has the values.
- **Assertion functions written by hand,** such as Rust's `assert_eq!`. The claim is already the language's one form for a test, and the rules about the subject check it.

## Later steps, designed for now

- **Cached results (R9, R12).** A test's result is kept with a hash of every declaration and embedded file it reaches, and is re-run only when that hash changes. Tests cannot read arguments or their environment, and start in an empty directory, so the hash covers everything that decides the result. The hash is SHA-256 from `std/crypto/sha256`.
- **Mutation runs.** `qdx test --mutants <program> <function>` changes one operator, comparison or branch at a time in the checked tree of that function, runs its tests, and lists the changes no test caught. A test's subject says which tests to run. This is the built-in form of the rule "name the change that would make the test fail".
- **Generated inputs.** Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. They need their own design.

## Order of work

The compiler cannot use a feature in the same change that adds it, so each compiler step ends with a reseed.

1. Tests as library code, in three steps, each with the full suite and a reseed.
   1. Function values (`F1a`), built and documented under Function values in `language.md`. Closures are not needed here.
   2. The report trait, its `impl`s, the outcome union and the names a claim stands for in `core`, and `run_tests` in `std/testing`, each with tests of their own.
   3. The compiler turns claims into those names, writes the list of `test_case` records, and builds from the root it is given, `qdx test` gives it `run_tests@std/testing`, and the `--tests` mode, `build --tests`, `compiler/runtime/tests.qdx`, `compiler/check/runner.qdx` and the printers are deleted. Worlds get their two `impl`s, and `language.md`, `commands.md`, `internals.md`, `library.md` and `status.md` are updated.
2. Cached results.
3. Mutation runs.

## Sources

- Unison test caching: <https://www.unison-lang.org/docs/usage-topics/testing>
- Tests rewritten to pass: <https://arxiv.org/pdf/2510.20270>
- Mutation testing for agent-written tests: <https://arxiv.org/html/2501.12862v1>
