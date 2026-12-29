---
title: Collections, results and options
weight: 4
---

The types that hold other values, from lists and dynamic arrays to maps, with `Result` and `Option`.

## Lists

In `std/collections/list/`. Declares the type `List[T]`, with its cases `Nil` and `Cons`, and the functions on lists. The functions that compare items, which are `sort`, `sort_by` and `contains`, are in `std/collections/vec/`. List literals and `++` are written as [lists]({{< relref "/reference/language/lists#lists" >}}) describes.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `items.len()` | `i64` | The number of items. | Grows with the length. |
| `items.append(back: List[T])` | `List[T]` | The items followed by those of `back`, which `items ++ back` stands for. | Copies `items` and shares `back`, so it grows with the length of `items`. |
| `items.reverse()` | `List[T]` | The items in opposite order, for any item type `T`. | |
| `items.sort()` | `List[T]` | The items stably ordered by `<`, for any item type `T` with [ordering]({{< relref "/reference/language/generics#type-parameters" >}}). | Grows as n log n. |
| `items.sort_by(key: fn(T) -> K)` | `List[T]` | The items stably ordered by `key`, for any key type `K` with [ordering]({{< relref "/reference/language/generics#type-parameters" >}}). | Grows as n log n. |
| `items.map(f: fn(&T) -> U)` | `List[U]` | The list of `f(item)` for each item, in order. | Constant stack, grows with the length. |
| `items.filter(keep: fn(&T) -> bool)` | `List[&T]` | Borrows of the items for which `keep` is true, in order. | Constant stack, grows with the length. |
| `items.retain(keep: fn(&T) -> bool)` | `List[T]` | The items for which `keep` is true, in order. Takes `items`. | Constant stack, grows with the length. |
| `items.fold(start: S, step: fn(S, &T) -> S)` | `S` | `step` applied from left to right, starting from `start`. | Constant stack, grows with the length. |
| `items.any(holds: fn(&T) -> bool)` | `bool` | Whether `holds` is true for some item. Stops at the first match. | Grows with the length. |
| `items.all(holds: fn(&T) -> bool)` | `bool` | Whether `holds` is true for every item. Stops at the first mismatch. | Grows with the length. |
| `items.first_where(holds: fn(&T) -> bool)` | `Option[&T]` | `Some` with the first item for which `holds` is true, or `None()`. | Grows with the length. |
| `items.join(separator)` | `string` or `bytes` | The items of a `List[string]` or a `List[bytes]` in one run, with `separator` between each two. With `""` nothing goes between them. | One allocation, and one copy of each item. |
| `items.contains(item: T)` | `bool` | Whether some item equals `item`, for any item type `T` with [equality]({{< relref "/reference/language/generics#type-parameters" >}}). | Grows with the length. |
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

## Dynamic arrays

In `std/collections/vec/`. `Vec[T]` is an immutable contiguous array with O(1) indexing, built on `empty_vec`, `vec_with_capacity`, `len`, `vec_at`, `vec_with_at`, `vec_push` and `vec_truncate`. `Vec[T]` implements `Equal`, `Order`, `Hash`, `Clone`, `Show`, `Encode`, `Decode` and `Report` when `T` does, and supports `++` through `append`. Its items lie side by side at the size of their type, so a `u8` or a `bool` takes one byte, a `u32` or a `char` four and an `i64` eight. A union whose cases have no fields takes one byte too, when it has at most 256 of them. Any other record, union value, `string` or `bytes` takes eight for its address.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `v.at(index: i64)` | `&T` | The item at `index`. Stops if `index` is outside `v`. | One load and one bounds check. |
| `v.get(index: i64)` | `Option[&T]` | `Some` with the item at `index`, or `None()` outside `v`. | |
| `v.with_at(index: i64, value: T)` | `Vec[T]` | A `Vec` with `value` at `index`. Stops if `index` is outside `v`. | |
| `v.push(value: T)` | `Vec[T]` | A `Vec` with `value` appended at the end. | |
| `v.truncate(new_len: i64)` | `Vec[T]` | A `Vec` shortened to `new_len` items. Stops if `new_len` is outside `0..len`. | |
| `v.pop()` | `VecPop[T]` | `VecEmpty()` when empty, or `VecItem(value, rest)` with the last item and the shortened `Vec`. | |
| `v.last()` | `Option[&T]` | `Some` with the last item, or `None()` when empty. | |
| `v.first()` | `Option[&T]` | `Some` with the first item, or `None()` when empty. | |
| `v.is_empty()` | `bool` | Whether `v.len() == 0`. | |
| `v.clear()` | `Vec[T]` | An empty `Vec` (`v.truncate(0)`). | |
| `v.without_first()` | `Vec[T]` | `v` without its first item. Stops when empty. | |
| `v.without_last()` | `Vec[T]` | `v` without its last item. Stops when empty. | |
| `v.insert(index: i64, value: T)` | `Vec[T]` | `v` with `value` inserted at `index`. Stops if outside `0..=len`. | |
| `v.swap(a: i64, b: i64)` | `Vec[T]` | `v` with items at `a` and `b` exchanged. Stops if outside `v`. | |
| `v.resize(new_len: i64, value: T)` | `Vec[T]` | Resizes `v` to `new_len`, cloning `value` if growing. Stops if negative. | |
| `v.slice(start: i64, end: i64)` | `Vec[T]` | A new `Vec` with items from `start` up to `end`. Stops if outside `v`. | Copies the range. |
| `v.split_off(at: i64)` | `(Vec[T], Vec[T])` | Splits `v` into `[0..at)` and `[at..len)`. Stops if outside `0..=len`. | |
| `v.append(back: Vec[T])` | `Vec[T]` | `v` followed by `back` (also written `v ++ back`). | |
| `v.extend(items: I)` | `Vec[T]` | Appends all items from an `Iterator[T]` to `v`. | |
| `v.dedup()`, `v.dedup_by(same: fn(&T, &T) -> bool)` | `Vec[T]` | Removes consecutive equal items. | |
| `v.rotate_left(mid: i64)`, `v.rotate_right(k: i64)` | `Vec[T]` | Rotates items cyclically left or right. Stops if outside `0..=len`. | |
| `vec_repeat(value: T, count: i64)` | `Vec[T]` | A `Vec` holding `value` `count` times. Stops if `count` is negative. | One allocation, filled by doubling. |
| `vec_from(count: i64, make: fn(i64) -> T)` | `Vec[T]` | A `Vec` of `count` items made by `make(0)`, `make(1)`, ... Stops if negative. | One allocation. |
| `v.to_bytes()` | `bytes` | The items of a `Vec[u8]` as `bytes`. | One allocation, and a copy of each byte. |
| `items.to_vec()`, `v.to_list()` | `Vec[T]`, `List[T]` | Convert between `List[T]` and `Vec[T]`. | Linear. |
| `v.reverse()` | `Vec[T]` | The items of `v` in reverse order. | |
| `v.join(separator)` | `string` or `bytes` | The items of a `Vec[string]` or a `Vec[bytes]` in one run, with `separator` between each two. | One allocation, and one copy of each item. |
| `v.contains(item: T)` | `bool` | Whether `item` appears in `v`, for `T: Equal`. | |
| `v.starts_with(prefix: &Vec[T])`, `v.ends_with(suffix: &Vec[T])` | `bool` | Whether `v` starts with `prefix` or ends with `suffix`, for `T: Equal`. | |
| `v.index_of(item: T)` | `Option[i64]` | The first position holding `item`, or `None()`, for `T: Equal`. | Grows with the length. |
| `v.map(f: fn(&T) -> U)` | `Vec[U]` | Each item transformed by `f`. | |
| `v.into_map(f: fn(T) -> U)` | `Vec[U]` | As `map`, but `f` owns each item, so it can change or keep it without a clone. Takes `v`. | |
| `v.filter(keep: fn(&T) -> bool)` | `Vec[&T]` | Borrows of the items for which `keep` is true. `v` stays as it is. | One allocation, with room for every item of `v`. |
| `v.retain(keep: fn(&T) -> bool)` | `Vec[T]` | `v` with only the items for which `keep` is true. Takes `v`. | No allocation when nothing else reads `v`. |
| `v.fold(start: S, step: fn(S, &T) -> S)` | `S` | Reduces `v` from left to right. | |
| `v.into_fold(start: S, step: fn(S, T) -> S)` | `S` | As `fold`, but `step` owns each item, as when one item becomes several. Takes `v`. | |
| `v.any(holds: fn(&T) -> bool)`, `v.all(holds: fn(&T) -> bool)` | `bool` | Whether any or every item satisfies `holds`. | |
| `v.first_where(holds: fn(&T) -> bool)` | `Option[&T]` | The first item satisfying `holds`, or `None()`. | |
| `v.iter()` | `VecIter[T]` | A lazy `DoubleEndedIterator` yielding `&T` borrows from `v`. | |
| `v.into_iter()` | `VecIntoIter[T]` | A lazy `DoubleEndedIterator` yielding owned `T` items, taking `v`. | |
| `v.chunks(size: i64)`, `v.windows(size: i64)` | `ChunksIter[T]`, `WindowsIter[T]` | Lazy iterators yielding non-overlapping chunks or sliding windows of `&T`. Stops if `size <= 0`. | |
| `it.collect()` | `Vec[T]` | Collects any `Iterator[T]` into a `Vec[T]`, pre-sizing from `size_hint`. | |
| `it.partition(keep: fn(&T) -> bool)` | `(Vec[T], Vec[T])` | Splits any `Iterator[T]` into items matching `keep` and the rest. | |
| `it.unzip()` | `(Vec[A], Vec[B])` | Splits an `Iterator[(A, B)]` into a pair of `Vec`s. | |
| `v.sort()`, `v.sort_by(key: fn(&T) -> K)` | `Vec[T]` | Sorted by item order or by `key`, with equal items kept in their order. Items already in order are given back as they are. | O(n log n). Uses room for `2n` items while it works. |
| `v.is_sorted()`, `v.is_sorted_by(key: fn(&T) -> K)` | `bool` | Whether `v` is in non-decreasing order. | Linear. |
| `v.search_sorted(item: &T)`, `v.search_sorted_by(key: fn(&T) -> K, target: &K)` | `Result[i64, i64]` | Binary search on a sorted `Vec`: `Ok(first_index)` or `Err(insert_index)`. | O(log n). |

## Slices

In `std/collections/slice/`. `&[T]` is a view of the items of a `Vec[T]`, made with `&v` and taken apart as [slices]({{< relref "/reference/language/lists#slices" >}}) describes. It implements `Equal`, `Show`, `Display` and `Report` when `T` does.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `s.len()` | `i64` | The number of items in the slice. | |
| `s.is_empty()` | `bool` | Whether the slice has no items. | |
| `s.at(index: i64)` | `&T` | The item at `index`, counted from the start of the slice. Stops if `index` is outside it. | One load and two checks. |
| `s.to_vec()` | `Vec[T]` | A new `Vec` with the items of the slice. | Copies the items. |
| `s.contains(item: T)` | `bool` | Whether some item equals `item`, for `T: Equal`. | Grows with the length. |
| `s.map(f: fn(&T) -> U)` | `Vec[U]` | Each item transformed by `f`. | One allocation. |
| `s.filter(keep: fn(&T) -> bool)` | `Vec[&T]` | Borrows of the items for which `keep` is true. | |
| `s.fold(start: S, step: fn(S, &T) -> S)` | `S` | `step` applied from left to right, starting from `start`. | |
| `s.any(holds: fn(&T) -> bool)`, `s.all(holds: fn(&T) -> bool)` | `bool` | Whether any or every item satisfies `holds`. | Stops at the item that decides it. |
| `s.first_where(holds: fn(&T) -> bool)` | `Option[&T]` | The first item satisfying `holds`, or `None()`. | |

`&v` stands for `slice_of(v)`, and `&[a, b]` for `slice_of_list([a, b])`.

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
| `m.as_ref()` | `Option[&T]` | The value of `Some` as a borrow, which leaves it in `m`, as in `child.stdin.as_ref().unwrap()`. |
| `m.copied()` | `Option[T]` | For an `Option[&T]` of a type with `Copy`, such as a number, the value itself, as in `scores.last().copied().unwrap_or(0)`. |
| `m.cloned()` | `Option[T]` | For an `Option[&T]`, a clone of the value. |
| `m.ok_or(error: E)` | `Result[T, E]` | `Ok` with the value of `m`, or `Err` with `error` when `m` is `None`. |
| `m.map(f: fn(T) -> U)` | `Option[U]` | `Some` with `f(value)`, or `None()`. |

## Borrows

In `std/borrow/`. A `&T` is a `Borrow[T]`, which a program writes only as [`&T`]({{< relref "/reference/language/functions#-parameters" >}}). It is shown, compared, hashed and encoded as the value it reads. A trait's `impl` for every `&T` reaches that value with `self.read_borrow()`.

## Boxes

In `std/box/`. A `Box[T]` holds one value of type `T` on the heap. A type that contains itself writes `Box` around the inner one.

```text
record Box[T] { inside: T }
```

```qdx
union Tree { Leaf(n: i64), Node(left: Box[Tree], right: Box[Tree]) }

fn sum(self: Tree) -> i64 {
  match self {
    Leaf(n) => n,
    Node(left, right) => left.sum() + right.sum()
  }
}

fn main() -> i64 {
  let tree = Node(left: box(Leaf(n: 3)), right: box(Node(left: box(Leaf(n: 4)), right: box(Leaf(n: 5)))));
  print("{}", tree.sum())
}
```

```output
12
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `box(value: T)` | `Box[T]` | A box that holds `value`. | One allocation, for a value that is not on the heap already. |

- **Reading needs no mark.** A field, a function after a dot and a `match` reach what is inside, and so does a pattern within a pattern. A box is also accepted where a `T` is expected, as an argument, a field, a result or the value of a `let` with a type.
- **Traits.** A trait function after a dot is the box's own when `Box` has an `impl` of the trait, and otherwise that of what is inside. A trait whose default body goes through the fields of a type asks each field for the trait, so it needs `impl[T: Named] Named for Box[T] {}`, as it does for `Vec`.
- **Making one is always written.** A `T` is never put in a box without `box(...)`.
- **A name keeps the box.** After `let same = left`, `same` is a `Box[Tree]` too. `same.inside` gives the `Tree`.
- **It is compared, ordered, hashed, shown and encoded as what is inside.**

## Maps

A map holds values by key. There are two kinds, and neither ever changes: `with_entry` returns a new map and leaves the old one as it was.

- **`Map[K, V]`** is a hash map, written bare. It suits a table that is built and then read, which is most of them.
- **`OrderedMap[K, V]`** is a balanced tree, written with its address. It suits a table that has to list its entries in key order, or that is kept in several versions, as the names in scope of nested blocks are.

Both are [opaque types]({{< relref "/reference/language/modules#opaque-types" >}}), so only their own directories can inspect or construct what is inside them. Both give their entries as `MapEntry`:

```text
pub record MapEntry[K, V] { key: K, value: V }
```

### Hash maps

In `std/collections/map/map.qdx`. The key type has `Equal` and `Hash`, as integers, `bool`, `string`, `bytes` and the records and unions made of them do. Entries keep the order they were first added in. A map of up to 8 entries compares its keys one after another and has no table of buckets.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map()` | `Map[K, V]` | A map with no entries. Its types come from where it stands, as in `let m: Map[string, i64] = empty_map();`. | |
| `m.len()` | `i64` | The number of entries. | Constant. |
| `m.is_empty()` | `bool` | Whether `m` has no entries. | Constant. |
| `m.entries()` | `Vec[MapEntry[&K, &V]]` | Every entry, in the order its key was first added. `m` stays as it is. | Grows with the entry count. |
| `m.into_entries()` | `Vec[MapEntry[K, V]]` | The same entries, moved out of `m`. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `Map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Constant on average. |
| `m.with_first_entry(key: K, value: V)` | `Map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Constant on average. |
| `m.without(key: &K)` | `Map[K, V]` | `m` without `key`. The other entries keep their order. | Constant on average. |
| `m.value_of(key: &K)` | `Option[&V]` | The value `key` holds, or `None()`. | Constant on average. |
| `m.contains(key: &K)` | `bool` | Whether `m` holds an entry for `key`. | Constant on average. |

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

In `std/collections/ordered_map/ordered_map.qdx`. The key type has [ordering]({{< relref "/reference/language/generics#type-parameters" >}}). A changed map shares all entries with the earlier one except those on the path to the changed key, so keeping both costs little. Two ordered maps are equal when they hold the same entries, and they are ordered by their entries in key order.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_ordered_map@std/collections/ordered_map()` | `OrderedMap@std/collections/ordered_map[K, V]` | A map with no entries. | |
| `m.is_empty()` | `bool` | Whether `m` has no entries. | Constant. |
| `m.entries()` | `Vec[MapEntry[&K, &V]]` | Every entry, in key order. `m` stays as it is. | Grows with the entry count. |
| `m.into_entries()` | `Vec[MapEntry[K, V]]` | The same entries, moved out of `m`. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `OrderedMap[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `OrderedMap[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Grows with the logarithm of the entry count. |
| `m.value_of(key: &K)` | `Option[&V]` | The value `key` holds, or `None()`. | Grows with the logarithm of the entry count. |
| `m.contains(key: &K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `i64` | The number of levels in the tree: 0 for an empty map, and at most about 1.44 times the base-2 logarithm of the entry count. It describes the tree, not the entries, so two equal maps can have different heights. It exists to check the balance. | Constant. |
