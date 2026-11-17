# quadx

A deterministic game engine driven from the command line, and **qdx**, the programming language it is written in. The compiler, the standard library and the build program are all written in qdx, and the repository builds itself on Linux x86-64 from one committed binary (`bootstrap/qdx`) with no external dependencies.

## Quick start

Build the compiler from source (three stages, verified byte-for-byte) and run the full test suite:

```sh
bootstrap/qdx run build.qdx
```

Run the example program:

```sh
bootstrap/qdx run examples/scores -- examples/scores/scores.txt
```

Or compile a program directory or file to a standalone executable:

```sh
bootstrap/qdx examples/scores -o scores
```

## Repository

| Path | Contents |
| --- | --- |
| `bootstrap/qdx` | Prebuilt compiler binary used to build the compiler from source. |
| `compiler/` | Self-hosted qdx compiler, one directory per stage (lexer, parser, module resolver, type checker, x86-64 codegen). |
| `std/` | Standard library (`bytes`, `list`, `map`, `maybe`, `io`, `process`), with the Linux layer in `std/sys/`. |
| `engine/` | Engine code (fixed-point arithmetic; worlds and entities are built into the language). |
| `examples/` | Sample qdx programs. |
| `tests/` | Accept, reject, engine and module tests. |
| `build.qdx` | Build, bootstrap-check, test and documentation runner. |
| `docs/content/` | Documentation source. |

## Documentation

- Read online at <https://qdx.recregt.com>
- All pages in [one plain file](https://qdx.recregt.com/qdx.md)
