# Fuzzing, what is left (`T5`)

Status: 26 December 2026. The engine `std/test/fuzz` is built and documented in `docs/content/reference/library/testing.md`, and the compiler's fuzzer in `docs/content/internals/building.md`. The rest is a draft. It is also the base of `T3` in `testing.md`.

## Where fuzzers live

`fuzz/` stands beside `src/`, as `cases/` does, and so does `bench/`. The folder has the name of its command, and its place is fixed, as every place in `manifest.md` is.

| Folder | Holds | Command |
| --- | --- | --- |
| `src/` | The code and its unit tests | `qdx test` |
| `cases/` | `.case` files | `qdx test --cases` |
| `bench/` | Benchmarks, a directory for each | `qdx bench` |
| `fuzz/` | Fuzzers, a directory for each | `qdx fuzz` |

- **A program in `bench/` or `fuzz/` belongs to the project around it** and has no `qdx.json` of its own.
- **It uses the project from outside,** as a case does, so it reaches only what is `pub`. It may use the libraries only for tests.
- **Nothing in `src/` can use it,** and `qdx add` does not copy it, so it adds nothing to a program or a library.
- **The root of a workspace may have both folders** for programs that belong to no single member. The benchmarks and fuzzers of this repository stay there, since most of them test `std`, which is not a member.

Until the manifest is built, `bench/` and `fuzz/` are plain folders at the root and commands are given their path.

## `qdx fuzz`

Built into `qdx`, beside `test` and `bench`, so nobody installs a second tool and it always fits the engine in `std`. It finds the fuzzers of a project, runs them on several cores for as long as asked, takes a seed to repeat, and reports the smallest failure. It knows the name of every fuzzer, so it refuses `--repeat` with a name that none has, which a fuzz program on its own cannot tell. By the average size of the compiler's code it adds about 2% to the binary. It is built last, once two or three fuzzers have shown what it needs.

## Left out

- **A tool in a repository of its own.** It would have to be installed, and could fall out of step with `std`.
- **The compiler's fuzzer in `tasks/`,** which is meant to shrink, or in `compiler/`, where every user would carry it.
- **`.#fuzz` for a second tool.** `qdx-store` uses `.#name` for what a project's `build.qdx` calls `name`.

## Order of work

1. A comparison of a loop with a function that calls itself, in `fuzz/compiler`.
2. A fuzzer for `std/encoding/json` and one for `Vec` against `List`.
3. `qdx fuzz`.
4. Tests with generated parameters (`T3`), which need a decision on syntax.
