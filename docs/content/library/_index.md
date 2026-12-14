---
title: Library
weight: 4
---

These pages list the functions and types qdx comes with. Some are provided by the compiler. The language's vocabulary is in `core/` and the facts about the machine in `core/machine/`, while the standard libraries are in `std/` and under it, with Linux's own calls and numbers in `std/os/linux/`.

- **`core/`** is part of the language. It is ordinary qdx source added to every program, with a directory for each topic, such as `core/num/` for numbers, `core/cmp/` for comparing and `core/fmt/` for writing values as text. Its `pub` names are always written bare, because the prelude, the list of everyday names in `compiler/source/prelude.qdx`, says which directory each one is in. A built-in's name cannot be declared again, but a `core` name can, in which case a program's own declaration wins in its directory.
- **The root of `std/`**, the files directly in it, holds everyday names that need the OS, such as `print`. Its `pub` names are written bare, like `core`'s, and it is read only when a program names one of them.
- **The directories under `std/` and `core/machine/`** are ordinary modules whose names carry their addresses, such as `read_file@std/io(path)`, `run_program@std/process(...)`, `data.sha256@std/crypto/sha256()` and `page_size@core/machine`. They are loaded only when a program addresses them.

What a library's files declare without `pub` is private to its directory.

A function whose first parameter is the value it works on is called with a dot, and its row shows it that way: `text.starts_at(part: string, at: i64)` is called as `"qdx".starts_at("d", 1)`. Every other function is called with its arguments in brackets, as its row shows. See [calls with `self`]({{< relref "/language/functions#calls-with-self" >}}).
