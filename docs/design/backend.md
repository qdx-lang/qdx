# The backend

Status: partly built, 20 November 2026. This is step 9 of `performance.md`, written out. The code generator reads the IR directly, keeps values in eight registers by linear scan, and passes the first eleven arguments in registers with the callee removing stack arguments, as Generated code in `docs/content/internals.md` describes, and the reasons are under Reasons for the rules there. Live ranges by branch, direct self tail calls, 32-bit masks and the x1 check and instructions are built too. Left are allocating across all eleven value registers with one frame reservation, join-point coalescing and a narrow clobber set for allocation, constructed product results, and reuse in place.

## Requirements

1. **Nothing a program does changes.** The same output, the same exit status, the same messages at the same places.
2. **The rules of `stack.md` hold.** Nothing holds an address inside the stack except `rsp`, `rbp` and the saved `rbp` chain, `rbp` is only the frame pointer, the stack is touched in order and never more than a page below the lowest address already touched, no stack memory goes to the kernel, and `r13` is reserved. The growing stack and general tail calls are built on these later and must find them true.
3. **Registers never need to be found.** Regions move values only when a region ends, and nothing made before a region points into it. A register or a frame slot that holds an address is never updated by a routine, so no routine needs to know where values live.
4. **Every number comes from the machine or the program.** How many registers there are, which ones an instruction needs and how large a frame is are facts, never choices.
5. **Each part is measured as it lands.** `tasks -- bench` and `tasks -- compare` after each step below, and a step that does not pay is reworked or dropped.

## Instructions that need a particular register

x1 (Reasons for the rules in `docs/content/internals.md`) removed most of the places an instruction needs a particular register. What remains is a rotation by a count in a register, which needs the count in `cl`, division, which takes `rax` and `rdx`, `rep movsb`, which takes `rsi`, `rdi` and `rcx`, and `syscall`, which takes `rax`, `rdi`, `rsi`, `rdx`, `r10`, `r8` and `r9` and writes `rax`, `rcx` and `r11`. These are constraints the allocator sees at that instruction, as below.

## Registers

Today `rax`, `rcx` and `rdx` are scratch for the operations, and only `rbx`, `rsi`, `rdi` and `r8` to `r12` hold values. With the constraints above known at each instruction, all eleven become value registers.

| Registers | Use |
| --- | --- |
| `rsp`, `rbp` | The stack pointer and the frame pointer. |
| `r13` | The block of slots of the running thread, as `stack.md` describes. |
| `r14`, `r15` | The end of the heap's memory and the next free address. |
| `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11`, `rbx`, `r12` | Values. |

- **Fixed registers.** An instruction that needs a particular register takes it at that position, and a value holding it there is moved first.
- **Join points.** A `let` bound to an `if` or `match` gets one register, and the end of every branch moves its value there. The allocator prefers to give each branch's last value that same register, so most of these moves disappear.
- **The frame** is `push rbp`, `mov rbp, rsp`, and one `sub rsp, N` for the function's slots, where `N` is the number of slots it needs times eight, in place of a push for each local. When `N` is a page or more, the frame is reserved a page at a time with a write at `[rsp]` after each step, as `stack.md` rule 3 requires.
- **Allocation.** The allocation routine is the hottest call, so it states exactly what it writes, `rax`, `rcx`, `rsi`, `rdi` and `r11`, and a value in any other register lives across it. Every other routine and every function call ends every value register.

## Constructed product results

A function whose result is always a record made in tail position, as `sha256_round` makes its state, and whose callers only read the result's fields or pass it on to another call that does, returns the fields in registers instead of a record. Results come back in `rax`, then `rdx`, `rcx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11`, `rbx` and `r12`, so a record of at most eleven fields qualifies, which is the machine's limit. The caller then binds each field to a value, as step 7 of `performance.md` already does for a record made in scope. A function that calls itself last returns what its own call returns, so a loop like `sha256_rounds` that gives back its state passes the fields through. This is the part of step 7 that waited for this backend.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed.

1. *(Built)* **Live ranges by branch, self tail calls and 32-bit masks,** documented under Generated code in `docs/content/internals.md`, with its numbers in `performance.md`.
2. *(Built)* **x1,** the `SIGILL` handler that gives an older machine its message and the instructions `rorx`, `andn`, `shlx`, `shrx` and `sarx`, documented in `docs/content/internals.md`.
3. **All eleven value registers**, partly built. `rcx` and `rdx` hold values where no operation uses them as scratch, the name whose life ends last gives up its register, most values are computed straight into their register, and making a record or joining bytes loses only the registers the allocation routine writes, all documented in `docs/content/internals.md`. Left are `rax` as a value register, join-point coalescing and one `sub rsp, N` frame.
4. **Constructed product results.**
5. **Reuse in place,** from step 8 of `performance.md`, measured again now that its values live in registers.

## Sources

- Wimmer and Franz, Linear scan register allocation on SSA form, CGO 2010.
