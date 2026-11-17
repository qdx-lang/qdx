# The qdx tool and libraries

Status: partly built. The module system, `embed`, the qdx commands, `tasks/` and the messages left over from the module system are built and documented under `docs/content/`, along with the reasons for them. What remains is below.

## Requirements

In order of importance, unchanged from the module system:

1. Name collisions must be impossible, not merely reported.
2. The model must suit coding agents first and people second.
3. It must cost few tokens.
4. It must keep the file tree clean.

## The qdx commands

Built: `run`, `build`, `test` and `clean`, and the `tasks/` build program, documented in `docs/content/tools.md`. The tests' later steps are in `testing.md`.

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

- **A local path**, copied with what qdx has today.
- **A GitHub repository at a commit**, fetched as the tarball `github.com/<owner>/<repo>/archive/<commit>.tar.gz`, which redirects to `codeload.github.com`. GitHub serves only HTTPS, so qdx carries the one TLS path GitHub uses, checked on 17 November 2026: TLS 1.3, X25519, and ChaCha20-Poly1305, which GitHub accepts besides AES-128-GCM. Then HTTP/1.1 with redirects, gzip decompression and tar reading. No other host and no other TLS options.

### Trust

Trust comes from the hash in `qdx.lock`, not from the connection. The hash is SHA-256 over the library's files in path order. TLS is used only because GitHub requires it, and the server's certificate is not checked: that would need X.509 parsing and ECDSA over P-256 and P-384, about as much code as the rest, and it breaks when GitHub changes certificate authorities.

- **Later fetches** of a pinned library must match its hash, so nothing on the network can change them.
- **The first fetch** is trusted as it arrives, and its hash becomes the pin. On a hostile network this one download is open to tampering. This is accepted.

## Open questions

1. Whether a library can declare the oldest compiler it works with. Not needed until libraries come from outside this repository.

## Order of work

1. Bitwise operators on `int` in the language: and, or, xor, shifts, and a right shift that does not copy the sign bit. SHA-256, ChaCha20, X25519 and DEFLATE are built on them.
2. SHA-256 in `std`, tested against the published NIST vectors.
3. Libraries from local paths, with `qdx.lock`.
4. GitHub sources: DNS, TCP, the TLS path above, HTTP/1.1, gzip and tar.

Each step is its own set of commits, with the full suite run and the compiler reseeded at the end of each.
