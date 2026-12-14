---
title: Constants
weight: 9
---

## constant ... must be made of literals, other constants and operators

```qdx
const size = width()

fn width() -> i64 { 4 }

fn main() -> i64 { size }
```

```error
constant 'size' must be made of literals, other constants and operators
```

The compiler works out a constant without running the program, so it cannot call a function, build a record, or use `if` or `match`. Make it a function instead: `fn size() -> i64 { width() }`.

## constant ... is defined in terms of itself

```qdx
const a = b + 1

const b = a

fn main() -> i64 { a }
```

```error
constant 'a' is defined in terms of itself
```

Follow the names from the constant in the message. One of them must be a value that does not lead back to it.

## constant ... divides by zero

```qdx
const parts = 0

const share = 100 / parts

fn main() -> i64 { share }
```

```error
constant 'share' divides by zero
```

`%` by zero gives the same message, and so does a float constant divided by `0.0`.

## constant ... is too large for ...

```qdx
const big = 1e300 * 1e300

fn main() -> i64 { if big > 1.0 { 0 } else { 1 } }
```

```error
constant 'big' is too large for f64
```

A float constant must fit `f64`, and any type it is used as. One that fits `f64` and not `f32` is refused where it is used as an `f32`.

## constant ... shifts by a negative count

```qdx
const step = 0 - 1

const moved = 1 << step

fn main() -> i64 { moved }
```

```error
constant 'moved' shifts by a negative count
```

`<<`, `>>` and `>>>` take a count of 0 or more. Constants are computed with arbitrary precision. `<<` computes exact results up to a shift count of 4096 and stops with `constant '...' shifts by too large a count` above that (for a non-zero left side). `>>` gives 0 or -1 once the count reaches the number's own bit length, and `>>>` on a negative constant stops with `constant '...' cannot use '>>>' on a negative number, because a constant has no width`.

## cannot embed ...

```qdx
const greeting = embed("greeting.txt")

fn main() -> i64 { greeting.len() }
```

```error
cannot embed 'greeting.txt': no such file
```

The path is relative to the directory of the file that holds the constant, not to where the compiler runs. A path that names a directory says `it is a directory` instead.

## embed path must stay inside the directory of its file

```qdx
const settings = embed("../settings.txt")

fn main() -> i64 { settings.len() }
```

```error
embed path must stay inside the directory of its file, but is '../settings.txt'
```

A path may not start with `/` or contain `..`. Move the file next to the source, or below it.

## embed takes one string path

```qdx
const page = embed(4096)

fn main() -> i64 { page.len() }
```

```error
embed takes one constant string path made of literals and constants
```

## embed can only be used in a constant

```qdx
fn main() -> i64 { embed("greeting.txt").len() }
```

```error
embed can only be used in a constant
```

A file is read once, when the program is compiled. Name its contents with a `const`.
