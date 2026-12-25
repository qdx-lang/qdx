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

`break` and `continue` belong to the nearest `while` around them. To end a function early, give its value from a branch of an `if`, or use `?`.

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

## the block of 'while' must be ()

The last line of the block has no use, so it ends with a semicolon.
