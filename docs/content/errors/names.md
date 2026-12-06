---
title: Names
weight: 2
---

## is already ...

```qdx
record point { x: i64 }

fn point(x: i64) -> i64 { x }

fn main() -> i64 { 0 }
```

```error
3:1: error: 'point' is already a record
```

Every top-level name is declared once in its directory, and no directory can take a built-in name. A function that takes `self` holds its name only for its `self` type, so a second one for another type is fine, while a plain declaration of that name ends the message `a function that takes self`. The ending of the message names the kind of declaration that already holds the name, such as a record, a union case or a built-in function, and then gives where that declaration is, unless the name is built in. In a file `main.qdx`, the message above therefore ends `, declared at main.qdx:1:1`. A name that a world declaration makes ends with the world, as in `'w_new' is already a function of world 'w'`, and the place is the world's declaration. Rename one of them. A directory can still reuse `core`'s names, as [modules]({{< relref "/language/modules#modules" >}}) explains.

## field ... is declared more than once

```qdx
record point { x: i64, x: i64 }

fn main() -> i64 { 0 }
```

```error
field 'x' of 'point' is declared more than once
```

Give each field of a record or union case its own name.

## parameter ... is declared more than once

```qdx
fn add(a: i64, a: i64) -> i64 { a }

fn main() -> i64 { add(1, 2) }
```

```error
parameter 'a' of 'add' is declared more than once
```

## unknown name

```qdx
fn main() -> i64 { 1 + y }
```

```error
unknown name 'y'
```

No `let`, parameter or `match` pattern has introduced that name at this point. A name from a `let` exists only until the end of its block.

## unknown function

```qdx
fn main() -> i64 { nowhere(1) }
```

```error
unknown function 'nowhere'
```

Nothing with that name is declared in the file's own directory, `pub` in `core`, or `pub` in the root of `std`. A name from another directory needs its address, as in `step@engine/physics`. When exactly one directory the program already uses has a `pub` name like it, including a name its world declaration makes, the message ends with `Did you mean step@engine/physics?`.

## unknown record or union case

```qdx
fn main() -> i64 {
  let n = nothing(value: 1);
  0
}
```

```error
unknown record or union case 'nothing'
```

A value is being made with named fields, but no record or union case has that name.

## no 'main' function

```qdx
fn helper() -> i64 { 1 }
```

```error
no 'main' function, expected fn main() -> i64
```

This message has no position. Declare `main` in the program's directory or file.

## 'main' must take no parameters and return i64 or result[i64, E]

```qdx
fn main(n: i64) -> i64 { n }
```

```error
'main' must take no parameters and return i64 or result[i64, E]
```

Read command-line arguments with `arg_count()` and `arg(index)`. Returning `result[i64, E]` requires `E` to implement `shown` (or be `never`).

## 'main' error type '...' cannot be shown

```qdx
fn main() -> result[i64, entity] { ok(value: 0) }
```

```error
'main' error type 'entity' cannot be shown
```

When `main` returns `result[i64, E]` and returns `err(error)`, the program prints `error: ` followed by `error.show()`, so `E` must implement `shown` (such as a union deriving `shown`) or be `never`.
