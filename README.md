# quadx

A deterministic game engine driven entirely from the command line, and qdx, the programming language it is written in. The compiler, the standard library and the build program are all qdx, and the repository builds itself from one committed binary.

The documentation is at <https://qdx.recregt.com> and, as source, in [docs/content](docs/content). Begin with [Start](docs/content/start.md). [Status](docs/content/status.md) says what exists today.

```sh
bootstrap/qdx run std/*.qdx build.qdx
```

builds the compiler from its own source and runs every test.
