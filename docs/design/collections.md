# Collections

Status: decided on 26 December 2026, after measuring against Rust. `Vec`, `Map`, `OrderedMap` and the linked list are built. What each of the others holds, and what changes inside the built ones, is below. `maps.md` keeps the measurements of the compiler's own tables, and `arrays.md` has fixed arrays.

## Goal

A collection is used everywhere and changes rarely. So the names, what each type promises and how it is built are settled together, before more code depends on them.

1. **One type for each job.** Two types that do the same job make every reader ask which one to take.
2. **A name says what the type does.** How it is built can then change without changing a program.
3. **The same input gives the same output.** No collection has an order that changes from run to run.
4. **As fast as Rust,** once `O1` stores records side by side. What is slower for another reason is a fault of the design and is fixed in it.

## The types

| Type | For | In the prelude | State |
| --- | --- | --- | --- |
| `Vec[T]` | Items in order, the everyday type | yes | built |
| `VecDeque[T]` | Adding and taking at both ends | no | to build |
| `LinkedList[T]` | Many lists that share their ends | no | built as `List` |
| `Map[K, V]` | Finding a value by its key, the everyday type | yes | built, new inside |
| `Set[T]` | Whether something is there | yes | to build |
| `OrderedMap[K, V]` | Keys in order, ranges of keys, and cheap copies | no | built, new inside |
| `OrderedSet[T]` | The same for a set | no | to build |
| `BinaryHeap[T]` | Taking the smallest item next | no | to build |

`[T; N]` and `&[T]` belong to the same family and have their own documents.

## Decisions

### `Map` stays, and there is no `HashMap` beside it

`Map` is a hash map already. It keeps its entries in the order they were added, which `HashMap` in Rust does not. The question was what that order costs. Each row is the time of one lookup of a number, in Rust, with the same hash function.

| Entries | 100 | 1,000 | 10,000 | 100,000 |
| --- | ---: | ---: | ---: | ---: |
| `HashMap`, no order | 1.8 ns | 1.9 ns | 2.1 ns | 3.2 ns |
| Entries in order, found in groups | 2.1 ns | 2.1 ns | 2.7 ns | 4.6 ns |
| Entries in order, as `Map` finds them today | 1.9 ns | 2.0 ns | 7.1 ns | 8.5 ns |
| `HashMap` as Rust sets it up | 6.9 ns | 7.1 ns | 7.6 ns | 10.9 ns |

- **The order costs little** when entries are found in groups, and walking them is up to twice as fast as walking a `HashMap`. A second type would save about 1 ns in a large map.
- **Rust's own `HashMap` is slower** because its hash function guards against keys chosen by an attacker. A program that needs this takes a keyed hash from `std/crypto`. It is not a reason for another map.
- **An order that changes from run to run** would break the third goal.

### `Map` finds its entries in groups

Today a bucket holds the number of an entry, and the entry has to be read to see whether its hash fits. In a large map most of the time goes there.

- **`marks: Vec[u8]`** holds 7 bits of the hash for each bucket, or that it is empty or removed. A `u8x32` compares 32 of them at once, so an entry is read almost only when it is the right one. The first 32 marks are repeated at the end, so that a group may start anywhere.
- **`numbers: Vec[u32]`** holds the number of the entry. With the marks a bucket takes 5 bytes instead of 8, and a map holds at most 4,294,967,295 entries.
- **`slots`** stays what it is, the entries in the order they were added.
- **The table is at most 7/8 full** instead of 3/4, since looking further costs little.
- **A map of up to 8 entries has no table.** It compares its entries one after another. Many maps are this small (`maps.md`).

A bucket that holds 32 bits of the hash beside the number was measured too. It is simpler and needs no vectors, and it was hardly faster than today at 10,000 entries (6.5 ns), because its table takes 8 bytes for each bucket and leaves the cache as early.

### `OrderedMap` becomes a B-tree whose nodes are shared

`OrderedMap` is a balanced binary tree. The compiler needs its cheap copies, since it goes back to the names of an outer block (`maps.md`). `BTreeMap` in Rust is faster to build and to search, and is copied whole.

| 10,000 entries, number keys | Find | Build, each key | Walk, each key | Change one and keep the old |
| --- | ---: | ---: | ---: | ---: |
| `OrderedMap` today, in qdx | 62 ns | 209 ns | 6.2 ns | 0.2 µs |
| The same tree in Rust | 70 ns | 303 ns | 1.6 ns | 0.3 µs |
| `BTreeMap` | 45 ns | 52 ns | 1.0 ns | 103 µs |
| B-tree with shared nodes | 54 ns | 73 ns | 0.3 ns | 0.3 µs |

- **One type does both jobs.** A node holds up to 15 keys. A change copies the nodes on its way only when another map holds them too, and otherwise changes them where they are.
- **It is as cheap to copy as today,** and close to `BTreeMap` in everything else. So there is no `BTreeMap` beside it.
- **It needs `O1`.** Whether a node is held by another map is the count of an `Rc[T]`. Without it every insert copies its way through the tree, and only finding and walking would gain.

### Sets are types of their own

`Set[T]` is a `Map[T, ()]` and `OrderedSet[T]` an `OrderedMap[T, ()]`, whose empty value takes no room. They are not built twice, and they get faster with the maps below them. About 390 lines of this repository write `Map[K, bool]` for a set today, where nothing says what `false` would mean.

### `VecDeque` is a ring

Taking the first item of a `Vec` copies all the others. 40,000 steps of a queue of 1,000 numbers took 785 MB on 26 December 2026.

- **One `Vec` whose size is a power of two,** where the queue starts, and how long it is. Item `i` is at `(start + i) & (size - 1)`, so the end goes on at the front.
- **Every end is quick.** Adding and taking at both ends takes the same time however long the queue is, but for the moments in which it doubles.
- **It is not `Vec` itself,** since `Vec` promises one block in order, which a `&[T]` and vectors depend on.

### `BinaryHeap` gives the smallest first

Rust gives the largest. What a heap is used for mostly wants the smallest, such as the next moment in a schedule or the nearest place in a search. Its functions say so in their names, `pop_smallest` and `smallest`, so nobody has to remember which it is. It is one `Vec`, and `Order` decides.

### `LinkedList` stays small

It is for programs that keep many lists with the same end, which a `Vec` would copy. It gets no functions that hide a walk, such as reading item `i`.

## What each type offers

The names are those `Vec` and `Map` have today. `O1` changes how a change is written, for all of them at once.

| Type | Functions | Time |
| --- | --- | --- |
| `VecDeque` | `push_back`, `push_front`, `pop_back`, `pop_front`, `first`, `last`, `at`, `with_at`, `len` | the same at any length |
| | `to_vec`, `for` | each item once |
| `Map` | `value_of`, `contains`, `with_entry`, `with_first_entry`, `without`, `len` | the same at any length |
| | `entries`, `keys`, `values`, `for` | each entry once, in the order added |
| `Set` | `contains`, `with`, `without`, `len` | the same at any length |
| | `union`, `intersection`, `difference`, `is_subset`, `to_vec`, `for` | each item once |
| `OrderedMap` | `value_of`, `contains`, `with_entry`, `with_first_entry`, `without`, `first`, `last`, `next_after`, `last_before` | grows with the logarithm |
| | `range`, `entries`, `keys`, `values`, `for` | each entry once, in key order |
| `OrderedSet` | those of `Set`, and `first`, `last`, `next_after`, `last_before` and `range` | as `OrderedMap` |
| `BinaryHeap` | `push`, `pop_smallest`, `smallest`, `len` | grows with the logarithm, and `smallest` the same at any length |

- **`without`, `first`, `last`, `range`, `next_after` and `last_before` are missing from `OrderedMap` today.** A name cannot be taken out of one.
- **All of them have** `Equal`, `Hash`, `Show`, `Encode` and `Decode`. Two maps or sets are equal when they hold the same, whatever the order they were filled in. `OrderedMap` and `OrderedSet` have `Order` as well.

## What was left out

- **A persistent hash map** was planned for the compiler's scopes (`maps.md`). The shared B-tree has cheap copies too, so it is measured first, and the hash trie is built only if it is still clearly faster there.
- **A set of bits** waits for a table that needs one.
- **A vec of up to a few items without a heap block** is what `[T; N]` and records side by side are for.

## Order of work

Each step has unit tests, a comparison with a simple model on random operations, and a run of `docs/bench/maps_rust`.

1. **`Set` and `OrderedSet`,** and `Map[K, bool]` in `compiler/` and `std/` moves to them.
2. **`VecDeque`.**
3. **`Map` in groups,** measured on the compiler's own build too. Its entries stay where they are, so `O1` changes nothing in it.
4. **`BinaryHeap`.**
5. **`OrderedMap` as a shared B-tree,** with the functions it lacks, after `Rc[T]` of `O1`.
6. **The compiler's scope tables** are measured on it, which decides about the hash trie.
