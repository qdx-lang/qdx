# Closures and known function arguments

Status: built, 24 November 2026. Function values (`F1a`), copying a function for a named function or closure its caller passes, the representation of function values, closures, their captured values, traits over them, reachability-based capture trait checking (`compiler/check/flow.qdx`), and the library's higher-order functions (`mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `sorted_by`, `mapped_err`) are built and documented under Function values in `docs/content/language.md`, `library.md` and `internals.md`.

## Requirements

In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once writes a closure correctly. There is still one function type `fn(A) -> B`, with no extra generic `F: fn(A) -> B` parameters or `: equatable` boilerplate on callers, libraries or records.
2. **Mistakes caught where they are made.** A closure that captures a value without a trait is refused where the trait is needed, naming both the capture and the use.
3. **A value like any other.** A closure has every trait a plain function value has, so a record holding one keeps every trait it derives.
4. **Compared by contents.** A closure's contents are its code and its captured values, so two closures are equal when both are, and equal values are indistinguishable under every pure observation, including `show`.
5. **Clean code is never slower.** Passing a known function or closure costs no more than calling it directly, as requirement 1 of `performance.md` asks.
6. **The memory rules hold.** Values never change, nothing made before a region points into it, and registers never need to be found.

## Traits over captures

Today a trait used on a function type is asked of every value any closure of that type captures, because the last round of checking makes one variant of the trait's functions for each function type over all of its closures. Trait requirements on a closure's captures should instead be checked only for the traits demanded on its function type at values the closure can reach, worked out by a deterministic whole-program flow analysis during checking that never depends on the optimiser. So `entities.sorted_by(|e| w.get_pos(e).x)` captures a `world` freely when it is only called, even in a program that compares other `fn(entity) -> i64` values, while putting a `world`-capturing closure into a `list[fn(...)]` that is shown, compared or encoded is refused, naming the captured variable and the place the trait is demanded. A variant then leaves out the closures that cannot reach it.

## The optimiser

A function is already copied for each named function a call passes to a parameter it calls through, and that copy needs no limit because a program has a fixed number of named functions. A closure written at a call is copied for in the same way, and its captures become extra parameters of the copy, so `items.mapped(|x| x + k)` and `entities.sorted_by(|e| w.get_pos(e).x)` run with no closure allocated. A function can make a new closure in each call to itself, so these copies need a limit, past which the closure is made and called through its descriptor. The limit should come from a rule rather than a number picked by feel, such as copying only for a closure whose code is written at the call and whose captures the copy can take as parameters. Only values chosen at run time stay indirect calls through their descriptor.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed. Changes to `compiler/codegen/emit.qdx` do not overlap with other backend changes.

1. **Reachable traits.** Built (`compiler/check/flow.qdx`): whole-program flow analysis so a capture is asked for a trait only where its closure can reach the trait's use, and variants leave out closures that cannot reach them.
2. **Copies.** Built (`compiler/ir/known.qdx`): a closure written at a call (or bound locally without shadowed captures) passed to a non-escaping callable parameter is copied for with its captures as extra parameters, and dead closure allocations are dropped.
3. **The library.** Built (`core/list.qdx`, `core/maybe.qdx`, `core/result.qdx`): `sorted_by`, `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, and `mapped_err`, written with plain `fn(A) -> B` parameters.

## Rejected

- **Capturing names instead of values.** Values never change, so there is nothing a captured name could see that a captured value does not.
- **Representing every function value as a case of one union for calls,** which removes indirect calls through a `match` over all functions in the program. A call through the descriptor costs the same whatever the program holds, and copying for known arguments removes the calls that matter.
- **Testing a low bit before every call to tell a closure from a plain function,** measured on 50 million calls through a value chosen at run time against the descriptor form that was built. The cycles matched within each form's spread, and the tested bit puts a second path into every call, `case_index`, `function_hash` and comparison.

## Sources

- Rust's closures and function pointer types: <https://doc.rust-lang.org/std/primitive.fn.html>
- Unison, content-addressed definitions: <https://www.unison-lang.org/docs/the-big-idea/>
- Reynolds, Definitional interpreters for higher-order programming languages, 1972.
- Weeks, Whole-program compilation in MLton, 2006.
