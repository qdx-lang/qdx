---
title: Records and unions
weight: 5
---

## Records

A record groups named fields. It is made by writing its name with every field named once, in any order. A field is read with a dot. A record cannot be changed after it is made.

```qdx
record point { x: i64, y: i64 }

fn moved_right(self: point, by: i64) -> point { point(x: self.x + by, y: self.y) }

fn main() -> i64 { point(x: 3, y: 4).moved_right(10).x }
```

```status
13
```

To make a new record with chosen fields changed and the rest kept from an existing record, write `with` and the new fields in braces:

```qdx
record player { name: string, x: i64, y: i64 }

fn moved_by(self: player, dx: i64, dy: i64) -> player {
  self with { x: self.x + dx, y: self.y + dy }
}

fn main() -> i64 {
  let start = player(name: "mira", x: 3, y: 4);
  let next = start.moved_by(10, 0) with { y: 20 };
  start.x + next.x + next.y
}
```

```status
36
```

- **Order and immutability.** `base` is evaluated once before any updated field, and the updated fields are evaluated in the order written. The old value is never changed.
- **Rules.** At least one field must be named, and at least one field of the record must stay unchanged (if every field changes, construct the record by name instead). A field can appear at most once and must keep the base record's type, including any type arguments.
- **Syntax and scope.** `with` is contextual, so a variable or field can still be named `with`. `value.step() with { x: 1 }` and `value with { x: 1 } with { y: 2 }` need no parentheses, while reading a field on the result writes `(value with { x: 1 }).y`. An [opaque record]({{< relref "/language/modules#opaque-types" >}}) can be updated only in the directory that declares it.

### Changing a field

A name declared with `let mut`, an `ambient mut` or a [`&mut` parameter]({{< relref "/language/functions#mut-parameters" >}}) can have one field given a new value with `p.x = v`, or a field of a nested record with `p.a.b = v`. It means the same as giving the name a whole new record with that field changed, so a copy made earlier keeps its old value. When nothing else uses the old record, the field is written in place.

```qdx
record inner { b: i64, c: i64 }

record outer { a: inner, d: i64 }

fn main() -> i64 {
  let mut p = outer(a: inner(b: 1, c: 2), d: 3);
  let kept = p;
  p.d = 30;
  p.a.b = 10;
  print("{} {} {}", p.a.b, p.d, kept.a.b)
}
```

```output
10 30 1
```

- **Rules.** The name must be a `let mut`, an `ambient mut` or a `&mut` parameter, every name along the path must be a field of a record, and the new value must have the field's type. A field of an [opaque record]({{< relref "/language/modules#opaque-types" >}}) can be assigned only in the directory that declares it.
- **Updating.** As with `name = expr`, there is no `+=`, `-=` or `++`.

## Unions and match

A union is a type with several named cases. Every case is written with parentheses, with or without fields, and a case value is made the way a record is.

`match` takes a union value (or a tuple of values) and runs the first matching arm. An arm gives one or more patterns joined with `|`, then `=>` and an expression. Each case pattern names a case and one sub-pattern for each of its fields in declared order: a new name, `_` to ignore a field, a nested case pattern such as `some(circle(r))`, a tuple pattern such as `(nil(), cons(h, t))`, or sub-patterns joined with `|`. `..` written alone in the parentheses, as in `rectangle(..)`, ignores every field of the case, however many it has, so adding a field to that case changes nothing in the arm. A case without fields is written `nothing()`, and `nothing(..)` is refused. When an arm joins alternatives with `|`, every alternative must bind the same names (outside `_`) with the same concrete types, even if those fields sit at different positions or in a different order. All arms produce the same type. There is no top-level catch-all `_` arm, every combination must be covered (otherwise the compiler reports a concrete missing pattern), and an arm already covered by earlier arms is refused. Adding a case to a union therefore makes every `match` on it an error until it is handled. The one exception is [`others`]({{< relref "/language/generics#derived-functions" >}}), which hands the remaining cases to a derived function inside an `impl` (and cannot be combined with `|`). Nested matches are compiled to decision trees of flat switches that read each value at most once and allocate nothing for tuple scrutinees such as `match (xs, ys)`.

```qdx
union shape { circle(radius: i64), rectangle(width: i64, height: i64), square(side: i64), nothing() }

fn area(self: shape) -> i64 {
  match self {
    circle(radius) => radius * radius * 3,
    rectangle(width, height) => width * height,
    square(side) => side * side,
    nothing() => 0
  }
}

fn kind_code(self: shape) -> i64 {
  match self {
    circle(..) | nothing() => 0,
    rectangle(x, _) | square(x) => x
  }
}

fn main() -> i64 {
  rectangle(width: 6, height: 7).area() + nothing().kind_code() + square(side: 5).kind_code()
}
```

```status
47
```

A union may refer to itself, which is how a list is built.

```qdx
union numbers { no_numbers(), number_then(first: i64, rest: numbers) }

fn total(self: numbers, sum: i64) -> i64 {
  match self {
    no_numbers() => sum,
    number_then(first, rest) => rest.total(sum + first)
  }
}

fn main() -> i64 {
  number_then(first: 1, rest: number_then(first: 2, rest: no_numbers())).total(0)
}
```

```status
3
```

## Errors and `?`

A function that can fail returns `result[T, E]` (`ok(value: T)` or `err(error: E)`), and one that succeeds with nothing to give returns `result[(), E]` with `ok(value: ())`. Postfix `?` unwraps a `result` or `option`: on `ok(value)` or `some(value)` it evaluates to `value`, and on `err(error)` or `none()` it returns that failure from the enclosing function, including from inside calls, `if`, `match`, blocks, and `region`s. To use `?` on an `option` inside a function returning a `result`, convert it first with `.ok_or(error)`.

When the error inside `?` differs from the enclosing function's error type `E`, and `E` is a union with exactly one case whose single field has that inner error's type, `?` automatically wraps the inner error in that case. `main` may return `result[i64, E]` for any `E` with `shown` (or `never`).

```qdx
union port_error { parse(error: parse_error), missing_port() }

fn parse_positive(text: string) -> result[i64, port_error] {
  let n = text.parse()?;
  if n > 0 { ok(value: n) } else { err(error: missing_port()) }
}

fn check_port(text: string) -> result[(), port_error] {
  parse_positive(text)?;
  ok(value: ())
}

fn main() -> result[i64, port_error] {
  let port = region { parse_positive("8080")? };
  check_port(port.to_text())?;
  ok(value: port - 8080)
}
```

```status
0
```
