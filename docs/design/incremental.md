# Checking each declaration once (`I1`)

Status: proposed 6 December 2026, moved forward 27 December 2026 for the sake of small programs, where parsing and checking are most of the build. Parsing once comes first, and keeping results waits for `O1` and `C2`, which change what checking a declaration records.

## What changed in December

The compiler built itself in 3.45 s on 5 December and in 9.92 s on 27 December, on the same machine. Its source grew by half and its machine code by 85%, from 1,943 KB to 3,602 KB. The compiler of each date takes nearly the same time for one small program, so it had more to compile and was not slower at everything.

| | 5 December | 23 December | 27 December |
| --- | ---: | ---: | ---: |
| Functions of the compiler | 3,466 | 3,713 | 4,041 |
| Copies of `std` functions | 115 | 1,836 | 5,241 |
| Making copies | 0.0 s | 0.1 s | 1.1 s |
| Running macros | 0.0 s | 0.0 s | 0.8 s |
| Hashing functions | 0.3 s | 0.6 s | 1.0 s |

- **Every closure given to `fold` or `map` gets its own copy,** which is what makes those calls fast. `fold_parts`, which walks trees through macros, has 1,064 of them.
- **One search went through all copies for each call a macro makes.** It is a lookup now, which took 8 to 10% off the build.
- **Every function value was hashed with all it calls,** also when nothing in the program asks which function a value is. The compiler never asks. Such a program names its function values now, which took another 10% off.
- **The `unique` pass read the rest of a block again for each value,** so a long function took the square of its length. It notes the last read of each name once now. That made a program of 800 records with derived traits build in half the time, and the compiler itself no faster, since it has few such functions.
- **After these three the compiler builds itself in 8.0 s.** About a third of that is parsing and checking, and half is the optimiser.
- **Small programs pay too.** One that prints a number spends 70 ms in parsing and checking.

## Cheaper copies (`I3`)

Fewer copies would make programs slower, so each one has to cost less.

`tasks -- check` prints the number of copies and the time of the build, so that a slowdown is seen when it happens. That number counts every copy, 29,792 for the compiler on 27 December, and the table above only those of `std` functions.

1. Build generated programs of growing size there too, since a step that grows faster than the program shows up in them first.
2. Drop a name from the tables of `unique` after its last read, once `OrderedMap` can remove an entry (`collections.md`). Each branch copies those tables, so one function with 1,600 branches takes more than a gigabyte.

## What it is for

A build checks the program once for its target and once more for every other OS, as described under Code for one OS sits in branches checked on every machine in `docs/content/internals/reasons.md`. On 6 December 2026 the compiler built itself in 4.4 s, and timing each phase inside it, over three runs that differed by less than 3%, gave this.

| Phase | Time |
| --- | --- |
| Loading the files | 51 ms |
| Parsing and resolving for the target | 298 ms |
| Checking for the target | 666 ms |
| Hashing the function values | 301 ms |
| Parsing and resolving for the other OS | 267 ms |
| Checking for the other OS | 586 ms |
| The IR optimiser | 1631 ms |
| Code generation | 595 ms |

Of the second check, inferring each function's types took 344 ms, inferring and lowering the ambients of the whole program 114 ms, and making derived functions 68 ms.

Most declarations are the same for both OSes, so most of the second check repeats the first. The hash qdx already has cannot tell which, since it is taken from checked code. It describes what checking produced, so it cannot let a build skip producing it.

## The source hash

A source hash is taken after names are resolved and before anything is inferred, when each name already means one declaration and no type has been worked out. It is written as the hash of checked code is, as `docs/content/internals/compiler.md` describes, with names and positions left out, local names counted by position, each node tagged and its variable parts preceded by their length, and declarations that refer to each other hashed as a group.

Each declaration has two such hashes.

- **Its body hash** covers everything it says.
- **Its interface hash** covers only what checking other declarations reads from it. For a function that is its signature and the capabilities inference found for it, for a record its fields, for a union its cases, for a trait its members, and for a constant its value.

The result of checking a declaration is kept under its own body hash together with the interface hashes of everything it refers to. A change to a function's body that leaves its signature alone gives it a new body hash, so it is checked again, but its interface hash is unchanged, so its callers keep their results. Build systems call this early cutoff.

## What a key must also cover

Some of what checking reads is not named by the declaration itself.

- **Trait calls.** A call through a trait depends on the `impl`s that exist anywhere, so the key includes a hash of the set of `impl`s of each trait the declaration calls through.
- **Generic copies.** A generic function is checked once for each set of type arguments, so each copy is kept under the generic's body hash and the interface hashes of its type arguments.
- **Inferred capabilities.** A private function's capabilities come from the bodies of what it calls, and they are part of its interface hash, so a callee that starts to need a capability changes the keys of its callers.
- **Derived functions** are kept under the body hash of the template and the interface hash of the type.
- **Embedded files** count by the hash of their contents.

The passes that look at the whole program stay as they are and run on the results they are given. They infer and lower ambients, analyse which closures reach which function values, make the last round of generic copies, and evaluate `refuse`.

## Uses

1. **Within one build.** Checking for each other OS reuses every result whose key matches one from the target's check, so only what depends on a branch is checked again. The table lives in memory and goes when the build ends. By the profile above it can save at most the 412 ms of inference and derived functions, and less where generic copies and `impl` sets make keys coarse.
2. **Across builds.** Kept on disk with the compiler's hash in each key, the same table checks again only what changed since the last build. This needs a store, a format and a rule for removing old entries, so it waits until a rebuild is slow enough to need it.

## Parsing once comes first

Parsing and resolving for the other OS costs 267 ms, and a source hash cannot save it, since the hash is taken from what parsing produces. The parser can instead keep every branch with its OS, and each OS's program can then be selected from one parse. Resolving depends on the OS, since a name declared only in some branches is refused elsewhere, so it may still run once per OS, and how much of the 267 ms that leaves needs measuring. This needs no hash and can be built at any time.

## What it costs

- It brings two hashes per declaration, a table of results, and keys for `impl` sets and generic copies.

## Order of work

1. Parsing once, measured against the 267 ms.
2. The source hash and the table in memory, used by the check for each other OS.
3. The table on disk, if a rebuild needs it.

## Sources

- Build systems à la carte, by Andrey Mokhov, Neil Mitchell and Simon Peyton Jones, ICFP 2018, which compares build systems and names early cutoff: <https://www.microsoft.com/en-us/research/publication/build-systems-la-carte/>
- Salsa, the framework of memoized queries behind rust-analyzer: <https://github.com/salsa-rs/salsa>
- Shake, a build system with early cutoff: <https://shakebuild.com/>
