# Project Manifest, Module Roots and Reproducible Builds

Status: step 1 of the order of work is built, 14 December 2026, and documented in `docs/content/reference/library/json.md`. The rest is a draft. On 2 January 2027 `compiler/` became a folder of packages (`packages.md`), and circles between packages were forbidden. It removes the duality between workspace directories and `build/libs/`, introduces a mandatory `qdx.json` manifest with a `src/` source root, and closes the remaining gap in bit-for-bit reproducible builds by pinning the compiler itself.

## Requirements

In order of importance:

1. **One uniform project model.** Every project and library has a manifest and a source root; there is no split between "manifest projects" and "manifest-free workspaces".
2. **AI-first, strict and schema-verifiable.** Formats must have zero syntactic ambiguity for coding agents and standard tooling.
3. **Clean separation between logical addresses and physical layout.** Directory layout (`src/`, `target/libs/`, `vendor/`) is configuration, never part of a `@module` address.
4. **Bit-for-bit reproducible builds.** Given the same sources, `qdx.lock` and `--target`, any machine on any OS produces the exact same executable, byte for byte.
5. **Explicit over implicit.** Configuration, library pins and compiler identity are visible in files checked into the repository.

## Manifest (`qdx.json`)

Every qdx project and library has a `qdx.json` file at its root.

- **Format:** Standard JSON (RFC 8259). Coding agents read and edit standard JSON with near-zero syntax error rate, existing tools (`jq`, editors, CI) parse it directly, and a published JSON Schema (`qdx.schema.json`) enables validation and completion. Comment syntax is not needed in the current design.
- **General-purpose `std/encoding/json`:** Parsing and serialization live in `std/encoding/json` as a full, reusable RFC 8259 standard library module for all qdx programs, not a minimal manifest-only parser hidden inside `compiler/`. Both `qdx.json` and `qdx.lock` are built on top of `std/encoding/json`, so adding manifest support also gives the language a complete standard JSON library (general JSON value type, strict RFC 8259 parsing with duplicate-key rejection, and deterministic formatting).
- **Numbers in JSON:** A JSON value keeps a number as the text it was written with, so large whole numbers lose no digits and writing the value back gives the same text. `as_i64` and `as_f64` read it, and give an error when it is not a whole number or does not fit, as `1e999` does not fit an `f64`. `qdx.json` and `qdx.lock` hold no numbers themselves.
- **Mandatory:** Every `qdx check`, `build`, `run`, `test`, `add`, `update` and `verify` operates against a `qdx.json`.
- **Scaffolding:**
  - `qdx new <name>` creates a new directory `<name>/` containing `qdx.json`, `qdx.lock` (pinned to the running compiler's hash), and `src/main.qdx`.
  - `qdx init` initializes the current directory with `qdx.json`, `qdx.lock`, and `src/main.qdx` (without overwriting existing files).
- **No name needed inside a project:** `qdx check`, `build`, `run` and `test` without a program name use the project of the current directory, so a first program is `qdx new hello && cd hello && qdx run`. A single `.qdx` file outside a project cannot be built or run.

### Fields

```json
{
  "$schema": "qdx.schema.json",
  "name": "scores",
  "libs": "target/libs"
}
```

- `$schema` *(optional)*: Ignored at compile time; lets editors and agents validate `qdx.json` against the published schema.
- `name` *(required)*: The package's module root name (lowercase letters, digits, underscores; cannot be `std`). It is the only name other packages use and may differ from the folder, so the package in `compiler/abi` can be called `qdx_abi`. Because build outputs live under `target/` and logical addresses are decoupled from physical directories, `build` is not reserved.
- `version` *(optional)*: One to four numbers between dots, each at most 65,535, as the `version` note of `main` takes today.
- `libs` *(optional, default `"target/libs"`)*: Physical directory where pinned external libraries are copied. Changing this to `"vendor"` or `"deps"` moves where libraries live on disk without changing any code.

The compiler writes `name` and `version` into every program it builds, as the version details of a Windows file and the package metadata of a Linux one. Without a `version` only the name is written. The `name` and `version` notes of `main` then leave the language, so there is one place for both. A Windows program without them is more likely to be taken for malware. Defender flagged one of the repository's own test programs on 25 December 2026 and no longer did once it had a name and a version.

Every package's source code always lives in `src/`, its cases in `cases/`, its benchmarks in `bench/`, its fuzzers in `fuzz/`, and build outputs/caches live in the fixed `target/` directory. `qdx bench` and `qdx fuzz` without a path run the programs of the current project, as `qdx test` does. `fuzzing.md` describes `bench/` and `fuzz/`. `testing.md` describes cases, `qdx test --cases` and the list of libraries only for tests, which `qdx.json` holds.

`qdx clean` removes build outputs under `target/` while preserving the configured `libs` directory (if it sits inside `target/`).

### Workspaces (monorepos)

A repository containing multiple programs or libraries (such as `qdx` itself with `compiler/`, `examples/`, and `tasks/`) uses a root `qdx.json` with `"members"`:

```json
{
  "$schema": "qdx.schema.json",
  "libs": "target/libs",
  "members": ["compiler/*", "tasks", "examples/*"]
}
```

- **Virtual workspaces only:** A workspace root `qdx.json` declares `"members"` (and optionally `"libs"`) and does not declare `"name"` or have its own `src/`. It may have `bench/` and `fuzz/` for programs that belong to no single member. Every package is an explicit member directory holding its own `qdx.json` (`name`) and `src/`. An entry in `"members"` may end with `/*` (e.g. `"pkgs/*"`, `"cmd/*"`, `"examples/*"`) to include every direct subdirectory containing a `qdx.json`, sorted alphabetically.
- **Single lockfile and `<libs>/`:** The workspace root owns the single `qdx.lock` and `<libs>/` directory shared by all members, so every member builds with the same pinned compiler and external library set.
- **No name collisions:** Two workspace members cannot share the same `"name"`, and a member's `"name"` cannot collide with a pinned external library in `qdx.lock`; both are rejected as errors.
- **Direct sibling resolution:** Members in the same workspace resolve each other directly from each member's `src/` directory without copying into `<libs>/` or pinning in `qdx.lock`. External libraries (outside the workspace) still go through `qdx add`, `<libs>/`, and `qdx.lock`.
- **No circles between packages:** If `qdx_ir` uses `qdx_checked`, then `qdx_checked` can use nothing of `qdx_ir`, neither directly nor through a third package. The error names each package on the way round and one place where it uses the next. Tests count as well. The rule for directories does not cover this, since two packages can use each other through different directories without a circle among the directories.
- **Nothing to declare:** A package does not list the members it uses. The addresses in its source say it, so the list cannot be wrong.
- **`pub` is visible to every package.** A word for declarations that only their own package sees is left out. It can be added later without changing a program.
- **Dual executable + library packages:** A package containing `src/main.qdx` can simultaneously be built as an executable and imported as a library (`@<name>/...`) by sibling members or external projects. Because `qdx` checks and compiles only declarations reachable from the importing program's own `main`, the library package's `main()` is ignored and never collides.
- **External `qdx add` of a workspace member:** When another repository runs `qdx add` on a member of a workspace, `qdx` also fetches and pins any sibling workspace members that member references as transitive dependencies.
- **Running from root or inside a member:**
  - From the workspace root: `qdx check` checks all members and `qdx test` runs tests across them; `qdx build <member>` and `qdx run <member>` target that member; `qdx verify` checks the shared `qdx.lock`.
  - From inside a member directory: `qdx` walks up parent directories to find the enclosing workspace `qdx.json` (whose `"members"` lists this directory). `qdx check`, `build`, `run` and `test` target the current member while reading `qdx.lock`, `<libs>/` and sibling members from the workspace root. `qdx add`, `update` and `remove` always operate on the workspace root's `qdx.lock` and `<libs>/` so no duplicate lockfile is created inside a member.

### Checking a project (`qdx check`)

`qdx check` answers whether all the code of a project is valid. A build checks only what `main` reaches, and `qdx test` only the directories that have tests, so a directory with neither can stay broken unseen, as `std/function` did until 24 December 2026.

- **What it checks:** every declaration in every directory under the `src/` of each member it covers, whether or not anything uses it. That includes generic functions, `impl`s, the bodies of tests and the branches for every OS. It writes no executable and runs nothing.
- **What it reports:** every error the compiler finds in each directory, and not only the first line. An error in one directory does not hide those of another that does not use it. Reading the source and resolving names still stop at the first mistake in a directory, and going on after one is a separate change that would serve `qdx build` as well.
- **Pinned libraries:** only the parts the project uses are checked, since the rest cannot be fixed from the project that pins it.
- **Exit status:** 0 when everything is valid, and 1 otherwise.
- **`--unused`:** also lists each function that is not `pub` and that no `main`, `pub` function, `impl` or constant reaches on any OS. A function that only tests reach is listed too, since tests are not a use of it. A `pub` function never is, because another project may call it. The command exits with 1 when it lists any. Without the flag unused code is not mentioned.
- **`qdx test` runs only unit tests**, `qdx test --cases` runs the cases, and `tasks -- check` runs both.

### Library commands

- `qdx add <source>` copies the library's `source` tree into `<libs>/<name>/`, reads its `qdx.lock` (if any) to fetch and pin its transitive dependencies automatically, and writes the updated `qdx.lock`. If a transitive dependency conflicts with an already-pinned library of the same name and different hash, `qdx add` fails with a clear error rather than silently overwriting it.
  - A folder is always written as a path, as `../engine` or `./engine`. A source with no path, as in `qdx add engine`, is kept for a registry, so adding one later does not change what an existing command does. Until then it is an error that says to write `./engine` for a folder.
- `qdx update <name>` re-copies a pinned library (and refreshes any transitive dependencies it brings) from its source and updates `qdx.lock`.
- `qdx update --compiler` updates the `"compiler"` hash in `qdx.lock` to the running `qdx` binary's identity (`--compiler` is a flag, so a library can be called `compiler`).
- `qdx remove <name>` deletes `<libs>/<name>/` and removes the entry from `qdx.lock`.
- `qdx verify` checks the compiler hash and every pinned library in `<libs>/` against `qdx.lock`, and the installed `std/` against the running `qdx`.

## Lockfile (`qdx.lock`)

`qdx.lock` uses the same strict JSON format as `qdx.json` so the toolchain has one format and one parser (`std/encoding/json`), source paths may contain spaces, and duplicate library entries are rejected on parse. It is written only by `qdx` with sorted keys, 2-space indentation, and a trailing newline.

```json
{
  "compiler": "9a6d5f944700bfdcc0144e702c702d293903d873d96d0596e19685623027e0b9",
  "libs": {
    "qdx_ir": {
      "source": "../qdx/compiler/ir",
      "revision": null,
      "hash": "9a6d5f944700bfdcc0144e702c702d293903d873d96d0596e19685623027e0b9"
    }
  }
}
```

## Module resolution and root rules

Previously, module addresses resolved against workspace top-level directories first and `build/libs/<name>/` second, creating a duality where local code lived at the repo root while libraries lived under a hard-coded `build/libs/` prefix. With `qdx.json`, both follow one rule: **the manifest maps logical roots to physical directories**.

- **Logical addresses never include `src` or `libs`.**
  - A file at `src/physics/body.qdx` in package `engine` is addressed as `@engine/physics`, never `@src/physics`.
  - A file directly in `src/` belongs to the root of its package, so `src/layout.qdx` in package `qdx_abi` is addressed as `@qdx_abi`.
  - A file at `<libs>/qdx_ir/tree/nodes.qdx` is addressed as `@qdx_ir/tree`, never `@build/libs/qdx_ir/tree`.
- **Clean workspace root:** Non-source directories at the repo root (`docs/`, `cases/`, `bench/`, `fuzz/`, `scripts/`, `README.md`, `flake.nix`) are outside `src/` and can never collide with module names.
- **Clean library copies:** `qdx add <source>` reads the library's `qdx.json`, discovers its `name`, and copies only its `src/` tree into `<libs>/<name>/`. Repository-level files (`README.md`, `docs/`, `flake.nix`, tests outside `src/`) are not copied or hashed into `qdx.lock`.
- **One name everywhere:** A library is called by the `name` in its own `qdx.json`, both in its own files and in every project that uses it. A library whose name is already taken, by the project, a workspace member or another pinned library, is refused by `qdx add`. Pinning a library under another name is left out because such clashes are rare, and it can be added later as an optional field in `qdx.lock` without changing existing projects.

## The packages of the compiler

`compiler/` is a folder of packages and no package itself, as in `rustc`.

```
qdx.json                       "members": ["compiler/*", ...]
compiler/abi/qdx.json          "name": "qdx_abi"
compiler/abi/src/storage.qdx   addressed as @qdx_abi
compiler/qdx/src/main.qdx      the program
```

A package is called `qdx_` and the name of its folder, so nothing is addressed through `@compiler` any more. The program is called `qdx`. Each package is designed in `packages.md`. Tools built on `@compiler/...`, such as `qdx-ir`, name the packages they use. A project cannot be called `qdx_ir` and use the package `qdx_ir`, since a name is taken once.

## Bit-for-bit reproducible builds

Tools like Cargo pin dependency hashes in `Cargo.lock` but do not pin the compiler itself, and depend on external linkers and system libraries that vary across machines. Because `qdx` emits x86-64 machine code and ELF/PE executables directly with no external linker or LLVM dependency, `qdx` can guarantee true bit-for-bit reproducibility at the toolchain level.

### Pinning the compiler

- **Compiler identity:** When `qdx` is built, the SHA-256 hash of its own `compiler/` + `std/` source tree is embedded into the compiler binary as a constant (`compiler_hash`).
- **Cross-OS identity:** Using the source-tree hash rather than the host binary's file hash ensures that a Linux `qdx` and a Windows `qdx.exe` built from the same qdx revision share the exact same compiler identity and produce identical outputs for a given `--target`.
- **Locking in `qdx.lock`:** `qdx.lock` records the `"compiler"` hash alongside pinned library hashes.
  - If the active `qdx` binary's `compiler_hash` does not match `qdx.lock`, `qdx build`, `run`, `test` and `verify` fail immediately with an error instead of silently producing a different binary. The error names the command that moves the project, as in `this project is pinned to another qdx, so run qdx update --compiler to move it to this one`. A warning was considered and left out, since the same lockfile could then give two different programs.
  - Moving a project to a newer compiler is always explicit via `qdx update --compiler`.
- **Checking `std/`:** `qdx` reads `std/` from the folder installed beside it, so an edited file there changes what a project builds to while `compiler_hash` stays the same. That is expected, since the library is part of the sources, but it should be possible to find out. The binary therefore also embeds a hash of `std/` alone, and `qdx verify` hashes the folder and reports when it differs, with `std/ is not the one this qdx was built with, so install qdx again`.
  - Builds do not check it. A check on every build would need an exception for work on `std/` itself, and a reseed before any other project could be built with a changed library.
  - The folder stays plain files, as in Rust, Go and Zig, so that people and coding agents can read and search the library. Embedding it in the binary was considered and left out for that reason.

### Determinism invariants

To guarantee `(sources + qdx.lock + Target) -> identical executable bytes`:

1. **Sorted filesystem traversal:** Every directory scan (`workspace`, `libs`, tests) sorts entries before reading or hashing.
2. **No host paths in outputs:** Diagnostics, panic locations, embedded metadata and debug/symbol paths (including `.pdb` references) use project-relative paths only.
3. **No timestamps or randomness:** Fixed/zeroed header timestamps (e.g. PE `TimeDateStamp`), deterministic `std/hash`, and fixed/explicit `layout_seed`.
4. **Explicit target:** Reproducibility is defined per `--target`; host-defaulted builds are reproducible on identical targets and cross-builds (`--target x86_64-linux`) are bit-for-bit identical regardless of host OS.
5. **Output verification:** `qdx build --print-hash` prints the SHA-256 of the emitted executable so reproducible builds can be checked across machines in one command.

## Order of work

1. JSON in `std/encoding/json`. (Built.)
2. Introduce `qdx.json` (`name`, `version`, `libs`, and workspace `members`) with the fixed `src/` convention, JSON `qdx.lock`, `qdx new <name>`, `qdx init`, `qdx check`, `qdx remove <name>`, and update `compiler/workspace` and `compiler/libs` to read `libs` from `qdx.json` instead of hard-coding workspace root and `build/libs`. The same step moves the tests, since 769 of the 808 cases in `tasks/cases` and the 307 programs in `docs/content` are bare files today: `tasks/` puts each one in a project of its own (`qdx.json` and `src/main.qdx`) before running it, and the commands written in the cases change from `qdx run main.qdx` to `qdx run`. The runner of cases moves from `tasks/` into `qdx test --cases`.
3. Update `qdx add` and `qdx update` to read the target library's `qdx.json`, copy only its `src/` tree, resolve and pin transitive dependencies (including sibling workspace members) from its `qdx.lock`/workspace, and refuse a library whose name is already taken.
4. Build the packages of the compiler as `packages.md` designs them, from the lowest up, one at a time. The compiler writes the same programs before and after each one.
5. Embed the compiler's `compiler/` + `std/` SHA-256 hash and the hash of `std/` alone during bootstrap, enforce the first as a hard check in `qdx.lock` (with `qdx update --compiler`) and check the second against the installed folder in `qdx verify`, add `qdx build --print-hash`, and verify determinism invariants across Linux and Windows targets.
