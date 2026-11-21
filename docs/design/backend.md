# The backend

Status: partly built, 20 November 2026. This is step 9 of `performance.md`, written out. The code generator reads the IR directly, keeps values in registers by linear scan, and passes the first eleven arguments in registers with the callee removing stack arguments, as Generated code in `docs/content/internals.md` describes, and the reasons are under Reasons for the rules there. Live ranges by branch, direct self tail calls, 32-bit masks, the x1 check and instructions, ten value registers, join points, the narrow clobber set for allocation and one frame per function are built too, and `rax` as a value register was measured and dropped, with the reasons in `docs/content/internals.md`. Records returned as fields are built as well, as Records returned as fields and Calls in `docs/content/internals.md` describe. Left are masked sums in 32-bit instructions, fewer register moves, reuse in place and union results in registers.

## Requirements

1. **Nothing a program does changes.** The same output, the same exit status, the same messages at the same places.
2. **The rules of `stack.md` hold.** Nothing holds an address inside the stack except `rsp`, `rbp` and the saved `rbp` chain, `rbp` is only the frame pointer, the stack is touched in order and never more than a page below the lowest address already touched, no stack memory goes to the kernel, and `r13` is reserved. The growing stack and general tail calls are built on these later and must find them true.
3. **Registers never need to be found.** Regions move values only when a region ends, and nothing made before a region points into it. A register or a frame slot that holds an address is never updated by a routine, so no routine needs to know where values live.
4. **Every number comes from the machine or the program.** How many registers there are, which ones an instruction needs and how large a frame is are facts, never choices.
5. **Each part is measured as it lands.** `tasks -- bench` and `tasks -- compare` after each step below, and a step that does not pay is reworked or dropped.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed.

1. *(Built)* **Live ranges by branch, self tail calls and 32-bit masks,** documented under Generated code in `docs/content/internals.md`, with its numbers in `performance.md`.
2. *(Built)* **x1,** the `SIGILL` handler that gives an older machine its message and the instructions `rorx`, `andn`, `shlx`, `shrx` and `sarx`, documented in `docs/content/internals.md`.
3. *(Built)* **Value registers and the frame,** documented in `docs/content/internals.md`, where Reasons for the rules says why `rax` stays the accumulator.
4. *(Built)* **Records returned as fields,** documented in `docs/content/internals.md`.
5. **Masked sums in 32-bit instructions.** The low 32 bits of a sum, a difference, a product, an `and`, an `or`, an `xor` or a shift to the left depend only on the low 32 bits of what they read, and an x86-64 instruction on 32-bit registers clears the upper half of its result. So an expression whose result is masked to 32 bits is worked out in 32-bit instructions all the way, the mask emits nothing, and a constant that fits in 32 bits as unsigned becomes the instruction's number. A copy of `sha256_records` with its rounds written out by hand spent 304 zero-extending moves and 47 loads of whole 64-bit constants on each block, about 5.5 instructions a byte.
6. **Fewer register moves,** after unrolling in step 8 of `performance.md`, since the moves left depend on the code unrolling makes. The same copy made 547 moves from one register to another in each block, where OpenSSL's rounds, counted from their source, make about 416. Each move left is traced to its cause before anything is changed.
7. **Reuse in place,** from step 8 of `performance.md`, measured again now that its values live in registers.
8. **Union results in registers,** the last compiler step before `errors.md`, which needs it so that a call giving `ok(value: ...)` allocates nothing. A function whose every result is a union case made there, a parameter it gives back whole, or a call to such a function, gives the case number in `rax` and the case's fields in the registers after it, in the order records returned as fields use, when no case has more fields than are left, and a `match` on the result tests `rax` with no load. It follows records returned as fields, step 4, and reads the same conditions, with the case number as one more word.

## Sources

- Wimmer and Franz, Linear scan register allocation on SSA form, CGO 2010.
