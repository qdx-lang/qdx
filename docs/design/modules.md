# Libraries (`M1`, `M2`)

Status: open, revised 12 December 2026. The module system, `embed`, the qdx commands and `tasks/` are built and documented under `docs/content/`, along with the reasons for them. Libraries from local paths (`M1`) are built and documented under Libraries in `docs/content/tools/commands.md`, and a program in another workspace builds against `build/libs/compiler/` with `bundled_root@compiler/workspace` bound to its checkout. What remains is libraries fetched from GitHub (`M2`).

## Requirements

In order of importance, unchanged from the module system:

1. Name collisions must be impossible, not merely reported.
2. The model must suit coding agents first and people second.
3. It must cost few tokens.
4. It must keep the file tree clean.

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

### Sources

- **A local path**, copied with what qdx has today. A local path has no revision, so its line in `qdx.lock` has `-` there and is pinned by its hash alone.
- **A GitHub repository at a commit**, fetched as the tarball `github.com/<owner>/<repo>/archive/<commit>.tar.gz`, which redirects to `codeload.github.com`. GitHub serves only HTTPS, so qdx carries the one TLS path GitHub used when checked on 17 November 2026, which is TLS 1.3 with X25519 and ChaCha20-Poly1305 (GitHub also accepts AES-128-GCM). On top of that come HTTP/1.1 with redirects, gzip decompression and tar reading, and qdx supports no other host and no other TLS options.

### The compiler as a library

A tool that works on qdx programs, such as one that shows what an optimiser pass did to a function, is an ordinary program in its own repository, and it takes the compiler as a library. Go's `go/types`, C#'s Roslyn and TypeScript's compiler API work the same way. The compiler needs no bridge, no exchange format and no debugging flags for it, because the tool calls the compiler's functions and reads its values directly.

- The library is the `compiler/` directory of a qdx checkout, fetched with `qdx get compiler <checkout>/compiler` into `build/libs/compiler/`. Its code already addresses itself as `@compiler/...` and needs nothing but `core` and `std`, so it works there unchanged.
- Its interface is what is `pub`. `check_and_hash@compiler/check` goes from a program's directory to its checked and hashed program, `lowered@compiler/ir/lower` to the IR, and every pass is a function from `ir_program` to `ir_program`, so a tool can run the passes one at a time, keep the program before and after any of them, or apply one to some functions only. `optimised@compiler/ir` runs them all, `emitted_program@compiler/codegen/program` and `executable@compiler/codegen/exec` make the machine code, and every value shows itself with its derived `show()`.
- A tool becomes a `qdx` command the way Cargo's and Git's do. When `qdx` is given a command that is not its own, it runs `qdx-<command>` from `PATH` with the remaining arguments, so a tool installed as `qdx-ir` runs as `qdx ir`. `qdx` passes the tool nothing else, since the tool reads `core` and `std` from the checkout its compiler library comes from, which `qdx.lock` names, and those match that library where another checkout's would not.
- There is no separate stable interface. A tool pins the compiler by hash, so a change to the compiler reaches it only through `qdx update compiler`, and a change the tool did not expect then stops its build with a compile error instead of giving a wrong answer.
- A tool that needs a fact a pass works out but does not keep, such as why a parameter is not uniquely owned, gets a `pub` function in that pass that returns it. That is a change to the compiler's interface like any other, made with the compiler's tests.
- `core` and `std` come with the qdx that builds the tool, while the compiler library was written against the `core` and `std` of its own checkout. The two match when both come from the same checkout, which is how a tool is built while its compiler is being worked on.
- The compiler finds the `core` and `std` it puts into a program through the ambient `bundled_root@compiler/workspace`. `qdx` binds it to the directory beside the running executable or its parent that holds `core`, and a tool binds it to the checkout its compiler library comes from, as in `with bundled_root@compiler/workspace = "../qdx/" { ... }`. Every `pub fn` that loads a program lists it in `using`.

### Trust

Trust comes from the hash in `qdx.lock`, not from the connection. The hash is SHA-256 over the library's files in path order. TLS is used only because GitHub requires it, and the server's certificate is not checked, since that would need X.509 parsing and ECDSA over P-256 and P-384, roughly as much code as everything else together, and would break whenever GitHub changed certificate authorities.

- **Later fetches** of a pinned library must match its hash, so nothing on the network can change them.
- **The first fetch** is trusted as it arrives, and its hash becomes the pin. On a hostile network this one download is open to tampering. This is accepted.

## Open questions

1. Whether a library can declare the oldest compiler it works with. The compiler library makes this live, since it is written against the `core` and `std` of its own checkout. The first step takes no rule for it: a mismatch shows as a compile error when the tool is built, and the tool is built by the qdx of the checkout its compiler library comes from. A rule is worth having once libraries come from other repositories.

## Order of work

1. Libraries from local paths, with `qdx.lock`. Built on 12 December 2026.
2. GitHub sources, which need DNS, TCP, the TLS path above, HTTP/1.1, gzip and tar.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each.
