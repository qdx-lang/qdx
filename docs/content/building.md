---
title: Building and testing qdx
weight: 10
---

This page is for working on qdx itself. It covers the build program, the two kinds of test, the checks on the examples in these pages, and the documentation site. Every command here is run from the root of the checkout, and [The qdx command]({{< relref "commands" >}}) describes the `qdx` binary they use.

## The build

```sh
bootstrap/qdx run tasks -- check
```

`tasks/` is the project's build program, an ordinary qdx program that the qdx tool knows nothing about. Its first argument picks the task. `check`:

1. Compiles the compiler three times, each build using the one before it.
2. Stops unless the last two builds are identical, byte for byte.
3. Runs every test against the last build.
4. Builds `tasks/` and every benchmark with the last build, so that a seed made from it can still run the build program.
5. Compiles and runs every example on these pages and compares the results.
6. Prints how many checks passed and failed, and exits with 0 only if none failed.

`seed` does the same, then replaces `bootstrap/qdx` with the freshly built compiler if everything passed:

```sh
bootstrap/qdx run tasks -- seed
```

Do this after any change to `compiler/`, `core/` or `std/`, and commit the new binary with the change. [Internals]({{< relref "internals#bootstrapping" >}}) explains why, and the rule for changing the language itself.

`bench` builds the compiler the same way, then builds each benchmark with `--count-instructions` twice, with the committed `bootstrap/qdx` and with the new compiler, runs both with fixed arguments, and prints how many instructions each ran:

```sh
bootstrap/qdx run tasks -- bench
```

```text
sha256_lists old 181034910 new 180978960 new/old 0.999
sha256_records old 76431145 new 76431062 new/old 0.999
sha256_parameters old 33078756 new 33078687 new/old 0.999
allocation old 107111601 new 107002460 new/old 0.998
compiler_builds_tasks old 178512069 new 178486910 new/old 0.999
```

Both sides build the same source, so a difference comes from the compiler alone, even when a benchmark's own source has changed since the last run. Run it before reseeding, as `compare`. Each benchmark must print what it is expected to, or the task stops. The benchmarks are in `tasks/benchmarks/`:
- **`sha256_lists`, `sha256_records`, `sha256_parameters`:** SHA-256 of 64 KB written three ways, with a list per round, with a state record and a window record, and with every word as a parameter, which is the library's version. Each directory but the last holds its own `sha256`, which takes the place of the library's.
- **`allocation`:** a million 8-field records made outside any region.
- **`compiler_builds_tasks`:** the compiler, built with the count, building `tasks`.

The counts are exact, so a change to the compiler or the library that changes one is real, however small. They are not times; [the count]({{< relref "commands#count-instructions" >}}) says what they miss.

`compare` measures time. It builds the compiler from the working tree, then builds each benchmark twice, with the committed `bootstrap/qdx` and with the new compiler, and times the two against each other:

```sh
bootstrap/qdx run tasks -- compare
```

```text
allocation new/old 1.010 (95%: 0.991 to 1.024), old 22.939 ms 15633 faults, new 22.926 ms 15633 faults
```

- **Rounds.** There are 30, the number Georges, Buytaert and Eeckhout recommend. Each round runs both programs, the old one first in even rounds and the new one first in odd rounds, so neither always gets the warmer machine, and one run of each before the rounds is not counted.
- **Time** is the processor time the kernel reports for the run, both in the program and in the kernel, rather than the time on the clock. The task keeps itself, and so every program it starts, on the processor it started on.
- **The result** is the median of the 30 new-to-old ratios together with the range that holds the true median with 95% confidence, read from the ordered ratios by the binomial distribution. A change is real only when that range leaves out 1.000. Each side's median time and median count of first-touched pages follow.

Run it before reseeding: once the new compiler is committed, both sides are the same. With no change to the compiler, every range should hold 1.000.

| File | Holds |
| --- | --- |
| `tasks/main.qdx` | The choice of task and the count of checks. |
| `tasks/bootstrap.qdx` | The three compiler builds, the byte-for-byte check and the reseed. |
| `tasks/bench.qdx` | The benchmarks, their expected output and the run that counts them. |
| `tasks/compare.qdx` | The paired timing of the committed and the new compiler's builds. |
| `tasks/suite.qdx` | The harness that runs the compiler suite's cases, and the run of the tests of code. |
| `tasks/docs.qdx` | The checks of the code blocks on these pages and of the names in the library page. |

## The tests

The build runs two kinds of test, and keeps the documentation's checks apart from both.

- **Tests of code** are the [`test` declarations]({{< relref "language#tests" >}}) next to the functions across the workspace (`core`, `std`, `engine`, `compiler`). The build runs `qdx test` with no program, which counts as one check that passes only when every test in the workspace does.
- **Tests of the language** are the compiler suite's cases, in `tasks/cases/`. Each holds a program and what the compiler must do with it.

To add a test, first decide which it is. A rule about what a library function returns is a `test` declaration under that function. A rule about what the compiler accepts, rejects or makes a program do is a case.

### Cases

A case is a `.case` file. It is not qdx source, so it is never part of a program. That is the point of the format. Many cases are invalid programs, or programs with tests that fail on purpose, and as `.qdx` files they would sit where the module system expects modules: every tool that works across the workspace, `qdx test` with no program first among them, would need a way to skip them. As data, they leave every `.qdx` file in the workspace real code. qdx has no comments, so a case cannot carry its expectation inside the program, as Go's and Rust's compiler suites do. It carries the program inside the expectation instead, in the text archive form Go uses for its own tool tests. It starts with a header of two or three lines, then the files of the case, each after a line `-- path --`:

```text
qdx run main.qdx
exit 1
-- main.qdx --
fn main() -> i64 {
  1 + true
}
-- stderr --
main.qdx:2:7: error: right operand must be i64 but is bool
```

- **The first line** is the `qdx` command to run, written as a person would type it, with words separated by single spaces.
- **The second line** is `exit` and the status the command must end with.
- **A third line** may name shared libraries, as in `uses shapes`. Each is a case file in `tasks/cases/libraries/` holding only files, which are copied in before the case's own.
- **The files** make up the case's workspace and may be in directories: `-- shapes/shapes.qdx --` makes a module the case addresses as `@shapes`.
- **`stdout` and `stderr`** are not written into the workspace. They are what the command must print and write, exactly. A missing one must be empty. A missing line end at the very end is not counted, on either side.

The build writes each case's files into an empty `build/cases/<case>/`, runs the compiler under test there, and compares the exit status and both outputs. The case's directory is its workspace, so its messages name its own files, as `main.qdx:2:7`. A case's name, its path under `tasks/cases/` without `.case`, states the rule it checks.

| Directory | Holds |
| --- | --- |
| `tasks/cases/language/` | What the compiler accepts, rejects and makes programs do, and what stops a program and where. |
| `tasks/cases/tools/` | The commands themselves: `qdx test`'s reports and selection, `run` with arguments, region profiles. |
| `tasks/cases/libraries/` | Shared libraries that cases name with `uses`. They are not cases themselves. |

To add a case, write the smallest program that shows one rule, write by hand what the compiler must do with it, name the file after the rule, and run the build. The build never writes expected output itself.

## Examples on these pages

The build reads every page in `docs/content/` and treats some code blocks as tests. A block's kind is the word after its opening fence.

| Kind | Meaning |
| --- | --- |
| `qdx` | A complete program in one file. It must compile. |
| `output` | Follows a program. The program must exit with 0 and print exactly this. |
| `status` | Follows a program. The program must exit with this status. |
| `error` | Follows a program. The compiler must refuse the program with a message containing each line. |
| `stops` | Follows a program. The program must exit with status 1 after writing each line to standard error. |

Any other kind, such as `sh` or `text`, is not checked. When you change an example, run the build: a page that disagrees with the compiler fails it.

The build also fails if the [library]({{< relref "library" >}}) page does not name every `pub` function and constant in `core/`, `core/sys/` and `std/` and every built-in.

## The documentation site

The pages are Markdown, turned into a site by Hugo with the Hextra theme. This is the one part of the repository that needs tools from outside it. They are pinned in `flake.nix`, so building the site needs Nix and nothing installed by hand.

```sh
nix build .#docs
```

The site is written to `result/`, together with `qdx.md`, which is every page joined into one plain file. A link to a page that does not exist stops the build.

To preview the site while editing:

```sh
nix develop -c hugo server --source docs
```

A push to `main` runs `.github/workflows/docs.yml`, which builds the site the same way and publishes it to `qdx.recregt.com`.
