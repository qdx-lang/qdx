# Tests (`T3`, `T4`)

Status: open. Tests, their reports, `qdx test`, cached results, mutation runs and static coverage are built and documented in `docs/content/language/tests.md`, `docs/content/library/testing.md`, `docs/content/tools/commands.md` and `docs/content/internals/`, with the reasons in `docs/content/internals/reasons.md`. What is left is tests in traits and impls, cases for every project, and generated inputs.

## Unit tests and cases (`T4`)

A unit test calls a function and claims something about its value. A case runs a whole program and says what must happen. The first is strict and the second is free, decided on 25 December 2026.

| | Unit test | Case |
| --- | --- | --- |
| Files, network, clock, other programs | Never | Free |
| Libraries only for tests | Never | Yes |
| Another result on another computer | Not allowed | Allowed |
| Place | After its function in `src/` | A `.case` file in `cases/` |
| Command | `qdx test` | `qdx test --cases` |

- **A unit test already has no permission**, so one that reaches a file, an argument or memory addresses is refused. A test that never ends and a test that runs out of memory still depend on the computer, and need a limit that is the same everywhere.
- **A test can follow a function of a `trait` or an `impl`**, as it follows any other function. Today it is refused with "expected 'fn' but found name 'test'". The function is its subject, and a test of a default body calls it on a type that takes the body.
- **`cases/` stands beside `src/`** in every project, with the manifest of `manifest.md`. It holds only `.case` files, in directories, and `src/` holds none.
- **A case uses the project from outside**, as `@engine/physics`, so it reaches only what is `pub`.
- **The format is the one of `tasks/cases`**, and one runner serves this repository and every other project.
- **A case that needs one OS says so**, and is reported as skipped on another.
- **A library only for tests** has a list of its own in `qdx.json`. Using one from `src/` is an error.

A case is for a compile error, a command, printed output or what a whole program does. Anything a call can show is a unit test. That is advice and not checked, since a tool cannot tell the two apart without mistakes.

## Generated inputs (`T3`)

Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. A failing input is shrunk to the smallest one that still fails, and the seed that found it is printed so the run can be repeated exactly. This needs a design of its own once `E1` settles the engine's seeded generator, which a test would bind as an ambient, as `ambient.md` plans for `random`.

## Requirements still to meet

- **R9.** Output grows with the number of failures, not with the number of tests or the size of values.
- **R16.** Everything is in-house, and no number is picked by feel.

## Order of work

1. Tests after the functions of a `trait` or an `impl`.
2. `cases/` and `qdx test --cases`, in step 2 of the order of work in `manifest.md`.
3. Generated inputs, once `E1` settles the engine's seeded generator.

## Sources

- Hypothesis: <https://hypothesis.readthedocs.io/>
