---
title: Loops
weight: 5
---

Each message has a program that causes it on the left, and the same program put right beside it. [Loops]({{< relref "/reference/language/loops" >}}) has the rules.

## has no loop to leave

{{< beside >}}
```qdx
fn main() -> i64 {
  if true { break; }
  0
}
```

```error
'break' has no loop to leave
```

```fixed
fn main() -> i64 {
  if true { 0 } else { 1 }
}
```

```status
0
```
{{< /beside >}}

`break` and `continue` belong to the `for` or `while` around them. A function ends early by giving its value from a branch.

## cannot leave a loop from inside a closure

{{< beside >}}
```qdx
fn main() -> i64 {
  for top in 1..4 {
    [1, 2, 3].fold(0, |sum, n| {
      if n > top { break; }
      sum + n
    });
  }
  0
}
```

```error
'break' cannot leave a loop from inside a closure
```

```fixed
fn main() -> i64 {
  let mut found = 0;
  for top in 1..4 {
    let over = [1, 2, 3].any(|n| n > top);
    if over { continue; }
    found = top;
    break;
  }
  found
}
```

```status
3
```
{{< /beside >}}

A closure is a function of its own. Let it give a value, and test that value in the loop.

## cannot leave a loop from inside a value

{{< beside >}}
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

```fixed
fn main() -> i64 {
  let mut i = 0;
  while i < 3 {
    if i == 1 { break; }
    let step = 2;
    i = i + step;
  }
  i
}
```

```status
4
```
{{< /beside >}}

Write the test as a statement before the `let`.

## nothing after 'break' in this block would run

{{< beside >}}
```qdx
fn main() -> i64 {
  let mut count = 0;
  while true {
    break;
    count = count + 1;
  }
  count
}
```

```error
nothing after 'break' in this block would run
```

```fixed
fn main() -> i64 {
  let mut count = 0;
  while true {
    count = count + 1;
    break;
  }
  count
}
```

```status
1
```
{{< /beside >}}

`break` and `continue` end their block. What follows goes before them.

## is a statement of its own and gives no value

{{< beside >}}
```qdx
fn main() -> i64 {
  while true { let x = break; }
  0
}
```

```error
'break' is a statement of its own and gives no value
```

```fixed
fn main() -> i64 {
  let mut x = 0;
  while true { x = 7; break; }
  x
}
```

```status
7
```
{{< /beside >}}

Assign what the loop found to a `let mut`, and then write `break;`.

## the condition of 'while' must be bool

{{< beside >}}
```qdx
fn main() -> i64 {
  let mut left = 3;
  while left { left = left - 1; }
  left
}
```

```error
the condition of 'while' must be bool but is i64
```

```fixed
fn main() -> i64 {
  let mut left = 3;
  while left != 0 { left = left - 1; }
  left
}
```

```status
0
```
{{< /beside >}}

A number is not a condition, so compare it.

## 'for' goes through a Vec, a slice, a List or a range

{{< beside >}}
```qdx
fn main() -> i64 {
  for letter in "abc" {
    print("{}", letter);
  }
  0
}
```

```error
'for' goes through a Vec, a slice, a List, a range or an Iterator, but this is string
```

```fixed
fn main() -> i64 {
  for letter in "abc".chars() {
    print("{}", letter);
  }
  0
}
```

```output
a
b
c
```
{{< /beside >}}

A text is walked through its characters.

## a range is written only after 'in'

{{< beside >}}
```qdx
fn main() -> i64 {
  let r = 0..3;
  0
}
```

```error
a range is written only after 'in'
```

```fixed
fn main() -> i64 {
  let end = 3;
  let mut sum = 0;
  for i in 0..end { sum = sum + i; }
  sum
}
```

```status
3
```
{{< /beside >}}

A range is not a value, so keep its two ends.

## the start of a range must be an integer type

{{< beside >}}
```qdx
fn main() -> i64 {
  for x in 0.0..3.0 { print("{}", x); }
  0
}
```

```error
the start of a range must be an integer type but is a float
```

```fixed
fn main() -> i64 {
  for i in 0..3 { print("{}", f64(i)); }
  0
}
```

```output
0.0
1.0
2.0
```
{{< /beside >}}

A range counts by one, so its ends are whole numbers of the same type.

## cannot change while a loop goes through it

{{< beside >}}
```qdx
fn main() -> i64 {
  let mut left = [1, 2, 3].to_vec();
  for item in left {
    left = left.push(item);
  }
  0
}
```

```error
'left' cannot change while a loop goes through it
```

```fixed
fn main() -> i64 {
  let left = [1, 2, 3].to_vec();
  let mut twice = left;
  for item in left {
    twice = twice.push(item);
  }
  twice.len()
}
```

```status
6
```
{{< /beside >}}

The loop walks the list as it was before the first round. Collect the changes under another name.

## the block of 'while' must be ()

{{< beside >}}
```qdx
fn main() -> i64 {
  let mut left = 3;
  while left > 0 { left = left - 1; left }
  0
}
```

```error
the block of 'while' must be () but is i64
```

```fixed
fn main() -> i64 {
  let mut left = 3;
  while left > 0 { left = left - 1; }
  left
}
```

```status
0
```
{{< /beside >}}

The value of the last line has no use, so leave it out or end it with a semicolon.
