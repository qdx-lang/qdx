# Compiler layout

Status: decided 27 November 2026, partly built. Functions that take `self` can share a name across concrete types, as `language.md` describes under modules, so the 372 functions named with suffixes such as `_steps` and `_arms` can take short names as the steps below rewrite them. The compiler has grown to 43,500 lines in 15 directories and 6 loose files. `check/` alone is 14,250 lines in 23 files that nearly all call each other, `codegen/emit.qdx` is 3,700 lines, and about 6,800 lines across the compiler, a third of `ir/`, are functions that walk a tree to reach the nodes a pass cares about. This design changes the code, not only where it lives, so that the compiler's structure is one the language enforces.

## The components

The top of `compiler/` holds the compiler's real components and nothing else. Each is a module with code of its own that does one stage of the work, and every smaller part lives inside the component it belongs to, so the directory a reader opens first says what the compiler is made of.

```text
compiler/
  main.qdx     reads the command line and runs the command it names, holding no stage of its own
  report/      diagnostics: positions in messages, errors gathered and printed
  source/      the program as written: the AST, positions, names and addresses, from ast/ and names/
  workspace/   finding a program's directories and reading its files
  lex/         tokens
  parse/       tokens to the AST
    runtime/     the world runtime's source, added to a program that declares a world, until worlds move into engine/
  resolve/     names to what they mean, and the layers between directories
  check/       the AST to the checked, monomorphic program, and every stage up to it from a program's directory
    checked/     the checked tree, which ir/ reads
    builtins/    the built-in functions and their machine operations
    hash/        each function's identity by the BLAKE3 hash of its code
    declare/     the symbol table and the checks on declarations
    infer/       typing one function body
    derive/      derived functions, fold, build, reflection and refusals for one type
    mono/        copies of generic functions, function-type variants, the closure flow analysis
    ambient/     inferring and lowering ambients
  ir/          the checked program to optimised IR, with the IR and one file per pass
  codegen/     the IR to an executable, and a checked program or a program's directory to one
    x86/         encoding instructions and the code tree, knowing nothing of qdx
    emit/        the IR of each function to code, the parts that call each other
      places/      where each value lives and how it moves between registers and the frame
      regalloc/    liveness and register allocation
      operators/   arithmetic, widths, shifts, rotations and comparisons
      calls/       the parallel moves of a tail call
      functions/   function values, descriptors and closure entries
      loops/       the facts about a loop that let its values stay in registers
      worlds/      the calls into the world runtime
      routines/    builtin bodies and the routines for bytes, vectors, regions and ordering
    program/     the emitted functions and routines assembled into one image
      layout/      the parts of a program in order, reached, padded and placed
      count/       instruction counting for --count-instructions
    exec/        what every executable carries in place of a C runtime and a linker
      start/       entering main, the arguments, exiting and stopping with a message
      memory/      growing the heap and the stack
      machine/     the check for an older machine
      profile/     writing the region profile
      elf/         the Linux executable file, and pe/ later for Windows
  test/        qdx test: a plain run, mutants or coverage, picked from the command line
    cache/       results kept between runs, under build/test/
    run/         running a program's tests and reading their results
    mutants/     mutation runs, on run/
    coverage/    the static coverage report, on run/
  bench/       qdx bench
```

`report/`, `source/` and `workspace/` are what every stage stands on, and the rest follow the pipeline, from `lex/` to `codegen/`, with `test/` and `bench/` using the whole of it. Inside a component, a part that the rest of the component uses, such as `places/` in `codegen/`, sits below the parts that use it, since no two directories may depend on each other.

## Rules

- **A component at the top, its parts inside it.** The top level holds only the compiler's real components, and a new module goes inside the component whose work it does, never beside them. A directory that only groups others and has no code of its own is not a component, and there is none.
- **A directory is a module, a test unit and a layer.** The cache fingerprints a directory, `qdx test compiler/ir` builds all of it, and one test there takes 195 ms against 1.7 s for the whole directory. The rule that no two directories depend on each other is the only structure the compiler checks, so a boundary that matters is a directory boundary.
- **Whatever can stand alone inside a component is its own module.** A part that the rest of its component uses, and that uses nothing of the rest, becomes a directory inside it, and only parts that truly call each other stay together. A module is also a namespace, so a small module can use short names. Inside `check/ambient`, `scan_amb_expr` can be `scanned`, where today 14,000 lines of `check/` share one set of names and every name carries a prefix to stay apart. A split starts by moving the shared base down, since a part can only leave when what it needs sits below it.
- **A file holds one concern and is named for it.** Files in one directory share a namespace, so splitting a file costs nothing. There is no limit on lines, since any number would be picked by feel. A file that holds two concerns is two files.
- **A command holds no stage.** The stages are run where they live, from a program's directory to the checked program by `check_and_hash` in `check/` and on to the executable by `compiled` in `codegen/`, so `main.qdx`, `test/` and `bench/` share them and no command depends on another or on `main.qdx`.
- **A lower layer returns requests instead of calling up.** When a stage finds that something more is needed, it says so in its result, and the stage above acts on it. This is what breaks the cycles in `check/`.
- **A pass writes only the cases it cares about.** The rest of the walk is derived from the tree's types, as derived functions without a trait in `docs/content/language.md` describe, so no pass walks a tree by hand.
- **The OS is chosen once, at the bottom.** The compiler meets two OSes. The host, which it runs on, appears only at the two ends, reading sources and writing or running the result, and the target, which it builds for, appears only in `codegen/exec`. The rest is pure.
  - **The host** is reached through `std`, whose system layer holds the one `target os` block, as `targets.md` describes, so the compiler has no OS code and no `target os` block.
  - **The target** is a value that `main` makes from `--target` and passes only to `codegen`. Each part of `codegen/exec` is one job, such as starting the program or growing its memory, with one `match` on the target's OS that forwards to a module per OS inside it, such as `exec/start/linux` and later `exec/start/windows`. The versions of one job sit together where they can be compared, Linux is not the default with Windows beside it, and a third OS turns each job's `match` into a compile error, which is the list of what it needs.
- **Every step leaves the compiler's output byte for byte the same.** The compiler builds `tasks` and every example to identical binaries before and after each step, so a step that changes what any program compiles to is wrong. The compiler's own image may differ only where names it declares changed, and the reseed demands that it still reproduce itself.

## Walks derived from the tree

The sets of functions that a pass writes by hand, one for each type it walks through, become a derived function written once over fields, which leaves out the fields that cannot hold what the pass looks for, and one function for the type whose cases the pass handles, ending its `match` in `others => derived`. `escaped`, `sites` and `calls` in `ir/unroll.qdx` and `names_read` in `ir/unbox.qdx` are written this way, and the checked tree and the AST are walked the same way.

- **A pass whose arguments do not change on the way down** writes the derived function and the functions for the types whose cases it handles.
- **A pass whose `let` changes what later steps see**, such as `sites`, also writes its function for `term`, passing the scope from each step to the next and giving the result the scope after the steps, and its function for `ir_arm` when an arm's binders matter.
- **A pass that splices steps in front of a value**, such as `simplified` in `ir/unroll.qdx`, returns them with the value and writes the functions for `list[step]` and `term` that place them.

The first attempt gave the IR traversals that take a closure. They cost one more dispatch per value, since the traversal and the closure each matched on the kind, which on `fn_refs` in `ir/checks.qdx` was 98,600 instructions, 0.019% of building `tasks`, and each shape of walk needed four more functions written by hand. The passes on them became derived functions, which build `tasks` in 4,112 more instructions than the traversals did, 0.0008%, from testing a value's cases one after another (`P10i` in `performance.md`), and the traversals are gone.

This is the change with the largest effect on size, and it comes before the files are split, since what remains to split is much smaller afterwards.

## `check/`

`check/` does three jobs that call each other. It types a function body, decides what more the program needs, such as a derived `show` for a record or a variant of `==` for a function type, and generates that code, which it then types. Typing a call asks derivation for a body, derivation hands it back to typing, every round runs through `checked_rounds`, and the function-type variants enter it again from `variants.qdx`. One `context` record with 17 fields carries everything through every file.

The fix is the rule on requests. Typing a function returns its checked tree and a list of wants. Derivation takes one want and returns the code for it. A driver in `check/` itself loops until no want is new, and is the only code that sees both sides. `context` splits into the declarations, which are fixed once declared, and the state of one function being typed, its solver, locals, `mut` names and expected result, which can travel as ambients.

The order of the parts inside `check/`, from the bottom, is `checked`, `builtins` and `hash`, then `declare`, then `infer` and `derive`, then `mono` and `ambient`, with the driver on top. The cut is measured, not assumed. After `declare` is split out, the dependency graph of the rest is computed again, and each later cut is made only where it leaves no cycle.

`declare` is also where families of functions that take `self` get a sturdier form. Labels such as `total[list[step]]` key the symbol table by text today, and a pass after parsing gives full-type labels only where two functions collide. `declare` will keep one family per name with the `self` type of each member, and a dot call will pick the member whose `self` type matches the value before the dot, so neither the labels nor the pass are needed.

## `codegen/`

`codegen/` held three things, encoding x86 instructions, turning the IR into code, and the Linux runtime. Each becomes its place in the tree above. `x86` is built and depends only on `core`, so it is the bottom of `codegen/`. It holds the code tree, the instruction encoders and the layout of one piece of code. The tree is `code[T]`, generic over the label a call or jump reaches, and a `label` trait gives each label the key its address is found by. Generics are copied for each type, so the key costs a direct call. The encoders take a `width` where they took a qdx integer type. The labels themselves are qdx's. `destination` names the runtime routines, functions, descriptors and constants a program reaches, and the passes that scan the tree for stops, constants and function tables match on its cases, so it sits in `codegen/destination`, below `exec`, whose runtime calls those routines. When `extern` blocks land it gains the imports a Windows program calls through, and the PE writer collects those from the tree the same way, so the bottom module never learns an OS. Laying out whole parts, with their padding, seeded order and ELF symbols, also stays in `codegen/`. The cost of the cut is that every plain call from the rest of `codegen/` to an encoder carries its address, as in `pop_rax@compiler/codegen/x86()`, since qdx has no imports and only a dot call on an x86 type finds its function without one. `exec` is built from `stack.qdx`, `machine.qdx`, `profile.qdx`, the system calls in `codegen.qdx` and `compiler/codegen/elf`. Each job's own module holds its portable code and one `match` on the target for each thing it emits, and the start routine in `exec` itself runs the jobs' parts in the order the old one did. The rest of `emit.qdx` splits along the concerns it already has, in the order they appear, which are places and moves between registers, operators with their widths and shifts, builtins and making records, the parallel moves of tail calls, calls, `if` and `match` with their arms and bound fields, values, steps and terms, the facts about loops and their regions, emitting a function and its frame, liveness and register allocation, function values and their descriptors, and assembling the program. The parts that stand alone become the modules above, and the parts that call each other, such as branches and terms, stay in `codegen/` itself.

## `ir/`

The passes lean on helpers in `fields.qdx`, `inline.qdx` and `unbox.qdx`, which is why nearly every pass depends on those three. Once the walks are derived, the helpers that remain move into `ir.qdx` beside the tree they serve, and each pass then depends only on the tree. Whether a pass then becomes a module inside `ir/` is decided by measuring how much of it is left, since a module per pass is only worth having if it makes testing one pass faster.

## Large files after the walks

These are the seams each large file already has. They are checked again after the derived walks land, since the walking is much of what makes them long.

- **`check/derive.qdx`** has the blockers that explain why a type cannot have a trait, expanding a written AST with a type put in, the `others` arm, the paired arms of a `fold` over two values, and finding what is wanted.
- **`check/calls.qdx`** has finding where a dot call's function lives, closures and function values, arguments and the type arguments they bind, and making records with their fields.
- **`check/ambient.qdx`** has declaring ambients and checking `using`, inferring them over the call graph, refusing function values that use them, verifying the inferred set against `using`, and lowering, and becomes `check/ambient`.
- **`ir/unroll.qdx`**, **`ir/fields.qdx`** and **`ir/unique.qdx`** each have a part that decides which functions qualify and a part that rewrites them.
- **`parse/parser.qdx`** has types, expressions and blocks, and **`parse/items.qdx`** has declarations and notes.

## Order of work

1. Built: the tree of components, with the stages run where they live, `test/` cut into `cache`, `run`, `mutants` and `coverage`, and the compiler's system calls behind `std`, each move leaving `tasks` and the examples byte for byte the same. `elf/` sits in `codegen/` until step 3 makes `exec/` and puts it there. It came first so that every later step, the walkers included, is written in the place it ends up.
2. Built: the walkers of the IR, the checked tree and the AST rewritten as derived walks under short names, each step leaving `tasks` and the examples byte for byte the same and every benchmark measured. The walks still written by hand are those whose every case does its own work, such as typing, the closure flow analysis, constant evaluation and turning the pending tree into the checked one, and the functions for `term`, `list[step]` and blocks that pass a scope from one step to the next. Unboxing removes the `part` records a derived `build` makes, so a derived rewrite uses no more heap than the same rewrite written by hand.
3. Built: `codegen/`, with `x86` at its bottom, `destination` and `target` above it, `exec` and its `linux` modules as step 3 of `targets.md`, and `emit.qdx` split into `places`, `operators`, `regalloc`, `calls` and `functions`, each move leaving `tasks` and the examples byte for byte the same.
   - `places` holds where a value lives, the frame, the register lists, and the loads and moves between them.
   - `operators` holds the width state of a function's operands and the analysis that notes it, arithmetic, shifts, rotations, comparisons, appending bytes, and the operations that write straight into a register.
   - `regalloc` holds liveness and register allocation, the vector registers included.
   - `calls` holds the moves of a tail call.
   - `functions` holds function values, their descriptors and tables, and closure entries.

   Most of their functions take `self: map[bytes, place]`, and a dot call finds a function only in the module of its `self` type, so a call from `emit` carries the module's address, which also makes each use of a module easy to find. Each part that uses nothing above it is its own module, found by listing which file uses which name: `loops` uses nothing, `worlds` only the word size, `routines`, `layout` and `count` only the modules below them once `body_entry` and the vector source of an operand moved into `places`. Assembling the program uses `emit` and is used by nothing in it, and it is the only user of `layout` and `count`, so `program` sits beside `emit` with those two inside it. Every other one is used only from inside `emit`, so they sit inside it, as `run` and `mutants` sit inside `test/`, while `x86`, `destination`, `target` and `exec`, which the rest of `codegen/` or other components also use, stay at the top. What is left in the files of `codegen/emit` itself is the part that calls itself back and forth, a value emitting a `match` whose arms emit values, split into files: values and terms, branches, `match` arms and bound fields, builtins and making records, calls, SIMD values, and emitting one function with its `fn_info`. `emitted_call` and `emitted_indirect_call` stay there because they read the caller's `fn_info`. `codegen/` itself holds only `codegen.qdx`, the pipeline from a checked program to an executable that `main`, `test` and `bench` call, as `test/` holds only the command that picks its parts.
4. `declare` out of `check/`, then derivation returning code for wants, then `mono`, then `ambient`, measuring the graph after each.
5. The `ir/` helpers beside the tree, and the large files that are still large split along their seams.
