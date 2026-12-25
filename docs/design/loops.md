# Loops

Decided 25 December 2026. qdx gets `for` and `while`. The parser and the checker know them as loops, and the last step before the IR turns each into a function that calls itself. This is `L3` in `roadmap.md`, and it comes before `Vec` everywhere.

## Why now

- **Four real programs asked for it.** In `grep`, 18 of 190 functions take 8 or more parameters, against 78 of 5,455 in `compiler/`. One takes 13. Most of them are values that never change and are only passed on to the next round.
- **About 1,800 places take a list apart, and we are about to rewrite them.** Moving them to `Vec` first and to loops later would change much of that code twice.
- **`let mut` has little use without them.** Nothing repeats inside a function for it to change across.

A script sorted the 1,802 places in `compiler/`, `std/` and `tasks/` on 25 December 2026. About 45 were checked by hand, so the numbers may be off by a few percent.

| What the code does with the list | Places | Share | What it becomes |
| --- | ---: | ---: | --- |
| Goes through every item | 1,390 | 77% | a `for` |
| Reads the first item only | 248 | 14% | the first item |
| Takes the list apart | 151 | 8% | an index, and `[first, ..rest]` once `&[T]` is built |
| Gives the rest to `fold`, `len` and their kind | 13 | 1% | a slice |

About 200 of the 1,390 go through two lists at once, and about 170 may stop early. The parser is not in the table. It passes its remaining tokens through 146 functions, and keeps `LinkedList` until `&[T]` is built.

## The rules

### `for`

```text
fn total_size(files: Vec[Entry]) -> i64 {
  let mut total = 0;
  for file in files {
    total = total + file.size;
  }
  total
}
```

- **What it walks.** A `Vec`, a `LinkedList`, or a range of whole numbers. A `Map` is walked through `entries()`. `List` works too for as long as it exists, so a file can take loops before it moves to `Vec`, and the loop stays as it is when it does.
- **The item gets a new name each round.** `file` above is a `let`, so it cannot be assigned. A tuple is taken apart as in a `let`, as in `for (key, value) in pairs`, and `_` ignores the item.
- **The list is worked out once,** before the first round.
- **The name being walked cannot be assigned in the loop,** nor passed as `&mut`. Under `O1` the loop borrows the list, and this rule is what the borrow asks for. Having it from the start means no loop changes its meaning later.
- **Under `O1` the item is borrowed.** It is a `&T`, and a plain value when `T` is `copy`, so walking a list does not use it up.

### Ranges

```text
for i in 0..names.len() {
  table = table.with_entry(names.at(i), values.at(i));
}
```

- **`a..b` goes from `a` up to `b - 1`.** Both have the same whole-number type. When `b` is not above `a` there are no rounds.
- **A range stands only after `in`.** It is not a value, so it cannot be kept or passed on.
- **Two lists together** are walked with a range, as above.
- **Counting down** is a `while`.

### `while`

```text
let mut at = 0;
while at < data.len() and data.byte_at(at) != newline {
  at = at + 1;
}
```

- **The condition is a `bool`,** worked out before every round.
- **`while true`** is how a loop without an end is written. It leaves with `break` or `?`.

### Leaving a round or a loop

```text
let mut found = None();
for user in users {
  if user.is_blocked { continue; }
  if user.name == wanted {
    found = Some(value: user);
    break;
  }
}
```

- **`break` leaves the nearest loop,** and `continue` goes on with its next round. There are no labels, so leaving two loops at once takes a function.
- **Each is the last statement of its block,** since nothing after it would run.
- **Both leave a `region` or a `with` block between them and the loop,** as `?` does today.
- **Neither works across a closure.** A closure inside a loop is its own function.

### Everything else

- **A loop is a statement.** Its value is `()` and it needs no semicolon after its brace. What it finds goes into a `let mut`. A `break` with a value was left out, since it would give `for` a value that a loop running to its end does not have.
- **`?` in a loop leaves the function,** as it does everywhere else.
- **A `let` or `let mut` inside the loop is made anew each round.** A closure can capture it by the usual rule, so the item can be captured and a `let mut` cannot.
- **A name assigned in the loop is a `let mut` declared before it.** After the loop it holds its last value.
- **Ambients** are read and assigned in a loop as in any block.
- **Loops run while compiling too,** in a `const fn` and in a macro, where each round counts against the limit of calls.

### Memory

A round's memory stays until the end of the function or of the `region` around it, as a round of recursion does. A `region` in the loop gives it back.

```text
for file in files {
  report = region { report.with_file(file) };
}
```

When a round assigns one `let mut` from a `region` and the others hold only numbers, each round's state replaces the last one, by the rule recursion has today.

### When to use which

| The code | What to write |
| --- | --- |
| Changes, picks or adds up items, with nothing else going on | `map`, `filter`, `fold`, `any`, `all` |
| Repeats, stops early, or changes more than one thing | `for` or `while` |
| Follows data that holds more of itself, such as a tree | recursion |

This is advice in the docs and not a check. `reasons.md` says why qdx has no loops today, and that entry is replaced when they are built.

## Errors

Every message points at the loop as it was written. None mentions the function it becomes.

| Written | Message |
| --- | --- |
| `break;` outside a loop | `'break' has no loop to leave` |
| `break;` in a closure in a loop | `'break' cannot leave a loop from inside a closure` |
| a statement after `break;` | `nothing after 'break' in this block would run` |
| `for x in 5` | `'for' goes through a Vec, a LinkedList or a range, but this is i64` |
| `let r = 0..3;` | `a range is written only after 'in'` |
| `items = items.push(x);` in `for x in items` | `'items' cannot change while a loop goes through it` |
| `total = total + x;` with a plain `let total` | the message `let` has today |
| `while n` with a number | `the condition of 'while' must be bool but is i64` |

`for`, `while`, `break` and `continue` become keywords. No code in `qdx`, `qdx-ir`, `time`, `grep` and `engine` uses them as names. `in` stays a contextual word.

## In the compiler

| Stage | What it does with a loop |
| --- | --- |
| Parser and checker | Know it as a loop, so errors, mutation testing, coverage and the borrows of `O1` see what was written |
| Lowering to the IR | Makes it a function that calls itself, whose parameters are the names the loop reads and assigns |
| The passes on the IR | See recursion, so what they do for it today holds for loops |
| `lir/`, once `B2` is built | Takes it as a loop, in the function it was written in |

- **Not at the start.** Rewriting the loop in the parser would be less work. Its errors would then speak of a function nobody wrote, and `O1` could not say that a value was given away in an earlier round.
- **`for` tells the optimiser what it otherwise proves.** A `for` over a `Vec` starts at 0, goes up by 1 and ends at the length, so its reads need no check. A `while` says nothing that the same recursion does not.
- **The rules above never mention that function.** The tests check what a loop does, so replacing the lowering with `B2` changes no program.

Two costs stay until `B2`. A loop inside a loop is a call, which takes the outer loop's values out of their registers. A loop that uses more than eleven names passes the others on the stack. Recursion written by hand has both today.

## Order of work

1. **`while`,** with `break`, `continue` and `?`, through every stage, on Linux and Windows, in `const fn` and in macros. Built on 25 December 2026.
2. **`for`** over ranges, `Vec` and `List`. Built on 25 December 2026.
3. **The docs,** with `reasons.md`, the grammar, a page on loops and the error pages.
4. **A trial.** One directory of `compiler/` and one of `grep` are rewritten and measured. A loop takes no more instructions than the recursion it replaces, and the compiler builds itself in the same time. Done on 26 December 2026, as below.

### What the trial showed

| | `compiler/ir/unbox/fields` | `search/` of `grep` |
| --- | --- | --- |
| Lines | 1,532 to 1,440 | 890 to 843 |
| Functions with 8 or more parameters | 1 to 1 | 10 to none, and the most is 7 where it was 13 |
| Result | The compiler makes the same bytes | The same output for 36 searches |
| Cost | The same time and memory | From 3.8% less to 3.7% more instructions in 12 searches |

It found four costs, and none was in the loops as written.

- **What follows a loop asked again how the loop had ended.** A loop left early now takes the rest of its function along.
- **A function ending in an `if` or a `match` that changes a `let mut` handed the change out,** though nothing read it. This was older than loops.
- **One small step after a nested `break` was guarded by a mark.** It is now written on both paths.
- **A value kept its register for a read in a branch that could no longer be reached.** Every counting loop copied registers for it. A new value now takes that register over, which also sped up maps and JSON.

Before these, one search cost 9% more. What is left in `grep` comes from two searches that became one, from the loop that prints context, and from a mark that is asked about again after a `break`. It stays for now, because the ownership layout and LIR replace the code it would be tuned against.

## The options that were weighed

A fourth, only `for`, was left out because reading until a file ends has no list to walk. Option B was chosen, with the rewrite moved from before the checker to after it.

### Option A, loops in the language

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

### Option B, `while` rewritten into recursion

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

### Option C, library helpers

No new syntax. `std/function` gains a few functions built on closures, alongside the `map`, `fold` and `filter` it has for lists.

```text
fn sum_of_squares(n: i64) -> i64 {
  counted(1, n).fold(0, |total, i| total + i * i)
}

fn fib(n: i64) -> i64 {
  repeated(n, (0, 1), |state| (state.1, state.0 + state.1)).0
}
```

`counted(from, to)` would give the numbers in order without making a list, and `repeated(times, start, step)` would apply a step a fixed number of times. This is the smallest change, since it is library code only, and it keeps one form of repetition. It does not help a loop whose stopping point is found as it runs, and the state lives in a tuple or a record, because a closure cannot capture a `let mut` name.
