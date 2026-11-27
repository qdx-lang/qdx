# Compiler layout

Status: decided 27 November 2026, not yet built. The compiler has grown to 43,500 lines in 15 directories and 6 loose files. `check/` alone is 14,250 lines in 23 files that nearly all call each other, `codegen/emit.qdx` is 3,700 lines, and about 6,800 lines across the compiler, a third of `ir/`, are functions that walk a tree to reach the nodes a pass cares about. This design changes the code, not only where it lives, so that the compiler's structure is one the language enforces.

## Rules

- **A directory is a module, a test unit and a layer.** The cache fingerprints a directory, `qdx test compiler/ir` builds all of it, and one test there takes 195 ms against 1.7 s for the whole directory. The rule that no two directories depend on each other is the only structure the compiler checks, so a boundary that matters is a directory boundary, and a directory holds one stage or one concern.
- **A file holds one concern and is named for it.** Files in one directory share a namespace, so splitting a file costs nothing. There is no limit on lines, since any number would be picked by feel. A file that holds two concerns is two files.
- **A lower layer returns requests instead of calling up.** When a stage finds that something more is needed, it says so in its result, and the stage above acts on it. This is what breaks the cycles in `check/`.
- **Each tree has one traversal, written once.** A pass names what it does at the nodes it cares about and leaves the walking to the tree's own functions.
- **The compiler holds no code for its host OS.** It reaches files and processes through `std`, so the compiler itself needs no `target os` block. Code for the targets it builds for is chosen by an ordinary `match` on the target, since one compiler builds for every target.
- **Every step leaves the compiler's output byte for byte the same.** The compiler builds itself, `tasks` and every example to identical binaries before and after each step, so a step that changes what any program compiles to is wrong. The reseed already demands that the compiler reproduce itself, and the step also compares the images of `tasks` and the examples.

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
- **`os/linux`**, and later `os/windows`, hold everything a program needs from its OS, as `targets.md` describes, from `stack.qdx`, `x1.qdx`, `profile.qdx` and the system calls in `codegen.qdx`.
- **`elf`**, and later `pe`, write the executable.
- **`codegen`** keeps turning the IR into code, with `emit.qdx` split along the concerns it already has, in the order they appear: places and moves between registers, operators with their widths and shifts, builtins and making records, the parallel moves of tail calls, calls, `if` and `match` with their arms and bound fields, values, steps and terms, the facts about loops and their regions, emitting a function and its frame, liveness and register allocation, function values and their descriptors, and assembling the program.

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

1. The traversals for the IR, then the checked tree, then the AST, each replacing the walkers that use it, with `compiler_builds_tasks` and every benchmark measured.
2. The tool commands into their own directories, and the compiler's system calls behind `std`.
3. The backend, with `x86` as a leaf, the Linux runtime in `os/linux` as step 3 of `targets.md`, and `emit.qdx` split.
4. `declare` out of `check/`, then derivation returning code for wants, then `mono`, then `ambient`, measuring the graph after each.
5. The `ir/` helpers beside the tree, and the large files that are still large split along their seams.
