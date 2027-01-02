# The middle form (`B2`, first part)

Status: the form, its builder and the check of moves and borrows are built, on 2 January 2027. They run on every function the checker finishes. Code is still made by the old `compiler/qdx/src/ir`, and what comes after the check is a design. The model is MIR of `rustc`, whose `rustc_middle/src/mir`, `rustc_mir_build`, `rustc_mir_dataflow` and `rustc_borrowck` were read on that day.

## Where it stands

```
source -> syntax tree -> checked tree -> MIR -> LIR -> machine code
```

The checked tree has every name looked up and every type known, and it is nested as the source is. MIR has the same program as blocks of plain steps that jump to each other. It still knows records, unions, closures, regions and who owns a value. LIR (`lir.md`) knows only numbers and addresses.

`if a > 0 { f(a + 1) } else { 0 }` becomes this.

```
block 0    _2 = a > 0
           switch _2 { true -> block 1, false -> block 2 }
block 1    _3 = a + 1
           _0 = f(_3)
           goto block 3
block 2    _0 = 0
           goto block 3
block 3    return
```

## Why the form of today does not do

- **Borrows by place.** `ownership.md` wants a `&mut` checked by place, as `s.a` apart from `s.b`, and across statements. The check of moves walks the nested tree today and joins what each branch gave away by hand. On blocks that is one general analysis.
- **Dropping.** A value is dropped after its last use on every path. The form of today has no step for it, and no list of the paths.
- **Loops.** A loop is turned into a function that calls itself. A loop in a loop then loses the registers of the outer one (`lir.md`).
- **Names as text.** A name set in two branches gets a place on the stack, and passes give up on a name that is used twice.
- **No types.** A `let` of today does not say the type of its value, so a pass that needs it works it out again.

## The parts

| Part | What it is |
| --- | --- |
| `Body` | One function. Its variables, its blocks, and how many of the variables are its parameters |
| `Local` | A variable with its type, the name it has in the source if it has one, and where it was written. Variable 0 is the result, and the parameters follow |
| `Block` | A list of steps and one ending, each with its place in the source |
| `Place` | A variable and the way from it to a part of it |
| `Operand` | `Copy(place)`, `Move(place)`, `Constant(value)`, or `Mut(place)` for an argument that is passed as `&mut` |

A part of a place is a field, an item of a `Vec` or a fixed array by number, an item at a fixed place from the start or the end, the items between two such places, the fields of one case of a union, or what a borrow or a `Box` points at. The fixed places are what `[first, ..rest]` takes apart. So `s.a[i]` is the variable `s`, field `a`, item `i`.

Variables, blocks and fields are numbers into lists of the body. A type is a number into the table of its function, so comparing two is comparing two numbers.

**Steps**

| Step | Meaning |
| --- | --- |
| `Assign(place, value)` | Works out a value and stores it |
| `Call(place, function, arguments)` | Calls a function and stores its result |
| `Drop(place)` | Gives back what the place owns |
| `StopUnless(operand, message)` | Ends the program with an error when a check fails |
| `RegionStart`, `RegionEnd(kept)` | The two ends of a `region` |
| `ScopeEnd(variable)` | The block the variable belongs to ends. A borrow of it cannot live on, and a type with an `impl drop` is dropped here |

**Values** are an operand, one operand repeated to fill a fixed array (`arrays.md`), an operation on one or two, a comparison, a conversion, a borrow of a place (`&` or `&mut`), a new record, union, tuple, array or closure, the case of a union, and one operation of the machine.

**Endings** are `Goto(block)`, `Switch(operand, blocks)`, `Return`, `TailCall(function, arguments)` and `Unreachable`.

## Where it differs from MIR of rustc

- **A call is a step, and not the end of a block.** So are `Drop` and `StopUnless`. In `rustc` each of them has a second way on, which cleans up when something panics. A program of `qdx` ends when it stops with an error, and nothing of it runs after. So blocks are longer and there are fewer of them. Tasks do not change this, since a stop in a task stops the whole program (`tasks.md`).
- **A `&mut` argument is an operand.** `rustc` makes a borrow first and moves it into the call. `qdx` has no value of the type `&mut T` yet, so the place stands in the call itself.
- **The steps of a body are in one list,** and a block is a range of it. `rustc` has a list for each block. Changing a list inside a list would copy it here.
- **A region is part of it.** `rustc` has nothing like it.
- **A tail call is always one.** `qdx` promises it. A function that ends by calling itself becomes a jump to its first block.

## What is left out

**For good,** unless the language changes.

| In `rustc` | Why not here |
| --- | --- |
| `UnwindResume`, `UnwindTerminate`, and the second way on of a call, a drop and a check | A stop ends the program, in a task too |
| Unsafe binders, retagging, packed fields | They serve `unsafe` code and `repr(packed)` |
| The type a programmer wrote, kept beside each variable | The checker is done with it before MIR |

**Later,** when the work that needs it comes.

| In `rustc` | Comes with |
| --- | --- |
| `SetDiscriminant`, which changes only the case of a union | Changing a union in place, if it gains anything |
| `InlineAsm` | Inline assembly, if `qdx` gets it. `performance.md` is against it today, because it ties a program to one target and the compiler cannot check it. It would be a step with the values it reads and writes, which a pass may not look into. Writing parts of `qdx_runtime` in `std` may need it, or more operations of the machine instead |
| `Yield`, `CoroutineDrop` and the coroutine kinds | A function that can pause without a stack of its own. `tasks.md` gives each task a stack instead. If that changes, it is one more ending of a block and a pass that turns the function into one with states, as `coroutine.rs` of `rustc_mir_transform` does |
| `ThreadLocalRef` | Threads (`P11`), if the word in `r13` is not enough |
| Which variable of the source is where (`VarDebugInfo`, source scopes) | `--debug` (`T6`) |
| `Coverage` | `--coverage` marks the checked tree today. It can move here to count blocks |
| `FalseEdge`, `FalseUnwind`, `FakeRead` and `PlaceMention` | They make the check of borrows stricter than what runs, as in a loop that never ends. Each is looked at with that check |
| Borrows that start later than they are written, as in `v.push(v.len())` | The check of `&mut` |

`RawPtr` is not needed as a value of its own. The `pointer` of `std` is a number with a type, and `raw_peek` and the others are operations of the machine.

## Three phases

`rustc` has the phases built, analysis and runtime, and what is allowed in a body depends on its phase. Here they are these.

1. **Checked.** Straight from the checked tree. It has every borrow and no drop. Moves and borrows are checked here, and every error a programmer sees comes from this phase or an earlier one.
2. **Owned.** Drops are placed, and regions have what they keep. Borrows are addresses or words.
3. **Optimised.** The passes run from phase 2 to here, and LIR is made from it.

`verify` checks that a body holds to its phase, after every pass in tests.

## Generic functions

MIR of `rustc` is made once for a generic function, checked once, and copied for each set of types. The form of today is made after the copies. Moves have to be checked on the generic function, as they are today, or each error would be reported once for each copy.

- **MIR is made of a generic function for the check, and made again of each copy.** So the copies are made on the checked tree, as today. Making and checking MIR for the generic ones is work that comes on top, and is measured when it is built.
- **A call of a macro is a step of its own in phase 1,** with the values it takes and the type it gives. What the macro writes depends on the types, so it is not there yet. In phase 2 no macro is left.
- **Macros go on running on the checked tree.** `rustc` runs `const fn` on MIR. A macro of `qdx` runs while types are still being worked out, and takes turns with the copies (`packages.md`).

Copying MIR instead of the checked tree would be faster, and is open until macros and copies no longer take turns.

## One way to ask about paths

Most questions have the same form. What is true at this step, given what was true before it on every path? `rustc_mir_dataflow` answers it once for all, and so does one folder here.

| Question | Used for |
| --- | --- |
| Which values are given away here? | Use after a move |
| Which borrows are still used later? | `&mut` and `&` at the same time |
| Which values are used later? | Where to drop, and updating in place |

`ir/unique` and the check of moves each have a walk of their own for this today, and other passes may. `ir/unique` takes 4.2 s of the 17.5 s the compiler needs to build itself, counted on 2 January 2027. How much of that the walk is has not been measured.

## How borrows are checked

As in `rustc`, each `&` of a place is one borrow. It is followed from the step that makes it for as long as a variable that may hold it is used later. Changing, moving or assigning the place on the way is refused, and a field does not stand in the way of another field.

- **Which variables may hold a borrow** follows from the steps, as the value goes from one to the next. A call passes on what its signature says. Without a written lifetime, a method lends from its `&self`, which is the rule of `rustc`.
- **A record or union with a borrow in a field holds one too.** Which ones do is worked out once for a program.
- **What is not seen yet.** One variable has one lifetime, and not one for each lifetime in its type. A `&mut` argument does not take up the borrows of the other arguments. A borrow of a variable that outlives its block is not refused here. What a closure captures is not followed.

## The packages

| Package | Job | In `rustc` |
| --- | --- | --- |
| `qdx_mir` | The form, its text, `verify`, and the uses of each place | `rustc_middle/src/mir` |
| `qdx_mir_build` | Makes it from the checked tree | `rustc_mir_build` |
| `qdx_mir_dataflow` | The one analysis of paths, and what is moved where | `rustc_mir_dataflow` |
| `qdx_borrowck` | Moves and borrows | `rustc_borrowck` |
| `qdx_mir_transform` | Places drops and runs the passes | `rustc_mir_transform` |

Only `qdx_mir_build` sees the checked tree. `qdx_lir` is made from `qdx_mir` and sees none of the other four.

- **`qdx_mir` is a package of its own.** In `rustc` it is a folder of `rustc_middle`, which also has the types and the tree before it. Those are `qdx_ty` and `qdx_thir` here.
- **The folders of `qdx_mir_build` follow what needs what.** An expression can hold a block or a `match`, and those hold expressions, so the files that build them need each other and share one folder. Below it are `builder`, with the blocks and scopes made so far, and `matches`, which takes patterns apart. Neither uses anything above it. In `rustc` 16 of the 21 files in `builder` need each other, counted on 2 January 2027, and its folders `expr` and `matches` are only names.
- **The tree is still made in `check/func/finalize`** and not in `qdx_mir_build`, since only the checker knows the types it found.

## The passes of today

| Where | Passes | |
| --- | --- | --- |
| Written again for MIR | `known`, `trmc`, `inline`, `unroll`, `unbox`, `unions`, `unique`, and finding what is reached | They need records, unions and owners |
| Written for LIR | `constants`, `copies`, `common`, `checks`, `cold`, `divide`, `wide` | They need only numbers and paths. The first five are in `lir.md` already |
| Expected to go | `last`, `late`, `joins`, `order`, `flat`, `rotate`, `stops`, `early`, `once`, `temporaries` | A guess from their names, which is that they tidy the nested form or arrange steps for the code generator of today. Each is read before it is left out |
| With the code generator | `stored` | It lays out constant data |

## What the types need

`qdx_ty` is made before MIR and has to hold these.

- **A table of types for each function,** where a type is a number and equal types have the same one. Built.
- **For each type,** whether it is copied or moved, whether it holds a borrow, whether dropping it does anything, and its fields by number.
- **Nothing of the source,** so no place in a file and no written name of a parameter.

The syntax tree gets a written type of its own, as `rustc_ast` has. `resolve` and the checker turn one into the other.

## Order of work

1. `qdx_mir` with its text and `verify`, and `qdx_mir_build` for every function of the compiler and `std`. Built.
2. The analysis of paths, and the check of moves and borrows on it. Built. It ran beside the one on the tree until both refused the same functions, and that one is gone. The compiler takes the same time and memory as before.
3. `&mut` by place and across statements, which finishes that part of step 3 of `ownership.md`.
4. `qdx_lir` from MIR without any pass, and machine code from it. Programs are right and slow. The tests and the fuzzer compare them with those of today.
5. The passes, the one that gains the most first, until the programs are about as fast as today's.
6. The old way is deleted. Drops follow with step 6 of `ownership.md`.

Steps 1 to 3 are useful even before 4, since the check of borrows needs no new machine code.

## Open

- **How the order of blocks is kept readable** in the text, since a loop is no longer written as one.
- **Whether a closure is a body of its own or part of the one around it** in phase 1. `rustc` makes it its own and passes on which places it uses.
- **What `--coverage` and `qdx test --mutants` need.** Both change the checked tree today and can go on doing so.
