---
title: Modules
weight: 7
---

Messages about names from another directory and about the directories themselves.

## ... is not pub

```qdx
fn main() -> i64 { create_file@std/os("out.txt", mode_plain@std/os) }
```

```error
'create_file' in std/os is not pub
```

The name exists in that directory, but only for that directory's own files. Mark the declaration `pub` if other directories should use it.

A dot call with an address finds the function for the type of its value, so the message names that type when only the function for it is private, as in `'size' for 'strip@sizes' in sizes is not pub`.

## ... is part of the language, so it takes no address

```qdx
fn fed[H: Hasher@std/hash](state: H) -> H { state }

fn main() -> i64 { 0 }
```

```error
'Hasher' is part of the language, so it takes no address, as in Hasher
```

The name is in the prelude, the list in `std/prelude/`, as part of a module every program has, and such a name is always written bare. A directory that declares the same name uses its own in its own code.

## ... is not declared in ...

```qdx
fn main() -> i64 { read_lines@std/os("a.txt").len() }
```

```error
'read_lines' is not declared in std/os
```

The directory in the address has no such name. Search it for the declaration: `pub fn read_file`.

## no root ... in this workspace

```qdx
fn main() -> i64 { step@nowhere/physics(1) }
```

```error
no root 'nowhere' in this workspace
```

An address is a path from the workspace, the directory the compiler runs in, and its first part must be a directory there. Run the compiler from the workspace, and check the spelling. `build` is never a root.

## no directory ... in ...

```qdx
fn main() -> i64 { step@std/nowhere(1) }
```

```error
no directory 'nowhere' in std
```

The root exists, but the rest of the path does not lead to a directory.

## ... is neither a directory nor a .qdx file

```text
'game.txt' is neither a directory nor a .qdx file
```

`qdx build`, `qdx run` and `qdx test` take a directory or one source file ending in `.qdx`.

## an address is a directory path of lowercase names

```qdx
fn main() -> i64 { step@Engine(1) }
```

```error
an address is a directory path of lowercase names after '@', as in step@engine/physics
```

Each part of an address starts with a lowercase letter and holds lowercase letters, digits and `_`. No space comes between the name, the `@` and the path.

## ... is pub, but uses the private type ...

```qdx
record Secret { code: i64 }

pub fn opened() -> Secret { Secret(code: 7) }

fn main() -> i64 { opened().code }
```

```error
'opened' is pub, but uses the private type 'Secret'
```

Another directory could call `opened` but could not name what it returns. Mark the type `pub` too, or keep the function private. The fields of a `pub opaque` type may use private types, because no other directory sees them.

## directories depend on each other

Say three directories `cycle_a`, `cycle_b` and `cycle_c` use each other in a circle, where `a` calls a function of `b`, `b` uses a record of `c`, and `c` calls a function of `a`. A program that uses `start@cycle_a` is refused with:

```text
directories depend on each other:
cycle_a uses 'step' from cycle_b at cycle_a/a.qdx:1:35
cycle_b uses 'carry' from cycle_c at cycle_b/b.qdx:5:1
cycle_c uses 'finish' from cycle_a at cycle_c/c.qdx:3:40
```

No directory may depend on itself, directly or through others. Each line names one use that makes a step. Move what both sides need into a directory of its own that both use, or move the declarations into one directory.

## packages cannot use each other in a circle

Say a workspace has two packages `a` and `b`. `a/x` calls a function of `b/p`, and `b/p` calls a function of `a/y`. No directory depends on itself here, but the two packages need each other. The program is refused with:

```text
packages cannot use each other in a circle, and these do
a uses 'two' from b at a/src/x/x.qdx:1:23
b uses 'three' from a at b/src/p/p.qdx:1:23
```

Each line names one use that makes a step. Move what both packages need into a third package that both use, or move the declarations into one package. Uses in tests count as well.

## expected 'fn', ... after 'pub'

```qdx
pub let answer = 42

fn main() -> i64 { 0 }
```

```error
expected 'fn', 'record', 'union', 'const' or 'trait' after 'pub' but found keyword 'let'
```

`pub` goes only before a top-level declaration.
