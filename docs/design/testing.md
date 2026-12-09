# Generated test inputs (`T3`)

Status: open. Tests, their reports, `qdx test`, cached results, mutation runs and static coverage are built and documented in `docs/content/language/tests.md`, `docs/content/library/testing.md`, `docs/content/tools/commands.md` and `docs/content/internals/`, with the reasons in `docs/content/internals/reasons.md`. What is left is generated inputs.

## What it is

Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. A failing input is shrunk to the smallest one that still fails, and the seed that found it is printed so the run can be repeated exactly. This needs a design of its own once `E1` settles the engine's seeded generator, which a test would bind as an ambient, as `ambient.md` plans for `random`.

## Requirements still to meet

- **R9.** Output grows with the number of failures, not with the number of tests or the size of values.
- **R16.** Everything is in-house, and no number is picked by feel.

## Order of work

1. Generated inputs, once `E1` settles the engine's seeded generator.

## Sources

- Hypothesis: <https://hypothesis.readthedocs.io/>
