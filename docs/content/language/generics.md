---
title: Type parameters and traits
weight: 9
---

## Type parameters

A record or union can take type parameters in brackets after its name. Each use of the type gives them, so `Pair[string, i64]` is a `Pair` whose `A` is `string` and whose `B` is `i64`, and it is a different type from `Pair[i64, i64]`. A type parameter starts with a capital letter, and it cannot be the name of a type.

```qdx
union Seq[T] { Done(), More(head: T, tail: Seq[T]) }

record Pair[A, B] { first: A, second: B }

fn total(self: Seq[i64], sum: i64) -> i64 {
  match self {
    Done() => sum,
    More(head, tail) => tail.total(sum + head)
  }
}

fn main() -> i64 {
  let p = Pair(first: "items", second: More(head: 20, tail: More(head: 22, tail: Done())));
  p.second.total(0)
}
```

```status
42
```

The type arguments of a record or case being made are worked out by the compiler, first from the type its position expects and then from its field values. Above, `p.second` gets `Seq[i64]` from the 20, and the inner `Done()` gets `i64` from the `More` around it. Where nothing settles them, as in `let nothing = Done();`, write them in brackets after the name (`Done[i64]()`) or annotate the `let` (`let nothing: Seq[i64] = Done();`).

A function can take type parameters too. Its type arguments are worked out at each call from the arguments and the expected result, or written in brackets: `count[string](names, 0)`. Writing `explicit` before a function's type parameter, as in `fn as_zero[explicit T: Integer]() -> T`, requires every call to write that type argument in brackets instead of leaving it to inference. The parameters marked `explicit` come first, and a call writes either those or all of them, so a function `fn read[explicit T, S](source: S) -> T` is called as `read[i64](text)`. Records, unions and `impl` headers cannot mark a type parameter `explicit`.

```qdx
union Seq[T] { Done(), More(head: T, tail: Seq[T]) }

fn count[T](self: Seq[T], so_far: i64) -> i64 {
  match self {
    Done() => so_far,
    More(_, tail) => tail.count(so_far + 1)
  }
}

fn main() -> i64 {
  More(head: "a", tail: Done()).count(0) + More(head: 7, tail: More(head: 8, tail: Done())).count(0)
}
```

```status
3
```

A value whose type is a type parameter can be stored, handed on, returned and kept through a region, but a generic function or declaration cannot add to it or look inside it, and can compare it only when the parameter has a constraint.

A function's type parameter can carry constraints, each of which names a [trait]({{< relref "/language/generics#traits" >}}), and several are joined with `+`, as in `T: Show + Equal`. `std/ops` declares a trait for each operator, as [other types]({{< relref "/language/operators#operators-on-other-types" >}}) lists, and a record or union gets the two traits behind comparison with `#[derive(Equal, Order)]`.

- `T: Equal` takes any type that `==` works on, and lets the function use `==` and `!=` on its `T` values.
- `T: Order` takes any type that has an order, and lets the function use `<`, `<=`, `>` and `>=`. `==` needs `Equal` as well, since it never falls back to `order`.
- `T: Add`, and the trait of each other operator, lets the function use that operator, which calls the `impl` the type is copied with.

Each copy of the function compares the way its type does, as [comparing values]({{< relref "/language/operators#comparing-values" >}}) describes. The compiler checks the constraint at each call, so a mistake is reported where the function is called, not inside it. Records and unions cannot put a constraint on their type parameters.

```qdx
fn smaller[T: Order](a: T, b: T) -> T { if a < b { a } else { b } }

fn main() -> i64 {
  if smaller("pear", "fig") == "fig" { smaller(7, 5) } else { 0 }
}
```

```status
5
```

There is no way to ask that a type parameter support `+`, so a function that needs it is written for the concrete type.

A generic function that calls itself, directly or through other generic functions, passes its own type parameters on unchanged, or a part of them, as a function on `List[List[i64]]` may call itself on a `List[i64]`. The compiler makes one copy of each generic function for each set of type arguments it is called with, and this rule keeps that number finite, because the type arguments can only shrink.

### Trait parameters

A function can also take traits. `trait C` among its type parameters stands for the traits that a call decides, and it is used where a trait goes.

```qdx
fn map_both[trait C, A: C, B: C, R](a: A, b: B, f: fn[F: C](F) -> R) -> (R, R) { (f(a), f(b)) }

fn main() -> i64 {
  print("{}", map_both(3, true, fn[F: Show]|x| x.show()));
  print("{}", map_both(3, "a", fn[F: Hash]|x| 1));
  0
}
```

```output
("3", "true")
(1, 1)
```

`map_both` works for every trait, so a library writes one such function and not one for `Show` and another for `Hash`. The value `f` is a [function that works for every type]({{< relref "/language/functions#functions-that-work-for-every-type" >}}).

- **The call decides `C`** from the functions it is given, as every trait they ask for together. `C` can stand for one trait, several or none. A call can also write it with the other type arguments, as in `map_both[Show + Hash, i64, bool, string](...)`.
- **The closure writes its traits.** Nothing else in the call names them, so `|x| x.show()` alone is refused there. A function passed by its name brings the traits of its own type parameters.
- **The function knows nothing about `C`.** A value declared `A: C` can go to something that asks for `C`, and nothing more can be done with it. `A: C + Show` allows `show` as well, and `C` is then the traits beside `Show`.
- **It costs nothing.** `C` is gone once the function is copied for a call.

Records, unions, traits and impls can have trait parameters too. A record then holds functions for the traits its type names.

```qdx
record Rule[trait C] { name: string, run: fn[F: C](F) -> string }

fn apply[trait C, A: C](r: Rule[C], value: A) -> string {
  let run = r.run;
  r.name ++ " " ++ run(value)
}

fn main() -> i64 {
  let plain = Rule(name: "plain", run: fn[F: Show]|x| x.show());
  print("{} {}", apply(plain, 1), apply(plain, true));
  0
}
```

```output
plain 1 plain true
```

- **`C` is part of the type.** `plain` is a `Rule[Show]`, which is not a `Rule[Hash]`, and `Rule[Show + Hash]` is the same type as `Rule[Hash + Show]`.
- **An impl names the traits it is for**, as in `impl Visitor[Show] for Printer` for a `trait Visitor[trait C]`. An impl for a type with a trait parameter takes it as any other, as in `impl[trait C] Named for Rule[C]`.
- **A function type and a closure** declare none of their own and use the ones around them.

## Traits

A trait names functions that a type can have. Inside a trait, `self` stands for the type that has it, so a first parameter written as plain `self` is a value of that type and the function is [called with a dot]({{< relref "/language/functions#calls-with-self" >}}). An `impl` gives one type its own version of each function, written as an ordinary function with the type filled in.

```qdx
trait Show {
  fn show(self) -> string
}

record Point { x: i64, y: i64 }

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
}

impl Show for Point {
  fn show(self: Point) -> string { "(" ++ self.x.show() ++ ", " ++ self.y.show() ++ ")" }
}

fn twice[T: Show](value: T) -> string { value.show() ++ " " ++ value.show() }

fn main() -> i64 { print("{}", twice(Point(x: 1, y: 2))) }
```

```output
(1, 2) (1, 2)
```

- **Calls.** `p.show()` calls the version for the type of `p`, chosen when the program is compiled, so it costs the same as a call to an ordinary function. A trait function without a `self` parameter, such as `fn start() -> self`, is called with its type in brackets, as in `start[Point]()`.
- **Constraints.** A generic function that calls a trait function on its `T` declares `T` with that trait, and each call to the generic function needs an `impl` for the type it is given.
- **The impl.** It gives every function of the trait that has no [default body](#default-bodies), each with the trait's parameters and result where `self` is the type, and nothing the trait does not have. It takes no `pub`.
- **Type parameters of a trait function.** A trait function can take type parameters of its own, with constraints, as in `fn fed[M: mixer](self, state: M) -> M`, and a call works them out from its arguments as for any generic function. The `impl` writes them in the same order with the same constraints, under any names it likes, as `fn fed[N: mixer](self: Pair, state: N) -> N`. A derived body uses them as the trait wrote them.
- **Generic types.** One `impl` serves every instance of a generic type. It takes the type's parameters in brackets, each once, with the constraints its functions need, as in `impl[T: Show] Show for List[T]`. A type such as `List[bool]` then has the trait only when `bool` has `Show`.
- **One per type.** An `impl` of a trait for a type lives in the directory that declares the trait or the one that declares the type, or beside the trait when the type is built in. So a workspace has at most one `impl` for each trait and type.
- **Names.** A trait's functions belong to the trait's directory, so another directory writes them with its address, as in `p.show@texts()`.

`Equal` and `Order` are ordinary traits whose functions have [default bodies](#default-bodies). `#[derive(Equal, Order)]` compares a type by its fields, or through `compared as` and `ordered as` on an opaque type, and its directory can write an `impl` instead that gives `==` or `<` another meaning.

Prefer small traits, each with one job, such as `Show` or `Hash`, to large bundles. A small closed set of choices stays a union with a `match`, which keeps every case written out.

### Default bodies

A trait function can have a body. An `impl` that leaves the function out takes that body, and one that writes it uses its own.

```qdx
trait Area {
  fn area(self) -> i64

  fn label(self) -> string { "area " ++ self.area().show() }
}

record Square { side: i64 }

record Room { width: i64, depth: i64 }

impl Area for Square { fn area(self: Square) -> i64 { self.side * self.side } }

impl Area for Room {
  fn area(self: Room) -> i64 { self.width * self.depth }
  fn label(self: Room) -> string { "a room" }
}

fn main() -> i64 { print("{}, {}", Square(side: 3).label(), Room(width: 2, depth: 4).label()); 0 }
```

```output
area 9, a room
```

- **The body is checked once**, where the trait is written, even when nothing uses it. It can call the other functions of the trait on `self`, and anything the trait's own directory can use.
- **A type has a trait only when an `impl` says so.** When every function has a default body, `impl Area for Square {}` is enough.
- **The body can use a [macro]({{< relref "/language/macros#going-through-a-type" >}})** to go through the fields of the type that takes it. A field without a trait the macro asks for is an error at the `impl`. In the program's own directory it is found even when nothing calls the function, and in another directory when the program uses the trait on that type. Testing a directory makes it the program's own.

### Deriving traits

A record or a union can list traits in `#[derive(...)]` above its declaration. Each one means the same as an empty `impl` of that trait for the type.

```qdx
trait Named { fn name(self) -> string { "thing" } }

trait Priced { fn price(self) -> i64 { 10 } }

#[derive(Named, Priced)]
record Lamp { watts: i64 }

#[derive(Named)]
record Box[T] { value: T }

fn main() -> i64 {
  let lamp = Lamp(watts: 5);
  print("{} {} {}", lamp.name(), lamp.price(), Box(value: lamp).name());
  0
}
```

```output
thing 10 thing
```

- **Every function of a listed trait has a default body.** A trait with a function that has none is an error at its name in the list.
- **A type with its own version of a trait** leaves the trait out of the list and writes the `impl`. Doing both is an error, and so is listing a trait twice.
- **On a generic type every type parameter needs the trait.** `Box` above has `Named` as if by `impl[T: Named] Named for Box[T] {}`. Write that `impl` yourself when a type can ask for less.
- **A trait is listed by its name alone**, with its address if it needs one, as in `#[derive(Named@shop/names)]`. A trait with type parameters takes their defaults, and an `impl` gives it others.
- **Other types use an `impl`**, since a list or a tuple has no declaration to write the traits above.

### Traits that ask for others

`trait Titled: Named` asks every type with `Titled` to have `Named` too, and `+` joins several, as in `trait Loud: Titled + Show`.

```qdx
trait Named { fn name(self) -> string }

trait Titled: Named { fn title(self) -> string { "the " ++ self.name() } }

record City { of: string }

impl Named for City { fn name(self: City) -> string { self.of } }

impl Titled for City {}

fn shown[T: Titled](x: T) -> string { x.title() ++ ", or " ++ x.name() }

fn main() -> i64 { print("{}", shown(City(of: "Rome"))); 0 }
```

```output
the Rome, or Rome
```

A default body can call the functions of the traits it asks for, and so can a function whose type parameter has the trait. An `impl` for a type without them is refused.

### Traits with type parameters

A trait can take type parameters in brackets after its name, so one type can have it several times, once for each type its functions work with. A parameter written `out` is decided by the `impl` rather than by the call, and any parameter can give a default after `=`, written with `self` and the parameters before it.

```qdx
trait Scaled[R, out O = self] {
  fn scale(self, by: R) -> O
}

record Pair { x: i64, y: i64 }

impl Scaled[i64] for Pair {
  fn scale(self: Pair, by: i64) -> Pair { Pair(x: self.x * by, y: self.y * by) }
}

impl Scaled[Pair, i64] for Pair {
  fn scale(self: Pair, by: Pair) -> i64 { self.x * by.x + self.y * by.y }
}

fn twice[T: Scaled[i64]](value: T) -> T { value.scale(2).scale(2) }

fn main() -> i64 { twice(Pair(x: 1, y: 2)).scale(Pair(x: 1, y: 1)) }
```

```status
12
```

- **Arguments.** An `impl` or a constraint writes the trait's arguments in order and may stop before any parameter that has a default, which then takes it, so `impl Scaled[i64] for Pair` is `impl Scaled[i64, Pair] for Pair`. Once a parameter has a default, every parameter after it has one.
- **Choosing the impl.** The arguments that are not `out` are the inputs, and a call takes the `impl` whose inputs are the types of its arguments, so `p.scale(2)` and `p.scale(q)` above call different functions, and the result has the type the chosen `impl` gives its `out` parameter. Two `impl`s for one type with the same inputs are refused. When the type has `impl`s but none takes the arguments, the call is refused with the trait and the argument types named.
- **Literals.** A literal whose type is not decided yet takes the type of the one `impl` its kind of literal fits, as `2` takes `i64` above. When it fits more than one, the call is refused until the literal has a type.
- **Inputs have a shape.** An `impl` is chosen by the type of each input, so an input written as one of the `impl`'s own type parameters, which could be any type, is refused.
- **Constraints.** `T: Scaled[i64]` lets the body call `scale` on a `T` with an `i64` and gives the result the type `T`, its default. Each call to the generic function needs that `impl` for the type it is given.
- **Placement.** When the `self` type is built in, the `impl` lives beside the trait or in the directory that declares the first of the trait's arguments that is not built in.
- **Operators.** Each operator is a trait with type parameters in `std/ops`, so an `impl` such as `impl Multiply[f64] for Vector` gives `Vector * 2.0` its meaning, as [other types]({{< relref "/language/operators#operators-on-other-types" >}}) describes.
- **Default bodies.** When every parameter has a default, a [default body](#default-bodies) works with the parameters at their defaults, so `other: R` with `R = self` has the type of `self`. Only an `impl` with the default arguments can leave such a function out, and one with other arguments writes it. When a parameter has no default, the body works for any argument.
- **Derived functions.** A trait with type parameters can have [derived functions]({{< relref "/language/generics#derived-functions" >}}) when every parameter has a default. The body is checked with each parameter at its default, so `other: R` with `R = self` has the type being derived, and a `needs` entry takes the defaults for each field's type, so `needs Add` asks each field's type `F` for `Add[F, F]` and lets the body write `field.left + field.right`. A `needs` entry can also write the arguments, with `self` standing for each field's type. A record or union without its own `impl` gets the derived one for the default arguments only, beside any `impl`s written for other inputs, and an `others` arm can hand cases to it only from an `impl` with the default arguments.

### Closed traits

A closed trait lists its types after `=` and has no functions, as Go's type sets do. Every listed type has it with nothing more written, and no `impl` can give it to another type.

```qdx
trait Whole = u8 | i16 | i64

fn doubled[T: Whole](self: T) -> T { self + self }

fn narrowed[T: Whole](value: i64) -> T { T(value) }

fn main() -> i64 {
  let small: u8 = 200;
  let wrapped: i16 = narrowed(65530);
  i64(small.doubled()) + i64(wrapped)
}
```

```status
138
```

- **Checked for every member.** A function whose type parameter has a closed trait is checked once for each listed type, with the parameter replaced by that type. Its body may use whatever every member allows, such as operators, comparisons, conversions written `T(x)` or `i64(x)`, number literals and functions called with a dot, so a literal that one member cannot hold is an error even when no call uses that member. A function that compiles therefore works for every member.
- **Copies.** A call uses the checked copy for its type, so `self + self` for a `u8` is one 8-bit addition, with no call in between.
- **Impls.** An `impl` for the parameter of a closed trait, as in `impl[T: Whole] Show for T`, is an `impl` for each member, checked as that member's own.
- **Defaults.** When nothing at a call decides a type parameter whose closed trait lists only number types, it takes the type an undecided literal would. It becomes `f64` when the trait lists only float types and `i64` otherwise, so `arg(1).parse().unwrap() + 1` reads an `i64`.

### Derived functions

A trait function can have a `derived` body, written once over a type's fields. Every record and union without its own `impl` of the trait then has the trait, provided every field the body calls the trait on has it too, so adding a field or a case needs no edit anywhere else.

```qdx
trait Show {
  fn show(self) -> string derived {
    let inside = self.fold_fields("", |text, field| {
      text ++ (if field.index == 0 { "" } else { ", " }) ++ field.name ++ ": " ++ field.value.show()
    });
    self.case_name() ++ "(" ++ inside ++ ")"
  }
}

impl Show for i64 {
  fn show(self: i64) -> string { self.to_text() }
}

record Point { x: i64, y: i64 }

union Shape { Circle(centre: Point, radius: i64), Dot() }

fn main() -> i64 { print("{}", Circle(centre: Point(x: 1, y: 2), radius: 3).show()) }
```

```output
Circle(centre: Point(x: 1, y: 2), radius: 3)
```

Inside a derived body (or in any function on a concrete record, union, tuple or function type), these five reflection methods walk and rebuild a value's fields:

- **`value.fold_fields(start, |state, field| body)`** runs `body` once for each field of `value`, in declaration order, with `state` holding the result so far, and gives the last result. For a union it goes through the fields of the case the value holds. In the body, `field.value` is the field, `field.name` its name as a `string`, `field.index` its position from 0 and `field.notes` its [notes]({{< relref "/language/generics#notes" >}}) as a `List[Note]`.
- **`left.fold_fields_with(right, start, |state, field| body, || Other)`** goes through two values side by side as `field.left` and `field.right`, and runs `other` when they hold different cases of a union.
- **`value.map_fields(|field| body)`** makes a value of the same case as `value`, with `field.value` giving each old field and `body` giving each new field.
- **`value.map_fields_with(start, |state, field| body)`** does the same while threading `state` through each field; `body` returns a `Part(value: ..., state: ...)` and the call returns a `Part[T, S]` with the rebuilt value and final state.
- **`build_case[T](index, start, |state, field| body, || Other)`** makes the case of `T` at `index` (or a record at index 0), with `body` returning `Part(value: ..., state: ...)`, and runs `other` when there is no such case.

In any of these closures, `field.type` is the type of the field, written where a type goes, as in `decode[field.type](input, at)`. An `if` whose condition is known once the body is unrolled for a type, such as `if type_holds[field.type, Leaf]() { ... } else { ... }`, keeps only the branch it takes for each field, so the other branch is not checked for that field. `Part[V, S]` is a record of the prelude, found by name from the file the body is written in, as the brackets of a list are.

The same methods work in an `impl`'s functions and in ordinary functions on any concrete record, union or tuple, where they are unrolled for that type before the body is checked, so each field has its own type and the body may use anything that type has.

```qdx
trait Summed {
  fn total(self) -> i64
}

impl Summed for i64 {
  fn total(self: i64) -> i64 { self }
}

record Point { x: i64, y: i64, z: i64 }

impl Summed for Point {
  fn total(self: Point) -> i64 { self.fold_fields(0, |sum, field| sum + field.value.total()) }
}

fn main() -> i64 { Point(x: 1, y: 2, z: 3).total() }
```

```status
6
```

The shape functions inspect a type and work in any function, not only a derived body. `value.case_index()`, `value.case_name()` and `value.case_notes()` return the case a value holds and its notes. `value.case_number()` returns the number the value is stored as, which costs nothing. It differs from `case_index` once a union packs a case into its number, since such a case takes one number for each value its fields can hold. Those bits ignore a field type's own `equals`, so hash, compare, sort and encode by `case_index`, which costs the same single read for a union with no packed case. `case_count[T]()` counts the cases of `T`, `case_name_at[T](index)` returns the name of the case at `index` (or `""` past the last), and `case_notes_at[T](index)` returns its notes (or `[]` past the last). `type_name[T]()` returns the type's name without its directory, and `type_notes[T]()` returns the notes attached to `T`. `type_holds[A, B]()` is `true` when a value of `A` can contain a value of `B`, either because `A` is `B` or because one of its fields can reach `B` through any field type, generic type argument or opaque type's fields. A function type holds nothing, since a closure's captured values are not fields. A non-union type has one case named after the type, so a record gives 0, its own name and its own notes. In a generic function each call is evaluated for the concrete type it is copied for. On an `opaque` type every shape function except `type_name` and `type_notes` is refused, since the cases are hidden. `find_case[T](name)` in `std/reflect` finds a case by name as a `Option[i64]`, built on `case_count` and `case_name_at`.

### Notes

A `record`, a `union`, a union case or a field can carry notes written in `#[...]` before it (and before `pub` on a public type). Each entry is a flag (`#[positional]`) or a name and a constant `string`, `i64` or `bool` expression (`#[short = "o", default = "build/out"]`). Several `#[...]` groups may be stacked. Notes have no effect by themselves. Instead, reflection reads them as `List[Note]` (`std/reflect/`) through `field.notes`, `type_notes[T]()`, `case_notes_at[T](index)` and `value.case_notes()`.

`#[derive(...)]` before a record or a union [gives it traits](#deriving-traits). It is not a note, so reflection does not list it.

There are two exceptions. A [`static`]({{< relref "/language/functions#statics" >}}) takes `#[keep]` and no other note. The compiler reads the notes of `main` to name the program in its executable. In the program's own directory, `main` can carry `name` and `version`, both strings and given together.

```qdx
#[name = "mosaic", version = "1.2.0"]
fn main() -> i64 { 0 }
```

The name is printable ASCII without `"` or `\`, and the version is one to four numbers between dots, each at most 65,535. On Linux both go into the executable as the package metadata of UAPI.8 ("Package Metadata for Executable Files"), which `systemd-coredump`, `systemd-analyze inspect-elf` and `readelf --notes` show. On Windows they go in as the same metadata, and as the version information that a file's Properties in Explorer shows. The metadata is JSON with the keys `name`, `version` and `architecture`. In an ELF file it is a note owned by `FDO` of type `0xcafe1a7e`, in a loaded section with a `PT_NOTE` program header of its own, so a core dump keeps it too, and in a PE file it is the JSON alone, ending in a zero byte, in a section named `.pkgnote`.

A [macro]({{< relref "/language/macros" >}}) can read the notes of a type and fail the build at a field whose notes are wrong.

```qdx
#[about = "Server settings"]
record Settings {
  #[help = "Port number", default = 8080]
  port: i64
}

const fn count_documented[T]() -> i64 {
  cases_of[T]().fold(0, |done, c| c.fields.fold(done, |count, f| {
    if not f.notes.has_note("help") { fail_at(f.at, "field '" ++ f.name ++ "' needs a 'help' note") };
    count + 1
  }))
}

fn main() -> i64 { $(count_documented[Settings]()) + type_notes[Settings]().len() }
```

```status
2
```

### Rules of derived functions

The body of a derived function is checked once, where the trait is written. All a field is known to have is the trait being derived, so `field.value.show()` is allowed and `field.value + 1` is not. A body that needs more of the fields says so, as in `derived needs Equal`, which lets it use `field.left == field.right`.

- **When a type has the trait.** It has its own `impl`, or it is a record or union whose field types all have the needs and have the trait wherever the body, unrolled for the type, calls a trait function on the field. A field the body only passes along, or leaves out with a branch that is known once the body is unrolled, needs nothing. Otherwise a use of the trait for it is refused with the field that lacks it.
- **Bodies that look at no field.** A derived body without `fold_fields`, `fold_fields_with`, `map_fields`, `map_fields_with`, `build_case` or a shape function needs only what it names in `needs`, so it works for every record and union that has those traits, an opaque type included, and runs on the value itself.
- **Opaque types.** Their fields are never taken apart. A derived function runs on the value the type's `compared as` or `ordered as` function gives, so an `OrderedMap` is shown as its entries. An opaque type without a view needs an `impl` beside it.
- **Cost.** Each reflection walk becomes plain code for each type, one step per field, so it costs what a hand-written `impl` would.

A pass over a tree usually handles a few cases and rebuilds the rest unchanged. Inside an `impl`, a `match` can end with an `others` arm that gives every case not written out to the derived version of the same function, which applies the function to each field and rebuilds the case. Calls on the fields still reach the `impl`, so the cases written out are used all the way down.

```qdx
trait Renamed {
  fn rename(self, suffix: string) -> self derived {
    self.map_fields(|field| field.value.rename(suffix))
  }
}

impl Renamed for i64 {
  fn rename(self: i64, suffix: string) -> i64 { self }
}

impl Renamed for string {
  fn rename(self: string, suffix: string) -> string { self }
}

#[derive(Equal)]
union Term { Name(text: string), Number(value: i64), Add(left: Term, right: Term) }

impl Renamed for Term {
  fn rename(self: Term, suffix: string) -> Term {
    match self {
      Name(text) => Name(text: text ++ suffix),
      others => derived self.rename(suffix)
    }
  }
}

fn main() -> i64 {
  let t = Add(left: Name(text: "x"), right: Add(left: Number(value: 1), right: Name(text: "y")));
  if t.rename("1") == Add(left: Name(text: "x1"), right: Add(left: Number(value: 1), right: Name(text: "y1"))) { 0 } else { 1 }
}
```

```status
0
```

`others` is allowed only as the last arm of a `match` in an `impl` or in a function of a family with a derived function, below, and its body is the derived call of that same function, written after `derived`. The `match` is on `self`, or on a field of `self` whose type is a union, and every other `match` still covers each case by hand. Each case `others` stands for runs the derived body unrolled for that case, so the value's case is read once, and the derived body's parameters stand for the function's own in order, whatever they are named.

### Derived functions without a trait

Functions that take `self` and share a name, as described under calls with `self`, can have a derived function of their own. It is written once, with `self` and no type, followed by `derived` and a body, as a trait function's derived body is, and it serves every record and union for which no function of the family is written. The family's other functions take what it takes, with `self` given a type, and a call on a type with its own function uses that one.

```qdx
record Leaf { n: i64 }

union Tree { Node(left: Tree, right: Tree), Tip(value: Leaf, weight: i64) }

fn leaves(self, sum: i64) -> i64 derived {
  self.fold_fields(sum, |s, field| if type_holds[field.type, Leaf]() { field.value.leaves(s) } else { s })
}

fn leaves(self: Leaf, sum: i64) -> i64 { sum + self.n }

fn main() -> i64 {
  let t = Node(left: Tip(value: Leaf(n: 2), weight: 7), right: Tip(value: Leaf(n: 3), weight: 9));
  t.leaves(0)
}
```

```status
5
```

Everything about derived bodies holds for it unchanged, and a function of the family can end a `match` with `others => derived self.f(...)`, which gives the cases it does not write to the derived function. A function of the family may be for one instance of a generic type, such as `List[i64]`, which then comes before the derived function for that instance while other lists use the derived one. The `weight` above needs no `leaves`, since the derived body calls it only on fields that can hold a `Leaf`.

A record that keeps its case in one field alongside shared fields is walked by matching on that field. For each case `others` covers, the compiler runs the record's derived body with that field's case already known. The body's call on that field then goes straight to the field type's derived body for that case, unless the field's type defines its own function, which is called as usual.

```qdx
record Leaf { n: i64 }

union Form { Tip(value: Leaf), Fork(left: Node, right: Node), Hidden(inner: Node) }

record Node { line: i64, form: Form }

fn leaves(self, sum: i64) -> i64 derived {
  self.fold_fields(sum, |s, field| if type_holds[field.type, Leaf]() { field.value.leaves(s) } else { s })
}

fn leaves(self: Leaf, sum: i64) -> i64 { sum + self.n }

fn leaves(self: Node, sum: i64) -> i64 {
  match self.form {
    Hidden(_) => sum,
    others => derived self.leaves(sum)
  }
}

fn main() -> i64 {
  let hiding = Node(line: 3, form: Hidden(inner: Node(line: 4, form: Tip(value: Leaf(n: 3)))));
  Node(line: 1, form: Fork(left: Node(line: 2, form: Tip(value: Leaf(n: 2))), right: hiding)).leaves(0)
}
```

```status
2
```
