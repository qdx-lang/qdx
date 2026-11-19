# core and std

Status: decided 19 November 2026. Nothing is built. This settles where the library's code lives, which Proposal 1 of `roadmap.md` left open, and replaces the old `M0`.

Today the standard library is one flat directory, `std/`, whose `pub` names are written bare everywhere. That causes two problems. All of it is loaded and checked in every compilation, so the 200 lines of `shown`, `hashed` and `encoded` made every build of `tasks/` about 14% slower whether it used them or not. And everything in it shares one namespace, private helpers included, which is why `std/sha256.qdx` puts `sha256_` in front of every name. Both come from the same mistake, which is that `std` holds two different kinds of code behind one special rule in the compiler.

- **The language's vocabulary.** These are the functions on the types the language itself declares (`text.starts_at(...)`, `n.int_to_text()`, `items.sorted()`), the types every program uses (`maybe`, `map`), output (`print`, `panic`) and the everyday traits (`shown`, `hashed`, `encoded`, `decoded`). Every program needs them, and they belong to the language as much as `list` does.
- **Libraries.** These are files, processes and other things a program asks of the system. A program uses a few of them, and it is clearer when those calls say where they come from.

Rust draws the same line. `core` and `alloc` hold the methods of `str` and `Vec`, `Option` and the traits like `Hash`, and `std` adds the parts that need an operating system.

## Requirements

1. **Practical to write.** Everyday code names nothing it did not declare. `items.sorted()`, `x.show()`, `m.with_entry(k, v)` and `print(...)` stay as they are.
2. **No special case for any library.** No rule in the compiler names `std`. A library is an ordinary root of directories, found by the same rules as `engine/` or a program's own code.
3. **One form per name.** Each name has a single spelling from a given place, as `one form, the expected one` requires.
4. **A program pays for what it reaches.** Code that nothing reaches costs nothing to compile.
5. **Mistakes are still caught where they are made.** Code being written is checked in full, whether it is used yet or not.

## Rules

### core

`core/` is part of the language, kept beside `std/` and found the same way. It takes over the prelude, so `list`, `part`, `equatable` and `ordered` move there from `compiler/runtime/prelude.qdx`.

- **Bare names.** A bare name is looked up in the file's own directory and then in `core`, and the directory wins. A program that declares its own `sorted` keeps it, and a name added to `core` later never breaks a program. Only the root directory of `core` is searched, so it holds the public vocabulary and nothing else.
- **Subdirectories.** An implementation with many private parts can live in a subdirectory that `core` addresses, so its helpers get a namespace of their own.
- **One form.** A name in `core` is written bare. `sorted@core` is refused with the bare form.
- **The system layer.** `print` and `panic` need system calls, and `core` cannot depend on `std`, because directories form layers. So the Linux numbers and `kernel_call` move from `std/sys` to `core/sys`, which `core` uses and `std` addresses. There is one system layer, and nothing is written twice.

### std

`std/` becomes an ordinary root. Its directories are `std/io` (files and directories, and their paths), `std/process` (running other programs), `std/crypto/<algorithm>` (one directory for each hash or cipher, starting with `std/crypto/sha256`) and anything added later. A name from it carries its address, as `read_file@std/io(path)`, just as `step@engine/physics` does. Nothing in the compiler knows the word `std` any more. It is loaded only when some code addresses it, which the workspace already does for every other root.

### Hashing without an algorithm in core

`core` says how a value is hashed but not with which algorithm, the way Rust's `core` holds `Hash` and `Hasher` and leaves the algorithms to other crates. Two traits do this.

```text
pub trait hasher {
  fn mixed(self, value: int) -> self
  fn mixed_bytes(self, data: bytes) -> self
}

pub trait hashed {
  fn hash[H: hasher](self, state: H) -> H derived {
    fold field in self from state = state.mixed(self.case_index()) { field.value.hash(state) }
  }
}
```

Each algorithm is a directory of `std/crypto` with its state type and an `impl hasher` for it, which is allowed there because that directory declares the type. `std/crypto/sha256` holds `data.sha256()` and a SHA-256 state, so a value is hashed as `value.hash(sha256_start@std/crypto/sha256()).finished()`. The address appears once, where the algorithm is chosen, and `.finished()` is found by its type. `H2` adds BLAKE2b or BLAKE3 the same way, as `std/crypto/blake3` beside it. Every algorithm depends on `core` and `core` on none of them, so the directories keep their layers.

`hash[H: hasher]` needs a trait function with a type parameter of its own, which traits do not allow yet. A call keeps the `impl` label of its `self` type, and the function's own type arguments follow it as they do for any generic function, so an `impl` function becomes generic over the `impl`'s parameters and then the function's.

### Dot calls find the type's functions

A dot call `value.name(...)` looks for `name` in three places, in this order, and the first that declares it wins.

1. The directory that declares the type of `value`. For a type of the language, such as `bytes` or `int`, that is `core`. For a type parameter `T`, it is the directory of each trait `T` is constrained by.
2. The file's own directory.
3. `core`.

So once a program holds a value from any library, that value's functions are written bare. `s.finished()` works on a SHA-256 state, `w.step()` on an `engine/physics` world, and a type's own functions win over a function of the same name declared elsewhere, as inherent methods do in Rust. A dot call that this finds takes no address, and writing one is refused with the bare form. A function declared anywhere else is written with its address, as `p.show@texts()` for a trait from another directory.

A dot call can only be settled once the type of `value` is known. Today the resolver turns every name into an identity before checking, so dot calls move into the checker. The rule that no two directories depend on each other must then also count the directories that type-directed calls reach, because `make@a()` can return a type of `b` whose function is then called without `b` being named. The cycle check therefore runs after checking.

### Checking what is reached

Every declaration in the directories being compiled or tested is checked, used or not. A declaration in any other directory is checked when something reaches it, from `main`, from a test, or from another declaration being checked. The checker works through a list of declarations to check, which grows as calls are found, in the same way the derived functions are already made in rounds. It ends because a program has finitely many declarations.

`core` and `std` are still checked in full, because `tasks -- check` runs `qdx test` on them.

## What goes where

| Today | Moves to | Why |
| --- | --- | --- |
| `std/bytes.qdx` | `core` | Functions on `bytes` and `int`, types of the language. |
| `std/list.qdx` | `core` | Functions on `list`. |
| `std/maybe.qdx`, `std/map.qdx` | `core` | Types every program uses. |
| `print`, `panic`, `put` from `std/io.qdx` | `core` | Output every program uses. |
| `std/shown.qdx`, `std/encoded.qdx` | `core` | The everyday traits. |
| `hashed` from `std/hashed.qdx` | `core`, with the new `hasher` | How a value is hashed, with no algorithm. |
| `std/sha256.qdx` and `digest` from `std/hashed.qdx` | `std/crypto/sha256` | One algorithm, as a state type with an `impl hasher`. `fingerprint` goes, since the call names its algorithm. |
| `compiler/runtime/prelude.qdx` | `core` | The prelude becomes ordinary source in `core`. |
| `std/sys` | `core/sys` | The one system layer, used by `core` and addressed by `std`. |
| The rest of `std/io.qdx` | `std/io` | Files, directories and paths. |
| `std/process.qdx` | `std/process` | Running other programs. |

The world runtime and the test runtime stay inside the compiler. They are not vocabulary a program writes, only code the compiler generates calls to.

## Order of work

Each step ends with the full suite, `tasks -- bench`, and a reseed.

1. Check only what is reached, with the rule above, and cases for an unreached function in another directory that is not checked and one in the program's own directory that is.
2. Settle dot calls in the checker by the type of the receiver, move the cycle check after checking, and refuse a redundant address. Cases for each rule.
3. Let a trait function take type parameters of its own, with cases for a call, an `impl` and a derived body.
4. Add `core` beside `std`, searched after the file's own directory, with `@core` refused. Move the prelude, then the vocabulary in the table, with `hashed` over `hasher`, while the old bare rule for `std` still stands, so the compiler can move its own source across.
5. Move `std/io`, `std/process`, `std/crypto/sha256` and `core/sys`, add the addresses in `compiler/`, `tasks/`, `engine/`, the examples and the docs, then remove the bare rule for `std` and the code that loads it into every program. Document the result in `language.md` and `library.md`, and delete this file.
