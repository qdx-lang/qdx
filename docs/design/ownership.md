# Ownership and memory (`O1`)

Status: approved, 13 December 2026. Rewritten 18 December 2026 around runtime speed, with written ownership modes, first-class `&T` and `&mut T`, written lifetimes, and regions as an allocation strategy instead of a second set of rules. Updated 23 December 2026 to allow returning `&mut` from any place through yield projection. Gives qdx programs deterministic freeing everywhere without a tracing GC or runtime reference counting.

## Problem

Today qdx reclaims memory in one place. A `region` drops everything made in its block except its value, and replaces the previous round's state in a qualifying tail-recursive loop.

Any value kept outside a `region` stays on the heap for the rest of the run. That works for short-lived tools and for the compiler, where each pass can sit in a `region`. It stops long-lived programs such as servers, editors, caches and databases from reclaiming memory as their state changes.

A tracing GC would break "nothing needs to find a register" in `docs/content/internals/reasons.md` and add pauses. Pervasive reference counting would add a header to every compact record and union (`S2`, `7a043ff`, `98abae1`) and atomic operations under `P11`.

## Goal and principles

Runtime speed is the goal. Where a choice trades the speed of the program against the effort of writing it or the time to compile it, speed wins.

- **What a program means is checked one directory at a time.** Whether a call moves, borrows or is refused follows from the `pub` signatures of other directories and never from their bodies. The one body that counts is a `const fn`'s, which its signature makes part of its interface (`const-fn.md`). Whole-program analysis may only make a program faster.
- **Whole-program passes start from summaries.** Each function's summary is small, a pass reads summaries instead of walking every body again for each caller, and a change stops spreading where a summary stays the same. A more precise and more costly analysis is allowed when it measurably speeds up the program.
- **A region never changes what a program computes.** Removing one changes only its speed and peak memory, as `docs/content/language/regions.md` says today.
- **No GC, no per-object headers, no hidden copies.** Every value is freed deterministically, layouts stay header-free, and a copy that allocates is always written.

## Values

A value is either copied or owned.

- **Copied values** are copied implicitly, like integers today. Integers, floats, `bool`, `char` and fieldless union cases are copied. A record, union or tuple is copied when it has an `impl copy`, and the checker refuses that `impl` for a type that holds heap memory or is too large to be inline. Adding a field never changes whether a type is copied, because only the `impl` decides, and a field that makes it too large is refused at the `impl`.
- **Owned values** have exactly one owner. `bytes`, `string`, `vec[T]`, `map[K, V]` and every type without an `impl copy` are owned.

### Representation

Today every record and every union case with fields is a heap block, and making one allocates. Under ownership a value has one owner and is read through borrows, so nothing needs a small value to have an address.

- **Inline values.** A record, tuple or union value of at most `inline_value_words` words is its words, kept in registers or frame slots and moved by copying them, with no allocation and no drop. A larger one is a heap block. The compiler chooses, the writer never sees it, and what a program computes does not change. The number is set by the audit in step 2, bounded by how many words a call passes and returns in registers.
- **Recursive fields.** A field whose type contains the type itself, such as a list's tail or a tree's children, is always a heap block.
- **Unions.** A union value is its case number and the words of its largest case. A union whose one case holds a single address and whose other cases have no fields is one word, with each fieldless case a small number no address can be, so `option[&V]` costs what a pointer costs.
- **Items.** A `vec` and a record field hold inline values themselves, side by side, which settles most of `S3`.

## Modes

Every parameter and result says how it holds its value, in Rust's spelling.

| Written | Meaning | Machine |
| --- | --- | --- |
| `x: T` | Consumes the value. The caller's binding is moved and cannot be used again. | The value's words |
| `x: &T` | Borrows the value to read it. The caller keeps it. | An inline value passes its words. A heap block passes its pointer. |
| `x: &mut T` | Borrows the value to change it. The caller sees the changed value when the call returns. | See Lowering below |

The mode is written on every parameter, `pub` or private, and on function types, so `fn(S, T) -> S` consumes `S` and `fn(&mut S, &T)` changes `S` in place. The compiler infers no mode.

```qdx
pub fn len[T](self: &vec[T]) -> i64
pub fn push[T](self: &mut vec[T], item: T)
pub fn value_of['a, K: equality + hashed, V](self: &'a map[K, V], key: &K) -> option[&'a V]
pub fn get_mut['a, K: equality + hashed, V](self: &'a mut map[K, V], key: &K) -> option[&'a mut V]
pub fn update[K: equality + hashed, V](self: &mut map[K, V], key: &K, change: fn(&mut V))
```

### `&T`

A borrow can be passed, returned and held in a record field. Values are immutable, so any number of `&T` to one value can exist at once.

### `&mut T`

`&mut T` keeps value semantics. A call `v.push(x)` with `push(self: &mut vec[T], item: T)` means exactly what `v = v.pushed(x)` means today, and no other name can see the change while it happens.

- While a `&mut` to a value is alive, nothing else may read or change that value. The checker follows this across statements, as Rust's non-lexical borrow checker does, so `f(&mut v, &v)` is refused and so is reading `v` while a `&mut` returned from `v.get_mut(k)` is still used.
- A `&mut` can be passed and returned, with its lifetime written as for `&T`, whether it reaches through a `vec` item, a heap record or union, an inline record or union, a `match` case, or a parameter itself. Whether the place lives on the heap or in registers stays invisible to the writer. A function whose result contains `&mut` can be called directly or through a trait, and is not a function value (as for `const` parameters).
- A `&mut` cannot be held in a record field. A field that could change another binding would end value semantics, and holding one gains no speed over passing it.

`&mut` parameters and field assignment (`p.x = v`, `p.a.b = v`) on any `let mut`, `ambient mut` or `&mut` parameter are built, as `docs/content/language/functions.md` and `docs/content/language/records.md` describe. What remains for `O1` is returning a `&mut`, its lifetimes and exclusivity across statements.

## Lifetimes

A borrow in a function's result or in a record field always names its lifetime, and so does every parameter it can come from. This holds in every function, `pub` or private, and there is no elision.

```qdx
pub fn longer['a](a: &'a string, b: &'a string) -> &'a string
record view['a] { text: &'a bytes }
fn count(self: &view) -> i64
```

A parameter whose borrow no result or field takes writes no lifetime, as `count` and `len` show. A lifetime that is missing, or written where nothing uses it, is refused, and the error shows the signature as it should be. A block or a `region` never names a lifetime.

## Moves and `.clone()`

- Passing an owned value to a `T` parameter, or placing it in a record, union or returned value, moves it. Using it after the move is refused, and the error names the move and suggests `.clone()`.
- `.clone()` always copies, inside and outside regions. Turning a `&T` into an owned `T` takes `.clone()`.
- A copied value is never moved, and `.clone()` on it is refused as having no effect.

```qdx
let a = make_box(v.clone());
let b = make_box(v);
```

## Drop

An owned value that is not moved is dropped after its last use, using the liveness of `compiler/ir/unique`. Freeing at the last use returns memory early and reuses cache lines that are still warm.

A type with an `impl drop`, such as a file or a lock, is dropped at the end of its scope instead, so a lock is never released before the block that holds it ends.

Nothing is dropped when `main` returns. The OS takes back all memory at once, so a large structure alive at the end costs nothing to tear down. A type with an `impl drop` is still dropped there, since a file may have bytes to flush.

## Regions

A region is a way to allocate and free, not a second set of rules. Ownership is the same inside and outside it.

- **Placement.** An allocation inside a region uses the bump heap only when the compiler proves it dies inside the region, which means it reaches neither the region's value, nor a value from outside, nor anything placed in owner memory. Every other allocation uses owner memory, including any the analysis cannot decide. A value in owner memory never holds bump memory, so no value mixes the two heaps.
- **Freeing.** Drops of bump memory are left out, and the region frees all of it in one reset when it ends. Drops of owner memory inside a region happen as anywhere else.
- **No copy-out.** The region's value is already in owner memory when the block ends, so nothing is moved.
- **Borrows.** A region may borrow anything from outside it. A borrow of a value made inside it cannot leave the block.
- **Values from outside.** A region may consume or change a value made outside it. In `region { step(&mut state) }`, `push` on `state` updates its owner buffer in place, and a buffer it outgrows is freed when it is replaced.
- **Loops.** A tail-recursive loop whose round runs in a region frees each round's garbage in one reset, as today.

Where each allocation goes is decided at compile time. A function gets one variant per placement of what it allocates, as `compiler/ir/unique/variants.qdx` makes `$own` copies today, so a callee such as `push` allocates where its receiver lives. These variants replace the `$reg` variants of the earlier design, and no drop checks anything at run time.

`--profile-regions` reports, for each region, the allocations that fell back to owner memory, so a region that does less than its writer expects shows it.

## Lowering

The stack grows when it faults (`reasons.md`), so no value is placed on the stack and passed by its address. Borrows are lowered within that rule.

- A `&T` or `&mut T` to a place inside a heap block, such as a field of a large record or an entry of a map, passes a pointer to that place. The block is kept whole for as long as the borrow is alive.
- A `&T` to an inline value passes the value's words. Nothing can change the value while the borrow is alive, so a copy of its words and a pointer to them mean the same.
- A `&mut T` to a whole local binding, or to a field of an inline value in a binding, passes the words in registers and returns them changed, as an `ambient mut` is lowered today. An inline value is at most `inline_value_words` words, so this costs what passing a pointer would.
- A returned `&mut T` (or a union or tuple holding one, such as `option[&'a mut V]` or `result[&'a mut V, E]`) is lowered after monomorphisation in one of two ways, invisible to the writer:
  - When the source place lies in a heap block (a `vec` item, a large record or union, or a recursive field), the function returns a pointer to that place directly, so `option[&mut V]` stays one word and recursive traversals such as `find_mut` on a tree return plain pointers.
  - When the source place lies in an inline value (a local binding or a field or case of an inline record or union), the function lowers as a **yield projection**. Direct non-recursive calls inline the projection at the call site, so `let x = p.x_mut(); x = x + 1;` becomes `p.x = p.x + 1;` in registers. Non-inlined calls split into an `enter` half that returns the projected value together with the parent's words and path tag in registers (or `none()`/`err(...)` with nothing to write back) and an `exit` half called at the borrow's last use — including before `?` returns early, and in any order when two borrows overlap — to write the changed value back into the parent. Because qdx has no `return` and a returned `&'a mut` cannot borrow a local of the callee, every local of the callee is already dropped before yielding, so `exit` only writes words back and needs no stack address and no heap allocation.

## In-place updates in `std`

Without held `&mut`, the standard library carries the updates that would otherwise need a lookup, a change and an insert. `update` and `get_mut` on `map` hash once and change the entry in place, and the closure of `update` is always inlined. `vec`, `list` and the other collections get the same pair where an entry can be changed.

## Runtime allocator

- **Bump heap.** Unchanged (`compiler/codegen/program/runtime/regions.qdx`).
- **Small blocks.** Size-class freelists. Every size is known at compile time from `compiler/check/checked/layout.qdx`, so an allocation pops the freelist of its class and a free pushes it, inline at the call site, with no call into the runtime and no size header.
- **Large buffers.** `vec`, `bytes` and hash tables take whole pages, from `mmap` on Linux and `NtAllocateVirtualMemory` on Windows. A buffer that grows is moved with `mremap` on Linux, which remaps its pages and copies no byte. On Windows a large buffer reserves address space ahead and commits pages as it grows. Freed large blocks go into a cache, so the next large allocation takes no system call and no page fault, and the cache returns memory to the OS only above `large_cache_bytes`, set by the measurements of step 9.
- **Threads.** Each thread has its own freelists, so `P11` workers never share them. The heads sit in the block `r13` points at, which each worker gets its own of, so an allocation reaches its list with one load and no thread-local lookup. A block freed by a thread other than the one that made it, such as one received through a `channel`, goes onto a remote list of the thread that made it, with one atomic operation, and that thread takes the list back when its own freelist runs empty. A free on the thread that made the block takes no atomic operation.
- **No per-object refcount word.** Record and union layouts stay those of compact storage (`7a043ff`, `98abae1`).

## Plain verb names

With `&mut self`, a method that changes a value is called for its effect and returns nothing, so past participles say nothing a reader needs. `std/` moves to plain verbs (`push`, `truncate`, `reverse`, `sort`, `sort_by`, `join`, `filter`, `fold`, `map`, `map_err`, `clone`). Renaming `mapped` to `map` also means `self`-function families must be kept apart from type names in the checker's symbol table, so `xs.map(f)` does not collide with the type `map[K, V]`.

## Interaction with existing features

- **`compiler/ir/unique`.** A `&mut` and a consumed value are unique by construction, so updates through them run in place without the analysis. The analysis still serves code it can prove more about, and its liveness places every drop.
- **`P11` parallelism.** Values are immutable and carry no count, so workers read the same value through `&T` with no atomic operation.
- **Shared ownership.** `rc[T]` (not atomic) and `arc[T]` (atomic) are opt-in, with an $O(1)$ `.clone()` and a drop when the count reaches zero. Values are immutable, so no cycle can form and neither needs a `Weak` type. Cyclic graphs use indexes into a `vec`. Persistent structures (`S4`) share their nodes through `rc[T]`.
- **`std/sync`.** A task spawned without a scope accepts only owned values and `arc[T]`, since a borrow's lifetime cannot be shown to outlive it. `channel`, `atomic` and `mutex[T]` build on `O1` and `arc[T]`. A `mutex[T]` guard has an `impl drop`, so it is released at the end of its scope.
- **Incremental checking (`I1`).** A `pub fn`'s modes and lifetimes are part of its signature, so they are in its interface hash with no summary of their own.
- **Records inside a `vec` (`S3`).** Inline values are stored in a `vec` themselves, and reading a whole item loads its words, so the cost `storage.md` names for a whole record out of a `vec` goes away. `S3` keeps only large records, which stay heap blocks.
- **Unboxing in `compiler/ir`.** Inline values need no unboxing, so the passes keep their work for large records.

## Later, owned regions and task regions (`O2`)

Regions can do more than a library arena can, because the compiler keeps types unchanged, drops only what needs dropping, and places values by their lifetime. Two uses wait for their own design after `O1`.

- **Owned regions.** A region becomes a value that can outlive a block, such as a frame or request arena. Values are built inside it as ordinary owned values, what is kept comes back as a borrow with the region's lifetime, and dropping the region frees everything in one reset.
- **Task regions.** Each `P11` fork-join task gets its own bump heap, and the results move up at the join. Values are immutable, so tasks read each other's data without `arc`.

A region in `O1` is an owned region tied to a scope, so `O2` extends it and changes no program.

Automatic regions (`P15`, `performance.md`) come right after `O1` as well. They use its placement analysis to add a region wherever an allocation provably dies, with no region written, so they change only speed.

## Order of work

Step 1 is built.

1. **Plain verb names.** Rename the past-participle functions in `std/` (`pushed` to `push`, `truncated` to `truncate`, `reversed` to `reverse`, `sorted` to `sort`, `sorted_by` to `sort_by`, `joined` to `join`, `filtered` to `filter`, `folded` to `fold`, `mapped` to `map`, `mapped_err` to `map_err`), keep `self`-function families apart from type names in the symbol table, and update callers and docs.
2. **Audit `compiler/` and `std/`.** Count the functions that return or store borrows, the `.clone()` calls region code will need, and the sizes of records and union cases, and set `inline_value_words` from the sizes and the registers a call passes and returns.
3. **Representation.** Make values up to `inline_value_words` inline, keep recursive fields as heap blocks, give `option[&V]` and its kind one word, and store inline items side by side in `vec`, measured with `qdx bench` and the compiler's own build.
4. **Allocator runtime.** Add size-class freelists with an inline fast path, per-thread lists with remote frees, and the page path for large buffers with `mremap` and a cache on Linux and reserved ranges on Windows, with tests that show no memory growth in a long-running loop.
5. **Checker.** Check written modes and lifetimes, moves with `.clone()` suggestions, `&mut` exclusivity across statements, and `impl copy` and `impl drop`.
6. **Drop and `&mut` projection lowering.** Emit drops at the last use, and at the end of the scope for `impl drop`, in `compiler/ir`, lower returned `&mut` through direct heap pointers or yield projection (`enter`/`exit` and call-site inlining), free `vec` and `map` buffers when they are replaced, and leave out every drop but `impl drop` when `main` returns.
7. **Region placement.** Place each allocation in a region by escape, make the placement variants, remove copy-out, and report fallbacks in `--profile-regions`.
8. **In-place updates in `std`.** Add `update` and `get_mut` to the collections.
9. **Shared ownership.** Add `rc[T]` and `arc[T]`.
10. **Reseed and measure.** Check that `build/qdx2 == build/qdx3`, compare the compiler building itself and a long-running allocation test with `command time compare`, and set `large_cache_bytes`.
11. **Concurrency (`std/sync`, with `P11`).** Add `channel`, `atomic` and `mutex[T]` over `O1` and `arc[T]`.
