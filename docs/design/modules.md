# The qdx tool and libraries

Status: not built. The module system and `embed`, the earlier steps of this design, are built and documented under `docs/content/`, along with the reasons for them. What remains is below.

## Requirements

In order of importance, unchanged from the module system:

1. Name collisions must be impossible, not merely reported.
2. The model must suit coding agents first and people second.
3. It must cost few tokens.
4. It must keep the file tree clean.

## Left over from the module system

These messages work but could say more:
- **`did you mean`:** not yet suggested for world-generated or program-root `pub` names, or for bare types.
- **Duplicates:** a name declared twice in one directory does not name the place of the first declaration.
- **`@path`:** messages print it even when the short name alone would not collide.

## The qdx commands

### Commands

```text
qdx run <program> [-- <argument>...]   build in memory and run
qdx build <program> -o <output>        build an executable
qdx test [<root or directory>]         run test declarations, the whole workspace when none is given
qdx clean                              remove build outputs, keep build/libs/
```

`--profile-regions` works with `run` and `build` as today. With `qdx build`, the compiler builds itself as an ordinary program: `qdx build compiler -o build/qdx1`.

### Tests

Designed in `testing.md`.

### Tasks particular to this repository

`build.qdx` becomes a root named `tasks/`, an ordinary program, in the pattern Rust projects call `xtask`:

```text
tasks/
  main.qdx            picks the task from its first argument
  bootstrap.qdx       the three compiler stages, the byte-for-byte check, the reseed
  docs.qdx            the code blocks in docs/content and the names in library.md
  suite.qdx           the harness that runs the compiler suite's cases
  cases/              the cases, as .case files, as docs/content/tools.md describes
```

`bootstrap/qdx run tasks -- check` and `bootstrap/qdx run tasks -- seed` replace `bootstrap/qdx run build.qdx [-- seed]`. The qdx tool knows nothing about `tasks`.

The cases and their harness already exist, in `tasks/cases/` and `build.qdx`. Moving `build.qdx` into `tasks/` takes the harness with it.

## Libraries

### Commands

```text
qdx get <name> <source>   copy a library into build/libs/<name>/ and pin it in qdx.lock
qdx update <name>         move a pinned library to the source's current state
qdx verify                check every library in build/libs/ against its pin
```

- `qdx build`, `run` and `test` fetch any library that is pinned but missing, then verify it before compiling.
- A library is one root, kept in `build/libs/<name>/`. Its code addresses itself with its own name, `@engine/...`, so it works wherever it is placed.
- One version of a library per workspace. A second, incompatible version is a different library with a different name, such as `engine2`. There is no version solver.
- Two libraries cannot share a name, because two roots cannot. A library named like a top-level directory is refused: `library 'engine' in qdx.lock has the same name as the directory engine/`.
- An agent finds a library's definitions as it finds any others: `rg "pub fn step" build/libs/engine/physics/`.

### `qdx.lock`

- One file at the workspace root, committed, and written only by the tool.
- One line per library, sorted by name: `<name> <source> <revision> <hash>`.
- The hash covers the library's files in path order, so any change to a fetched library is caught.
- Dependencies are not listed. They are the addresses in the code.

### Not included

- No hand-written manifest. It would repeat what the addresses already say.
- No central registry at first. Sources are explicit, so a mistyped or invented library name cannot fetch someone else's code.
- No build scripts and no optional features. Builds stay deterministic.

## Open questions

1. Remote sources. A local path can be copied with what qdx has today. A git or https source needs the network, and https needs TLS. The in-house rule allows only operating-system interfaces, so either qdx implements these itself, which is large, or the first version takes local paths only. Proposal: local paths only until a real library needs more.
2. The hash in `qdx.lock` must resist tampering, so it must be a cryptographic hash, which `std` would have to implement. Proposal: SHA-256 in `std`, written and tested before the libraries step.
3. Whether a library can declare the oldest compiler it works with. Not needed until libraries come from outside this repository.

## Order of work

1. The commands and tests, in the order given in `testing.md`. `build.qdx` becomes `tasks/`.
2. Libraries.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each.
