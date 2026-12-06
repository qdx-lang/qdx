---
title: Bootstrapping
weight: 3
---

The compiler is written in qdx, so compiling it needs a compiler. The repository carries one, already built, as `bootstrap/qdx`. It is the only file in the repository that is not source.

The build makes three compilers from the same source, each with the command `<compiler> build compiler -o <output>`. Each compiler reads `core/` and the standard library in `std/` from the directory above its own, so a seed knows only the libraries its source knew. The table gives each build in turn.

| Built | By | Meaning |
| --- | --- | --- |
| `build/qdx1` | `bootstrap/qdx` | The new source, compiled by the old compiler. |
| `build/qdx2` | `build/qdx1` | The new source, compiled by the new compiler. |
| `build/qdx3` | `build/qdx2` | The same again. |

`qdx2` and `qdx3` must be identical. If the new compiler cannot reproduce itself, the build stops. `qdx1` may differ, because the old compiler may generate code differently from the new one.

**Changing the language takes two steps.** The bootstrap compiler has to be able to compile the compiler's own source, so the compiler cannot start using a feature in the same change that adds it. To add something the compiler or the library will use:

1. Add the feature to the compiler, without using it anywhere in `compiler/`, `core/` or `std/`. Build, reseed, commit.
2. Use it. Build, reseed, commit.

Removing a feature goes the other way: stop using it and reseed, then remove it and reseed. A feature that only other programs will use needs one step.

**If the binary is lost.** The git tag `ocaml-seed` marks the last commit at which the compiler could be built without itself, from an earlier version written in OCaml. Building from there and walking forward through the commits, reseeding at each, recovers it. This has never been tried.
