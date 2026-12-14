---
title: Names and modules
weight: 7
---

## Names

A name is made of letters, digits and underscores and cannot start with a digit. The reserved words are `fn`, `record`, `union`, `let`, `if`, `else`, `match`, `true`, `false`, `and`, `or`, `not`, `region`, `component`, `world`, `keeps`, `const`, `pub`.

Every top-level name is unique within its directory, because functions, tests, constants, ambients, records, unions, union cases, components, worlds and traits all share one set of names there, and none of them can take the name of a built-in function or a built-in type. A function that takes `self` is the exception, because it belongs to its `self` type, so one directory can declare `size` for `point` and `size` for `box`. Two such functions still need different `self` types. Two concrete types with the same name and different arguments differ, so `total` can be declared for `list[step]` and for `list[arm]`, and a call finds the one whose type matches the value before the dot. A `self` whose type has a type parameter, as `list[T]` has, covers every type of that name, so it stays the only function of its name for `list`, and a `self` whose type is a type parameter covers every type, so its name is the only one of that name in the directory. A plain function, constant or type cannot share a name with a function that takes `self`. A built-in that takes `self` belongs to its type in the same way, so a program can declare `len` for its own type but not for `bytes`. Names made by `let`, parameters and `match` patterns are separate, and a later one hides an earlier one, or a constant of the same name.

## Modules

A directory is a module. All the `.qdx` files in it share their names, with no imports. A subdirectory is a separate module.

A name is written in one of two ways.

- **Bare**, as `parts.joined(", ")`. It is looked up in the directory of the file, then in the prelude, and the first place that declares it wins. So a program can declare its own `sorted` or `some`, and a name added to the prelude later can never break it. The prelude is one list in `std/prelude`. It names the modules of `std` every program has, such as `std/collections/list`, and the few it loads only when one of their names is used, such as `std` for `print` and `std/collections/map` for `map`. No name is in it twice, so a bare name has one meaning.
- **With an address**, as `step@engine/physics(w)`. The address is the path of another directory, written from the workspace, which is the directory the compiler runs in. The first part of the path is a root, one of the workspace's top-level directories or a [library]({{< relref "/tools/commands#libraries" >}}) pinned in `qdx.lock`. The name must be declared `pub` there.

A declaration is private to its directory unless `pub` comes before it. `pub` goes before `fn`, `record`, `union`, `const`, `ambient`, `component`, `world` and `trait`. The fields of a `pub` record and the cases of a `pub` union are public with it, and so are the functions and unions a `pub` world makes. A `pub` declaration cannot use a private type, because no other directory could name it.

```text
arena/                 a program
  main.qdx             fn main() -> i64 { area@arena/shapes(box(width: 2, height: 3)) }
  shapes/
    shapes.qdx         pub union shape { circle(radius: i64), box(width: i64, height: i64) }
                       pub fn area(s: shape) -> i64 { ... }
                       fn rounded(value: i64) -> i64 { ... }
```

- An address follows the name and comes before type arguments, as in `pair@shapes[i64, i64]` and `first@shapes(items, 0)`.
- The modules every program has are part of the language, so the names the prelude lists for them are always written bare and `hasher@std/hash` is refused. Together they are also the directory of the integer types, `bool`, `string`, `char` and `bytes` for [dot calls]({{< relref "/language/functions#calls-with-self" >}}).
- The rest of `std` (`std/cli`, `std/crypto/blake3`, `std/crypto/sha256`, `std/encoding/json`, `std/os`, `std/os/syscall/linux`, `std/os/exec`, `std/os/sys/clock`, `std/os/sys/fs`, `std/os/sys/process`, `std/test`) is ordinary modules, loaded only when a program addresses them, as `read_file@std/os(path)`. `std` is always the one beside the compiler, and a directory of that name in the workspace is not read.
- The cases in a `match` are found in the union being matched, so an arm never has an address.
- A record or case being made is found in the type its position expects, so `box(width: 2, height: 3)` needs no address where a `shape@arena/shapes` is expected. That type comes before a case of the file's own directory, so a program with a case `none` of its own still writes `none()` where an `option` is expected. With no expected type, write `box@arena/shapes(width: 2, height: 3)`.
- Two directories can declare the same name without a collision, because every reference from one to the other carries the path.
- Every function in the program's own directory, and in the directories inside it that the program uses, is checked whether anything calls it or not. A function in any other directory is checked when the program reaches it, from `main`, a test or another function being checked, so a large library costs only what is used.
- No two directories may depend on each other, directly or through others. A directory depends on another when it uses a name declared there, in a body, a signature or a field. So the directories of a program always form layers, and two functions that call each other belong in one directory.
- The facts about the machine are in `std/arch`, the runtime counter words in `std/runtime`, and Linux's own calls and numbers in `std/os/syscall/linux`, each a directory of its own written with its address, as in `page_size@std/arch` and `sys_write@std/os/syscall/linux`. The [library]({{< relref "/library/system#the-machine" >}}) lists them.

To find what a name means, search the directory in its address for `pub fn step`. For a bare name, search the file's own directory, then look it up in `std/prelude/prelude.qdx`, which gives its directory. A bare name after a dot is searched first in the directory of the value's type, before the file's directory or the prelude's modules, using its receiver type (for example `fn size(self: point`).

### Opaque types

A record or union declared `pub opaque` can be named, passed on and returned by other directories, but only its own directory can make its cases, read its fields or `match` on it. Other directories use the functions it makes `pub`. This is how a type keeps an invariant on its contents, such as a tree that must stay balanced, since no other code can build one by hand. Its fields may use the directory's private types, since no other directory sees them.

```text
pub opaque union bag ordered as bag_entries { empty_bag(), bag_node(name: bytes, rest: bag) }

pub fn bag_entries(b: bag) -> list[entry] { ... }
```

Two values of an opaque type can hold the same thing in different layouts, so comparing their layouts would give the wrong answer. An opaque type therefore says how it is compared, after its name and type parameters:

- `compared as f`: `a == b` means `f(a) == f(b)`. The type has no order.
- `ordered as f`: the same, and `a < b` means `f(a) < f(b)`.
- Neither: the type cannot be compared at all.

`f` is a function of the same directory, with no constraints and the same type parameters as the type, taking one value of the type. Its result must be comparable, or ordered for `ordered as`. The meaning holds everywhere, inside the type's own directory too. A record or list that holds an opaque value compares that field through `f` as well. The values `f` makes for a comparison are given back as soon as it ends.

`opaque`, `compared`, `ordered` and `as` are contextual words rather than reserved keywords, so they mean this only in these places.

## Code for each OS

A `target os` block declares what differs between the operating systems the compiler can build for. It has a branch for each OS, and each branch holds declarations.

```qdx
target os {
  linux => {
    const path_separator = "/"
  },
  windows => {
    const path_separator = "\\"
  }
}

fn main() -> i64 { path_separator.len() }
```

```status
1
```

- Every OS has a branch, `linux` and `windows`, and there is no `_` branch, just as a `match` has no catch-all arm. A block without a branch for an OS is refused, and the error lists the missing OSes.
- A branch holds declarations written as at the top level of a file, with `pub`, notes and tests as anywhere else. A name declared in a branch belongs to its directory like any other, used bare there and with its address elsewhere.
- A build keeps the branch for the OS it builds for, and checks the whole program again for every other OS, so a mistake in another OS's branch is caught on any machine. A name declared in the branches for only some OSes can be used only from those branches. This adds one extra type-checking pass per additional OS.
- A block sits at the top level of a file, never inside a branch or a function. A function whose body differs per OS calls a function that the block declares, so every OS's version is in one place.

## Calling a system library

An `extern` block named after a library file declares functions that the library exports, and a Windows program calls them directly. The block usually sits in the `windows` branch of a `target os` block, since only a Windows build can make the call.

```qdx
target os {
  linux => {
    fn closes_nothing() -> bool { true }
  },
  windows => {
    extern "ntdll.dll" {
      fn NtClose(handle: i64) -> u32 using (io)
    }

    const status_invalid_handle = 0xC0000008

    fn closes_nothing() -> bool using (io) { NtClose(0) == u32(status_invalid_handle) }
  }
}

fn main() -> i64 { if closes_nothing() { 0 } else { 1 } }
```

```status
0
```

- Each function is named exactly as the library exports it and has no body and no type parameters. It takes `pub` like any function.
- A parameter is an integer type or a `pointer`, and so is the result. A function that returns nothing leaves out `->` and its result is `()`. A status that Windows returns is a `u32`, written in hex as Microsoft writes it.
- Each function names the capability it needs in `using`, as every function outside the program does, so a test never reaches one.
- The library is written as its file is named, with its extension, as in `"ntdll.dll"`. Two directories may declare the same function, but only with the same types.
- A Linux build that reaches a call to one of these functions is refused, as a Windows build refuses `raw_kernel_call`.
