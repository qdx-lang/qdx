---
title: Modules
weight: 6
---

## ... is not pub

```qdx
fn main() -> i64 { create_file@std/io("out.txt", mode_plain@std/io) }
```

```error
'create_file' in std/io is not pub
```

The name exists in that directory, but only for that directory's own files. Mark the declaration `pub` if other directories should use it.

A dot call with an address finds the function for the type of its value, so the message names that type when only the function for it is private, as in `'size' for 'strip@sizes' in sizes is not pub`.

## ... is part of the language in core, so it takes no address

```qdx
fn fed[H: hasher@core](state: H) -> H { state }

fn main() -> i64 { 0 }
```

```error
'hasher' is part of the language in core, so it takes no address, as in hasher
```

A name in `core` is always written bare. A directory that declares the same name uses its own in its own code.

## ... is not declared in ...

```qdx
fn main() -> i64 { read_lines@std/io("a.txt").len() }
```

```error
'read_lines' is not declared in std/io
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
record secret { code: i64 }

pub fn opened() -> secret { secret(code: 7) }

fn main() -> i64 { opened().code }
```

```error
'opened' is pub, but uses the private type 'secret'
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

## expected 'fn', ... after 'pub'

```qdx
pub let answer = 42

fn main() -> i64 { 0 }
```

```error
expected 'fn', 'record', 'union', 'component', 'world', 'const' or 'trait' after 'pub' but found keyword 'let'
```

`pub` goes only before a top-level declaration.

## is declared in core, so the root of std cannot declare it too

```text
std/stop.qdx
  pub fn panic(message: string) -> never { raw_stop(message) }
```

```text
error: 'panic' is declared in core, so the root of std cannot declare it too
```

A bare name is looked up in `core` before the root of `std`, so a `pub` name there that repeats one in `core` would never be found. Give it another name, or move it into a subdirectory of `std`, where its address keeps it apart.
