# Modules, libraries and the qdx tool

Status: partially built, 17 November 2026. Steps 1 and 2 have landed and their rules are documented under `docs/content/`; Steps 3 and 4 remain unbuilt.

## Progress

| Step | Status | Notes |
| --- | --- | --- |
| Step 1: the module system | Built (17 Nov 2026) | Documented in `docs/content/language.md`, `errors.md`, `tools.md`, `library.md`, `patterns.md`, `engine.md`, `internals.md`, `differences.md`, `start.md`, and `status.md`. Minor diagnostic polish deferred: `did you mean` for world-generated/program-root `pub` names and bare types, duplicate-location wording, and omitting `@path` on non-colliding error messages. |
| Step 1b: layering | Built (17 Nov 2026) | No two directories may depend on each other, checked in the resolver. `std/sys` split from `std`, and the compiler split into one directory per stage with a separate checked tree. Documented in `docs/content/language.md`, `errors.md`, `library.md`, `internals.md` and `status.md`. |
| Step 2: `embed` | Built (16 Nov 2026) | Documented in `docs/content/language.md` and `errors.md`. `build.qdx` will switch to `qdx build compiler -o build/qdx1` in Step 3. |
| Step 3: the qdx commands, and tests | Not started | `qdx build`, `qdx test`, `qdx clean`, `test` declarations, and `build.qdx` -> `tasks/` remain to be built. |
| Step 4: libraries | Not started | `qdx get`, `qdx update`, `qdx verify`, `qdx.lock`, `build/libs/`, and SHA-256 in `std` remain to be built. |

## Requirements

In order of importance:

1. Name collisions must be impossible, not merely reported.
2. The model must suit coding agents first and people second.
3. It must cost few tokens.
4. It must keep the file tree clean.

What shaped the answers:

- Agents find code with grep, even when a language server is available. Grep works when one search lands on one definition. A model that needs a resolution rule worked out in the reader's head works against this.
- Wrong and missing imports are one of the most common faults in code agents write. A model with no import statements removes that class of fault.
- Most of an agent's tokens go into exploring and retrying, not into the text of the code. One search that settles a name saves more than shorter syntax does.

## Step 1: the module system

Built on 17 November 2026, and documented under `docs/content/`.

### The workspace and its roots

- The workspace is the directory the compiler runs in.
- Each top-level directory of the workspace is a root: a program or a library, named by its directory. `build/` and directories whose names start with `.` are not roots.
- A root's name is made of lowercase letters, digits and `_`, and starts with a letter. A top-level directory with any other name holds no qdx code.
- A library fetched by the tool is also a root (step 4). Its directory lives in `build/libs/<name>/`.

### Directories are modules

- All `.qdx` files in one directory share one namespace. A file has no header, no imports and no module line.
- A subdirectory is a separate module. Nesting means nothing beyond grouping.
- A name declared twice in one directory is an error at the second declaration.

### Visibility

- A top-level declaration is private to its directory unless it is marked `pub`.
- `pub` goes before `fn`, `record`, `union`, `const`, `component` and `world`.
- The fields of a `pub` record and the cases of a `pub` union are public with it. There is no visibility for single fields or cases.
- A world's generated functions and unions take the world's visibility.
- A `pub` declaration may not mention a private type in its parameters, its result or its fields. A value of a type the user cannot name would be unusable.

### Layering

- No two directories may depend on each other, directly or through others. A directory depends on another when it uses a name declared there, in a body, a signature or a field.
- The rule needs no declaration: the addresses already say every dependency, so the compiler finds a cycle from the code alone. A per-directory list of allowed dependencies was rejected, because it would repeat the addresses.
- The prelude and the world runtime are outside the rule, because a program cannot write their names.

### Names and addresses

A name is written bare or with an address.

- A bare name is looked up in exactly two places: the directory of the file, then `std`. The first match wins. The prelude's `list`, `nil` and `cons` come after `std`.
- A name from any other directory is written `name@root/path`, where `root/path` is the directory's path from the workspace, without a trailing `/`. It must be `pub` there.
- An address follows the name and comes before type arguments: `step@engine/physics(w)`, `body@engine/physics`, `pair@shapes[int, int]`.
- The lexer reads `@` and the path after it as one token. Each segment of the path is a root or directory name.
- A case in a `match` arm is found in the union being matched, so an arm never has an address.
- A record or case being made finds its name in the type its position expects, when there is one, so `circle(radius: 2)` needs no address where a `shape@shapes` is expected. With no expected type, a case from another directory needs its address.
- `std` is a root like the others. It is the only one whose public names can be used bare, and its private names are hidden like any root's.

Why collisions cannot happen:

- Two directories cannot collide, because every reference between them carries a path, and the file system keeps paths unique.
- A program cannot collide with `std`, because the file's own directory always wins. Adding a name to `std` can never break a program, and `std`'s version stays reachable as `name@std`.
- Two libraries cannot share a name, because two roots cannot.
- What remains is a duplicate within one directory, which one author causes and fixes in one place.

How an agent finds a definition:

- For `step@engine/physics`, `rg "pub fn step" engine/physics/` finds the one definition, or `build/libs/engine/physics/` for a fetched library.
- For a bare `step`, search the file's own directory, then `std/`.
- `rg -o "@[a-z0-9_]+" arena/` lists every root that `arena` depends on.

### Programs

- A program is a directory or a single file. `qdx run arena` compiles the directory `arena` and every directory its addresses reach. `qdx run tests/accept/x.qdx` compiles that one file.
- The program's directory must declare exactly one `fn main`.
- `std` always comes from the compiler. In this repository that is `std/`. The command line never lists library files.

### Errors

Each message names the place it is about. The wording is a proposal.

| Situation | Message |
| --- | --- |
| Address names a missing root | `no root 'engine' in this workspace` |
| Address names a missing directory | `no directory 'physics' in engine` |
| Name not declared at the address | `'step' is not declared in engine/physics` |
| Name declared but private | `'step' in engine/physics is not pub` |
| Bare name found nowhere | `unknown function 'step'` and, when exactly one other directory reachable from the program declares a `pub` one, `did you mean step@engine/physics?` |
| Duplicate in one directory | `'step' is already declared in engine/physics at engine/physics/a.qdx:3` |
| Private type in a `pub` signature | `'step' is pub, but its parameter uses the private type 'body'` |
| Case with no expected type | `unknown record or union case 'circle'; give the position a type, or write circle@shapes` |
| Fetched library named like a directory | `library 'engine' in qdx.lock has the same name as the directory engine/` |

### Inside the compiler

- Every declaration's identity becomes its directory and name, such as `engine/physics/step` and `std/map`. The symbol table keys by identity. A bare name tries the file's directory, then `std`, then the prelude. An address builds the key directly.
- Types take the same identity, so two private `point` records in different directories never meet in generic copies or region routines. Messages print the short name and add `@path` only when two printed names would be the same.
- Checking stays whole-program. Nothing about generic copies, regions, worlds or code generation changes beyond identity.

### What this removes

- The "taken names" entries in the changelog, and the list of helpers in `library.md`.
- The advice to start every name in a file with the same word.
- The `qdx-engine` kind of code block in the docs. A page that uses the engine writes `@engine` addresses like any program.

## Step 2: `embed`

```text
const prelude_source = embed("runtime/prelude.qdx")
```

Built on 16 November 2026, and documented in `docs/content/language.md` under Constants.

- `embed(path)` is allowed anywhere in a `const`'s value, and nowhere else. Its type is `bytes`, holding the file's contents when the program is compiled.
- The path is made of literals and constants. It is relative to the directory of the file that holds the `const`, and may not start with `/` or contain `..`.
- A missing file is an error: `cannot embed 'runtime/prelude.qdx': no such file`. A directory is one too.

This removes the generated `build/runtime_sources.qdx` and the escaping code that writes it. The compiler becomes an ordinary program: `qdx build compiler -o build/qdx1`.

## Step 3: the qdx commands, and tests

Status: not started.

### Commands

```text
qdx run <program> [-- <argument>...]   build in memory and run
qdx build <program> -o <output>        build an executable
qdx test [<root or directory>]         run test declarations, the whole workspace when none is given
qdx clean                              remove build outputs, keep build/libs/
```

`--profile-regions` works with `run` and `build` as today.

### Test declarations

```text
test "len counts the items of a list" {
  expect(len([[1], [2, 3]]) == 2)
}
```

- A test sits in the directory of the code it tests and sees that directory's private names.
- Its name is a bytes literal that states the rule it checks. Two tests in one directory may not share a name.
- Its body is a block. Its value is ignored.
- `qdx test` builds one program per directory that has tests and runs each test in its own process, so a failing test stops only itself.
- It prints a line for each failure and one summary line: `FAIL arena/physics/step.qdx:12: 'len counts the items of a list': expect: the condition is false at 14:3`, then `41 passed, 1 failed`. The exit status is 0 only when every test passed.
- A program built with `qdx build` or `qdx run` leaves its tests out.

### Tasks particular to this repository

`build.qdx` becomes a root named `tasks/`, an ordinary program, in the pattern Rust projects call `xtask`:

```text
tasks/
  main.qdx            picks the task from its first argument
  bootstrap.qdx       the three compiler stages, the byte-for-byte check, the reseed
  docs.qdx            the code blocks in docs/content and the names in library.md
  compiler_tests.qdx  the reject messages, programs that must stop, the command line
```

`bootstrap/qdx run tasks -- check` and `bootstrap/qdx run tasks -- seed` replace `bootstrap/qdx run std/*.qdx build.qdx [-- seed]`. The qdx tool knows nothing about `tasks`.

Tests that check behaviour inside a program move to `test` declarations. Today that is most of `tests/accept`. Tests about the compiler's own output, such as error messages and programs that stop with a message, stay data in `tasks/compiler_tests.qdx`'s suite, because they are not behaviour inside one program.

## Step 4: libraries

Status: not started.

### Commands

```text
qdx get <name> <source>   copy a library into build/libs/<name>/ and pin it in qdx.lock
qdx update <name>         move a pinned library to the source's current state
qdx verify                check every library in build/libs/ against its pin
```

- `qdx build`, `run` and `test` fetch any library that is pinned but missing, then verify it before compiling.
- A library is one root. Its code addresses itself with its own name, `@engine/...`, so it works wherever it is placed.
- One version of a library per workspace. A second, incompatible version is a different library with a different name, such as `engine2`. There is no version solver.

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
2. The hash in `qdx.lock` must resist tampering, so it must be a cryptographic hash, which `std` would have to implement. Proposal: SHA-256 in `std`, written and tested before step 4.
3. Whether `test` declarations should also be able to check that a program stops with a given message, so more of the compiler's suite can move into them.
4. Whether a library can declare the oldest compiler it works with. Not needed until libraries come from outside this repository.

## Order of work

1. The module system. One breaking change: the compiler, `build.qdx`, every test and every doc example move to it. `std` is linked by the compiler instead of named on the command line.
2. `embed`. The compiler's build stops generating files.
3. The commands and `test` declarations. `build.qdx` becomes `tasks/`. Behaviour tests move into `test` declarations.
4. Libraries.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each.
