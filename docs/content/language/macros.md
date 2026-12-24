---
title: Macros
weight: 10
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

fn main() -> i64 { cube(2) }
```

```status
8
```

`cube` is compiled as `n * (n * (n * 1))`. The `if` and the calls of `power_code` are gone before the program exists.

- **`const fn`** marks a function whose body can run in the compiler. It can still be called by the program as an ordinary function.
- **`code { ... }`** is code for the program. Its type is `Code[T]`, where `T` is the type of the value the code gives.
- **`$`** runs something in the compiler and puts the result in the code around it. `$name` puts in a name, and `$(...)` the result of an expression.

## The two stages

Every name belongs to the stage that made it. In `power_code`, `exponent` is a name of the compiler, so the program sees it only through `$exponent`. In `cube`, `n` is a name of the program, so the compiler can only pass it on as `code { n }`. Types, constants and `const` parameters belong to both.

- **What `$` takes** is code, or a value made of numbers, `bool`, `char`, `string`, `bytes`, and records, unions, tuples and lists of these. A value becomes the code that makes it.
- **A piece runs each time it is put in.** A macro that needs a value twice binds it first, as in `code { let v = $value; v * v }`.
- **Names keep their meaning.** A name in a `code` block is looked up in the file the block is written in. A name bound in a block never meets one of the caller.
- **A `const fn` calls only `const fn`s**, and it has no `extern` functions, input or output. The same source therefore gives the same program on every machine.
- **A `const fn` cannot use `case_number`**, because how a value is stored is known only once the program is finished. `case_index` gives the case of a value in both stages.

A mistake in a `code` block is found where the macro is written, even when nothing uses the macro.

## Going through a type

`cases_of[T]()` gives the cases of a type as ordinary values, and a record or a tuple is one case. To take a value apart, `by_case` calls a function once for each case and writes a `match` with the code it gets back.

```qdx
trait Measured { fn size(self) -> i64 }

impl Measured for i64 { fn size(self: i64) -> i64 { 8 } }

impl Measured for string { fn size(self: string) -> i64 { self.len() } }

const fn size_code[T: needs Measured](value: Code[T]) -> Code[i64] {
  by_case(value, |c, held| c.fields.fold(code { 0 }, |so_far, f| {
    let part = held.get(f);
    code { $so_far + $part.size() }
  }))
}

record User { age: i64, name: string }

fn main() -> i64 {
  let u = User(age: 31, name: "ann");
  $(size_code(code { u }))
}
```

```status
11
```

- **A case** has `name`, `index`, `notes`, `at` and `fields`. The name of a tuple's case is `""`.
- **A field** has `name`, `index`, `notes`, `at` and a type, which is written `f.type` where a type goes. The items of a tuple are named `0`, `1` and so on.
- **`held.get(f)`** is the code that reads the field `f`, and its type is `Code[f.type]`.
- **`T: needs Measured`** lets the body use `Measured` on every `f.type`. A type can lack the trait on a field as long as the macro writes no code that needs it, and otherwise the error names the field.

The type of a field belongs to one name. A value of type `f.type` or `Code[f.type]` cannot leave the closure, the `match` arm or the block where `f` is bound, and `let g = f` makes `g.type` another type. A parameter can be a field too, and the signature can then use its type, as in `fn read[T](held: Held[T], f: Field[T]) -> Code[f.type]`.

`if_case` tests for one case. A macro compares two values with `by_case` on the first and `if_case` on the second.

```qdx
const fn same_code[T: needs Equal](left: Code[T], right: Code[T]) -> Code[bool] {
  by_case(left, |c, mine| if_case(right, c, |theirs| c.fields.fold(code { true }, |so_far, f| {
    let a = mine.get(f);
    let b = theirs.get(f);
    code { $so_far and $a == $b }
  }), code { false }))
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

const fn start_code[T: needs Start](index: Code[i64], other: Code[T]) -> Code[T] {
  by_index(index, |c| c.make(c.fields.map(|f| f.with(code { first[f.type]() }))), other)
}

union Choice { Nothing(), Number(value: i64), Both(yes: bool, count: i64) }

fn choose(index: i64) -> Choice { $(start_code[Choice](code { index }, code { Nothing() })) }

fn main() -> i64 { print("{} {}", choose(1), choose(2)); 0 }
```

```output
Number(value: 1) Both(yes: true, count: 1)
```

A piece of the wrong type is an error where the macro is written. A missing or repeated field is an error where the macro is used.

## Opaque types

A macro sees the fields of an [opaque type]({{< relref "/language/modules#opaque-types" >}}) only when it is written in the directory of the type. Elsewhere it sees the value that `compared as` or `ordered as` gives, and it cannot make one.
