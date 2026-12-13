---
title: Start
weight: 2
---

## What you need

A checkout of the repository, on an x86-64-v3 processor, which has AVX2 and BMI2, with Linux 5.14 or later. There is nothing to install. The compiler is the file `bootstrap/qdx`, the core language source is in `core/`, and the standard libraries are in `std/`. Run every command below from the root of the checkout.

## Compile and run

Put this in `hello.qdx`.

```qdx
fn main() -> i64 {
  print("hello\n")
}
```

```output
hello
```

Compile it to an executable, then run that:

```sh
bootstrap/qdx build hello.qdx -o hello
./hello
```

Or compile and run in one step, leaving no file behind:

```sh
bootstrap/qdx run hello.qdx
```

A program is one file, or a directory with all the files in it. `print` comes from the root of `std/`, which the compiler reads by itself when a program names something there. There is no import statement. See [modules]({{< relref "/language/modules#modules" >}}) for programs of several directories.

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

## What to read next

[The language]({{< relref "/language" >}}) has every rule, one topic to a page. If you already program in another language, [Coming from other languages]({{< relref "/guides/differences" >}}) is shorter and lists what differs.

To see how real programs are written, read the source in the repository. `core/list/list.qdx` is a short example of a list and its functions. `examples/scores/scores.qdx` is a small complete program, and `compiler/parse/` is a larger one that turns tokens into a syntax tree.
