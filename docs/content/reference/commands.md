---
title: The qdx command
weight: 3
---

The whole toolchain is one file, `bootstrap/qdx`, together with the source next to it. Every command here is run from the root of the checkout. [Building and testing qdx]({{< relref "/internals/building" >}}) covers the build program and the tests of qdx itself.

## Compile

```sh
bootstrap/qdx build [<program>] [-o <output>] [--layout-seed <int>] [--target <target>]
```

Compiles one program and writes an executable to `output` (default `build/out`, creating any missing parent directories). It builds for the machine `qdx` runs on, and `--target` names the target to build for instead, written as a processor family and an OS. The targets are `x86_64-linux`, the default, and `x86_64-windows`, which writes a Windows executable. `qdx test` and `qdx bench` build for the machine they run on. `--layout-seed <int>` places functions in a deterministic order and padding chosen by the seed, used when measuring whether a timing change is real or only code alignment. When `<program>` is omitted it defaults to `.` (the current directory). Options and `<program>` may appear in any order. The program is a directory, which means every `.qdx` file in it, or one `.qdx` file. Its path is written from the workspace, the directory the command runs in, because [addresses]({{< relref "/reference/language/modules#modules" >}}) in the source are paths from there. The compiler also reads every directory the program's addresses reach. An existing file at `output` is replaced.

## Help

```sh
bootstrap/qdx
bootstrap/qdx --help
bootstrap/qdx --help-all
bootstrap/qdx <subcommand> --help
```

Running `qdx` with no arguments, `-h`, or `--help` writes a compact overview of every subcommand and exits with 0. `--help-all` prints every subcommand and option at once, and `<subcommand> --help` prints the options for one subcommand.

## Compile and run

```sh
bootstrap/qdx run [<program>] [--layout-seed <int>] [--target <target>] [-- <argument>...]
```

Compiles the program (default `.`), for the target `--target` names as `qdx build` does, and starts the result at once, from memory, without writing a file. Everything after `--` is given to the program as its arguments. The program sees its own path, as written on the command line, as `arg(0)`. The exit status is the program's own.

Windows starts a program only from a file, so for `x86_64-windows` the result is written to `build/run/`, named after the process id of `qdx`, run from there and removed when it ends. This runs under WSL, where Linux hands a Windows program to Windows. A run that is killed before it ends leaves its file until `qdx clean`.

## Find where a program spends its work

```sh
bootstrap/qdx run <program> --profile [-- <argument>...]
```

The program runs as it would without `--profile`, only more slowly. When it ends, `qdx` writes to standard error how many machine instructions each function ran, which places in the source put records on the heap, which `.clone()` calls ran, and how much memory each [region]({{< relref "/reference/language/regions" >}}) used, the largest first:

```text
instructions 3782
  push_pop 684 mem 373 branch 535 call 175 div 0 rep 32
functions
  65.3% upto, instructions 2470, calls 5
  26.7% @alloc, instructions 1011, calls 163
  3.1% @evacuate, instructions 118, calls 1
  2.3% @copy Ints, instructions 87, calls 3
  1.5% rounds, instructions 55, calls 1
  0.6% main, instructions 21, calls 1
  0.5% @scan Ints, instructions 20, calls 2
blocks
  game.qdx:4:40 made 162, bytes used 2592
clones
  game.qdx:8:17 ran 3 times, bytes 48
regions
  game.qdx:16:14 runs 1, bytes used 1632, most at once 1632, kept 32
  game.qdx:9:5 runs 3, bytes used 960, most at once 480, kept 0
```

**The total** counts from the start of `main` until it returns, and includes the library and the runtime's own routines. The line below it breaks the total down by class, as `push_pop` (pushes and pops), `mem` (other memory loads and stores), `branch` (jumps and conditional branches), `call` (function calls), `div` (integer divisions) and `rep` (bytes handled by repeated string instructions). A repeated string instruction, which copies, fills, compares or searches bytes, counts once for each byte.

**A function** counts the instructions in its own code and not those of the functions it calls. When the optimiser copies a function into its caller, its work counts for the caller. Each copy of a generic function has a line of its own. A name that starts with `@` is a routine of the runtime, such as `@alloc`, which makes room on the heap, and `@bytes_order`, which compares two texts. `calls` does not count a function that calls itself last, since that is a jump.

**A block** is a record, a tuple or a case of a union on the heap. It is counted at the place in the source that makes it, and what a region gives back later is counted too. A record the optimiser keeps in registers makes no block. Text, `Vec`s and closures are not in this list.

**A clone** is named by the position of the `.clone()` call in the source. `bytes` is the heap memory allocated while that clone ran, including everything the implementation of `Clone` allocated. A clone of a copied value shows zero bytes.

**A region** is named by the position of its `region` keyword. `bytes used` is the sum of all its runs, and `kept` is what its values took out of it. What an inner region keeps counts toward the outer region's use, while what it freed does not. A region whose `kept` is close to its `bytes used` copies most of what it makes, and may not be worth having.

The counts are the same on every run with the same arguments and input, and on every machine with the same OS, so a change to a program shows exactly what it saved or cost. They are not a time, because they do not see memory caches, branch prediction or page faults. A program that ends through `halt`, `panic` or a runtime error is reported too, and only one that is killed or runs out of stack leaves no report. On Linux, `arg(0)` is `image` while a program runs this way.

### Profile an executable

```sh
bootstrap/qdx build <program> -o <output> --profile
bootstrap/qdx profile <file> [--all]
```

`--profile` with `qdx build` makes an executable that writes its counts to a file when it ends. The file is written to the directory the program runs in, and has the executable's name with `.profile` added. `qdx profile` prints the report from that file. It shows the 30 largest functions, places and regions, and `--all` shows every one that ran.

## Name the functions

```sh
bootstrap/qdx build <program> [-o <output>] --symbols
```

The program `--symbols` makes runs exactly as it would without the flag, and on Linux its file also holds a symbol table that names each function and gives its place and size, such as `main` or `parse_items@compiler/parse[type_names@compiler/parse]`, for each copy a generic function gets. The table is not loaded when the program runs. Tools that read ELF symbols then show those names, as `objdump -t` lists them and callgrind attributes the instructions it counts to each function:

```sh
bootstrap/qdx build --symbols compiler/qdx -o build/qdx_named
valgrind --tool=callgrind build/qdx_named build <program> -o <output>
```

On Windows the names go to a program database, the `.pdb` file that WinDbg, Visual Studio and WPA read, written beside the executable. Its name is the executable's with `.exe` replaced by `.pdb`, or with `.pdb` added when the name has no `.exe`. The executable names that file and the GUID it was built with, so a tool finds the database in the same directory and refuses one from another build. The database gives each function's name and place but not its size, so a tool counts the bytes up to the next function as part of it:

```sh
bootstrap/qdx build --symbols compiler/qdx --target x86_64-windows -o build/qdx_named.exe
```

The same program builds to the same executable and database every time, since the GUID is part of the hash the executable is sealed with.

A build without the flag holds no symbol table and writes no database, so the committed compiler and every program stay as small as they were.

## See what a build costs

```sh
bootstrap/qdx build <program> [-o <output>] --stats
```

`--stats` may be given with any other option, and the executable is the same as without it. When the build is done, the compiler writes to standard error how long each phase took, the most memory the compiler had used at once by the end of it, how much heap was in use when the phase ended, how much heap it allocated in all, the size of the IR after an optimiser step, and how many copies of generic functions it made. This shortened report leaves out most of the optimiser's steps:

```text
read 0.031 s, 41 MB, heap 5 MB, alloc 120 (1 MB)
check 0.044 s, 66 MB, heap 12 MB, alloc 520 (4 MB)
other systems 0.052 s, 78 MB, heap 12 MB, alloc 140 (1 MB)
optimise 0.012 s, 78 MB, heap 30 MB, alloc 400 (2 MB)
  lower 0.001 s, 78 MB, heap 18 MB, alloc 40 (0 MB), ir 2 fn, 3 values, 0 stored
  inline 0.002 s, 78 MB, heap 30 MB, alloc 110 (1 MB), ir 2 fn, 3 values, 0 stored
generate 0.009 s, 78 MB, heap 34 MB, alloc 220 (2 MB)
total 0.148 s, 78 MB, heap 34 MB, alloc 1400 (10 MB)
copies 63
```

The memory number (`MB` before `heap`) is the most memory the process had used at once by the end of the phase, so it never goes down from one line to the next. `heap` is the heap in use when the phase ended: it rises when a phase leaves more behind and falls when a region gives its temporary memory back, so a large gap between the two is work a region or a move no longer keeps. `alloc` is how many heap allocations the phase made and the total bytes it allocated, including memory a region gave back, so it shows churn that `heap` does not. `ir` gives the functions, values and stored blocks left in the optimised program after that step.

- **`read`** loads and parses the source and finds what each name means.
- **`check`** finds the types, makes the copies of generic functions and runs the macros.
- **`other systems`** checks the program for every OS it is not built for.
- **`optimise`** runs the optimiser. The lines below it are its steps, in the order they run.
- **`generate`** writes the machine code and the executable.
- **`copies`** counts each generic function once for every set of type arguments and every closure it is given. It includes copies that only macros run and copies that end up inside their callers, so it says how much work the build was and not how large the program is.

### Inspect the IR

```sh
bootstrap/qdx build <program> --verify --dump-ir --only-function <name>
bootstrap/qdx build <program> --print-after <step> --only-function <name>
```

`--verify` checks after lowering and after every optimiser step that every name in the IR is made before it is read and does not hide another, and stops the build with the step and function named when one is not. `--dump-ir` writes the final IR to standard error before code generation, and `--print-after <step>` writes it after the named step, or after every step with `all`; `lower` names the lowered IR before the optimiser. `--only-function <name>` keeps only the named function out of either dump, which makes the output of a large program manageable.

## Test executables

`qdx test` compiles the program from the root `run_tests@std/test` (no `main` is needed). `run_tests@std/test` receives the tests declared in the program's own directory from `program_tests()`, leaving out tests in other directories the program uses.

Run with no argument, it lists its tests one per line in source order, giving each test's position, its function and its name, followed by `stops` and the message for a test that expects a stop.

```text
game/score.qdx:6:1 round_score a_double_scores_twice_the_sum
game/score.qdx:9:1 checked_score negative_scores_stop stops "negative score"
```

Run with a test's name, it runs that test alone:

- **A value test that holds** exits with 0 and prints nothing.
- **A value test that fails** exits with 1 and prints a report. The report names the test and quotes the claim from the source, with each line break or run of spaces made one space, then gives the part that failed when the claim has several, and what the failing comparison found. Values are written in qdx syntax, so an expected value can be copied from them. An opaque type shows through its view.
- **A failing call**, with or without `not`, reports what it `returned`.
- **A `stops` test** runs its body. If the body stops the program, the stop's own message goes to standard error with status 1, for the runner to compare. If the body returns, it prints `expected stop:` and `returned:` with the value, and exits with 1.

### Values in reports

A report's size depends on what differs, not on how large the values are. The shape of the values decides how they are formatted rather than a fixed length limit.

- **Flat values** are a number, a truth value, one line of text, or a record or union case whose fields are all of those. Both sides are printed in full, as `left:` and `right:`.

  ```text
  FAIL game/score.qdx:6:1 round_score a_double_scores_twice_the_sum
    claim: round_score(6, 6) == 24
    left: 12
    right: 24
  ```

- **Other values**, those holding a list, a nested record or union, or text of several lines, are walked on both sides together, the way `==` walks them, to the first point where they differ. The report gives the path to that point and both values there:

  ```text
  FAIL game/route.qdx:11:1 square nested_parts_give_their_path
    claim: square() == Route(name: "sq", points: [Point(x: 0, y: 0), Point(x: 1, y: 1)])
    differs at .points[1].y: left 0, right 1
  ```

  - **Paths** use `.name` for a field, `[2]` for an item of a list, and `line 3` for the line of a text where it first differs. A difference at the value itself prints `differs:` with no path.
  - **Values at that point** are shown one level deep, with deeper parts as `name(...)`, `[...]` and `"..."`. A list that has run out shows as `has no item`. Text shows the whole line holding the first difference, with its line end.
  - **Files** hold both full values, written to the directory the test runs in as `left.txt` and `right.txt`, so nothing needs a re-run to see them. A value that is text is written as it is, so the two files can be compared line by line. For a `stops` test that returned such a value, `returned:` shows it one level deep and the full value goes to `returned.txt`.
  - **Values that show the same** but are not equal print `differs only in parts a report cannot show`, and no files.
- **An unknown name** stops with `no test named` and the name.

The runner below builds this executable itself. It is shown here because its reports are what the runner prints.

## Check a project

```sh
bootstrap/qdx check [<package or directory>] [--unused]
```

Checks all the code of a project without building or running it. `qdx build` checks only what `main` reaches outside its own directory, and `qdx test` only the directories that have tests, so a directory with neither can stay broken unseen. `qdx check` checks every declaration in every directory under `src/`, used or not. That includes generic functions, `impl`s, the bodies of tests and the branches for every OS. A `main` must also be one that `qdx build` accepts.

- With no argument it checks the package the command runs in. At the root of a workspace it checks every member.
- With the directory of a package, as in `qdx check compiler/abi`, it checks that package. With one source directory it checks only that directory.
- Every directory reports all of its mistakes, in the order of the directories. A mistake that several directories meet is shown once. A mistake in the syntax or in a name stops the check of its directory at that point, and the other OSes of a directory are checked once the first has no mistakes.
- It prints nothing and exits with 0 when everything is valid, and exits with 1 otherwise.
- A pinned library is checked only as far as the project uses it.

With `--unused`, it also lists each function that is not `pub` and that no `main`, `pub` function, `impl` or constant reaches on any OS. A function that only tests reach is listed too. The command exits with 1 when it lists any:

```text
src/main.qdx:3:1: 'spare' is never used
```

## Run the tests

```sh
bootstrap/qdx test [<program> [<test or function>]] [--no-cache] [--mutants] [--coverage] [--target <target>]
```

Builds the program's tests, then runs each one, or only the one named, or only the tests of the function named. Passing test results are cached under `build/test/`, keyed by the compiler binary's BLAKE3 hash, the target, each test's content-addressed BLAKE3 hash over all reachable declarations and embedded files, and a fast-path stat manifest per directory. Failing tests are never cached, and `--no-cache` bypasses the cache. `qdx clean` removes the cache along with the rest of `build/`.

With `--mutants [<program> [<function>]]`, the runner mutates one operator, comparison, boolean or branch at a time in the checked tree of `<function>` (or every tested function in `<program>`, or every directory with tests in the workspace when `<program>` is omitted). It skips equivalent mutants whose post-optimisation machine code is identical, along with condition-proven non-zero boundary checks, then runs each function's tests against the remaining mutants. Both passing and killed outcomes are cached by BLAKE3 hash in `build/test/results.bin` and `build/test/mutants.bin`, and infinite-loop mutants are killed on timeout. Each surviving mutant is printed with its source position, and the command exits with 0 only when every mutant is killed.

With `--coverage [<program> [<function>]]`, the runner runs every test and records which functions and which branches of an `if` or a `match` they reach. It names each function no test reached, each branch not reached in a function that was, and then the share of both:

```text
NOT REACHED main.qdx:23:1 alone
NOT REACHED main.qdx:2:3 pick, 'else' branch
NOT REACHED main.qdx:7:3 value, arm 2
coverage: 5/7 functions (71%), 4/12 branches (33%)
```

- A branch is named by the place of its `if` or `match`, and an arm by its number from the top. An `if` without an `else` still has an `else` branch, which is reached when the condition is false.
- All copies of a generic function count as one function, and a closure counts as part of the function around it.
- Only the program's own directory counts, and only what runs in the tests. A `const fn` that runs only in the compiler is not reached.
- With no `<program>`, it prints one line for every directory that holds a `.qdx` file, whether or not it has tests, and then the total, so code no test reaches is never left out.
- A failing test is reported as `qdx test` does. A directory that does not compile is printed as `FAIL` with its error and left out of the total. In both cases the command exits with 1.

With `--target`, the tests are built for that target and run on this machine, which must be able to run them. Under WSL, `--target x86_64-windows` builds a Windows test executable, writes it to `build/test/<program>/.tests.exe`, since Windows runs a program only from a file, and runs each test through Windows, so the tests in `windows` branches of `target os` blocks run too. Each target keeps its own cached results, and `--target` cannot be given with `--mutants` or `--coverage`, which build for the machine qdx runs on.

With no program, it runs the tests of every directory in the workspace that declares any. It looks through the directories whose names could be modules, skipping `build/` and names starting with `.`, and finds those whose `.qdx` files hold a `test` declaration. It builds each of them as one program and runs its tests in a runner of its own. A directory that does not compile is reported as one failure, with the compiler's message, and the others still run. Failures from every directory come in the order of their paths, and the last line counts the tests of all of them.

- **Its own process and directory.** Each test runs in a process of its own, in an empty directory `build/test/<program>/<test>/`, with no environment and no arguments. A test cannot reach the file system or any other operating system call, since the compiler refuses a test that does, so the directory holds only what the runner leaves. A passing test's directory is deleted. A failing test's directory is kept, and the report ends with `files:` and its path when the test or its report left anything in it.
- **Passing.** A value test passes when it exits with 0. A `stops` test passes when the program stops with status 1 and the first line it wrote to standard error carries the expected message, which is the text after `error: ` for a runtime error or the whole line that `panic` wrote.
- **Output.** Nothing is printed for a passing test. Each failure prints its report, in source order. A test that stopped on its own prints how it stopped, either the line it wrote or the signal that ended it. The last line counts the tests, as in `12 passed` or `2 failed, 10 passed`.
- **Exit status.** 0 when every test passed, 1 otherwise.
- **A test that never ends.** There is no time limit. Interrupting the runner with Ctrl-C, or ending it with SIGTERM as a tool's timeout does, kills the running test and prints which one it was, then exits with 1:

  ```text
  HANG game/score.qdx:14:1 slow_function never_finishes
  ```

## Run benchmarks

```sh
bootstrap/qdx bench <program-or-dir> [<filter>] [--size <int>] [--save <name>] [--compare <name>] [--fail-on-regression] [--time] [--layout-seeds <int>] [--pin-cpu <core>] [--target <target>]
```

Runs benchmark programs. A directory that holds `.qdx` files is one program, and any other directory runs each of its subdirectories that holds them, so `qdx bench bench/` runs every benchmark. A benchmark is an ordinary program. Its `main` asks `chosen_size@std/test/bench` for the size to run, does its work through `measure@std/test/bench`, and gives back `verify@std/test/bench(right)`, which is 0 when `right` holds and otherwise stops the program with `the benchmark's result is wrong`. `measure(label, unit, scale, f)` calls `f` and returns what it returns, and `unit` with `scale` give the rate, as `"bytes"` and the input's length.

```qdx
fn sum_to(n: i64, total: i64) -> i64 {
  if n == 0 { total } else { sum_to(n - 1, total + n) }
}

fn main() -> i64 {
  let n = chosen_size@std/test/bench(&[1_000, 10_000]);
  let total = measure@std/test/bench("sum", "ops", n, || sum_to(n, 0));
  verify@std/test/bench(total == n * (n + 1) / 2)
}
```

`qdx bench` asks each program for its sizes and runs it once for each, or only for `--size`. It refuses a program that does not call `chosen_size`, and stops with the program's message when a run exits with anything but 0. With `--target`, the benchmarks are built for that target and run on this machine, which must be able to run them, as WSL runs `x86_64-windows`. A Windows benchmark is written to `build/bench/<program>.held.exe` and run from there, and reports its own counts and times as a Linux one does. A saved baseline holds the results of the target it was saved for, so compare against one saved with the same `--target`. Run on its own, as with `qdx run`, a benchmark does its work once at its first size and measures nothing.

- **Default (counted mode).** Compiles with exact instruction and instruction-class counting. `measure` passes `f` and its result through [`opaque`]({{< relref "/reference/library" >}}), so the compiler can neither evaluate the body while compiling nor remove it. It subtracts the cost of calling an empty closure and prints the instruction count, `insns/B` or `insns/op`, memory, branch and call counts, and heap bytes of the body alone. Setup and checking outside `measure` count nothing.
- **Baselines (`--save` / `--compare` / `--fail-on-regression`).** Saves deterministic baselines to `build/bench/<name>.bench` (or timed binaries to `build/bench/<name>.bins/<stem>.bin` with `--time --save <name>`), reports percentage deltas against a saved baseline, and in counted mode exits with 1 if any benchmark regresses in instructions or heap bytes (`--fail-on-regression` is ignored with `--time`).
- **Wall-clock timing (`--time`).** Compiles without instruction-counting instrumentation and pins execution to the CPU core named by `--pin-cpu`. `--pin-cpu` is required because hybrid CPUs have performance and efficiency cores, so no single default core works across machines. Fast workloads are auto-scaled to at least 10 ms per sample, and the runner reports median time, IQR, throughput (`MB/s` or `Mops/s`), and a `[noisy]` warning when `IQR / median > 5%`. With `--compare <name> --time [--layout-seeds <K>]`, it runs 30 interleaved A/B pairs against the saved timed binary and reports the median ratio with a 95% binomial confidence interval.

## Clean

```sh
bootstrap/qdx clean
```

Removes everything in `build/` in the directory it runs in, except `build/libs/`, where libraries are kept. It removes nothing when there is no `build/`.

## Libraries

```sh
bootstrap/qdx add engine ../engine
bootstrap/qdx update engine
bootstrap/qdx verify
```

A library is a directory kept outside the workspace and used through addresses, as `step@engine/physics(w)`, the same way as one of the workspace's own directories. Its code addresses itself with its own name, so it works wherever it is kept.

- **`qdx add <name> <source>`** copies the directory `<source>` into `build/libs/<name>/` and pins it in `qdx.lock`. The name must be a module name, cannot be `std` or `build`, and cannot be the name of one of the workspace's top-level directories. Files and directories whose names start with `.`, and a `build/` directory at the library's top, are not copied.
- **`qdx update <name>`** copies a pinned library from its source again and pins what the source holds now.
- **`qdx verify`** checks every library in `build/libs/` against its pin and reports each one that is missing or does not match, and each directory there that no pin names.

`qdx build`, `run`, `test` and `bench` first check the name of every pin, so a `qdx.lock` cannot make them write outside `build/libs/`. They copy any pinned library missing there from its source, then make the same checks as `qdx verify`, and stop before compiling when one fails.

`qdx.lock` sits at the workspace root, is written only by these commands and is meant to be committed. It holds one line for each library, sorted by name, made of the name, the source, the revision and the hash, separated by spaces. A local directory has no revision, which is written `-`. The hash is the SHA-256, written in hexadecimal, of each of the library's files in order of their paths: the path, a zero byte, the file's length in decimal, a zero byte, and the file's contents.

```text
engine ../engine - 54b7b347d49cc6210c23728126020e9089593f1706d2f1a5f1a7692fc88d32b9
```

## Commands from other programs

```sh
qdx ir show compiler placed_name
```

When the first argument is not one of the commands above and does not start with `-`, `qdx` looks for a program named `qdx-` and that argument, as `qdx-ir`, in each directory of `PATH` in order, with `.exe` after it on Windows. It runs the first it finds with the arguments after the name, and ends with that program's exit status. A tool kept in its own repository, such as one built on the compiler as a [library](#libraries), becomes a `qdx` command this way. The commands above always come first, so no program can take the place of one of them, and a name no program answers to is refused as an unknown command.

## Exit status

| Status | Meaning |
| --- | --- |
| 0 | The command did what it was asked, or `--help` was printed. |
| 1 | An error in the source, a failing test, or a file that cannot be read or written. |
| 2 | The command line was wrong. Three lines are written to standard error: the error, a suggestion or fix, and the usage line. |

## Core and the standard libraries

The compiler adds the modules the prelude always loads to every program, reading them from `std/` beside the directory that holds the compiler (for `bootstrap/qdx`, `std/` in the checkout). A `std/` directory in a program's own workspace is never read in its place. Its files are never named on the command line. Addressed roots such as `std/` (`std/cli`, `std/crypto/blake3`, `std/crypto/sha256`, `std/os`, `std/os/syscall/linux`, `std/os/exec`, `std/os/sys/clock`, `std/os/sys/fs`, `std/os/sys/process`, `std/test`) are loaded only when a program addresses them, from the workspace, from `build/libs/`, or from beside the compiler, in that order.

## What it writes

On `x86_64-linux`, one static, position-independent 64-bit ELF executable for an x86-64-v3 processor with Linux 5.14 or later, with no symbol or section tables unless `--symbols` is passed. On `x86_64-windows`, one 64-bit PE executable for an x86-64-v3 processor with Windows 10 version 1809 or later, importing only `ntdll.dll`, and `CreateProcessW` from `kernel32.dll` when it starts another program, and with `--symbols` a program database beside it. Each executable holds `main` and only the code `main` can reach, so unused functions and every [test]({{< relref "/reference/language/tests" >}}) are checked but left out.
