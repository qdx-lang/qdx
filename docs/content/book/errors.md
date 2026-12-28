---
title: Error handling
weight: 7
---

Soon our program will read scores from a file. Files can contain mistakes, such as a missing number or a word where a number should be. In this chapter you will learn how qdx represents missing values and errors.

## Option

`first_where` returns the first element that matches a condition. But there may be no such element, so it returns an `Option`.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  print("{}", rounds.first_where(|points| points > 6));
  print("{}", rounds.first_where(|points| points > 100))
}
```

```output
Some(value: 7)
None()
```

`Option` is a union with two cases, `Some` with a value and `None` without one. You have to handle both before you can use the value, for example with `match`.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  match rounds.first_where(|points| points > 100) {
    Some(points) => print("wow, {points}"),
    None() => print("nobody did it")
  }
}
```

```output
nobody did it
```

If you just need a default value, use `unwrap_or`.

```qdx
fn main() -> i64 {
  let rounds = [7, 20, 5].to_vec();
  let points = rounds.first_where(|points| points > 100).copied().unwrap_or(0);
  print("{points}")
}
```

```output
0
```

Many languages have a `null` value that any variable can contain, and forgetting to check for it is a common cause of crashes. qdx has no `null`. If a value can be missing, its type is an `Option`, and the compiler makes sure that you check.

## Result

When something can fail and you want to know why, the type is `Result`. It has two cases, `Ok` with the value and `Err` with the error. `parse` converts a string to a number and returns a `Result`.

```qdx
fn main() -> i64 {
  report("12");
  report("twelve")
}

fn report(text: string) -> i64 {
  let points: Result[i64, ParseError] = text.parse();
  match points {
    Ok(value) => print("{value} points"),
    Err(error) => print("{text} is no number, {}", error.show())
  }
}
```

```output
12 points
twelve is no number, InvalidDigit(at: 0)
```

`parse` works for several number types, so `points` needs a type annotation. The error type is `ParseError`, and `InvalidDigit(at: 0)` means that the first character is not a digit.

## Defining your own errors

Now we can write the function that reads one line of the score file. A line such as `mira 12` should become a `Score`. There are two possible errors, so we define a union for them.

```qdx
fn main() -> i64 {
  print("{}", "mira 12".read_score().show());
  print("{}", "mira".read_score().show());
  print("{}", "mira twelve".read_score().show())
}

#[derive(Equal, Show, Report)]
record Score { player: string, points: i64 }

#[derive(Equal, Show, Report)]
union LineError {
  NoPoints(line: string),
  BadPoints(error: ParseError)
}

fn read_score(self: string) -> Result[Score, LineError] {
  match self.index_of(" ", 0) {
    None() => Err(error: NoPoints(line: self)),
    Some(at) => {
      let points = self.slice(at + 1, self.len()).parse()?;
      Ok(value: Score(player: self.slice(0, at), points: points))
    }
  }
}
test a_line_is_a_name_and_points {
  "mira 12".read_score() == Ok(value: Score(player: "mira", points: 12))
}
test a_line_needs_points {
  "mira".read_score() == Err(error: NoPoints(line: "mira"))
}
```

```output
Ok(value: Score(player: "mira", points: 12))
Err(error: NoPoints(line: "mira"))
Err(error: BadPoints(error: InvalidDigit(at: 0)))
```

`index_of` returns the position of the space as an `Option`. `slice` returns the part of the string between two positions.

## The ? operator

The `?` after `parse()` is short for a `match`. If the result is `Ok`, the expression evaluates to the value inside. If it is `Err`, the function returns the error immediately.

`?` can also convert the error. `parse` returns a `ParseError`, but `read_score` returns a `LineError`. `LineError` has exactly one case that contains a `ParseError`, so `?` wraps the error in that case.

With `?`, functions with several steps that can fail stay easy to read.

```qdx
fn main() -> i64 {
  print("{}", add_texts("12", "5").show());
  print("{}", add_texts("12", "five").show())
}

fn add_texts(first: string, second: string) -> Result[i64, ParseError] {
  let a: i64 = first.parse()?;
  let b: i64 = second.parse()?;
  Ok(value: a + b)
}
```

```output
Ok(value: 17)
Err(error: InvalidDigit(at: 0))
```

`?` works with `Option` as well, in functions that return an `Option`. You can convert an `Option` to a `Result` with `ok_or`. For example, `read_score` could start with `let at = self.index_of(" ", 0).ok_or(NoPoints(line: self))?;` instead of a `match`.

## Errors in main

`main` can return a `Result` too. If it returns an `Err`, the error is printed and the exit status is 1.

```qdx
fn main() -> Result[i64, ParseError] {
  let points: i64 = "twelve".parse()?;
  print("{points}");
  Ok(value: 0)
}
```

```stops
error: InvalidDigit(at: 0)
```

## panic

Some errors are bugs in the program. An index that is out of range is one example. There is no sensible way to handle them, so the program should stop. You can do that with `panic`.

```qdx
fn main() -> i64 {
  print("{}", round_points(4, 9))
}

fn round_points(first: i64, second: i64) -> i64 {
  if first > 6 or second > 6 { panic("a die has only six sides") };
  if first == second { (first + second) * 2 } else { first + second }
}
test a_die_has_six_sides stops "a die has only six sides" { round_points(4, 9) }
test a_double_counts_twice { round_points(3, 3) == 12 }
```

```stops
a die has only six sides
```

The first test checks that the function stops with this message. You write it with `stops` and the expected message.

Use `Result` for problems that can happen in a correct program, such as a missing file or invalid input. Use `panic` for situations that should be impossible.

## Summary

- `Option` is for values that may be missing, and `Result` is for operations that can fail.
- `match` handles both cases, `unwrap_or` provides a default, and `?` returns the error to the caller.
- `panic` stops the program because of a bug.

## Exercises

1. Change `average` from chapter 4 so that it returns an `Option[i64]`. An empty `Vec` should return `None()`.
2. Add a case for negative points to `LineError` and use it in `read_score`. Write a test first.
3. Simplify `read_score` with `ok_or`. Do the tests still pass?

{{< answer "Answer to exercises 2 and 3" >}}
```qdx
fn main() -> i64 {
  print("{}", "mira -5".read_score().show())
}

#[derive(Equal, Show, Report)]
record Score { player: string, points: i64 }

#[derive(Equal, Show, Report)]
union LineError {
  NoPoints(line: string),
  BadPoints(error: ParseError),
  NegativePoints(line: string)
}

fn read_score(self: string) -> Result[Score, LineError] {
  let at = self.index_of(" ", 0).ok_or(NoPoints(line: self))?;
  let points: i64 = self.slice(at + 1, self.len()).parse()?;
  if points < 0 { Err(error: NegativePoints(line: self)) }
  else { Ok(value: Score(player: self.slice(0, at), points: points)) }
}
test points_are_never_negative {
  "mira -5".read_score() == Err(error: NegativePoints(line: "mira -5"))
}
```

```output
Err(error: NegativePoints(line: "mira -5"))
```
{{< /answer >}}
