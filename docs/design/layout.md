# Compiler layout

Status: decided 27 November 2026, built 4 December 2026. Functions that take `self` can share a name across concrete types, as `language.md` describes under modules, so the 372 functions named with suffixes such as `_steps` and `_arms` can take short names as the steps below rewrite them. When this design was written, the compiler had grown to 43,500 lines in 15 directories and 6 loose files (`check/` alone was 14,250 lines in 23 files that nearly all called each other, `codegen/emit.qdx` was 3,700 lines, and about 6,800 lines across the compiler, a third of `ir/`, were functions that walked a tree to reach the nodes a pass cared about). This design changes the code, not only where it lives, so that the compiler's structure is one the language enforces.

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
    context/     the symbol table, declarations, the solver's types, the pending tree and generic templates every stage reads
    declare/     the checks on declarations
      consts/      evaluating constants and embeds
      closed/      expanding closed traits
    func/        checking one function
      infer/       typing its body
      unify/       solving its types
      finalize/    the pending tree to the checked tree
    rounds/      checking functions until none is newly wanted
    derive/      derived functions, fold, build and reflection for one type
    traits/      the checks on impls
    mono/        copies of generic functions and function-type variants
      flow/        the closure flow analysis
    ambient/     inferring and lowering ambients
    refuse/      the refusals a program asks for
    tests/       expanding and checking a program's tests
  ir/          the checked program to optimised IR, its door lowering it and running the passes in order
    tree/        the IR and what every pass reads of it: labels, renaming, the names a body binds and reads
    lower/       the checked program to the IR
    reach/       which functions are reached, and dropping the rest
    known/ trmc/ inline/ unroll/ unions/ copies/ unique/ checks/ cold/   one module per pass
    unbox/       unboxing records
      fields/      returning a record's fields in registers, which unboxing plans and runs
  codegen/     the IR to an executable, and a checked program or a program's directory to one
    x86/         encoding instructions and the code tree, knowing nothing of qdx
    target/      targets the compiler builds for and their older-machine messages
    destination/ labels for functions, runtime routines, descriptors and constants
    places/      where each value lives, the frame, the registers, and the layout of bytes, vectors and descriptors
    function/    one IR function to code: entering it, its vector signatures, and its body
      state/       fn_info and the loop state everything below reads
      operators/   arithmetic, widths, shifts, rotations and comparisons
      regalloc/    liveness and register allocation
      loops/       the facts about a loop that let its values stay in registers
      calls/       the parallel moves of a tail call
      body/        the values, terms, `if` and `match` that call each other, builtins, calls and worlds
        fields/      binding a match case's fields and the jumps between arms
        simd/        vector values
        inline/      builtin code emitted inside a function, and reading function values
    program/     the emitted functions and the program's own parts assembled into one image
      values/      function descriptors, closure entries, bridges and tables
      runtime/     the routines a program carries once: bytes, ordering, regions, constants and stops
      layout/      the parts of a program in order, reached, padded and placed
      count/       instruction counting for --count-instructions
    exec/        what every executable carries in place of a C runtime and a linker
      start/       entering main, the arguments, exiting and stopping with a message
      memory/      growing the heap and the stack
      machine/     the check for an older machine
      profile/     writing the region profile
      elf/         the Linux executable file
      pe/          the Windows executable file and its imports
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
- **Whatever can stand alone inside a component is its own module.** A part that the rest of its component uses, and that uses nothing of the rest, becomes a directory inside it, and only parts that truly call each other stay together. A module is also a namespace, so a small module can use short names. Inside `check/ambient`, functions no longer need a prefix to stay apart from the rest of `check/`. A split starts by moving the shared base down, since a part can only leave when what it needs sits below it.
- **A file holds one concern and is named for it.** Files in one directory share a namespace, so splitting a file costs nothing. There is no limit on lines, since any number would be picked by feel. A file that holds two concerns is two files.
- **A command holds no stage.** The stages are run where they live, from a program's directory to the checked program by `check_and_hash` in `check/` and on to the executable by `compiled` in `codegen/`, so `main.qdx`, `test/` and `bench/` share them and no command depends on another or on `main.qdx`.
- **A lower layer returns requests instead of calling up.** When a stage finds that something more is needed, it says so in its result, and the stage above acts on it. This is what breaks the cycles in `check/`.
- **A pass writes only the cases it cares about.** The rest of the walk is derived from the tree's types, as derived functions without a trait in `docs/content/language/generics.md` describe, so no pass walks a tree by hand.
- **The OS is chosen once, at the bottom.** The compiler meets two OSes. The host, which it runs on, appears only at the two ends, reading sources and writing or running the result, and the target, which it builds for, appears only in `codegen/exec`. The rest is pure.
  - **The host** is reached through `std`, whose system layer holds the one `target os` block, as `targets.md` describes, so the compiler has no OS code and no `target os` block.
  - **The target** is a value that `main` makes from `--target` and passes only to `codegen`. Each part of `codegen/exec` is one job, such as starting the program or growing its memory, with one `match` on the target's OS that forwards to a module per OS inside it, such as `exec/start/linux` and later `exec/start/windows`. The versions of one job sit together where they can be compared, Linux is not the default with Windows beside it, and a third OS turns each job's `match` into a compile error, which is the list of what it needs.
- **Every step leaves the compiler's output byte for byte the same.** The compiler builds `tasks` and every example to identical binaries before and after each step, so a step that changes what any program compiles to is wrong. The compiler's own image may differ only where names it declares changed, and the reseed demands that it still reproduce itself.

## Walks derived from the tree

The sets of functions that a pass writes by hand, one for each type it walks through, become a derived function written once over fields, which leaves out the fields that cannot hold what the pass looks for, and one function for the type whose cases the pass handles, ending its `match` in `others => derived`. `escaped` in `ir/unroll/facts.qdx`, `sites` and `calls` in `ir/unroll/targets.qdx` and `names_read` in `ir/tree/names.qdx` are written this way, and the checked tree and the AST are walked the same way.

- **A pass whose arguments do not change on the way down** writes the derived function and the functions for the types whose cases it handles.
- **A pass whose `let` changes what later steps see**, such as `sites`, also writes its function for `term`, passing the scope from each step to the next and giving the result the scope after the steps, and its function for `ir_arm` when an arm's binders matter.
- **A pass that splices steps in front of a value** returns them with the value and writes the functions for `list[step]` and `term` that place them (as `simplified_steps`/`simplified_term` in `ir/unroll/rewrite.qdx` still do by hand).

The first attempt gave the IR traversals that take a closure. They cost one more dispatch per value, since the traversal and the closure each matched on the kind, which on `fn_refs` in `ir/checks/checks.qdx` was 98,600 instructions, 0.019% of building `tasks`, and each shape of walk needed four more functions written by hand. The passes on them became derived functions, which build `tasks` in 4,112 more instructions than the traversals did, 0.0008%, from testing a value's cases one after another (`P10i` in `performance.md`), and the traversals are gone.

This is the change with the largest effect on size, and it comes before the files are split, since what remains to split is much smaller afterwards.

## `check/`

`check/` was thought to do three jobs that call each other, typing a body, deciding what more the program needs and generating that code. Measured function by function on 1 December 2026, they do not. Typing never calls derivation. Instead, it leaves what it needs in its pending tree, and the rounds ask derivation for it. The only real cycles are walks over one tree each, the 48 functions that type an expression, the 31 that derive, and smaller ones that finalize, lower ambients, follow closures and evaluate refusals. The files only looked tangled because helpers sat beside the walks that used them.

So `check/` is built as stages, each placed at the lowest common ancestor of the stages that use it, with the door in `check.qdx` running them in order: declare, the rounds, the monomorphic copies, ambients, refusals and tests.

- `context` is the vocabulary every stage speaks: the symbol table and declarations, the solver's types, the pending tree, generic templates and the shapes of reflection.
- `declare` checks declarations, with `consts` and `closed` inside it. `consts` types its constant expressions through `func/infer`, the one place a stage reaches into another's child, since evaluating a constant is typing an expression.
- `func` checks one function: `infer` types it, `unify` solves its types, `finalize` turns the pending tree into the checked tree.
- `rounds` loops until no function is newly wanted, through `func` and `derive`.
- `derive` writes derived functions, `traits` checks impls, `mono` makes the monomorphic copies and variants with the closure flow analysis in `mono/flow`, and `ambient`, `refuse` and `tests` are later passes the door runs once each.

Built: `declare` keeps one family per name with the `self` type of each member, refuses a member whose type another member covers, and a dot call picks the member by the type of the value before the dot instead of rebuilding its label as text. A member is known by its name with its full `self` type, as derived families already were, so the pass after parsing that gave full-type labels only where two functions collided is gone, and adding a function no longer renames another.

## `codegen/`

`codegen/` held three things, encoding x86 instructions, turning the IR into code, and the Linux runtime. Each becomes its place in the tree above. `x86` is built and depends only on `core`, so it is the bottom of `codegen/`. It holds the code tree, the instruction encoders and the layout of one piece of code. The tree is `code[T]`, generic over the label a call or jump reaches, and a `label` trait gives each label the key its address is found by. Generics are copied for each type, so the key costs a direct call. The encoders take a `width` where they took a qdx integer type. The labels themselves are qdx's. `destination` names the runtime routines, functions, descriptors and constants a program reaches, and the passes that scan the tree for stops, constants and function tables match on its cases, so it sits in `codegen/destination`, below `exec`, whose runtime calls those routines. When `extern` blocks land it gains the imports a Windows program calls through, and the PE writer collects those from the tree the same way, so the bottom module never learns an OS. Laying out whole parts, with their padding, seeded order and ELF symbols, also stays in `codegen/`. The cost of the cut is that every plain call from the rest of `codegen/` to an encoder carries its address, as in `pop_rax@compiler/codegen/x86()`, since qdx has no imports and only a dot call on an x86 type finds its function without one. `exec` is built from `stack.qdx`, `machine.qdx`, `profile.qdx`, the system calls in `codegen.qdx` and `compiler/codegen/elf`. Each job's own module holds its portable code and one `match` on the target for each thing it emits, and the start routine in `exec` itself runs the jobs' parts in the order the old one did. The rest of `emit.qdx` has been split into the `function/` and `program/` trees above (with the mutually recursive branches, values and terms in `function/body/`).

## `ir/`

The passes leaned on helpers in `fields.qdx`, `inline.qdx` and `unbox.qdx`, which is why nearly every pass depended on those three. Once the walks were derived, the helpers that remained moved beside the tree they serve, so each pass depends only on the tree.

`ir/` is laid out like `test/` and `check/`. `ir.qdx` holds only the door, `optimised`, which lowers a checked program and runs the passes in the order `codegen.qdx` used to, so `codegen` asks `ir` for the optimised program. `tree/` sits at the bottom, since every pass reads it. It holds the IR in `nodes.qdx` and, as peers, the labels a body reaches, renaming, the names a body binds and reads, and small facts about one value. Each pass is a module above it, and a pass that only one other uses sits inside that one, as `fields/` sits inside `unbox/`. Only three uses cross between passes, all measured before the move: `unroll` and `inline`'s tests run `without_unreached` from `reach`, `inline` asks `reach` which functions are reached, and `unbox` runs the field plan in `unbox/fields`. So the directories make each pass a layer the compiler checks, and a pass can no longer reach into another by accident.

The cost is the address. qdx has no imports, so a pass names every IR type and every constructor without an expected type as `value@compiler/ir/tree`, and calls a function declared on a core type, such as `call_label` on `bytes`, with its module's address. After the move `ir/` holds 1,537 addresses on 1,021 lines, and 287 outside it changed. `ir_program` stays opaque, so the passes read and change it through `program_funcs`, `with_program_funcs`, `with_program_layout` and `ir_program_of` in `tree/nodes.qdx`. A faster test was never the reason, since `qdx test compiler/ir` took 0.56 s with no cache before the move and one test in it 0.37 s.

## Large files after the walks

These seams were checked and split in step 5 (`check/derive/`, `check/func/infer/calls.qdx`, `check/func/finalize/calls.qdx` and `check/ambient/` were already split into modules):

- **`ir/unroll.qdx`**, **`ir/fields.qdx`** and **`ir/unique.qdx`** each had a part that decides which functions qualify and a part that rewrites them. Built: each is three files, found by listing which function each entry reaches. The rewrite re-reads facts the deciding part also uses, so that shared base is the third file. In `unroll/`, `unroll.qdx` holds the pass, `rewrite.qdx` the rewrite, `targets.qdx` decides which calls and parameters qualify, and `facts.qdx` holds the values fixed at a call site and the scopes. In `unique/`, `unique.qdx` holds the pass, `rewrite.qdx` the rewrite, `solve.qdx` finds which parameters and results are owned, and `owned.qdx` tracks ownership and later reads. In `unbox/fields/`, `rewrite.qdx` holds the rewrites `unbox` calls, `plan.qdx` decides which functions return their fields, and `facts.qdx` holds the shapes of made values and whole uses.
- **`parse/parser.qdx`** had types, expressions and blocks, and **`parse/items.qdx`** had declarations and notes. Built: types reach nothing above them, while expressions and blocks call each other, since a block holds expressions and an `if`, `match` or `with` holds blocks. So `parser.qdx` became `types.qdx`, `expressions.qdx` and `blocks.qdx`, and `items.qdx` became one file per declaration, from `records.qdx` to `worlds.qdx`. The names a file sees went to `names.qdx`, building the program to `program.qdx`, and the impls derived for a world to `world_impls.qdx`. The door `parse_program` sits alone in `parse.qdx`, and the loop over items stays in `items.qdx`. The token helpers that several of them used, `is_word`, `expect_text` and `declared_name`, joined the others in `tokens.qdx`.

## Order of work

1. Built: the tree of components, with the stages run where they live, `test/` cut into `cache`, `run`, `mutants` and `coverage`, and the compiler's system calls behind `std`, each move leaving `tasks` and the examples byte for byte the same. `elf/` sits in `codegen/` until step 3 makes `exec/` and puts it there. It came first so that every later step, the walkers included, is written in the place it ends up.
2. Built: the walkers of the IR, the checked tree and the AST rewritten as derived walks under short names, each step leaving `tasks` and the examples byte for byte the same and every benchmark measured. The walks still written by hand are those whose every case does its own work, such as typing, the closure flow analysis, constant evaluation and turning the pending tree into the checked one, and the functions for `term`, `list[step]` and blocks that pass a scope from one step to the next. Unboxing removes the `part` records a derived `build` makes, so a derived rewrite uses no more heap than the same rewrite written by hand.
3. Built: `codegen/`, with `x86` at its bottom, `destination` and `target` above it, `exec` and its `linux` modules as step 3 of `targets.md`, and `emit.qdx` split into the two stages of the tree above, each move leaving `tasks` and the examples byte for byte the same. The stages follow the program: `codegen.qdx` asks `ir` for the optimised program and `program` for the image, `program.qdx` emits each function through `function`, adds the parts a program carries once, and lays them out, and `function.qdx` enters a function and emits its body. Each part sits at the lowest common ancestor of the stages that use it, found by listing which function uses which. Only 14 functions call each other back and forth, the values, terms, `if` and `match` of `function/body`, since a value can hold a `match` whose arms hold values. Every other function sat beside them only by chance, and moved below them. The modules that held two jobs were split by what each stage reaches: the builtin code emitted inside a function went to `function/body/inline` and the routines a program carries once to `program/runtime`, and reading a function value went to `inline` while descriptors, entries and tables went to `program/values`. The layout of bytes, vectors and descriptors, which both sides read, went to `places`. What both stages share is the vocabulary they speak, `x86`, `destination`, `target`, `places` and `exec`, as every component shares `report` and `source`. Most functions here take `self: map[bytes, place]`, and a dot call finds a function only in the module of its `self` type, so a call between modules carries the module's address, which also makes each use of a module easy to find.
4. Built: `check/` as the stages under `## check/`, each move leaving `tasks` and the examples byte for byte the same, also when built by a compiler built from the new source. Derivation returning code for wants needed no change, since typing already does not call it. One family per name in `declare` is built too, as described there.
5. Built: the `ir/` helpers beside the tree, leaving `tasks` and the examples byte for byte the same and every function of the compiler's own image the same size. Built: `ir/unroll.qdx`, `ir/fields.qdx` and `ir/unique.qdx`, then `parse/parser.qdx` and `parse/items.qdx`, split along their seams with the same checks. Then `ir/` as a door, `tree/` and a module per pass, leaving `tasks` and the examples byte for byte the same.
