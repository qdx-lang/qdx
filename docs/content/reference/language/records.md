---
title: Records and unions
weight: 5
---

A record holds several named values. A union is a value that is one of several cases, and `match` finds out which.

## Records

A record groups named fields. It is made by writing its name with every field named once, in any order. A field is read with a dot. A record value never changes after it is made, and a name that can change is given a record with a field changed, as described under [changing a field](#changing-a-field).

```qdx
record Point { x: i64, y: i64 }

fn moved_right(self: Point, by: i64) -> Point { Point(x: self.x + by, y: self.y) }

fn main() -> i64 { print("{}", Point(x: 3, y: 4).moved_right(10).x) }
```

```output
13
```

### Changing a field

A name declared with `let mut`, an `ambient mut` or a [`&mut` parameter]({{< relref "/reference/language/functions#mut-parameters" >}}) can have one field given a new value with `p.x = v`, or a field of a nested record with `p.a.b = v`. It means the same as giving the name a whole new record with that field changed, so a copy made earlier keeps its old value. When nothing else uses the old record, the field is written in place.

```qdx
record Inner { b: i64, c: i64 }

record Outer { a: Inner, d: i64 }

fn main() -> i64 {
  let mut p = Outer(a: Inner(b: 1, c: 2), d: 3);
  let kept = p;
  p.d = 30;
  p.a.b = 10;
  print("{} {} {}", p.a.b, p.d, kept.a.b)
}
```

```output
10 30 1
```

- **Rules.** The name must be a `let mut`, an `ambient mut` or a `&mut` parameter, every name along the path must be a field of a record, and the new value must have the field's type. A field of an [opaque record]({{< relref "/reference/language/modules#opaque-types" >}}) can be assigned only in the directory that declares it.
- **Updating.** As with `name = expr`, there is no `+=`, `-=` or `++`.

## Unions and match

A union is a type with several named cases. Every case is written with parentheses, with or without fields, and a case value is made the way a record is.

`match` takes a union value (or a tuple of values) and runs the first matching arm. An arm gives one or more patterns joined with `|`, then `=>` and an expression. Each case pattern names a case and one sub-pattern for each of its fields in declared order: a new name, `_` to ignore a field, a nested case pattern such as `Some(Circle(r))`, a tuple pattern such as `(Nil(), Cons(h, t))`, or sub-patterns joined with `|`. `..` written alone in the parentheses, as in `Rectangle(..)`, ignores every field of the case, however many it has, so adding a field to that case changes nothing in the arm. A case without fields is written `Nothing()`, and `Nothing(..)` is refused. When an arm joins alternatives with `|`, every alternative must bind the same names (outside `_`) with the same concrete types, even if those fields sit at different positions or in a different order. All arms produce the same type. There is no top-level catch-all `_` arm, every combination must be covered (otherwise the compiler reports a concrete missing pattern), and an arm already covered by earlier arms is refused. Adding a case to a union therefore makes every `match` on it an error until it is handled. The one exception is [`others`](#the-remaining-cases), which hands the remaining cases on to a function (and cannot be combined with `|`). Nested matches are compiled to decision trees of flat switches that read each value at most once and allocate nothing for tuple scrutinees such as `match (xs, ys)`.

```qdx
union Shape { Circle(radius: i64), Rectangle(width: i64, height: i64), Square(side: i64), Nothing() }

fn area(self: Shape) -> i64 {
  match self {
    Circle(radius) => radius * radius * 3,
    Rectangle(width, height) => width * height,
    Square(side) => side * side,
    Nothing() => 0
  }
}

fn kind_code(self: Shape) -> i64 {
  match self {
    Circle(..) | Nothing() => 0,
    Rectangle(x, _) | Square(x) => x
  }
}

fn main() -> i64 {
  print("{}", Rectangle(width: 6, height: 7).area() + Nothing().kind_code() + Square(side: 5).kind_code())
}
```

```output
47
```

### The remaining cases

The last arm of a `match` can be `others`, which stands for every case without an arm of its own. Its expression is a call that is given the matched value, or the value it is a field of.

```qdx
union Kind { Leaf(value: i64), Pair(left: Tree, right: Tree), Call(name: string, args: List[Tree]) }

record Tree { line: i64, kind: Kind }

fn total(self: Tree, sum: i64) -> i64 {
  match self.kind {
    Leaf(value) => sum + value,
    others => self.kind.fold_parts[Tree](sum, |so_far, t| t.total(so_far))
  }
}

fn leaf(value: i64) -> Tree { Tree(line: 1, kind: Leaf(value: value)) }

fn main() -> i64 {
  let call = Tree(line: 2, kind: Call(name: "f", args: [leaf(1), leaf(2)]));
  print("{}", Tree(line: 3, kind: Pair(left: call, right: leaf(4))).total(0))
}
```

```output
7
```

A case added later goes to `others` without an error, so the function it calls has to be right for any case. That is why the arm cannot give a value of its own, such as `others => 0`. [`fold_parts` and `map_parts`]({{< relref "/reference/library/reflection#parts-of-a-value" >}}) are right for any case, since they work from the fields of the type.

A union may refer to itself, which is how a list is built.

```qdx
union Numbers { NoNumbers(), NumberThen(first: i64, rest: Numbers) }

fn total(self: Numbers, sum: i64) -> i64 {
  match self {
    NoNumbers() => sum,
    NumberThen(first, rest) => rest.total(sum + first)
  }
}

fn main() -> i64 {
  print("{}", NumberThen(first: 1, rest: NumberThen(first: 2, rest: NoNumbers())).total(0))
}
```

```output
3
```

## Errors and `?`

A function that can fail returns `Result[T, E]` (`Ok(value: T)` or `Err(error: E)`), and one that succeeds with nothing to give returns `Result[(), E]` with `Ok(value: ())`. Postfix `?` unwraps a `Result` or `Option`: on `Ok(value)` or `Some(value)` it evaluates to `value`, and on `Err(error)` or `None()` it returns that failure from the enclosing function, including from inside calls, `if`, `match`, blocks, and `region`s. To use `?` on an `Option` inside a function returning a `Result`, convert it first with `.ok_or(error)`.

When the error inside `?` differs from the enclosing function's error type `E`, and `E` is a union with exactly one case whose single field has that inner error's type, `?` automatically wraps the inner error in that case. `main` may return `Result[i64, E]` for any `E` with `Show` (or `never`).

```qdx
#[derive(Show)]
union PortError { Parse(error: ParseError), MissingPort() }

fn parse_positive(text: string) -> Result[i64, PortError] {
  let n = text.parse()?;
  if n > 0 { Ok(value: n) } else { Err(error: MissingPort()) }
}

fn check_port(text: string) -> Result[(), PortError] {
  parse_positive(text)?;
  Ok(value: ())
}

fn main() -> Result[i64, PortError] {
  let port = region { parse_positive("8080")? };
  check_port(port.to_text())?;
  Ok(value: port - 8080)
}
```

```status
0
```
