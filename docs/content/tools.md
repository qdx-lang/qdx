---
title: Tools
weight: 7
---

The whole toolchain is one file, `bootstrap/qdx`, and the source next to it. Every command here is run from the root of the checkout.

## The compiler

### Compile

```sh
bootstrap/qdx <input.qdx>... -o <output>
```

Reads every input file as one program and writes an executable to `output`. At least one input is required, and `-o` with the output path comes last. An existing file at `output` is replaced.

### Compile and run

```sh
bootstrap/qdx run <input.qdx>... [-- <argument>...]
```

Compiles the inputs and starts the result at once, from memory, without writing a file. Everything after `--` is given to the program as its arguments. The program sees the last input file's path as its own name, `arg(0)`. The exit status is the program's own.

### Profile regions

```sh
bootstrap/qdx --profile-regions <input.qdx>... -o <output>
bootstrap/qdx run --profile-regions <input.qdx>... [-- <argument>...]
```

`--profile-regions` comes right after `qdx` or `qdx run`. The program it makes counts, for each [region]({{< relref "language#regions" >}}) in the source, how many times it ran, how many bytes it used in all, the most it used in one run, and how many bytes its values kept. When `main` returns, it writes one line per region to standard error:

```text
game.qdx:9:5: region runs 3, bytes used 1464, most at once 728, kept 0
game.qdx:16:14: region runs 1, bytes used 2464, most at once 2464, kept 56
```

The position is the `region` keyword. A region inside another counts toward the outer one's use, including what it keeps. Lines come in the order the compiler wrote the regions, which puts an inner region before the one around it. A program that ends through `halt`, `panic` or a runtime error writes no report.

A region whose "kept" is close to its "bytes used" is copying most of what it makes, and may not be worth having. One whose values are kept outside every region, run after run, is where memory grows.

### Exit status

| Status | Meaning |
| --- | --- |
| 0 | The executable was written. |
| 1 | An error, with one line on standard error. This covers a mistake in the source, a file that cannot be read or written, and a command line in neither form. |

### The standard library

The compiler does not know where the standard library is. Name its files with the rest of the inputs, as in `std/*.qdx`. A program that calls nothing from the library compiles without it. The order of inputs does not affect what the program does.

### What it writes

One static, position-independent 64-bit executable for Linux on x86-64, with no symbol or section tables. It needs no other file to run.

## The build

```sh
bootstrap/qdx run std/*.qdx build.qdx
```

`build.qdx` is the project's build program, written in qdx. It:

1. Compiles the compiler three times, each build using the one before it.
2. Stops unless the last two builds are identical, byte for byte.
3. Runs every test against the last build.
4. Compiles and runs every example on these pages and compares the results.
5. Prints how many checks passed and failed, and exits with 0 only if none failed.

To replace `bootstrap/qdx` with the freshly built compiler after everything passes:

```sh
bootstrap/qdx run std/*.qdx build.qdx -- seed
```

Do this after any change to `compiler/` or `std/`, and commit the new binary with the change. [Internals]({{< relref "internals#bootstrapping" >}}) explains why, and the rule for changing the language itself.

## The tests

Tests are small qdx programs in three directories, each with a listing file beside it.

| Directory | Listing | A test passes when |
| --- | --- | --- |
| `tests/accept/` | `tests/accept.expect` | The program compiles with the standard library, and running it gives the listed exit status and output. |
| `tests/reject/` | `tests/reject.expect` | The compiler refuses the program with a message containing the listed text. |
| `tests/engine/` | `tests/engine.expect` | The same as accept, compiled with the standard library and the engine. |

`tests/run/` has no listing. Its programs are used by checks written in `build.qdx` itself: one runs a program through `qdx run` with arguments, and one compiles a program with `--profile-regions` and compares its report line for line.

A listing has one line per test: the test's name, which is its file name without `.qdx`, then what is expected.

```text
main_result_is_exit_status 42
int_to_text_writes_decimal_digits 0 1203 -45 0
```

In an accept or engine listing, the second word is the exit status and the rest of the line is the exact standard output. In a reject listing, everything after the name is text the error must contain. A listing must name exactly the programs in its directory.

To add a test: write the smallest program that shows one rule, name the file after the rule, add its line to the listing, and run the build.

## Examples on these pages

The build reads every page in `docs/content/` and treats some code blocks as tests. A block's kind is the word after its opening fence.

| Kind | Meaning |
| --- | --- |
| `qdx` | A complete program. It must compile with the standard library. |
| `qdx-engine` | The same, compiled with the engine as well. |
| `output` | Follows a program. The program must exit with 0 and print exactly this. |
| `status` | Follows a program. The program must exit with this status. |
| `error` | Follows a program. The compiler must refuse the program with a message containing each line. |
| `stops` | Follows a program. The program must exit with status 1 after writing each line to standard error. |

Any other kind, such as `sh` or `text`, is not checked. When you change an example, run the build: a page that disagrees with the compiler fails it.

The build also fails if the [library]({{< relref "library" >}}) page does not name every function in `std/` and every built-in.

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
