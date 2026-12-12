---
title: Lists, results, maybe and maps
weight: 4
---

## Lists

In `core/list.qdx`. Declares the type `list[T]`, with its cases `nil` and `cons`, the record `part[V, S]` that `fold` and `build` carry their state in, and the functions on lists. List literals and `++` are written as [lists]({{< relref "/language/lists#lists" >}}) describes.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `items.len()` | `i64` | The number of items. | Grows with the length. |
| `items.appended(back: list[T])` | `list[T]` | The items followed by those of `back`, which `items ++ back` stands for. | Copies `items` and shares `back`, so it grows with the length of `items`. |
| `items.reversed()` | `list[T]` | The items in opposite order, for any item type `T`. | |
| `items.sorted()` | `list[T]` | The items stably ordered by `<`, for any [ordered]({{< relref "/language/generics#type-parameters" >}}) item type `T`. | Grows as $n \log n$. |
| `items.sorted_by(key: fn(T) -> K)` | `list[T]` | The items stably ordered by `key`, for any [ordered]({{< relref "/language/generics#type-parameters" >}}) key type `K`. | Grows as $n \log n$. |
| `items.mapped(f: fn(T) -> U)` | `list[U]` | The list of `f(item)` for each item, in order. | Constant stack, grows with the length. |
| `items.filtered(keep: fn(T) -> bool)` | `list[T]` | The items for which `keep` is true, in order. | Constant stack, grows with the length. |
| `items.folded(start: S, step: fn(S, T) -> S)` | `S` | `step` applied from left to right, starting from `start`. | Constant stack, grows with the length. |
| `items.any(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for some item. Stops at the first match. | Grows with the length. |
| `items.all(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for every item. Stops at the first mismatch. | Grows with the length. |
| `items.first_where(holds: fn(T) -> bool)` | `maybe[T]` | `found` with the first item for which `holds` is true, or `missing()`. | Grows with the length. |
| `items.joined(separator: bytes)` | `bytes` | The items of a `list[bytes]` in one run, with `separator` between each two. With `""` nothing goes between them. | Copies the total length once for each doubling of the item count. |
| `items.contains(item: T)` | `bool` | Whether some item equals `item`, for any [equatable]({{< relref "/language/generics#type-parameters" >}}) item type `T`. | Grows with the length. |
| `text.lines()` | `list[bytes]` | The bytes `text` split at each line end. A line end at the very end adds no empty item. | |

```qdx
fn main() -> i64 {
  let fruit = ["pear", "apple", "fig"];
  print("joined: " ++ fruit.joined(", ") ++ "\n");
  print("sorted: " ++ fruit.sorted().joined(", ") ++ "\n");
  print("reversed: " ++ fruit.reversed().joined(", ") ++ "\n");
  print("contains: " ++ bool_text(fruit.contains("fig")) ++ "\n");
  print("lines: " ++ "one\ntwo\n".lines().joined(" | ") ++ "\n")
}

fn bool_text(holds: bool) -> bytes { if holds { "true" } else { "false" } }
```

```output
joined: pear, apple, fig
sorted: apple, fig, pear
reversed: fig, apple, pear
contains: true
lines: one | two
```

## Results

In `core/result.qdx`. A value that is either a result or an error. A function that succeeds with nothing to return gives `result[(), E]` and `ok(value: ())`.

```text
union result[T, E] { ok(value: T), err(error: E) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `r.is_ok()` | `bool` | Whether `r` holds `ok`. |
| `r.is_err()` | `bool` | Whether `r` holds `err`. |
| `r.unwrap()` | `T` | The value of `ok`, or stops the program showing `E` (`E: shown`). |
| `r.unwrap_or(fallback: T)` | `T` | The value of `ok`, or `fallback` when `r` holds `err`. |
| `r.mapped(f: fn(T) -> U)` | `result[U, E]` | `ok` with `f(value)`, or the `err` unchanged. |
| `r.mapped_err(f: fn(E) -> F)` | `result[T, F]` | `err` with `f(error)`, or the `ok` unchanged. |

## Maybe

In `core/maybe.qdx`. A value that may be missing:

```text
union maybe[T] { missing(), found(value: T) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `m.unwrap()` | `T` | The value of `found`, or stops the program if `m` is `missing`. |
| `m.unwrap_or(fallback: T)` | `T` | The value of `found`, or `fallback` when `m` is `missing`. |
| `m.ok_or(error: E)` | `result[T, E]` | `ok` with the value of `m`, or `err` with `error` when `m` is `missing`. |
| `m.mapped(f: fn(T) -> U)` | `maybe[U]` | `found` with `f(value)`, or `missing()`. |

## Cases and notes

In `core/cases.qdx` and `core/note.qdx`, written over the [shape functions]({{< relref "/language/generics#derived-functions" >}}) and [notes]({{< relref "/language/generics#notes-and-refusals" >}}).

```text
pub union note_value { note_flag(), note_text(value: bytes), note_int(value: i64), note_bool(value: bool) }
pub record note { name: bytes, value: note_value }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `case_named[T](name: bytes)` | `maybe[i64]` | The number of the case of `T` called `name`, counted from 0, or `missing()` when `T` has none. A type that is not a union has one case, named after the type. | Grows with the number of cases. |
| `notes.has_note(name: bytes)` | `bool` | Whether `notes` (`list[note]`) contains a note named `name`. | Grows with the length. |
| `notes.note_of(name: bytes)` | `maybe[note_value]` | `found` with the first value for `name`, or `missing()`. | Grows with the length. |
| `notes.note_text_of(name: bytes)` | `maybe[bytes]` | `found` with the text value of the first `note_text` named `name`, or `missing()`. | Grows with the length. |
| `notes.note_int_of(name: bytes)` | `maybe[i64]` | `found` with the `i64` value of the first `note_int` named `name`, or `missing()`. | Grows with the length. |
| `notes.note_bool_of(name: bytes)` | `maybe[bool]` | `found` with the `bool` value of the first `note_bool` named `name`, or `missing()`. | Grows with the length. |

## Maps

In `core/map.qdx`. A map from keys to values, kept in key order as a balanced tree. The key type is [ordered]({{< relref "/language/generics#type-parameters" >}}). A map never changes. `with_entry` returns a new map and leaves the old one unchanged, sharing all entries except those on the path to the changed key.

`map[K, V]` is an [opaque type]({{< relref "/language/modules#opaque-types" >}}). No program outside `core` can inspect or construct its tree directly, so every map stays balanced. Two maps are equal when they hold the same entries, whatever order the entries went in, and they are ordered by their entries in key order. Comparing them takes time that grows with the entry count.

```text
pub record map_entry[K, V] { key: K, value: V }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map()` | `map[K, V]` | A map with no entries. Its types come from where it stands, as in `let m: map[bytes, i64] = empty_map();`. | |
| `m.map_entries()` | `list[map_entry[K, V]]` | Every entry, in key order. Maps compare as this list does. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Grows with the logarithm of the entry count. |
| `m.value_of(key: K)` | `maybe[V]` | The value `key` holds, or `missing()`. | Grows with the logarithm of the entry count. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `i64` | The number of levels in the tree: 0 for an empty map, and at most about 1.44 times the base-2 logarithm of the entry count. It describes the tree, not the entries, so two equal maps can have different heights. It exists to check the balance. | |

```qdx
fn shown(self: maybe[i64]) -> bytes {
  match self {
    missing() => "none",
    found(value) => value.to_text()
  }
}

fn main() -> i64 {
  let empty: map[bytes, i64] = empty_map();
  let scores = empty.with_entry("mira", 17).with_entry("ines", 9).with_entry("mira", 20);
  let first_kept = scores.with_first_entry("ines", 1).with_first_entry("tomas", 4);
  print("mira: " ++ scores.value_of("mira").shown() ++ "\n");
  print("tomas: " ++ scores.value_of("tomas").shown() ++ "\n");
  print("ines, first kept: " ++ first_kept.value_of("ines").shown() ++ "\n");
  print("tomas, first kept: " ++ first_kept.value_of("tomas").shown() ++ "\n");
  print("empty: " ++ empty.value_of("mira").shown() ++ "\n");
  print("same entries: " ++ (if first_kept == scores.with_entry("tomas", 4) { "yes" } else { "no" })
    ++ "\n")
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

### Hash maps (`std/collections/map`)

In `std/collections/map/map.qdx`. An insertion-ordered hash map backed by `vec` (`K: equatable + hashed`), with $O(1)$ expected lookup and in-place linear updates via static uniqueness.

The constant costs below hold when nothing else still uses the map being changed. When something does, as when a program changes a map and then goes back to the earlier one, the change copies the whole map. An ordered map copies only the path to the changed entry, so it suits maps that are kept in several versions, such as the names in scope of nested blocks.

Two maps with the same entries are equal and hash alike, whatever order the entries were added in. The hash of a map adds up a 64-bit hash of each entry, made with `std/hash`, so a cryptographic digest taken of a map is only as strong as those 64 bits. Take it of `m.entries()` when the digest has to resist forgery.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map@std/collections/map()` | `map@std/collections/map[K, V]` | An empty hash map. | |
| `m.len()` | `i64` | The number of live entries. | Constant. |
| `m.entries()` | `list[map_entry[K, V]]` | Every live entry, in insertion order. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Constant amortized. |
| `m.with_first_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value` if `key` held nothing. | Constant amortized. |
| `m.without(key: K)` | `map[K, V]` | `m` without `key`, preserving insertion order of remaining entries. | Constant amortized. |
| `m.value_of(key: K)` | `maybe[V]` | The value `key` holds, or `missing()`. | Constant expected. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Constant expected. |

### Ordered maps (`std/collections/ordered_map`)

In `std/collections/ordered_map/ordered_map.qdx`. A persistent balanced AVL tree kept in key order (`K: ordered`), addressed explicitly when sorted iteration or persistent sharing is needed.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_ordered_map@std/collections/ordered_map()` | `ordered_map@std/collections/ordered_map[K, V]` | An empty ordered map. | |
| `m.entries()` | `list[map_entry[K, V]]` | Every entry, in key order. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `ordered_map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `ordered_map[K, V]` | `m` with `key` holding `value` if `key` held nothing. | Grows with the logarithm of the entry count. |
| `m.value_of(key: K)` | `maybe[V]` | The value `key` holds, or `missing()`. | Grows with the logarithm of the entry count. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `i64` | The height of the balanced tree. | Constant. |
