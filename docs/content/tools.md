---
title: Tools
weight: 7
---

The whole toolchain is one file, `bootstrap/qdx`, and the source next to it. Every command here is run from the root of the checkout.

## The compiler

### Compile

```sh
bootstrap/qdx <program> -o <output>
```

Compiles one program and writes an executable to `output`. The program is a directory, which means every `.qdx` file in it, or one `.qdx` file. Its path is written from the workspace, the directory the command runs in, because [addresses]({{< relref "language#modules" >}}) in the source are paths from there. The compiler also reads every directory the program's addresses reach. An existing file at `output` is replaced.

### Compile and run

```sh
bootstrap/qdx run <program> [-- <argument>...]
```

Compiles the program and starts the result at once, from memory, without writing a file. Everything after `--` is given to the program as its arguments. The program sees its own path, as written on the command line, as `arg(0)`. The exit status is the program's own.

### Profile regions

```sh
bootstrap/qdx --profile-regions <program> -o <output>
bootstrap/qdx run --profile-regions <program> [-- <argument>...]
```

`--profile-regions` comes right after `qdx` or `qdx run`. The program it makes counts, for each [region]({{< relref "language#regions" >}}) in the source, how many times it ran, how many bytes it used in all, the most it used in one run, and how many bytes its values kept. When `main` returns, it writes one line per region to standard error:

```text
game.qdx:9:5: region runs 3, bytes used 1464, most at once 728, kept 0
game.qdx:16:14: region runs 1, bytes used 2464, most at once 2464, kept 56
```

The position is the `region` keyword. A region inside another counts toward the outer one's use, including what it keeps. Lines come in the order the compiler wrote the regions, which puts an inner region before the one around it. A program that ends through `halt`, `panic` or a runtime error writes no report.

A region whose "kept" is close to its "bytes used" copies most of what it makes, and may not be worth having. A region whose kept values stay outside every other region adds to memory on each run.

### Build the tests

```sh
bootstrap/qdx --tests <program> -o <output>
```

Compiles the program's [tests]({{< relref "language#tests" >}}) into an executable. It holds the tests declared in the program's own directory, and what they reach; `main` is not needed. Tests in other directories the program uses are left out.

Run with no argument, it lists its tests, one per line in source order: the position, the function, the test's name, and `stops` with the message for a test that expects a stop.

```text
game/score.qdx:6:1 round_score a_double_scores_twice_the_sum
game/score.qdx:9:1 checked_score negative_scores_stop stops "negative score"
```

Run with a test's name, it runs that test alone:

- **A value test that holds** exits with 0 and prints nothing.
- **A value test that fails** exits with 1 and prints a report: the test, the claim as written, the part that failed when the claim has several, and both sides of a failing comparison in qdx syntax, so an expected value can be copied from it. An opaque type prints through its view, and a world version as its tick and entity count.

  ```text
  FAIL game/score.qdx:6:1 round_score a_double_scores_twice_the_sum
    claim: round_score(6, 6) == 24
    left: 12
    right: 24
  ```

  A failing call, with or without `not`, reports what it `returned`.
- **A `stops` test** runs its body. If the body stops the program, the stop's own message goes to standard error with status 1, for the runner to compare. If the body returns, it prints `expected stop:` and `returned:` with the value, and exits with 1.
- **An unknown name** stops with `no test named` and the name.

The runner below builds this executable itself; it is shown here because its reports are what the runner prints.

### Run the tests

```sh
bootstrap/qdx test <program> [<test or function>]
```

Builds the program's tests, then runs each one, or only the one named, or only the tests of the function named.

- **Its own process and directory.** Each test runs in a process of its own, in an empty directory `build/test/<program>/<test>/`, with no environment and no arguments. A file it writes lands there. A passing test's directory is deleted; a failing test's is kept, and the report ends with `files:` and its path when the test left anything in it.
- **Passing.** A value test passes when it exits with 0. A `stops` test passes when the program stops with status 1 and the first line it wrote to standard error carries the expected message: the text after `error: ` for a runtime error, or the whole line that `panic` wrote.
- **Output.** Nothing is printed for a passing test. Each failure prints its report, in source order. A test that stopped on its own prints how: the line it wrote, or the signal that ended it. The last line counts the tests: `12 passed`, or `2 failed, 10 passed`.
- **Exit status.** 0 when every test passed, 1 otherwise.
- **A test that never ends.** There is no time limit. Interrupting the runner with Ctrl-C, or ending it with SIGTERM as a tool's timeout does, kills the running test and prints which one it was, then exits with 1:

  ```text
  HANG game/score.qdx:14:1 slow_function never_finishes
  ```

### Exit status

| Status | Meaning |
| --- | --- |
| 0 | The executable was written. |
| 1 | An error, with one line on standard error. This covers a mistake in the source, a file that cannot be read or written, and a command line in neither form. |

### The standard library

The compiler adds the standard library to every program. It reads it from the directory `std` next to the directory that holds the compiler: for `bootstrap/qdx`, that is `std/` in the checkout. Its files are never named on the command line.

### What it writes

One static, position-independent 64-bit executable for Linux on x86-64, with no symbol or section tables. It needs no other file to run. It holds `main` and only the code `main` can reach: functions nothing calls, and every [test]({{< relref "language#tests" >}}), are checked but left out.

## The build

```sh
bootstrap/qdx run build.qdx
```

`build.qdx` is the project's build program, written in qdx. It:

1. Compiles the compiler three times, each build using the one before it.
2. Stops unless the last two builds are identical, byte for byte.
3. Runs every test against the last build.
4. Compiles and runs every example on these pages and compares the results.
5. Prints how many checks passed and failed, and exits with 0 only if none failed.

To replace `bootstrap/qdx` with the freshly built compiler after everything passes:

```sh
bootstrap/qdx run build.qdx -- seed
```

Do this after any change to `compiler/` or `std/`, and commit the new binary with the change. [Internals]({{< relref "internals#bootstrapping" >}}) explains why, and the rule for changing the language itself.

## The tests

Tests are small qdx programs in five directories, each with a listing file beside it.

| Directory | Listing | A test passes when |
| --- | --- | --- |
| `tests/accept/` | `tests/accept.expect` | The program compiles, and running it gives the listed exit status and output. |
| `tests/reject/` | `tests/reject.expect` | The compiler refuses the program with a message containing the listed text. |
| `tests/stops/` | `tests/stops.expect` | The program compiles, and running it exits with status 1 after writing exactly the listed line to standard error. |
| `tests/declared/` | `tests/declared.expect` | Built with `--tests`, the program lists its tests, or runs the named one; or `qdx test` runs them. Either way with the listed exit status and output. |
| `tests/engine/` | `tests/engine.expect` | The same as accept, for programs that use the engine through `@engine`. |

Each test is one file, compiled as a program of its own. `tests/modules/` holds small directories that tests address, to check the module rules.

These directories are being replaced by cases: files in `tasks/cases/` that hold a program and what is expected of it together. Both run in the build until every test has moved.

### Cases

A case is a `.case` file. It is not qdx source, so it is never part of a program. It starts with a header of two or three lines, then the files of the case, each after a line `-- path --`:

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

`tests/run/` has no listing. Its programs are used by checks written in `build.qdx` itself: one runs a program through `qdx run` with arguments, and one compiles a program with `--profile-regions` and compares its report line for line.

A listing has one line per test: the test's name, which is its file name without `.qdx`, then what is expected.

```text
main_result_is_exit_status 42
int_to_text_writes_decimal_digits 0 1203 -45 0
```

In an accept or engine listing, the second word is the exit status and the rest of the line is the exact standard output. In a reject listing, everything after the name is text the error must contain. In a stops listing, everything after the name is the whole line the program writes, position included, so a stop that names the wrong place fails. A declared listing has the program, then the test's name, `-` for the listing, or `runner` for `qdx test` (with `:` and a name to pass one), the exit status, and everything the test executable writes to standard output and then standard error, with each line end shown as `|`. A program may have several lines. A listing must name exactly the programs in its directory.

To add a test: write the smallest program that shows one rule, name the file after the rule, add its line to the listing, and run the build.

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
