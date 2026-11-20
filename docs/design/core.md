# core and std

Status: decided 19 November 2026, revised 20 November. Checking only what is reached, dot calls found by type, trait functions with type parameters of their own, `core` as a root with its lookup rules, `self` functions that belong to their `self` type, syntax that stands for names found from its file, and derived `equatable` and `ordered` are built and documented in `docs/content`, and the rest is not. This settles where the library's code lives, which Proposal 1 of `roadmap.md` left open, and replaces the old `M0`.

Today the standard library is one flat directory, `std/`, whose `pub` names are written bare everywhere. That causes two problems. All of it is loaded and checked in every compilation, so the 200 lines of `shown`, `hashed` and `encoded` made every build of `tasks/` about 14% slower whether it used them or not. And everything in it shares one namespace, private helpers included, which is why `std/sha256.qdx` puts `sha256_` in front of every name. Both come from the same mistake, which is that `std` holds two different kinds of code behind one special rule in the compiler.

- **The language's vocabulary.** These are the types every program uses (`list`, `maybe`, `map`), the functions on them and on the language's primitive types (`text.starts_at(...)`, `n.int_to_text()`, `items.sorted()`), output (`print`, `panic`) and the everyday traits (`equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded`). Every program needs them.
- **Libraries.** These are files, processes and other things a program asks of the system. A program uses a few of them, and it is clearer when those calls say where they come from.

Rust draws the same line. `core` and `alloc` hold the methods of `str` and `Vec`, `Option` and the traits like `Hash`, and `std` adds the parts that need an operating system.

## The principle

The compiler knows a small, fixed set of primitives, and everything else is qdx source built on them. As qdx grows, `core` and `std` grow and the compiler stays as it is, so it can become stable.

The primitives are these.

1. **Values.** `int`, `bool` and `bytes`, with the operations a machine has for them (arithmetic and comparison, `byte_at`, `slice`, a byte string's length, joining two byte strings, rotations), and raw memory and `raw_kernel_call` below them.
2. **Shapes.** Records, unions and `match`.
3. **Abstraction.** Functions, type parameters, traits with `impl`s, and derived bodies, which walk a type's fields with `fold` and `build`.
4. **Memory.** Regions.

Anything that is not one of these is a declaration in `core` or `std`, found by the same lookup as a name the program writes. Where the syntax needs such a declaration, as a list literal needs a list, it stands for a bare name and nothing more, and the name is looked up from the file where the syntax is written. The compiler never holds the identity or the directory of anything in `core` or `std`. The one thing it knows about `core` is where the language lives, which means `core` is the second place a bare name is looked up and the directory of the primitive types for dot calls.

| Syntax | Stands for |
| --- | --- |
| `[a, b]`, `[]` | `cons(head: a, tail: cons(head: b, tail: nil()))`, `nil()` |
| `a ++ b`, where `a` is not `bytes` | `a.appended(b)` |
| `a == b`, `a != b`, where `a` is not primitive | `a.equals(b)`, `not a.equals(b)` |
| `a < b` and the other orderings, where `a` is not primitive | `a.order(b) < 0`, and the same for the others |
| the state of `fold` and `build` | `part(value: ..., state: ...)` |

They are ordinary names under the ordinary lookup, with nothing reserved. A directory that declares its own `equals` for its own type gives `==` that meaning for the type, as an `impl` would, and a directory that declares a case `nil` changes `[]` in its own code, as declaring its own `sorted` changes `sorted`. The names are chosen to say exactly what the syntax does, so such a declaration is deliberate. `len` on a list, `case_named` and the rest of what the compiler does for lists, comparisons and test reports today become ordinary functions and traits, as the table under What goes where shows.

## Requirements

1. **Practical to write.** Everyday code names nothing it did not declare. `items.sorted()`, `x.show()`, `m.with_entry(k, v)`, `a == b` and `print(...)` stay as they are.
2. **The compiler knows only the primitives.** Nothing in the compiler names a declaration of `core` or `std`, and a feature that can be written in qdx is written in qdx.
3. **No special case for any library.** No rule in the compiler names `std`. A library is an ordinary root of directories, found by the same rules as `engine/` or a program's own code.
4. **One form per name.** Each name has a single spelling from a given place, as `one form, the expected one` requires.
5. **A program pays for what it reaches.** Code that nothing reaches costs nothing to compile, and library code costs no more to run than the compiler's own code did, which `performance.md` makes the optimiser's job.
6. **Mistakes are still caught where they are made.** Code being written is checked in full, whether it is used yet or not.

## Rules

### core

`core/` is part of the language, kept beside `std/` and found the same way.

- **Bare names.** A bare name is looked up in the file's own directory and then in `core`, and the directory wins. A program that declares its own `sorted` keeps it, and a name added to `core` later never breaks a program. Only the root directory of `core` is searched, so it holds the public vocabulary and nothing else.
- **Subdirectories.** An implementation with many private parts can live in a subdirectory that `core` addresses, so its helpers get a namespace of their own.
- **One form.** A name in `core` is written bare. `sorted@core` is refused with the bare form.
- **The system layer.** `print` and `panic` need system calls, and `core` cannot depend on `std`, because directories form layers. So the Linux numbers and the system call wrappers move from `std/sys` to `core/sys`, which `core` uses and `std` addresses. There is one system layer, and nothing is written twice.

### Comparison as library code

`equatable` and `ordered` become ordinary traits of `core`, with derived bodies that compare case by case and field by field, the way the compiler does today. `int`, `bool` and `bytes` have `impl`s built on their primitive comparisons. An opaque type keeps `compared as f` and `ordered as f`, because they are its view, the way every derived trait sees it, and the derived comparison reads an opaque type through its view as `shown` and `hashed` already do. `ordered as` gives the type `ordered` and `equatable`, and `compared as` gives it `equatable` only. The compiler loses `check/compare.qdx` and the comparison routines of `codegen/order.qdx`.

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

`hash[H: hasher]` is a trait function with a type parameter of its own, which [traits](../content/language.md#traits) allow.

### Dot calls on the language's types

Dot calls are found by the type of the value, as [calls with `self`](../content/language.md#calls-with-self) describes, and the library takes the last place in that order. With `core`, `core` takes that place, and it is also the directory of `int`, `bool` and `bytes`, so `text.starts_at(...)` and `n.int_to_text()` look in `core` first, as `s.finished()` looks in `std/crypto/sha256` for a SHA-256 state. `list` and `maybe` need no rule, because `core` declares them.

## What goes where

| Today | Moves to | Why |
| --- | --- | --- |
| `equatable` and `ordered`, the last of `compiler/runtime/prelude.qdx` | `core` | With step 6, which makes them library traits. The prelude goes. |
| Structural `==` and `<` in `check/compare.qdx` and `codegen/order.qdx` | `equatable` and `ordered` in `core` | Derived trait functions, with `impl`s on the primitive comparisons. |
| The printers the compiler writes for test reports | `shown` in `core` | A report shows a value as `show` does. |
| `std/bytes.qdx` | `core` | Functions on `bytes` and `int`. |
| `std/list.qdx` | `core` | Functions on `list`. |
| `std/map.qdx` | `core` | A type every program uses. |
| `print`, `panic`, `put` from `std/io.qdx` | `core` | Output every program uses. |
| `std/shown.qdx`, `std/encoded.qdx` | `core` | The everyday traits. |
| `hashed` from `std/hashed.qdx` | `core`, with the new `hasher` | How a value is hashed, with no algorithm. |
| `std/sha256.qdx` and `digest` from `std/hashed.qdx` | `std/crypto/sha256` | One algorithm, as a state type with an `impl hasher`. `fingerprint` goes, since the call names its algorithm. |
| `std/sys` | `core/sys` | The one system layer, used by `core` and addressed by `std`. |
| The rest of `std/io.qdx` | `std/io` | Files, directories and paths. |
| `std/process.qdx` | `std/process` | Running other programs. |

The world runtime and the test runtime stay inside the compiler for now, as code the compiler generates calls to. Worlds are the largest feature left in the compiler, and `roadmap.md` lists moving them into `engine/` as a proposal.

## Order of work

Each step ends with the full suite, `tasks -- bench`, and a reseed. A seed reads `core` and `std` from beside itself, so a step that moves code into `core` comes after the seed that knows `core`. Checking only what is reached, dot calls found by type, trait functions with type parameters of their own, `core` as a root, holding `hasher`, and `self` functions that belong to their `self` type came first and are built. The last lets `core` declare `len` for lists beside the built-in `len` for `bytes`, and `contains` or `reversed` once for each type, instead of a name per type such as `has_item`, `int_to_text` or `map_entries`. Choosing those names is part of step 8. Making the syntax stand for names is built as well. List literals, `++` and the state of `fold` and `build` carry the name they stand for, looked up from their file, and `list`, `part`, `len` and `appended` are in `core/list.qdx`. The shape functions work in any function, so `case_named` is ordinary `core` source over `case_name_at`, beside `maybe`. Dot calls on `int`, `bool` and `bytes` find `core` already, and get their case when step 8 gives `core` functions on those types.

6. Move `equatable` and `ordered` from the prelude into `core`, delete the prelude, and delete the record and union routines of `codegen/order.qdx`, which nothing reaches since comparison became derived functions. Derived `equatable` and `ordered` are built in `compiler/runtime/prelude.qdx` with `impl`s for the primitives, `==` and `<` call them except on machine types, a comparison on a type parameter is worked out per copy, and the compiler's blockers and constants for the two names are gone, at no cost in `tasks -- bench`; moving the two traits into `core` and deleting `prelude.qdx` and the dead record and union routines of `codegen/order.qdx` are what remains of this step.
7. Show test reports with `shown`, and delete the printers in `check/runner.qdx`.
8. Move the vocabulary in the table into `core`, with `hashed` over `hasher` and one name per operation across types, such as `contains` in place of `has_item` and `has_key`, while the old bare rule for `std` still stands, so the compiler can move its own source across.
9. Move `std/io`, `std/process`, `std/crypto/sha256` and `core/sys`, add the addresses in `compiler/`, `tasks/`, `engine/`, the examples and the docs, then remove the bare rule for `std` and the code that loads it into every program. Document the result in `language.md` and `library.md`, and delete this file.
