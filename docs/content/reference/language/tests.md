---
title: Tests
weight: 9
---

A function's tests come right after its body. Each states one rule the function keeps, as a name, and checks it with one claim.

```qdx
fn round_score(first_die: i64, second_die: i64) -> i64 {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}
test a_double_scores_twice_the_sum { round_score(6, 6) == 24 }
test any_other_roll_scores_the_sum { round_score(2, 5) == 7 }

fn main() -> i64 { print("{}", round_score(1, 2)) }
```

```output
3
```

- **Where:** a test can stand only after a function's body, or after another test of the same function. That function is its subject. Since qdx has no comments, a function's tests are also its documentation, and moving or deleting a function takes its tests with it.
- **Name:** a test's name shares the directory's names with its functions, so it must be unique there. Name it after the rule, as above. A test cannot be called.
- **Body:** a block of `let`s, then the claim, which is the block's value and must be a `bool`.
- **The claim** is made of comparisons, calls, names and fields joined with `and`, with no parentheses around any group of them. A name or a field must be a `bool`, and it or a call may follow `not`. It cannot contain `or`, `if` or `match`, so write one test for each case and put any other work in a `let` or a function. `expect` cannot be used in a test.
- **The subject:** the body must call its subject, and the claim must use that call's result, directly or through `let`s. A test that checks only the library or the language is refused.
- **Capabilities:** a test is given no [capability]({{< relref "/reference/language/ambients" >}}), so one that reaches `print`, a file, another program, `arg` or `arg_count` is refused, and its result never depends on the command line.

A test can also follow a function of an `impl`, or a default body of a `trait`.

```qdx
trait Sized {
  fn size(self) -> i64 { 1 }
  test size_is_one_by_default { Dot().size() == 1 }
}

#[derive(Sized)]
record Dot {}

record Line { length: i64 }

impl Sized for Line {
  fn size(self: Line) -> i64 { self.length }
  test size_of_a_line_is_its_length { Line(length: 4).size() == 4 }
}

fn main() -> i64 { print("{}", Line(length: 4).size()) }
```

```output
4
```

Such a test calls the function on a type that uses the body it follows. The first test above needs a type that takes the default body, and the second needs a `Line`. Only then does a mistake in that body make the test fail. A function of a `trait` without a body has no tests there, since each `impl` writes its own.

A test that checks that its subject stops the program writes `stops` and the message, the text after `error:` in what the program writes:

```text
fn checked_score(points: i64) -> i64 { if points < 0 { panic("negative score") } else { points } }
test negative_scores_stop stops "negative score" { checked_score(-1) }
```

Tests are checked every time a program is compiled, and never run as part of it. An executable holds only `main` and what it reaches. [`qdx test`]({{< relref "/reference/commands#run-the-tests" >}}) runs them, each in its own process, and reports a failing claim with the values it compared.

`test` and `stops` are contextual words rather than reserved keywords, so they mean this only in these places.
