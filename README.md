# quadx

A deterministic game engine driven from the command line, and **qdx**, the programming language it is written in. The compiler, the standard library and the build program are all written in qdx, and the repository builds itself on Linux x86-64 from one committed binary (`bootstrap/qdx`) with no external dependencies.

## Quick start

Build the compiler from source (three stages, verified byte-for-byte) and run the full test suite:

```sh
bootstrap/qdx run tasks -- check
```

Run the example program:

```sh
bootstrap/qdx run examples/scores -- examples/scores/scores.txt
```

Or compile a program directory or file to a standalone executable:

```sh
bootstrap/qdx build examples/scores -o scores
```

## Repository

| Path | Contents |
| --- | --- |
| `bootstrap/qdx` | Prebuilt compiler binary used to build the compiler from source. |
| `compiler/` | Self-hosted qdx compiler, one directory per stage (lexer, parser, module resolver, type checker, ANF IR, x86-64 codegen). |
| `core/` | Core language vocabulary (`compare`, `bytes`, `list`, `maybe`, `map`, `cases`, `io`, `shown`, `hashed`, `encoded`), with the Linux layer in `core/sys/`. |
| `std/` | Addressed standard libraries (`std/io`, `std/process`, `std/crypto/sha256`). |
| `engine/` | Engine code (fixed-point arithmetic; worlds and entities are built into the language). |
| `examples/` | Sample qdx programs. |
| `tasks/` | The repository's build program: bootstrap check, tests and documentation checks. |
| `tasks/cases/` | The compiler suite: one `.case` file per rule of the language, holding a program and what the compiler must do with it. Tests of library code sit next to that code as `test` declarations. |
| `docs/content/` | Documentation source. |

## Documentation

- Read online at <https://qdx.recregt.com>
- All pages in [one plain file](https://qdx.recregt.com/qdx.md)
