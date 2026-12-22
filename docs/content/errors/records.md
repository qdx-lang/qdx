---
title: Records and unions
weight: 4
---

## fields of ... must be named

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(3, 4).x }
```

```error
fields of 'point' must be named, as in point(field: value)
```

Write `point(x: 3, y: 4)`.

## ... is made with its fields named, so it takes no value before a dot

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { 1.point(x: 1, y: 2).x }
```

```error
'point' is a constructor and cannot be called with a dot. Write point(field: value)
```

A record or union case is constructed directly as `point(x: 1, y: 2)`, never after a dot.

## a list is made with a case that has the field ...

```qdx
union list[T] { nil(), cons(first: T, rest: list[T]) }

fn main() -> i64 {
  let xs = [1];
  0
}
```

```error
a list is made with a case that has the field 'head', but 'list[T]' has none
```

List literals stand for the bare names `nil` and `cons`. When a directory declares its own `cons` case, it must have fields named `head` and `tail`.

## ... has no field ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1, z: 2).x }
```

```error
'point' has no field 'z'
```

The name after the record or case lists the fields it takes. Fields can be named in any order.

## field ... of ... is given more than once

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1, x: 2).x }
```

```error
field 'x' of 'point' is given more than once
```

## ... is missing field ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1).x }
```

```error
'point' is missing field 'y'
```

Every field gets a value when the record or case is made. There are no default values.

## field ... of ... must be ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: true, y: 1).y }
```

```error
field 'x' of 'point' must be i64 but is bool
```

## record ... has no field ...

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { point(x: 1, y: 2).z }
```

```error
record 'point' has no field 'z'
```

## only records have fields

```qdx
fn main() -> i64 {
  let n = 1;
  n.x
}
```

```error
only records have fields, but this is i64
```

A dot reads a field of a record. To get at the fields of a union value, use `match`. For the length of a string or of bytes, use `len`.

## a record changes by assigning a field of a 'let mut'

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 { (point(x: 1, y: 2) with { x: 3 }).x }
```

```error
a record changes by assigning a field of a 'let mut', as in 'p.x = 1', since 'with' only binds an ambient
```

Bind the record with `let mut`, assign the field and use the name, as in `let mut p = point(x: 1, y: 2); p.x = 3;`. When every field changes, make the record by its name.

## '=' assigns to a name or to a field of one

```qdx
record point { x: i64, y: i64 }

fn made() -> point { point(x: 1, y: 2) }

fn main() -> i64 {
  made().x = 3;
  0
}
```

```error
'=' assigns to a name or to a field of one, as in p.x = 1
```

Only a value with a name can change. Bind the result with `let mut` and assign its field.

## only unions can be matched

```qdx
fn main() -> i64 {
  match 1 {
    one() => 1
  }
}
```

```error
only unions can be matched, but this is i64
```

`match` works on union values. To choose by a number or a truth value, use `if`.

## is not a case of ...

```qdx
union light { red(), green() }

union shape { circle(radius: i64) }

fn main() -> i64 {
  match red() {
    red() => 1,
    circle(radius) => radius
  }
}
```

```error
'circle' is not a case of 'light'
```

An arm names a case of another union, or a name that is no case at all. There is no catch-all arm.

## case ... is matched more than once

```qdx
union light { red(), green() }

fn main() -> i64 {
  match red() {
    red() => 1,
    red() => 2,
    green() => 3
  }
}
```

```error
case 'red' is matched more than once
```

## pattern ... is already covered

```qdx
union stmt { st_let(x: i64), st_nop() }

fn pick(xs: list[stmt]) -> i64 {
  match xs {
    nil() => 0,
    cons(_, _) => 1,
    cons(st_let(x), _) => x
  }
}

fn main() -> i64 { pick([]) }
```

```error
pattern 'cons(st_let(x), _)' is already covered
```

In a nested `match`, arms are checked top to bottom. Put more specific patterns before broader ones that use `_` or a variable in the same position.

## match on ... is missing

```qdx
union light { red(), green(), blue() }

fn main() -> i64 {
  match red() {
    red() => 1,
    green() => 2
  }
}
```

```error
match on 'light' is missing: blue
```

Add an arm for every case listed. In a nested or tuple `match`, the message shows a concrete missing combination such as `some(d_test())`. This is the error you get at each `match` after adding a case to a union.

## has ... field(s) but the pattern names ...

```qdx
union maybe_pair { pair(first: i64, second: i64), none() }

fn main() -> i64 {
  match none() {
    pair(a) => a,
    none() => 0
  }
}
```

```error
'pair' has 2 field(s) but the pattern names 1
```

A pattern gives one name for each field of the case. Write `_` for a field the arm does not use: `pair(a, _)`, or `pair(..)` when it uses none of them.

## has no fields, so write ...() instead of ...(..)

```qdx
union maybe { some(value: i64), none() }

fn main() -> i64 {
  match none() {
    some(x) => x,
    none(..) => 0
  }
}
```

```error
'none' has no fields, so write 'none()' instead of 'none(..)'
```

`..` ignores every field of a case, and a case without fields has none to ignore. Write `none()`.

## a match has no catch-all arm

```qdx
union light { red(), green() }

fn main() -> i64 {
  match red() {
    red() => 1,
    _ => 0
  }
}
```

```error
a match has no catch-all arm. Give an arm for every case
```

Write an arm for each case, here `green() => 0`. Then adding a case to the union shows every `match` that needs a new arm.

## '_' is not a name

```qdx
fn main() -> i64 {
  let _ = 1;
  0
}
```

```error
'_' is not a name. It only stands for an ignored field in a pattern
```

To run an expression only for what it does, write it as a line of its own ending in `;`, without `let`.

## pattern names ... more than once

```qdx
union maybe_pair { pair(first: i64, second: i64), none() }

fn main() -> i64 {
  match none() {
    pair(a, a) => a,
    none() => 0
  }
}
```

```error
pattern names 'a' more than once
```

## pattern for ... must bind the same names as ...

```qdx
union pair { left(val: i64), right() }

fn main() -> i64 {
  match left(val: 1) {
    left(x) | right() => x
  }
}
```

```error
pattern for 'right' must bind the same names as 'left': missing 'x'
```

Every alternative joined by `|` in an arm must bind the same names (outside `_`) so the arm's body can read every bound variable regardless of which case matched.

## binder ... has type ... in ..., but type ... in ...

```qdx
union item { number(val: i64), truth(val: bool) }

fn main() -> i64 {
  match number(val: 1) {
    number(x) | truth(x) => 0
  }
}
```

```error
binder 'x' has type bool in 'truth', but type i64 in 'number'
```

Each variable bound across an arm's `|` alternatives must have the same concrete type in every alternative.

## 'others' cannot be combined with '|'

```qdx
trait bumped {
  fn bump(self) -> self derived { self }
}

union light { red(), green() }

impl bumped for light {
  fn bump(self: light) -> light {
    match self {
      red() | others => self
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'others' cannot be combined with '|'. Write it as its own arm at the end of the match
```

## arm must be ...

```qdx
union light { red(), green() }

fn main() -> i64 {
  match red() {
    red() => 1,
    green() => true
  }
}
```

```error
'green' arm must be i64 but is bool
```

All arms of a `match` produce the same type.
