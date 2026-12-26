---
title: Tests
weight: 6
---

So far we have checked our programs by running them and looking at the output. In this chapter you will write tests, so that the computer does the checking.

## Writing a test

Tests are written directly below the function they test.

```qdx
fn main() -> i64 {
  print("{}", round_points(4, 3))
}

fn round_points(first: i64, second: i64) -> i64 {
  let sum = first + second;
  if first == second { sum * 2 } else { sum }
}
test a_double_counts_twice { round_points(5, 5) == 20 }
test other_rolls_count_once { round_points(4, 3) == 7 }
```

```output
7
```

A test has a name and an expression that must be `true`. Choose a name that describes the expected behaviour.

Save the program as `dice.qdx` and run the tests with `qdx test`.

```sh
bootstrap/qdx test dice.qdx
```

```text
2 passed
```

Tests are not included in the executable, so they don't make your program larger or slower.

## Failing tests

To see a failing test, change `sum * 2` to `sum * 3` and run the tests again.

```text
FAIL dice.qdx:9:1 round_points a_double_counts_twice
  claim: round_points(5, 5) == 20
  left: 30
  right: 20
1 failed, 1 passed
```

The report shows the function, the test, the expression, and the values of both sides.

## One rule per test

Each test should check one rule. You can combine conditions with `and`, but not with `or`, because a failure wouldn't tell you which condition was wrong.

```qdx
fn main() -> i64 { round_points(4, 3) }

fn round_points(first: i64, second: i64) -> i64 {
  let sum = first + second;
  if first == second { sum * 2 } else { sum }
}
test counts { round_points(5, 5) == 20 or round_points(4, 3) == 7 }
```

```error
7:40: error: 'or' cannot join the parts of a claim. Write one test for each case
```

A test also has to call the function above it. That way tests stay next to the code they belong to.

## Tests and comments

qdx has no comments. This surprises most people at first. The idea is that comments often become outdated, because nothing checks them. Names and tests take their place. The name `a_double_counts_twice` explains the rule, and the test guarantees that the code still follows it.

## Testing records

To compare records in a test, derive `Equal`. Tests also need `Report`, which prints the values if the test fails.

```qdx
fn main() -> i64 {
  let score = Score(player: "mira", points: 12).plus(5);
  print("{}", score.show())
}

#[derive(Equal, Show, Report)]
record Score { player: string, points: i64 }

fn plus(self: Score, points: i64) -> Score {
  Score(player: self.player, points: self.points + points)
}
test plus_adds_points_and_keeps_the_player {
  Score(player: "mira", points: 12).plus(5) == Score(player: "mira", points: 17)
}
```

```output
Score(player: "mira", points: 17)
```

## What tests can't do

Tests can't print, read files or access the network. Their result depends only on your code, so a test never fails because of the computer it runs on.

For this reason it helps to separate calculations from input and output. Put the calculations into small functions that you can test, and keep reading and printing in `main`. We will do that in chapter 8.

## Summary

- A `test` follows the function it tests and contains one expression that must be `true`.
- `qdx test` runs the tests and shows the values if one fails.
- Good test names document what your code does.

## Exercises

1. Write tests for the `average` function from chapter 4. Which cases should you cover?
2. Write a function `initial` that returns the first letter of a name in uppercase. Write the tests before the function.
3. Introduce a bug in one of your tested functions. Do the tests find it? If not, add one that does.

{{< answer "Answer to exercise 2" >}}
```qdx
fn main() -> i64 {
  print("{}", "mira".initial())
}

fn initial(self: string) -> string {
  if self.len() == 0 { "" } else { self.slice(0, 1).ascii_upper() }
}
test the_initial_is_the_first_letter_in_upper_case { "mira".initial() == "M" }
test an_empty_name_has_no_initial { "".initial() == "" }
```

```output
M
```
{{< /answer >}}
