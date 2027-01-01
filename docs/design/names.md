# Numbers for names in the compiler (`I2`)

Status: proposal, 13 December 2026, split out of the work on maps. Its first step is scheduled in `roadmap.md`. On 27 December 2026 ordered maps with text as keys and comparing that text took 27% of the time the compiler needs to build itself, which is the most this could save there. Since 25 December 2026 every local name has a number at its end, as in `total%n4`, so that no two are the same, but it is still text.

Decided on 2 January 2027 in `packages.md`, for the packages of the compiler. The whole program has one table of names that only `parse` adds to, and a local variable is a number in its function without a name. That answers the first two points under "What makes it large", and the first step below agrees with it.

## Idea

The compiler keeps the names of variables, functions and types as `bytes`, and nearly every hot table is keyed by them, so each lookup hashes or compares text. Giving each name a number once, and using the number from then on, would make those keys one word. Comparing two names would be one instruction, and tables inside one function could become a `Vec` indexed by the number.

## What makes it large

- **The optimiser invents names.** Inlining, unboxing and the other passes add names such as `%0%inline3` and `map$own10` all the time, so numbers are handed out in every pass and not only by the parser.
- **There is no global table.** qdx has no global state, so the table of names has to be passed through every function that makes a name, or each function has to number its own names from 0.
- **Regions copy what leaves them.** A table of names that grows inside the region of each function is copied out each time, the cost `collections.md` measured for flat maps.
- **Names carry meaning.** Passes look inside a name, as `variant_base` does for `$own`, and labels hold type arguments. Those would have to become fields.
- **The output must stay the same.** Anything ordered by name today would be ordered by number instead.

## Possible first step

Number only the local names of one function, from 0, when the IR is made, and keep function and type labels as text. That needs no shared table, since a function is handled on its own, and it covers the tables inside `ir/unique`, `ir/checks` and the register allocator.

## Before deciding

1. Measure how much of the compiler's time goes into hashing and comparing names. An earlier estimate of 40 to 45% was made when every table was a tree, and has not been repeated.
2. Build the shared B-tree of `collections.md` first, since it removes most of the comparisons and may leave too little to gain.
