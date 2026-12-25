# Constants, statics and ambients (`C4`)

Status: decided 24 December 2026. `const` and plain `static` with `#[keep]` are built, on the same storage. The rest is not built.

## `const`, `static` and `static mut`

```qdx
const page: i64 = 4096

static limit: i64 = 5

#[uses(counters)]
static mut calls: i64 = 0
```

| | What it promises |
| --- | --- |
| `const` | A value that never changes. It promises no place, so the compiler can put it into the code, copy it or store it once. A use of it never takes heap. |
| `static` | A value that is in the binary whenever the program reaches it. |
| `static mut` | A `static` that can be assigned. |

Each of them writes its type, as everything declared at the top level does. Each is private to its directory unless `pub` comes before it, a `static mut` too.

- **The first value of a static is worked out when compiling,** as the value of a `const` is, since it is written into the binary.
- **Code that runs in the compiler can read a `static` and not a `static mut`.** The first never changes. The second changes while the program runs, so the compiler has no value to give. The word `mut` shows which one it is.

### `#[keep]`

A `static` or a `static mut` that the program does not reach is left out, as a function is. `#[keep]` keeps it in the binary even then.

```qdx
#[keep]
static build: string = "qdx-build 1.2.0"
```

- **It is for a value that something outside the program reads,** such as a tool that searches the file for a build stamp. The compiler cannot see such a use.
- **It holds in every directory the program loads,** so one in a library is in every program that uses that directory.
- **On a `const` it is an error,** since a `const` promises no place.
- **The word is not Rust's `used`,** which is one letter away from `uses` and says the opposite of why it is written.

### The permission of a `static mut`

A `static mut` names a permission of `capabilities.md`, and so does every function that uses it, directly or through what it calls.

```qdx
#[uses(counters)]
pub fn on_call() -> i64 {
  calls = calls + 1;
  calls
}
```

`on_call()` gives 1, then 2, then 3. Its result depends on something the caller did not give, just as with a file or the clock. The permission makes that visible. It is not there for security.

- **The project chooses the word** and lists it in the `permissions` of its `qdx.json`. Several statics can share one word.
- **A `static mut` without a word is refused.**
- **Tests and `const fn` cannot use one,** since they have no permission. Neither can a branch of `join` or a task, since two of them could change it at once (`parallelism.md`).
- **A `const` never takes a permission,** and neither does a `static` whose value never changes. There is nothing to warn about.

## In place of ambients

`ambient`, `ambient mut`, `with` and `using` leave the language. No new feature takes their place.

| What a function does | How its reader sees it |
| --- | --- |
| Reads a value | A parameter |
| Changes a value of its caller | A `&mut` parameter |
| Touches something outside or a `static mut` | A permission, `#[uses(...)]` |

Values that travel together go into one record.

```qdx
// Today
with mut joins_next = 0 { body.splice_joins(pieces) }

// With a parameter
let mut names = Names(next: 0);
body.splice_joins(pieces, &mut names)
```

- **Why `ambient mut` goes.** It was added when a function had to return the state it changed, and passing an old counter by mistake was a silent bug. `&mut` parameters came later and solve both, and the call shows the change.
- **Why the read-only ones go.** Apart from `io` and `arguments`, which become permissions, the repository has nine, and `std` has none of them. One of the nine, `bundled_root`, is already written in 21 `using` lists.
- **What it costs.** A value needed deep down is passed through every function on the way.
- **When.** After `C2`, which replaces `io` and `arguments`, and after `O1`, whose closures can change a captured `&mut`. `const` waits for neither.
