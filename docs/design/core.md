# core and std

Status: decided 19 November 2026, revised 20 November. Everything but step 7 is built and documented. The split, the principle that the compiler knows only primitives, and hashing with no algorithm in `core` are under Reasons for the rules in `docs/content/internals.md`, the lookup rules under Modules and Calls with `self` in `docs/content/language.md`, and the library itself in `docs/content/library.md`.

## What is left

The compiler still writes a printer for each type a test report shows (Test builds in `docs/content/internals.md`), which turns a value into a shape that the test runtime prints. That is the compiler knowing how to show a value, which `shown` in `core` already does for every type, opaque types through their view included. A report should show a value as `show` does, so the printers and the code that writes them go.

The world runtime and the test runtime themselves stay inside the compiler for now, as code the compiler generates calls to. Moving worlds into `engine/` is Proposal 4 of `roadmap.md`.

## Order of work

The step ends with the full suite, `tasks -- bench` and a reseed.

7. Show test reports with `shown`, and delete the printers in `compiler/check/runner.qdx`. Then delete this file.
