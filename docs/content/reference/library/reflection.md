---
title: Types and their parts
weight: 10
---

How a program or a macro looks at a type, its cases, its fields and the notes on them.

## Cases and notes

`find_case` is in `std/reflect/name/` and the notes are in `std/reflect/core/`. They are written over the [shape functions]({{< relref "/reference/language/generics#shape-functions" >}}) and [notes]({{< relref "/reference/language/generics#notes" >}}).

```text
pub union NoteValue { NoteFlag(), NoteText(value: string), NoteInt(value: i64), NoteBool(value: bool) }
pub record Note { name: string, value: NoteValue }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `find_case[T](name: string)` | `Option[i64]` | The number of the case of `T` called `name`, counted from 0, or `None()` when `T` has none. A type that is not a union has one case, named after the type. | Grows with the number of cases. |
| `notes.has_note(name: string)` | `bool` | Whether `notes` (`List[Note]`) contains a note named `name`. | Grows with the length. |
| `notes.note_of(name: string)` | `Option[NoteValue]` | `Some` with the first value for `name`, or `None()`. | Grows with the length. |
| `notes.note_text_of(name: string)` | `Option[string]` | `Some` with the text value of the first `NoteText` named `name`, or `None()`. | Grows with the length. |
| `notes.note_int_of(name: string)` | `Option[i64]` | `Some` with the `i64` value of the first `NoteInt` named `name`, or `None()`. | Grows with the length. |
| `notes.note_bool_of(name: string)` | `Option[bool]` | `Some` with the `bool` value of the first `NoteBool` named `name`, or `None()`. | Grows with the length. |

### Names in text

Names of fields and cases go into JSON and command lines as they are written in the source. Two notes change them for both. `#[rename = "..."]` on a field or a case gives the name itself, and `#[rename_all = "..."]` on a type gives the style of all its names. When both are there, `rename` wins.

| `rename_all` | `RedLight` or `red_light` |
| --- | --- |
| `lowercase` | `redlight` |
| `UPPERCASE` | `REDLIGHT` |
| `PascalCase` | `RedLight` |
| `camelCase` | `redLight` |
| `snake_case` | `red_light` |
| `SCREAMING_SNAKE_CASE` | `RED_LIGHT` |
| `kebab-case` | `red-light` |
| `SCREAMING-KEBAB-CASE` | `RED-LIGHT` |

| Function | Result | Meaning |
| --- | --- | --- |
| `written_name(name: string, notes: List[Note], of_type: List[Note])` | `string` | `name` as the notes beside it and the notes of its type spell it. A library that writes names calls this, so that it follows the same two notes. |
| `rename_problem(name: string, notes: List[Note], of_type: List[Note])` | `string` | What is wrong with the two notes, or an empty string. |

## Types in the compiler

In `std/reflect/core/`, for [macros]({{< relref "/reference/language/macros#going-through-a-type" >}}). These run only in the compiler and cost nothing in the program.

```text
pub record Place { file: string, line: i64, column: i64 }
pub record Case[T] { name: string, index: i64, notes: List[Note], at: Place, fields: List[FieldInfo], ... }
pub record FieldInfo { name: string, index: i64, notes: List[Note], at: Place }
pub record Field[T, F] { name: string, index: i64, notes: List[Note], at: Place, ... }
```

Only the compiler makes a `Case` or a `Field`. A `Field[T, F]` is a field of type `F` in a `T`, and a `FieldInfo` tells the same about a field without its type. The code for the fields of one case is a `Held[T]`, the code for one field of a new value is a `Made[T]`, and the fields a macro has not opened yet are a `FieldsLeft[T]`.

| Function | Result | Meaning |
| --- | --- | --- |
| `cases_of[T]()` | `List[Case[T]]` | The cases of `T`, which is a union, a record or a tuple. The last two have one case. In an `impl` for `Function` it can also be a function type. |
| `case_of[T]()` | `Case[T]` | The only case of `T`, for a record or a tuple. Any other type stops the macro. |
| `is_record[T]()` | `bool` | Whether `T` is a record, and not a union or a tuple. |
| `by_case(value: Code[T], arm: fn(Case[T], Held[T]) -> Code[R])` | `Code[R]` | A `match` on `value` with the code `arm` gives for each case. |
| `if_case(value: Code[T], c: Case[T], then: fn(Held[T]) -> Code[R], other: Code[R])` | `Code[R]` | The code `then` gives when `value` is of the case `c`, and `other` when it is not. |
| `by_same_case(left: Code[T], right: Code[T], arm: fn(Case[T], Held[T], Held[T]) -> Code[R], other: Code[R])` | `Code[R]` | The code `arm` gives for the case both values are of, or `other` when their cases differ. |
| `c.number()` | `Code[i64]` | The number of the case `c` in the program, which `case_index` gives for a value of that case. |
| `by_index(index: Code[i64], arm: fn(Case[T]) -> Code[R], other: Code[R])` | `Code[R]` | The code `arm` gives for the case numbered `index`, or `other` when there is none. |
| `has_fields[T]()` | `bool` | Whether any case of `T` has a field. |
| `case_place(value: Code[T])` | `Code[i64]` | The code for what `case_index` gives for `value`, seen through its view when `T` is opaque. |
| `by_view[T](seen: fn[V: C](View[T, V]) -> R, plain: fn() -> R)` | `R` | What `seen` gives for the view of `T` when `T` is an [opaque type]({{< relref "/reference/language/macros#opaque-types" >}}) of another directory, and what `plain` gives otherwise. |
| `view.of(value: Code[T])` | `Code[V]` | The code of the value that stands for `value`. |
| `view.gives_order()` | `bool` | Whether the type is `ordered as` its view. |
| `by_items[T](some: fn[E: C](Items[T, E]) -> R, other: fn() -> R)` | `R` | What `some` gives for the items when `T` is a `Vec[E]`, and what `other` gives otherwise. |
| `items.as_vec(value: Code[T])` | `Code[Vec[E]]` | The code of `value`, known to be a `Vec[E]`. |
| `items.whole(value: Code[Vec[E]])` | `Code[T]` | The code of a `Vec[E]`, known to be a `T`. |
| `items.as_items[X]()` | `Option[Items[T, X]]` | The items when their type is `X`, and `None()` when it is not. |
| `c.fold(start: S, step: fn[F: C](S, Field[T, F]) -> S)` | `S` | What `step` gives for the last field, where each call gets what the one before gave, and the first gets `start`. |
| `c.map(step: fn[F: C](Field[T, F]) -> R)` | `List[R]` | What `step` gives for each field. |
| `c.left()` | `FieldsLeft[T]` | All the fields of the case `c`, with none opened. |
| `c.choose(keep: fn(FieldInfo) -> bool)` | `FieldsLeft[T]` | The fields of the case `c` for which `keep` holds, with none opened. They have `fold` and `map` as `c` does. |
| `c.field_holds[X](f: FieldInfo)` | `bool` | Whether a value of the field's type can have an `X` in it, or is one. |
| `c.holding[X]()` | `FieldsLeft[T]` | The fields of the case `c` that can contain an `X`, or are one, with none opened. |
| `f.as_field[X]()` | `Option[Field[T, X]]` | The field `f` when its type is `X`, and `None()` when it is not. |
| `left.next(none: fn() -> R, some: fn[F: C](Field[T, F], FieldsLeft[T]) -> R)` | `R` | What `some` gives for the first field and the ones after it, or what `none` gives when no field is left. |
| `held.get(f: Field[T, F])` | `Code[F]` | The code that reads the field `f`. |
| `piece.as_code[X]()` | `Option[Code[X]]` | The code `piece` when its type is `X`, and `None()` when it is not. It asks about a piece what `as_field` asks about a field. |
| `f.set(piece: Code[F])` | `Made[T]` | The field `f` with the code for its value. |
| `held.keep(f: FieldInfo)` | `Made[T]` | The field `f` with the value it has. |
| `c.make(pieces: List[Made[T]])` | `Code[T]` | A value of the case `c`, with one piece for each field. |
| `c.try_make(step: fn[F: C](Field[T, F]) -> Code[Result[F, E]])` | `Code[Result[T, E]]` | A value of the case `c`, whose fields are made one after the other by the code `step` returns. The first error ends it and is the result. It is in `std/reflect/make/`. |
| `f.written()`, `c.written()` | `string` | The name of a field or a case as the notes `rename` and `rename_all` spell it. It is in `std/reflect/name/`. |
| `fail_at(at: Place, message: string)` | `never` | Fails the build with `message` at a place in the source, such as `f.at`. |

`C` is a [trait parameter]({{< relref "/reference/language/generics#trait-parameters" >}}), so the closure decides which traits every field has to have.

## Parts of a value

In `std/reflect/walk/`. These work on any record, union, tuple or `Vec` and find the values of one type inside it. They go through lists, `Vec`s, records and unions, and stop at the first `X` they meet on each way in, so the function they are given decides whether to go on inside it. An [`others` arm]({{< relref "/reference/language/records#the-remaining-cases" >}}) calls them for the cases a walk over a tree does not write out.

| Function | Result | Meaning |
| --- | --- | --- |
| `value.fold_parts[X](start: S, step: fn(S, X) -> S)` | `S` | What `step` gives for the last `X` in `value`, where each call gets what the one before gave, and the first gets `start`. |
| `value.map_parts[X](step: fn(X) -> X)` | the type of `value` | `value` with every such `X` replaced by what `step` gives for it. |

They go straight through every type but `X`. A walk that also has to do something at another type on the way, such as at a block that binds names, cannot use them, since nothing would say that the other type was passed.

Such a walk is a trait. Its default body opens the fields that can hold the type the walk is about, with one of these [macros]({{< relref "/reference/language/macros#going-through-a-type" >}}), and every type on the way has an `impl`. One that is missing is an error.

| Function | Result | Meaning |
| --- | --- | --- |
| `fold_fields[X](value: Code[T], start: Code[S], step: fn[F: C](Code[S], Code[F]) -> Code[S])` | `Code[S]` | What `step` gives for the last field of `value` that can hold an `X`, where each call gets what the one before gave, and the first gets `start`. |
| `map_fields[X](value: Code[T], step: fn[F: C](Code[F]) -> Code[F])` | `Code[T]` | `value` with each such field replaced by what `step` gives for it. |
| `map_fields_with[X](value: Code[T], start: Code[S], step: fn[F: C](Code[S], Code[F]) -> Code[Part[F, S]])` | `Code[Part[T, S]]` | The same, where each call also gets the state the one before gave, and the first gets `start`. The result holds the new value and the last state. |

```qdx
union Kind { Name(name: string), Choose(from: Tree, arms: List[Arm]) }

record Tree { kind: Kind }

record Arm { binds: string, body: Tree }

trait Free {
  fn free(self, bound: List[string], found: List[string]) -> List[string] {
    $(fold_fields[Tree](code { self }, code { found }, fn[F: Free]|so_far, part| code { $part.free(bound, $so_far) }))
  }
}

impl Free for Kind {}

impl[T: Free] Free for List[T] {}

impl Free for Arm {
  fn free(self: Arm, bound: List[string], found: List[string]) -> List[string] { self.body.free(Cons(head: self.binds, tail: bound), found) }
}

impl Free for Tree {
  fn free(self: Tree, bound: List[string], found: List[string]) -> List[string] {
    match self.kind {
      Name(name) => if bound.contains(name) { found } else { Cons(head: name, tail: found) },
      others => self.kind.free(bound, found)
    }
  }
}

fn name(of: string) -> Tree { Tree(kind: Name(name: of)) }

fn main() -> i64 {
  print("{}", Tree(kind: Choose(from: name("a"), arms: [Arm(binds: "x", body: name("x")), Arm(binds: "y", body: name("b"))])).free([], []).show());
  0
}
```

```output
["b", "a"]
```

They go through the items of a `Vec` too, in order. They cost what a walk written by hand costs. An [opaque type]({{< relref "/reference/language/modules#opaque-types" >}}) is read through its view, and `map_parts` cannot make one.
