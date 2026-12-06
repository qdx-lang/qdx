# Testing

Status: mostly built, 24 November 2026. `test` declarations, tests as library code (`core/report.qdx`, `std/testing`, `program_tests()`), test reports, `qdx test` (tests refused at compile time if they reach any capability such as `io` or `arguments`), cached test results (`T1`, two-tier BLAKE3 semantic cache + stat manifest under `build/test/`, with `--no-cache`), mutation runs (`T2`, `qdx test --mutants <program> <function>` over `compiler/check/checked/` with BLAKE3 result/killed caches and timeout protection) and static coverage (`qdx test --coverage`, `compiler/test/coverage/`) are built and documented in `docs/content/language.md` under Tests, `docs/content/library.md` under Testing, `docs/content/commands.md` and `docs/content/internals.md`. Only generated inputs (`T3`) remain below. This is the "Tests" part of "The qdx commands" in `modules.md`.

## Requirements still to meet

- **R9.** Output grows with the number of failures, not with the number of tests or the size of values.
- **R16.** Everything is in-house, and no number is picked by feel.

## Findings that still apply

- An agent under pressure to make tests pass will sometimes rewrite or weaken the tests instead (ImpossibleBench, and work on reward hacking). Expected values are therefore never written by the tool.
- Mutation testing is the established check that a test can actually fail. Meta's ACH and recent agent workflows use surviving mutants as feedback.
- Unison caches test results by the hashes of the code a test depends on, which is sound because its tests cannot do IO.

## Decisions

### What stays outside

- **The compiler's own behaviour.** Programs that must compile, be rejected with a message, or stop at an exact position test the language itself. They are the compiler suite's cases in `tasks/cases/`, not `test` declarations. A world's generated functions are part of the language too, so a program's tests check its own functions that use a world.
- **Doc pages.** The `output`, `status`, `error` and `stops` blocks stay as they are.
- **Printed output as a claim.** There is none. Code that prints returns its text to a function that prints it, and the test checks that text.

## Later steps

- **Cached results (`T1`, built).** A test's result is kept with a hash of every declaration and embedded file it reaches, and is re-run only when that hash changes. This is sound because a test's result depends only on the code it reaches and the compiler that built it, which the key covers. Anything whose result can change between two runs stands behind a capability, and a test is given none, as `capabilities.md` lays out. Addresses are the one exception left, until its opaque `pointer` is built. The hash is BLAKE3 from `std/crypto/blake3` (`H2`).
- **Mutation runs (`T2`, built).** `qdx test --mutants <program> <function>` changes one operator, comparison or branch at a time in the checked tree of that function, runs its tests, and lists the changes no test caught. A test's subject says which tests to run. This is the built-in form of the rule "name the change that would make the test fail".
- **Generated inputs (`T3`, open).** Seeded generated inputs with shrinking, in the style of Hypothesis and deterministic simulation testing, fit the engine's determinism. They need their own design.

## Order of work

1. Built: cached results (`T1`).
2. Built: mutation runs (`T2`) and static coverage (`--coverage`).
3. Open: generated inputs (`T3`), once `E1` settles the engine's PRNG design.

## Sources

- Unison test caching: <https://www.unison-lang.org/docs/usage-topics/testing>
- Tests rewritten to pass: <https://arxiv.org/pdf/2510.20270>
- Mutation testing for agent-written tests: <https://arxiv.org/html/2501.12862v1>
