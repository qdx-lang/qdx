---
title: Closures, tuples, notes, ?, refuse and SIMD
weight: 12
---

## closure needs an expected function type

```qdx
fn main() -> i64 {
  let f = |x| x + 1;
  f(1)
}
```

```error
closure needs an expected function type, as in 'let f: fn(i64) -> i64 = |x| x + 1'
```

Give the `let` a function type, such as `let f: fn(i64) -> i64 = |x| x + 1;`, or pass the closure directly to a function parameter whose type is known. Calling a non-function value says `cannot call a value of type '...'`, and calling a function value with the wrong number of arguments says `function of type '...' takes ... argument(s) but was given ...`.

## this closure needs ... to have ..., but ... does not say so

```qdx
fn run(f: fn[T: Show](T) -> string) -> string { f(1) }

fn main() -> i64 { run(fn[F: Hash]|x| "").len() }
```

```error
this closure needs 'F' to have 'Hash', but 'fn[T: Show](T) -> string' does not say so
```

A closure with [type parameters of its own]({{< relref "/language/functions#functions-that-work-for-every-type" >}}) can use only traits that the expected type gives. Ask for one of those, or add the trait to the type.

The number of type parameters has to match as well (`this closure has 2 type parameter(s), but 'fn[T: Show](T) -> string' has 1`), and a function type without any takes a closure without any (`this closure has type parameters, but 'fn(i64) -> i64' has none`). A name in use around the closure is refused (`'F' is already a type parameter here, so the closure needs another name for its own`), and so is `explicit` (`a type parameter of a closure cannot be 'explicit', since a closure is never called by name`). A closure given to `fold_fields` or a form like it takes none (`a closure given to 'fold_fields' has no type parameters of its own`).

## ... is a type parameter of this closure, so a value of that type cannot leave it

```qdx
fn apply[R](f: fn[T](T) -> R) -> i64 {
  f(1);
  2
}

fn main() -> i64 { apply(fn[F]|x| x) }
```

```error
'F' is a type parameter of this closure, so a value of that type cannot leave it
```

Each call of the closure can have another type for `F`, so nothing outside it can have that type. Return something that does not depend on `F`, or write the result type with it, as in `f: fn[T](T) -> T`.

## tuple index out of range

```qdx
fn main() -> i64 {
  let pair = (1, 2);
  pair.2
}
```

```error
tuple '(i64, i64)' has 2 element(s), so it has no element .2
```

Tuple positions count from `.0`. Indexing a non-tuple with `.0` says `cannot index element .0 on non-tuple type '...'`. Writing `Vec` without one type argument says `'Vec' takes 1 type argument, as in Vec[i64]`.

## notes and 'refuse'

```qdx
#[flag]
fn helper() -> i64 { 0 }

fn main() -> i64 { helper() }
```

```error
notes can only be attached to main, a record, a union, a union case or a field
```

`#[...]` cannot be empty (`a note list cannot be empty`), goes before `pub` (`notes go before 'pub', as in #[...] pub record ...`), and its integer values must fit in `i64`. `refuse(message)` is only allowed inside a derived body or an `impl` (`'refuse' can only be used in a derived body or an impl`), and its message must be known at compile time (`the message of 'refuse' must be known at compile time`).

## notes on main

```qdx
#[name = "mosaic", version = "1.2.beta"]
fn main() -> i64 { 0 }
```

```error
note 'version' on main must be one to four dot-separated numbers, each at most 65535, as in 1.2.0
```

The notes on `main` name the program in its executable, and the compiler reads them. Only `name` and `version` are allowed (`a note on main is 'name' or 'version'`), each at most once (`duplicate note 'name' on main`), both together (`main notes 'name' without 'version'. Give both`), and both must be `string` values (`note 'name' on main is a string, as in #[name = "..."]`). The `name` value must be printable ASCII without `"` or `\` (`note 'name' on main is printable ASCII, without '"' or '\'`). Only the program's own directory can set them (`notes on main are read only in the program's own directory`).

## '?' requires this function to return a result or option

```qdx
fn main() -> i64 {
  let x = Some(value: 1)?;
  x
}
```

```error
'?' on 'Option[i64]' requires this function to return an option, but it returns i64
```

Change the enclosing function's return type to `Result[T, E]` or `Option[T]` to match the operand of `?`, or handle the `Err`/`None` case with `match`.

## values of type ... do not support ...

```qdx
fn main() -> i64 {
  let a = u8x32_splat(1);
  let b = a * a;
  i64(b.lane(0))
}
```

```error
values of type 'u8x32' do not support '*'
```

`*` works on 16-bit and 32-bit SIMD vectors, and shifts work on 16-, 32- and 64-bit SIMD vectors. `/` and `%` are not defined on SIMD vectors.
