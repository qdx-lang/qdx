---
title: Records and unions
weight: 4
---

Most data in a qdx program is a record, a union, or a list of them. A record holds several named values together, and a union is a value that is one of several cases.

## Records

A record type lists its fields with their types. A record is made by writing the type's name with every field named, and a field is read with a dot. A record value never changes, so to change a field you copy the record into a `let mut` and assign the field, which leaves the old record as it was.

```qdx
record player { name: string, x: i64, y: i64 }

fn moved_by(self: player, dx: i64) -> player {
  let mut moved = self;
  moved.x = self.x + dx;
  moved
}

fn main() -> i64 {
  let mira = player(name: "mira", x: 3, y: 4);
  let later = mira.moved_by(10);
  print("{} {}", mira.x, later.show())
}
```

```output
3 player(name: "mira", x: 13, y: 4)
```

`mira` still has `x` of 3 after the move, because `later` is a separate value. `show()` works on every record without any code of yours, since a record gets `show`, `==` and an order from its fields.

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 {
  let a = point(x: 1, y: 2);
  let b = point(x: 1, y: 2);
  print("{} {}", (a == b).show(), (a == point(x: 2, y: 1)).show())
}
```

```output
true false
```

Two records are equal when their fields are, so qdx has no separate idea of two values being the same object.

## Unions

A union lists its cases, and each case can carry fields of its own. A `match` takes a union value apart and runs the arm for its case, naming the fields it wants.

```qdx
union shape { circle(radius: i64), rectangle(width: i64, height: i64) }

fn area(self: shape) -> i64 {
  match self {
    circle(radius) => radius * radius * 3,
    rectangle(width, height) => width * height
  }
}

fn main() -> i64 {
  let shapes = [circle(radius: 5), rectangle(width: 3, height: 4)];
  print("{}", shapes.mapped(|s| s.area().to_text()).joined(" "))
}
```

```output
75 12
```

A `match` names every case and has no catch-all arm. When a case is added to a union, the compiler points at each `match` that does not handle it yet.

```qdx
union shape { circle(radius: i64), rectangle(width: i64, height: i64) }

fn area(self: shape) -> i64 {
  match self {
    circle(radius) => radius * radius * 3
  }
}

fn main() -> i64 { circle(radius: 1).area() }
```

```error
4:3: error: match on 'shape' is missing: rectangle
```

A case with no fields still takes parentheses, as in `nothing()`, which is how qdx writes what other languages call an enum. [Records and unions]({{< relref "/language/records" >}}) in the reference covers patterns that join several cases with `|` and unions that refer to themselves.
