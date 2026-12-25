---
title: Generics and traits
weight: 9
---

A type parameter lets one record, union or function work for many types. A trait names functions that a type can have, so a generic function can ask for them.

## Type parameters

Type parameters go in brackets after a name. The compiler works out what they stand for at each use, and makes one copy of a generic function for each set of types it is used with.

```qdx
#[derive(Show)]
record Pair[A, B] { first: A, second: B }

fn swapped[A, B](self: Pair[A, B]) -> Pair[B, A] {
  Pair(first: self.second, second: self.first)
}

fn main() -> i64 {
  print("{}", Pair(first: 1, second: "one").swapped().show())
}
```

```output
Pair(first: "one", second: 1)
```

## Constraints

A generic function knows nothing about its type parameter unless it asks. A constraint after the parameter names a trait the type must have. `Order` gives `<` and the other comparisons. Every integer and float type and `string` has it, and a record or union gets it with `#[derive(Order)]`.

```qdx
fn larger[T: Order](a: T, b: T) -> T { if a < b { b } else { a } }

fn main() -> i64 {
  print("{} {}", larger(3, 9), larger("fig", "pear"))
}
```

```output
9 pear
```

## Traits of your own

A `trait` lists functions, and an `impl` gives one type its own version of each. Inside a trait, a first parameter written as plain `self` stands for the type that has it.

```qdx
trait Measured {
  fn area(self) -> i64
}

record Square { side: i64 }

record Rectangle { width: i64, height: i64 }

impl Measured for Square {
  fn area(self: Square) -> i64 { self.side * self.side }
}

impl Measured for Rectangle {
  fn area(self: Rectangle) -> i64 { self.width * self.height }
}

fn twice_the_area[T: Measured](shape: T) -> i64 { shape.area() * 2 }

fn main() -> i64 {
  print("{} {}", twice_the_area(Square(side: 3)), twice_the_area(Rectangle(width: 2, height: 5)))
}
```

```output
18 20
```

The call to `area` is settled when the program is compiled, so it costs no more than a call to an ordinary function. Giving the function a type with no `impl` is refused at the call.

```qdx
trait Measured {
  fn area(self) -> i64
}

record Square { side: i64 }

record Circle { radius: i64 }

impl Measured for Square {
  fn area(self: Square) -> i64 { self.side * self.side }
}

fn twice_the_area[T: Measured](shape: T) -> i64 { shape.area() * 2 }

fn main() -> i64 { twice_the_area(Circle(radius: 1)) }
```

```error
15:20: error: 'twice_the_area' needs 'T' to have 'Measured', but 'Circle' has no impl of it
```

Traits such as `Show` and `Equal` have functions that work for any type through its fields, so a type of your own only lists them, as in `#[derive(Equal, Show)]` above its declaration. Then `show()` and `==` work on it. [Type parameters and traits]({{< relref "/language/generics" >}}) in the reference shows how to write one.
