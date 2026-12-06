# Loops

Proposed 6 December 2026, not decided. This note compares three ways to give qdx a loop, and the evidence that would settle whether it needs one. It is `L3` in `roadmap.md`.

Today a function repeats by calling itself, and whatever changes between rounds becomes a parameter. A call in last position reuses the frame, so this costs what a loop would. The docs describe qdx this way, and `docs/content/internals/reasons.md` gives the reason as "a loop is only useful with something that changes".

That reason no longer holds on its own, because `let mut` now lets a name change inside one function. Yet no function in `compiler/`, `core/`, `std/`, `engine/` or `tasks/` uses `let mut`, since nothing repeats inside a function for it to change across. About 1,700 of the 4,300 top-level functions there call themselves. That count also takes in recursion over trees and lists, which a loop would not replace, so it overstates the loops there would be, but it shows that recursion is how nearly all repetition is written.

## The question

A loop written as recursion needs a function of its own, with a name and one parameter for each changing value. Counting from 1 to `n` while keeping a sum takes a helper and a wrapper today.

```qdx
fn squares_from(i: i64, n: i64, total: i64) -> i64 {
  if i > n { total } else { squares_from(i + 1, n, total + i * i) }
}

fn sum_of_squares(n: i64) -> i64 { squares_from(1, n, 0) }

fn fib_from(i: i64, n: i64, a: i64, b: i64) -> i64 {
  if i == n { a } else { fib_from(i + 1, n, b, a + b) }
}

fn fib(n: i64) -> i64 { fib_from(0, n, 0, 1) }
```

The question is whether this costs people and coding agents enough, in names, parameters and turns spent fixing them, to pay for a second way to repeat.

## Requirements

In order of importance.

1. **Same results everywhere.** A loop evaluates in a fixed order, so a program gives the same result in every build and on every machine, as recursion does now.
2. **No cost at run time.** A loop compiles to the same machine code as the tail recursion it replaces.
3. **Memory has an answer.** Recursion gives back each round's memory with a `region` around the argument. A loop needs a way that is as easy, or the automatic regions of `P15`.
4. **Little new machinery.** Each compiler stage a loop touches is code to keep, test and mutate, so fewer stages is better.
5. **One form, or a deliberate second.** If loops come in, the docs say when to use a loop and when to recurse, so neither a person nor an agent has to guess.

## Option A, loops in the language

`while` with `break` and `continue`, working on `let mut` names.

```text
fn sum_of_squares(n: i64) -> i64 {
  let mut total = 0;
  let mut i = 1;
  while i <= n {
    total = total + i * i;
    i = i + 1;
  }
  total
}
```

This is the most familiar form, and it gives `let mut` its main use. It is also the largest change. The parser and grammar learn `while`, `break` and `continue`, and the checker settles what a loop's value is and how `?`, `with` and ambients behave inside one. The IR and code generator gain a back edge of their own, and mutation testing, coverage, the error pages and the language reference all grow with it.

## Option B, `while` rewritten into recursion

The same surface syntax as option A, with one compiler stage rewriting each loop into a local function that calls itself. Every `let mut` name the loop assigns becomes a parameter of that function, and the code after the loop takes its results.

```text
fn sum_of_squares(n: i64) -> i64 {
  let mut total = 0;
  let mut i = 1;
  while i <= n {
    total = total + i * i;
    i = i + 1;
  }
  total
}
```

The stages after the rewrite see only the tail recursion they already compile, so the checker's rules for calls, the IR, code generation and mutation testing need nothing new. `continue` is the next call and leaving the loop is returning its names. `break` with a value and a `?` inside the loop are the hard parts, since each has to become a result the rewritten function hands back. The cost is the rewrite stage and its error messages, which must point at the loop as written rather than at the function it became.

## Option C, library helpers

No new syntax. `core` gains a few functions built on closures, alongside the `mapped`, `folded` and `filtered` it has for lists.

```text
fn sum_of_squares(n: i64) -> i64 {
  counted(1, n).folded(0, |total, i| total + i * i)
}

fn fib(n: i64) -> i64 {
  repeated(n, (0, 1), |state| (state.1, state.0 + state.1)).0
}
```

`counted(from, to)` would give the numbers in order without making a list, and `repeated(times, start, step)` would apply a step a fixed number of times. This is the smallest change, since it is library code only, and it keeps one form of repetition. It does not help a loop whose stopping point is found as it runs, and the state lives in a tuple or a record, because a closure cannot capture a `let mut` name.

## Evidence before deciding

1. **Agent turns.** Give a coding agent the same set of tasks in each style and count the compile and fix rounds until the tests pass. This is the measure that matters most for an agent-first language.
2. **Helper functions.** Count the functions in `compiler/`, `core/` and `std/` whose only caller is a wrapper that passes starting values, which are the loops recursion writes out as a function. That shows how much each option would remove.
3. **Readability.** Rewrite a handful of those functions in options A and C and compare them side by side.

## Recommendation

Settle the question with the evidence above before building anything. Option C is cheap enough to try first and may cover most cases. If loops still look worth having after that, option B gives loop syntax with the least new machinery, since everything after one stage stays as it is. Option A gives the most and costs the most, and is worth it only if the experiment shows agents struggle with the other two.
