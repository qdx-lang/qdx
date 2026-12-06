---
title: Names and modules
weight: 7
---

qdx has no import statements. Each directory is a module, and a name from another directory is written with that directory's path, so where a name comes from is visible wherever it is used.

## A directory is a module

All the `.qdx` files in one directory share their names. A file can call a function from another file in the same directory with no further writing. A declaration is private to its directory unless `pub` comes before it.

```text
arena/
  main.qdx         fn main() -> i64 { area@arena/shapes(box(width: 2, height: 3)) }
  shapes/
    shapes.qdx     pub union shape { circle(radius: i64), box(width: i64, height: i64) }
                   pub fn area(s: shape) -> i64 { ... }
```

`arena/shapes` is a module of its own, because it is a directory of its own. `main.qdx` reaches its public `area` by writing the directory's path after `@`.

## Names with an address

A name with an address is found in that directory and nowhere else. The standard libraries are directories too, so their names are written the same way.

```qdx
fn main() -> i64 {
  print("abc".sha256@std/crypto/sha256().hex_of() ++ "\n")
}
```

```output
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
```

A name written with no address is looked up in the file's own directory, then in `core`, which is part of the language, then in the files directly in `std/`. A name that is in none of them is refused, even when some other directory declares it.

```qdx
fn main() -> i64 {
  let text = read_file("notes.txt");
  0
}
```

```error
2:14: error: unknown function 'read_file'
```

`read_file` lives in `std/io`, so it is written `read_file@std/io`.

## Why addresses

Every use of a name says where its definition is, so one search finds it. Adding a call never touches the top of a file, and two directories can use the same name without a clash. No two directories may depend on each other, so the directories of a program always form layers.

A function declared in the same directory as its `self` type is called with a dot and needs no address, because it is found from the type of the value before the dot. [Names and modules]({{< relref "/language/modules" >}}) in the reference has the exact lookup order.
