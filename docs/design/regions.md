# Regions (`O1` step 7, `O2`, `O3`, `P15`)

Status: 1 January 2027. Regions are built as described under "Today". Placement is approved as step 7 of `ownership.md` and not built. Owned regions, task regions (`O2`) and automatic regions (`P15`) are outlines. This brings together what `ownership.md`, `performance.md` and `parallelism.md` said about regions, and adds a fault found in the regions of today.

## What a region is

A region is a way to allocate and free, not a second set of rules. Ownership is the same inside and outside it.

**A region never changes what a program computes.** Removing one changes only its speed and peak memory, as `docs/content/reference/language/regions.md` says.

## Today

A `region` frees everything made in its block except its value. Everything is allocated on one bump heap, and the region remembers where that heap ended when it began. At its end there are two ways.

- **The value contains no heap address,** such as an `i64`. The heap goes back to where it was, and nothing is copied.
- **The value is on the heap.** It is copied to scratch memory, and then moved down to where the region began. So it is copied twice. A part the value reaches twice is copied once and stays shared, and a part made before the region is not moved.

A tail-recursive loop whose round runs in a region frees each round's garbage in one reset. `docs/content/internals/generated-code.md` has the details.

## Scratch memory stays with the program (`O3`)

The scratch memory starts where the region ends. Regions end at different addresses, so each large one writes to pages the program has not used before. Nothing gives these pages back to the system. They are used again only when the heap itself grows that far, so the peak of a program includes the scratch memory of many regions that have long ended.

**Measured** on 1 January 2027 at `e635ae62`, with the compiler building itself on Linux.

| | Peak | Optimiser | Whole build |
| --- | --: | --: | --: |
| Today | 1,283 MB | 7.9 s | 20.5 s |
| Scratch memory given back after every copy of 1 MB or more | 950 MB | 9.8 s | 22.8 s |

Sampling showed that the heap without scratch memory needed about 770 MB at most. The two versions wrote identical compilers. Each time is from one build and the two did not run side by side, so the times are rough.

- **It is not why the compiler's memory grew.** The compiler built itself in 892 MB on 29 December 2026 with a copy routine that did the same. It had 4 written clones then and has 3,465 at `e635ae62`, most of them added for the check of moves. A part that was shared was copied once, and each clone is now copied by itself. Fewer clones make this cost smaller and do not remove it.
- **Who it affects.** Any program that keeps large values from regions of different sizes, and most of all one that runs for a long time.
- **Not known.** How much of the 892 MB was scratch memory, and how Windows behaves. Only Linux was measured.

### Ways to fix it

| Way | Copies of a value | Scratch memory | Cost |
| --- | --- | --- | --- |
| Give it back after each large copy | 2 | New pages each time | The test above, which took longer because the system hands out the same pages again |
| One area that every region uses again | 2 | As large as the largest copy | Not measured. Small to build |
| Two heaps, with the value copied straight to the outer one | 1 | Lists for the copy only | Not measured. A loop that keeps its state in a region does not fit and needs the way of today |
| Placement | 0 | None | Waits for steps 3, 5 and 6 of `ownership.md` |

Placement is the lasting fix, since nothing is copied. Until then nothing is decided. The clones are removed first, and then this is measured again. If it still costs much, one area that is used again is the smallest change, and it gives its pages back when one very large region made it grow.

## Placement (`O1`, step 7)

- **Placement.** An allocation inside a region uses the bump heap only when the compiler proves it dies inside the region, which means it reaches neither the region's value, nor a value from outside, nor anything placed in owner memory. Every other allocation uses owner memory, including any the analysis cannot decide. A value in owner memory never holds bump memory, so no value mixes the two heaps.
- **Freeing.** Drops of bump memory are left out, and the region frees all of it in one reset when it ends. Drops of owner memory inside a region happen as anywhere else.
- **No copy-out.** The region's value is already in owner memory when the block ends, so nothing is moved.
- **Borrows.** A region may borrow anything from outside it. A borrow of a value made inside it cannot leave the block.
- **Values from outside.** A region may consume or change a value made outside it. In `region { Step(&mut state) }`, `push` on `state` updates its owner buffer in place, and a buffer it outgrows is freed when it is replaced.
- **Loops.** A tail-recursive loop whose round runs in a region frees each round's garbage in one reset, as today.

Where each allocation goes is decided at compile time. A function gets one variant per placement of what it allocates, as `compiler/qdx/src/ir/unique/variants.qdx` makes `$own` copies today, so a callee such as `push` allocates where its receiver lives. These variants replace the `$reg` variants of the earlier design, and no drop checks anything at run time. A function has at most a fixed number of them, set by the measurements of step 7, and a call past it uses owner memory.

`--profile` reports, for each region, the allocations that fell back to owner memory, so a region that does less than its writer expects shows it.

## Owned regions and task regions (`O2`)

Regions can do more than a library arena can, because the compiler keeps types unchanged, drops only what needs dropping, and places values by their lifetime. Two uses wait for their own design after `O1`.

- **Owned regions.** A region becomes a value that can outlive a block, such as a frame or request arena. Values are built inside it as ordinary owned values, what is kept comes back as a borrow with the region's lifetime, and dropping the region frees everything in one reset.
- **Task regions.** Each `P11` fork-join task gets its own bump heap, and the results move up at the join. Values are immutable, so tasks read each other's data without `arc`.

A region in `O1` is an owned region tied to a scope, so `O2` extends it and changes no program. Which memory belongs to a worker and which to a stack is in `parallelism.md`.

## Automatic regions (`P15`)

These follow `O1` directly and use its placement analysis. They add a region wherever an allocation provably dies, with no region written, so they change only speed.

Because qdx is pure with no global mutable state, temporary heap allocations inside discarded expressions (`f();`), functions whose return type carries no heap pointers (flat scalars/records), and tail-loop iterations whose temporary allocations do not escape into the accumulator cannot survive past the boundary. Inserting a `region` automatically at those boundaries (only when the body can allocate) avoids forgotten `region` wrappers without adding a garbage collector, leaving explicit `region` as an optional fine-grained control.

- *Target:* Zero leaked scratch pages in pure loops and discarded calls without requiring manual `region` wrappers.

## Open

- **A value from outside that moves into the region's memory.** "No value mixes the two heaps" is argued only one way. If a `Box` from outside moves into a `Vec` made in the region, resetting the region frees the `Vec` and leaks the `Box`. The review of 28 December 2026 proposes that such a `Vec` lives in owner memory.
- **Small edits that move memory.** MLKit had automatic regions, and small edits moved memory in surprising ways ([A Retrospective on Region-Based Memory Management](https://elsman.com/mlkit/pdf/retro.pdf)). The same review proposes to keep the report of fallbacks and to let CI fail on it.
- **Memory of many regions.** How large the bump heap of a stack starts (`parallelism.md`).
