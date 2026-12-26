---
title: Records and unions
weight: 4
---

Messages about making records and lists, changing fields and matching on unions.

## fields of ... must be named

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(3, 4).x }
```

```error
fields of 'Point' must be named, as in Point(field: value)
```

Write `Point(x: 3, y: 4)`.

## ... is made with its fields named, so it takes no value before a dot

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { 1.Point(x: 1, y: 2).x }
```

```error
'Point' is a constructor and cannot be called with a dot. Write Point(field: value)
```

A record or union case is constructed directly as `Point(x: 1, y: 2)`, never after a dot.

## a list is made with a case that has the field ...

```qdx
union List[T] { Nil(), Cons(first: T, rest: List[T]) }

fn main() -> i64 {
  let xs = [1];
  0
}
```

```error
a list is made with a case that has the field 'head', but 'List[T]' has none
```

List literals stand for the bare names `Nil` and `Cons`. When a directory declares its own `Cons` case, it must have fields named `head` and `tail`.

## ... has no field ...

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(x: 1, z: 2).x }
```

```error
'Point' has no field 'z'
```

The name after the record or case lists the fields it takes. Fields can be named in any order.

## field ... of ... is given more than once

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(x: 1, x: 2).x }
```

```error
field 'x' of 'Point' is given more than once
```

## ... is missing field ...

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(x: 1).x }
```

```error
'Point' is missing field 'y'
```

Every field gets a value when the record or case is made. There are no default values.

## field ... of ... must be ...

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(x: true, y: 1).y }
```

```error
field 'x' of 'Point' must be i64 but is bool
```

## record ... has no field ...

```qdx
record Point { x: i64, y: i64 }

fn main() -> i64 { Point(x: 1, y: 2).z }
```

```error
record 'Point' has no field 'z'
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
record Point { x: i64, y: i64 }

fn main() -> i64 { (Point(x: 1, y: 2) with { x: 3 }).x }
```

```error
a record changes by assigning a field of a 'let mut', as in 'p.x = 1', since 'with' only binds an ambient
```

Bind the record with `let mut`, assign the field and use the name, as in `let mut p = Point(x: 1, y: 2); p.x = 3;`. When every field changes, make the record by its name.

## '=' assigns to a name or to a field of one

```qdx
record Point { x: i64, y: i64 }

fn made() -> Point { Point(x: 1, y: 2) }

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
    One() => 1
  }
}
```

```error
only unions can be matched, but this is i64
```

`match` works on union values. To choose by a number or a truth value, use `if`.

## a pattern in '[' and ']' takes a slice apart

{{< beside >}}
```qdx
fn main() -> i64 {
  let prices = [4, 5].to_vec();
  match prices {
    [] => 0,
    [first, ..] => first
  }
}
```

```error
a pattern in '[' and ']' takes a slice apart and this is Vec[i64], so borrow it, as in match &items
```

```fixed
fn main() -> i64 {
  let prices = [4, 5].to_vec();
  match &prices {
    [] => 0,
    [first, ..] => first
  }
}
```

```status
4
```
{{< /beside >}}

A [slice]({{< relref "/reference/language/lists#slices" >}}) is a view of a `Vec`, and `&` makes one.

## is not a case of ...

```qdx
union Light { Red(), Green() }

union Shape { Circle(radius: i64) }

fn main() -> i64 {
  match Red() {
    Red() => 1,
    Circle(radius) => radius
  }
}
```

```error
'Circle' is not a case of 'Light'
```

An arm names a case of another union, or a name that is no case at all. There is no catch-all arm.

## case ... is matched more than once

```qdx
union Light { Red(), Green() }

fn main() -> i64 {
  match Red() {
    Red() => 1,
    Red() => 2,
    Green() => 3
  }
}
```

```error
case 'Red' is matched more than once
```

## pattern ... is already covered

```qdx
union Stmt { StLet(x: i64), StNop() }

fn pick(xs: List[Stmt]) -> i64 {
  match xs {
    Nil() => 0,
    Cons(_, _) => 1,
    Cons(StLet(x), _) => x
  }
}

fn main() -> i64 { pick([]) }
```

```error
pattern 'Cons(StLet(x), _)' is already covered
```

In a nested `match`, arms are checked top to bottom. Put more specific patterns before broader ones that use `_` or a variable in the same position.

## match on ... is missing

```qdx
union Light { Red(), Green(), Blue() }

fn main() -> i64 {
  match Red() {
    Red() => 1,
    Green() => 2
  }
}
```

```error
match on 'Light' is missing: Blue
```

Add an arm for every case listed. In a nested or tuple `match`, the message shows a concrete missing combination such as `Some(d_test())`. This is the error you get at each `match` after adding a case to a union.

## has ... field(s) but the pattern names ...

```qdx
union MaybePair { Pair(first: i64, second: i64), None() }

fn main() -> i64 {
  match None() {
    Pair(a) => a,
    None() => 0
  }
}
```

```error
'Pair' has 2 field(s) but the pattern names 1
```

A pattern gives one name for each field of the case. Write `_` for a field the arm does not use: `Pair(a, _)`, or `Pair(..)` when it uses none of them.

## has no fields, so write ...() instead of ...(..)

```qdx
union Maybe { Some(value: i64), None() }

fn main() -> i64 {
  match None() {
    Some(x) => x,
    None(..) => 0
  }
}
```

```error
'None' has no fields, so write 'None()' instead of 'None(..)'
```

`..` ignores every field of a case, and a case without fields has none to ignore. Write `None()`.

## a match has no catch-all arm

```qdx
union Light { Red(), Green() }

fn main() -> i64 {
  match Red() {
    Red() => 1,
    _ => 0
  }
}
```

```error
a match has no catch-all arm. Give an arm for every case
```

Write an arm for each case, here `Green() => 0`. Then adding a case to the union shows every `match` that needs a new arm.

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
union MaybePair { Pair(first: i64, second: i64), None() }

fn main() -> i64 {
  match None() {
    Pair(a, a) => a,
    None() => 0
  }
}
```

```error
pattern names 'a' more than once
```

## pattern for ... must bind the same names as ...

```qdx
union Pair { Left(val: i64), Right() }

fn main() -> i64 {
  match Left(val: 1) {
    Left(x) | Right() => x
  }
}
```

```error
pattern for 'Right' must bind the same names as 'Left': missing 'x'
```

Every alternative joined by `|` in an arm must bind the same names (outside `_`) so the arm's body can read every bound variable regardless of which case matched.

## binder ... has type ... in ..., but type ... in ...

```qdx
union Item { Number(val: i64), Truth(val: bool) }

fn main() -> i64 {
  match Number(val: 1) {
    Number(x) | Truth(x) => 0
  }
}
```

```error
binder 'x' has type bool in 'Truth', but type i64 in 'Number'
```

Each variable bound across an arm's `|` alternatives must have the same concrete type in every alternative.

## 'others' cannot be combined with '|'

```qdx
union Light { Red(), Green() }

fn same(light: Light) -> Light {
  match light {
    Red() | others => light
  }
}

fn main() -> i64 { 0 }
```

```error
'others' cannot be combined with '|'. Write it as its own arm at the end of the match
```

## an 'others' arm hands the whole value on to a function

```qdx
union Light { Red(), Yellow(), Green() }

fn waits(light: Light) -> bool {
  match light {
    Red() => true,
    others => false
  }
}

fn main() -> i64 { 0 }
```

```error
an 'others' arm hands the whole value on to a function, as in others => self.rename(names)
```

A case added to `Light` later would silently get `false` here. Write an arm for each case, as in `Yellow() | Green() => false`. The arm is also refused before other arms (`'others' is the last arm of a match`) and when no case is left for it (`every case has its own arm, so 'others' stands for none`).

## arm must be ...

```qdx
union Light { Red(), Green() }

fn main() -> i64 {
  match Red() {
    Red() => 1,
    Green() => true
  }
}
```

```error
'Green' arm must be i64 but is bool
```

All arms of a `match` produce the same type.
