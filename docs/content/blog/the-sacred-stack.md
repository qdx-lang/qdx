---
title: The sacred stack
date: 2026-12-26T18:00:00Z
description: Go copies it, OCaml moved it out of the system, rustc keeps guessing its size, and we were wrong about it too. A story about the one piece of memory nobody may touch.
---

Every program has a piece of memory it never asks for and never thinks about. It is called the stack. It works so well that most of us learn it exists on the day it ends.

```qdx
fn sum_to(n: i64) -> i64 {
  if n == 0 { 0 } else { n + sum_to(n - 1) }
}

fn main() -> i64 { print("{}", sum_to(100)) }
```

```output
5050
```

To add `n` at the end, each call must remember its own `n` while the next call works. So each call puts a small frame on the pile, and takes it away when it is done. A hundred calls are a hundred frames.

How high may the pile get? Every language has to answer that, and the answers are a small history of our trade. Some of them are funny. One of the funny ones is ours.

## Why it is sacred

The stack is one long, unbroken piece of memory. That is why it is fast. To make room for a frame the processor subtracts a number, and to give it back it adds the number again.

But the pile can't simply be moved when it gets too high. Programs keep addresses into it. A function makes a value in its own frame and tells another function where to find it. If the frame moves, that address points at nothing, or worse, at something else.

So the rule is old and strict. Once somebody holds an address into the stack, the stack must stay where it is.

You can't know how high it will get, and you can't move it later. Everything below is a way around those two sentences.

## Answer one, pick a number

The oldest answer is to choose a size at the start and hope. On Linux it is commonly 8 MB for the first thread. On Windows it is commonly 1 MB.

At the end of the stack lies a guard, a page of memory that nobody may touch. A program that goes too far touches it, and the system ends it, usually with the words "segmentation fault". They are correct, and they help nobody.

One stack like that is fine. The trouble starts when a server wants a hundred thousand of them.

## Answer two, build it from pieces

Go was made for such servers. Its purpose was to let you start a goroutine for every little thing that waits, and write each one as plain code. For that a stack has to be tiny at first and grow when needed.

The first Go made it from pieces. When a piece was full, the next call got a new one, linked to the last. The young Rust did the same.

It is a lovely idea with one ugly corner. Imagine a loop that calls a function, and the piece is full exactly there. Each round asks for a new piece, uses it for a moment, and gives it back. The same loop, moved one call deeper, is suddenly many times slower. Go named it the hot split.

Go 1.2 raised the first piece from 4 KB to 8 KB to make the bad luck rarer. That is a fix in the way that a bigger bucket fixes a leaking roof.

Rust gave up on pieces in November 2013. The announcement began with "Sound the death knell for segmented stacks", and it promised that the new runtime "never will" have them. Please remember that sentence.

## Answer three, break the rule

Go then did what nobody may do. It moves the stack.

When a goroutine runs out of room, Go takes a block twice as large, copies the whole pile there, and corrects every address that pointed into the old one. It can do this because its compiler knows exactly which words on the stack are addresses, and because addresses into a stack are almost never kept anywhere else. A Rust or C program could make no such promise.

The hot split was gone, since a stack that has grown stays large. So Go could start smaller, and 1.4 went down to 2 KB. That is a wonderful trick, and it is the reason a million goroutines are possible on one machine.

It has a price. Almost every function begins by asking whether there is still room. And when Go calls C, which knows nothing of all this, it has to change to an ordinary stack first.

There is a limit too, of 1 GB. The note that introduced it says "That seems implausibly large". A runaway recursion gets there in no time at all, and they knew it. The limit is there so that your program dies before your machine does.

## Answer four, let the recursion win

OCaml people write recursion the way others write loops, so for them the size of the stack is not a detail. For decades they used the one the system gave them, and compilers and tools fell over on large inputs that were perfectly fine.

OCaml 5 brought light threads of its own, and to have those it moved its stacks off the system's one and into memory it manages. They start small and are copied when they grow, as in Go. An OCaml program never holds an address into its stack, so there is none to lose.

Then came the question of the limit. Why have any? Somebody tried it and reported that a runaway recursion "locks up my machine in a few seconds", and that the program was "nearly impossible to kill". They chose 1 GB. The reasoning is charming and quite scientific. It is 128 times the usual size, it still overflows in a fraction of a second, and every computer worth running OCaml on has some memory.

## And then there is rustc

Rust, the language, made its choice in 2013 and was happy. Its compiler is a program too, though, and compilers are recursive to the bone. An expression holds an expression that holds an expression, and somewhere there is a person who has generated ten thousand of them.

So rustc needed a number. What follows is real.

| When | The stack of rustc |
| --- | --- |
| Early on | 8 MB |
| 2016 | 16 MB, with the comment "Temporarily" |
| 2019 | 32 MB, temporarily no longer mentioned |
| 2020 | 8 MB, and new pieces on demand |
| August 2026 | 16 MB, and no more pieces |
| September 2026 | 17 MB |

Look at 2020 again. The compiler got a helper that checks how much room is left, and when there is little it takes a new piece of memory and goes on there. You have met this idea before. It is the segmented stack, the one with the death knell, put back by hand at chosen places in the compiler of the language that would never have it again.

By hand is the problem. Somebody has to guess where the recursion gets deep, and there was always one more place. In 2026 a proposal said, quite sensibly, to stop this and let the system do its work. There was a formal objection, as the process allows. Its name was `back-to-the-past`. "We used to do this", it said, and asked that everybody understand why it had changed before "going in circles".

They understood, they agreed, and they went back to 16 MB. The temporary number had needed ten years to become permanent.

It lasted three weeks. A test failed on IBM mainframes, whose frames are larger. The first idea was 32 MB for those machines. Then somebody measured, and wrote the best sentence in this whole story. "funny enough 17mb lets it pass."

So it is 17, for everybody. Now you know why.

And while all that was discussed, the threads that run LLVM, where most of the heavy work is done, turned out to have been using the default all along. That was 2 MB.

We laugh with them and not at them. All of it happened in public, with reasons, by people who maintain one of the best compilers there is. The new choice is also the right one, as we'll see. It is just hard to find a number when there is no reason for any number.

## Our own circle

We'd like to say that we read all this first and chose well.

We built a stack that grows. It was clever. It noticed the fault at its end, made room, and moved itself when something was in the way. Windows and Linux each needed their own version of the trick. To keep it legal, no address into the stack was allowed to exist anywhere, and the whole compiler had to obey.

Then we wanted a function to lend a value to another without copying it, which means handing out an address. The clever stack forbade the most useful thing on the list. We took it out 33 days after we had put it in.

## The answer was the address

Here is what makes the question easy, once you see it. **An address is not memory.**

On a 64-bit machine a program has about 128 TB of addresses. The system hands them out without giving any memory behind them. Memory arrives page by page, at the moment a page is first touched. So a stack can be promised a huge range and pay only for the few pages it uses.

A growing stack was a way to save memory. The machine had been doing that by itself all along. What Go and the others could not count on, in the days of 32-bit machines, was enough addresses to be generous with.

So in qdx every stack gets 64 MB of addresses, and it never moves. It is not a magic number, but it has reasons on both sides. It leaves room for about two million stacks in one program, which is about as many connections as the largest servers we know of hold. And it is deep enough that a recursion which reaches the end is nearly always one that would never have ended.

- **Nothing is checked in your functions.** The guard at the end does the work, and only when it is touched.
- **An address into the stack stays right,** which is what lending a value needs.
- **The size is the same everywhere.** A program that stops at some depth stops there on every machine, whatever the system's settings say.
- **It says what happened.** You get a sentence about recursion, and not a segmentation fault.

A call that is the last thing a function does needs no frame at all, so it can repeat forever. Only the work you leave for later costs stack.

## Where this goes

What follows is a plan and not yet a feature. It is the reason the stack looks as it does.

A program that waits for many things at once has two famous choices. It can have small stacks that move, like Go. Or it can have no stacks, like Rust's `async`, where the compiler turns each waiting function into a value that remembers where it was. That needs very little memory. It also splits the language in two, with functions that may wait and functions that may not, and everybody who has worked with it knows that the border runs through the middle of their code.

We want a third. Each task gets a real stack, of the same 64 MB of addresses, that never moves. A function that waits is then an ordinary function. It leaves its frames where they are, another task runs, and later it goes on. There is no mark on it, and no second kind of function.

Because the stack stays put, a task can borrow from the function that started it. The danger is a task that lives longer than what it borrowed. So the handle of a task will be a value that can't be forgotten. Leave it without waiting and the program doesn't compile.

Work spread over several processors follows the same rule, with one odd detail that we like. A branch that runs on another processor gets a fresh stack, but it starts at the depth where its parent stood. The room it doesn't use costs nothing. In return a recursion stops at the same call whether one processor did the work or sixteen, so a program can't pass today and fail tomorrow because of who was busy.

So the grown-up qdx sits between the others. The stack is fixed, as in C. It is generous, as in OCaml. There can be a great many, as in Go. And you can keep an address into it, as in Rust.

## What it costs

There is always a bill, and here is ours.

- **A waiting task needs at least a page of memory,** and the system needs about as much again to keep track of it. A goroutine starts at half a page, and an `async` task can be smaller still. A million sleeping tasks will cost us more than they cost them.
- **There is still an end.** Somebody will have a good reason to go deeper than 64 MB, and we'll tell them to write it as a loop.
- **Addresses can run out.** Two million is a lot and not infinity.

We think that is a fair price for a stack you can forget about, which is all anybody ever wanted from one.

If in ten years you find the number 65 in our source, you may send us a link to this page.

## Read the originals

- Rust, [the end of segmented stacks](https://mail-archive.com/rust-dev@mozilla.org/msg06296.html), [the proposal of 2026](https://github.com/rust-lang/compiler-team/issues/1011), [the change to 16](https://github.com/rust-lang/rust/pull/160535) and [the change to 17](https://github.com/rust-lang/rust/pull/161767)
- Go, [how a stack is moved](https://docs.google.com/document/d/1wAaf1rYoM4S4gtnPh0zOlGzWtrZFQ5suE8qr2sD8uWQ/pub) and [the implausibly large limit](https://go.googlesource.com/go/+/757e0de89f80e89626cc8b7d6e670c0e5ea7f192)
- OCaml, [What is a good default stack size](https://github.com/ocaml/ocaml/issues/10795)
