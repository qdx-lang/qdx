---
title: Lists, results, option and maps
weight: 4
---

## Lists

In `std/collections/list/`. Declares the type `list[T]`, with its cases `nil` and `cons`, and the functions on lists. The record `part[V, S]` that `map_fields_with` and `build_case` carry their state in is in `std/reflect/`. List literals and `++` are written as [lists]({{< relref "/language/lists#lists" >}}) describes.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `items.len()` | `i64` | The number of items. | Grows with the length. |
| `items.append(back: list[T])` | `list[T]` | The items followed by those of `back`, which `items ++ back` stands for. | Copies `items` and shares `back`, so it grows with the length of `items`. |
| `items.reverse()` | `list[T]` | The items in opposite order, for any item type `T`. | |
| `items.sort()` | `list[T]` | The items stably ordered by `<`, for any item type `T` with [ordering]({{< relref "/language/generics#type-parameters" >}}). | Grows as $n \log n$. |
| `items.sort_by(key: fn(T) -> K)` | `list[T]` | The items stably ordered by `key`, for any key type `K` with [ordering]({{< relref "/language/generics#type-parameters" >}}). | Grows as $n \log n$. |
| `items.map(f: fn(T) -> U)` | `list[U]` | The list of `f(item)` for each item, in order. | Constant stack, grows with the length. |
| `items.filter(keep: fn(T) -> bool)` | `list[T]` | The items for which `keep` is true, in order. | Constant stack, grows with the length. |
| `items.fold(start: S, step: fn(S, T) -> S)` | `S` | `step` applied from left to right, starting from `start`. | Constant stack, grows with the length. |
| `items.any(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for some item. Stops at the first match. | Grows with the length. |
| `items.all(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for every item. Stops at the first mismatch. | Grows with the length. |
| `items.first_where(holds: fn(T) -> bool)` | `option[T]` | `some` with the first item for which `holds` is true, or `none()`. | Grows with the length. |
| `items.join(separator)` | `string` or `bytes` | The items of a `list[string]` or a `list[bytes]` in one run, with `separator` between each two. With `""` nothing goes between them. | Copies the total length once for each doubling of the item count. |
| `items.contains(item: T)` | `bool` | Whether some item equals `item`, for any item type `T` with [equality]({{< relref "/language/generics#type-parameters" >}}). | Grows with the length. |
| `text.lines()` | `list[string]` | The string `text` split at each line end. A line end at the very end adds no empty item. | |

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

In `std/result/`. A value that is either a result or an error. A function that succeeds with nothing to return gives `result[(), E]` and `ok(value: ())`.

```text
union result[T, E] { ok(value: T), err(error: E) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `r.is_ok()` | `bool` | Whether `r` holds `ok`. |
| `r.is_err()` | `bool` | Whether `r` holds `err`. |
| `r.unwrap()` | `T` | The value of `ok`, or stops the program showing `E` (`E: shown`). |
| `r.unwrap_or(fallback: T)` | `T` | The value of `ok`, or `fallback` when `r` holds `err`. |
| `r.map(f: fn(T) -> U)` | `result[U, E]` | `ok` with `f(value)`, or the `err` unchanged. |
| `r.map_err(f: fn(E) -> F)` | `result[T, F]` | `err` with `f(error)`, or the `ok` unchanged. |

## Option

In `std/option/`. A value that may be missing:

```text
union option[T] { none(), some(value: T) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `m.unwrap()` | `T` | The value of `some`, or stops the program if `m` is `none`. |
| `m.unwrap_or(fallback: T)` | `T` | The value of `some`, or `fallback` when `m` is `none`. |
| `m.ok_or(error: E)` | `result[T, E]` | `ok` with the value of `m`, or `err` with `error` when `m` is `none`. |
| `m.map(f: fn(T) -> U)` | `option[U]` | `some` with `f(value)`, or `none()`. |

## Cases and notes

In `std/reflect/`, written over the [shape functions]({{< relref "/language/generics#derived-functions" >}}) and [notes]({{< relref "/language/generics#notes-and-refusals" >}}).

```text
pub union note_value { note_flag(), note_text(value: string), note_int(value: i64), note_bool(value: bool) }
pub record note { name: string, value: note_value }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `find_case[T](name: string)` | `option[i64]` | The number of the case of `T` called `name`, counted from 0, or `none()` when `T` has none. A type that is not a union has one case, named after the type. | Grows with the number of cases. |
| `notes.has_note(name: string)` | `bool` | Whether `notes` (`list[note]`) contains a note named `name`. | Grows with the length. |
| `notes.note_of(name: string)` | `option[note_value]` | `some` with the first value for `name`, or `none()`. | Grows with the length. |
| `notes.note_text_of(name: string)` | `option[string]` | `some` with the text value of the first `note_text` named `name`, or `none()`. | Grows with the length. |
| `notes.note_int_of(name: string)` | `option[i64]` | `some` with the `i64` value of the first `note_int` named `name`, or `none()`. | Grows with the length. |
| `notes.note_bool_of(name: string)` | `option[bool]` | `some` with the `bool` value of the first `note_bool` named `name`, or `none()`. | Grows with the length. |

## Types in the compiler

In `std/reflect/`, for [macros]({{< relref "/language/macros#going-through-a-type" >}}). These run only in the compiler and cost nothing in the program.

```text
pub record place { file: string, line: i64, column: i64 }
pub record case[T] { name: string, index: i64, notes: list[note], at: place, fields: list[field[T]], ... }
pub record field[T] { name: string, index: i64, notes: list[note], at: place, ... }
```

Only the compiler makes a `case` or a `field`. The code for the fields of one case is a `held_case[T]`, and the code for one field of a new value is a `made[T]`.

| Function | Result | Meaning |
| --- | --- | --- |
| `cases_of[T]()` | `list[case[T]]` | The cases of `T`, which is a union, a record or a tuple. The last two have one case. |
| `by_case(value: code[T], arm: fn(case[T], held_case[T]) -> code[R])` | `code[R]` | A `match` on `value` with the code `arm` gives for each case. |
| `if_case(value: code[T], c: case[T], then: fn(held_case[T]) -> code[R], other: code[R])` | `code[R]` | The code `then` gives when `value` is of the case `c`, and `other` when it is not. |
| `by_index(index: code[i64], arm: fn(case[T]) -> code[R], other: code[R])` | `code[R]` | The code `arm` gives for the case numbered `index`, or `other` when there is none. |
| `held.get(f: field[T])` | `code[f.type]` | The code that reads the field `f`. |
| `f.with(piece: code[f.type])` | `made[T]` | The field `f` with the code for its value. |
| `c.make(pieces: list[made[T]])` | `code[T]` | A value of the case `c`, with one piece for each field. |
| `fail_at(at: place, message: string)` | `never` | Fails the build with `message` at a place in the source, such as `f.at`. |

## Maps

A map holds values by key. There are two kinds, and neither ever changes: `with_entry` returns a new map and leaves the old one as it was.

- **`map[K, V]`** is a hash map, written bare. It suits a table that is built and then read, which is most of them.
- **`ordered_map[K, V]`** is a balanced tree, written with its address. It suits a table that has to list its entries in key order, or that is kept in several versions, as the names in scope of nested blocks are.

Both are [opaque types]({{< relref "/language/modules#opaque-types" >}}), so only their own directories can inspect or construct what is inside them. Both give their entries as `map_entry`:

```text
pub record map_entry[K, V] { key: K, value: V }
```

### Hash maps

In `std/collections/map/map.qdx`. The key type has `equality` and `hashed`, as integers, `bool`, `string`, `bytes` and the records and unions made of them do. Entries keep the order they were first added in.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map()` | `map[K, V]` | A map with no entries. Its types come from where it stands, as in `let m: map[string, i64] = empty_map();`. | |
| `m.len()` | `i64` | The number of entries. | Constant. |
| `m.is_empty()` | `bool` | Whether `m` has no entries. | Constant. |
| `m.entries()` | `list[map_entry[K, V]]` | Every entry, in the order its key was first added. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Constant on average. |
| `m.with_first_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Constant on average. |
| `m.without(key: K)` | `map[K, V]` | `m` without `key`. The other entries keep their order. | Constant on average. |
| `m.value_of(key: K)` | `option[V]` | The value `key` holds, or `none()`. | Constant on average. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Constant on average. |

The costs of `with_entry`, `with_first_entry` and `without` hold when nothing else still uses the map being changed. When something does, as when a program changes a map and then goes back to the earlier one, the change copies the whole map.

Two maps with the same entries are equal and hash alike, whatever order the entries were added in. They can still show and encode differently, because both follow the order of `m.entries()`. The hash of a map adds up a 64-bit hash of each entry, made with `std/hash`, so a cryptographic digest taken of a map is only as strong as those 64 bits. Take it of `m.entries()` when the digest has to resist forgery.

```qdx
fn shown(self: option[i64]) -> string {
  match self {
    none() => "none",
    some(value) => value.to_text()
  }
}

fn main() -> i64 {
  let empty: map[string, i64] = empty_map();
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
| `empty_ordered_map@std/collections/ordered_map()` | `ordered_map@std/collections/ordered_map[K, V]` | A map with no entries. | |
| `m.is_empty()` | `bool` | Whether `m` has no entries. | Constant. |
| `m.entries()` | `list[map_entry[K, V]]` | Every entry, in key order. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `ordered_map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `ordered_map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Grows with the logarithm of the entry count. |
| `m.value_of(key: K)` | `option[V]` | The value `key` holds, or `none()`. | Grows with the logarithm of the entry count. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `i64` | The number of levels in the tree: 0 for an empty map, and at most about 1.44 times the base-2 logarithm of the entry count. It describes the tree, not the entries, so two equal maps can have different heights. It exists to check the balance. | Constant. |
