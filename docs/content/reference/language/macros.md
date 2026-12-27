---
title: Macros
weight: 11
---

A macro is a function that runs in the compiler and writes code for the program. It is written in ordinary qdx, and the code it writes is checked like any other.

```qdx
const fn power_code(base: Code[i64], exponent: i64) -> Code[i64] {
  if exponent == 0 { code { 1 } }
  else {
    let rest = power_code(base, exponent - 1);
    code { $base * $rest }
  }
}

fn cube(n: i64) -> i64 { $(power_code(code { n }, 3)) }

fn main() -> i64 { print("{}", cube(2)) }
```

```output
8
```

`cube` is compiled as `n * (n * (n * 1))`. The `if` and the calls of `power_code` are gone before the program exists.

- **`const fn`** marks a function whose body can run in the compiler. It can still be called by the program as an ordinary function.
- **`code { ... }`** is code for the program. Its type is `Code[T]`, where `T` is the type of the value the code gives.
- **`$`** runs something in the compiler and puts the result in the code around it. `$name` puts in a name, and `$(...)` the result of an expression.

## The two stages

Every name belongs to the stage that made it. In `power_code`, `exponent` is a name of the compiler, so the program sees it only through `$exponent`. In `cube`, `n` is a name of the program, so the compiler can only pass it on as `code { n }`. Types, constants and `const` parameters belong to both.

- **What `$` takes** is code, or a value made of numbers, `bool`, `char`, `string`, `bytes`, vectors and functions, and records, unions, tuples, lists, `Vec`s and maps of these. A value becomes the code that makes it, and is stored once in the executable where it would otherwise take heap. A `pointer` is refused, since an address in the compiler means nothing in the program.
- **A piece runs each time it is put in.** A macro that needs a value twice binds it first, as in `code { let v = $value; v * v }`.
- **A closure can take in a piece**, as `|x| x * $n` does. The piece stands where its `$` is, so it runs at each call of the closure, and the closure holds the variables it names as if it were written by hand. To run a piece once, bind it before the closure, as in `let by = $n;`. A closure cannot hold a variable made with `let mut`, in a piece as anywhere else.
- **Names keep their meaning.** A name in a `code` block is looked up in the file the block is written in. A name bound in a block never meets one of the caller.
- **A `const fn` calls only `const fn`s**, but a closure in a `code` block runs in the program and calls any function. A `const fn` has no `extern` functions, input or output. The same source therefore gives the same program on every machine.
- **A `const fn` can have a `$` of its own**, outside any `code` block. It is then written like a function that is not `const`, with names of the program and with its `code` blocks inside the `$`. When it runs in the compiler, the code that the `$` gives runs there too.
- **A `const fn` cannot use `case_number`**, because how a value is stored is known only once the program is finished. `case_index` gives the case of a value in both stages. For a function, the compiler can only compare what it gives with the same of another function.
- **Functions compare in the compiler as they do in the program**, by the hash of their code. The compiler finishes both functions first, with everything they call, so a function cannot ask this about itself while it is being compiled.

```qdx
const fn scaled(items: Code[List[i64]], by: Code[i64]) -> Code[List[i64]] { code { $items.map(|x| x * $by) } }

fn main() -> i64 {
  let x = 10;
  let items = [1, 2, 3];
  print("{}", $(scaled(code { items }, code { x })));
  0
}
```

```output
[10, 20, 30]
```

The `x` of the caller and the `x` of the closure stay two different names.

A mistake in a `code` block is found where the macro is written, even when nothing uses the macro. A `const fn` that calls itself with the same arguments is refused, since it would never end. One that keeps growing, as with `n + 1`, runs until it is interrupted or memory runs out.

## Refusing a use

A macro refuses to go on with `panic`, as any function does. In the compiler that is an error at the call that ran the macro.

```qdx
const fn digit_code(n: i64) -> Code[i64] {
  if n > 9 { panic("a digit is at most 9, and this one is {}", n) };
  code { $n }
}

fn main() -> i64 { $(digit_code(12)) }
```

```error
a digit is at most 9, and this one is 12
```

`fail_at(place, message)` puts the error at another place in the source, such as `f.at` for a field. When the `$` is in a library, or in a generic function or a default body, both name the call in the program that led to it.

## Going through a type

`cases_of[T]()` gives the cases of a type as ordinary values, and a record or a tuple is one case. To take a value apart, `by_case` calls a function once for each case and writes a `match` with the code it gets back.

```qdx
trait Measured { fn size(self) -> i64 }

impl Measured for i64 { fn size(self: i64) -> i64 { 8 } }

impl Measured for string { fn size(self: string) -> i64 { self.len() } }

const fn size_code[T](value: Code[T]) -> Code[i64] {
  by_case(value, |c, held| c.fold(code { 0 }, fn[F: Measured]|so_far, f| {
    let part = held.get(f);
    code { $so_far + $part.size() }
  }))
}

record User { age: i64, name: string }

fn main() -> i64 {
  let u = User(age: 31, name: "ann");
  print("{}", $(size_code(code { u })))
}
```

```output
11
```

- **A case** has `name`, `index`, `notes`, `at` and `fields`. The name of a tuple's case is `""`.
- **`c.fold`** calls a function once for each field, and hands on what it gave for the field before. `c.map` puts what it gives for each field in a list.
- **The fields have different types**, so the function [works for every type]({{< relref "/reference/language/functions#functions-that-work-for-every-type" >}}). In the closure above, `F` is the type of the field `f`, and `F: Measured` lets the body use `size` on it.
- **A field** is a `Field[T, F]`, the field of type `F` of a `T`. It has `name`, `index`, `notes` and `at`. The items of a tuple are named `0`, `1` and so on.
- **`held.get(f)`** is the code that reads the field `f`, and its type is `Code[F]`.
- **Every field has the traits the closure asks for.** Otherwise the program that uses the macro does not compile, and the error names the field, its type and the trait. A trait that the closure uses without asking for it is an error where the macro is written.

`c.fields` lists the names, places and notes of the fields without their types, for a macro that needs only those.

`c.choose` keeps some of the fields, and only those are opened and need the traits. The choice can use what the type itself says about a field, which is its name, its notes, its place and, with `c.field_holds[X](f)`, whether a value of its type can have an `X` in it. It cannot ask which traits the field has, so an `impl` added elsewhere never changes which fields a macro opens.

```qdx
trait Measured { fn size(self) -> i64 }

impl Measured for i64 { fn size(self: i64) -> i64 { 8 } }

const fn size_code[T](value: Code[T]) -> Code[i64] {
  by_case(value, |c, held| c.choose(|f| not f.notes.has_note("skip")).fold(code { 0 }, fn[F: Measured]|so_far, f| {
    let part = held.get(f);
    code { $so_far + $part.size() }
  }))
}

record User { age: i64, #[skip] name: string }

fn main() -> i64 {
  let u = User(age: 31, name: "ann");
  print("{}", $(size_code(code { u })))
}
```

```output
8
```

### Fields of one type

`f.as_field[X]()` returns the field when its type is `X`, and `None()` when it is not. It needs no trait and no value, so a macro can also use it to look at a type alone.

```qdx
const fn count_fields[T]() -> i64 {
  cases_of[T]().fold(0, |sum, c| c.fold(sum, fn[F]|count, f| match f.as_field[i64]() {
    Some(_) => count + 1,
    None() => count
  }))
}

record User { age: i64, name: string, score: i64 }

fn main() -> i64 { print("{}", $(count_fields[User]())) }
```

```output
2
```

A piece of code has the same question, `piece.as_code[X]()`. The [library]({{< relref "/reference/library/reflection#types-in-the-compiler" >}}) lists every function for macros.

### Two values at once

`by_same_case` takes two values apart at once. It gives the code of the arm when both are of the same case, and other code when they are not. `if_case` tests one value for one case.

```qdx
const fn same_code[T](left: Code[T], right: Code[T]) -> Code[bool] {
  by_same_case(left, right, |c, mine, theirs| c.fold(code { true }, fn[F: Equal]|so_far, f| {
    let a = mine.get(f);
    let b = theirs.get(f);
    code { $so_far and $a == $b }
  }), code { false })
}

union Shape { Dot(), Circle(radius: i64) }

fn is_same(a: Shape, b: Shape) -> bool { $(same_code(code { a }, code { b })) }

fn main() -> i64 { print("{} {}", is_same(Circle(radius: 2), Circle(radius: 2)), is_same(Dot(), Circle(radius: 2))); 0 }
```

```output
true false
```

## Making a value

`f.with(piece)` pairs a field with the code for it, and `c.make(pieces)` makes a value of the case `c` from one such pair for each field. The pairs can be in any order, and the code runs in the order of the fields.

```qdx
trait Start { fn first() -> self }

impl Start for i64 { fn first() -> i64 { 1 } }

impl Start for bool { fn first() -> bool { true } }

const fn start_code[T](index: Code[i64], other: Code[T]) -> Code[T] {
  by_index(index, |c| c.make(c.map(fn[F: Start]|f| f.with(code { first[F]() }))), other)
}

#[derive(Show, Display)]
union Choice { Nothing(), Number(value: i64), Both(yes: bool, count: i64) }

fn choose(index: i64) -> Choice { $(start_code[Choice](code { index }, code { Nothing() })) }

fn main() -> i64 { print("{} {}", choose(1), choose(2)); 0 }
```

```output
Number(value: 1) Both(yes: true, count: 1)
```

A piece of the wrong type is an error where the macro is written. A missing or repeated field is an error where the macro is used.

`held.keep(f)` is such a pair for a field that stays as it is. It takes a field of `c.fields`, which has no type, so a macro that changes a few fields does not open the others.

## One field at a time

`c.left()` stands for the fields of `c`, and `next` opens the first of them. It calls its second function with that field and with the fields after it, or its first function when no field is left. A macro that calls itself with the rest can put the code for the later fields inside the code for this one, which is how it stops at the first problem. For making a value from fields that can fail, `c.try_make` does this already.

```qdx
trait Checked { fn problem(self) -> string }

impl Checked for i64 { fn problem(self: i64) -> string { if self < 0 { "is negative" } else { "" } } }

impl Checked for string { fn problem(self: string) -> string { if self == "" { "is empty" } else { "" } } }

const fn check_code[T](held: Held[T], left: FieldsLeft[T]) -> Code[string] {
  left.next(|| code { "fine" }, fn[F: Checked]|f, rest| {
    let name = f.name;
    let part = held.get(f);
    code {
      let found = $part.problem();
      if found != "" { $name ++ " " ++ found } else { $(check_code(held, rest)) }
    }
  })
}

record User { age: i64, name: string }

fn check_user(u: User) -> string { $(by_case(code { u }, |c, held| check_code(held, c.left()))) }

fn main() -> i64 {
  print("{}", check_user(User(age: 31, name: "ann")));
  print("{}", check_user(User(age: -1, name: "")));
  0
}
```

```output
fine
age is negative
```

`fold` and `map` are ordinary functions of `std/reflect/core` over `next`. A library writes its own in the same way, with a [trait parameter]({{< relref "/reference/language/generics#trait-parameters" >}}) for the traits that its callers choose.

## Function values

In an `impl` for `Function`, a macro can also take a [function value]({{< relref "/reference/language/functions#function-values" >}}) apart. There is one case for each closure that can be in the value, with the values it holds as fields, and a last case without fields for every function that holds nothing. Elsewhere such a macro is refused, since which closures a value can be is only gathered for these `impl`s.

- **The number of a case** in the program is known only when the program is finished, so `c.number()` gives it as code. It is the number that `case_index` gives. For any other type it is `c.index`.
- **The last case has no number and cannot be made**, since it stands for many functions. `function_at` gives one of them by its number.

## The items of a `Vec`

A `Vec` has no fields, so `by_case` refuses it. `by_items[T](some, other)` calls `some` with the items when `T` is a `Vec`, and `other` otherwise.

```qdx
trait Total { fn total(self) -> i64 { $(total_code(code { self })) } }

const fn total_code[T](value: Code[T]) -> Code[i64] {
  by_items[T](fn[E: Total]|items| {
    let vec = items.as_vec(value);
    code { $vec.fold(0, |sum, item| sum + item.total()) }
  }, || by_case(value, |c, held| c.fold(code { 0 }, fn[F: Total]|sum, f| {
    let part = held.get(f);
    code { $sum + $part.total() }
  })))
}

impl Total for i64 { fn total(self: i64) -> i64 { self } }

record Order { shipping: i64, prices: Vec[i64] }

impl[T: Total] Total for Vec[T] {}

impl Total for Order {}

fn main() -> i64 {
  print("{}", Order(shipping: 5, prices: [10, 20].to_vec()).total());
  0
}
```

```output
35
```

## Opaque types

A macro sees the fields of an [opaque type]({{< relref "/reference/language/modules#opaque-types" >}}) only when it is written in the directory of the type. Elsewhere it sees the value that `compared as` or `ordered as` gives, and it cannot make one.

`by_view[T](seen, plain)` tells the two apart. It calls `seen` with the view when the macro cannot see the fields of `T`, and `plain` otherwise. The view `v` gives `v.look(value)`, the code of the value that stands for `value`, and `v.gives_order()`, which is `true` for `ordered as`.

```qdx
trait Listed { fn listed(self) -> string { $(listed_code(code { self })) } }

const fn listed_code[T](value: Code[T]) -> Code[string] {
  by_view[T](fn[V: Show]|v| {
    let seen = v.look(value);
    code { "seen as " ++ $seen.show() }
  }, || code { "open" })
}

record Point { x: i64 }

impl Listed for Point {}

impl[K: Listed, V: Listed] Listed for OrderedMap@std/collections/ordered_map[K, V] {}

impl Listed for i64 {}

fn main() -> i64 {
  let ages = empty_ordered_map@std/collections/ordered_map().with_entry(1, 30);
  print("{}, {}", Point(x: 1).listed(), ages.listed());
  0
}
```

```output
open, seen as [MapEntry(key: 1, value: 30)]
```
