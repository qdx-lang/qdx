# Capabilities and determinism (`C2`)

Status: steps 1 to 4 built as of 7 December 2026. Step 5 belongs to step 7b of `targets.md`. This design builds on the capabilities of `targets.md` and the ambients of `ambient.md`. It comes before step 7b of `targets.md`, whose `extern` blocks it gives a capability.

## What was wrong

A test's result is cached with a hash of the code it reaches, as `testing.md` describes, and that is sound only if nothing else decides the result. Before steps 1 to 3 landed on 6 December 2026, three things broke that guarantee.

- **The OS (fixed in steps 1 to 3).** `raw_kernel_call` needed no capability, so a test calling it directly could write to standard error. Linux Landlock was removed on 30 November 2026 because the compiler then refused a test that reached an OS call. Step 5 of `targets.md` removed that check on 5 December and gave the job to the capability check, which built-ins did not participate in until `extern qdx` landed.
- **The process's starting state (fixed in steps 1 to 3).** `arg_count` and `arg` asked for `arguments`, but `raw_arg_count`, `raw_arg` and `raw_args` were bare built-ins that asked for nothing. They are now reached only through `extern qdx` blocks under `arguments` or `io`.
- **Addresses (remaining, step 4).** `raw_addr` still gives an integer that changes on every run, since Linux places the heap at a random `brk` and Windows loads the image at a random base. `raw_addr("x")` was 133085664013416 on one run and 140672306494568 on the next.

The world runtime in `compiler/parse/runtime/world.qdx` also called `raw_kernel_call` for `mmap`, `munmap` and `write`, which prevented worlds from building on Windows. Step 2 moved it to `raw_pages`, `raw_pages_freed` and `raw_stop`.

## The principle

A test's result depends only on the code it reaches, which its hash covers, and on the compiler, which the cache key covers too. Anything whose result can differ between two runs of the same code stands behind a capability, and a test is given none.

A test is a claim that holds on every run. A test of something that changes between runs says nothing, so code that reaches the outside is not tested with `test` at all. It is kept thin, with its logic moved into pure functions, as the rule against printed output in `testing.md` already asks, and the cases in `tasks/cases/` run it for real.

Capabilities stay permissions. A capability that carries its operations, as Unison's abilities and Koka's effect handlers do, would let a test bind a fake world. The owner decided against that on 6 December 2026, since a fake makes it comfortable to keep logic tangled with IO, and the thin code at the edge has nothing a fake could check. An ambient that holds a value, such as the seeded `random` and the `clock` that `ambient.md` plans, is code, so it is in the hash, and a test may bind one.

## Declaring what reaches outside

A primitive exists only in the compiler today, so source has nowhere to write its capability, and a rule about primitives could only be a list in the compiler. Instead, every function whose body is not qdx code is declared in source in an `extern` block, with `using` as any function has.

```qdx
extern "ntdll.dll" {
  pub fn NtClose(handle: i64) -> u32 using (io)
}
```

```qdx
pub ambient arguments: ()

extern qdx {
  fn raw_args() -> pointer using (arguments)
}
```

- **`extern "<library>"`** declares functions a system library exports, as `targets.md` describes.
- **`extern qdx`** declares primitives the compiler provides whose result can differ between runs. The compiler knows which of its primitives those are, as it knows their types, and it provides them only through such a declaration. A block that names a primitive the compiler does not provide, or gives one a signature other than the compiler's, is refused.
- **What a block is for.** An `extern` block is only for access whose result is not deterministic, and `using` is what marks that access. A primitive that gives the same result on every run stays a built-in and is never put in a block just to give it a declaration in source. Naming a capability on every function is not a rule of its own. Today the compiler refuses a function without one, with `'NtClose' runs code outside the program, so it must name the capability it needs in 'using'`, and checks that one is named but never which, so it still names no capability itself.

Nothing else is new. Inference starts each function with the capabilities it declares and passes them to its callers, a test that reaches one is refused with the message it gets today, a function that uses one cannot be taken as a function value, and `main` is given every one. A library could declare a capability of its own to pass that check, but a test is given none, so the call still stays out of tests.

### The primitives behind `extern qdx`

- `raw_kernel_call`, declared in `std/os/linux` under `io`.
- `raw_args`, declared in `std/os/linux` under `io`, since the stack it points into is laid out by Linux. `environment_addr` is its one user there. The Linux branch of `std/sys/arguments` declares it again under `arguments`, since each declaration is a function of its own, so reading the arguments never needs `io`.
- `raw_arg_count` and `raw_arg` were primitives until 9 December 2026, declared in `core/arguments.qdx` under `arguments`, because each target reads the arguments its own way and `core` knows no OS. A Windows program gets one command line, and splitting it in the start routine would have been machine code that only a Windows case could check. The owner chose to read the arguments in `std/sys/arguments` instead, where the splitting is a pure function whose tests run on any host, so `arg_count` and `arg` moved to the root of `std` and both primitives went. `core/arguments.qdx` keeps only the capability.
- `raw_number_of` and `raw_pointer_at`, the two conversions of the next section, declared in `core/io.qdx` under `io`.

Every other built-in computes only from its arguments and from memory the program made, so it stays as it is.

### Uses that move off them

- **The world runtime** gets two primitives that each target provides, `raw_pages(count) -> pointer` and `raw_pages_freed(at: pointer, count: i64)`, written in each OS's module of `codegen/exec/memory`, which already maps memory for the heap. It stops through `raw_stop`. Getting memory decides nothing about a result, so neither needs a capability, and worlds then build for Windows too.
- **`std/bench`** reads its counters through `raw_counted(slot)`, which gives one of the counter words `core/machine` names. A count depends only on the code and the compiler, so it needs no capability, and `std/bench` no longer needs `raw_args`.

## Pointers

An address becomes a value of a new type, `pointer`, whose number cannot be read.

- `raw_addr(bytes)` gives a `pointer`. `raw_peek` and `raw_word` read through one, `raw_poke` and `raw_store` write through one, and `raw_copy` copies between two.
- `p.offset(n)` gives the pointer `n` bytes further on, or back for a negative `n`. `core` writes it over the primitive `raw_offset(p, n)`, since a built-in method holds its name against every plain function of that name in every program, and a name `core` declares can still be reused.
- `no_pointer()` is the pointer that is no address, as `no_entity()` is the entity that is none. A request for pages the OS refuses gives it, and the lists the OS reads end with it, so pure code can test for either without a number.
- `==` and `!=` compare two pointers, since both come from the same run, so the answer is the same on every run. There is no ordering, difference, hashing or encoding, since each would depend on where the OS placed memory. A loop over memory counts with an `i64` offset where it compared two pointers before, as `names_in_entries` in `std/sys/fs` does today.
- A pointer shows, and a test reports it, by where it lies, which is the same on every run. An address `n` bytes past the start of the heap shows as `heap+n`, any other address as `page+n` by its place in its page, and the pointer that is no address as `no_pointer()`. Every comparable value has a report that is the same on every run, as a function value is reported by its hash, so a test never has to leave a value out. The description is worked out only when something shows the pointer, so it costs nothing until then.
- `raw_store_pointer(at, p)` and `raw_pointer_word(at)` keep a pointer in memory and read it back as a pointer, which the structures the OS reads need, such as the argument list `execveat` takes. Building one stays pure, and its test still checks it. `raw_store_pointer` gives back `p` as a pointer, since the word `raw_store` leaves as its result would be the address's number.
- `raw_number_of(p) -> i64` and `raw_pointer_at(n) -> pointer` convert, under `io`, for code that hands a number to the OS or gets an address back from it.
- A parameter or result of an `extern "<library>"` function is an integer type or a `pointer`.
- In machine code a pointer is a word, so the type costs nothing when a program runs.
- The name is `pointer` because an address in qdx is where a declaration lives, as in `@std/io`.

Two other ways were weighed.

- **A safe way to build `bytes`**, so that pure code never touches raw memory and `raw_addr` could stand behind a capability. That needs a primitive that writes into `bytes` in place, on the path the hashing code depends on for speed, so it is kept as the point of comparison.
- **Fixed addresses in the runtime**, such as a heap at a constant address. Windows relocates the whole image, so this would mean dropping address randomization on both OSes, and it covers only the addresses the runtime picks. Rejected.

### What is the same on every run, measured

Measured on 7 December 2026 over 200 runs on Linux and 30 to 40 on Windows.

- Raw addresses differed on every run on both OSes. Offsets within the image and within the heap were the same on every run on both. Offsets between two mappings from `raw_pages` were the same on Linux and differed in about one Windows run in six, but a mapping's place within its page never changed.
- The order between areas was heap, pages, image on Linux and pages, heap, image on Windows, so a raw `<` would answer differently on the two OSes, and the distance from the heap to the image was random.
- Ordering and hashing by area and offset, worked out on each use, ran 4.9 and 2.8 times the instructions of the raw operation in a loop over 10,000 pointers. Inside one area the raw `<` is already the same on every run and a hash needs one subtraction, so both would cost almost nothing if every pointer pure code can reach lay in one reservation. On Windows a reservation of 1 GiB next to the image succeeded in 29 runs of 30 and one of 64 GiB in none, so the image cannot share it. The literals would have to be copied into it at the start, 71 KB in 19 µs for the compiler, and every use of a literal would run one more instruction, 0.59% of the instructions the compiler runs to build `tasks`. Nothing orders or hashes pointers today, so that cost would fall on every program for no user, and ordering and hashing stay out until something needs them.

### World versions

The world runtime used to pack the address of a world's store into each version's number. A version is now two words, the store's `pointer` and the number of the step that made it, kept in a vector register the way the vector types are, so it takes no heap and a stale version still stops with `this version is no longer kept`. One word cannot hold both without a number or memory per step: a version made on the heap grew it by 32 bytes on every step in a region, which `world_ticks_in_regions_leave_the_heap_where_it_was` refuses, and a step number kept in the low bits of the store's address would let a version from long ago pass for a newer one. A version takes 32 bytes in a record, a list or a `vec`, and each world operation splits and rebuilds it in a few instructions. Function values could not carry a vector at all, and a program that tried stopped the compiler, so they now carry vectors and versions as arguments, results and captured values, up to eight in a call through a value.

## What stays outside the guarantee

- Code that breaks memory safety on purpose, by reading past what it made or by writing a pointer with `raw_store_pointer` and reading the word back with `raw_word`, can still see what a run decides. This is the risk accepted when Landlock was removed.
- Running out of memory or stack depends on the machine, but it stops a test and never makes one pass.
- A test still starts in an empty directory of its own, which now guards nothing that the compiler does not, and it stays because it costs nothing and keeps a failing test's files apart.

## Order of work

1. The compiler learns the new forms while still providing the old primitives bare, in two reseeded parts.
   - 1a. Built: `extern qdx` and the rule. The parser makes each function of a block an ordinary function whose body calls the primitive at the address `<qdx>`, such as `raw_args@<qdx>`, which source cannot write, so inference, the refusal of a test and the rule against function values apply to it unchanged, and the inliner removes the call. `reaches_outside` in `compiler/check/builtins` matches every primitive, so a new one must say whether it reaches outside. A declaration may take the name of a primitive that does. Cases run a primitive through a block, refuse a test that reaches one, refuse a value ambient in `using`, and refuse a primitive that does not reach outside.
   - 1b. Built: `raw_pages`, `raw_pages_freed` and `raw_counted`. A page comes from `mmap` on Linux and `NtAllocateVirtualMemory` on Windows, and a request the OS refuses gives 0 on both, so the caller never sees an OS's error code. Every pass treats the three as it treats `raw_kernel_call`.
2. Built: `core`, `std` and the world runtime declare the primitives in `extern qdx` blocks and move off the ones they lose, and the compiler is reseeded. `core` keeps its declarations private, since only `arg_count` and `arg` need them. `environment_addr` reads the argument count from the first word at `raw_args()`, so starting a program needs `io` and not `arguments`. Worlds now run on Windows. Declaring `raw_kernel_call` through a block costs a write one more instruction, because inlining binds constant arguments to names, which `performance.md` records under `P10i`.
3. Built: the compiler provides those primitives only through `extern qdx`, and is reseeded. A bare call is an unknown function, and the message suggests the declaration in `std/os/linux`. The exception that let a declaration take a primitive's name went with the bare names. The test of the first section is now refused, as `test_cannot_reach_raw_kernel_call` shows.
4. `pointer`, in three reseeded stages, since the seed compiles today's `std`, where `raw_addr` gives an `i64`, and no one source can type the same name both ways.
   - 4a. Built: the type, `raw_offset`, `raw_store_pointer`, `raw_pointer_word`, `no_pointer` and the two conversions, which reach outside, and a twin with a `_p` suffix for every primitive whose address becomes a pointer: `raw_addr`, `raw_peek`, `raw_poke`, `raw_word`, `raw_store`, `raw_copy`, `raw_args`, `raw_pages` and `raw_pages_freed`. A twin shares its original's operation and differs only in its types, so no code generation changed for it. `pointer` takes every arm `entity` takes, except that a component cannot hold one. Nothing in `compiler/`, `core/` or `std/` uses them yet.
   - 4b. Built: `core`, `std`, the world runtime and the cases move onto the twins, `core` declares the conversions under `io` and `offset` over `raw_offset`, and the compiler gives the plain names their pointer types. Lowering turns the two conversions into their argument and `raw_offset` into an `add`, since types no longer matter there, which keeps a write through `print` at its 116 instructions. A pointer shows by where it lies through `raw_heap_offset` and `raw_page_offset`, as the next section measures. A world version is its store's `pointer` and its step's number, kept as a vector so it takes no heap, as the section after it explains, and function values learned to carry vectors to make that possible.
   - 4c. Built: everything moves from the twins to the plain names, and the twins are removed. The compiler that 4b seeded already gave the plain names their pointer types, so this took no stage of its own.
5. Step 7b of `targets.md` builds on these, and its `extern "ntdll.dll"` functions name `io`.

The docs change with each step. `language.md` loses the sentence that the compiler checks no built-in, and `testing.md` states the principle where it explains why a cached result is sound.

## Sources

- Unison abilities: <https://www.unison-lang.org/docs/fundamentals/abilities/>
- Koka effect handlers: <https://koka-lang.github.io/koka/doc/book.html>
- Rust's unsafe operations, which include calling into `extern` blocks: <https://doc.rust-lang.org/reference/unsafety.html>
- Safe Haskell, which marks the modules trusted to use unsafe features: <https://downloads.haskell.org/ghc/latest/docs/users_guide/exts/safe_haskell.html>
