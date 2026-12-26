---
title: Constants
weight: 10
---

Messages about constants, statics and files put into the program.

## a constant writes its type

```qdx
const page = 4096

fn main() -> i64 { page }
```

```error
a constant writes its type, as in const page: i64 = 4096
```

Everything declared at the top level writes its type. Write it after the name.

## cannot assign to constant ...

```qdx
const page: i64 = 4096

fn main() -> i64 {
  page = 2;
  page
}
```

```error
cannot assign to constant 'page', since a constant never changes
```

Copy it into a `let mut` and change the copy, as in `let mut size = page;`. The constant keeps its value. A static gives the same message with its own name.

## 'static mut' is not built yet

```qdx
static mut calls: i64 = 0

fn main() -> i64 { calls }
```

```error
'static mut' is not built yet, so a static holds a value that never changes
```

Use an [`ambient mut`]({{< relref "/reference/language/ambients" >}}) or a parameter for a value that changes.

## a constant has no place in the executable

```qdx
#[keep]
const page: i64 = 4096

fn main() -> i64 { page }
```

```error
a constant has no place in the executable, so '#[keep]' goes on a static
```

A [static]({{< relref "/reference/language/functions#statics" >}}) has a place, and `#[keep]` is the only note it takes. Any other says `a static takes no note but '#[keep]'`.

## static ... exists only in the compiler

```qdx
static one: Code[i64] = code { 1 }

fn main() -> i64 { $one }
```

```error
static 'one' has the type 'Code[i64]', which exists only in the compiler, so it cannot be in the executable
```

Make it a constant, which can hold code for use inside a `$`.

## constant ... is worked out in the compiler but calls ...

```qdx
const size: i64 = width()

fn width() -> i64 { 4 }

fn main() -> i64 { size }
```

```error
constant 'size' is worked out in the compiler but calls 'width', which is not a 'const fn'
```

Only a [`const fn`]({{< relref "/reference/language/macros" >}}) can run in the compiler. Write `const` before `fn` if the function allows it.

## constant ... is defined in terms of itself

```qdx
const a: i64 = b + 1

const b: i64 = a

fn main() -> i64 { a }
```

```error
constant 'a' is defined in terms of itself
```

Follow the names from the constant in the message. One of them must be a value that does not lead back to it.

## constant ... cannot be worked out

```qdx
const parts: i64 = 0

const share: i64 = 100 / parts

fn main() -> i64 { share }
```

```error
division by zero, so constant 'share' cannot be worked out
```

What would stop the program stops the compiler. The first part of the message says why, and the place is where it happened, which may be inside a function the constant calls.

- `'i64' is shifted by 0 to 63, but this count is ...` is a shift by a written count that is [too large or below 0]({{< relref "/reference/errors/source" >}}).
- `this has no result for the values it is given` is a float divided by zero, a result too large for its type, or an index outside a `Vec`.
- Any other text is the message of a `panic`.

`+`, `-` and `*` on integers wrap in a constant as they do in a function. Use `checked_add` and its kind with `unwrap` for a constant that must not wrap.

## cannot embed ...

```qdx
const greeting: string = embed("greeting.txt")

fn main() -> i64 { greeting.len() }
```

```error
cannot embed 'greeting.txt': no such file
```

The path starts at the root of the project, wherever the `embed` is written. A path that names a directory says `it is a directory` instead.

## an embed path starts at the root of the project

```qdx
const settings: string = embed("../settings.txt")

fn main() -> i64 { settings.len() }
```

```error
an embed path starts at the root of the project, with no '/' before it and no '..', but this one is '../settings.txt'
```

Move the file into the project and write its path from the root.

## the path given to 'embed' must be string

```qdx
const page: string = embed(4096)

fn main() -> i64 { page.len() }
```

```error
the path given to 'embed' must be string but is i64
```

## 'embed' runs only in the compiler

```qdx
fn main() -> i64 { embed("greeting.txt").len() }
```

```error
'embed' runs only in the compiler, so it is called in a constant, a 'const fn' or a '$'
```

A file is read once, when the program is compiled. Name its contents with a `const`.
