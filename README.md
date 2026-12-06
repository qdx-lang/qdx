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
| `compiler/` | Self-hosted qdx compiler, one directory per stage and tool (`source`, `lex`, `parse`, `resolve`, `check`, `ir`, `codegen`, `report`, `workspace`, `test`, `bench`). |
| `core/` | Core language vocabulary (`arguments`, `bytes`, `cases`, `compare`, `encoded`, `function`, `hashed`, `integer`, `io`, `list`, `map`, `maybe`, `note`, `report`, `result`, `shown`, `simd`, `stop`, `vec`), independent of any OS, with machine constants in `core/machine/`. |
| `std/` | Standard libraries. The root provides bare output functions (`print`, `print_error`, `put`), and addressed libraries sit below it (`std/bench`, `std/cli`, `std/crypto/blake3`, `std/crypto/sha256`, `std/io`, `std/os/linux`, `std/process`, `std/sys/clock`, `std/sys/fs`, `std/sys/process`, `std/testing`). |
| `engine/` | Engine code for fixed-point arithmetic. Worlds and entities are built into the language. |
| `benches/` | Standalone benchmark programs run with `qdx bench`. |
| `examples/` | Sample qdx programs. |
| `tasks/` | The repository's build program for the bootstrap check, tests and documentation checks. |
| `tasks/cases/` | The compiler suite, with one `.case` file per language rule holding a program and its expected compiler behavior. Tests of library code sit next to that code as `test` declarations. |
| `docs/content/` | Documentation source. |

## Documentation

- Read online at <https://qdx.recregt.com>
- All pages in [one plain file](https://qdx.recregt.com/qdx.md)
