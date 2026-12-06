---
title: When to add a test
weight: 4
---

A test exists to protect one rule of the language, the library or the engine, and its name states the rule: `subtraction_groups_left_to_right`, `match_must_cover_every_case`.

Before adding one, name the change to the project's own code that would make it fail. If there is no such change, the test is checking the processor or the kernel and does not belong.

A `test` pins one rule of the function written just above it, which is its subject, and `--mutants` only mutates a test's subject. `--coverage` counts every function a test reaches, so a test that runs a whole pass marks the pass covered without pinning any rule of it. The passes in `compiler/check` and `compiler/ir` are tested end to end through `tasks/cases`, which `--coverage` does not count, so a low number there does not call for such a test.

A test of the language is a case that holds its whole program, so it never depends on where it is kept or on another test. A case or a `test` that writes a file writes it in its own directory, which the build gives it empty.

[Building and testing qdx]({{< relref "/project/building#the-tests" >}}) describes the layout of the tests and how to add one.
