---
title: Names
weight: 2
---

Messages about names that are missing, declared twice or written in the wrong form, and about `main`.

## is already ...

```qdx
record Point { x: i64 }

union Point { Left(), Right() }

fn main() -> i64 { 0 }
```

```error
3:1: error: 'Point' is already a record
```

Every top-level name is declared once in its directory, and no directory can take a built-in name. A function that takes `self` holds its name only for its `self` type, so a second one for another type is fine, while a plain declaration of that name ends the message `a function that takes self`. The ending of the message names the kind of declaration that already holds the name, such as a record, a union case or a built-in function, and then gives where that declaration is, unless the name is built in. In a file `main.qdx`, the message above therefore ends `, declared at main.qdx:1:1`. Rename one of them. A directory can still reuse the prelude's names, as [modules]({{< relref "/reference/language/modules#modules" >}}) explains.

## ... is the name of ..., so it starts with a capital letter

```qdx
record user { name: string }

fn main() -> i64 { 0 }
```

```error
'user' is the name of a record, so it starts with a capital letter
```

Records, unions, their cases, traits and type parameters start with a capital letter, and everything else starts with a small one. The message ends in `so it starts with a small letter` for a function, a constant, a field or another name of a value. See [names]({{< relref "/reference/language/programs#names" >}}).

## ... is the name of a case, so write it with parentheses

```qdx
union Light { Red(), Green() }

fn main() -> i64 {
  match Red() {
    Red => 1,
    Green() => 2
  }
}
```

```error
'Red' is the name of a case, so write it with parentheses, as in Red()
```

## field ... is declared more than once

```qdx
record Point { x: i64, x: i64 }

fn main() -> i64 { 0 }
```

```error
field 'x' of 'Point' is declared more than once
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

Nothing with that name is declared in the file's own directory, and it is not in the prelude. A name from another directory needs its address, as in `step@engine/physics`. When exactly one directory the program already uses has a `pub` name like it, the message ends with `Did you mean step@engine/physics?`.

## unknown record or union case

```qdx
fn main() -> i64 {
  let n = Nothing(value: 1);
  0
}
```

```error
unknown record or union case 'Nothing'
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

## 'main' must take no parameters and return i64 or Result[i64, E]

```qdx
fn main(n: i64) -> i64 { n }
```

```error
'main' must take no parameters and return i64 or Result[i64, E]
```

Read command-line arguments with `arg_count()` and `arg(index)`. Returning `Result[i64, E]` requires `E` to implement `Show` (or be `never`).

## 'main' error type '...' cannot be shown

```qdx
pub opaque record Secret { value: i64 }

fn main() -> Result[i64, Secret] { Ok(value: 0) }
```

```error
'main' error type 'Secret' cannot be shown: it has no impl of 'Show'
```

When `main` returns `Result[i64, E]` and returns `Err(error)`, the program prints `error: ` followed by `error.show()`, so `E` must have `Show`, as a union with `#[derive(Show)]` does, or be `never`.
