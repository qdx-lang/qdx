---
title: Status
weight: 11
---

What exists, what does not, and what has changed. These pages describe the `main` branch as of 6 December 2026. The language has no version numbers yet.

If something is not listed under "Works today", assume it does not exist, even if another language has it.

## Works today

**The language**

- Functions, `let`, `let mut` (local SSA-lowered mutable bindings), blocks, `if` (with optional `else` defaulting to `()`), and calls in last position, to the function itself or any other, that run in constant stack.
- Compiler-threaded ambient values (`[pub] ambient name: T`, `[pub] ambient mut name: T`), `with` / `with mut` scoping and shadowing, automatic whole-program inference for private functions, explicit `using (...)` contracts on `pub fn` and `trait` methods, `extern qdx` blocks declaring OS and argument primitives under capabilities, and the `io` and `arguments` capabilities of `core`, implicitly provided in `main` and erased to zero runtime instructions.
- Calls with `self`, where a function whose first parameter is `self` is called with a dot, so a chain of calls reads in the order it runs.
- Traits, which name functions a type can have, with an `impl` for each type and constraints such as `T: shown + equatable` on a generic function, all resolved when the program is compiled.
- Derived functions, written once in a trait with `fold` and `build` over a type's fields, compile-time notes (`#[key = value, flag]`) on types, cases, fields and `main` (`#[name = "...", version = "..."]`), read via `field.notes`, `type_notes[T]()`, `case_notes_at[T](i)` and `value.case_notes()`, and compile-time refusals (`refuse(message)`), which every record and union without its own `impl` then has.
- The types `bool`, `bytes`, `never` and `entity`, integers of every common width (`u8` to `u64` and `i8` to `i64`), and the full 8-type 256-bit AVX2 integer SIMD family (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`), with wrapping arithmetic, conversions written `u32(x)`, and number literals typed by how they are used.
- Closed traits, such as `integer`, whose functions are checked once for every listed type.
- Records, record updates (`value with { field: expr }`), arbitrary-arity tuples (`()`, `(T,)`, `(A, B, ...)`, `t.0`, `let (a, b) = ...`), unions, and `match` with or-patterns (`a() | b() => ...`) that must cover every case.
- Results (`result[T, E]`, with `result[(), E]` for success with nothing to return), `?` with automatic single-case error-union wrapping, and `main` returning `result[i64, E]`.
- `==` and `<` on records, unions and lists, and `==` on world versions, by their contents.
- `test` declarations after a function, checked on every compile, and `qdx test`, which runs each test in its own process and directory, with reports that show the values a failing claim compared.
- Opaque types, which hide their cases and fields from other directories and are compared through a function they name.
- Type parameters on records, unions and functions, with type arguments worked out at each use.
- Lists of any type, with literals and `++`, and dynamic contiguous arrays `vec[T]` with O(1) indexing, `pushed`, `with_at`, `truncated`, `pop` (`vec_pop[T]`) and `++`.
- Function values, `fn(A) -> B`, and closures (`|a, b| ...`) that capture values, known by the BLAKE3 hash of their code, so equal code and captures are an equal value, and compared, ordered, hashed, shown, encoded, decoded and reported like any other value.
- Bit operators on every integer type, rotations, and hexadecimal literals.
- Components and worlds, declared in the language.
- Modules, where each directory is a module whose names stay private unless marked `pub`, and another directory's name is written with its address, as in `step@engine/physics`. There are no imports, and no two directories may depend on each other.
- `target os` blocks, which declare what differs per operating system with a branch for every OS the compiler builds for.
- Errors reported with file, line and column, reporting multiple independent type and signature errors together.
- A defined runtime error for division by zero.
- Regions, which give back the memory a block used and keep only its value.

**The toolchain**

- A compiler written in qdx that compiles itself and produces Linux x86-64 executables directly (`--target`, `--layout-seed`, `--symbols`), and Windows x86-64 executables of programs that reach no OS call of the library and no arguments (`--target x86_64-windows`).
- Compile-and-run from memory, with arguments (`qdx run`), and workspace output cleanup (`qdx clean`). A Windows program runs under WSL from a file in `build/run/` that is removed when it ends.
- Cached test execution (`qdx test`, `--no-cache`), mutation testing (`--mutants`) and static test/OS-reachability coverage (`--coverage`).
- A profile of every region's memory use, with `--profile-regions`.
- An exact count of the instructions a program runs, with `--count-instructions`.
- Deterministic benchmarking (`qdx bench`) of ordinary programs through `measure@std/bench` and `chosen_size@std/bench`, exact instruction, instruction-class and heap baselines (`--save`, `--compare`, `--fail-on-regression`), and pinned wall-clock timing (`--time`, `--layout-seeds`, `--pin-cpu`).
- A build program in qdx that rebuilds the compiler, checks it reproduces itself, and runs the tests and every example in these pages.

**The standard library**

- Bytes, with slicing, joining, comparing and searching, decimal parsing into any integer type (`parse` returning `result[T, parse_error]`), hexadecimal text, and bytes literals.
- SHA-256 and BLAKE3.
- Showing, hashing, encoding and test-reporting any value whose types allow it, through the traits `shown`, `hashed`, `encoded`, `decoded` (returning `result[..., decode_error]`) and `reported`, plus the `std/testing` runner.
- Lists of any [equatable]({{< relref "language#type-parameters" >}}) or [ordered]({{< relref "language#type-parameters" >}}) type (`reversed`, `sorted`, `sorted_by`, `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `contains`), and joining or splitting lists of bytes (`joined`, `lines`).
- Optional values (`maybe[T]` with `mapped`, `unwrap`, `unwrap_or`, `ok_or`), results (`result[T, E]` with `mapped`, `mapped_err`, `unwrap`, `unwrap_or`, `is_ok`, `is_err`), and balanced ordered maps (`map[K, V]`).
- Declarative command-line parsing (`std/cli`), deriving argument parsing, `--help`, three-line errors with exit status 2, and compile-time declaration checks from annotated unions and records.
- Files, directories, standard input (`read_stdin`, `read_stdin_line`), command-line arguments, and running other programs, returning `io_error`.

**The engine**

- Fixed-point arithmetic.
- Worlds of entities and components, with handles that detect stale references.
- Versions of a world that never change, share memory, and can be restored.
- A step that applies a list of changes in order and counts the ones it skipped.

## Not there yet

These are intended, and nothing below works today.

**The language**

- Freeing memory outside regions. A value kept from before a region is never freed, except the state a function calling itself last keeps through a region each round, which replaces the last round's.
- Loops are not planned. Repetition stays a function that calls itself.

**The toolchain**

- Pinned libraries in `build/libs/` with `qdx.lock`.
- Commands that let the tool itself describe the language, such as its grammar, its built-ins, and why a given program was rejected.
- A debugger.
- Any target other than `x86_64-linux` and `x86_64-windows`. On `x86_64-linux`, qdx supports an x86-64-v3 processor with Linux 5.14 or later, and a program on an older machine stops with a message where it first falls short.
- Most of a Windows program. A program built for `x86_64-windows` cannot print, read files, start programs, read the clock or read its arguments, since the Windows branches of `std/sys` only stop with a message that they are not built yet, and its stack does not grow past the 1 GiB it reserves. `extern` blocks for Windows system libraries and `--symbols` for Windows are not built yet. `qdx test` and `qdx bench` build only for the machine they run on.

**The standard library**

- Text handling beyond bytes, since there is no notion of characters or encodings.

**The engine**

- The game language, a declarative layer for writing a game's rules that produces the changes a step applies. Today the caller writes that part in qdx.
- Going through the entities that have a given component.
- The reason each skipped change was skipped. A step gives only a count.
- Text values in components.
- Seeded random numbers.
- A loop paced against a real clock.
- Drawing, input and sound.
- Saving and loading a world.
- A hash of a world, to compare versions made on different machines. `==` compares versions within one program.

## Undecided

- **Operators in traits.** A trait gives a type its functions, and `T: equatable` and `T: ordered` let a generic function compare its `T` values. Whether a type parameter can ask for `+` or other operators is open.
- **A distinct type for fixed-point numbers.** Today they are plain `i64`, so the compiler cannot catch one used as the other.
- **How many fraction bits fixed-point numbers have.** It is 16 today.
- **Freeing a world's storage.** Today it lives until the program ends, which suits a few long-lived worlds but not one made per replay.

## Known problems

- A `raw_` function given a wrong address crashes or corrupts the program.
- Joining many small pieces of text one at a time with `++` takes time that grows with the square of the size.
- `fixed_mul` wraps around, without warning, when its second value is larger than about two billion.
- Recovering a lost `bootstrap/qdx` through the `ocaml-seed` tag has never been tried.
- Leaving a region that keeps a value takes scratch memory of twice what the region used, which stays reserved on the heap afterwards.
- An address held as an `i64` is not moved when a region ends. If it points into the region, it is wrong afterwards.

## Changes

Newest first. A change that can break an existing program is marked.

**6 December 2026**

- `raw_kernel_call`, `raw_args`, `raw_arg_count` and `raw_arg` are reached only through an `extern qdx` block, so a test can no longer reach the OS or the arguments through them, and its cached result depends only on its code. **Breaking:** a bare call is an unknown function. Call `raw_kernel_call@std/os/linux` or `raw_args@std/os/linux`, use `arg_count` and `arg`, or declare the primitive in an `extern qdx` block with a capability.

- `core` declares `raw_arg_count` and `raw_arg` in an `extern qdx` block under `arguments`, and `std/os/linux` declares `raw_kernel_call` and `raw_args` under `io`, so the library reaches them only with the capability. Worlds take their pages from `raw_pages` and stop through `raw_stop`, so they no longer make Linux system calls and build for Windows too, and `std/bench` reads its counts with `raw_counted`. A write through `print` runs one more instruction. **Breaking:** `environment_addr@std/os/linux` uses `io`.

- `raw_pages` and `raw_pages_freed` map and give back pages outside the heap on both targets, and `raw_counted` reads one of the counts of `--count-instructions` while the program runs. Worlds and `std/bench` move onto them in a later change, so that they need no system call of their own.

- An `extern qdx` block declares `raw_kernel_call`, `raw_args`, `raw_arg_count` or `raw_arg` with the capability it needs, and every function in it must name one, so a test that reaches such a declaration is refused. These are the primitives whose result can change between two runs, and they can still be called without a block until `core` and `std` declare them in a later change. A function may now take the name of one of these four.

- `windows` joins `linux` as an OS a `target os` block names. A build keeps only the branch for the OS it builds for, and checks the whole program once more for every other OS, so building the compiler takes 4.4 s where it took 3.4 s. A name declared only in the branches for some OSes, used from anywhere else, is refused with `is declared only in a branch for linux, so code outside such a branch cannot use it`. `std/sys/fs`, `std/sys/process` and `std/sys/clock` have Windows branches whose functions stop with a message that they are not built for Windows yet, so `print` on Windows now builds and stops while running. **Breaking:** a `target os` block needs a `windows` branch.

- A Windows program now carries the PE checksum, and in place of a timestamp the end of a BLAKE3 hash of the file, marked by a REPRO debug entry as Microsoft's linker marks a reproducible build. Its timestamp was 0 before.

- A Windows program now carries a load configuration in `.rdata`, a security cookie in `.data` that Windows randomizes on every run, and the one base relocation it needs in `.reloc`, as Microsoft's linker lays them out, so its header can ask for Windows 10.0 and Windows refuses Windows 8.1 and older itself. The header asked for Windows 8 before, since Windows does not load a program that asks for more without a load configuration.

- A program can name itself with notes on `main`, as in `#[name = "mosaic", version = "1.2.0"]`. The compiler writes them into the executable as UAPI.8 package metadata, in the note `.note.package` on Linux and the section `.pkgnote` on Windows, and on Windows also as the version information Explorer shows. `main` is the only function that can carry notes, and the compiler reads only these two. A program without them compiles to the same bytes as before. **Breaking:** the message for notes on another function now reads `notes can only be attached to main, a record, a union, a union case or a field`.

- A Windows program now carries a resource section, with a manifest that declares it written for Windows 10 and 11, so Windows applies none of the compatibility workarounds it keeps for older programs. The writer takes any list of resources, ready for a program's own version information and icon.

- A Windows program now calls the Native API in `ntdll.dll` in place of `kernel32.dll`, and reads its standard error handle and the Windows build from the PEB. Its floor is now Windows 10 version 1809, build 17763. The PE header asks for Windows 8, the newest the loader accepts from a program without a manifest, and the program checks the build when it starts.

- Added the target `x86_64-windows`. `qdx build --target x86_64-windows` writes a PE executable that imports what its runtime calls from `kernel32.dll`, grows its heap with `VirtualAlloc`, runs `main` on a 1 GiB stack and stops with the target's message on an older machine. Windows 7 SP1 is its floor. `qdx run --target x86_64-windows` runs the program under WSL from a file in `build/run/` and removes it when the program ends, since Windows starts programs only from files. `raw_kernel_call` is refused on it, and `raw_arg_count` and `raw_arg` are refused until a Windows program can read its arguments. Linux programs compile to the same bytes as before.

- Added `own_id@std/process` and `own_id@std/sys/process`, the program's process id, over the new `sys_getpid@std/os/linux`.

**5 December 2026**

- The arguments a program was started with are a second capability, `arguments`. `arg_count` and `arg` are now functions in `core` that use it, over the built-ins `raw_arg_count` and `raw_arg`, which ask for nothing. A test that reaches them is refused as one that reaches `io` is, and the compiler no longer scans tests for `arg`, `arg_count` or `raw_args`. An `arg` outside the arguments now stops with `arg: index is outside the arguments` alone, since the library cannot name the caller's place. **Breaking:** a `pub fn` that reaches `arg` or `arg_count` must declare `using (arguments)`, and `parsed_command@std/cli`, `measure@std/bench`, `chosen_size@std/bench` and `run_tests@std/testing` now do.

- `io` is now a capability in full. `main` is given every ambient of type `()` and a test none, and a function asks for one by naming it in `using`, so its callers need it too, even when its own body reaches no OS call. The compiler no longer gates `raw_kernel_call`, so code that calls it directly reaches the OS on purpose. A test that reaches `print` or a file is refused with `uses the capability 'io', which is not available in tests`. **Breaking:** `with` no longer binds an ambient of type `()`, so no code can grant itself `io`.

- Added `std/sys/clock` with `monotonic_nanoseconds`, and `pinned_to_cpu@std/sys/process`. `std/bench`, `std/cli`, `tasks` and `print` now reach the OS only through `std/sys`, and `print_error` writes to standard error. `print` costs about 25 more instructions a call, as `--count-instructions` shows. **Breaking:** `write_fully`, which took a Linux file descriptor, is gone, so write standard error with `print_error`, or use `write_whole@std/sys/fs` on a `file`.

- Added `std/sys/process`, the OS layer's job for other programs. It starts a program or an image, waits for it with or without a time limit, and measures what it used, with its Linux calls in its `target os` block. `std/process` is written once on it and keeps its functions. The failure type of the OS layer is now `os_failure`, since starting a program fails the same ways as opening a file, and `or_io_error@std/io` names a path in one. An error from `own_image@std/process` or `own_path@std/process` names `<own executable>`, and `image_of@std/process` reports a failed write where it stopped the program. **Breaking:** `io_error_of@std/io` and `pointer_array@std/process` are gone, and `status_of_signal_base` moved from `std/os/linux` to `std/sys/process`.

- Added `std/sys/fs`, the first job of the OS layer. It works on files, directories and the standard streams through a `file` handle, reports one portable `os_failure`, and keeps its Linux calls in its `target os` block. `std/io` is written once on it, and `io_error_from@std/io` names a path in the `io_error` for a failure.

- `core/sys` moved whole to `std/os/linux`, since everything left in it was Linux's own, so `core` no longer knows any OS. **Breaking:** a program that names a name with `@core/sys` must write `@std/os/linux`.

- The `io` capability moved from `core/sys` to `core`, so it is written bare, as in `using (io)`. **Breaking:** a program that writes `io@core/sys` must write `io`.

- A bare name that is found neither in its directory nor in `core` is now looked up in the root of `std`, the files directly in `std/`, which the compiler reads only when a program needs it. A `pub` name there may not repeat one in `core`. `print`, `put` and `write_fully` moved there from `core`, which no longer reaches the OS, and are still written bare. `panic` and `status_failure` stay in `core`. A message names a function of the root of `std` bare, as it does one of `core`.

- The facts about the machine moved from `core/sys` to a new `core/machine`, since they hold on every OS. They are `word_size`, `bits_per_byte`, `word_bits`, `page_size`, `cache_line_size`, `byte_values` and the `counted_..._word` slots. `core/sys` keeps the Linux numbers. **Breaking:** a program that names one of them with `@core/sys` must write `@core/machine`.

- Added `target os` blocks. A file can declare items per operating system in `target os { linux => { ... } }`, where every OS the compiler builds for has a branch and `_` is refused, as in a `match`. Linux is the only OS today, so a block has one branch. A block sits at the top level of a file, and a branch holds declarations only.

**30 November 2026**

- A test no longer runs under Linux Landlock. The compiler already refuses a test that reaches an OS call, directly, through a function value or a closure, and a function that uses `io` cannot be a value at all, so Landlock guarded only against a test that breaks memory safety to attack its own runner. Each test now starts without the seven system calls it cost, and `qdx test` works on a kernel without Landlock, where it stopped as on an older machine. `run_image_confined` and `run_image_confined_timeout` in `std/process` are gone, the second as `run_image_timeout`, and so are `sys_prctl`, the three Landlock calls, `pr_set_no_new_privs`, `landlock_rule_path_beneath`, `landlock_fs_v1` and `open_path` in `core/sys`. **Breaking:** a program that names any of them must drop or rename it.

- An `others => derived self.f(...)` arm now passes the arguments it is written with. When the derived body was unrolled for the cases, it was given the function's own parameters, so `derived self.total(base + 100)` ran as `derived self.total(base)`.

- `write_file@std/io` writes into a device or a pipe in place, so `qdx build -o /dev/null` works. It failed with an internal `unwrap` message, and run as root it would have deleted `/dev/null` first. A directory at the path gives `is_a_directory` where it gave `already_exists`. `qdx build` and `qdx bench` now stop with `error: cannot write '<path>'` when they cannot write their output.

- `qdx bench --time` needs `--pin-cpu`, since no one core is right on every machine, and `--layout-seeds` below 1 is refused. Both stop with status 2. `--layout-seeds` shows its default of 1 in the help, `--save` and `--compare` show `<name>`, and `--help` is listed after the commands in `qdx --help`, where it read as an option of `qdx clean`. An unknown `--target` now ends its message with the usage line, as every command-line error does. `std/cli` takes `#[value = "name"]` to name an option's value, and gives `usage_line` and `refused_command_line` for a mistake found after parsing. **Breaking:** `qdx bench --time` without `--pin-cpu` is refused.

- A vector reader such as `u8x32_le_at` that reads outside its bytes now stops with `u8x32_le_at: offset is outside the bytes`, naming itself. It said `simd_le_at`.

- Added the built-in `opaque[T](value)`, which returns `value` while the compiler assumes nothing about it, so the work that made it cannot be worked out while compiling or removed. **Breaking:** a program with its own function named `opaque` must rename it.

- A benchmark is now an ordinary program. `#[bench]` and the `measure { ... }` block are gone. A benchmark's `main` takes its size from `chosen_size@std/bench(sizes)`, measures with `measure@std/bench(label, unit, scale, f)`, a library function that passes `f` and its result through `opaque`, and checks its result with `verified@std/bench(right)`. `qdx bench` asks the program for its sizes, and the program can also be built and run on its own. Counts move by a fixed amount for each benchmark, between 40 fewer and 5 more instructions at every size, since the body is now a closure call. A `measure` inside another is no longer refused. **Breaking:** a benchmark written with `#[bench]` must be rewritten this way.

- A tuple no longer accepts a comma after its last item, as in `(1, 2,)`, except a tuple of one item, as in `(1,)`. **Breaking:** such a comma must be removed.

- A file that cannot be read, as in `qdx run missing.qdx`, and a compiler with no `core` directory beside it, now stop with an `error:` line. Both stopped with an internal `unwrap` message.

**29 November 2026**

- `qdx build` and `qdx run` take `--target`, which names the processor and OS to build for, written as `x86_64-linux`. It is the one target today and the default. A name the compiler does not know stops the command with status 2 and lists the targets it can build for. A program on a machine older than its target now stops with `error: this program needs an x86-64-v3 processor and Linux 5.14 or later`. `x1_needed@core/sys` is now `older_machine@core/sys`, made from the new `processor_level` and `linux_minimum`, and the positional argument of `qdx bench` shows as `<file-or-dir>`. **Breaking:** a program that names `x1_needed` must name `older_machine`.

- A call to a copy of a generic function, such as a derived function for `list[arm]`, now passes the ambients that function uses. It passed none, so a derived function on a list that read an ambient was refused with an internal error, and one that changed an ambient could crash the program.

- Hashing frees what it makes for each group of functions that call each other, lowering frees what it makes for each function, and unboxing and inlining free what each of their passes makes. Building the compiler peaks at 368 MiB where it peaked at 405 MiB. Programs compile to the same code.

- Generating code frees what it makes for each function once its code is made. Building the compiler peaks at 405 MiB where it peaked at 637 MiB. Programs compile to the same code.

- Unrolling known calls frees what it makes for each function once that function is done, so the stage holds at most 51 MB at once where it held 228 MB. Programs compile to the same code.

- Finding which fields a derived body calls a function on takes one expansion of the body for each type, where it took one for each field that lacked the function. Building the compiler takes 2.8 s where it took 3.15 s. Programs compile to the same code.

- Each round of the uniqueness pass checks only the functions whose parameters, or whose callees' results, changed since they were last checked, where it checked every function in every round. Building the compiler takes 3.15 s where it took 3.7 s. Programs compile to the same code.

- The uniqueness pass works out which names the rest of a term reads in one pass from its end, where it collected them again at every `if`, block and `match`. Building the compiler takes 3.7 s where it took 5.5 s. Programs compile to the same code.

- The compiler frees what each stage makes once the stage is done, and what the uniqueness pass makes for each function, keeping only the results. Building the compiler peaks at 637 MiB where it peaked at 2.2 GiB, and takes 5.5 s where it took 6.1 s. Programs compile to the same code.

- Building the compiler takes 6.1 s and 2.2 GiB, where it took 10.7 s and 10.3 GiB, and `tasks -- check` takes 28.6 s where it took 43 s. Each function family with a derived body made the parser copy the program's list of functions once per function, and it now passes over them once. Deciding whether a derived function can be made for a type walked every path through the types its fields reach, and it now settles each type once per question and frees what the search made when it ends. Programs compile to the same code.

- `--profile-regions` no longer changes what a program computes when a region's record is returned in registers. The count read a register that held part of the record and wrote over two others, so the record came back wrong and the region's bytes were reported as a number near 2^64.

- A call given the wrong number of arguments is reported even when its result is used by a later dot call. The call is now typed by what its function returns, where before the later call failed first and its message hid the real one.

**28 November 2026**

- `std/io` makes and removes whole directory trees with `make_directories` and `remove_tree`, and `std/process` holds an executable in memory with `image_of`, opens a program's own executable with `own_image` and `own_path`, closes an image with `close_image`, and replaces the running program with `exec_image`. The compiler uses them in place of its own system calls, so it makes none of its own, and `tasks` uses them in place of its own copies. Programs compile to the same code.

- `others` can end a `match` on a field of `self` whose type is a union, such as `match self.kind` in a record that keeps its position beside its case, in an `impl` and in a family function. Each case it stands for runs the derived body of the record with that field's case known, so the case is read once. A `match` on anything other than `self` or such a field is refused with a message saying so, where before `others` took the cases of `self`'s type whatever the `match` was on. An `others` arm whose written function names its parameters as the derived body does, but in another order, passed them crossed, which is fixed. The compiler, built by itself, builds `tasks` in 0.99999 of the instructions, and benchmarks are unchanged.

- An `if` whose condition is known once a generic function is copied for its types, such as `type_holds[T, leaf]()` in a derived body for `list[T]`, keeps only the branch it takes, where it used to test a constant at run time.

- A `match` arm no longer loads a field whose name the function never reads, so `pair(a, b, c)` with only `a` used costs what `pair(a, _, _)` does, two fewer memory reads per match in that example. Benchmarks are unchanged, since they write `_`, and the compiler, built by itself, builds `tasks` in 0.99997 of the instructions.

- A derived function needs the trait or family function only on the fields its body, unrolled for the type, calls it on, so a field it leaves out with `type_holds` or keeps as it is needs nothing written for its type. Before, every field's type needed it. The compiler builds `tasks` in 1.00001 of the instructions, since a field is looked at more closely only when its type lacks the function.

- Functions that take `self` and share a name can have a derived function, written once as `fn f(self, ...) -> T derived { ... }`, which serves every record and union with no function of the family written for it, and the family's other functions can end a `match` with `others => derived self.f(...)`. A function of the family can be for one instance of a generic type, such as `list[i64]`, and comes before the derived one there. **Breaking:** a function whose `self` has no type was refused with a message saying `self` needs its type, and is now read as a derived function, so without a derived body the message says it needs one. Programs without such functions compile to the same code, and the compiler builds `tasks` in 1.00024 of the instructions, about half of it from the parser reading each function's parameters through one more step.

- `type_holds[A, B]()` says whether a value of `A` can contain a `B`, and `field.type` works in a `fold` as in a `build`. In a derived body, an `if` on a condition known once the body is unrolled for a type keeps only its branch, so `if type_holds[field.type, leaf]() { field.value.leaves(s) } else { s }` walks only the fields that can hold a `leaf`. Programs that do not use `type_holds` compile to the same code, and the compiler builds `tasks` in 1.00005 of the instructions.

**27 November 2026**

- Functions that take `self` can share a name when their `self` types are concrete and differ only in their arguments, so `total` can be declared for both `list[step]` and `list[arm]`, and a call finds the one for the value before the dot. A version for `list[T]` still covers every list and stays alone. Programs where no two such functions share a name compile to the same code, and finding out costs the compiler 0.03% of the instructions it takes to build `tasks`.
- A statement that starts with `if`, `match`, `with`, `region` or `{` ends at its closing brace, as in Rust, so `if late { count = count + 1; }` needs no `;` before the next line. Its value must be `()`. **Breaking:** such a statement followed by an operator, as in `if a { 1 } else { 2 } + 3` at the start of a line, is refused with a message saying to put it in parentheses.
- A function that calls `heap_size()` gets the same optimisations as any other, so a union it makes and matches itself is no longer made, and `heap_size()` there reports less. Benchmarks are unchanged.
- **Breaking:** the record `unit` is removed, since the empty tuple `()` means the same and works wherever a type does. A function that succeeds with nothing to return gives `result[(), E]` and `ok(value: ())`, and `write_file`, `make_directory` and `rename_file` in `std/io` now return `result[(), io_error]`. The message for an unknown type now lists tuples, `vec[T]`, the vector types and function types beside the other built-in types.
- **Breaking:** a closure that captures a value without a trait is refused when it reaches a use of that trait through the items of a `vec`, an ambient or a `let mut` name, as it already was through calls, records and lists. Such programs compiled before and gave an answer for a comparison the language says has none. Programs without capturing closures compile with the same instructions as before.
- Constant data, such as bytes literals, SIMD constants and records made only of constants, lives once in the executable's read-only data instead of being built when it is used. BLAKE3 over 64 KiB takes 0.965 of the instructions and 0.15 of the branches it did.
- A union made and matched in the same function is no longer made. Taking an item off a `vec` allocates nothing and runs 0.60 of the instructions it did.
- Inlining runs a second time, and an address with an index and a displacement takes one `lea`. SHA-256 written with parameters runs 0.955 of the instructions it did.
- An index into a `vec` or `bytes` that an earlier comparison already proved in range is no longer checked, and a `len` that a loop does not change is read once before it. Summing a `vec` runs 0.29 of the instructions it did, 3.8 times as fast.
- Added `qdx bench`, which runs the benchmarks in `benches/` and counts each one's instructions exactly, so a change can be compared with a saved result. With `--time` it measures time on one pinned processor instead. A bench program marks its entry with `#[bench]` and the code to count with `measure`, which keeps the optimizer from removing that code or computing it in advance. Numbers may now be written with `_` between digits, as in `1_000_000`. **Breaking:** `tasks -- bench` and `tasks -- compare` are removed.
- Running one test, or the tests of one directory, checks only what those tests need. Running a single test of the compiler from scratch takes about a thirteenth of the time it did, and the whole suite from scratch about 0.8.
- Fixed three places where the compiler used memory that grew with the square of the program's size: type variables kept in a `vec` that was copied on every change, derived functions over two values that wrote one arm for every pair of cases, and the analysis of `vec` updates. Building the compiler takes 0.38 of the time and 0.31 of the memory it did, and running the tests of `compiler/checked` from scratch 0.11 of the time.

**26 November 2026**

- OS calls need the capability `io@core/sys`, an ambient of type `()` that `main` is given and a test is not. Every `pub fn` in `core`, `std` and the compiler that reaches the operating system says so with `using (io@core/sys)`. The capability takes no register and no instruction.
- Added `ambient mut` and `let mut`. A name declared with them can be given a new value with `name = expr`, which the rest of the block and, for an ambient, the caller see, with no shared memory behind it. The compiler's IR passes use it in place of five records that only carried a counter back.
- Added ambients, values declared at the top of a file that every call below a `with` can read without passing them. A private function's ambients are worked out from its calls, and a `pub fn` or a trait function lists its own with `using`.
- Added tuples of any size, written `(a, b)` with the type `(A, B)`, read with `t.0` and taken apart with `let (a, b) = ...`. They have every derived function their element types have and cost what a record with the same fields would. An `if` without `else` now gives `()`, as does a block that ends with `;`.
- A function whose branches give records of the same shape returns them in registers even when a branch leaves a region. Added `read_stdin` and `read_stdin_line` to `std/io`. The compiler reports every independent type or signature error it finds instead of stopping at the first.
- Showing and encoding lists, `hex_of` and `quoted` take time that grows with the size of the result instead of its square, and comparing bytes, searching them and reading string escapes go 32 bytes at a time.

**25 November 2026**

- A record holding no addresses that a region gives back is returned in registers instead of being copied out of the region.
- `list.sorted` uses a stable merge sort instead of insertion sort, so its time grows as O(n log n) instead of O(n²).
- Added the eight 256-bit integer vector types, `u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4` and `i64x4`, kept in the processor's `ymm` registers. They can be fields of records and unions, items of lists and `vec`s, and kept out of a region. `core/simd.qdx` gives them comparison, showing, hashing and test reports. Searching bytes uses them, and BLAKE3 compresses eight chunks at once with them, hashing 2,030 MiB/s on one core, 2.71 times its speed before, with a constant 112 bytes of heap.
- Updating a `vec` that nothing reads again, with `pushed`, `with_at` or `truncated`, changes it in place, which the compiler proves with no count kept while the program runs. Pushing 16,000 items takes 0.073 ms instead of 285 ms, and sorting a `vec` is 2.07 times as fast as sorting a list, with 0.22 of its heap.
- Added `vec[T]`, a list kept in one block of memory, so reading any item takes the same time. `core/vec.qdx` gives it the functions lists have, `pop` and the traits its item type has.
- The compiler works out the size and alignment of every value in one place, which values wider than one word, such as the vector types, need.

**24 November 2026**

- BLAKE3 hashes without allocating and keeps its chaining values in registers through the whole tree, hashing 715 to 767 MiB/s on one core, 2.75 times its speed before, with a constant 112 bytes of heap where hashing 1 GiB kept 64 MiB.
- `--count-instructions` also counts pushes and pops, memory accesses, branches, calls, divisions and repeated string instructions. `qdx build` and `qdx run` take `--layout-seed`, which places functions in an order and with padding chosen by the seed, so a benchmark can show whether a change helped or only moved code.
- Added `qdx test --mutants`, which changes one operator, comparison or branch at a time in the functions a test covers, runs their tests, and lists each change no test caught with its place in the source. A change that compiles to the same machine code as the original, or that a comparison already proved cannot matter, is skipped without running.
- Each test process can reach only its own empty directory, which Linux Landlock enforces, so a test cannot read or change files that would make a cached result wrong.
- `qdx test` remembers results under `build/test/`. A directory whose files have not changed is not compiled at all, so testing the whole workspace a second time takes about 33 ms instead of 1.36 s, and a test whose code and the code it calls have not changed is not run again, even after edits elsewhere in the file. A failing test is never remembered, and `--no-cache` ignores what is. Added `stat_file`, `file_stat` and `rename_file` to `std/io`.
- Added `std/cli`, which derives a program's command line from a union of its commands, each a record of options described by notes. It gives `--help`, errors that suggest the closest spelling and end with status 2, and refuses a wrong declaration when compiling. `qdx` and `tasks` use it, so their options can come in any order and `qdx <command> --help` describes one command.
- Added notes, written `#[key = value, flag]` before a record, a union, a case or a field, which reflection reads from `core/note.qdx`, and `refuse(message)`, which stops compiling with a message pointing at the field, case or declaration a derived function or `impl` cannot handle.
- Tests run as library code. `program_tests()` gives a program's tests as function values, and `run_tests@std/testing` runs and reports them through the `reported` trait in `core/report.qdx`, which worlds now have too. **Breaking:** `qdx build --tests` is removed.
- Added `mapped`, `filtered`, `folded`, `any`, `all`, `first_where` and `sorted_by` on lists, `mapped` on `maybe`, and `mapped` and `mapped_err` on `result`, all taking function values.
- A call that passes a closure written at the call goes to a copy of the callee that takes the closure's captured values as parameters and calls its code directly. Summing 100,000 numbers through a capturing closure allocates nothing and runs 0.297 of the instructions it did, the same as the program written with direct calls.
- A closure needs a trait of its captured values only where it can reach a use of that trait, so one that captures a world can be called, passed and kept in a program that compares other closures of the same type. A trait that makes values from outside, such as `decode`, still needs it of every closure.

**22 November 2026**

- Closures capture the values of the names they use from the function around them, which a closure was refused for until now. A closure is made on the heap with its captured values, compared, ordered, hashed, shown, encoded and decoded through them after its code, copied out of a region with them, and refused where it is written when a captured value lacks a trait used on its function type, naming both. `function_at` now stops at a closure, which cannot be made without its captured values, and the new `function_hash_at[F](index)` gives the hash at any place. Programs that make no closure run the same code as before. The compiler builds `tasks` in 1.0038 of the instructions, 0.0013 of it from the compiler and the rest from reading the larger `core/function.qdx`, which every program pays at about 550 instructions a byte, and in 1.007 of the time (95%: 0.998 to 1.023).

- An `impl` for `function`, and a derived impl a function type needs, are now made for each function type in a last round of checking, after copying has followed every other call, instead of being copied from one generic body. Programs run the same instructions, and only the order of some functions in the image moves. The compiler builds `tasks` in the same number of instructions, in 1.005 of the time (95%: 0.993 to 1.020) with 13 fewer page faults.

- `fold` and `build` work in an `impl`'s functions as well as in a trait's derived body, unrolled for the `impl`'s type before the body is checked, so a trait without a derived body can walk a type's fields once. An `impl` for a type with no fields says so, and a misplaced `else` gets the same message as in a derived body.
- Added closures that use only their own parameters and names declared outside functions, written `|a, b| body` or `|| body`, with their types taken from the function type expected where they are written. A closure is lifted into a function of its own, so `|x| x + 1` is the same value as a named function with that code. A closure that uses a name of the function around it is refused for now, naming it. `||` where an expression starts is a closure with no parameters, and between two operands it still says `'||' is written 'or'`. Checking each function now carries the closures it holds, and the compiler builds `tasks` in 1.0024 of the instructions with 16 more page faults and no change in time that could be measured.
- A call that passes a named function to a parameter the callee calls through goes to a copy of the callee where those calls are direct, so they can be inlined like any other. A program that sums 100,000 numbers through a function argument twice and recurses 200,000 times through one runs 0.362 of the instructions it did, the same count as the program written with direct calls. A program that takes no function values skips the copying without walking anything.
- Added function values. A function's name used as a value gives a value of type `fn(A) -> B`, which is called like a function, kept in records, lists and unions, and known by the BLAKE3 hash of its checked code, so two functions with the same code are the same value. `core/function.qdx` gives every function type `equatable`, `ordered`, `hashed`, `shown`, `encoded` and `decoded`, written over the new shape functions `function_hash` and `function_at`, and derived traits reach function types too. A saved function value loads only as the same code, or gives the new `unknown_function` case of `decode_error`. A program that takes no function values runs the same code as before, and checks no `function` impl. The compiler builds `tasks` in 0.981 of the instructions with 1.01 of the page faults, most of them from reading `core/function.qdx`, but in about 1.035 of the time. That gap is within what code layout alone moves, and it stays unexplained until `P1a` can vary the layout or hardware counters can see the compiler.
- Finding the types a file declares looks only at the words that declare one, and an `impl` for a closed trait's parameter finds its functions by name. Compiling a program that uses nothing takes 0.874 of the instructions it did, and the compiler builds `tasks` in 0.956 of the instructions and about 0.965 of the time.
- Added `qdx build --symbols`, which writes a symbol table naming every function, so `objdump` and callgrind show where a program spends its instructions.
- **Breaking:** functions that take or give one byte use `u8`: `put`, `index_of_byte`, `with_byte_replaced` and the `byte` of `invalid_bool` in `decode_error`.
- **Breaking:** `int` is no longer a type. It is written `i64`, and the compiler says so wherever `int` is written as a type or a conversion.
- `core`, `std`, the engine, the compiler, the examples and the docs write `i64` where they wrote `int`.
- A number or a name whose integer type nothing has decided yet takes, before a dot, the only integer type that has the function, so `65.byte()` is a `u8`. **Breaking:** `byte` takes only a `u8`, so it can no longer stop the program, and a value worked out as an `i64` is converted first, as in `u8(code).byte()`.
- **Breaking:** removed `int_to_text`, `little_endian` and `big_endian` from `core`. `x.to_text()` writes any integer in decimal, and `to_le_bytes` and `to_be_bytes` write as many bytes as the type is wide, so `little_endian(4, n)` is `u32(n).to_le_bytes()`.
- SHA-256 in `std/crypto/sha256` works in `u32`, reading each word with one load. Hashing 16 MiB takes 0.866 of the cycles it did. **Breaking:** removed the built-ins `rotate_right_32`, `rotate_left_32`, `rotate_right_64` and `rotate_left_64`, which `rotate_right` and `rotate_left` on a `u32` or `u64` replace.
- Added `core/integer.qdx`, with the closed trait `integer` over every integer type and, written once over it, `largest` and `smallest`, the checked and saturating operations, `try_into`, `to_text`, `to_le_bytes` and `to_be_bytes`, and readers of signed and big-endian numbers from bytes. Every integer type has `equatable`, `ordered`, `shown`, `hashed`, `encoded` and `decoded`, and `encode` writes as many bytes as the type is wide. **Breaking:** `parse` gives the integer type its result goes to, `i64` when nothing says, and refuses a `-` for an unsigned type. Building `tasks` with the new `core` takes about 1.11 of the instructions it did.
- The lexer makes a position only for a token, finds a keyword by its first byte, and matches a symbol without copying the text. Compiling a program that uses nothing takes 0.83 of the instructions it did, and the compiler builds `tasks` in about 0.94 of the time.
- A build skips the tests of every directory other than the one it compiles, such as those of `core` and `std`, without reading them past their braces. Compiling a program that uses nothing takes 0.84 of the instructions it did.
- Added the built-ins `add_overflows`, `sub_overflows` and `mul_overflows` on every integer type, each the operation in the type's width and a read of the processor's flag, and `compare_with` on every integer type, which orders an unsigned type by its unsigned value.
- Added closed traits, written `trait whole = u8 | i16 | i64`. A function whose type parameter has one is checked once for each listed type, so its body can use operators, conversions, literals and dotted calls that every member allows, and an `impl` for that parameter is an `impl` for each member. A type parameter whose closed trait lists only integer types becomes `i64` when nothing decides it.
- Added the built-ins `rotate_right` and `rotate_left` on every integer type, which take their width from the type, `swap_bytes` on every integer type from 16 bits up, and `u16_le_at`, `u32_le_at` and `u64_le_at`, which read a number from bytes with one load and one bounds check. `byte` takes a `u8` with no range check. **Breaking:** `byte_at` gives a `u8`, so a byte used in `i64` arithmetic is converted with `i64(...)`.
- Added `result[T, E]`, `unit`, the `?` operator for `result` and `maybe` with single-case error-union wrapping, and `main` returning `result[int, E]`; added `unwrap`, `unwrap_or` and `is_ok`/`is_err` on `result`, and `unwrap`, `unwrap_or` and `ok_or` on `maybe`. **Breaking:** replaced `text_to_int` with signed `parse` returning `result[int, parse_error]`; changed `decode` and `decoded_value` to return `result[..., decode_error]`; added `io_error@std/io` and `io_error_of@std/io` and changed `read_file`, `write_file`, `make_directory` and `file_names` in `std/io` and `run_program`, `run_program_measured` and `run_image` in `std/process` (with `pipe2` child error reporting) to return `result[..., io_error@std/io]`. Added `sys_pipe2`, `open_close_on_exec` and `error_*` constants to `core/sys`.
- Leaving a region no longer clears the memory the region used, and keeping a value from it needs scratch of twice the region instead of three times. A region that keeps a small value out of 96 MB takes 36 ms instead of about 100.
- Every call in last position runs in constant stack, including functions that call each other and the right side of `and` and `or`. The compiler takes about 0.975 of the time it did.
- The stack grows as calls need it, limited only by the memory the system gives, instead of ending the program with no message past 8 MB. Comparing two values 1,000,000 levels deep through a first field now succeeds, and a recursion 50,000,000 calls deep takes 0.63 s.
- An arm or branch that stops the program, as one calling `panic` does, is placed after the ones that go on, so a loop runs straight through on its usual path, and small numbers and compares with 0 take shorter instructions. SHA-256 written with lists or records takes about 0.96 of the time, and the compiler about 0.975.

**21 November 2026**

- Compares joined by `and` and `or` jump as soon as one side decides instead of making a truth value first, and a number is loaded with the shortest instruction that holds it. The compiler runs 0.975 of the instructions it did and is 3% smaller.
- A function whose results are all union cases it makes gives back the case number and the fields in registers, and a `match` on its result tests the case number without the union being made. The compiler takes about 0.98 of the time it did, with 4% fewer page faults.
- Added or-patterns (`case1(...) | case2(...) => expr`) in `match` arms with full binder support across different positions and orders, keeping shared arm bodies unified through IR and code generation, and collapsed repetitive matches across the compiler. Building `tasks` runs 0.935 of the instructions it did, and the compiler is about 15% smaller.
- Added record updates (`value with { field: expr, ... }`), which build a new record with chosen fields replaced while keeping the rest unchanged, desugaring in the checker so existing optimisations apply.
- A function that calls itself last with the value of a region as an argument gives back each earlier round's state, so such a loop holds memory for one state however long it runs. SHA-256 written with records peaks at 32.8 MB instead of 48.9 MB on 16 MiB of input, and written with parameters runs about 0.92 of the time.
- Comparing two `bytes` values, which `==`, `<` and every map with `bytes` keys do, compares eight bytes at a time, and `len` keeps values in their registers. The compiler takes about 0.88 of the time it did.
- A list or other value written in the source and passed straight to a function that takes it apart is unrolled even when its elements are worked out, as in `[first, second].sum()`, so the value is never made. SHA-256 written with lists runs 0.524 of the instructions and about 0.29 of the time.
- A `match` reads the value it matches on from where the value already is, instead of copying it to the stack first. SHA-256 written with lists runs 0.825 of the instructions and about 0.96 of the time, and the compiler 0.920 of the instructions and about 0.975 of the time, with a binary 4% smaller.
- A parameter keeps the register its argument arrives in, a comparison of a number in a register compares it there, and a sum of two values that stay live is one `lea`. Allocating a million records runs 0.875 of the instructions and about 0.88 of the time, and SHA-256 written with records 0.862 of the instructions and about 0.96 of the time.
- A function that matches on a list or other value and calls itself with a part of it is unrolled where it is called with a value written in the source, including one passed unchanged through other functions, so each element gets its own copy of the body, with the element's numbers written into the code. SHA-256 written with records runs 0.635 of the instructions and about 0.77 of the time, written with parameters 0.619 and about 0.75, and written with lists 0.918 and about 0.94. The compiler runs about 1% more instructions building a program that unrolls nothing.
- A function whose body neither branches nor calls is inlined at every call, so the values around such a call keep their registers. SHA-256 written with lists runs 0.948 of the instructions and about 0.94 of the time, and a SHA-256 block written out round by round, calling small helpers from each round, runs 0.62 of the instructions and 0.61 of the cycles.
- A sum, difference, product, `&`, `|` or `^` that is only masked with `0xffffffff` is worked out in 32-bit instructions, so the mask costs nothing and a number in it fits the instruction whatever its size. SHA-256 runs about 0.97 of the instructions.
- A `let` whose value is another name costs nothing, which removes most of what inlining and unboxing leave behind. SHA-256 written with records runs 0.872 of the instructions and about 0.96 of the time, and allocating a million records 0.888 of the instructions and about 0.93 of the time.
- A function calling itself last copies the arguments it keeps on the stack through a free register instead of with `push` and `pop` on memory, and frees a register for this where none is left. SHA-256 written with records runs about 0.77 of the time, and written with parameters about 0.88.
- A function whose every result is a record it makes, a parameter it gives back whole, or a call to such a function, gives back the record's fields in registers and no longer makes it. SHA-256 written with records runs 0.847 of the instructions and about 0.93 of the cycles. The compiler runs about 2% more instructions building `tasks`.
- Each function reserves its whole frame with one instruction at entry, so a loop's tail call and the end of a block have nothing to undo. Allocating a million records runs 0.90 of the instructions and 12 to 23% fewer cycles.
- The code starts on a cache line, and a function that calls itself last is placed so that the point its loop jumps back to starts one, after padding that never runs. A frame offset within 128 bytes of `rbp` takes one byte instead of four, which made the compiler 9% smaller. Added `cache_line_size` to `core/sys`.
- Every branch of an `if` or `match` ends with its value in the register that value is kept in, the fields a `match` arm binds take registers, and a function calling itself last whose argument moves form a circle breaks it through a free register instead of memory. SHA-256 written with lists runs about 0.97 of the time, and written with records about 0.96.

**20 November 2026**

- Most values are computed straight into the register they are given instead of through `rax`, and making a record or joining bytes keeps every value not in `rax`, `rcx`, `rsi`, `rdi` or `r11`. SHA-256 written with records runs about 0.85 of the time, written with parameters about 0.93, and allocating a million records about 0.76.
- Values can be kept in `rcx` and `rdx` where no operation needs them as scratch, and when the registers run out, the value whose life ends last goes to the frame instead of the newest one. SHA-256 written with parameters runs 0.974 of the instructions and about 0.86 of the time.
- Programs need an x1 machine, an x86-64-v3 processor with Linux 5.14 or later. On an older machine, the first instruction or system call it lacks stops the program with a message, and nothing is checked in advance. A rotation by a written count is one `rorx`, `~a & b` is one `andn`, and a shift by a count in a register is `shlx`, `shrx` or `sarx`. SHA-256 written with parameters runs 0.941 of the instructions, and written with records 0.976 of the instructions and about 0.95 of the time. **Breaking:** a program, the compiler included, stops with a message on an older processor or kernel.
- A value read only in one arm of a `match` or `if` keeps its register across a call in another arm, a function calling itself last with more than eleven arguments moves them straight into place, and `x & 0xffffffff` is one 32-bit move. SHA-256 written with parameters runs 0.802 of the instructions, and written with records 0.929 of the instructions and about 0.91 of the time.
- Split the standard library into `core/` and addressed `std/` modules (`std/io`, `std/process`, `std/crypto/sha256`), moved the Linux system layer to `core/sys`, deleted `compiler/runtime/prelude.qdx` and the dead comparison routines of `compiler/codegen/order.qdx`, and removed the compiler's special rules for `std`. `equatable`, `ordered`, `bytes`, `list`, `map`, `shown`, `encoded`, `decoded`, `hashed` (now generic over `hasher`), `print`, `put` and `panic` live in `core/`. **Breaking:** file and path functions take `@std/io`, process functions and `pointer_array` take `@std/process`, SHA-256 takes `@std/crypto/sha256` (`sha256_start@std/crypto/sha256()` replaces `empty_digest` and `fingerprint`), Linux constants and helpers take `@core/sys`, and `has_item` and `has_key` are unified as `contains`.
- The code generator compiles the IR straight to machine code, keeps values in registers within a function, and passes the first eleven arguments in registers with the callee removing any stack arguments. Benchmarks run in 0.711 (`allocation`) to 0.932 (`sha256_parameters`) of their previous CPU time (`sha256_records` at 0.888, `sha256_lists` at 0.912).
- A function that makes a record or union case around the value of its call to itself, as `cons(head: x, tail: rest.mapped())` does, runs in constant stack, so building or mapping a list of a million items needs 23 KB of stack instead of about 55 MB.
- A record read only through its fields is no longer made, and a record parameter whose every call makes the record it passes is passed as its fields. Allocating a million records that are only read takes 0.043 of the time it did, and the SHA-256 written with records runs 0.583 of the instructions. `heap_size()` no longer counts a record that never needed making.
- The compiler no longer keeps a frame for every token of the program it reads, so a file of 8000 functions needs 599 KB of stack instead of about 9.8 MB, and building `tasks` needs 47 KB instead of 127 KB.
- Comparison is library code. `equatable` and `ordered` are traits with derived bodies, `equals` and `order`, and `==` and `<` on a record or union call them, while `int`, `bool`, `bytes`, `entity` and worlds stay machine comparisons, in generic code too. A directory may now write an `impl` of either trait for its own type. Added `compare_with` on `int` and `bytes`. Comparing records, unions and lists runs about 10% fewer instructions. **Breaking:** comparing two values deep through a field other than their last now uses stack, as the known problems say, and several comparison messages are worded as other trait messages are.

- The shape functions work in any function, not only a derived body, and each call in a generic function is worked out for the type it is copied for. Added `case_name_at[T](index)`. `case_named` is now an ordinary function of `core`, and `maybe` moved from `std` to `core`. A dot call passes over a plain function of the same name, as it does over a `self` function for another type. **Breaking:** a shape function on an `opaque` type, other than `type_name`, is refused.
- A function whose whole body is one call is inlined everywhere, and an argument that is already a variable is no longer copied when its function is inlined.
- List literals, `++` and the state of `fold` and `build` stand for ordinary names, `nil`, `cons`, `appended` and `part`, found from the file they are written in. `list`, `part`, `len` on lists and `appended` moved into `core/list.qdx`, and `list`, `nil` and `cons` are no longer reserved, so a directory that declares its own changes what the syntax makes there. `++` works on any type with an `appended`. The message for a left side without one now reads `left operand of '++' must be bytes or a type with 'appended', but is ...`.
- A function that takes `self` belongs to its `self` type, so one directory can declare `size` for `point` and `size` for `box`, and a program can declare `len` for its own type. A dot call takes the first directory that declares the name for the value's type, so a directory that declares it only for other types no longer hides the library's.

**19 November 2026**

- Added `core`, the part of the language kept as source beside `std`. A bare name is looked up in the file's own directory, then in `core`, then in `std`, and `core` is the directory of `int`, `bool` and `bytes` for dot calls. It starts with the trait `hasher`. **Breaking:** a name with the address `core` is refused, since `core`'s names are written bare.
- A trait function can take type parameters of its own, as in `fn hash[H: hasher](self, state: H) -> H`, and its `impl`s and derived bodies take them too.
- A dot call looks for its function in the directory of the value's type first, then in the file's own directory, then in the library. **Breaking:** an address that a dot call does not need is refused, and a call on a value that takes its type from its use is refused when the type's directory declares a function of the same name.

- A function in a directory the program only uses is checked when the program reaches it, so unused library code no longer costs every build. The program's own directories are still checked in full. Building `tasks/` runs 11% fewer instructions.
- Added the traits `hashed`, `shown`, `encoded` and `decoded` to the standard library, with `digest`, `fingerprint`, `encoded_value` and `decoded_value`, so any value can be hashed, shown and turned into bytes and back. A program's own declaration of one of these names still wins in its directory.
- A program's `test` can now reach a derived function. Before, the test runner dropped every function it had not read from source.
- The fields of a `pub opaque` type may use private types of its directory.
- Added the `others` arm. Inside an `impl`, a `match` may end with `others => derived self.f(...)`, which hands every case not written out to the derived version of `f`, so a pass over a tree writes only the cases it changes.
- Added derived functions. A trait function written `fn show(self) -> bytes derived { ... }` goes through a type's fields with `fold`, makes values with `build`, and asks about the type with `case_index`, `case_name`, `case_count`, `case_named` and `type_name`, so every record and union whose fields have the trait has it with no `impl`. **Breaking:** the prelude declares `part[V, S]`, so a program's own directory can no longer declare a top-level `part`.
- Added generic impls. `impl[T: shown] shown for list[T]` gives every `list[T]` whose `T` has `shown` the trait. A generic function may now call itself with a part of its type arguments, as such an impl does for the items of a `list[list[int]]`.
- Added traits. `trait shown { fn show(self) -> bytes }` names a function, `impl shown for point { ... }` gives a type its version, and a generic function asks for it as `T: shown`, with several joined by `+`. `equatable` and `ordered` are now traits declared in the prelude, with the same meaning. **Breaking:** an unknown constraint now says `'sortable' is not a trait`, and `trait`, `impl` and `for` start items.

- Added calls with `self`. A function whose first parameter is named `self` is called as `value.name(rest)`, and every other function as `name(arguments)`. The standard library, the engine and the compiler are written in the new form. **Breaking:** the built-ins `len`, `byte`, `byte_at`, `slice` and the rotations, the library functions shown with a dot on [the library page]({{< relref "library" >}}), and the functions a world declaration makes that take a version are now called with a dot, as in `text.len()`, and their plain form is an error that shows the right one.

**18 November 2026**

- A function called from exactly one place is inlined there, and functions `main` cannot reach are not generated.
- `==` and `<` on bytes compare with one machine instruction over the common length, instead of a loop in the prelude. The compiler runs 42% fewer instructions.
- The compiler lowers every function to an intermediate form and back before generating code, where later optimising passes will work. Programs build exactly as before.
- An operator keeps its left side in a register while a simple right side runs, instead of on the stack.

**17 November 2026**

- The rotations and `byte_at` take their arguments in registers, and a rotation by a written count is one instruction.
- A check that passes no longer jumps over its error message: each message moved to the end of the program.
- An `if` whose condition is a comparison jumps on the comparison directly.
- An operator whose operand is a number or a name no longer goes through the stack, and a shift by a written count or a division by a written number other than 0 and -1 is not tested. Programs run up to 27% fewer instructions.
- The heap doubles when it grows, instead of growing one page at a time, which makes allocating outside a region about 20% faster. A program the kernel will not give more memory now stops with `error: out of memory`; before, it went on and wrote past the end of its heap.
- `tasks -- bench` counts each benchmark built by the committed and by the new compiler.
- Added `tasks -- compare`, which times the benchmarks built by the committed and the new compiler against each other, and `run_program_measured` to the library.
- `sha256` rotates with `rotate_right_32` and runs 40% fewer instructions.
- Added the built-ins `rotate_right_32`, `rotate_left_32`, `rotate_right_64` and `rotate_left_64`, each one instruction. **Breaking:** their names are taken.
- Added `tasks -- bench`, which counts the instructions of the benchmarks in `tasks/benchmarks/`.
- Added `qdx build --count-instructions` and `qdx run --count-instructions`, which build a program that writes how many instructions it ran.
- `sha256` hashes each block inside a region and keeps no list per round, so it holds memory for one block at a time and runs about a third of the instructions it did.
- Added `sha256`, `hex_of`, `big_endian` and `quoted` to the standard library. Test reports and listings now write escapes such as `\x0a` with lower-case digits.
- A failing test's report quotes the claim from the source, so numbers keep their spelling, as in `0xFF` and `'a'`. **Breaking:** a claim can no longer put parentheses around a group of its `and` parts.
- Added the bit operators `&`, `|`, `^`, `~`, `<<`, `>>` and `>>>`, and hexadecimal literals such as `0xFF`. Mixing a bit operator with arithmetic or with a different bit operator needs parentheses. `&&` and `||` now say to write `and` and `or`, and `\x` escapes accept lower-case digits.
- `did you mean` now also suggests a type, and a name a world declaration makes, from a directory the program uses.
- A message about a file outside the program's own directory writes that directory's names without their address, as the file does.
- A name declared twice now says where the earlier declaration is.
- The build program moved from `build.qdx` to the `tasks/` directory. Run it with `bootstrap/qdx run tasks -- check`, or `-- seed` to reseed.
- Added `qdx build` and `qdx clean`. **Breaking:** `qdx <program> -o <output>` is now `qdx build <program> -o <output>`, and `qdx --tests` and `qdx --profile-regions` are now `qdx build --tests` and `qdx build --profile-regions`.
- A failing comparison of values that hold lists, nested values or several lines of text reports the path to the first difference and the two values there, and writes both in full to `left.txt` and `right.txt`.
- `qdx test` with no program runs the tests of every directory in the workspace that declares any, and reports a directory that does not compile as a failure without stopping the others. An interrupted run still names the test that was running.
- The compiler suite moved from `tests/` into case files in `tasks/cases/`, each holding a program and what the compiler must do with it, run in a workspace of its own. The tests of `std` and the engine's fixed-point numbers moved next to their functions as `test` declarations, and the build runs them with `qdx test`.
- Added `qdx test <program> [<test or function>]`, which runs each test in its own process and empty directory, prints only failures and a count, and reports a test that hangs when it is interrupted.
- Added `run_image` and `run_outcome` to `std/process.qdx`, and the numbers for directories, signals and polling to `std/sys`.
- Added `qdx --tests <program> -o <output>`, which builds the program's tests into an executable that lists them, or runs the one it is given and reports a failure with the claim and the values it compared.
- Added `test` declarations: `test name { claim }` after a function, or `test name stops "message" { ... }`. Each is checked when compiling and must call its function and use the result. Running them is not there yet.
- An executable holds only `main` and what it reaches, so unused library functions and every test are left out.
- `==` and `!=` compare two world versions by their contents, meaning the tick, the entities, the components and the result of the last step. A version that is no longer kept is equal only to itself. A record or union that holds a world can now be compared too.
- `map` is an opaque type. Two maps are equal when they hold the same entries, in whatever order the entries went in. Added `map_entry` and `map_entries`. **Breaking:** a program can no longer `match` on a map or make `map_node`; `empty_map()` is now a function, so a call like `let m: map[bytes, int] = empty_map();` is unchanged.
- `has_item` takes any equatable item type. **Breaking:** `same_texts` is gone. Write `a == b`.
- Added opaque types: `pub opaque record` and `pub opaque union` hide their cases and fields from other directories. An opaque type is compared through a function of its directory, named with `compared as` or `ordered as`, or not at all.
- Added `sys_mremap` and `remap_may_move` to `std/sys`.
- `==` and `!=` work on records, unions and lists, and compare their contents. `<`, `<=`, `>` and `>=` order them field by field, and lists item by item. A type that holds a world, or a `bool` for ordering, is refused with a message naming the field. `sorted` takes a list of records whose fields are ordered.
- A type parameter can be declared `T: equatable`, which allows `==` and `!=` on it. `T: ordered` still allows all six comparisons.
- The right side of a comparison takes its type from the left, so `items == []` compiles.

- No two directories may depend on each other, directly or through others. The compiler rejects a program whose directories use each other in a circle, and names each step. **Breaking:** two functions in different directories that call each other must move into one directory.
- The library's Linux numbers and raw-address helpers moved to `std/sys`, a directory written with its address: `page_size@std/sys`, `kernel_call@std/sys(...)`. `status_failure`, `mode_plain`, `mode_executable` and `write_fully` stay bare. **Breaking:** the `sys_`, `fd_`, `open_`, `seek_`, `protect_` and `map_` numbers, `kernel_call`, `word_size`, `page_size`, `byte_values`, `longest_path`, `environment_addr` and `pointer_array` need `@std/sys`, and `files_equal` is gone: compare two `read_file` results with `==`.
- Added `has_item`, `with_first_entry`, `is_file`, `is_directory`, `directory_part` and `after_last_slash` to the library.
- Added modules. A directory is a module, and a program is a directory or one file. A declaration is private to its directory unless `pub` comes before it. A name from another directory is written with its path from the workspace: `step@engine/physics(w)`. A bare name is looked up in the file's own directory, then in the standard library. **Breaking:** the command line takes one program, as in `qdx run game`, instead of a list of files, and the compiler now adds the standard library itself. `pub` is a reserved word, the engine's names need `@engine`, and the library's helper functions are private.
- The names the library and the prelude declare are no longer taken. A program can declare its own `sorted`, `found` or `map`, and reaches the library's with `sorted@std`.

**16 November 2026**

- Added `embed(path)`, which a constant uses to hold a file's contents, read when the program is compiled. **Breaking:** `embed` is a built-in name.
- Added `maybe[T]` and `map[K, V]` to the library, with `with_entry`, `value_of` and `map_height`. **Breaking:** `maybe`, `missing`, `found`, `map`, `empty_map`, `map_node` and the map's helpers are taken names.
- A function's type parameter can be declared `T: ordered`, which allows comparing its values and accepts `int` and `bytes`. The library's `sorted` takes a list of any ordered type.
- **Breaking:** the library's `bytes_equal` and `bytes_less` are gone. Write `a == b` and `a < b`.
- `==` and `!=` compare bytes by content, and `<`, `<=`, `>` and `>=` order them byte by byte. **Breaking:** `bytes_order` and `bytes_order_from` are taken names.
- A comparison whose left side stops the program, such as `halt(1) == 2`, no longer demands that the right side stop too.
- A world's step takes a `list[<world>_change]`, and a spawn takes a `list[<world>_part]`. **Breaking:** the generated unions `<world>_changes` and `<world>_parts` are gone. Write `arena_step(w, [change])` and `arena_spawn(parts: [part])`.
- The library uses `list[T]` in place of its own list of bytes. `reversed` takes any item type. **Breaking:** `bytes_list`, `bytes_nil`, `bytes_cons`, `one_bytes`, `bytes_count` and `appended` are gone, and `same_bytes_lists` is now `same_texts`. Write `[item]`, `len(items)` and `items ++ more`.
- Added `list[T]`, declared in every program, with literals `[a, b]`, and `++` and `len` for lists. **Breaking:** `list`, `nil`, `cons`, `list_appended` and `list_length` are taken names.
- Records, unions and functions can take type parameters, as in `union seq[T] { done(), more(head: T, tail: seq[T]) }` and `fn count[T](items: seq[T]) -> int`. Type arguments are worked out from the expected type and the values given, or written as `done[int]()`.
- Added `expect(holds)`, which stops the program with the place of the call when `holds` is false. **Breaking:** `expect` is a built-in name.
- `_` in a pattern stands for a field the arm ignores. **Breaking:** `_` can no longer be declared as a name.
- The fields of a record or union case can be named in any order when it is made. They are still evaluated in the order written.
- Added `++`, which appends bytes. A chain of them makes one block. **Breaking:** the built-in `concat` and the library's `concat3`, `concat4`, `concat5` and `concat_all` are gone. Write `a ++ b ++ c`, and `joined(items, "")` for a list.
- Added constants: `const page = 4096`. **Breaking:** `const` is a reserved word, and the kernel numbers in `std/sys.qdx` and the engine's `fixed_one` are constants now: write `mode_plain`, not `mode_plain()`.
- Added character literals: `'a'` is the byte 97, as an `int`.
- Added components, worlds and the `entity` type to the language. A world declaration makes its functions and change types, and only its step makes a new version. **Breaking:** `component`, `world` and `keeps` are reserved words, and the engine's `world_`, `snapshot_`, `step`, `replay` and command functions are gone, along with `engine/world.qdx`, `engine/schema.qdx`, `engine/blocks.qdx` and `engine/tick.qdx`.

**15 November 2026**

- `byte`, `byte_at`, `slice`, `concat`, `arg_count` and `arg` are built into the compiler instead of the library. A position outside the bytes or arguments, or a byte value outside 0 to 255, now stops the program with the place of the call. **Breaking:** `byte` used to keep only the lowest eight bits of a larger value, and the library's `copy_raw`, `same_raw`, `fill_replaced`, `fill_little_endian` and `store_word` are gone.
- The library and the compiler use the `raw_` functions only to talk to the kernel.
- **Breaking:** `raw_heap_mark` is replaced by the built-in `heap_size()`, which gives the bytes in use instead of an address. A difference of two readings is the same with either.
- **Breaking:** `raw_heap_reset` is removed. Wrap the work in a `region` instead: a region whose value is an `int` gives back the same memory, and one with any other value keeps that value safely.
- Added `--profile-regions`, which reports how much memory each region used and kept.
- A world keeps all of its storage outside the ordinary heap, so a world made inside a region survives it.
- Leaving a region runs copy routines the compiler writes for each type, not code from the library. `std/region.qdx` and its `region_` functions are gone.
- Added regions: `region { ... }` keeps the block's value and gives back the rest of the memory it used. **Breaking:** `region` is a reserved word and can no longer be a name.

**14 November 2026**

- The engine's world is stored in typed pools addressed by handles, and changed in place. **Breaking:** the earlier world, which returned a new world from every change, is gone, and components can no longer hold text.
- Added `raw_store`, `raw_copy`, `raw_heap_mark` and `raw_heap_reset`.
- Added the engine, with fixed-point numbers, the world and ticks.
- Division by zero stops the program with a message naming the place. Before, the processor ended the program. Dividing the smallest `int` by -1 now wraps around.
- The build is a qdx program, `build.qdx`. `make` and the shell test runner are gone.
- Added `run` to the compiler.
- Added `raw_kernel_call`, a system call with six arguments. **Breaking:** `raw_syscall`, with three, is removed. Use `kernel_call` from the library.
- Added running other programs, listing directories, and list helpers to the library.
- The compiler builds from `bootstrap/qdx`. OCaml is no longer needed.
- The compiler is written in qdx and compiles itself.
- Added the `never` type, `halt`, and hexadecimal escapes in bytes literals.
- Added `bytes`, the `raw_` functions, programs of several files, and the standard library. **Breaking:** `put` is a library function, no longer built in.
- Added unions and `match`. **Breaking:** every top-level name must now be unique across types, cases and functions.
- Added records.
- The first compiler, with functions, `int`, `bool`, `let`, `if` and arithmetic.
