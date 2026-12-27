# `Vec` in place of the linked list (`S1`)

Status: 26 December 2026. The layout of `std`, the prelude, `std/hash` and the hash `Map` are built and documented in `docs/content/reference/library/` and `docs/content/internals/`. Much of what `compiler/` builds for itself is a `Vec`, and many walks through its other lists use `fold`, `map`, `filter`, `any` and `all`. What is left is below. The collections themselves are in `collections.md`.

## The two types

- **`Vec[T]` is the everyday type,** and `[1, 2, 3].to_vec()` makes one. `[1, 2, 3]` alone makes a fixed array once those are built (`arrays.md`). The chain moves to `LinkedList@std/collections/linked_list`, for the few programs that need it, and the name `List` goes away, so nobody takes the slow one by accident.
- **Why before the representation of `O1`.** A record holds its fields inline, so one with a chain in it would hold the whole first item (`ownership.md`, The audit).

## The first item and the rest

Counted on 27 December 2026 by a search of the text, about 2,200 functions, records and tests still use a linked list, 1,940 in `compiler/`, 220 in `std/` and 70 in `tasks/`. In 231 records and unions, 408 fields hold one. They move to `&[T]` and its pattern `[first, ..rest]`, which are built and documented in `docs/content/reference/language/lists.md`. The tokens have moved, so the lexer makes a `Vec` and each function of the parser takes a slice of it. The declarations of a parsed program have moved too, and so have parameters and fields. The order for the rest is types and constraints, names, expressions, the checker's own types and the small kinds, then `std/` and `tasks/`. Types, constraints, names, expressions and the checker's own types have moved, and so have union cases, the functions of traits and impls, signatures and named types, what the optimiser keeps, the registers and moves of the code generator, what the linker, the runtime and the writers of executables build, exact numbers, what the test runner and the benchmarks collect, and most of what the checker does.

**Moving the rest saves nothing today.** Measured on 27 December 2026 on the program the compiler reads to build itself, all these lists take 2.6 MB linked and would take 2.7 MB as a `Vec`, because most are empty or hold one item. Moving parameters and fields changed neither the time nor the memory of a build. The reason left to move them is `O1`, where a record stored inline would hold the first item of a chain.

- **A slice is the `Vec` and where it starts,** a record of `std/collections/slice`. It is read-only and has no lifetimes, since no value changes before `O1`. `O1` adds them, and makes a slice the address of its first item and a length.
- **Until `O1` a slice is a record on the heap,** so a function called millions of times, such as `instance_label` on types, takes the `Vec` itself. Measured on 27 December 2026, slices in the hottest functions on types added 44 MB to the compiler building itself. They can take a slice again once `O1` keeps one in registers.
- **It costs no more than the linked list.** Measured on 26 December 2026 in instructions an item, a sum takes 0.8 as a slice and 6.0 as a list, since it becomes a vector loop. A sum over records takes 9.1 and 10.1, and a function that is not a loop 17.1 and 16.1, in slightly less time.

## What stays linked

- Lists that many holders share on purpose, such as the paths of copies and the instances that wait to be made in the checker, and what the type solver and the macro runner keep in their state.
- The names in scope in the resolver, the checker and the inliner, the terms still to run in the uniqueness pass, and the functions being inlined or unrolled. Each `let` adds a name for the code after it, while the code before it keeps the shorter list, and a `Vec` would be copied for each.
- The names the loader collects from a module, `names_bound` and `names_declared`, the notes of `explain_funcs`, and what `param_use_in`, `facts_in`, `requests` and `collect_in` find. They are filled through a record or through generated functions, where the compiler cannot tell that a list has one owner, so each `push` copies it. Measured on 27 December 2026 with a `Vec`, reading `tasks` took 725 MB in place of 77. They can move once `O1` makes the owner known.
- The reads, definitions and losses the register allocator walks. Each step hands on the rest of one shared list, which costs nothing linked. As a `Vec` it would be a copy, or a slice on the heap. They can move once `O1` keeps a slice in registers.
- The calls to each function in the unroller. They sit in a map, so each `push` would copy the list of a function that is called often. The heap that puts steps in order is a tree of lists by nature.
- `std/crypto/sha256` keeps its list of round constants for now. The optimiser writes out all 64 rounds when a list of known numbers is passed to a function that calls itself, and it does not do so for a `Vec` or a `for`, which makes hashing take 2.3 times the instructions. The constants become a fixed array, whose length is known (`arrays.md`), and unrolling a walk over one belongs to the LIR. That has to be there before this list goes.

## Order of work

Step 1 is built.

1. `&[T]` and `[first, ..rest]`.
2. The lists that are left, one kind at a time.
3. The chain moves to `std/collections/linked_list`, `[1, 2, 3]` makes a fixed array, and `List` is gone. This waits for `A1`. Until then `[1, 2, 3]` makes a `List`, so that its meaning changes only once.
