# Reflection over declarations (`R2`)

Status: deferred, since no planned work needs it. Traits, `impl`, constraints, default bodies, macros that go through fields, shape functions and notes are built and documented in `docs/content/reference/language/generics.md` and `docs/content/reference/language/macros.md`, and `CommandLine` in `std/cli`, built on notes and macros, in `docs/content/reference/library/io.md`. What is left is seeing declarations, not only the fields of values. Like notes and refusals, it is a general primitive, so every library gets it and the compiler learns nothing about tests or command lines.

## Requirements

The requirements apply to both sides, the agent writing generic code and the agent calling it. In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once writes generic code correctly, and calling it is no different from calling any other function. The forms follow what agents already know, which in practice means Rust's traits and derives and Zig's `comptime` field loops, rather than anything invented for qdx.
2. **Mistakes caught where they are made.** Generic code is type-checked once at its definition, so an error never surfaces later at a distant use as it does with C++ templates or Zig `comptime`.
3. **Fewest tokens over the whole task**, so learning counts most, then retries, then reading and writing.
4. **No drift.** Behaviour derived from declarations follows them automatically, so adding one needs no edit anywhere else.
5. **The module rules hold.** Reflection cannot see inside an `opaque` type from another directory and cannot reach names that are not `pub`.
6. **Zero run-time cost.** Everything is resolved and specialized at compile time, with no type information at run time and no indirect calls.
7. **Deterministic and terminating.** Declarations come in source order, so the result is stable across builds and machines, and compile-time work ends because of its structure, never because of a step limit.
8. **No user-defined syntax.** Generic code is ordinary qdx functions, and every call site is an ordinary call an agent can find with a search.
9. **Readable by people.**
10. **The cost of building it**, which never justifies weakening a requirement above it.

## Declarations

A `fold` can walk the program's tests as it walks a type's fields. The test harness gets its tests from a list of function values today, through `program_tests()`, and does not wait for this, but this could later give `std/test` the same list, and it is the general form for finding declarations, such as functions by their notes. Each step has the test's name, subject, place and claim text as `bytes`, its `stops` message as a `Option[bytes]`, and `run`, the test as a function value that gives its outcome. The program's tests are those of its own directory, in source order, which keeps requirement 7. The body is checked once against those types, as a derived body is checked against its trait, which keeps requirement 2, and it is unrolled when the program is compiled, one step per test, which keeps requirement 6. Tests are the first kind it covers because they are the declarations a library already finds. Functions with notes, such as the handlers of a command line, are the next kind it can cover, in the same form.

## Order of work

1. Reflection over declarations, starting with the program's tests, with cases.

## Sources

- Reflection for C++26, P2996: <https://open-std.org/JTC1/SC22/WG21/docs/papers/2025/p2996r11.html>
