---
title: Lists, results, option and maps
weight: 4
---

## Lists

In `std/collections/list/`. Declares the type `List[T]`, with its cases `Nil` and `Cons`, and the functions on lists. The functions that compare items, which are `sort`, `sort_by` and `contains`, are in `std/slices/`. The record `Part[V, S]` that `map_fields_with` and `build_case` carry their state in is in `std/reflect/`. List literals and `++` are written as [lists]({{< relref "/language/lists#lists" >}}) describes.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `items.len()` | `i64` | The number of items. | Grows with the length. |
| `items.append(back: List[T])` | `List[T]` | The items followed by those of `back`, which `items ++ back` stands for. | Copies `items` and shares `back`, so it grows with the length of `items`. |
| `items.reverse()` | `List[T]` | The items in opposite order, for any item type `T`. | |
| `items.sort()` | `List[T]` | The items stably ordered by `<`, for any item type `T` with [ordering]({{< relref "/language/generics#type-parameters" >}}). | Grows as $n \log n$. |
| `items.sort_by(key: fn(T) -> K)` | `List[T]` | The items stably ordered by `key`, for any key type `K` with [ordering]({{< relref "/language/generics#type-parameters" >}}). | Grows as $n \log n$. |
| `items.map(f: fn(T) -> U)` | `List[U]` | The list of `f(item)` for each item, in order. | Constant stack, grows with the length. |
| `items.filter(keep: fn(T) -> bool)` | `List[T]` | The items for which `keep` is true, in order. | Constant stack, grows with the length. |
| `items.fold(start: S, step: fn(S, T) -> S)` | `S` | `step` applied from left to right, starting from `start`. | Constant stack, grows with the length. |
| `items.any(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for some item. Stops at the first match. | Grows with the length. |
| `items.all(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for every item. Stops at the first mismatch. | Grows with the length. |
| `items.first_where(holds: fn(T) -> bool)` | `Option[T]` | `Some` with the first item for which `holds` is true, or `None()`. | Grows with the length. |
| `items.join(separator)` | `string` or `bytes` | The items of a `List[string]` or a `List[bytes]` in one run, with `separator` between each two. With `""` nothing goes between them. | One allocation, and one copy of each item. |
| `items.contains(item: T)` | `bool` | Whether some item equals `item`, for any item type `T` with [equality]({{< relref "/language/generics#type-parameters" >}}). | Grows with the length. |
| `text.lines()` | `Vec[string]` | The string `text` split at each line end. A line end at the very end adds no empty item. | |

```qdx
fn main() -> i64 {
  let fruit = ["pear", "apple", "fig"];
  print("joined: {}", fruit.join(", "));
  print("sorted: {}", fruit.sort().join(", "));
  print("reversed: {}", fruit.reverse().join(", "));
  print("contains: {}", bool_text(fruit.contains("fig")));
  print("lines: {}", "one\ntwo\n".lines().join(" | "))
}

fn bool_text(holds: bool) -> string { if holds { "true" } else { "false" } }
```

```output
joined: pear, apple, fig
sorted: apple, fig, pear
reversed: fig, apple, pear
contains: true
lines: one | two
```

## Results

In `std/result/`. A value that is either a result or an error. A function that succeeds with nothing to return gives `Result[(), E]` and `Ok(value: ())`.

```text
union Result[T, E] { Ok(value: T), Err(error: E) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `r.is_ok()` | `bool` | Whether `r` holds `Ok`. |
| `r.is_err()` | `bool` | Whether `r` holds `Err`. |
| `r.unwrap()` | `T` | The value of `Ok`, or stops the program showing `E` (`E: Show`). |
| `r.unwrap_or(fallback: T)` | `T` | The value of `Ok`, or `fallback` when `r` holds `Err`. |
| `r.map(f: fn(T) -> U)` | `Result[U, E]` | `Ok` with `f(value)`, or the `Err` unchanged. |
| `r.map_err(f: fn(E) -> F)` | `Result[T, F]` | `Err` with `f(error)`, or the `Ok` unchanged. |

## Option

In `std/option/`. A value that may be missing:

```text
union Option[T] { None(), Some(value: T) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `m.unwrap()` | `T` | The value of `Some`, or stops the program if `m` is `None`. |
| `m.unwrap_or(fallback: T)` | `T` | The value of `Some`, or `fallback` when `m` is `None`. |
| `m.ok_or(error: E)` | `Result[T, E]` | `Ok` with the value of `m`, or `Err` with `error` when `m` is `None`. |
| `m.map(f: fn(T) -> U)` | `Option[U]` | `Some` with `f(value)`, or `None()`. |

## Cases and notes

In `std/reflect/`, written over the [shape functions]({{< relref "/language/generics#shape-functions" >}}) and [notes]({{< relref "/language/generics#notes" >}}).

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

In `std/reflect/`, for [macros]({{< relref "/language/macros#going-through-a-type" >}}). These run only in the compiler and cost nothing in the program.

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
| `is_record[T]()` | `bool` | Whether `T` is a record, and not a union or a tuple. |
| `by_case(value: Code[T], arm: fn(Case[T], Held[T]) -> Code[R])` | `Code[R]` | A `match` on `value` with the code `arm` gives for each case. |
| `if_case(value: Code[T], c: Case[T], then: fn(Held[T]) -> Code[R], other: Code[R])` | `Code[R]` | The code `then` gives when `value` is of the case `c`, and `other` when it is not. |
| `by_same_case(left: Code[T], right: Code[T], arm: fn(Case[T], Held[T], Held[T]) -> Code[R], other: Code[R])` | `Code[R]` | The code `arm` gives for the case both values are of, or `other` when their cases differ. |
| `c.number()` | `Code[i64]` | The number of the case `c` in the program, which `case_index` gives for a value of that case. |
| `by_index(index: Code[i64], arm: fn(Case[T]) -> Code[R], other: Code[R])` | `Code[R]` | The code `arm` gives for the case numbered `index`, or `other` when there is none. |
| `has_fields[T]()` | `bool` | Whether any case of `T` has a field. |
| `case_place(value: Code[T])` | `Code[i64]` | The code for what `case_index` gives for `value`, seen through its view when `T` is opaque. |
| `by_view[T](seen: fn[V: C](View[T, V]) -> R, plain: fn() -> R)` | `R` | What `seen` gives for the view of `T` when `T` is an [opaque type]({{< relref "/language/macros#opaque-types" >}}) of another directory, and what `plain` gives otherwise. |
| `view.look(value: Code[T])` | `Code[V]` | The code of the value that stands for `value`. |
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
| `f.as_field[X]()` | `Option[Field[T, X]]` | The field `f` when its type is `X`, and `None()` when it is not. |
| `left.next(none: fn() -> R, some: fn[F: C](Field[T, F], FieldsLeft[T]) -> R)` | `R` | What `some` gives for the first field and the ones after it, or what `none` gives when no field is left. |
| `held.get(f: Field[T, F])` | `Code[F]` | The code that reads the field `f`. |
| `f.with(piece: Code[F])` | `Made[T]` | The field `f` with the code for its value. |
| `held.keep(f: FieldInfo)` | `Made[T]` | The field `f` with the value it has. |
| `c.make(pieces: List[Made[T]])` | `Code[T]` | A value of the case `c`, with one piece for each field. |
| `fail_at(at: Place, message: string)` | `never` | Fails the build with `message` at a place in the source, such as `f.at`. |

`C` is a [trait parameter]({{< relref "/language/generics#trait-parameters" >}}), so the closure decides which traits every field has to have.

## Parts of a value

In `std/reflect/`. These work on any record, union, tuple or `Vec` and find the values of one type inside it. They go through lists, `Vec`s, records and unions, and stop at the first `X` they meet on each way in, so the function they are given decides whether to go on inside it. An [`others` arm]({{< relref "/language/records#the-remaining-cases" >}}) calls them for the cases a walk over a tree does not write out.

| Function | Result | Meaning |
| --- | --- | --- |
| `value.fold_parts[X](start: S, step: fn(S, X) -> S)` | `S` | What `step` gives for the last `X` in `value`, where each call gets what the one before gave, and the first gets `start`. |
| `value.map_parts[X](step: fn(X) -> X)` | the type of `value` | `value` with every such `X` replaced by what `step` gives for it. |

They go straight through every type but `X`. A walk that also has to do something at another type on the way, such as at a block that binds names, cannot use them, since nothing would say that the other type was passed.

Such a walk is a trait. Its default body opens the fields that can hold the type the walk is about, with one of these [macros]({{< relref "/language/macros#going-through-a-type" >}}), and every type on the way has an `impl`. One that is missing is an error.

| Function | Result | Meaning |
| --- | --- | --- |
| `fold_holding[X](value: Code[T], start: Code[S], step: fn[F: C](Code[S], Code[F]) -> Code[S])` | `Code[S]` | What `step` gives for the last field of `value` that can hold an `X`, where each call gets what the one before gave, and the first gets `start`. |
| `map_holding[X](value: Code[T], step: fn[F: C](Code[F]) -> Code[F])` | `Code[T]` | `value` with each such field replaced by what `step` gives for it. |
| `map_holding_with[X](value: Code[T], start: Code[S], step: fn[F: C](Code[S], Code[F]) -> Code[Part[F, S]])` | `Code[Part[T, S]]` | The same, where each call also gets the state the one before gave, and the first gets `start`. The result holds the new value and the last state. |

```qdx
union Kind { Name(name: string), Choose(from: Tree, arms: List[Arm]) }

record Tree { kind: Kind }

record Arm { binds: string, body: Tree }

trait Free {
  fn free(self, bound: List[string], found: List[string]) -> List[string] {
    $(fold_holding[Tree](code { self }, code { found }, fn[F: Free]|so_far, part| code { $part.free(bound, $so_far) }))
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

They go through the items of a `Vec` too, in order. They cost what a walk written by hand costs. An [opaque type]({{< relref "/language/modules#opaque-types" >}}) is read through its view, and `map_parts` cannot make one.

## Maps

A map holds values by key. There are two kinds, and neither ever changes: `with_entry` returns a new map and leaves the old one as it was.

- **`Map[K, V]`** is a hash map, written bare. It suits a table that is built and then read, which is most of them.
- **`OrderedMap[K, V]`** is a balanced tree, written with its address. It suits a table that has to list its entries in key order, or that is kept in several versions, as the names in scope of nested blocks are.

Both are [opaque types]({{< relref "/language/modules#opaque-types" >}}), so only their own directories can inspect or construct what is inside them. Both give their entries as `MapEntry`:

```text
pub record MapEntry[K, V] { key: K, value: V }
```

### Hash maps

In `std/collections/map/map.qdx`. The key type has `Equal` and `Hash`, as integers, `bool`, `string`, `bytes` and the records and unions made of them do. Entries keep the order they were first added in.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map()` | `Map[K, V]` | A map with no entries. Its types come from where it stands, as in `let m: Map[string, i64] = empty_map();`. | |
| `m.len()` | `i64` | The number of entries. | Constant. |
| `m.is_empty()` | `bool` | Whether `m` has no entries. | Constant. |
| `m.entries()` | `Vec[MapEntry[K, V]]` | Every entry, in the order its key was first added. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `Map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Constant on average. |
| `m.with_first_entry(key: K, value: V)` | `Map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Constant on average. |
| `m.without(key: K)` | `Map[K, V]` | `m` without `key`. The other entries keep their order. | Constant on average. |
| `m.value_of(key: K)` | `Option[V]` | The value `key` holds, or `None()`. | Constant on average. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Constant on average. |

The costs of `with_entry`, `with_first_entry` and `without` hold when nothing else still uses the map being changed. When something does, as when a program changes a map and then goes back to the earlier one, the change copies the whole map.

Two maps with the same entries are equal and hash alike, whatever order the entries were added in. They can still show and encode differently, because both follow the order of `m.entries()`. The hash of a map adds up a 64-bit hash of each entry, made with `std/hash`, so a cryptographic digest taken of a map is only as strong as those 64 bits. Take it of `m.entries()` when the digest has to resist forgery.

```qdx
fn shown(self: Option[i64]) -> string {
  match self {
    None() => "none",
    Some(value) => value.to_text()
  }
}

fn main() -> i64 {
  let empty: Map[string, i64] = empty_map();
  let scores = empty.with_entry("mira", 17).with_entry("ines", 9).with_entry("mira", 20);
  let first_kept = scores.with_first_entry("ines", 1).with_first_entry("tomas", 4);
  print("mira: {}", scores.value_of("mira").shown());
  print("tomas: {}", scores.value_of("tomas").shown());
  print("ines, first kept: {}", first_kept.value_of("ines").shown());
  print("tomas, first kept: {}", first_kept.value_of("tomas").shown());
  print("empty: {}", empty.value_of("mira").shown());
  print("same entries: {}", if first_kept == scores.with_entry("tomas", 4) { "yes" } else { "no" })
}
```

```output
mira: 20
tomas: none
ines, first kept: 9
tomas, first kept: 4
empty: none
same entries: yes
```

### Ordered maps

In `std/collections/ordered_map/ordered_map.qdx`. The key type has [ordering]({{< relref "/language/generics#type-parameters" >}}). A changed map shares all entries with the earlier one except those on the path to the changed key, so keeping both costs little. Two ordered maps are equal when they hold the same entries, and they are ordered by their entries in key order.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_ordered_map@std/collections/ordered_map()` | `OrderedMap@std/collections/ordered_map[K, V]` | A map with no entries. | |
| `m.is_empty()` | `bool` | Whether `m` has no entries. | Constant. |
| `m.entries()` | `Vec[MapEntry[K, V]]` | Every entry, in key order. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `OrderedMap[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `OrderedMap[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Grows with the logarithm of the entry count. |
| `m.value_of(key: K)` | `Option[V]` | The value `key` holds, or `None()`. | Grows with the logarithm of the entry count. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `i64` | The number of levels in the tree: 0 for an empty map, and at most about 1.44 times the base-2 logarithm of the entry count. It describes the tree, not the entries, so two equal maps can have different heights. It exists to check the balance. | Constant. |
