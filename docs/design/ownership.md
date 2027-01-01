# Ownership and memory (`O1`)

Status: approved, 13 December 2026. Rewritten 18 December 2026 around runtime speed, with written ownership modes, first-class `&T` and `&mut T`, written lifetimes, and regions as an allocation strategy instead of a second set of rules. Updated 23 December 2026 with returned `&mut` as a plain address, field-path disjoint borrows, three closure kinds that are static unless written `dyn`, zero-copy slices (`&string`, `&bytes`, `&[T]`, `&mut [T]`), and `linear` types. Gives qdx programs deterministic freeing everywhere without a tracing GC or runtime reference counting. Updated 28 December 2026 so that `&T` means a borrowed `T` for every type, with `&str` for a part of a text, so that every clone is written, and with the checker before records of every size are stored inline.

## Problem

Today qdx reclaims memory in one place. A `region` drops everything made in its block except its value, and replaces the previous round's state in a qualifying tail-recursive loop.

Any value kept outside a `region` stays on the heap for the rest of the run. That works for short-lived tools and for the compiler, where each pass can sit in a `region`. It stops long-lived programs such as servers, editors, caches and databases from reclaiming memory as their state changes.

A tracing GC would break "nothing needs to find a register" in `docs/content/internals/reasons.md` and add pauses. Pervasive reference counting would add a header to every compact record and union (`S2`, `7a043ff`, `98abae1`) and atomic operations under `P11`.

## Goal and principles

Runtime speed is the goal. Where a choice trades the speed of the program against the effort of writing it or the time to compile it, speed wins.

- **What a program means is checked one directory at a time.** Whether a call moves, borrows or is refused follows from the `pub` signatures of other directories and never from their bodies. The one body that counts is a `const fn`'s, which its signature makes part of its interface. Whole-program analysis may only make a program faster.
- **Whole-program passes start from summaries.** Each function's summary is small, a pass reads summaries instead of walking every body again for each caller, and a change stops spreading where a summary stays the same. A more precise and more costly analysis is allowed when it measurably speeds up the program.
- **Explicit code.** A mistake is an error that the compiler explains, never a silent slowdown. The language is written by agents as well as people.
- **Complete from the start.** The rules for memory are hard to change once `std` is written on them, so they are settled before it is.
- **Strict first.** Where a rule is in doubt the stricter one is taken. Allowing more later breaks no program, and forbidding something later does.
- **While a value is changing, only one can see it.** There is no `Cell` and no `RefCell`, and graphs use indexes into a `Vec`.
- **A region never changes what a program computes.** Removing one changes only its speed and peak memory, as `docs/content/reference/language/regions.md` says today.
- **No hidden heap use.** A value of a fixed size is not on the heap, whatever its size. What can vary in size is, which means `string`, `bytes`, `Vec` and `Map`. `box`, `rc` and `arc` are on the heap because the writer asked. Text written in the source is part of the program and needs no heap.
- **No GC, no per-object headers, no hidden copies.** Every value is freed deterministically, layouts stay header-free, and a clone is always written. If the program clones when it runs, `.clone()` stands in its source.

## Values

A value is copied, owned, or linear.

- **Copied values** are copied implicitly, like integers today. Integers, floats, SIMD vectors, `bool`, `char` and fieldless union cases are copied. A record, union or tuple is copied when it has an `impl copy`, and the checker refuses that `impl` for a type that holds heap memory. Adding a field never changes whether a type is copied, because only the `impl` decides.
- **Owned values** have exactly one owner and are dropped automatically when not moved. `bytes`, `string`, `Vec[T]`, `Map[K, V]` and every type without an `impl copy` or `linear` are owned.
- **Linear values** have exactly one owner and **cannot be dropped implicitly**. A type declared `linear` (`linear record`, `linear union`) has neither `impl copy` nor `impl drop`; every path through a function — including `if`/`match` arms, `region` exits and `?` early returns — must consume it explicitly (for example `tx.commit()`, `tx.rollback()`, or `file.close()?`), return it, or take it apart inside its own directory. A record or union holding a `linear` field must itself be declared `linear`, so adding one never silently changes a type's contract. Generic parameters default to droppable types, so ordinary generic code needs no annotation; a generic function or container that accepts linear types writes `linear T` (such as `Option[linear T]` and `Result[linear T, linear E]`), and the checker verifies that its body never silently drops `T`. A droppable type can always be passed for `linear T`. Giving a place a new value while it holds an unfinished linear value is refused, and so is a closure that takes one with `move`, since the value would be lost if the closure were never called. It is passed to a function as a parameter instead. Linear types guarantee no silent discard on normal and `?` paths, not on fatal runtime stops (`panic`, out-of-bounds).

### Representation

Today every record and every union case with fields is a heap block, and making one allocates. Under ownership a value has one owner and is read through borrows, so nothing needs a small value to have an address.

- **Inline values.** A record, tuple or union value of any size is its words, kept in registers or on the stack and moved by copying them, with no allocation. The compiler never puts one on the heap by itself. Moving a large one copies all its words, and a writer who wants to avoid that writes `box`.
- **Recursive fields.** A field whose type contains the type itself, such as a list's tail or a tree's children, is written `Box[T]`. Without it the type is refused, and the error shows where to put the `box`.
- **Unions.** A union value is its case number and the words of its largest case. A union whose one case holds a single address and whose other cases have no fields is one word, with each fieldless case a small number no address can be, so `Option[Box[T]]` costs what a pointer costs. The rule for one address is built, for a union that is a word already.
- **Items.** A `Vec` and a record field hold inline values themselves, side by side, which settles records inside a `Vec`.

### `Box[T]`

`Box[T]` is an owned heap value of any type, held as one word.

```qdx
union Tree { Leaf(), Node(left: Box[Tree], right: Box[Tree]) }

fn size(self: &tree) -> i64 {
  match self {
    Leaf() => 1,
    Node(left, right) => left.size() + right.size()
  }
}

let t = Node(left: box(Leaf()), right: box(Leaf()));
```

- **Making one** is written `box(x)`, because it allocates.
- **Reading one** needs no mark, because it allocates nothing. Fields, methods and `match` reach through it, and it is accepted where a `T` is asked for.

Built on 27 December 2026, ahead of inline values. Every record is still behind a pointer, so a box is that same pointer. `without_wrappers` in `compiler/check/checked` takes boxes out of the finished program with every other record of one field, and inline values will give them a block of their own there. A type that contains itself is refused without a `Box` once values are inline.

## Modes

Every parameter and result says how it holds its value, in Rust's spelling.

| Written | Meaning | Machine |
| --- | --- | --- |
| `x: T` | Consumes the value. The caller's binding is moved and cannot be used again. | The value's words |
| `x: &T` | Borrows the value to read it. The caller keeps it. | The words of a small value, the address of a large one |
| `x: &mut T` | Borrows the value to change it. The caller sees the changed value when the call returns. | The address of its place |

The mode is written on every parameter, `pub` or private, and on function types, so `fn(S, T) -> S` consumes `S` and `fn(&mut S, &T)` changes `S` in place. The compiler infers no mode.

```qdx
pub fn len[T](self: &Vec[T]) -> i64
pub fn push[T](self: &mut Vec[T], item: T)
pub fn value_of['a, K: Equal + Hash, V](self: &'a Map[K, V], key: &K) -> Option[&'a V]
pub fn get_mut['a, K: Equal + Hash, V](self: &'a mut Map[K, V], key: &K) -> Option[&'a mut V]
pub fn update[K: Equal + Hash, V, F: once fn(&mut V)](self: &mut Map[K, V], key: &K, change: F)
```

### `&T`

A borrow can be passed, returned and held in a record field. Nothing can change a value while it is borrowed, so any number of `&T` to one value can exist at once. A `&T` is itself a copied value.

The functions of `Equal` and `Order` take `&self` and `&R`. Otherwise `a == b` would consume both sides.

### `&mut T`

`&mut T` keeps value semantics. A call `v.push(x)` with `push(self: &mut Vec[T], item: T)` means exactly what `v = v.pushed(x)` means today, and no other name can see the change while it happens.

- While a `&mut` to a place is alive, nothing else may read or change that place. The checker tracks borrows by **place path** (`s`, `s.a`, `s.a.b`) across statements, as Rust's non-lexical borrow checker does, so `f(&mut v, &v)` and reading `v` while a `&mut` returned from `v.get_mut(k)` is still used are refused, while disjoint fields such as `f(&mut s.a, &mut s.b)` or holding `&mut s.a` while reading `s.b` are allowed. Method signatures still check one directory at a time and never expose private fields of `opaque` types.
- A `&mut` can be passed and returned, with its lifetime written as for `&T`, whether it reaches through a `Vec` item, a heap record or union, an inline record or union, a `match` case, or a parameter itself. Whether the place lives on the heap or in registers stays invisible to the writer. A function whose result contains `&mut` can be called directly or through a trait, and is not a function value (as for `const` parameters).
- Passing a `&mut` on to another call lends it for that call, and returning it moves it.
- The `T` behind a `&mut` is invariant, so the lifetimes inside it cannot be shortened. Otherwise a callee could put a short borrow where the caller expects a long one.
- A `&mut` cannot be held in a record field. A field that could change another binding would end value semantics, and holding one gains no speed over passing it.

### Closures

A closure has one of three kinds, by what a call does to the values it captured.

| Kind | A call | Rust's name |
| --- | --- | --- |
| `fn(A) -> B` | Reads them | `Fn` |
| `mut fn(A) -> B` | Changes them | `FnMut` |
| `once fn(A) -> B` | Consumes them, so it can be called once | `FnOnce` |

A `fn` is accepted where a `mut fn` is wanted, and both are accepted where a `once fn` is wanted.

**Static** is the ordinary form. The kind is a constraint on a type parameter, as `T: Show` is. Each closure gets its own copy of the function it is passed to, so its calls can be inlined.

```qdx
pub fn fold[T, S, F: fn(S, &T) -> S](self: &Vec[T], start: S, step: F) -> S
```

**Dynamic** is written `dyn`. One copy of the function serves every closure, and a call goes through a code address.

```text
&dyn fn(A) -> B
&mut dyn mut fn(A) -> B
Box[dyn fn(A) -> B]
Box[dyn mut fn(A) -> B]
Box[dyn once fn(A) -> B]
Rc[dyn fn(A) -> B]
Arc[dyn fn(A) -> B]
```

- `&dyn fn` and `&mut dyn mut fn` can point at a closure on the stack, so they need no allocation.
- There is no `&dyn mut fn`, because the call changes the captures, and no `&dyn once fn`, because a call consumes the closure and a borrowed value cannot be consumed.
- A plain `fn(A) -> B` is not the type of a parameter, field or result, so the source always shows whether a call is static or dynamic. The two records that store one today, the test record in `std/test/run` and `IrPass` in `compiler/ir`, take `Box[dyn fn(...)]`.

**Captures.** Without `move` a closure only borrows what it uses, as `&T`, or as `&mut` for a place its body changes. It borrows only the fields it uses and not the whole record. With `move`, as in `move |x| ...`, it takes what it captures. Copied values are copied either way.

- A body that consumes a captured value is refused without `move`, so `|| tx.commit()` is written `move || tx.commit()`. Rust takes the value there without a mark.
- A closure that would outlive what it borrows is refused, and the error suggests `move`.

A `&mut` place that a closure captures is exclusive while the closure is alive, like any other `&mut`. So `m.update(k, |v| { v.score = v.score + 1; total = total + v.score; })` works, and capturing `m` inside the same closure is refused.

**Rules for closure values.**

- **Naming one.** `let f: fn(i64) -> i64 = |x| x + 1;` stays. The type gives the closure's signature, and `f` keeps the closure's own type. Two closures therefore have two types, and a place that can hold either is a `dyn fn`.
- **No captures, no allocation.** `Box[dyn fn]` of a function or closure that captures nothing points at its code, as function values do today.
- **Lifetimes.** A dynamic closure that holds a borrow names it, as in `Box[dyn fn(A) -> B + 'a]`.
- **Holding a `&mut`.** Such a closure can be passed and returned, and cannot be stored in a field, since a field never holds a `&mut`. A closure that owns the state it changes can be stored anywhere.
- **Traits.** A `box`, `rc` or `arc` of a `dyn fn` that owns what it captures keeps the traits function types have today, so it can be compared, ordered, hashed, shown, reported, encoded and decoded, and so can a record that holds one. No other closure has them, which covers static closures, `mut fn`, `once fn` and a `dyn fn` that holds a borrow. The error for a borrow suggests `move`.

### Borrowed slices (`&str`, `&[T]`, `&mut [T]`)

Parts of a text or a `Vec` are borrowed without copying.

- **`&T` always means a borrowed `T`,** for every type. So `&string` is a whole `string` and `&bytes` a whole `bytes`, each with the zero byte after its end that a path given to the OS needs. A part of one has a type of its own, as `&[T]` is for `Vec[T]`.
- **`&'a str`** is a borrowed part of a text, two words `(ptr, len)`, pointing into static data or the buffer of a `string`. A `&string` and a text written in the source are accepted where a `&str` is asked for. `text.slice(start, end)` gives a `&str` with no allocation and checks the UTF-8 boundaries. Every reader in `std` (`parse`, `hash`, `json`) takes `&str`, so it works on whole texts and on parts. `.to_string()` makes a `string` of one.
- **`str` and `[T]` are written only behind a `&`.** Alone they are the letters or the items themselves, which have no size the compiler knows, so no name, field or type parameter could hold one.
- **A full `str` can be added later** without changing a program, when something needs `Box[str]` or `Rc[str]`, a text that never grows in two words. A type parameter keeps asking for a known size, and one that does not says so in the positive form, as `T: SizeOfVal`. Rust writes `?Sized`, which takes away a rule nobody sees, and [an RFC](https://github.com/rust-lang/rfcs/pull/3729) that is still open would replace it with the same positive form. A separate type of the library for such texts is not planned.
- **Open.** What a part of `bytes` is written as, where `&[u8]` is the candidate. How a `Map[string, V]` is asked for a `&str`, since its key is borrowed as `&string`. Rust has the trait `Borrow` for this.
- **`&'a [T]` and `&'a mut [T]`** are two-word borrowed slices `(ptr, len)` of contiguous elements in a `Vec[T]`. `&'a Vec[T]` borrows as `&'a [T]` and `&'a mut Vec[T]` as `&'a mut [T]`, with `slice(start, end)` for sub-ranges and `split_at_mut(mid)` returning `(&'a mut [T], &'a mut [T])` so two disjoint parts of one `Vec` can be mutated side by side. `&'a [T]` is `copy` (two words); `&'a mut [T]` follows the exclusivity rules of `&mut`.

`&mut` parameters and field assignment (`p.x = v`, `p.a.b = v`) on any `let mut`, `ambient mut` or `&mut` parameter are built, as `docs/content/reference/language/functions.md` and `docs/content/reference/language/records.md` describe. What remains for `O1` is returning a `&mut`, its lifetimes and exclusivity across statements.

## Lifetimes

A borrow in a function's result or in a record field always names its lifetime, and so does every parameter it can come from. This holds in every function, `pub` or private, and there is no elision.

```qdx
pub fn longer['a](a: &'a str, b: &'a str) -> &'a str
record View['a] { text: &'a bytes }
fn count(self: &view) -> i64
```

A parameter whose borrow no result or field takes writes no lifetime, as `count` and `len` show. A lifetime that is missing, or written where nothing uses it, is refused, and the error shows the signature as it should be. A block or a `region` never names a lifetime.

## Moves and `.clone()`

**Every clone is written.** The compiler never clones by itself, in any program and at any level of optimising. Where a value would have to be cloned and no `.clone()` stands there, the program is refused. The error names the value, says what else still uses it, and suggests a borrow or `.clone()`.

- **Changing a value never clones it.** `v.push(x)` changes `v` in place or is refused. Today it copies the whole `Vec` when the compiler cannot prove that nothing else uses it, and nothing tells the writer.
- **No pass adds a clone.** A pass of `compiler/ir` may take one out when nothing can tell, and may never put one in. The fuzzer checks this after every pass, as it checks names today.
- **Generic code says so too.** A function that clones a `T` asks for `T: Clone`, so the caller sees it in the signature.
- **Each one can be found.** `--profile` lists every `.clone()` that ran, with its place, how often it ran and its bytes.
- **What is not a clone.** Moving a value moves its words and leaves one owner. A `Vec` that grows moves its items to a larger buffer. A number is copied, and so is a type with an `impl copy`, which is written once at the type and is refused for a type that holds heap memory.

- Passing an owned value to a `T` parameter, or placing it in a record, union or returned value, moves it. Using it after the move is refused, and the error names the move and suggests `.clone()`.
- `let q = p` moves `p` as well, with or without `mut`. `let q = &p` borrows it, and `q` is a `&T`. A part of a borrowed value is taken with `&d.name` or `d.name.clone()`, and `let n = d.name` is refused there.
- **A call that gives back a `&'a T` stands for the value itself,** as a field does, for every function and not only for `at`. `let s = v.at(0)` copies a number. For any other type it is refused, and `&names.at(0)` or `names.at(0).clone()` says which is meant. Mojo reads its `ref` results this way, and Rust reads only `v[0]` so. It holds for a whole result, so the borrow in an `Option[&'a V]` stays one, and a number is taken out of it with `.copied()`.
- `match p` moves the parts its names take, and `match &p` borrows them. A match on a value that is borrowed already gives borrowed parts.
- `.clone()` always clones, inside and outside regions. Turning a `&T` into an owned `T` takes `.clone()`.
- A copied value is never moved, and `.clone()` on it is refused as having no effect.

```qdx
let a = make_box(v.clone());
let b = make_box(v);
```

## Drop

An owned value that is not moved is dropped after its last use, using the liveness of `compiler/ir/unique`. Freeing at the last use returns memory early and reuses cache lines that are still warm.

A type with an `impl drop`, such as a file or a lock, is dropped at the end of its scope instead, so a lock is never released before the block that holds it ends.

Nothing is dropped when `main` returns. The OS takes back all memory at once, so a large structure alive at the end costs nothing to tear down. A type with an `impl drop` is still dropped there, since a file may have bytes to flush, and a `linear` value still cannot be left unconsumed.

## Regions

A region is a way to allocate and free, not a second set of rules. Ownership is the same inside and outside it.

- **Placement.** An allocation inside a region uses the bump heap only when the compiler proves it dies inside the region, which means it reaches neither the region's value, nor a value from outside, nor anything placed in owner memory. Every other allocation uses owner memory, including any the analysis cannot decide. A value in owner memory never holds bump memory, so no value mixes the two heaps.
- **Freeing.** Drops of bump memory are left out, and the region frees all of it in one reset when it ends. Drops of owner memory inside a region happen as anywhere else.
- **No copy-out.** The region's value is already in owner memory when the block ends, so nothing is moved.
- **Borrows.** A region may borrow anything from outside it. A borrow of a value made inside it cannot leave the block.
- **Values from outside.** A region may consume or change a value made outside it. In `region { Step(&mut state) }`, `push` on `state` updates its owner buffer in place, and a buffer it outgrows is freed when it is replaced.
- **Loops.** A tail-recursive loop whose round runs in a region frees each round's garbage in one reset, as today.

Where each allocation goes is decided at compile time. A function gets one variant per placement of what it allocates, as `compiler/ir/unique/variants.qdx` makes `$own` copies today, so a callee such as `push` allocates where its receiver lives. These variants replace the `$reg` variants of the earlier design, and no drop checks anything at run time. A function has at most a fixed number of them, set by the measurements of step 7, and a call past it uses owner memory.

`--profile` reports, for each region, the allocations that fell back to owner memory, so a region that does less than its writer expects shows it.

## Lowering

The stack never moves (`stack.md`), so a value on it can be passed by its address.

- A `&T` to a small value passes its words, and a `&T` to a large one passes its address, on the stack or on the heap. Nothing can change the value while the borrow is alive, so both mean the same and only speed differs. The size of the type alone decides, so every function has one form. Where the border lies is measured in step 4. Reading a record of 20 fields took 1.83 ns a call by words and 1.36 ns by address, with no difference up to 8 fields (`stack.md`).
- A block that a borrow points into is kept whole for as long as the borrow is alive.
- A `&mut T` passes the address of its place, whether the place is on the heap or on the stack. A value whose `&mut` is taken is kept on the stack for as long as the borrow is alive, unless the call is inlined and it can stay in registers.
- A returned `&mut T` is that same kind of address, so `Option[&mut V]` is one word and a function that returns one is compiled once. It cannot borrow a local of the function that returns it, so the place is still there when the caller uses it.

## In-place updates in `std`

Without held `&mut`, the standard library carries the updates that would otherwise need a lookup, a change and an insert. `update` and `get_mut` on `Map` hash once and change the entry in place, and the closure of `update` is always inlined. `Vec`, `List` and the other collections get the same pair where an entry can be changed.

## Runtime allocator

- **Bump heap.** Unchanged (`compiler/runtime/regions`).
- **Small blocks.** Size-class freelists. Every size is known at compile time from `compiler/check/checked/layout.qdx`, so an allocation pops the freelist of its class and a free pushes it, inline at the call site, with no call into the runtime and no size header.
- **Large buffers.** `Vec`, `bytes` and hash tables take whole pages, from `mmap` on Linux and `NtAllocateVirtualMemory` on Windows. A buffer that grows is moved with `mremap` on Linux, which remaps its pages and copies no byte. On Windows a large buffer reserves address space ahead and commits pages as it grows. Freed large blocks go into a cache, so the next large allocation takes no system call and no page fault, and the cache returns memory to the OS only above `large_cache_bytes`, set by the measurements of step 9.
- **Threads.** Each thread has its own freelists, so `P11` workers never share them. The heads sit in the block `r13` points at, which each worker gets its own of, so an allocation reaches its list with one load and no thread-local lookup. A block freed by a thread other than the one that made it, such as one returned from a `join` branch, goes onto a remote list of the thread that made it, with one atomic operation, and that thread takes the list back when its own freelist runs empty. A free on the thread that made the block takes no atomic operation.
- **No per-object refcount word.** Record and union layouts stay those of compact storage (`7a043ff`, `98abae1`).

## Plain verb names

With `&mut self`, a method that changes a value is called for its effect and returns nothing, so past participles say nothing a reader needs. `std/` moves to plain verbs (`push`, `truncate`, `reverse`, `sort`, `sort_by`, `join`, `filter`, `fold`, `map`, `map_err`, `clone`). Renaming `mapped` to `map` also means `self`-function families must be kept apart from type names in the checker's symbol table, so `xs.map(f)` does not collide with the type `Map[K, V]`.

## Interaction with existing features

- **`compiler/ir/unique`.** A `&mut` and a consumed value are unique by construction, so updates through them run in place without the analysis. The analysis still serves code it can prove more about, and its liveness places every drop.
- **`P11` parallelism.** Values are immutable and carry no count, so workers read the same value through `&T` with no atomic operation.
- **Shared ownership.** `Rc[T]` (not atomic) and `Arc[T]` (atomic) are opt-in, with an $O(1)$ `.clone()` and a drop when the count reaches zero. Values are immutable, so no cycle can form and neither needs a `Weak` type. Cyclic graphs use indexes into a `Vec`. Persistent structures (`S4`) share their nodes through `Rc[T]`.
- **Tasks.** `mutex`, `atomic` and `channel` are not part of `O1`. They belong to the design of tasks (`tasks.md`), which relies on `linear` handles so that a task can borrow.
- **Incremental checking (`I1`).** A `pub fn`'s modes and lifetimes are part of its signature, so they are in its interface hash with no summary of their own.
- **Records inside a `Vec`.** Inline values are stored in a `Vec` themselves, and reading a whole item loads its words, so taking a whole record out builds no block. Large records are stored the same way.
- **Unboxing in `compiler/ir`.** Inline values need no unboxing, so the passes keep their work for values in a `box`.

## Later, owned regions and task regions (`O2`)

Regions can do more than a library arena can, because the compiler keeps types unchanged, drops only what needs dropping, and places values by their lifetime. Two uses wait for their own design after `O1`.

- **Owned regions.** A region becomes a value that can outlive a block, such as a frame or request arena. Values are built inside it as ordinary owned values, what is kept comes back as a borrow with the region's lifetime, and dropping the region frees everything in one reset.
- **Task regions.** Each `P11` fork-join task gets its own bump heap, and the results move up at the join. Values are immutable, so tasks read each other's data without `arc`.

A region in `O1` is an owned region tied to a scope, so `O2` extends it and changes no program.

Automatic regions (`P15`, `performance.md`) come right after `O1` as well. They use its placement analysis to add a region wherever an allocation provably dies, with no region written, so they change only speed.

## Expected speed

These are expectations from the benchmarks of 15 December 2026, not measurements.

| Program | Against C today | Expected effect |
| --- | --- | --- |
| `nbody` | 5.6x slower | Large gain from inline records |
| `strings` | 7.3x slower | Much less memory, and faster once `std` appends in place |
| `map` | 2.4x slower | Good gain from slots side by side |
| `sha256` | 4.2x slower | Some gain, part of it is a library fix |
| `fib`, `floats` | about 3x slower | Almost none, this is call cost and code generation |

Most of the gain needs `std` rewritten on the new rules, so `nbody`, `strings` and `map` are measured before and after step 4.

## The audit

Counted on 25 December 2026 by a program that read every checked function `compiler/` reaches, with the parts of `std` it uses, and played the rules above on it. For each parameter it chose to borrow or to consume, whichever needs fewer copies. Samples were checked by hand. The copies are an estimate for the code as it is written today, before anything is rewritten for ownership.

| | `compiler/` | `std/` |
| --- | --- | --- |
| Functions | 7,097 | 880 |
| Parameters that hold more than numbers, only read | 8,659 | 632 |
| The same, consumed | 4,736 | 196 |
| Functions whose result is borrowed from a parameter | 342 | 38 |

- **Borrowing is the ordinary case.** Two of three such parameters become `&T`, and 380 functions need a lifetime.
- **About 3,500 copies would have to be written,** in about 2,500 places. 23% are of program trees such as `Ty` and `Expr`, 20% of lists, 14% of names, 10% of `Pos`, 7% of tables and 5% of state passed along, such as `Context` and `Solver`.
- **Box.** 52 types contained themselves, through 193 fields. Most are the parts of a syntax tree, whose nodes are all a record of a place and a kind, as in `record Expr { at: Pos, kind: Box[ExprKind] }`. One `Box` around the kind ends every circle through that record, so the five node records (`Expr` of the source and of the checked program, `PExpr`, `Pattern` and `Value`) needed five boxes. `Ty`, `Itype`, `Code`, `WrittenFloat` and `ReadyHeap` have ten more. `Solver` held itself through a list of deferred work, which is a `Vec` now. `OrderedMap` has one around its node. The tail of `List` is left. A node is then one block, and a child is its place and one word. What this costs next to a `Box` around each child is measured with inline values.
- **Copy and change.** `let mut updated = self` and its like stand about 600 times. Most of them become a plain assignment through `&mut self`.

### Sizes

A record holds its fields inline, so its size is the sum of theirs. The table counts words, with a `string`, a `Vec` and a list stored as one block at 3.

| Declared types | Linked lists | Lists as one block |
| --- | --- | --- |
| Up to 8 words | 234 | 281 |
| 9 to 32 words | 256 | 248 |
| More than 32 words | 232 | 193 |
| `Solver` | 574 | 298 |
| `Expr` of the checked tree | 36 | 41 |

- **A linked list is the wrong shape for inline values.** `Cons(head: T, tail: Box[List[T]])` holds its first item inside every record that has such a list, so a field that is one word today becomes as large as the item.
- **An `OrderedMap` had the same fault.** Its first node would be stored inside every record that has a map. It is `OmLeaf()` or `OmNode(node: Box[...])` now, one word by the rule for unions of one address, which left the speed and memory of the compiler as they were.
- **`Solver` needs no `Box`.** Counted again on 28 December 2026 with a `Vec` and a `string` at 3 words, it took 389 words. Its four lists are `Vec`s now, which leaves 78, and 29 once a map is one word.
- **`Copies` and `Running` have one `Box` each,** around the part that never changes once it is made (`LastRound` and `Finishing`). `Copies` goes from 677 words to 343, and to 144 once a map is one word. `Running` goes from 218 to 136, and to 127.
- **A `Vec` in state that is shared is copied whole by a `push`.** A `List` is not, so `Copies` keeps one, `fresh`, until it is changed through `&mut`. The `Vec` cost 7.5 MB there.
- **State of the checker** (`Context`, `Running` and `Copies`) is passed and returned whole and is hundreds of words, so it has to be changed through `&mut`.
- **`Pos`** is copied more than any other small type, because it holds the name of its file as text. Since 1 January 2027 it is one copied word with a number for the file (`inline-records.md`).

## Order of work

Steps 1 and 2 are built, and part of step 4. The checker comes before the rest of it. Storing larger records inline showed why, since each change to a pass could make the compiler copy a `Vec` or a `Map` again without a word, and each such place had to be found by its memory.

1. **Plain verb names.** Rename the past-participle functions in `std/` (`pushed` to `push`, `truncated` to `truncate`, `reversed` to `reverse`, `sorted` to `sort`, `sorted_by` to `sort_by`, `joined` to `join`, `filtered` to `filter`, `folded` to `fold`, `mapped` to `map`, `mapped_err` to `map_err`), keep `self`-function families apart from type names in the symbol table, and update callers and docs.
2. **Audit `compiler/` and `std/`.** The section above holds the result.
3. **Checker.** A `for` borrows what it goes through and gives a borrowed item, and a value given away in a loop is refused with the round that gave it away. `&[T]` and its pattern `[first, ..rest]` are built before this step (`roadmap.md`) and get lifetimes here. Check written modes and lifetimes, place-path disjoint borrows, moves with `.clone()` suggestions, `&mut` exclusivity across statements, the three closure kinds, static first and then `dyn`, borrowed slices (`&str`, `&[T]`, `&mut [T]`), `linear` types (and `[linear T]`), and `impl copy` and `impl drop`. The algorithm is that of Rust's RFC 2094. A function body has no loops, so one backward pass finds each last use, which `while` would end.
   It is built in parts, and each is useful alone.
   1. `&T` for a parameter of every type, and `&x` for what is passed to it. It only says that the function reads the value. Built on 28 December 2026, as a record of one field in `std/borrow` that is taken out of the finished program like `Box`. A `&T` is still accepted where a `T` is wanted, also inside another type as in `Option[&T]`, and a field of a `let mut` that holds a borrow can still be assigned, both until the check of moves.
   2. `.clone()` and the trait `Clone`. Built on 28 December 2026 in `std/clone`. `--profile` lists clones since 29 December 2026.
   3. Lifetimes for results, so that `at` and `value_of` can give back a part of what they read. Built on 28 December 2026, with the parameters a result borrows from kept in its signature. That a borrow outlives nothing it reads is part of the check of moves, and `&[T]` in a result needs no name until `std/` and `compiler/` write one. They come before `std/` is converted, because without them each such function would have to clone what it gives back, or be converted twice.
   4. The check of moves. It is turned on one directory at a time, and a directory that has it on can no longer clone in silence. Built on 28 December 2026 in `compiler/check/moves`, and on for all of `std/` since 29 December but `std/borrow`, whose `read_borrow` is what gives the value behind a borrow. The functions of `std/math` borrow their records of numbers, which are not copied.
   5. `Copy`. Built on 29 December 2026 in `std/clone` as a trait without functions, so a type gets it with `#[derive(Copy)]` or an `impl`. The `impl` is refused when a field is not copied (`compiler/check/traits`). A union without fields is copied without it.
   6. `std/` and then `compiler/`, directory by directory. On 28 December 2026 about 550 parameters of `std/` that are only read were written `&T`, by a program that asked the check which ones they are. Its lookups, which are `at`, `get`, `last`, `first_where` and `value_of`, give back a borrow. The traits that only read, which are `Equal`, `Order`, `Hash`, `Show`, `Display`, `Report`, `Encode`, `Clone` and `ToJson`, take `&self`. The functions given to `map`, `filter`, `fold` and the others of `Vec` and slices take their items as `&T`.
      `filter` and `entries` give back borrows of the items, and `retain`, `into_map`, `into_fold` and `into_entries` take the collection and move them. A method that only reads its items through a borrow also reads through the borrows the items are, so `words.filter(f).join(" ")` works. `Vec.slice`, `to_vec` of a slice and `vec_repeat` still copy items without a word. They ask for `T: Clone` once the types of `compiler/` have it. `std/` is converted since 29 December 2026, where files, paths, commands and `decode` read what they are given through borrows and `Option.as_ref` lends what is inside an `Option`. The 4,902 parameters of `compiler/` that are only read are written `&T` since the same day. The check is on for the 52 of its 118 directories that `compiler/check/moves` names. The rest follow in part 11, so that they are written with lazy iterators once and not converted twice.
      **Measured** on 29 December 2026, with a clone written at every place the check refused, which is the most it can cost. The compiler builds itself in 10.9 s and 871 MB. Cloning names and positions everywhere took 12.1 s and 1,012 MB, and types 12.0 s and 1,023 MB. Cloning the trees, which are `Expr`, `Term`, `Func` and their like, was stopped after 45 s at 2,620 MB. So trees have to be moved from pass to pass, and `compiler/lex` waits for a small `Pos`, since it would clone the name of the file for every token.
   7. Static closures of the three kinds, as [above](#closures). A closure in the field of a record is static too. `F: fn(A) -> B` is built on 29 December 2026 (`f1cdcd0e`). The plain `fn(A) -> B` stays accepted until `std/` and `compiler/` are converted, and the compiler is reseeded before `std/` uses the new form.
   8. Small closures and the steps of an iterator are inlined where they are called. **Measured** on 29 December 2026 after part 7: because each static closure and iterator step gets its own monomorphized type and a single call site, the existing `inline_single_calls` pass already inlines 2-step and 4-step push chains to the same instruction count as a hand-written `for` loop (21.0 and 23.0 insns/op, 0 extra calls, 0 B heap) and removes the silent `Vec` copy on `collect`. No extra inliner heuristic is needed before iterators; multi-caller branching helpers stay in `P10k` (`performance.md`).
   9. What an iterator is written with. Built on 29 December 2026: a record and an `impl` can declare lifetimes for fields that hold borrows, a function that takes `&mut self` can be called on a field as in `self.from.next()`, and an `impl` can have type parameters fixed by its constraints, as `T` and `U` in `I: Iterator[T], F: fn(T) -> U`.
   10. **Lazy iterators,** as `collections.md` describes them. They are the first target, and parts 7 to 9 come before them because they need them.
   11. Iterators take the place of eager chains in `std/` and in the directories that are checked. Then the check is turned on for the 66 directories of `compiler/` that are left. `compiler/lex` comes last, with the small `Pos` of `inline-records.md`.
   12. The check of moves is turned on for user programs.
   13. The passes use what is written. An owned value and a `&mut` are changed in place without a proof, and the copy that `push` falls back to today is removed. This needs parts 11 and 12, since a function can rely on owning its argument only when every caller is checked. Iterators do not wait for it.
   14. `dyn` closures, and then the rest of this step.
4. **Representation.** In the steps of `inline-records.md`. After `Vec` has taken the place of the linked list (`library.md`), make records, tuples and unions of every size inline, write `Box[T]`, which is built, in the recursive types of `compiler/` and `std/`, give `Option[Box[T]]` and its kind one word, and store inline items side by side in `Vec`, measured with `qdx bench` and the compiler's own build.
5. **Allocator runtime.** Add size-class freelists with an inline fast path, per-thread lists with remote frees, and the page path for large buffers with `mremap` and a cache on Linux and reserved ranges on Windows, with tests that show no memory growth in a long-running loop.
6. **Drop and lowering.** Emit drops at the last use, and at the end of the scope for `impl drop`, in `compiler/ir`, lower `&mut` parameters and returned `&mut` as addresses, lower closures and two-word slices, free `Vec` and `map` buffers when they are replaced, and leave out every drop but `impl drop` when `main` returns.
7. **Region placement.** Place each allocation in a region by escape, make the placement variants, remove copy-out, and report fallbacks in `--profile`.
8. **In-place updates in `std`.** Add `update` and `get_mut` to the collections.
9. **Shared ownership.** Add `Rc[T]` and `Arc[T]`.
10. **Reseed and measure.** Check that `build/qdx2 == build/qdx3`, compare the compiler building itself and a long-running allocation test with `command time compare`, and set `large_cache_bytes`.
