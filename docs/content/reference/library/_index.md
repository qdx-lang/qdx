---
title: The library
weight: 2
---

These pages list the functions and types qdx comes with. Some are provided by the compiler, and the rest are ordinary qdx source in `std/`.

- **The modules every program has** are part of the language, with a directory for each topic, such as `std/math/` for numbers, `std/ops/` for operators and `std/fmt/` for writing values as text. Their `pub` names are always written bare, because the prelude, the list of everyday names in `std/src/prelude/prelude.qdx`, says which directory each one is in. A built-in's name cannot be declared again, but a name of the prelude can, in which case a program's own declaration wins in its directory.
- **Every other directory of `std/`** is an ordinary module whose names carry their addresses, such as `read_file@std/os(path)`, `run_program@std/os/exec(...)`, `data.sha256@std/crypto/sha256()` and `page_size@std/arch`. It is loaded only when a program addresses it.

What a library's files declare without `pub` is private to its directory.

A function whose first parameter is the value it works on is called with a dot, and its row shows it that way: `text.starts_at(part: string, at: i64)` is called as `"qdx".starts_at("d", 1)`. Every other function is called with its arguments in brackets, as its row shows. See [calls with `self`]({{< relref "/reference/language/functions#calls-with-self" >}}).
