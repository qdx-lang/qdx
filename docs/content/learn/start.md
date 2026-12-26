---
title: Start
weight: 1
---

Clone the repository and run a program. There is nothing to install.

```sh
git clone https://github.com/qdx-lang/qdx
cd qdx
bootstrap/qdx run examples/scores -- examples/scores/scores.txt
```

This needs an x86-64-v3 processor, which has AVX2 and BMI2, with Linux 5.14 or later. The compiler is the file `bootstrap/qdx`, and the library is in `std/`. Run every command below from the root of the checkout.

## Your first program

Put this in `hello.qdx`.

```qdx
fn main() -> i64 {
  print("hello")
}
```

```output
hello
```

Run it:

```sh
bootstrap/qdx run hello.qdx
```

Or write an executable, which needs nothing else to run:

```sh
bootstrap/qdx build hello.qdx -o hello
./hello
```

A program is one file, or a directory with all the files in it. `print` is part of every program, so there is nothing to import. See [modules]({{< relref "/language/modules#modules" >}}) for programs of several directories.

## The exit status

`main` returns an `i64`, and that number is the program's exit status. `print` returns 0, so the program above exits with 0.

```qdx
fn main() -> i64 { 6 * 7 }
```

```status
42
```

```sh
bootstrap/qdx run answer.qdx
echo $?
```

## Compile errors

Each error is reported as a file, a line, a column and a sentence. Syntax and resolution errors stop at the first mistake, while the type checker reports every independent type or signature error it finds together.

```qdx
fn main() -> i64 {
  1 + true
}
```

```error
2:7: error: right operand must be an integer type but is bool
```

[Errors]({{< relref "/errors" >}}) lists every message with a program that causes it and the fix.

## Passing arguments

With `run`, everything after `--` goes to the program. The repository has a complete example that reads a file of scores and prints a total for each player.

```sh
bootstrap/qdx run examples/scores -- examples/scores/scores.txt
```

```
ines 14
mira 17
tomas 16
```

## Build and test the repository

This rebuilds the compiler from its own source, confirms it reproduces itself, and runs every test, including every example on these pages.

```sh
bootstrap/qdx run tasks -- check
```

The last line counts the tests that passed and failed.

## What qdx cannot do yet

qdx is at an early stage. It has no version numbers, and it can change on any day.

- **Memory is given back only by a [region]({{< relref "/language/regions" >}}).** Outside one, nothing is freed while a program runs.
- **It runs on two systems,** `x86_64-linux` and `x86_64-windows`. The compiler itself runs on Linux.
- **There is no debugger.**
- **Libraries come from local directories,** not yet over the network.
- **The program works on one thread.**

If these pages do not describe something, it does not exist, even if another language has it.

## What to read next

Take the [tour]({{< relref "/learn/tour" >}}) to see what is different about qdx, then go on with [values and functions]({{< relref "/learn/values" >}}). If you already program in another language, [Coming from other languages]({{< relref "/guides/differences" >}}) is shorter.

To see how real programs are written, read the source. `examples/scores/scores.qdx` is a small complete program, and `std/collections/list/list.qdx` is a short example of a type and its functions.
