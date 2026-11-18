---
title: Tools
weight: 7
---

The whole toolchain is one file, `bootstrap/qdx`, and the source next to it. Every command here is run from the root of the checkout.

## The compiler

### Compile

```sh
bootstrap/qdx build <program> -o <output>
```

Compiles one program and writes an executable to `output`. The program is a directory, which means every `.qdx` file in it, or one `.qdx` file. Its path is written from the workspace, the directory the command runs in, because [addresses]({{< relref "language#modules" >}}) in the source are paths from there. The compiler also reads every directory the program's addresses reach. An existing file at `output` is replaced.

### Compile and run

```sh
bootstrap/qdx run <program> [-- <argument>...]
```

Compiles the program and starts the result at once, from memory, without writing a file. Everything after `--` is given to the program as its arguments. The program sees its own path, as written on the command line, as `arg(0)`. The exit status is the program's own.

### Profile regions

```sh
bootstrap/qdx build --profile-regions <program> -o <output>
bootstrap/qdx run --profile-regions <program> [-- <argument>...]
```

`--profile-regions` comes right after `qdx build` or `qdx run`. The program it makes counts, for each [region]({{< relref "language#regions" >}}) in the source, how many times it ran, how many bytes it used in all, the most it used in one run, and how many bytes its values kept. When `main` returns, it writes one line per region to standard error:

```text
game.qdx:9:5: region runs 3, bytes used 1464, most at once 728, kept 0
game.qdx:16:14: region runs 1, bytes used 2464, most at once 2464, kept 56
```

The position is the `region` keyword. What an inner region keeps stays on the outer heap and counts toward the outer one's use; what it freed does not. Lines come in the order the compiler wrote the regions, which puts an inner region before the one around it. A program that ends through `halt`, `panic` or a runtime error writes no report.

A region whose "kept" is close to its "bytes used" copies most of what it makes, and may not be worth having. A region whose kept values stay outside every other region adds to memory on each run.

### Count instructions

```sh
bootstrap/qdx build --count-instructions <program> -o <output>
bootstrap/qdx run --count-instructions <program> [-- <argument>...]
```

`--count-instructions` comes right after `qdx build` or `qdx run`, and cannot be given with `--profile-regions`. The program it makes counts every machine instruction it runs from the start of `main` until `main` returns, including the library and the runtime's own routines. A repeated string instruction, which copies, fills, compares or searches bytes, counts once for each byte it handles. When `main` returns, it writes the count to standard error:

```text
instructions 6
```

The program does the same as without the flag and gives the same output and exit status, only more slowly. The count is the same on every run with the same arguments and input, and on every machine, so a change to the compiler or the program shows exactly what it saved or cost, however small. It is not a time: it does not see memory caches, branch prediction or page faults. A program that ends through `halt`, `panic` or a runtime error writes no count.

### Build the tests

```sh
bootstrap/qdx build --tests <program> -o <output>
```

Compiles the program's [tests]({{< relref "language#tests" >}}) into an executable. It holds the tests declared in the program's own directory, and what they reach; `main` is not needed. Tests in other directories the program uses are left out.

Run with no argument, it lists its tests, one per line in source order: the position, the function, the test's name, and `stops` with the message for a test that expects a stop.

```text
game/score.qdx:6:1 round_score a_double_scores_twice_the_sum
game/score.qdx:9:1 checked_score negative_scores_stop stops "negative score"
```

Run with a test's name, it runs that test alone:

- **A value test that holds** exits with 0 and prints nothing.
- **A value test that fails** exits with 1 and prints a report: the test, the claim quoted from the source with each line break or run of spaces made one space, the part that failed when the claim has several, and what the failing comparison found. Values are written in qdx syntax, so an expected value can be copied from them. An opaque type shows through its view, and a world version as its tick and entity count.
- **A failing call**, with or without `not`, reports what it `returned`.
- **A `stops` test** runs its body. If the body stops the program, the stop's own message goes to standard error with status 1, for the runner to compare. If the body returns, it prints `expected stop:` and `returned:` with the value, and exits with 1.

#### Values in reports

A report's size depends on what differs, not on how large the values are. No length limit decides this; the shape of the values does.

- **Flat values** are a number, a truth value, an entity, a world version, one line of text, or a record or union case whose fields are all of those. Both sides are printed in full, as `left:` and `right:`.

  ```text
  FAIL game/score.qdx:6:1 round_score a_double_scores_twice_the_sum
    claim: round_score(6, 6) == 24
    left: 12
    right: 24
  ```

- **Other values**, those holding a list, a nested record or union, or text of several lines, are walked on both sides together, the way `==` walks them, to the first point where they differ. The report gives the path to that point and both values there:

  ```text
  FAIL game/route.qdx:11:1 square nested_parts_give_their_path
    claim: square() == route(name: "sq", points: [point(x: 0, y: 0), point(x: 1, y: 1)])
    differs at .points[1].y: left 0, right 1
  ```

  - **Paths:** `.name` is a field, `[2]` an item of a list, and `line 3` the line of a text where it first differs. A difference at the value itself prints `differs:` with no path.
  - **Values at that point** are shown one level deep, with deeper parts as `name(...)`, `[...]` and `"..."`. A list that has run out shows as `has no item`. Text shows the whole line holding the first difference, with its line end.
  - **Files:** both full values are written to the directory the test runs in, as `left.txt` and `right.txt`, so nothing needs a re-run to see them. A value that is text is written as it is, so the two files can be compared line by line. For a `stops` test that returned such a value, `returned:` shows it one level deep and the full value goes to `returned.txt`.
  - **Values that show the same** but are not equal, such as two worlds with the same tick and entity count but different contents, print `differs only in parts a report cannot show`, and no files.
- **An unknown name** stops with `no test named` and the name.

The runner below builds this executable itself; it is shown here because its reports are what the runner prints.

### Run the tests

```sh
bootstrap/qdx test [<program> [<test or function>]]
```

Builds the program's tests, then runs each one, or only the one named, or only the tests of the function named.

With no program, it runs the tests of every directory in the workspace that declares any. It looks through the directories whose names could be modules, skipping `build/` and names starting with `.`, and finds those whose `.qdx` files hold a `test` declaration. It builds each of them as one program and runs its tests in a runner of its own. A directory that does not compile is reported as one failure, with the compiler's message, and the others still run. Failures from every directory come in the order of their paths, and the last line counts the tests of all of them.

- **Its own process and directory.** Each test runs in a process of its own, in an empty directory `build/test/<program>/<test>/`, with no environment and no arguments. A file it writes lands there. A passing test's directory is deleted; a failing test's is kept, and the report ends with `files:` and its path when the test or its report left anything in it.
- **Passing.** A value test passes when it exits with 0. A `stops` test passes when the program stops with status 1 and the first line it wrote to standard error carries the expected message: the text after `error: ` for a runtime error, or the whole line that `panic` wrote.
- **Output.** Nothing is printed for a passing test. Each failure prints its report, in source order. A test that stopped on its own prints how: the line it wrote, or the signal that ended it. The last line counts the tests: `12 passed`, or `2 failed, 10 passed`.
- **Exit status.** 0 when every test passed, 1 otherwise.
- **A test that never ends.** There is no time limit. Interrupting the runner with Ctrl-C, or ending it with SIGTERM as a tool's timeout does, kills the running test and prints which one it was, then exits with 1:

  ```text
  HANG game/score.qdx:14:1 slow_function never_finishes
  ```

### Clean

```sh
bootstrap/qdx clean
```

Removes everything in `build/` in the directory it runs in, except `build/libs/`, where libraries will be kept. It removes nothing when there is no `build/`.

### Exit status

| Status | Meaning |
| --- | --- |
| 0 | The command did what it was asked: the executable was written, or `build/` was cleaned. |
| 1 | An error, with one line on standard error. This covers a mistake in the source, a file that cannot be read or written, and a command line in none of the forms above, after which it prints them all. |

### The standard library

The compiler adds the standard library to every program. It reads it from the directory `std` next to the directory that holds the compiler: for `bootstrap/qdx`, that is `std/` in the checkout. Its files are never named on the command line.

### What it writes

One static, position-independent 64-bit executable for Linux on x86-64, with no symbol or section tables. It needs no other file to run. It holds `main` and only the code `main` can reach: functions nothing calls, and every [test]({{< relref "language#tests" >}}), are checked but left out.

## The build

```sh
bootstrap/qdx run tasks -- check
```

`tasks/` is the project's build program, an ordinary qdx program that the qdx tool knows nothing about. Its first argument picks the task. `check`:

1. Compiles the compiler three times, each build using the one before it.
2. Stops unless the last two builds are identical, byte for byte.
3. Runs every test against the last build.
4. Compiles and runs every example on these pages and compares the results.
5. Prints how many checks passed and failed, and exits with 0 only if none failed.

`seed` does the same, then replaces `bootstrap/qdx` with the freshly built compiler if everything passed:

```sh
bootstrap/qdx run tasks -- seed
```

Do this after any change to `compiler/` or `std/`, and commit the new binary with the change. [Internals]({{< relref "internals#bootstrapping" >}}) explains why, and the rule for changing the language itself.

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

The counts are exact, so a change to the compiler or the library that changes one is real, however small. They are not times; [the count]({{< relref "#count-instructions" >}}) says what they miss.

`compare` measures time. It builds the compiler from the working tree, then builds each benchmark twice, with the committed `bootstrap/qdx` and with the new compiler, and times the two against each other:

```sh
bootstrap/qdx run tasks -- compare
```

```text
allocation new/old 1.010 (95%: 0.991 to 1.024), old 22.939 ms 15633 faults, new 22.926 ms 15633 faults
```

- **Rounds:** 30, the number Georges, Buytaert and Eeckhout recommend. Each round runs both programs, the old one first in even rounds and the new one first in odd rounds, so neither always runs on a warmer machine. One run of each before the rounds is not counted.
- **Time:** the processor time the kernel reports for the run, in the program and in the kernel, not the time on the clock. The task keeps itself, and so every program it starts, on the processor it started on.
- **The result:** the median of the 30 ratios of new to old, and the range that holds the true median with 95% confidence, read from the ordered ratios by the binomial distribution. A change is real only when that range leaves out 1.000. Each side's median time and median count of first-touched pages follow.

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

- **Tests of code** are the [`test` declarations]({{< relref "language#tests" >}}) next to the functions across the workspace (`std`, `engine`, `compiler`). The build runs `qdx test` with no program, which counts as one check that passes only when every test in the workspace does.
- **Tests of the language** are the compiler suite's cases, in `tasks/cases/`. Each holds a program and what the compiler must do with it.

To add a test, first decide which it is. A rule about what a library function returns is a `test` declaration under that function. A rule about what the compiler accepts, rejects or makes a program do is a case.

### Cases

A case is a `.case` file. It is not qdx source, so it is never part of a program. That is the point of the format. Many cases are invalid programs, or programs with tests that fail on purpose, and as `.qdx` files they would sit where the module system expects modules: every tool that works across the workspace, `qdx test` with no program first among them, would need a way to skip them. As data, they leave every `.qdx` file in the workspace real code. qdx has no comments, so a case cannot carry its expectation inside the program, as Go's and Rust's compiler suites do. It carries the program inside the expectation instead, in the text archive form Go uses for its own tool tests. It starts with a header of two or three lines, then the files of the case, each after a line `-- path --`:

```text
qdx run main.qdx
exit 1
-- main.qdx --
fn main() -> int {
  1 + true
}
-- stderr --
main.qdx:2:7: error: right operand must be int but is bool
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

To add a case: write the smallest program that shows one rule, write by hand what the compiler must do with it, name the file after the rule, and run the build. The build never writes expected output itself.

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

The build also fails if the [library]({{< relref "library" >}}) page does not name every `pub` function and constant in `std/` and every built-in.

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
