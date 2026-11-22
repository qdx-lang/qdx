# Closures and known function arguments

Status: decided 22 November 2026, not built. Function values themselves (`F1a`) are built and documented under Function values in `docs/content/language.md` and `internals.md`. What is left is closures (`F1b`), copying a function for a function value its caller passes, and the library's higher-order functions.

## Requirements

In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once writes a closure correctly. There is still one function type `fn(A) -> B`, with no extra generic `F: fn(A) -> B` parameters or `: equatable` boilerplate on callers, libraries or records.
2. **Mistakes caught where they are made.** A closure that captures a value without a trait is refused where the trait is needed, naming both the capture and the use.
3. **A value like any other.** A closure has every trait a plain function value has, so a record holding one keeps every trait it derives.
4. **Compared by contents.** A closure's contents are its code and its captured values, so two closures are equal when both are, and equal values are indistinguishable under every pure observation, including `show`.
5. **Clean code is never slower.** Passing a known function or closure costs no more than calling it directly, as requirement 1 of `performance.md` asks.
6. **The memory rules hold.** Values never change, nothing made before a region points into it, and registers never need to be found.

## Closures

A closure is written where a function value is expected, with its parameters' types taken from that expected type. The written form is Rust's `|a, b| a + b`, which agents write most, and it is checked with the benchmark harness in `docs/bench/` before it is built. A closure captures the values of the names it uses from around it. Values never change, so capturing a value and capturing the name mean the same thing, and there is no choice of how to capture.

A closure that captures nothing has the same code hash, representation and value as a named function with the same signature and body, so `(|x| x + 1) == add_one` holds. A closure's hash is the BLAKE3 hash of its checked code with its captures counted by position, never by the local names around it, and two closures are equal when their hashes and captured values are. A closure may capture `world` values, `entity` values or anything else, and only trait operations actually demanded on its function type require those traits on the captures it can reach.

### Traits

`core/function.qdx` extends its impls to closures by folding the captured values in position order. `hashed` mixes the hash and then each capture, `shown` gives `closure#<16 hex digits>(v0, v1)` with no source names, and `encoded` writes the hash and then each capture. `fold` over a closure walks its captures, and `build self case` makes a closure from decoded captures.

Trait requirements on a closure's captures are checked only for the traits demanded on its function type at values the closure can reach, worked out by a deterministic whole-program flow analysis during checking that never depends on the optimiser. So `entities.sorted_by(|e| w.get_pos(e).x)` captures a `world` freely when it is only called, while putting a `world`-capturing closure into a `list[fn(...)]` that is shown, compared or encoded is refused, naming the captured variable and the place the trait is demanded.

## Memory and calls

**Open: the representation of a plain function.** This design first chose that every function value is the address of a block whose first word points at its descriptor, with a plain function as a one-word block in static data. `F1a` was built with a plain function value as its descriptor's address plus one instead, which needs no block and makes a call two loads. A closure is a heap block of its descriptor's address followed by its captured words, so before closures are built one of these must change. Either plain functions move into one-word static blocks as first chosen, and every call loads through the block, or a call through a value tests the low bit and takes the descriptor straight from a plain function's value. Measure both against `F1a`'s calls before deciding.

- **A closure's block.** In regions, `moves_blocks(t_fn)` becomes true, and `copy_routine(t_fn)` checks `[rbx, r12)` as other copies do, reads the block size and scan routine from the descriptor's words that `F1a` leaves 0, copies the block to `r11`, and records the scan routine in the forwarding scan table. A plain function's value lies outside the heap and is skipped by that check. `loop_regions` (`address_free`) treats function values as possible heap references.
- **Worlds** still refuse function values in components.

## The optimiser

qdx compiles the whole program and already copies each generic function for each set of types it is called with. A function whose function-typed parameter receives a known function or closure at a call is copied for that value in the same way, bounded across self recursion, mutual recursion and closure-making recursion, and falling back to indirect calls past the bound. In a copy, calls through the parameter become direct calls, so inlining, unboxing and filling cells in place all apply, and a closure's captures are unboxed into extra parameters, so `items.mapped(|x| x + k)` and `entities.sorted_by(|e| w.get_pos(e).x)` run with no closure allocated. Only values chosen at run time stay indirect calls through their descriptor.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed. Changes to `compiler/codegen/emit.qdx` do not overlap with other backend changes.

1. **Known function arguments.** Copy a function for a known plain function passed to a function-typed parameter, with the recursion bounds above, so `S1`'s test list and the library's higher-order functions cost nothing when their argument is known.
2. **Closures (`F1b`).** Settle the representation of a plain function, then add `|a, b| ...` (benchmarked with `docs/bench/`), positional captures with 0-capture closures unified with plain functions, heap closure blocks and descriptor-driven copy and scan in `compiler/codegen/regions.qdx`, captures in `fold` and `build` and `closure#<hex>(...)` in `core/function.qdx`, the flow analysis for capture traits, and copies with captures unboxed.
3. **The library.** `sorted_by`, `mapped` and the other higher-order functions taking caller choices, written with plain `fn(A) -> B` parameters.

## Rejected

- **Capturing names instead of values.** Values never change, so there is nothing a captured name could see that a captured value does not.
- **Representing every function value as a case of one union for calls,** which removes indirect calls through a `match` over all functions in the program. A call through the descriptor costs the same whatever the program holds, and copying for known arguments removes the calls that matter.

## Sources

- Rust's closures and function pointer types: <https://doc.rust-lang.org/std/primitive.fn.html>
- Unison, content-addressed definitions: <https://www.unison-lang.org/docs/the-big-idea/>
- Reynolds, Definitional interpreters for higher-order programming languages, 1972.
- Weeks, Whole-program compilation in MLton, 2006.
