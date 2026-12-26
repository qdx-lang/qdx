# Libraries from GitHub (`M2`)

Status: open, revised 26 December 2026. The module system and libraries from local paths (`M1`) are built and documented in `docs/content/reference/language/modules.md` and `docs/content/reference/commands.md`. What remains is libraries fetched from GitHub. `manifest.md` changes where a project names them.

## The source

- **A GitHub repository at a commit**, fetched as the tarball `github.com/<owner>/<repo>/archive/<commit>.tar.gz`, which redirects to `codeload.github.com`. GitHub serves only HTTPS, so qdx carries the one TLS path GitHub used when checked on 17 November 2026, which is TLS 1.3 with X25519 and ChaCha20-Poly1305 (GitHub also accepts AES-128-GCM). On top of that come HTTP/1.1 with redirects, gzip decompression and tar reading, and qdx supports no other host and no other TLS options.
- **No central registry at first.** Sources are explicit, so a mistyped or invented library name cannot fetch someone else's code.
- **One version of a library per workspace.** A second, incompatible version is a different library with a different name, such as `engine2`. There is no version solver.
- **No build scripts and no optional features.** Builds stay deterministic.

## Trust

Trust comes from the hash in `qdx.lock`, not from the connection. The hash is SHA-256 over the library's files in path order. TLS is used only because GitHub requires it, and the server's certificate is not checked, since that would need X.509 parsing and ECDSA over P-256 and P-384, roughly as much code as everything else together, and would break whenever GitHub changed certificate authorities.

- **Later fetches** of a pinned library must match its hash, so nothing on the network can change them.
- **The first fetch** is trusted as it arrives, and its hash becomes the pin. On a hostile network this one download is open to tampering. This is accepted.

## Open questions

1. Whether a library can declare the oldest compiler it works with. The compiler library makes this live, since it is written against the `std` of its own checkout. The first step takes no rule for it: a mismatch shows as a compile error when the tool is built, and the tool is built by the qdx of the checkout its compiler library comes from. A rule is worth having once libraries come from other repositories.

## Order of work

DNS, TCP, the TLS path above, HTTP/1.1, gzip and tar, each with the full suite run and the compiler reseeded at its end.
