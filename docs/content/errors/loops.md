---
title: Loops
weight: 15
---

## has no loop to leave

```qdx
fn main() -> i64 {
  if true { break; }
  0
}
```

```error
'break' has no loop to leave
```

`break` and `continue` belong to the nearest `for` or `while` around them. To end a function early, give its value from a branch of an `if`, or use `?`.

## cannot leave a loop from inside a closure

A closure is a function of its own, so a `break` in it has no loop to leave, even when the closure is written inside one. Let the closure give a value and test that value in the loop.

## cannot leave a loop from inside a value

```qdx
fn main() -> i64 {
  let mut i = 0;
  while i < 3 {
    let step = { if i == 1 { break; } 2 };
    i = i + step;
  }
  i
}
```

```error
'break' cannot leave a loop from inside a value, so work the value out before it
```

Write the test as a statement before the `let`, as in `if i == 1 { break; } let step = 2;`.

## nothing after 'break' in this block would run

`break;` and `continue;` end their block. Move what follows before them, or into the other branch of the `if`.

## is a statement of its own and gives no value

`let x = break;` and `f(break)` are refused. Assign what the loop found to a `let mut` and then write `break;`.

## the condition of 'while' must be bool

A number is not a condition. Compare it, as in `while left != 0`.

## 'for' goes through a Vec, a List or a range

```qdx
fn main() -> i64 {
  for letter in "abc" { print("{}", letter); }
  0
}
```

```error
'for' goes through a Vec, a List or a range, but this is string
```

Give it a list, as in `for letter in text.to_bytes().to_vec()`, or a range, as in `for i in 0..count`.

## a range is written only after 'in'

`let r = 0..3;` is refused, since a range is not a value. Keep its two ends instead.

## the start of a range must be an integer type

A range counts by one, so its ends are integers. The end must have the type of the start.

## cannot change while a loop goes through it

```qdx
fn main() -> i64 {
  let mut left = [1, 2, 3].to_vec();
  for item in left { left = left.push(item); }
  0
}
```

```error
'left' cannot change while a loop goes through it
```

The loop walks the list as it was before the first round. Collect the changes in another `let mut`, or use a `while` with an index.

## the block of 'while' must be ()

The last line of the block has no use, so it ends with a semicolon.
