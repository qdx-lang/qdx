---
title: Type parameters
weight: 5
---

## type parameter ... of ... is not known here

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn main() -> i64 {
  let nothing = done();
  0
}
```

```error
type parameter 'T' of 'done' is not known here. Write it in brackets after 'done'
```

Nothing around `done()` says what its `T` is. Write `done[i64]()`, or give the `let` a type: `let nothing: seq[i64] = done();`.

## takes ... type argument(s) but was given ...

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn first_of(items: seq) -> i64 { 0 }

fn main() -> i64 { 0 }
```

```error
'seq' takes 1 type argument(s) but was given 0
```

A type with type parameters is always written with its arguments: `seq[i64]`. The same message comes from brackets after a record or case name with the wrong number of types.

## type parameter ... is declared more than once

```qdx
record pair[A, A] { first: A, second: A }

fn main() -> i64 { 0 }
```

```error
type parameter 'A' is declared more than once
```

A type parameter that names a type is refused with `is already ...`, as `union seq[bytes]` gives `'bytes' is already a built-in type`.

## type parameter ... takes no type arguments

```qdx
union seq[T] { done(), more(head: T[i64], tail: seq[T]) }

fn main() -> i64 { 0 }
```

```error
type parameter 'T' takes no type arguments
```

## the type of [] is not known here

```qdx
fn main() -> i64 {
  let items = [];
  0
}
```

```error
the type of [] is not known here. Give the let a type, as in let items: list[i64] = []
```

An empty list takes its item type from where it stands. Here nothing says what it holds.

## item ... of the list must be ...

```qdx
fn main() -> i64 {
  let items = [1, true];
  0
}
```

```error
item 2 of the list must be i64 but is bool
```

All items of a list have one type: the type the list's position asks for, or else the type of the first item. The same message comes from `[1] ++ ["a"]`, where the right side must be a list of the left side's type.

## ... calls itself with type arguments that are not smaller

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn deeper[T](x: T) -> i64 { deeper(more(head: x, tail: done())) }

fn main() -> i64 { deeper(1) }
```

```error
'deeper' calls itself with type arguments that are not smaller. Pass its type parameters unchanged, or a part of them
```

Each call to a generic function with new type arguments makes another copy of it. `deeper[i64]` would need `deeper[seq[i64]]`, which would need `deeper[seq[seq[i64]]]`, without end. A generic function that calls itself, directly or through other generic functions, passes its own type parameters on as they are, or a part of them, as `impl[T: shown] shown for list[T]` does when it shows each item of a `list[list[i64]]` as a `list[i64]`.

## ... cannot put a constraint on a type parameter

```qdx
union box[T: ordered] { box_of(value: T) }

fn main() -> i64 { 0 }
```

```error
'box' cannot put a constraint on a type parameter. Only a function can
```

A record or union only holds its values. The functions that compare them ask for `ordered` or `equatable`.

## ... is not a trait

```qdx
fn first[T: sortable](a: T) -> T { a }

fn main() -> i64 { first(0) }
```

```error
'sortable' is not a trait
```

A constraint names a trait, which is declared with `trait`, such as `equatable` and `ordered`.

## ... is a trait, not a type

```qdx
trait shown {
  fn show(self) -> bytes
}

fn twice(value: shown) -> bytes { "" }

fn main() -> i64 { 0 }
```

```error
'shown' is a trait, not a type. Use it as a constraint like [T: shown]
```

A value always has one concrete type. Take any type that has the trait with a type parameter, as in `fn twice[T: shown](value: T)`.

## ... needs ... to have ..., but ... has no impl of it

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

fn main() -> i64 { true.show().len() }
```

```error
'show' needs 'self' to have 'shown', but 'bool' has no impl of it
```

A trait function, or a generic function with a constraint, is called with a type that has no `impl` of the trait. Write one, beside the trait or beside the type.

## ... needs ... to have ...; declare it as ...

```qdx
trait shown {
  fn show(self) -> bytes
}

fn twice[T](value: T) -> bytes { value.show() ++ value.show() }

fn main() -> i64 { 0 }
```

```error
'show' needs 'self' to have 'shown'. Declare it as 'T: shown'
```

A generic function uses a trait function on its type parameter, so the parameter needs the trait as a constraint.

## the impl of ... for ... has no ...

```qdx
trait shown {
  fn show(self) -> bytes
  fn width(self) -> i64
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
the impl of 'shown' for 'i64' has no 'width'
```

An `impl` gives every function of its trait.

## ... has no function ...

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
  fn width(self: i64) -> i64 { 1 }
}

fn main() -> i64 { 0 }
```

```error
'shown' has no function 'width'
```

An `impl` holds only the trait's functions. Declare any other function outside it.

## ... in this impl must be written ...

```qdx
trait shown {
  fn show(self, width: i64) -> bytes
}

impl shown for i64 {
  fn show(self: i64, width: bool) -> bytes { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
'show' in this impl must be written fn show(self: i64, width: i64) -> bytes
```

Each function of an `impl` has the trait's parameter types and result, with `self` replaced by the type. A trait function with type parameters of its own, such as `fn fed[M: mixer](self, state: M) -> M`, keeps them in the `impl` in the same order and with the same constraints, and the message shows them as the trait names them.

## ... already has an impl for ...

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

impl shown for i64 {
  fn show(self: i64) -> bytes { "int" }
}

fn main() -> i64 { 0 }
```

```error
'shown' already has an impl for 'i64'
```

A type has at most one `impl` of each trait, so every call names one function.

## an impl for a generic type takes the type's parameters

```qdx
trait shown {
  fn show(self) -> bytes
}

impl shown for list[i64] {
  fn show(self: list[i64]) -> bytes { "list" }
}

fn main() -> i64 { 0 }
```

```error
an impl for a generic type takes the type's parameters, as in impl[T] shown for list[T], but this one is for 'list[i64]'
```

One `impl` serves every instance of a generic type, so `list[i64]` and `list[bytes]` cannot have different ones. Write `impl[T: shown] shown for list[T]`, with whatever constraints the functions need.

## each type parameter of an impl appears once in its type

```qdx
trait shown {
  fn show(self) -> bytes
}

impl[T, U] shown for list[T] {
  fn show(self: list[T]) -> bytes { "list" }
}

fn main() -> i64 { 0 }
```

```error
each type parameter of an impl appears once in its type, as in impl[K, V] shown for map[K, V]
```

## impl ... needs ... to have ...

```qdx
trait shown {
  fn show(self) -> bytes
}

impl[T: shown] shown for list[T] {
  fn show(self: list[T]) -> bytes { "list" }
}

fn main() -> i64 { [true].show().len() }
```

```error
'impl shown for list[T]' needs 'T' to have 'shown', but 'bool' has no impl of it
```

A generic `impl` has the trait for a type only when its type arguments meet the `impl`'s constraints.

## an impl of ... belongs in the directory that declares ...

An `impl` written in a third directory, neither the trait's nor the type's, is refused, as is an `impl` for a built-in type outside the trait's directory. This keeps two directories from giving the same type two versions of one function.

```text
an impl of 'shown@texts' for 'point@shapes' belongs in the directory that declares 'shown@texts' or the one that declares 'point@shapes'
```

## an impl takes no 'pub'

```qdx
trait shown {
  fn show(self) -> bytes
}

pub impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
an impl takes no 'pub'. It is visible wherever its trait and type are
```

## A function with an untyped 'self' needs a derived body

```qdx
fn doubled(self) -> i64 { 2 }

fn main() -> i64 { 0 }
```

```error
a function whose 'self' has no type is written once for every type that has no function of its own, so it needs a derived body, as in fn f(self) -> bytes derived { ... }
```

## 'self' can only be the first parameter

```qdx
trait sized {
  fn size(base: i64, self) -> i64
}

fn main() -> i64 { 0 }
```

```error
'self' can only be the first parameter
```

## ... has no impl of it, and cannot derive one

```qdx
trait shown {
  fn show(self) -> bytes derived {
    fold field in self from text = "" { text ++ field.value.show() }
  }
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

record tag { label: bool, size: i64 }

fn main() -> i64 { tag(label: true, size: 1).show().len() }
```

```error
'show' needs 'self' to have 'shown', but 'tag' has no impl of it, and cannot derive one: field 'label' has type 'bool', which has no 'shown'
```

A derived function serves a record or union only when every field type has the trait. The message names the first field that lacks it. Other reasons are an opaque type that gives no view, and `build self`, which makes only records, on a union.

## ... needs each field to have .... Write 'derived needs ...'

```qdx
trait shown {
  fn show(self) -> bytes
}

trait listed {
  fn listing(self) -> bytes derived {
    fold field in self from text = "" { text ++ field.value.show() }
  }
}

fn main() -> i64 { 0 }
```

```error
'show' needs each field to have 'shown'. Write 'derived needs shown'
```

A field in a derived body is known to have only the trait being derived. Name the others it needs after `derived needs`.

## this closure captures ..., a ... with no ..., and ... is used on ...

```qdx
pub opaque record secret { value: i64 }

fn hider(s: secret) -> fn(i64) -> i64 { |x| x + s.value }

fn main() -> i64 {
  if hider(secret(value: 2)) == hider(secret(value: 2)) { 0 } else { 1 }
}
```

```error
this closure captures 's', a 'secret' with no 'equatable', and 'equatable' is used on 'fn(i64) -> i64' at
```

A trait used on a function type goes through the captured values of every closure that can reach that use (or every closure of that type for a trait such as `decoded`, which can construct any of them), since two closures are equal only when their captured values are. Here `==` compares two closures that each hold a `secret`, an opaque type with no `compared as` view, so it has no `equatable`. Either give the captured type the trait, capture a value that already has it (such as `let v = s.value;` before the closure), or keep such closures out of values that reach the trait, since calling, passing and storing a closure needs nothing from what it captures.

## ... takes a value apart by its type, so it is only for a trait's functions, in its derived body or an impl

```qdx
record point { x: i64, y: i64 }

fn total(p: point) -> i64 { fold field in p from sum = 0 { sum } }

fn main() -> i64 { 0 }
```

```error
'fold' takes a value apart by its type, so it is only for a trait's functions, in its derived body or an impl
```

`fold` and `build` appear only in a trait's functions, in its derived body or in an `impl`, so code that reads a type's fields one by one stays with the trait that needs it. The shape functions such as `case_index` only ask which case a value holds, so they work in any function.

## 'fold' and 'build' take apart a record, a union or a function value, and ... is none of them

```qdx
trait counted {
  fn count(self) -> i64
}

impl counted for i64 {
  fn count(self: i64) -> i64 { fold field in self from n = 0 { n + 1 } }
}

fn main() -> i64 { 5.count() }
```

```error
'fold' and 'build' only work on records, unions and function values, not 'i64'
```

An integer, `bool` or `bytes` has no fields to walk, so its `impl` reads the value itself.

## ... looks at the cases of ..., which is opaque

```qdx
fn counted[T](value: T) -> i64 { case_count[T]() }

fn main() -> i64 {
  let m: map[i64, i64] = empty_map();
  counted(m)
}
```

```error
'case_count' looks at the cases of 'map[i64, i64]', which is opaque, so its cases are hidden
```

A shape function in a generic function is worked out for each type it is copied for, and an opaque type keeps its cases to its own directory. `type_name` and `type_notes` are still allowed. Ask the type's directory for what you need, or compare it through its view.

## 'fold' goes through the fields of a value of the type being derived

```qdx
trait sized {
  fn size(self) -> i64 derived {
    fold field in 5 from total = 0 { total }
  }
}

fn main() -> i64 { 0 }
```

```error
'fold' goes through the fields of a value of the type being derived, but this is i64
```

## 'field' here has ...

```qdx
trait sized {
  fn size(self) -> i64 derived {
    fold field in self from total = 0 { field.width }
  }
}

fn main() -> i64 { 0 }
```

```error
'field' here has name, index, notes and value, not 'width'
```

A one-value `fold` and a `build like` give `name`, `index`, `notes` and `value`, a two-value `fold` gives `left` and `right` in place of `value`, and the other forms of `build` give `name`, `index` and `notes`. `field.type` is a type, written where a type goes.

## ... needs an 'else' block, takes no 'else' block here

```qdx
trait same {
  fn matches(self, other: self) -> bool derived {
    fold field in self, other from ok = true { ok }
  }
}

fn main() -> i64 { 0 }
```

```error
'fold' needs an 'else' block for the case it cannot follow
```

A two-value `fold` and a `build self case` need an `else` block for when two values hold different cases or no case has that index. A one-value `fold`, `build self` and `build like` always have the fields they walk, so adding `else` there says `'fold' takes no 'else' block here` or `'build' takes no 'else' block here`.

## 'field.type' is a type, so it is written where a type goes

```qdx
trait read {
  fn read_from(input: bytes) -> part[self, bytes] derived {
    build self from rest = input {
      let t = field.type;
      part(value: decode[i64](rest, 0).unwrap().value, state: rest)
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'field.type' is a type, so it is written where a type goes, as in decode[field.type](input, at)
```

`field.type` names the type of the field a `build` is making, so it goes only in type brackets or annotations, not as a value.

## 'others' is only the last arm of a match in an impl

```qdx
trait renamed {
  fn rename(self) -> self derived {
    let rebuilt = build like self from n = 0 { part(value: field.value.rename(), state: n) };
    rebuilt.value
  }
}

impl renamed for i64 {
  fn rename(self: i64) -> i64 { self }
}

union term { name(value: i64), number(value: i64) }

impl renamed for term {
  fn rename(self: term) -> term {
    match self {
      others => derived self.rename(),
      name(value) => self
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'others' is only the last arm of a match in an impl, where it calls the derived version of the function
```

## an 'others' arm calls the derived version of its function

```qdx
union term { name(text: bytes), number(value: i64) }

fn first(t: term) -> i64 {
  match t {
    number(value) => value,
    others => derived t.first()
  }
}

fn main() -> i64 { 0 }
```

```error
an 'others' arm calls the derived version of its function, but only a function in an impl has one
```

The same message, with its own reason, comes when the arm is written without `derived` and a call of the same function, when the type cannot have the derived version, for example because a field type lacks the trait, or when the `match` is on neither `self` nor a field of `self` whose type is a union.

## component ... cannot take type parameters

```qdx
component box[T] { value: T }

fn main() -> i64 { 0 }
```

```error
component 'box' cannot take type parameters
```

A world stores each component's fields as words of known kinds, so a component's field types are fixed.
