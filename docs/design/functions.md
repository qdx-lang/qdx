# Closures and known function arguments

Status: decided 22 November 2026, partly built. Function values themselves (`F1a`), copying a function for a named function its caller passes, the representation below, and closures that capture nothing are built and documented under Function values in `docs/content/language.md` and in `internals.md`. What is left is captures, copying for a closure its caller passes, and the library's higher-order functions.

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

`fold` and `build` were allowed in a trait's derived body only, so `core/function.qdx` could not have folded captures in its impls. The owner chose on 22 November 2026 the rule that keeps the compiler's rules general and the work in the compiler: both forms now work in any `impl`, unrolled for its type, and for an `impl` for `function` they are unrolled over each function type's closures. `core/function.qdx` extends its impls to closures by folding the captured values in position order. `hashed` mixes the hash and then each capture, `shown` gives `closure#<16 hex digits>(v0, v1)` with no source names, and `encoded` writes the hash and then each capture. `fold` over a closure walks its captures, and `build self case` makes a closure from decoded captures.

Trait requirements on a closure's captures are checked only for the traits demanded on its function type at values the closure can reach, worked out by a deterministic whole-program flow analysis during checking that never depends on the optimiser. So `entities.sorted_by(|e| w.get_pos(e).x)` captures a `world` freely when it is only called, while putting a `world`-capturing closure into a `list[fn(...)]` that is shown, compared or encoded is refused, naming the captured variable and the place the trait is demanded.

## Memory and calls

**The representation, decided 22 November 2026.** Every function value is the address of a word holding the distance from that word to the value's descriptor, so the descriptor is always `value + [value]`, found by one `add rax, [rax]`. A plain function's value is its descriptor's own address, and the descriptor gains a first word of 0. A closure's value is its heap block, whose first word is the distance to its descriptor, written when the closure is made, followed by the captured words. The distance is relative because the image is position-independent and holds no absolute addresses, so the copy routine that moves a closure rewrites that one word for the block's new place, which it can do because it reads the descriptor anyway.

`F1a` was built with a plain function value as its descriptor's address plus one, which a closure cannot share. Three forms were measured on 50 million calls through a value chosen at run time, with `qdx-pmc` on a P-core, nine runs each. `F1a`'s form ran 21 instructions a call in 352,755,035 cycles. The form above ran 23 instructions in 352,886,838 cycles. Keeping `F1a`'s form and testing the low bit before every call to tell a closure apart ran 23 instructions in 352,951,975 cycles, with 50 million more branches. The cycles are the same within each form's spread, because the call, the return and the frame bound the loop, so the choice follows from simplicity. The form above has one call sequence and no branch, where the tested bit would put a second path into every call, `case_index`, `function_hash` and comparison. A separate one-word static block for each plain function, as this design first chose, would cost the same as the form above with one more piece of read-only data for each function, so the descriptor serves as its own block. This form is built, and the cycles of the 50 million calls matched `F1a`'s again, 353,196,986 against 353,095,519.

- **A closure's block.** In regions, `moves_blocks(t_fn)` becomes true, and `copy_routine(t_fn)` checks `[rbx, r12)` as other copies do, reads the block size and scan routine from the descriptor's words that `F1a` leaves 0, copies the block to `r11`, and records the scan routine in the forwarding scan table. A plain function's value lies outside the heap and is skipped by that check. `loop_regions` (`address_free`) treats function values as possible heap references.
- **Worlds** still refuse function values in components.

## The optimiser

A function is already copied for each named function a call passes to a parameter it calls through, and that copy needs no limit because a program has a fixed number of named functions. A closure written at a call is copied for in the same way, and its captures become extra parameters of the copy, so `items.mapped(|x| x + k)` and `entities.sorted_by(|e| w.get_pos(e).x)` run with no closure allocated. A function can make a new closure in each call to itself, so these copies need a limit, past which the closure is made and called through its descriptor. The limit should come from a rule rather than a number picked by feel, such as copying only for a closure whose code is written at the call and whose captures the copy can take as parameters. Only values chosen at run time stay indirect calls through their descriptor.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed. Changes to `compiler/codegen/emit.qdx` do not overlap with other backend changes.

1. **Captures (`F1b`).** The written form `|a, b| ...` is built as Rust's, the form agents write most, without the benchmark harness, which the owner judged unneeded on 21 November 2026. Each closure is already lifted into a function named after the function around it. Captures add positional parameters to that function, a heap block made where the closure is written, an entry for each closure that reads its captures from the block in `rax` and goes to the lifted function, and descriptor-driven copy and scan in `compiler/codegen/regions.qdx`, all in one step, since a capture without its block and its traits could not be compared correctly.
   - **Comparison.** `==` on a function type can no longer be one comparison of words, because two closures made apart with equal captures are equal. It goes through `equatable`, which compares descriptors first, so two plain functions still compare in one step.
   - **Traits over captures.** Each closure of a type `F` is a case of `F` whose fields are its captures, and a type's cases are known only when every reachable function is checked. So derived impls for function types are made in a last round of checking, after every other function, when the closures of each type are known. That round only calls trait functions on captures, which can ask for derived impls of the capture types but never makes a closure, so it ends. The round itself is built, with plain functions as each type's only cases, as described under Impls for function types in `internals.md`. `closure#<hex>(...)` in `core/function.qdx` and the flow analysis for capture traits come with it.
   - **Copies.** A closure written at a call is copied for with its captures as extra parameters.
2. **The library.** `sorted_by`, `mapped` and the other higher-order functions taking caller choices, written with plain `fn(A) -> B` parameters.

## Rejected

- **Capturing names instead of values.** Values never change, so there is nothing a captured name could see that a captured value does not.
- **Representing every function value as a case of one union for calls,** which removes indirect calls through a `match` over all functions in the program. A call through the descriptor costs the same whatever the program holds, and copying for known arguments removes the calls that matter.

## Sources

- Rust's closures and function pointer types: <https://doc.rust-lang.org/std/primitive.fn.html>
- Unison, content-addressed definitions: <https://www.unison-lang.org/docs/the-big-idea/>
- Reynolds, Definitional interpreters for higher-order programming languages, 1972.
- Weeks, Whole-program compilation in MLton, 2006.
