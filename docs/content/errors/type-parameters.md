---
title: Type parameters
weight: 5
---

## type parameter ... of ... is not known here

```qdx
union Seq[T] { Done(), More(head: T, tail: Seq[T]) }

fn main() -> i64 {
  let nothing = Done();
  0
}
```

```error
type parameter 'T' of 'Done' is not known here. Write it in brackets after 'Done'
```

Nothing around `Done()` says what its `T` is. Write `done[i64]()`, or give the `let` a type: `let nothing: seq[i64] = Done();`.

## takes ... type argument(s) but was given ...

```qdx
union Seq[T] { Done(), More(head: T, tail: Seq[T]) }

fn first_of(items: Seq) -> i64 { 0 }

fn main() -> i64 { 0 }
```

```error
'Seq' takes 1 type argument(s) but was given 0
```

A type with type parameters is always written with its arguments: `Seq[i64]`. The same message comes from brackets after a record or case name with the wrong number of types. A function with parameters marked `explicit` takes those or all of them (`'first_of' takes 1 or 3 type argument(s) but was given 2`), and they come first in its declaration (`'T' stands before a type parameter marked 'explicit', and those come first`).

## type parameter ... is declared more than once

```qdx
record Pair[A, A] { first: A, second: A }

fn main() -> i64 { 0 }
```

```error
type parameter 'A' is declared more than once
```

A type parameter that names a type is refused with `is already ...`, as `union Seq[Vec]` gives `'Vec' is already a built-in type`.

## ... stands for traits and not for a type

```qdx
fn same[trait C](x: C) -> i64 { 1 }

fn main() -> i64 { 0 }
```

```error
'C' stands for traits and not for a type, so it goes after a ':', as in F: C
```

A [trait parameter]({{< relref "/language/generics#trait-parameters" >}}) is used where a trait goes, as in `fn same[trait C, A: C](x: A)`. In the type arguments of a call, each one has to be of its kind (`'C' of 'map_both' stands for traits, and 'i64' is a type`, `'T' of 'List' stands for a type, and 'Show' is a trait`). A trait parameter takes no traits itself (`'C' stands for traits, so it takes none itself`), and a type parameter takes one trait parameter at most (`'A' can have only one trait parameter, with other traits joined by '+'`). A function type and a closure use the trait parameters around them (`a function type cannot declare a trait parameter of its own, so declare it on the function around it`).

## ... needs ... to have every trait of ...

```qdx
fn start[trait C, R](f: fn[F: C](F) -> R) -> R { f(1) }

fn main() -> i64 { 0 }
```

```error
'fn[F: C](F) -> R' needs 'F' to have every trait of 'C', and 'i64' is not known to have them, since 'C' can be any traits
```

Only the call of `start` decides what `C` is. Take the value as a parameter whose type has `C`, as in `fn start[trait C, A: C, R](a: A, f: fn[F: C](F) -> R)`.

## the traits of this closure are not known here

```qdx
fn on[trait C, A: C, R](a: A, f: fn[F: C](F) -> R) -> R { f(a) }

fn main() -> i64 { on(1, |x| 2) }
```

```error
the traits of this closure are not known here, so write its type parameters, as in fn[F: Show]|x| ...
```

The closure decides the traits of `on`, so it has to say which they are. Write `fn[F]|x| 2` for none. A name that stands for functions of several types cannot be passed there either (`'size' is declared for more than one type, so write a closure that calls it, as in fn[F: Show]|x| ...`).

## type parameter ... takes no type arguments

```qdx
union Seq[T] { Done(), More(head: T[i64], tail: Seq[T]) }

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
the type of [] is not known here. Give the let a type, as in let items: List[i64] = []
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
union Seq[T] { Done(), More(head: T, tail: Seq[T]) }

fn deeper[T](x: T) -> i64 { deeper(More(head: x, tail: Done())) }

fn main() -> i64 { deeper(1) }
```

```error
'deeper' calls itself with type arguments that are not smaller. Pass its type parameters unchanged, or a part of them
```

Each call to a generic function with new type arguments makes another copy of it. `deeper[i64]` would need `deeper[Seq[i64]]`, which would need `deeper[Seq[Seq[i64]]]`, without end. A generic function that calls itself, directly or through other generic functions, passes its own type parameters on as they are, or a part of them, as `impl[T: Show] Show for List[T]` does when it shows each item of a `List[List[i64]]` as a `List[i64]`.

## ... cannot put a constraint on a type parameter

```qdx
union Box[T: Order] { BoxOf(value: T) }

fn main() -> i64 { 0 }
```

```error
'Box' cannot put a constraint on a type parameter. Only a function can
```

A record or union only holds its values. The functions that compare them ask for `Order` or `Equal`.

## ... is not a trait

```qdx
fn first[T: Sortable](a: T) -> T { a }

fn main() -> i64 { first(0) }
```

```error
'Sortable' is not a trait
```

A constraint names a trait, which is declared with `trait`, such as `Equal` and `Order`.

## ... is a trait, not a type

```qdx
trait Show {
  fn show(self) -> string
}

fn twice(value: Show) -> string { "" }

fn main() -> i64 { 0 }
```

```error
'Show' is a trait, not a type. Use it as a constraint like [T: Show]
```

A value always has one concrete type. Take any type that has the trait with a type parameter, as in `fn twice[T: Show](value: T)`.

## ... needs ... to have ..., but ... has no impl of it

```qdx
trait Show {
  fn show(self) -> string
}

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
}

fn main() -> i64 { true.show().len() }
```

```error
'show' needs 'self' to have 'Show', but 'bool' has no impl of it
```

A trait function, or a generic function with a constraint, is called with a type that has no `impl` of the trait. Write one, beside the trait or beside the type.

## ... needs ... to have ...; declare it as ...

```qdx
trait Show {
  fn show(self) -> string
}

fn twice[T](value: T) -> string { value.show() ++ value.show() }

fn main() -> i64 { 0 }
```

```error
'show' needs 'self' to have 'Show'. Declare it as 'T: Show'
```

A generic function uses a trait function on its type parameter, so the parameter needs the trait as a constraint.

## the impl of ... for ... has no ...

```qdx
trait Show {
  fn show(self) -> string
  fn width(self) -> i64
}

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
the impl of 'Show' for 'i64' has no 'width'
```

An `impl` gives every function of its trait that has no [default body]({{< relref "/language/generics#default-bodies" >}}). The same message comes at a trait listed in `#[derive(...)]`. Take the trait out of the list and write its `impl`, since only an `impl` can give that function.

## 'derive' goes only before a record or a union

```qdx
#[derive(Show)]
fn helper() -> i64 { 0 }

fn main() -> i64 { helper() }
```

```error
'derive' goes only before a record or a union
```

[`#[derive(...)]`]({{< relref "/language/generics#deriving-traits" >}}) gives traits to the type declared after it, so a field, a case, a function or a constant takes none. It names at least one trait (`'derive' needs a trait, as in #[derive(Show)]`), each without type arguments (`'derive' takes a trait by its name alone, so write an impl to give 'Equal' type arguments`).

## ... asks for ..., which ... does not have

```qdx
trait Named { fn name(self) -> string }

trait Titled: Named { fn title(self) -> string { "the " ++ self.name() } }

impl Titled for i64 {}

fn main() -> i64 { 0 }
```

```error
'Titled' asks for 'Named', which 'i64' does not have
```

Write the `impl` of the other trait as well. A trait that [asks for others]({{< relref "/language/generics#traits-that-ask-for-others" >}}) has default bodies and no derived ones (`'Titled' asks for other traits, so its functions have default bodies and no derived ones`), since a type gets a derived function without an `impl` that could be checked.

## ... has no function ...

```qdx
trait Show {
  fn show(self) -> string
}

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
  fn width(self: i64) -> i64 { 1 }
}

fn main() -> i64 { 0 }
```

```error
'Show' has no function 'width'
```

An `impl` holds only the trait's functions. Declare any other function outside it.

## ... in this impl must be written ...

```qdx
trait Show {
  fn show(self, width: i64) -> string
}

impl Show for i64 {
  fn show(self: i64, width: bool) -> string { self.to_text() }
}

fn main() -> i64 { 0 }
```

```error
'show' in this impl must be written fn show(self: i64, width: i64) -> string
```

Each function of an `impl` has the trait's parameter types and result, with `self` replaced by the type. A trait function with type parameters of its own, such as `fn fed[M: mixer](self, state: M) -> M`, keeps them in the `impl` in the same order and with the same constraints, and the message shows them as the trait names them.

## ... already has an impl for ...

```qdx
trait Show {
  fn show(self) -> string
}

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
}

impl Show for i64 {
  fn show(self: i64) -> string { "int" }
}

fn main() -> i64 { 0 }
```

```error
'Show' already has an impl for 'i64'
```

A type has at most one `impl` of each trait, so every call names one function.

## an impl for a generic type takes the type's parameters

```qdx
trait Show {
  fn show(self) -> string
}

impl Show for List[i64] {
  fn show(self: List[i64]) -> string { "list" }
}

fn main() -> i64 { 0 }
```

```error
an impl for a generic type takes the type's parameters, as in impl[T] Show for List[T], but this one is for 'List[i64]'
```

One `impl` serves every instance of a generic type, so `List[i64]` and `List[string]` cannot have different ones. Write `impl[T: Show] Show for List[T]`, with whatever constraints the functions need.

## each type parameter of an impl appears once in its type

```qdx
trait Show {
  fn show(self) -> string
}

impl[T, U] Show for List[T] {
  fn show(self: List[T]) -> string { "list" }
}

fn main() -> i64 { 0 }
```

```error
each type parameter of an impl appears once in its type, as in impl[K, V] Show for Map[K, V]
```

## impl ... needs ... to have ...

```qdx
trait Show {
  fn show(self) -> string
}

impl[T: Show] Show for List[T] {
  fn show(self: List[T]) -> string { "list" }
}

fn main() -> i64 { [true].show().len() }
```

```error
'impl Show for List[T]' needs 'T' to have 'Show', but 'bool' has no impl of it
```

A generic `impl` has the trait for a type only when its type arguments meet the `impl`'s constraints.

## an impl of ... belongs in the directory that declares ...

An `impl` written in a third directory, neither the trait's nor the type's, is refused, as is an `impl` for a built-in type outside the trait's directory. This keeps two directories from giving the same type two versions of one function.

```text
an impl of 'Show@texts' for 'point@shapes' belongs in the directory that declares 'Show@texts' or the one that declares 'point@shapes'
```

## an impl takes no 'pub'

```qdx
trait Show {
  fn show(self) -> string
}

pub impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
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
a function whose 'self' has no type is written once for every type that has no function of its own, so it needs a derived body, as in fn f(self) -> string derived { ... }
```

## 'self' can only be the first parameter

```qdx
trait Sized {
  fn size(base: i64, self) -> i64
}

fn main() -> i64 { 0 }
```

```error
'self' can only be the first parameter
```

## ... has no impl of it, and cannot derive one

```qdx
trait Show {
  fn show(self) -> string derived {
    self.fold_fields("", |text, field| text ++ field.value.show())
  }
}

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
}

record Tag { label: bool, size: i64 }

fn main() -> i64 { Tag(label: true, size: 1).show().len() }
```

```error
'show' needs 'self' to have 'Show', but 'Tag' has no impl of it, and cannot derive one: field 'label' has type 'bool', which has no 'Show'
```

A derived function serves a record or union only when every field type has the trait. The message names the first field that lacks it. Another reason is an opaque type that gives no view.

## ... needs each field to have .... Write 'derived needs ...'

```qdx
trait Show {
  fn show(self) -> string
}

trait Listed {
  fn listing(self) -> string derived {
    self.fold_fields("", |text, field| text ++ field.value.show())
  }
}

fn main() -> i64 { 0 }
```

```error
'show' needs each field to have 'Show'. Write 'derived needs Show'
```

A field in a derived body is known to have only the trait being derived. Name the others it needs after `derived needs`.

## this closure captures ..., a ... with no ..., and ... is used on ...

```qdx
pub opaque record Secret { value: i64 }

fn hider(s: Secret) -> fn(i64) -> i64 { |x| x + s.value }

fn main() -> i64 {
  if hider(Secret(value: 2)) == hider(Secret(value: 2)) { 0 } else { 1 }
}
```

```error
this closure captures 's', a 'Secret' with no 'Equal', and 'Equal' is used on 'fn(i64) -> i64' at
```

A trait used on a function type goes through the captured values of every closure that can reach that use (or every closure of that type for a trait such as `Decode`, which can construct any of them), since two closures are equal only when their captured values are. Here `==` compares two closures that each hold a `Secret`, an opaque type with no `compared as` view, so it has no `Equal`. Either give the captured type the trait, capture a value that already has it (such as `let v = s.value;` before the closure), or keep such closures out of values that reach the trait, since calling, passing and storing a closure needs nothing from what it captures.

## 'fold_fields' and 'build_case' take apart a record, a union or a function value, and ... is none of them

```qdx
trait Counted {
  fn count(self) -> i64
}

impl Counted for i64 {
  fn count(self: i64) -> i64 { self.fold_fields(0, |n, field| n + 1) }
}

fn main() -> i64 { 5.count() }
```

```error
'fold' and 'build' only work on records, unions and function values, not 'i64'
```

An integer, `bool`, `string` or `bytes` has no fields to walk, so its `impl` reads the value itself.

## ... looks at the cases of ..., which is opaque

```qdx
fn counted[T](value: T) -> i64 { case_count[T]() }

fn main() -> i64 {
  let m: Map[i64, i64] = empty_map();
  counted(m)
}
```

```error
'case_count' looks at the cases of 'Map[i64, i64]', which is opaque, so its cases are hidden
```

A shape function in a generic function is worked out for each type it is copied for, and an opaque type keeps its cases to its own directory. `type_name` and `type_notes` are still allowed. Ask the type's directory for what you need, or compare it through its view.

## 'fold_fields' goes through the fields of a value of the type being derived

```qdx
trait Sized {
  fn size(self) -> i64 derived {
    5.fold_fields(0, |total, field| total)
  }
}

fn main() -> i64 { 0 }
```

```error
'fold' goes through the fields of a value of the type being derived, but this is i64
```

## 'field' here has ...

```qdx
trait Sized {
  fn size(self) -> i64 derived {
    self.fold_fields(0, |total, field| field.width)
  }
}

fn main() -> i64 { 0 }
```

```error
'field' here has name, index, notes and value, not 'width'
```

`fold_fields`, `map_fields` and `map_fields_with` give `name`, `index`, `notes` and `value`, `fold_fields_with` gives `left` and `right` in place of `value`, and `build_case` gives `name`, `index` and `notes`. `field.type` is a type, written where a type goes.

## 'field.type' is a type, so it is written where a type goes

```qdx
trait Read {
  fn read_from(input: string) -> Part[self, string] derived {
    build_case[self](0, input, |rest, field| {
      let t = field.type;
      Part(value: decode[i64](rest, 0).unwrap().value, state: rest)
    }, || panic("no case"))
  }
}

fn main() -> i64 { 0 }
```

```error
'field.type' is a type, so it is written where a type goes, as in decode[field.type](input, at)
```

`field.type` names the type of the field a reflection closure is walking or building, so it goes only in type brackets or annotations, not as a value.

## '...' is known only in the closure of a form like 'fold_fields'

```qdx
record Pair { a: i64, b: f.type }

fn main() -> i64 { 0 }
```

```error
'f.type' is known only in the closure of a form like 'fold_fields', where 'f' is the field it is given
```

A type such as `f.type` exists only where a reflection closure of a derived body has the field `f`. A macro names the type of a field with a [type parameter]({{< relref "/language/macros#going-through-a-type" >}}) of its closure.

## 'others' is only the last arm of a match in an impl

```qdx
trait Renamed {
  fn rename(self) -> self derived {
    self.map_fields(|field| field.value.rename())
  }
}

impl Renamed for i64 {
  fn rename(self: i64) -> i64 { self }
}

union Term { Name(value: i64), Number(value: i64) }

impl Renamed for Term {
  fn rename(self: Term) -> Term {
    match self {
      others => derived self.rename(),
      Name(value) => self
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
union Term { Name(text: string), Number(value: i64) }

fn first(t: Term) -> i64 {
  match t {
    Number(value) => value,
    others => derived t.first()
  }
}

fn main() -> i64 { 0 }
```

```error
an 'others' arm calls the derived version of its function, but only a function in an impl has one
```

The same message, with its own reason, comes when `derived` is not followed by a call of the same function, when the type cannot have the derived version, for example because a field type lacks the trait, or when the `match` is on neither `self` nor a field of `self` whose type is a union.
