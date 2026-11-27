# Compiler layout

Status: decided 27 November 2026, not yet built. The compiler has grown to 43,500 lines in 15 directories and 6 loose files. `check/` alone is 14,250 lines in 23 files that nearly all call each other, `codegen/emit.qdx` is 3,700 lines, and about 6,800 lines across the compiler, a third of `ir/`, are functions that walk a tree to reach the nodes a pass cares about. This design changes the code, not only where it lives, so that the compiler's structure is one the language enforces.

## Rules

- **A directory is a module, a test unit and a layer.** The cache fingerprints a directory, `qdx test compiler/ir` builds all of it, and one test there takes 195 ms against 1.7 s for the whole directory. The rule that no two directories depend on each other is the only structure the compiler checks, so a boundary that matters is a directory boundary, and a directory holds one stage or one concern.
- **Whatever can stand alone is its own module.** A part that the rest uses and that uses nothing of the rest becomes a directory, and only parts that truly call each other stay together. A module is also a namespace, so a small module can use short names. Inside `ambient`, `scan_amb_expr` can be `scanned`, where today 14,000 lines of `check/` share one set of names and every name carries a prefix to stay apart. A split starts by moving the shared base down, since a part can only leave when what it needs sits below it.
- **A file holds one concern and is named for it.** Files in one directory share a namespace, so splitting a file costs nothing. There is no limit on lines, since any number would be picked by feel. A file that holds two concerns is two files.
- **A lower layer returns requests instead of calling up.** When a stage finds that something more is needed, it says so in its result, and the stage above acts on it. This is what breaks the cycles in `check/`.
- **Each tree has one traversal, written once.** A pass names what it does at the nodes it cares about and leaves the walking to the tree's own functions.
- **The OS is chosen once, at the bottom.** The compiler meets two OSes. The host, which it runs on, appears only at the two ends, reading sources and writing or running the result, and the target, which it builds for, appears only in the backend. The middle is pure. Neither `main` choosing and passing the OS down nor `target os` in every module's functions fits, since both spread the OS through layers that do not need it. Each side has one module at the bottom that knows the OS, and everything above it is written once.
  - **The host** is reached through `std`, whose system layer holds the one `target os` block, as `targets.md` describes, so the compiler has no OS code and no `target os` block.
  - **The target** is a value that `main` makes from `--target` and passes only to the backend. What the compiler writes into an executable for its target is grouped by job, such as starting the program or growing its memory, and each job's module holds one `match` on the target's OS, with the versions for every OS beside each other inside it. `codegen` calls the job and never names an OS.
- **Every step leaves the compiler's output byte for byte the same.** The compiler builds itself, `tasks` and every example to identical binaries before and after each step, so a step that changes what any program compiles to is wrong. The reseed already demands that the compiler reproduce itself, and the step also compares the images of `tasks` and the examples.

## Names by the whole type

A function that takes `self` may share its name with another whose `self` has a different type, but the type is counted by its name alone, so `list[step]` and `list[ir_arm]` are one type for this rule. That is why the compiler has 372 functions with suffixes such as `_steps`, `_arms` and `_exprs`. Two `self` types that are both concrete and differ, such as `list[step]` and `list[ir_arm]`, will count as different, so `escaped` can be declared for each. A `self` type with a type parameter, such as `list[T]`, still covers every type of its name, so it stays the only function of its name for that type, and a call still finds exactly one function by the type before the dot. This comes first, since the traversals and the smaller modules are then written with the short names.

## One traversal per tree

The checked tree, the IR and the AST each get their traversals in the directory that defines them. For the IR these are, in sketch,

```qdx
pub fn any_value(self: term, wanted: fn(value) -> bool) -> bool
pub fn values_folded[S](self: term, start: S, step: fn(S, value) -> S) -> S
pub fn values_mapped(self: term, change: fn(value) -> value) -> term
```

each reaching every value in steps, arms and nested terms, with forms that also pass the names bound on the way down for the passes that need scope. The quartets of functions that each pass writes today, such as `escaped_in_term`, `escaped_in_steps`, `escaped_in_arms` and `escaped_in_value` in `ir/unroll.qdx`, become one call with a closure that handles the cases the pass cares about.

A closure written at the call already compiles to a direct call with its captured values as parameters, so the change should cost nothing at run time, and `compiler_builds_tasks` must run the same number of instructions or fewer. If it does not, the copying of functions for known closures is what changes, under the rule in `performance.md` that clean code is never slower.

This is the change with the largest effect on size, and it comes before the files are split, since what remains to split is much smaller afterwards.

## `check/`

`check/` does three jobs that call each other. It types a function body, decides what more the program needs, such as a derived `show` for a record or a variant of `==` for a function type, and generates that code, which it then types. Typing a call asks derivation for a body, derivation hands it back to typing, every round runs through `checked_rounds`, and the function-type variants enter it again from `variants.qdx`. One `context` record with 17 fields carries everything through every file.

The fix is the third rule. Typing a function returns its checked tree and a list of wants. Derivation takes one want and returns the code for it. A driver loops until no want is new, and is the only code that sees both sides. `context` splits into the declarations, which are fixed once declared, and the state of one function being typed, its solver, locals, `mut` names and expected result, which can travel as ambients.

| Directory | Holds | Depends on |
| --- | --- | --- |
| `declare` | The symbol table, declared types and traits and impls, and the checks on declarations | the front end |
| `infer` | Typing one function body, returning its tree and wants | `declare` |
| `derive` | Unrolling derived bodies, `fold`, `build`, reflection and refusals for one type | `declare` |
| `mono` | Copying generic functions for their types, function-type variants and the closure flow analysis | `checked`, `declare` |
| `ambient` | Inferring and lowering ambients on the checked program | `checked`, `declare` |
| `check` | The driver, the entry, tests and assembling the checked program | all of the above |

The cut is measured, not assumed. After `declare` is split out, the dependency graph of the rest is computed again, and each later cut is made only where it leaves no cycle.

## The backend

`codegen/` holds three things today, encoding x86 instructions, turning the IR into code, and the Linux runtime.

- **`x86`** encodes instructions and builds the code tree, from `x86.qdx`, `vex.qdx`, the encoders in `direct.qdx` and `simd.qdx`, and `tree.qdx`. It knows nothing of qdx and depends on nothing, so it is the bottom layer of the backend.
- **The jobs for the executable** are what qdx writes into every program in place of a C runtime and a linker. They are grouped by what they do, not by OS, so Linux is not the default with Windows beside it, and the versions of one job sit together where they can be compared. Each job is a module whose one `match` on the target's OS forwards to a module per OS inside it, and those use the same short names, since each is a namespace of its own. A third OS turns each job's `match` into a compile error, which is the list of what it needs. `codegen` calls a job, as in `entry@compiler/start(target, layout)`, and never names an OS. The jobs sit beside `codegen`, since they make fixed pieces that code generation uses rather than turning the IR into code.

```text
compiler/
  image/      the executable file, with elf/ and later pe/
  start/      entering main, the arguments, exiting and stopping with a message, with linux/ and later windows/
  memory/     growing the heap and the stack, from stack.qdx, with linux/ and later windows/
  machine/    the check for an older machine, from x1.qdx, with linux/ and later windows/
  profile/    writing the region profile, from profile.qdx, with linux/ and later windows/
```
- **`codegen`** keeps turning the IR into code, split into modules from the bottom up. What it splits into follows the concerns `emit.qdx` already has, in the order they appear: places and moves between registers, operators with their widths and shifts, builtins and making records, the parallel moves of tail calls, calls, `if` and `match` with their arms and bound fields, values, steps and terms, the facts about loops and their regions, emitting a function and its frame, liveness and register allocation, function values and their descriptors, and assembling the program. Places sit at the bottom, since every other part moves values, and the target is the following, with parts that turn out to call each other staying in one module.

```text
codegen/
  places/      where each value lives and how it moves between registers and the frame
  regalloc/    liveness and register allocation
  operators/   arithmetic, widths, shifts, rotations and comparisons
  calls/       direct, indirect and tail calls with their parallel moves
  functions/   function values, descriptors and closure entries
  codegen.qdx  and its files: branches, terms, loops, frames and the program
```

## `ir/`

The passes lean on helpers in `fields.qdx`, `inline.qdx` and `unbox.qdx`, which is why nearly every pass depends on those three. Once the traversals exist, the helpers that remain move into `ir.qdx` beside the tree they serve, and each pass then depends only on the tree. Whether passes then become directories of their own is decided by measuring how much of each is left, since a directory per pass is only worth having if it makes testing one pass faster.

## The rest

- **The tool commands** in the compiler's root, `testing.qdx` with `cache.qdx`, `mutants.qdx`, `coverage.qdx` and `bench.qdx`, become directories of their own, `test`, `mutants`, `coverage` and `bench`, and `main.qdx` only chooses a command. They depend on the compiler and nothing depends on them, so they are leaves already. `bench` shrinks first under `primitives.md`.
- **Running a program from memory** in `main.qdx`, with `memfd_create` and `execveat`, and **finding the compiler's own path** in `workspace`, through `/proc/self/exe`, move behind functions in `std/process` and `std/io`, so the compiler has no system call of its own.
- **`runtime/world.qdx`** stays until worlds move into `engine/`.

## Large files after the traversals

These are the seams each large file already has. They are checked again after the traversals land, since the walking is much of what makes them long.

- **`check/derive.qdx`** has the blockers that explain why a type cannot have a trait, expanding a written AST with a type put in, the `others` arm, the paired arms of a `fold` over two values, and finding what is wanted.
- **`check/calls.qdx`** has finding where a dot call's function lives, closures and function values, arguments and the type arguments they bind, and making records with their fields.
- **`check/ambient.qdx`** has declaring ambients and checking `using`, inferring them over the call graph, refusing function values that use them, verifying the inferred set against `using`, and lowering, and becomes the `ambient` directory.
- **`ir/unroll.qdx`**, **`ir/fields.qdx`** and **`ir/unique.qdx`** each have a part that decides which functions qualify and a part that rewrites them.
- **`parse/parser.qdx`** has types, expressions and blocks, and **`parse/items.qdx`** has declarations and notes.

## Order of work

1. Names by the whole type.
2. The traversals for the IR, then the checked tree, then the AST, each replacing the walkers that use it under short names, with `compiler_builds_tasks` and every benchmark measured.
3. The tool commands into their own directories, and the compiler's system calls behind `std`.
4. The backend, with `x86` as a leaf, the jobs for the executable with their `linux` modules as step 3 of `targets.md`, and `codegen` split into modules from `places` up.
5. `declare` out of `check/`, then derivation returning code for wants, then `mono`, then `ambient`, measuring the graph after each.
6. The `ir/` helpers beside the tree, and the large files that are still large split along their seams.
