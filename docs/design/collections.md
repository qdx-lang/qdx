# Collections

Status: decided on 26 December 2026, after measuring against Rust, Go and Chez Scheme and reading the sources of these and of Python. `Vec`, `Map`, `OrderedMap` and the linked list are built. What each of the others holds, and what changes inside the built ones, is below. `arrays.md` has fixed arrays.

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
- **An order that changes from run to run** would break the third goal. Go gives its entries in a random order on purpose, so that no program comes to depend on one. Keeping the order they were added in answers the same worry.
- **Go and Chez Scheme** find a number in 4.4 and 3.5 ns at 1,000 entries and in 7.2 and 9.3 ns at 100,000, both slower than the second row.

### `Map` finds its entries in groups

Today a bucket holds the number of an entry, and the entry has to be read to see whether its hash fits. In a large map most of the time goes there.

- **`marks: Vec[u8]`** holds 7 bits of the hash for each bucket, or that it is empty or removed. A `u8x32` compares 32 of them at once, so an entry is read almost only when it is the right one. The first 32 marks are repeated at the end, so that a group may start anywhere.
- **`numbers: Vec[u32]`** holds the number of the entry. With the marks a bucket takes 5 bytes instead of 8, and a map holds at most 4,294,967,295 entries.
- **`entries: Vec[(K, V)]`** holds the keys and values in the order they were added.
- **`hashes: Vec[u64]`** holds the whole hash of each entry, which only growing needs. It is made together with the marks, so a map of up to 8 entries has none. Today it lies in the entry, where every lookup and every walk reads past it. Moving it out made walking about twice as fast, a lookup in a large map up to 13% faster and a copy 20 to 27% cheaper, and building at most 8% slower at 1,000 entries and more (`docs/bench/map.md`).
- **Which entries are gone** is a table made when the first one is taken out, so a map that only grows never asks.
- **The table is at most 7/8 full** instead of 3/4, since looking further costs little.
- **A map of up to 8 entries has no table.** It compares its entries one after another. Many maps are this small, and Go does the same up to 8.
- **Taking an entry out marks its bucket empty** when the group it lies in still has an empty one, as in Go, since no search goes on past such a group. Only a full group needs the mark for a removed entry, which every later search has to step over.
- **Text keys** are where the order costs most, 26.0 ns against 16.5 ns in Go at 100,000 entries. Part of that is our hash function. One that multiplies to 128 bits and folds the halves together takes its place in the same step, which finds a text key a quarter to a third faster (`algorithms.md`).
- **Growing moves the whole table at once.** Go splits a large map into tables of 1,024 entries so that no single insert takes long. That costs every lookup a step, and no program here needs it.

`dict` in Python keeps its entries in order as our `Map` does, and holds their numbers in 1, 2, 4 or 8 bytes by the size of the table. Tried here with 1, 2 and 4, that made a lookup of a number 0.4 to 1.0 ns slower, since the width has to be chosen each time. It is not taken.

A bucket that holds 32 bits of the hash beside the number was measured too. It is simpler and needs no vectors, and it was hardly faster than today at 10,000 entries (6.5 ns), because its table takes 8 bytes for each bucket and leaves the cache as early.

### `OrderedMap` becomes a B-tree whose nodes are shared

`OrderedMap` is a balanced binary tree. The compiler needs its cheap copies, since it goes back to the names of an outer block. `BTreeMap` in Rust is faster to build and to search, and is copied whole.

| 10,000 entries, number keys | Find | Build, each key | Walk, each key | Change one and keep the old |
| --- | ---: | ---: | ---: | ---: |
| `OrderedMap` today, in qdx | 62 ns | 209 ns | 6.2 ns | 0.2 µs |
| The same tree in Rust | 70 ns | 303 ns | 1.6 ns | 0.3 µs |
| `BTreeMap` | 45 ns | 52 ns | 1.0 ns | 103 µs |
| B-tree with shared nodes | 54 ns | 73 ns | 0.3 ns | 0.3 µs |

- **One type does both jobs.** A node holds up to 15 keys. A change copies the nodes on its way only when another map holds them too, and otherwise changes them where they are.
- **It is as cheap to copy as today,** and close to `BTreeMap` in everything else. So there is no `BTreeMap` beside it.
- **Two maps that share nodes are compared and joined quickly,** since a node that both hold is the same in both and is skipped. Racket does this in its maps. The compiler compares and joins tables that differ in a few names.
- **It needs `O1`.** Whether a node is held by another map is the count of an `Rc[T]`. Without it every insert copies its way through the tree, and only finding and walking would gain.

### Sets are types of their own

`Set[T]` is a `Map[T, ()]` and `OrderedSet[T]` an `OrderedMap[T, ()]`, whose empty value takes no room. They are not built twice, and they get faster with the maps below them. About 390 lines of this repository write `Map[K, bool]` for a set today, where nothing says what `false` would mean.

### `VecDeque` is a ring

Taking the first item of a `Vec` copies all the others. 40,000 steps of a queue of 1,000 numbers took 785 MB on 26 December 2026.

- **A ring and not blocks in a chain.** Python has blocks of 64 items linked both ways, so that nothing ever moves, and reading item `i` walks the blocks. In a ring every item is found at once, and it moves its items only when it doubles.
- **One `Vec` whose size is a power of two,** where the queue starts, and how long it is. Item `i` is at `(start + i) & (size - 1)`, so the end goes on at the front.
- **Every end is quick.** Adding and taking at both ends takes the same time however long the queue is, but for the moments in which it doubles.
- **It is not `Vec` itself,** since `Vec` promises one block in order, which a `&[T]` and vectors depend on.

### `BinaryHeap` gives the smallest first

Rust gives the largest, Go and Python the smallest. What a heap is used for mostly wants the smallest, such as the next moment in a schedule or the nearest place in a search. Its functions say so in their names, `smallest` and `without_smallest`, so nobody has to remember which it is. It is one `Vec` in which each item has four children, which takes about half the time of two in a large heap (`algorithms.md`), and `Order` decides.

### `LinkedList` stays small

It is for programs that keep many lists with the same end, which a `Vec` would copy. It gets no functions that hide a walk, such as reading item `i`.

## What each type offers

Checked on 26 December 2026 function by function against Rust 1.99.1, Go 1.27.5, Chez Scheme 10.4.1 and Python 3.12.3, and against what `compiler/`, `std/`, `tasks/`, `qdx-ir`, `grep`, `time` and `engine` write by hand. "New" is what is missing today. `O1` changes how a change is written, for all types at once.

### Rules

1. **The same job has the same name in every type.** Whoever knows `Vec` and `Map` knows the others.
2. **One way to do a thing.** What another function already does in one call gets no second name. `retain` is `filter`, `extend` is `append`, and a superset is `is_subset` asked the other way round.
3. **Looking and taking are two functions.** `last` gives the item and `without_last` gives the rest, and every type has such a pair for each end it can take from. `Vec` also has `pop`, which gives both in a type of its own, `VecPop`. Only tests and one benchmark use it, so both go. `O1` adds a `pop` that takes the item out in place.
4. **A chain of several steps is a lazy iterator,** which goes through the items once and makes no `Vec` between two steps. A single step stays a function of the collection that runs at once. [Lazy iterators](#lazy-iterators) has the plan.

### `Vec[T]`

| | Built | New |
| --- | --- | --- |
| Make | `empty_vec`, `vec_with_capacity`, `vec_repeat` | `vec_from` |
| Read | `len`, `is_empty`, `at`, `get`, `last`, `slice` | `first` |
| Change | `with_at`, `push`, `append`, `without_last`, `truncate`, `clear` | `without_first`, `insert`, `remove`, `swap` |
| Look for | `contains`, `index_of`, `first_where`, `any`, `all` | `index_where`, `count_where`, `search_sorted`, `is_sorted` |
| Turn into another | `map`, `into_map`, `filter`, `retain`, `reverse`, `sort`, `sort_by` | `filter_map`, `flat_map`, `zip_with`, `partition`, `unique` |
| Work out one value | `fold`, `into_fold`, `join` | `sum`, `min`, `max`, `min_by`, `max_by` |
| Give another type | `to_bytes`, `to_list` | `to_set`, `to_map`, `to_deque`, `to_heap`, `group_by` |

- **`append`** makes a new `Vec` today even when nothing else holds the old one, so a queue that grows by `append` copies itself each time. One such queue in the compiler took 200 MB more on 26 December 2026, a quarter of what building itself needs. It has to grow in place where `push` does.
- **`into_map` and `into_fold`** hand each item over, where `map` and `fold` lend it. Built on 29 December 2026, for the passes of the compiler that change every function of a program. **Measured** in instructions for each item, without making the `Vec`.

  | | Number | Record of two numbers | Record with a text and two `Vec`s |
  | --- | --- | --- | --- |
  | `map` with a clone | | 29 | 355 |
  | `into_map` | 1.4 | 29 | 40 |
  | `into_fold` that pushes | 12 | 34 | 43 |

  Both stay until lazy iterators are built, and are then measured against them. `into_fold` costs more where one item gives one item, and `into_map` cannot give several. A version that puts each item back into the same `Vec` took as many instructions as `into_map` and cannot change the type, so it is left out.
- **`filter_map` and `flat_map`** are written by hand as a `fold` that pushes in about 70 places, though not each of them would fit. `.filter(..).map(..)` makes a `Vec` in between in about 30 more. Both functions wait for lazy iterators, which may make them unnecessary.
- **`vec_from(count, make)`** calls `make` with 0, 1 and so on up to `count`. About 35 places write it as a loop that pushes.
- **`zip_with(other, join)`** goes through two at once and makes one item of each pair, as `vector-map` of Scheme does with two vectors. An eager `zip` would make a `Vec` of pairs only to be walked, so `zip` comes with lazy iterators, and whether `zip_with` is still needed is decided then. About 200 places go through two lists at once. Two of different lengths stop the program. Rust leaves out the rest without a word, and Python does too unless it is asked with `strict=True`, which was added because leaving them out hid mistakes.
- **`to_map`** takes pairs, `Vec[(K, V)]`. A map is filled by a `fold` in about 70 places. A later pair with the same key wins, as with `with_entry`.
- **`group_by(key)`** gives `Map[K, Vec[T]]`, with the groups in the order their first item came.
- **`unique`** keeps the first of equal items and the order. The `dedup` of Rust drops only neighbours, which surprises people.
- **`search_sorted(item)`** gives `Ok(at)` or `Err(at)` with the place the item would go. Of equal items it is the first, as in Go. Rust gives any of them.
- **`min_by` and `max_by`** take a key, as `sort_by` does. Of equal items the first one wins in both, as in Go. In Rust the last one wins in `max_by_key`.

### Largest first

`sort_by`, `BinaryHeap`, `OrderedMap` and `OrderedSet` all go by `Order`, smallest first. A key that is a number can be negated, and a text cannot. `sort_by(..).reverse()` also turns equal items around.

`Reverse[T]` holds a value and orders it the other way round, as in Rust. `names.sort_by(|n| Reverse(value: n))` sorts from the last to the first and keeps equal items in order, and a heap of `Reverse` gives the largest first. One small type in `std/ops` does it for all four, so none of them needs a second function or a flag, as `reverse=True` in Python is.

### `VecDeque[T]`

| | Functions |
| --- | --- |
| Make | `empty_deque`, `deque_with_capacity` |
| Read | `len`, `is_empty`, `first`, `last`, `at`, `get` |
| Change | `push_last`, `push_first`, `without_first`, `without_last`, `with_at`, `append`, `clear` |
| Walk | `for`, `fold`, `any`, `all`, `contains`, `to_vec` |

`push_first` and `push_last` go with `first` and `last`, so there is no `front` and `back` beside them.

### `Map[K, V]` and `OrderedMap[K, V]`

| | Built | New |
| --- | --- | --- |
| Make | `empty_map`, `empty_ordered_map` | `map_with_capacity` |
| Read | `len`, `is_empty`, `contains`, `value_of` | `len` of `OrderedMap` |
| Change | `with_entry`, `with_first_entry`, `without` | `without` of `OrderedMap`, `update`, `with_entries` |
| Walk | `entries` | `for`, `keys`, `values`, `fold`, `any`, `all`, `filter`, `map_values` |
| In key order, only `OrderedMap` | | `first`, `last`, `without_first`, `without_last`, `next_after`, `last_before`, `range` |

- **`update(key, start, change)`** changes the value of a key, and starts from `start` when the key is new. It looks the key up once, where the 26 places that do this by hand look it up twice. It does the work of `entry` in Rust, `hashtable-update!` in Scheme takes the same three, and `ownership.md` has it under the same name.
- **`with_entries(other)`** adds all entries of another map. Where both have a key, the added one wins.
- **`fold`, `any`, `all` and `for`** go through the map itself. Today 24 places copy all entries with `entries()` to walk them once.
- **`range(from, to)`** gives the entries from `from` up to but not including `to`, as `slice` and `0..n` count.

### `Set[T]` and `OrderedSet[T]`

| | Functions |
| --- | --- |
| Make | `empty_set`, `empty_ordered_set`, `set_with_capacity` |
| Read | `len`, `is_empty`, `contains` |
| Change | `with`, `without`, `union`, `intersection`, `difference` |
| Compare | `is_subset`, `is_disjoint` |
| Walk | `for`, `fold`, `any`, `all`, `filter`, `to_vec` |
| In order, only `OrderedSet` | `first`, `last`, `without_first`, `without_last`, `next_after`, `last_before`, `range` |

### `BinaryHeap[T]`

| | Functions |
| --- | --- |
| Make | `empty_heap`, `heap_with_capacity` |
| Read | `len`, `is_empty`, `smallest` |
| Change | `push`, `append`, `without_smallest`, `clear` |
| Walk | `to_vec`, in no order, and `to_sorted_vec` |

`to_heap` of `Vec` builds one in a time that grows with the number of items, where pushing them one by one takes longer. A program that wants an item with a rank uses a tuple with the rank first.

### What all of them have

`Equal`, `Hash`, `Show`, `Encode` and `Decode`, except that a heap has no `Equal` and no `Hash`, since two heaps with the same items may lie differently. Two maps or sets are equal when they hold the same, whatever order they were filled in. `Vec`, `OrderedMap` and `OrderedSet` have `Order` as well.

### What Rust has and qdx leaves out

| In Rust | Why not |
| --- | --- |
| `get_mut`, `iter_mut`, `first_mut`, `entry`, `remove`, `swap_remove` and others with `_mut` in the name | They need `&mut`. `get_mut`, `update`, `remove` and `swap_remove` (taking `&mut self` and returning the removed `T`) come with step 8 of `O1`, for all types. |
| `chunks` (also in Go), `windows`, `split_at`, `split_first`, `as_slice` | `chunks` and `windows` are built on `Vec` returning `Vec[&'a T]` because `Slice[T]` has no `end` field yet. Once `O1` brings zero-copy `(ptr, len)` `&[T]`, `ChunksIter` and `WindowsIter` must be switched to yield `&'a [T]` with no allocation per step, and `split_at`, `split_first` and `as_slice` come with it. |
| `capacity`, `reserve`, `shrink_to_fit` and four more like them | Making room at the start is enough, and `O1` settles how memory is given back. |
| `as_ptr`, `set_len`, `get_unchecked`, `from_raw_parts` | They can break memory. `std` has its own functions for that. |
| `sort_unstable`, `select_nth_unstable` | They are faster because equal items may change places. `sort` is about half as fast as in Rust at 1,000 random numbers (`docs/bench/vec.md`), and making it faster serves every program (`algorithms.md`). |
| `drain`, `splice`, `split_off`, `swap_remove`, `extract_if`, `rotate_left` | Each is a `slice` and an `append`, or a `partition`. |
| In Python, `Counter`, `defaultdict`, `nsmallest`, `heapreplace`, `merge`, a `deque` with `maxlen` | Counting is `update(key, 0, \|n\| n + 1)`, and a missing key is the start of `update`. The others are rare and made of the functions above. |
| `symmetric_difference`, `is_superset`, `get_or_insert`, `replace`, `take` of sets | They are rare, and each is one line with the functions above. |

### Lazy iterators

Decided on 29 December 2026. Until then this design had none.

An iterator has the interface of Rust. `next()` takes `&mut self` and returns `Option[Item]`, so a program can stop early, go through two iterators together, or take one item and continue later. A `for` accepts any iterator. `map`, `filter`, `take_while`, `zip`, `chain`, `enumerate` and their like return a new iterator, and `fold`, `sum` and `collect` run it.

**A chain runs as one loop.** The iterator defines `fold` itself and passes each item on to the next step, where `next()` would return it in an `Option` and store its position. `sum` and `collect` use `fold`. Rust does the same for many of its iterators.

**Measured** on 29 December 2026 with prototypes, in instructions for each item of 10,000. The chain multiplies, filters and adds numbers.

| Chain | Instructions |
| --- | --- |
| Loop written by hand | 12 |
| `into_fold` | 14 |
| `into_map`, `retain` and `into_fold`, with a `Vec` between the steps | 25 |
| Through `fold`, with closures stored as today | 74 |
| Through `fold`, with static calls | 40 |
| Through `next()`, with closures stored as today | 134 |
| Through `next()`, with static calls | 90 |
| Through `next()`, inlined by hand | 78 |

- **Static calls are not enough.** The steps have to be inlined too. The goal for a chain through `fold` is the cost of `into_fold`.
- **Inlining also removes a hidden copy.** Changing records and collecting them through `fold` took 40,121 instructions for each item, since every `push` copied the `Vec`. Inlined by hand it took 73, of which 34 made the records.
- **A loop that calls `next()` stays slower for now.** Even inlined it uses the heap. Storing records and `Option` inline (`inline-records.md`) is expected to remove most of that, which has not been measured.
- **`by_ref` waits for returned `&mut`.** `fn by_ref(&mut self) -> &mut Self` and `impl[I: Iterator[T], T] Iterator[T] for &mut I` need returning `&mut` and impls on `&mut T` (`O1`), so `by_ref` is added as soon as those land.

What has to be built first is in parts 7 to 9 of step 3 in `ownership.md`. After iterators are built, `into_map`, `into_fold`, `filter_map`, `flat_map` and `zip_with` are measured against them, and a function that is not faster is left out.

### What iterators answer in a `for`

These were open while a function had to make a `Vec` first.

- **The number of an item** is `enumerate`. 52 places keep a counter beside a loop today.
- **Two at once** is `zip`, also where the body does more than make an item. Two of different lengths stop the program, as with `zip_with`.
- **From the end** is `rev`. Today it is a `while` that counts down, or a `reverse` that copies.

## The compiler's own tables

### What makes a flat hash map slow

A flat map is fast while one owner changes it in place, and it is copied whole otherwise. Two things cause that copy, and a table is only a candidate for `Map` when neither applies:

1. **Branching.** The program changes a map and then goes back to the earlier one, as with the names in scope of nested blocks.
2. **Regions.** The table is changed inside a `region` and handed out of it. The region copies everything that was made inside, which for a flat map is the whole table and for a tree only the new nodes. The compiler handles functions one at a time in such regions, so a program-wide table changed there is copied once for each function.

Three groups were moved to `Map` in throwaway copies on 13 December 2026, and the compiler then built itself:

| Tables moved to `Map` | Time | Peak memory |
| --- | --- | --- |
| none | 4.63 s | 555 MiB |
| `check/hash`: `index_of`, `lowlink`, `done`, `by_func`, `type_hashes`, `scc_index` | 4.56 s | 1.19 GiB |
| `ir/unique`: `callers`, `unique_params`, `unique_param_fields`, `borrowed` | 4.69 s | 910 MiB |
| `ir/unbox`: `counts`, `made`, `plans` | 4.57 s | 554 MiB |

The differences in time are within the noise. Moving the rules of `ir/known` had been tried before, and the build then peaked at 2.3 GiB. So these tables stay on a persistent structure, and the way to make them faster is a better persistent structure.

Three more facts decide where its tables go.

- **Names are the keys nearly everywhere,** so they are hashed and compared on every lookup. Numbers for names are in `names.md`.
- **Inference variables do not fit a `Vec`.** `vars` and `holes` in `check/context/solver.qdx` were on `Map` and were copied on nearly every change, so checking a list of 4,000 numbers took 450 MB. They are on `OrderedMap` since 24 December 2026.
- **`obj_cases` and the inner maps of `params`, `fields` and `captures`** in `check/mono/flow/flow.qdx` have whole numbers from 0 up as keys and one owner, so they can be a `Vec`.

## What was left out

- **A persistent hash map** was planned for the compiler's scopes. The shared B-tree has cheap copies too, so it is measured first, and a trie is built only if it is still clearly faster there. Racket had three and says what it found in its source. A Patricia trie was the fastest and took the most memory, and a hash trie took about a third of that memory and was up to twice as slow at some things. Both are candidates.
- **A set of bits** waits for a table that needs one. Chez Scheme has one for a fixed list of names (`enum-set`), which would suit the cases of a union without fields.
- **Fewer types,** as in Go, which has no set, no queue and no ordered map. Its programs write a `map[K]bool` for a set, as ours do today, and a slice for a queue. The first says less than it means and the second is what took 785 MB here.
- **A vec of up to a few items without a heap block** is what `[T; N]` and records side by side are for.

## Order of work

Each step has unit tests, a comparison with a simple model on random operations, and a run of `docs/bench/maps`.

1. **The new functions of `Vec`,** and `pop` and `VecPop` go. `filter_map`, `flat_map` and `zip_with` wait for lazy iterators. The sort of `algorithms.md` waits for step 3 of `O1`.
2. **The new functions of `Map`,** then **`Set` and `OrderedSet`** on top of the maps, and `Map[K, bool]` or `OrderedMap[K, bool]` in `compiler/` and `std/` moves to them.
3. **`VecDeque`.**
4. **`Map` in groups,** with the hash of `algorithms.md`, measured on the compiler's own build too. Its entries stay in one `Vec`, so `O1` changes nothing in how it finds them.
5. **`BinaryHeap`.**
6. **`OrderedMap` as a shared B-tree,** with the functions it lacks, after `Rc[T]` of `O1`. `OrderedSet` gets `without` and its functions in order with it.
7. **The compiler's scope tables** are measured on it, which decides about the hash trie.
