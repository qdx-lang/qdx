---
title: Building and testing qdx
weight: 1
---

This page is for working on qdx itself. It covers the build program, the two kinds of test, the checks on the examples in these pages, and the documentation site. Every command here is run from the root of the checkout, and [The qdx command]({{< relref "/reference/commands" >}}) describes the `qdx` binary they use.

## The build

```sh
bootstrap/qdx run tasks -- check
```

`tasks/` is the project's build program, an ordinary qdx program that the qdx tool knows nothing about. Its first argument picks the task. `check`:

1. Compiles the compiler three times, each build using the one before it.
2. Prints the processor time of a build, the number of copies of generic functions it made, and, once the last build is done, the memory the new compiler takes to build itself. Compare them with the numbers from before your change to see whether it made the compiler slower to build. [`--stats`]({{< relref "/reference/commands#see-what-a-build-costs" >}}) shows which phase the time went to.
3. Stops unless the last two builds are identical, byte for byte.
4. Runs every test against the last build, and 40 random programs of the compiler's fuzzer.
5. Compiles and runs `examples/scores`, and builds `tasks/` with the last build so that a seed made from it can still run the build program.
6. Compiles and runs every example on these pages, compares the results, and checks that the [library]({{< relref "/reference/library" >}}) pages name every checked library item and built-in.
7. Prints how many checks passed and failed, and exits with 0 only if none failed.

`seed` does the same, then replaces `bootstrap/qdx` with the freshly built compiler if everything passed:

```sh
bootstrap/qdx run tasks -- seed
```

Do this after any change to `compiler/` or `std/`, and commit the new binary with the change. [Internals]({{< relref "/internals/bootstrapping" >}}) explains why, and the rule for changing the language itself.

After a change to the optimiser or the code generator, run [the compiler's fuzzer](#the-compilers-fuzzer) too. It writes new programs each time and can run beside `check`:

```sh
bootstrap/qdx run tasks -- fuzz
```

Benchmarks live in `bench/`, each a program in a directory of its own, and are run directly with [`qdx bench`]({{< relref "/reference/commands#run-benchmarks" >}}):

```sh
bootstrap/qdx bench bench/
```

Use `--save <name>` and `--compare <name>` (with `--fail-on-regression` for exact instruction/heap gates, or `--time --pin-cpu <core> --layout-seeds <k>` for interleaved A/B timing with 95% confidence intervals, at least 30 pairs total and 6 per seed) to compare compiler or library changes before reseeding.

| File | Holds |
| --- | --- |
| `tasks/main.qdx` | The choice of task and the count of checks. |
| `tasks/bootstrap/` | The three compiler builds, the byte-for-byte check and the reseed. |
| `tasks/suite/` | The harness that runs the compiler suite's cases, and the run of the tests of code. |
| `tasks/fuzz/` | The runs of the compiler's fuzzer. |
| `tasks/docs/` | The checks of the code blocks on these pages and of the names in the library pages. |
| `tasks/floors/` | The check that every page states the processor level and each OS floor `compiler/target` records, that the reasons page states each floor, and that `std/os/syscall/linux` keeps the compiler's Linux floor. |
| `tasks/report/` | The job pool: CPU, memory and inotify budgets, measured job durations and the learned schedule saved in the user cache. |

The pool in `tasks/report/` measures each job's wall time, peak memory and processor time when it finishes. The first run for a machine and compiler is conservative; its results are written to `tasks/state.json` under the user cache directory (`$XDG_CACHE_HOME/qdx` or `~/.cache/qdx` on Linux, `%LOCALAPPDATA%\qdx` on Windows, or `$QDX_CACHE_DIR` when set). Later runs start the longest measured jobs first, fit shorter jobs into the spare resources, size the test workers from the live CPU budget, and update that file. `QDX_NO_TASKS_STATE=1` turns the saved state off.

## The compiler's fuzzer

`fuzz/compiler` makes valid programs at random and gets the answer of each in more than one way, with the engine of [`std/test/fuzz`]({{< relref "/reference/library/testing" >}}).

| Compared | Finds |
| --- | --- |
| The evaluator that runs a `const fn`, and the built program | Wrong code made after checking |
| The program with and without the optimiser | Mistakes in the optimiser |
| The names of the program after every step of the optimiser | A step that mixes up two names, even when the answer is right |
| Any valid program | A compiler that stops or refuses it |

Two of every eleven programs (`owners.qdx`) share a `Vec` between names, unions, records and calls, change it through one of them and read the others. They find a `Vec` that is changed in place while something else still holds it.

```sh
bootstrap/qdx run fuzz/compiler -- --seed 7 --tries 1000
```

- **What it does not write, it does not find.** A new feature of the language comes with its part of the generator, in the same commit. So does a bug found by hand, whose new shape has to fail on the compiler from before the fix.
- **Two answers that agree can both be wrong,** since the evaluator shares the parser and the checker with the built program.
- **A failure becomes a `.case` file** once it is shrunk.
- **`fuzz/windows`** runs each program on Linux and on Windows and compares them, so it needs WSL.

## The tests

The build runs two kinds of test, and keeps the documentation's checks apart from both.

- **Tests of code** are the [`test` declarations]({{< relref "/reference/language/tests" >}}) next to the functions across the workspace (`std`, `compiler`, `tasks`). The build runs `qdx test` with no program, which counts as one check that passes only when every test in the workspace does.
- **Tests of the language** are the compiler suite's cases, in `tasks/cases/`. Each holds a program and what the compiler must do with it.

To add a test, first decide which it is. A rule about what a library function returns is a `test` declaration under that function. A rule about what the compiler accepts, rejects or makes a program do is a case.

### When to add a test

A test exists to protect one rule of the language or the library, and its name states the rule: `subtraction_groups_left_to_right`, `match_must_cover_every_case`.

Before adding one, name the change to the project's own code that would make it fail. If there is no such change, the test is checking the processor or the kernel and does not belong.

A `test` pins one rule of the function written just above it, which is its subject, and `--mutants` only mutates a test's subject. `--coverage` counts every function and branch a test reaches, so a test that runs a whole pass marks the pass covered without pinning any rule of it. The passes in `compiler/check` and `compiler/ir` are tested end to end through `tasks/cases`, which `--coverage` does not count, so a low number there does not call for such a test.

A test of the language is a case that holds its whole program, so it never depends on where it is kept or on another test. A case or a `test` that writes a file writes it in its own directory, which the build gives it empty.

### Cases

A case is a `.case` file. It is not qdx source, so it is never part of a program. That is the point of the format. Many cases are invalid programs, or programs with tests that fail on purpose, and as `.qdx` files they would sit where the module system expects modules. Every tool that walks the workspace, starting with `qdx test` with no program, would then need a way to skip them. As data, they leave every `.qdx` file in the workspace real code. qdx has no comments, so a case cannot carry its expectation inside the program, as Go's and Rust's compiler suites do. It carries the program inside the expectation instead, in the text archive form Go uses for its own tool tests. It starts with a header of two or three lines, then the files of the case, each after a line `-- path --`:

```text
qdx run main.qdx
exit 1
-- main.qdx --
fn main() -> i64 {
  1 + true
}
-- stderr --
main.qdx:2:7: error: right operand must be an integer type but is bool
```

- **The first line** is the `qdx` command to run, written as a person would type it, with words separated by spaces. Single quotes keep spaces in a word, as in `'two words'`, and two single quotes inside them stand for one, as in `'don''t'`. A `"` and a `\` are ordinary characters. These are the rules of Go's test scripts, whose file format this is.
- **The second line** is `exit` and the status the command must end with.
- **A third line** may name shared libraries, as in `uses shapes`. Each is a case file in `tasks/cases/libraries/` holding only files, which are copied in before the case's own.
- **The files** make up the case's workspace and may be in directories: `-- shapes/shapes.qdx --` makes a module the case addresses as `@shapes`.
- **`stdout` and `stderr`** are not written into the workspace. They are what the command must print and write, exactly. A missing one must be empty. A missing line end at the very end is not counted, on either side.
- **`stdin`** is not written into the workspace either. It is what the command reads as its standard input, and a case without one reads an empty input, so no case reads what the build itself was given.

The build writes each case's files into an empty `build/cases/<case>/`, runs the compiler under test there, and compares the exit status and both outputs. The case's directory is its workspace, so its messages name its own files, as `main.qdx:2:7`. A case's name, its path under `tasks/cases/` without `.case`, states the rule it checks.

| Directory | Holds |
| --- | --- |
| `tasks/cases/language/` | What the compiler accepts, rejects and makes programs do, and what stops a program and where. |
| `tasks/cases/tools/` | The commands themselves: `qdx test`'s reports and selection, `run` with arguments, region profiles. |
| `tasks/cases/libraries/` | Shared libraries that cases name with `uses`. They are not cases themselves. |

To add a case, write the smallest program that shows one rule, write by hand what the compiler must do with it, name the file after the rule, and run the build. The build never writes expected output itself.

## Examples on these pages

The build reads every page in `docs/content/` and the directories under it, and treats some code blocks as tests. A block's kind is the word after its opening fence.

| Kind | Meaning |
| --- | --- |
| `qdx` | A complete program in one file. It must compile. A line that starts with `~` is compiled and left out of the page. |
| `fixed` | The same, shown as the corrected form of the program before it. |
| `output` | Follows a program. The program must exit with 0 and print exactly this. |
| `status` | Follows a program. The program must exit with this status. |
| `error` | Follows a program. The compiler must refuse the program with a message containing each line. |
| `stops` | Follows a program. The program must exit with status 1 after writing each line to standard error. |

Any other kind, such as `sh` or `text`, is not checked. Run the build after changing an example, because a page that disagrees with the compiler fails the build.

The build also fails if the [library]({{< relref "/reference/library" >}}) pages do not name every `pub` function and constant in the prelude's modules, `std/arch/`, `std/runtime/`, `std/os/syscall/`, `std/os/syscall/linux/`, `std/os/sys/fs/`, `std/os/sys/process/`, `std/os/sys/clock/`, `std/os/`, `std/os/exec/`, `std/crypto/sha256/` and `std/crypto/blake3/`, and every built-in, or if the prelude lists a name `std` does not declare.

## The documentation site

The pages are Markdown, turned into a site by Hugo with the templates in `docs/layouts/`. `docs/content/` has a directory for each way of using a page. `book/` is read in order, `reference/` answers a question, `internals/` is for working on qdx, and `blog/` holds articles with a date. The `_index.md` of a directory gives its title and introduction, and the `weight` of a page its place in the sidebar. An address that has changed is listed in `docs/static/_redirects`. This is the one part of the repository that needs tools from outside it. They are pinned in `flake.nix`, so building the site needs Nix and nothing installed by hand.

```sh
nix build .#docs
```

The site is written to `result/`. A link to a page that does not exist stops the build.

To preview the site while editing:

```sh
nix develop -c hugo server --source docs
```

A push to `main` runs `.github/workflows/docs.yml`, which builds the site the same way and publishes it to `qdx.recregt.com`.
