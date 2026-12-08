# Targets

Status: decided 27 November 2026, steps 1 to 6, 7a and 7b built. qdx will run on Windows as well as Linux. When this was decided, Linux was assumed in `core/sys`, `std` and `codegen/exec`, and nothing marked where in source. This design makes the target a concept of the compiler, gives source one checked way to choose code per OS, and keeps every OS-specific piece in a place named for its OS.

## What was wrong originally

Before steps 1 to 6 and 7a landed:

The only way to reach the OS was `raw_kernel_call`, which ran a Linux system call by number. Windows has no stable system call numbers, since they change between Windows builds, and a program is expected to call functions exported by system DLLs such as `ntdll.dll` and `kernel32.dll`.

`core/sys` held four kinds of thing in one file: machine constants (`word_size`, `page_size`), Linux ABI numbers (system call numbers, `open` flags, `stat` offsets), runtime counter slots, and the `io` capability. Step 4 split these into `core/machine`, `core/io.qdx`, `std/os/linux` and `std/sys`.

`print` in `core`, along with `std/io` and `std/process`, called Linux system calls directly, and source had no way to declare OS-specific code. Steps 2, 4 and 7a added `target os` blocks (`linux` and `windows`) and the portable `std/sys` layer.

The compiler wrote ELF only until step 6 added PE, and before step 3 gathered Linux runtime code under `compiler/codegen/exec/` (`start/linux`, `memory/linux`, `machine/linux`, `profile`, `elf`), Linux was spread through the code generator. `raw_kernel_call` still emits Linux `syscall` directly from `codegen/` (now gated by `extern qdx` and `io`).

The `io` capability previously gated `raw_kernel_call` directly instead of the portable functions a program calls. Step 5 and `capabilities.md` steps 1 to 3 replaced that with capability declarations on portable functions and `extern` blocks.

## Which standards apply

qdx follows a standard only where something outside it reads the result.

- **Inside qdx, none.** The calling convention, the runtime layout, the heap, regions, how a target chooses its code and how the compiler organises its runtime are qdx's own, as they are today.
- **At the OS boundary, the OS's.** Windows loads only a valid PE file and reads the minimum version in its header, Linux sets up a process its own way, and a call into a DLL uses the Windows x64 calling convention for that call only. A C ABI matters only if qdx calls a C library, and only at that call.
- **In names people and agents type, the familiar ones.** qdx is written by agents that have never seen it, so a target is `x86_64-linux` or `x86_64-windows`, as Zig and LLVM write it, and the processor level is `x86-64-v3`, as GCC, Clang and Rust write it.

## The target

A target is a processor family and an OS, `x86_64-linux` or `x86_64-windows`. `qdx build`, `run`, `test` and `bench` build for the machine the compiler runs on, and `--target` names another. The processor level is a separate setting and fixed at `x86-64-v3`, the only level qdx supports, so it needs no flag until a second level arrives.

Each target records in the compiler its minimum OS version and the reason for it, which is the oldest version that has every feature its runtime calls. Linux stays at 5.14, because the growing stack needs `AT_MINSIGSTKSZ`. The Windows minimum is whatever the Windows runtime turns out to need, worked out the same way and not picked in advance. Step 6 first set it at Windows 7 SP1, the first release that keeps the `ymm` registers AVX2 uses. On 6 December 2026 the owner raised the Windows floor to Windows 10 version 1809, build 17763, which gives real console handles and `WaitOnAddress` from Windows 8, POSIX rename-over-open semantics from version 1607, and LTSC 2019 support until January 2029. With it the runtime calls `ntdll.dll` alone.

The minimum is enforced where the OS allows it to cost nothing.

- **Windows** reads the subsystem version of the PE header when it loads a program and refuses an older system before any qdx code runs. The header asks for Windows 10.0, so Windows refuses 8.1 and older itself. A program that asks for more than 6.2 loads only with a load configuration, which the first PE writer did not write, and for a while the header asked for 6.2 because of it. The header cannot say a build, so the start routine reads the build from the PEB and stops with `error: this program needs an x86-64-v3 processor and Windows 10 1809 or later` on an older one, which costs a compare and a jump.
- **Linux** ignores such a field in a static program, so the rule `x1` has today stays. A program stops at the first missing system call or instruction with `error: this program needs an x86-64-v3 processor and Linux 5.14 or later`.

The docs state each minimum and its reason, and the check compares them with what the compiler records. The name `x1` goes, since it bundled a processor level and a kernel into one word that a second OS would make mean two things.

## Choosing code per OS

A `target os` block declares items for each OS, as Rust's `cfg_if!` groups items under one condition.

```qdx
target os {
  linux => {
    const sys_write = 1
    pub fn write_out(fd: i64, data: bytes) -> i64 using (io) { ... }
  },
  windows => {
    pub fn write_out(fd: i64, data: bytes) -> i64 using (io) { ... }
  }
}
```

It differs from `cfg_if!` in two ways, both taken from how `match` works in qdx.

- **Every OS is named.** There is no `else`, for the reason `_ =>` is refused in a `match`. The compiler keeps the list of OSes it can target, and a block missing one is refused. The list holds only `linux` until the Windows target lands, and adding `windows` then turns every block that lacks it into a compile error, so the work left is a list the compiler prints.
- **Every branch is checked on every build.** Rust checks only the branch for the target being built, so Windows code can break unnoticed on a Linux machine. Here every branch is parsed, resolved and type-checked on every compile, as tests are, and only the branch for the target goes on to code generation. A name declared in more than one branch has the same signature in each. A name declared only for some OSes, such as a Linux-only function in `std/os/linux`, can be used only from code in a branch for those OSes, so calling it from portable code or from a `windows` branch is refused on any machine, where Rust finds the mistake only when building for the other OS.

A `target os` block holds declarations only and sits at the top level of a file. A function whose body differs per OS calls a function that the block declares, so there is one form and a reader finds every OS's version in one place. The compiler knows its own targets and no library, so the block is a general primitive under the rule that the compiler knows only primitives.

## Reaching the OS

There is one primitive per mechanism. Both were first left unchecked, like the other `raw_` functions, and `capabilities.md` (`C2`) now puts each behind a capability.

- **`raw_kernel_call`** runs a Linux system call. It exists only on Linux targets, and using it on another is refused, which the Linux branch of a `target os` block never does.
- **An `extern` block** declares functions that a system library exports, as Rust's `extern` blocks do.

```qdx
target os {
  windows => {
    extern "ntdll.dll" {
      fn NtClose(handle: i64) -> u32 using (io)
    }
  }
}
```

The library's Windows branches name the Native API in `ntdll.dll`, as the runtime does, and `kernel32.dll` only where `ntdll.dll` is not enough, which is starting another program, since a process made with `NtCreateUserProcess` must also be registered with the Windows subsystem. A call to such a function uses the Windows x64 calling convention for that call only, and the compiler writes the PE import table from the blocks the program reaches. Parameters and results are integer types or the `pointer` of `capabilities.md`, since that is all the boundary carries. Linux shared libraries, which the engine will need for the GPU, sound and windows, use the same block once qdx links them, and that is a design of its own.

These rules for the block were settled on 6 December 2026, for step 7b.

- **Where it sits.** A block sits at the top level of a file or of a branch, as any declaration does. A Linux build that reaches a call to one of its functions refuses it, as a Windows build refuses `raw_kernel_call`, with `'NtClose' calls into ntdll.dll, so it cannot be built for x86_64-linux`. The block needs no rule of its own to keep it out of portable code, since step 7d limits `std/os/windows`, where every block of the library lives, to `windows` branches.
- **What it holds.** A block holds functions without bodies, each `pub` or private like any other and named exactly as the library exports it, as `NtClose` is. A parameter has an integer type or is a `pointer`, and so does the result, which is left out for a function that returns nothing. Each function names the capability it needs in `using`, as `capabilities.md` requires of every function whose body is not qdx code, and the library's blocks name `io`. A status a function returns is a `u32`, so its codes are written in hex as Microsoft writes them, each a named constant. A function has no type parameters, notes or tests, and qdx gives no way to rename it, since nothing yet needs one.
- **How it is checked.** Each function becomes a signature whose built-in is `m_extern(library, name)`, so it is checked, hashed and lowered as `raw_kernel_call` is. Every pass that matches on built-ins treats it as it treats `raw_kernel_call`, which already never folds, drops or reorders a call that reaches the OS, and holds no value in a register across one. The hash mixes in the library and the name, so two functions with one signature keep two identities. A call needs the capability its function names, so inference passes it to every caller and a test never reaches one.
- **How a call is made.** The arguments are pushed as for any built-in. The routine in `exec/start/windows` that the runtime calls `ntdll.dll` through opens a frame sized for the call's arguments, moves the first four into `rcx`, `rdx`, `r8` and `r9` and the rest above the shadow space, calls through the import's slot, closes the frame, drops the arguments and narrows `rax` to the result's type. The import is a `to_import` destination like the runtime's own, so the PE writer lists it with no change.

## Capabilities on portable functions

The capability belongs on what a program calls, not on how the OS is reached.

- **The entry binds every ambient whose type is `()`.** Such an ambient carries no value, so it can only mean permission, and `main` holds every capability. Nothing in the compiler names `io` or the module that declares it.
- **A test gets no ambients.** A test that reaches `read_file` fails with the ordinary error that `io` is not bound, which replaces the name checks on `raw_kernel_call` and `raw_args` in `compiler/check/func/tests.qdx` and `compiler/check/tests/tests.qdx`.
- **The portable functions declare what they need.** `print`, `read_file` and the rest say `using (io)`, and the arguments a program was started with become a second capability, `arguments`, required by `arg_count` and `arg`, whose builtins become `raw_arg_count` and `raw_arg`.
- **The compiler names no capability.** `find_io_ambient` and the special case for `raw_kernel_call` in ambient inference are deleted. That step initially left `raw_kernel_call` and the functions of `extern` blocks unchecked, which let a test reach the OS. `capabilities.md` replaced that with a single rule requiring every function whose body is not qdx code to be declared in an `extern` block with a capability, which the compiler checks without knowing which capability it is.
- **A declared capability is a requirement.** With nothing in a body reaching `io`, a function asks for it by naming it in `using`, so inference starts each function with the capabilities it declares, its callers inherit them, and a declared capability is never unused. A non-capability ambient still has to be read.
- **No code grants itself a capability.** `with` refuses to bind an ambient of type `()`, decided on 5 December 2026 when building this step. Without the rule any function, a test among them, could write `with io = () { ... }`, and the static check is all that keeps a test from the file system since Landlock was removed. A test is checked for capabilities before any function value is, so a test that reaches `io` is named itself, not through the list of tests that takes it as a value.

## The layers

The libraries are layered as Rust's are. Its `core` knows no OS, `std` holds everything that does on a private `sys` layer, and a prelude makes everyday names such as `println!` usable without an import, though `println!` lives in `std`. qdx takes the same shape, with two differences that its rules allow.

- **`core` knows no OS.** `core/sys` goes. Its facts about the machine, such as `word_size` and `page_size`, and the compiler's runtime layout, such as the counter slots, move to a portable `core/machine`, and its Linux numbers and wrappers move to `std/sys`. `panic` stays in `core`, since it stops through `raw_stop`, which the compiler provides on every target as Rust's panic handler is provided from above.
- **The root of `std` is the prelude.** A bare name is looked up in its own directory, then in `core`, then in the files directly in `std/`, but not in its subdirectories. `print` moves there from `core`, so it stays bare. Unlike Rust's prelude, nothing is put in scope blindly, since the root of `std` is loaded only when a bare name is found neither in its directory nor in `core`, and a program that never names `print` never loads it. A name in the root of `std` may not repeat one in `core`, so a bare name has one meaning. The prelude needs no special status for the OS, because `print` says `using (io)`, so a pure function that calls it is refused by the capability check with the reason named.
- **`std/sys` is the only place in the libraries that knows the OS.** It is grouped by job, as `std/sys/fs`, `std/sys/process` and `std/sys/output`, and each holds one `target os` block with every OS's version side by side. Rust's own `std::sys` is moving from a module per platform to a module per job in the same way.
- **`std/io`, `std/process` and the root of `std`** are written once on `std/sys`.
- **`std/os/linux` and `std/os/windows`** are public, as Rust's `std::os` is, and give features only one OS has, such as `pidfd` on Linux, used only from a branch for that OS.

The compiler has no `target os` block, since it reaches its host only through `std`. What it writes into every executable for its target is grouped by job too in `codegen/exec`, with every OS's version beside the others in each job, as `layout.md` lays out. Each OS's module there declares the numbers it writes, such as `sys_mmap` in `exec/memory/linux`, and `codegen/target` holds each target's minimums. They cannot come from `std/sys`, whose branch is the one for the host the compiler was built for, and not the target it is building for, so a number the library also calls by is written in both places, each fixed by the OS's stable ABI.

## Windows specifics to settle when its runtime is built

- **Text.** Windows passes paths and arguments as UTF-16, and qdx has only bytes. The Windows branch of `std` converts bytes it treats as UTF-8 to UTF-16 at each call and back, which works on every Windows 10. The alternative, a manifest that switches the process to UTF-8, needs Windows 10 version 1903 and a resource in the executable, so it would raise the minimum for no gain.
- **The stack.** `stack.md` already settles how the stack grows on Windows, with a vectored exception handler that keeps the bounds in the thread's TEB.
- **Running tests.** The owner works in WSL, where a Windows executable runs directly from Linux, so `qdx test --target x86_64-windows` can run its tests on the same machine. WSL hands Windows the program's path, and Windows starts a program only from a file, so a Windows program cannot run from memory as `qdx run` runs a Linux one. Step 6 found this, and `qdx run` writes a Windows program to `build/run/` and removes it when it ends.
- **Isolation of tests.** Linux's Landlock confinement was removed on 30 November 2026, when the compiler refused a test that reached any OS call and nothing was found that Landlock guarded and the static check did not. Step 5 removed that check, which let a test reach the OS through `raw_kernel_call` until steps 1 to 3 of `capabilities.md` put every primitive that reaches outside behind a capability on 6 December 2026. Tests need no OS confinement on either system.

## Order of work

1. Built: the target in the compiler, in `compiler/codegen/target`, with `--target` on `qdx build` and `qdx run`, the minimums in `compiler/codegen/target` that the new message for an older machine is made from, and `x1` replaced in the docs and messages. `qdx test` and `qdx bench` build for the machine they run on and take `--target` when a second target can run there, as under WSL. The check that compares the minimums the docs state with `compiler/codegen/target` is still to come.
2. Built: `target os` blocks in `compiler/parse/target_os.qdx`, with every OS named, `_`, an unknown OS, a second branch for one OS and a block inside a branch refused, and the declarations of a branch added to the program, while the list holds only `linux`. With one OS a block has one branch, and that branch is always the target's, so the rules that compare branches cannot be broken by any program yet and wait for step 7. The list of OSes sits in the parser, its one user, until step 7 gives the target its OS from it.
3. Built: the jobs in `codegen/exec`, `start`, `memory`, `machine`, `profile` and `elf`, each with its `linux` module where it has one, gathering the system calls out of `compiler/codegen` with no change to the code it produces, which is step 3 of `layout.md`. `profile` has no `linux` module, since it writes through the routines `start` provides. Signal handlers are installed by `memory/linux`, which `machine/linux` uses for its own handler. `raw_kernel_call` still emits `syscall` from `codegen/`, until step 5 refuses it on other OSes.
4. Built. `core/machine` holds the portable part of `core/sys`, and the root of `std` is the prelude, with `print` moved there. The `io` capability lives in `core`, and the rest of `core/sys`, all of it Linux's, moved whole to `std/os/linux`, so `core` knows no OS. `std/sys` is grouped by job. Each job offers thin operations with one portable error kind in one `target os` block, whose `linux` branch calls `std/os/linux`. `std/sys/fs` is built with files, directories and the standard streams, and `std/io` is written once on it. The streams sit there because a stream is a file handle on both OSes, so output needs no job of its own. `std/sys/process` is built too, with spawning a program or an image, waiting with or without a time limit and measuring, and `std/process` is written once on it. Both report one `os_failure`, which lives in `std/sys/fs` since `process` builds on it. `std/sys/clock` reads the monotonic clock, and pinning to a processor sits in `std/sys/process`, since it is a property of the running program. `std/bench`, `std/cli`, `tasks` and the root of `std` are written on the OS layer, so outside `std/sys` only the cases and examples that show Linux calls on purpose name `std/os/linux`. `std/os/linux` is not yet limited to `linux` branches, since that rule needs a second OS to mean anything, and step 7 enforces it.
5. Built. The entry binds every capability, a test is given none, and `with` refuses to bind one. `io` and `arguments` are the two capabilities, `arg_count` and `arg` are `core` functions over `raw_arg_count` and `raw_arg`, and the gate on `raw_kernel_call` and every name check on tests are gone. Renaming the built-ins took two reseeded steps, one adding the new names and one letting `core` declare a built-in's name, which the next step took away again.
6. Built: the smallest Windows program that runs. Step 6 was planned as `extern` blocks and `codegen/exec/pe`, but neither had a user before step 7 added the Windows target, so it was cut again as the target `x86_64-windows` with the simplest Windows module of each job. `codegen/destination` gained the functions a program imports, which `codegen/exec/pe` collects from the code, as `layout.md` planned, and places before the code so their slots are known when it is laid out. Calls into Windows keep the registers qdx code may need, through one routine in `exec/start/windows`. They first went to `kernel32.dll`, and moved to the Native API in `ntdll.dll` with the floor raised to Windows 10 1809, so the program reads its standard error handle and the build from the PEB. The heap grows with `NtAllocateVirtualMemory`, `main` runs on a 1 GiB stack the PE header reserves, which stands in for the growing stack of `stack.md`, and a vectored exception handler stops with the target's message on an older machine. `raw_kernel_call` is refused on Windows, and so are `raw_arg_count` and `raw_arg` until step 7 reads the arguments. Linux programs compile to the same bytes as before, since each job's portable code, the heap's doubling and the decimal writer, moved up from its `linux` module.
7. The Windows side, in parts.
   - 7a. Built: `windows` in the list of OSes, now `target_oses` in `compiler/source/oses.qdx`, which the target takes its OS from. The parser parses every branch and keeps the one for the OS it parses for, and a build parses and checks the whole program once for its target, which goes on to code generation, and once more for every other OS, as the owner chose over checking only the branches, at the cost of a build's checking time again. A name declared only for some OSes, used anywhere else, fails another OS's check, and the parser records the names of the branches it drops so the message says why. A name declared in more than one branch is not compared across branches as a rule of its own, but every caller is checked against each OS's version. The Windows branches of `std/sys` stop with a message that they are not built yet. The compiler that knows `windows` was built in two stages, since the one before it refused a `windows` branch and `std` needs one.
   - 7b. `extern "<library>"` blocks, and the first Windows branches written on them, after `capabilities.md` has built `extern qdx` and `pointer`. It takes two reseeded steps, since `std` can use a block only once the compiler it is built with knows one. The first adds library blocks to the compiler, with cases that call `ntdll.dll` directly. It is built. Each function becomes, as in an `extern qdx` block, an ordinary function whose body calls the built-in at `name@<library>`, and that built-in's signature carries `m_extern`, declared from the program's `library_funcs` beside the world functions. Building it settled three rules the plan left open. A library is named by its file with its extension, which keeps `extern "qdx"` from reaching the primitives' address. A function declared in two directories is one function, so the declarations must agree on its types. A frame takes one more word for each argument past the fourth, so a call with more stack arguments than the runtime's own calls still fits. The second starts `std/os/windows`, which holds the block for `ntdll.dll` and the numbers its functions take, and writes the clock and the standard streams on it. The clock divides `NtQueryPerformanceCounter`'s count by its frequency. A standard stream's handle is read from the process parameters that `RtlGetCurrentPeb` leads to, so no new built-in reads the PEB. `read_into` and `write_from` call `NtReadFile` and `NtWriteFile` and wait when the call is still pending, as the runtime's own writer does. A read that meets the end of a file or of a pipe counts zero bytes, as on Linux, and every other failure is `other_failure` until step 7c opens files and gives the codes their cases. With these, `print` works in a Windows program. This second step is built too. A standard stream's function uses `io` on Windows, since it reads the PEB, and every caller already had it. The status mapping, the length one call moves and the scaling of the clock's count sit outside the `target os` block as pure functions, so their tests run on a Linux host, which runs no Windows branch. A case gives its program a standard input through a `-- stdin --` section, so the Windows reads are pinned by cases too.
   - 7c. The rest of `std/sys/fs` and `std/sys/process` on Windows, the arguments, read from the command line in the process parameters the PEB points to, the growing stack of `stack.md`, and `--symbols`. The rest of `std/sys/fs` is built. Each path goes through `RtlDosPathNameToNtPathName_U_WithStatus`, which resolves it against the current directory and takes `/` as a separator, after `RtlUTF8ToUnicodeN` makes it UTF-16, so no rule of Win32 paths is written again in qdx. Every file opens for synchronous use, so a read or write of a file never returns pending and its position moves as on Linux. Removing and renaming open the entry and set its disposition or new name, so a file and a directory refuse each other's removal as `unlink` and `rmdir` do.
   - 7d. `std/os/linux` and `std/os/windows` limited to the branches for their OS, which the check for every OS does not catch, since a directory is visible to every OS.
