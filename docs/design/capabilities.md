# Permissions and `extern` (`C2`)

Status: decided 23 December 2026, not built. It replaces the `io` and `arguments` capabilities. The sections from `volatile[T]` on are proposals.

## The promise

A function with no permission gives the same result for the same input on every run, as long as the closures it is given do too.

A permission says what a function touches. It is there so that a reader sees it and the compiler keeps the promise. It does not protect a program from a library its writer chose.

## Fix first, an address a test can read

`system.md` says a result can depend on an address only through `raw_number_of`, which needs `io`. A test with no capability can do it too.

```qdx
let stored = raw_store_pointer(cell, target);
raw_word(cell)
```

Two runs gave `93825030164592` and `93825229275248` on 23 December 2026. `raw_store` followed by `raw_pointer_word` also makes a pointer out of any number. `raw_store_pointer` and `raw_pointer_word` go behind a capability, beside `raw_number_of` and `raw_pointer_at`. This needs nothing else here and comes first.

## Writing a permission

A function that uses anything outside, directly or through what it calls, says so above itself. Private functions and `main` do the same.

```qdx
#[fs.read, net.connect]
pub fn sync(path: &string) -> result[(), sync_error]

fn total(prices: &vec[i64]) -> i64
```

- A missing word and one that is not needed are both refused. The error lists every function to change, each with its finished line.
- Tests, `const fn` and `join` branches have no permission.
- `main` lists what the whole program may do.
- Names form a tree with dots, and a name includes everything below it, so `fs` is `fs.read` and `fs.write`.
- `ambient` and `using` stay for values. A permission holds no value, so the rules that treat `io` as an ambient of type `()` go away.

About 500 of the 6,730 functions in the repository need a line, by a count on 23 December 2026. About 410 of them write `io` or `arguments` today, so writing it on private functions too adds about 90.

### Closures

A closure's permission counts for the function that writes the closure, so `fold` and `map` need no line. Of about 5,100 closures in the repository 32 use anything outside.

- `join` refuses a closure that uses a permission. A function that passes a closure on to `join` has to say so in its own signature, and how that is written is open.
- A stored `dyn` closure that uses one says it in its type, so it cannot be hidden in a record. How that is written is open.

## `extern`

Everything outside starts in an `extern` block, which says exactly what a function looks like. Every kind of outside has the same form, and `call` says what to call.

```qdx
extern linux {
  #[call = 0, fs.read]
  fn read(file: i64, into: &mut bytes) -> i64
}

extern windows {
  #[call = "NtReadFile", fs.read]
  fn read_file(...) -> u32
}

extern x86 {
  #[call = "rdtsc", clock]
  fn cycles() -> u64
}

extern "sqlite3" {
  #[call = "sqlite3_open", sqlite]
  fn sqlite_open(path: &c_string, db: &mut pointer) -> i32
}
```

- It is called like any function, as in `read(file, &mut buffer)`. The compiler passes the address, and the borrow keeps the value alive during the call. No call is marked `raw` or `unsafe`.
- The declaration is the one line to check by hand. If its types are wrong, the compiler believes it.
- Linux takes a number, and Windows and C a name. `extern x86` takes a name from a fixed list of instructions, since the compiler cannot check free assembly.
- Text for the OS ends in a zero byte, which a borrowed `&string` or `&bytes` may not have, so it needs a type of its own. `c_string` is a working name.
- **C libraries come later, with their own design.** They have to be found and loaded, most need the C library started first, and records need C's layout. Nothing in the repository needs one.

## Names belong to libraries

The compiler knows no permission by name. A project lists its own in `qdx.json` (`manifest.md`), with the directories that may hold an `extern`.

```json
{
  "name": "payments",
  "extern": ["src/bank"],
  "permissions": ["payments"]
}
```

- A word that no project lists is an error, which catches typing mistakes.
- A library may make a completely new word, and its word covers what it uses. `#[payments]` need not say that it uses the network. Only the project that lists a word can cover something with it.
- **`std` is a library like any other.** It lists the basic words.

```text
fs    .read  .write        process      random
net   .connect  .listen    env          system
std   .in  .out  .err      clock
```

Linux's `open` can read and write, so its `extern` says `fs`. `std` covers it with `fs.read` in the function that only reads.

A library can write a wrong word, and the compiler does not notice. `qdx add` therefore shows its words and also the calls its `extern` blocks really make.

```text
added fancy_clock
  permissions    clock
  outside calls  linux 42 (connect)
```

## `volatile[T]`: memory you don't own alone

Some fast interfaces set up shared memory once and then work with no OS calls. A plain read can then return something new, and the compiler sees no call.

```qdx
let entry = ring.load(index);
ring.store(index, entry);
```

- It is never a `&T`, because `&T` promises that nobody changes the value.
- Every `load` really reads memory. The compiler may not reuse or move it.
- `T` must be a plain copied value.
- It has to be a compiler primitive, since a library can't stop the optimizer from reusing a read.
- It gives no order between threads or devices. A ring like `io_uring` also needs atomic loads and stores, which would be a second type.

Not needed now. Until it exists, never return such memory as a plain `pointer`.

## Avoiding the kernel, in order of effort

| Step | What | When |
| --- | --- | --- |
| 1 | Read or write in large blocks | Now, the biggest gain for ordinary programs |
| 2 | Read the clock without an OS call (vDSO) | Soon |
| 3 | Locks that call the kernel only to wait (futex) | With `P11` |
| 4 | Files as memory (`mmap`) | With care, since a shortened file can crash the program |
| 5 | `io_uring`, with ordinary calls as a fallback | With networking |
| 6 | DPDK, AF_XDP, SPDK, RDMA, GPUs | Leave to libraries |

## Raw memory

A typed block that knows its size, such as `buffer[T]`, would let `vec` and `map` use checked reads and writes instead of `raw_` functions. The optimizer removes the checks it can prove. Only the allocator and a few OS structures would then need `raw_` and `pointer`.

A test build can also check every remaining `raw_` read and write against the live blocks, which catches out-of-bounds and use-after-free on the paths the tests run. No compiler can prove this for every input.

Allocating needs no capability, because it never changes a result. Running out of memory stops the program and never becomes a value it can read.

## Every raw function and call

The full classification of all 37 raw functions, 76 Linux calls and 31 Windows functions is in the separate document [qdx effects: what is deterministic](https://claude.ai/artifact/TBYfAFjBxfcNoqTCuofVC9). Its short form:

| Level | Meaning | Raw functions |
| --- | --- | --- |
| A | Always the same | 19 |
| B | Same if the code is correct | 10 |
| C and D | Depends on the outside, or differs every run | 8 |

## Rejected

- **Limits in the compiler, such as `fs.read = "data"`.** The folder is often known only at run time, each open would be checked, and a library cannot know its caller's folder. A library can make a word of its own instead.
- **Approving each library's `extern` in the program's own manifest**, and treating every `extern` outside `std` as able to do anything. Both guard a writer against their own choice.
- **`needs (...)`** beside `using`. `#[...]` is the form qdx already has.

## Order of work

1. Close the address hole.
2. After ownership, typed `extern` with `call`, and a separate type for each kind of handle.
3. After the manifest, `permissions` and `extern` in `qdx.json`, and `#[...]` in place of `io` and `arguments` everywhere in one change.
4. `buffer[T]` in `vec` and `map`.
5. `volatile[T]`, with the first library that needs it.
