---
title: Values and functions
weight: 2
---

In our game a player rolls two dice and scores their sum. To calculate that, you need variables, numbers, text and functions, which are the topics of this chapter.

## Variables

`let` defines a variable.

```qdx
fn main() -> i64 {
  let first = 4;
  let second = 3;
  let points = first + second;
  print("you rolled {first} and {second}");
  print("that is {points} points")
}
```

```output
you rolled 4 and 3
that is 7 points
```

`print` replaces `{first}` with the value of `first`. An empty `{}` is replaced with the next argument, so `print("{} points", first + second)` works as well.

Variables can't be reassigned by default.

```qdx
fn main() -> i64 {
  let points = 7;
  points = 9;
  print("{points}")
}
```

```error
3:3: error: cannot assign to immutable binding 'points'. Declare it with 'let mut'
```

If a variable has to change, declare it with `let mut`.

```qdx
fn main() -> i64 {
  let mut points = 7;
  points = points + 2;
  print("{points}")
}
```

```output
9
```

Most variables never change, so you will use plain `let` most of the time. It also helps when you read code later, because you can see at once which variables change and which don't.

## Numbers

Integers have the type `i64`. The arithmetic operators are the usual ones.

```qdx
fn main() -> i64 {
  print("{} {} {}", 7 + 2, 7 - 2, 7 * 2);
  print("{} rest {}", 7 / 2, 7 % 2);
  print("{}", 7.0 / 2.0)
}
```

```output
9 5 14
3 rest 1
3.5
```

Dividing two integers rounds toward zero, and `%` is the remainder. `7.0` is a floating-point number of type `f64`. You can't mix the two types in one expression, so `7 / 2.0` is a compile error.

## Strings

Text has the type `string`. The `++` operator joins two strings.

```qdx
fn main() -> i64 {
  let name = "mira";
  let greeting = "hello, " ++ name;
  print("{greeting}");
  print("{} has {} letters", name, name.len());
  print("{}", name.ascii_upper())
}
```

```output
hello, mira
mira has 4 letters
MIRA
```

`name.len()` calls the function `len` on `name`. There are many such functions for strings, and the [library reference]({{< relref "/reference/library/text" >}}) lists them all.

`+` works only on numbers, and nothing is converted to a string automatically. Use `to_text` to convert a number, or `format`, which works like `print` but returns the string.

```qdx
fn main() -> i64 {
  let points = 7;
  let short = "points " ++ points.to_text();
  let long = format("mira has {points} points");
  print("{short}");
  print("{long}")
}
```

```output
points 7
mira has 7 points
```

## Functions

Let's move the rule for scoring into a function of its own.

```qdx
fn main() -> i64 {
  print("{}", round_points(4, 3));
  print("{}", round_points(6, 5))
}

fn round_points(first: i64, second: i64) -> i64 {
  first + second
}
```

```output
7
11
```

`round_points` has two parameters, both of type `i64`, and returns an `i64`. As in `main`, the last line is the return value. You can define functions in any order, so `main` can call a function that is defined further down.

The types of parameters and return values are always written out. For variables the compiler works out the type from the value, so you can usually leave it out.

A common mistake is to put a `;` after the last line.

```qdx
fn main() -> i64 {
  print("{}", round_points(4, 3))
}

fn round_points(first: i64, second: i64) -> i64 {
  first + second;
}
```

```error
7:1: error: result of 'round_points' must be i64 but is ()
```

With the `;`, the function calculates the sum and then discards it. It returns `()` instead, which is the type for "no value". Remove the `;` to fix it.

## Calling functions with a dot

If the first parameter of a function is called `self`, you call the function with a dot. That is how `name.len()` works, and you can write such functions yourself.

```qdx
fn main() -> i64 {
  let name = "mira";
  print("{}", name.shout().shout())
}

fn shout(self: string) -> string {
  self ++ "!"
}
```

```output
mira!!
```

Calls like these can be chained and read from left to right. A function with `self` can only be called with a dot, and a function without it can't.

## Summary

- `let` defines a variable, and `let mut` one that can change.
- `i64` is the type of integers and `string` the type of text. There are no automatic conversions between them.
- Functions declare the types of their parameters and their return value. The last line, without a `;`, is what they return.

## Exercises

1. Write a function `average(first, second)` for two integers. What does it return for 4 and 3?
2. Write a function `greet`, so that `"mira".greet()` returns `hello, mira`.
3. Print a title and underline it with dashes, using exactly as many dashes as the title has letters. `"-".repeat(5)` returns `-----`.

{{< answer "Answer to exercise 3" >}}
```qdx
fn main() -> i64 {
  let title = "round 1";
  print("{title}");
  print("{}", "-".repeat(title.len()))
}
```

```output
round 1
-------
```
{{< /answer >}}
