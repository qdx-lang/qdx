---
title: Generics and traits
weight: 9
---

A type parameter lets one record, union or function work for many types. A trait names functions that a type can have, so a generic function can ask for them.

## Type parameters

Type parameters go in brackets after a name. The compiler works out what they stand for at each use, and makes one copy of a generic function for each set of types it is used with.

```qdx
record pair[A, B] { first: A, second: B }

fn swapped[A, B](self: pair[A, B]) -> pair[B, A] {
  pair(first: self.second, second: self.first)
}

fn main() -> i64 {
  print(pair(first: 1, second: "one").swapped().show() ++ "\n")
}
```

```output
pair(first: "one", second: 1)
```

## Constraints

A generic function knows nothing about its type parameter unless it asks. A constraint after the parameter names a trait the type must have. `ordered` gives `<` and the other comparisons. Every integer and float type and `bytes` has it, and so does every record and union whose fields have it.

```qdx
fn larger[T: ordered](a: T, b: T) -> T { if a < b { b } else { a } }

fn main() -> i64 {
  print(larger(3, 9).to_text() ++ " " ++ larger("fig", "pear") ++ "\n")
}
```

```output
9 pear
```

## Traits of your own

A `trait` lists functions, and an `impl` gives one type its own version of each. Inside a trait, a first parameter written as plain `self` stands for the type that has it.

```qdx
trait measured {
  fn area(self) -> i64
}

record square { side: i64 }

record rectangle { width: i64, height: i64 }

impl measured for square {
  fn area(self: square) -> i64 { self.side * self.side }
}

impl measured for rectangle {
  fn area(self: rectangle) -> i64 { self.width * self.height }
}

fn twice_the_area[T: measured](shape: T) -> i64 { shape.area() * 2 }

fn main() -> i64 {
  print(twice_the_area(square(side: 3)).to_text() ++ " " ++ twice_the_area(rectangle(width: 2, height: 5)).to_text() ++ "\n")
}
```

```output
18 20
```

The call to `area` is settled when the program is compiled, so it costs no more than a call to an ordinary function. Giving the function a type with no `impl` is refused at the call.

```qdx
trait measured {
  fn area(self) -> i64
}

record square { side: i64 }

record circle { radius: i64 }

impl measured for square {
  fn area(self: square) -> i64 { self.side * self.side }
}

fn twice_the_area[T: measured](shape: T) -> i64 { shape.area() * 2 }

fn main() -> i64 { twice_the_area(circle(radius: 1)) }
```

```error
15:20: error: 'twice_the_area' needs 'T' to have 'measured', but 'circle' has no impl of it
```

Traits such as `shown` and `equatable` are written once and derived for every record and union from its fields, which is why `show()` and `==` work on your own types with no `impl`. [Type parameters and traits]({{< relref "/language/generics" >}}) in the reference shows how to write one.
