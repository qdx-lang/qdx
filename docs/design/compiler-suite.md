# The compiler suite

Status: mostly built, 17 November 2026. The cases, their harness and the conversion are done. `qdx test` with no program, and the move into `tasks/`, are not. It replaces the open question about `qdx test` with no program in `testing.md`, and gives the "compiler tests" part of `tasks/` in `modules.md` its form.

## The problem

There are three different kinds of test in this repository, and they are mixed together:

1. **Tests of code.** The `test` declarations in `std`, `engine` and the compiler. `qdx test` runs them.
2. **Tests of the language.** The cases in `tests/`: programs the compiler must run, reject or stop in an exact way. They check the compiler as a whole.
3. **Checks of the docs.** The code blocks on doc pages. They belong to the documentation and stay where they are.

The second kind is kept as ordinary `.qdx` files: about 300 single-file programs, each with its own `main`. Some are invalid on purpose (`tests/reject`), and some declare tests that fail on purpose (`tests/declared`). The module system treats every directory of `.qdx` files as a module, so the workspace now holds directories that never compile as one program. Any tool that works across the workspace has to skip them somehow: `qdx test` with no program, a later build of everything, cached results, mutation runs, and an agent searching the code. Even a rule as plain as "every directory that declares tests must pass" fails on `tests/accept`, which declares tests and cannot compile as one program.

The suite also has five listing formats (`accept`, `reject`, `stops`, `engine`, `declared`). There are hand-written checks for argument passing and region profiles, and a test reaches shared directories in `tests/modules/` through workspace paths, so its messages carry paths like `tests/accept/x.qdx`.

## What other toolchains do

| Toolchain | Tests of code | Tests of the language | How a project-wide run finds tests |
| --- | --- | --- | --- |
| Go | `_test.go` files in the package | `$GOROOT/test`, run by `test/run.go`. Each file states its kind and its expected errors in comments: `// errorcheck`, `// ERROR "regexp"`. The `go` command itself is tested with txtar scripts in `testdata`. | `./...` skips directories named `testdata` and names starting with `.` or `_`. |
| Rust | `#[test]` in the crate; `tests/` holds integration tests, each file a crate that uses the public API | rustc's `tests/ui`, run by compiletest. Errors are marked with `//~ ERROR` in the source, and the full output is kept in a `.stderr` file beside it. `trybuild` gives library authors the same for compile failures. | The Cargo manifest, and the `tests/` directory. The compiler's suite runs only through its own build tool. |
| Zig | `test` blocks | `test/cases`. Each file ends in a comment manifest: `// error`, then the expected messages. | `build.zig` says what is tested. |
| LLVM | | Every test file holds `RUN:` lines and `CHECK:` lines in comments, run by lit and FileCheck. | lit's configuration. |

Two things hold in every case:

- **The language's own suite is run by the compiler project's harness, never by the language's ordinary test command.** `go test` does not run `$GOROOT/test`, and `cargo test` does not run rustc's UI tests.
- **Each case keeps its program and its expectation together, in one file or a file beside it.** Most put the expectation in comments.

Google's test sizes draw the line the same way. A small test runs in one process. A medium test may use several processes and the file system, but stays on one machine and is hermetic. `test` declarations are small tests, and the language's cases are medium ones.

## Requirements

1. **Every `.qdx` file in the workspace is real code.** It compiles as part of its directory, and its tests pass. Then a workspace-wide `qdx test` needs no exceptions and no naming convention.
2. **A case keeps its program and its expectation in one file,** so one search finds both (R11 of `testing.md`).
3. **One form for every kind of case.** Running, rejecting, stopping, arguments, profiles, several directories and test runs are all the same shape.
4. **Every case is hermetic.** It runs in a directory of its own, and its messages do not depend on where the case is kept.
5. **Expected output is written by hand.** The harness never writes it, so a wrong output is never accepted by accident.
6. **Comparisons are exact.** Expected output is the whole output, so a changed position or extra line fails.

## Decisions

### The language's cases are data, not code (requirement 1)

qdx has no comments, so the Go, Rust, Zig and LLVM way of writing an expectation inside the program is not available. A case therefore cannot be a `.qdx` file. It is a text archive: a few lines saying what to run and what to expect, then the files.

The format is Go's txtar, which the `go` command's own tests have used since 2018: text before the first marker is the header, and each `-- path --` line starts a file. It needs no escaping, has no possible syntax errors, and diffs cleanly. A case file ends in `.case`, so it is never a module.

### Built: the cases and the conversion

The case format, the harness, shared libraries, the layout of `tasks/cases/`, and the move of the library's tests into `test` declarations are built and documented in `docs/content/tools.md` under The tests. `tests/` is gone.

### `qdx test` with no program

Once no `.qdx` file is a case, the rule needs nothing more: `qdx test` with no program finds every directory in the workspace whose `.qdx` files declare tests, builds each as one program, and runs its tests. `build/` is never part of the workspace, as the module system already says. A directory that declares tests but does not compile is a failure, reported with its compiler message.

### What stays where it is

- **Doc pages.** Their examples are documentation, checked against the compiler, and their format is chosen for readers. They do not become cases.
- **The scores example and the README commands.** They check that documented commands work as written, which is part of checking the docs.

### Not now: end-to-end tests of users' programs

The same format could test a user's program from outside, by running it with arguments and comparing its output, as testscript does for Go tools. No program in this repository needs that yet. If one does, the format and the harness can move from `tasks/` into `qdx test` as they are.

## Order of work

1. `qdx test` with no program.
2. `build.qdx` becomes `tasks/`, as `modules.md` plans, taking the harness and the cases with it.

## Sources

- Go `test/run.go` and `// ERROR` directives: <https://go.googlesource.com/go/+/go1/test/run.go>, <https://golang.org/issue/19577>
- Go package patterns and `testdata`: <https://pkg.go.dev/cmd/go/internal/test@go1.26.4>, <https://golang.org/issue/66038>
- testscript and txtar: <https://encore.dev/blog/testscript-hidden-testing-gem>, <https://pkg.go.dev/golang.org/x/tools/txtar>
- rustc UI tests: <https://rustc-dev-guide.rust-lang.org/tests/ui.html>, <https://blog.rust-lang.org/inside-rust/2025/04/13/test-infra-mar-2025/>
- Rust integration tests: <https://rust-lang.github.io/book/ch11-03-test-organization.html>
- trybuild: <https://docs.rs/trybuild/=1.0.110/>
- Zig compile-error cases: <https://git.jakstys.lt/motiejus/zig/src/commit/7f64f7c9259ba5f67adb386ba55473d4b2b74607>
- LLVM FileCheck and lit: <https://llvm.googlesource.com/llvm-project/llvm/+/refs/heads/main/docs/CommandGuide/FileCheck.rst>
- Test sizes in Software Engineering at Google: <https://www.oreilly.com/library/view/software-engineering-at/9781492082781/ch14.html>, <https://study-notes-dge.pages.dev/engineering-practices/software-engineering-at-google/chapters/ch11-testing-overview>
