---
title: Getting started
weight: 1
---

In this chapter you will download qdx, write a first program and run it.

## Download

qdx has no installer. The compiler is part of the repository, so cloning it is enough.

```sh
git clone https://github.com/qdx-lang/qdx
cd qdx
```

You need Linux 5.14 or later on an `x86_64` computer from about 2015 or newer. On Windows, use WSL.

The compiler is the file `bootstrap/qdx`. Run all commands in this book from the `qdx` directory you just entered.

## Hello, world

Create a file called `hello.qdx` with this program.

```qdx
fn main() -> i64 {
  print("Hello, world!")
}
```

```output
Hello, world!
```

Run it with this command, and you should see the same line in your terminal.

```sh
bootstrap/qdx run hello.qdx
```

Here is what the program does.

- `fn main()` defines a function called `main`. Every program starts there.
- `-> i64` is the type `main` returns, a 64-bit integer. It becomes the exit status of the program, where 0 means success.
- `print` writes a line of text. It returns 0.

There is no `return` keyword in qdx. A function returns the value of its last line, so `main` returns the 0 that it got from `print`.

## Building an executable

`run` compiles a program and starts it right away. To get an executable file, use `build`.

```sh
bootstrap/qdx build hello.qdx -o hello
./hello
```

You can copy `hello` to another Linux computer and run it there. It doesn't need qdx or any other library.

## Reading an error message

If something is wrong with a program, the compiler refuses it and tells you where. This program tries to add a number and a `bool`.

```qdx
fn main() -> i64 {
  1 + true
}
```

```error
2:7: error: right operand must be an integer type but is bool
```

`2:7` means line 2, column 7. The rest describes the problem.

qdx checks a lot before a program runs, so you will see messages like this often. If you don't understand one, search for it in the [list of errors]({{< relref "/reference/errors" >}}). Every message is there, with an example and a fix.

## What we will build

In this book we write a program that keeps the scores of a dice game. The finished version is already in the repository, so you can try it now.

```sh
bootstrap/qdx run examples/scores -- examples/scores/scores.txt
```

```text
ines 14
mira 17
tomas 16
```

It reads a file with the points of each round and prints the total of every player. By chapter 9 you will have written it yourself.

## Current limits

qdx is a young language, and it is still changing. These are the limits you are most likely to notice.

- It can build programs for Linux and Windows, but the compiler itself runs only on Linux.
- A program runs on one thread.
- Memory is not freed automatically. Chapter 13 explains what that means and what to do about it.
- There is no debugger and no package registry yet.

None of them will get in your way in this book.

## Exercises

1. Change `hello.qdx` so that it greets you by name.
2. Print two lines instead of one. You need a `;` after the first `print`. What does the compiler say without it?
3. Delete the last `}` and read the error message.

{{< answer "Answer to exercise 2" >}}
```qdx
fn main() -> i64 {
  print("Hello!");
  print("How are you?")
}
```

```output
Hello!
How are you?
```

A `;` separates one statement from the next. Without it, the compiler expects the function to end after the first `print`, and says `expected '}' but found name 'print'`.
{{< /answer >}}
