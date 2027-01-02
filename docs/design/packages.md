# The packages of the compiler

Status: 2 January 2027. The manifest (`manifest.md`), which makes packages possible, is built as far as they need. `qdx_span` is built with `span.qdx` and `source_map.qdx`. Its other files are added with the packages that use them. `qdx_lexer` is built. `qdx_abi` is built without `conventions.qdx` and `callconv/registers.qdx`, which come with the code generator. `qdx_target` is built. `qdx_x86` and `qdx_object` are built. The others follow in the order under "The order".

## How a package is designed

`rustc` is the model wherever its division is good. Code is written to fit the design and is not only moved. Each package answers four questions.

1. What is its one job?
2. What goes in, and what comes out?
3. What must it not know?
4. Which packages does it use? Those are always below it, so there is never a circle.

"Uses nothing" means no other package of the compiler. Every package uses `std`, which has what `rustc` keeps in `rustc_arena`, `rustc_index`, `rustc_hashes`, `rustc_serialize` and most of `rustc_data_structures`.

`std` also reads the numbers of a program, with `parse` for floats and `BigInt` (`std/math/big`) for whole numbers before their type is known. `rustc` has `rustc_apfloat` for floats, since it cannot rely on those of the machine it runs on. `qdx` calculates them the same way everywhere.

## The lowest packages

```
parse                 uses span and lexer, and turns lengths into positions
span   lexer   abi    use nothing of each other
```

## The order

A part moves into a package once, in the shape it keeps. So what is going to be rewritten is not made a package as it is. This matters for the middle of the compiler, which gets two new forms of a program.

- **`qdx_mir`** has the job MIR has in `rustc`. It has flat blocks that jump to each other, variables with a number and a type, places such as `s.a.b`, and steps that say where a value is moved, borrowed or dropped. It takes the place of the nested form in `compiler/qdx/src/ir`. Its design is `mir.md`, a draft.
- **`qdx_lir`** has the job of the form of LLVM. It is SSA with numbers, addresses, loads and stores (`lir.md`).

```
now    checked tree -> ir -> codegen and x86
new    checked tree -> qdx_mir -> qdx_lir -> qdx_codegen
```

The new way is built beside the old one. The tests and the fuzzer compare what the programs of both do. The old one goes when the programs of the new one are about as fast.

1. The features in `qdx_x86` and the level in `qdx_target`, then `qdx_object`. Nothing below changes their shape.
2. `mir.md`, and `lir.md` brought up to it. Both decide what the packages beside them look like.
3. `qdx_ast` with the parser, `qdx_ty`, and `qdx_hir` with `resolve`, which are built. Then `qdx_thir`, the checked tree, which the checker writes.
4. `qdx_mir`, and the check of moves and borrows on it, which are built. After that the copies and the macros are moved to `qdx_thir`.
5. `qdx_lir`, made from it.
6. `qdx_codegen` and `qdx_runtime`, made for `qdx_lir`. Picking the form of an instruction and the order of code, which are in `compiler/qdx/src/x86` today, are written again there.
7. The folders `ir`, `codegen`, `places`, `destination`, `runtime` and `x86` are deleted.
8. `O1` from step 6 of `ownership.md`, which places every drop on MIR.

The rest of `check` can follow at any time after 4.

Counted on 2 January 2027, `ir`, `places`, `runtime` and `codegen` use only three parts of `check`, which are `checked`, `builtins` and `hash`. Those are about 4,500 of its 26,100 lines and use nothing else of it. So none of this waits for the parser, the names or the rest of the checker.

`runtime` is two things. 1,103 of its lines are the same for every program, and those are `qdx_runtime`. The code in `regions` and `closures` is made from the types of one program, which `rustc` does in `rustc_mir_transform/shim.rs`, so it is not part of it. Parts of `qdx_runtime` can become ordinary `qdx` in `std` later. How much is not looked into yet.

## Packages that others can use

`qdx_x86` and `qdx_object` know nothing of `qdx`, so a compiler, a linker or a debugger written in `qdx` could use them. They stay in this repository and are published from it one by one, as `cranelift-assembler-x64` is from the repository of Wasmtime. A change to the language then still reaches them in the same commit as the compiler. `qdx add` of a workspace member (`manifest.md`) is what makes this possible, and it is not built yet.

Such a package takes everything it needs from its caller, and has no name, text or limit in it that is a choice of the compiler.

Before one is published it needs these.

1. `qdx add` of one package from a repository that has several.
2. A `version` in its `qdx.json`, and a page that says what it does and what it leaves out.
3. What a program other than the compiler needs of it. The compiler uses only a part, and the rest is listed in the section of each package.
4. A name without `qdx_`, if it is free then.

## Where macros run

`rustc` runs macros on tokens, before it knows any type, in `rustc_expand`. That division does not fit qdx. A `const fn` that returns code runs on the checked tree, and it takes turns with the copying of generic functions. A macro can need a new copy, and that copy can have macros in it. So no package stands between `parse` and `resolve` for them, and what runs code in the compiler gets its own package above the checked tree and above the copies. The closest in `rustc` is `rustc_const_eval`.

Languages whose macros see types run them in the same place. Scala 3 has a phase `Inlining` right after the one that works out types, and runs macros there (`Compiler.scala`, read on 2 January 2027). Its `transparent inline` ones run while types are worked out. In Zig one stage, `Sema`, works out types and runs `comptime` code. So the two trees below need nothing special for these macros. A call of one is an ordinary call in both, and `code { }` and `$` are ordinary expressions.

The `macro` of `macros.md` is different, and is what `rustc` has. Its arguments have no types yet, and it can make functions, types and `impl`s, so it runs before the names of a program are all known. Its place is between the two trees, where `rustc_expand` is.

```
parse -> qdx_ast -> run each macro!(...) -> qdx_ast without them -> resolve -> qdx_hir
```

It waits until after `O1`, and nothing is built for it before. It asks three things of what is built now.

- **`qdx_ast` has room for it,** which is a call `name!(...)` where an expression, a statement or a declaration can be, and `Code` without a type.
- **A name says who wrote it.** `macros.md` promises that a name bound in a macro never meets one of the caller. So a name in `qdx_ast` is a record of its own and not plain text, and can get the number of the macro call that wrote it. `rustc` keeps that number with the place in the source (`hygiene.rs` of `rustc_span`). It was left out of `qdx_span` above for macros on typed code, and comes with `macro`.
- **A macro is checked and run before the program around it.** What runs code in the compiler works on the checked tree, so the functions a macro uses go through all stages first. `rustc` has them in a package of their own for this reason. Which declarations a macro may use is open in `macros.md`.

## `qdx_span`

- **Job.** Where something is in the source, and what it is called.
- **In.** The name and the text of each file.
- **Out.** A span for a piece of source, and from a span the file, the line, the column and the text.
- **Must not know.** What the source means, so no tokens, no syntax and no types.
- **Uses.** Nothing. `rustc_span` uses `rustc_lexer` in one file, which is not needed here.

```
compiler/span/src/
  span.qdx            a piece of source, in one word
  source_map.qdx      the files, their text and where their lines start
  symbol.qdx          names as numbers
  def_id.qdx          declarations as numbers
  edit_distance.qdx   the closest known name to a misspelled one
```

| File | In `rustc_span` |
| --- | --- |
| `span.qdx` | `span_encoding.rs` |
| `source_map.qdx` | `source_map.rs`, `analyze_source_file.rs` |
| `symbol.qdx` | `symbol.rs` |
| `def_id.qdx` | `def_id.rs` |
| `edit_distance.qdx` | `edit_distance.rs` |

- **A span has a start and a length,** so an error can underline the exact part. All files lie one after another in the source map, and the start counts bytes from the beginning of the first. That takes 32 bits for the start and 31 for the length, so every span fits in one word and is a copied value. `rustc` needs a table for spans that do not fit, because it also stores which macro a span comes from. When `macro` is built, the call that made a piece of code is kept in a list of its own, so a span stays one word.
- **Lines and columns are looked up** in the source map when an error is printed. Until 2 January 2027 a `Pos` had the file, the line and the column in its word and no end. A span made by the lexer covers one token, and a node of the syntax tree has the span of its first token, so showing the whole of an expression waits for `parse`.
- **One table of names for the whole program.** The text of a name is stored once, and everything else has its number. `parse` adds the names, and after it the table is only read and is passed along as a borrow. The `macro` of `macros.md` makes names from text, so the step that runs it will add names too. That step comes before all names are known, and the table is only read after it.
- **A local variable is not a name.** It is the place of the variable in the list of its function, counted from 0. `resolve` gives these numbers, and from then on no package compares names to tell variables apart. The optimiser makes a new variable by taking the next number, which needs no text and no table. The function keeps the name of each variable beside the list, for error messages and debuggers. `rustc` does this with `Local`.
- **A declaration has a number and a key.** The number counts declarations in the order of the source map, so it is small and is a place in a list. It is only valid within one build. A declaration made by a `macro` is not in the source and gets the next number after those that are. The key stays the same between builds and is what `incremental.md` needs. It is made only when something is kept.
- **The key is the address itself,** as `step@engine/physics`, which no other declaration has. `rustc` uses a hash of it and stops when two are equal, which an address cannot be.
- **A key contains no line number.** A function of an `impl` has the trait and the type in its key, a closure has the key of its function and its place among the closures there, and a copy of a generic function has its type arguments. Today the name of a function in an `impl` contains its line and column, so a line added above changes it.
- **Left out** are `hygiene.rs`, which comes with `macro` (Where macros run), `edition.rs`, `profiling.rs`, `macros.rs` and `fatal_error.rs`. `caching_source_map_view.rs` waits until looking up lines is slow. `lib.rs` is a mix of 2,934 lines and is not copied as one file.

## `qdx_lexer`

- **Job.** Cut text into words.
- **In.** A text.
- **Out.** A list of tokens, each with its kind and its length in bytes.
- **Must not know.** Files, positions, names as numbers, and how an error is reported.
- **Uses.** Nothing.

```
compiler/lexer/src/
  lexer.qdx           the kinds of tokens, and cutting a text into them
```

- **It never stops on an error.** A token says that something is wrong with it, such as a text that does not end, and `parse` reports it with a span. The words of the language and what an escape stands for are not its work either. `parse` knows those, as in `rustc`.
- **Every byte belongs to a token,** spaces as well, so the lengths add up to the whole text. A formatter can use the lexer alone for that reason.
- **Two kinds of tokens.** `parse` turns these into the tokens it works with, which have a span and the value of a number or a text. `rustc` divides it the same way, between `rustc_lexer` and the lexer in `rustc_parse`. The second part is in `compiler/parse/lexer` and goes into the package of `parse`.

## `qdx_abi`, with `qdx_target` and `qdx_ty_utils`

They divide the work as `rustc` does.

| Package | What it does | Uses |
| --- | --- | --- |
| `qdx_abi` | The rules for layouts and for passing values, without any type of a program | nothing |
| `qdx_target` | Which targets there are, and what each one needs | nothing |
| `qdx_ty_utils` | How one type is stored, and how the arguments of one function are passed, by describing the fields to `qdx_abi` | `checked`, `abi`, and what they use |

Read on 1 January 2027 at commit `8fa4b7b`. The work is in three layers, and the lowest one knows no types of the language.

| Package | What it does | What it knows |
| --- | --- | --- |
| `rustc_abi` | Sizes, alignments, the shape of a layout, and the rules that place fields | Nothing of the language. It works for any kind of type, and needs only `rustc_hashes` and `rustc_index` |
| `rustc_target` | How each processor and OS passes arguments | `rustc_abi` |
| `rustc_ty_utils` | The layout of one Rust type, by asking the rules of `rustc_abi` | The types of the checked program |

34 of its packages use `rustc_abi`. That works because it is small and low, so a package can speak about layouts without the checker.

`qdx_abi` has the parts of `rustc_abi`.

```
compiler/abi/src/
  storage.qdx          how one value is stored, its size and alignment
  free_numbers.qdx     which numbers a value never is
  conventions.qdx      the ways to call, which are qdx, the Linux kernel and Windows
  layout/
    layout.qdx         the block of a record, a tuple or a closure
    simple.qdx         a number, an address, a vector, and the header of a Vec
    cases.qdx          the numbers and blocks of the cases of a union
  callconv/
    callconv.qdx       how a value is divided into the words that are passed
    registers.qdx      which kind of register a word needs
```

| File | In `rustc_abi` | Before |
| --- | --- | --- |
| `storage.qdx` | `lib.rs` (`Size`, `Align`, `Primitive`) | `StoredAs` and `FieldPlace` in `check/checked/packing.qdx` |
| `free_numbers.qdx` | `wrapping_range.rs`, and `Niche` in `lib.rs` | `lowest_address` and the counts of values in `numbering.qdx` |
| `conventions.qdx` | `extern_abi.rs`, `canon_abi.rs` | Spread over `runtime/start` |
| `layout/layout.qdx` | `layout.rs` | `pack_places` in `packing.qdx`, and `layout.qdx` |
| `layout/simple.qdx` | `layout/simple.rs` | `layout.qdx` |
| `layout/cases.qdx` | `layout/enum_layout.rs` | `numbering.qdx`, and `BlockForm` in `checked.qdx` |
| `callconv/callconv.qdx` | `callconv.rs` | `loose_places` in `layout.qdx` |
| `callconv/registers.qdx` | `callconv/reg.rs` | Written out where it is needed, as `in_ymm` |

- **Fields are described, not given as types.** The rules need to know how a field is stored, how many different values it has, whether it is always an address, and the cases it has if it is a union. `CaseShape` holds this for one case. One function, `number_union`, numbers a union alone and a union with others nested in it, where there were two. `qdx_ty_utils` works these out from a type and asks `qdx_abi`. `rustc` does it the same way.
- **This removes the circle inside `check/checked`.** `Shapes` keeps the numbers of union cases, and the code that makes those numbers reads `Shapes`. The numbers are a type of `qdx_abi` now, and `Shapes` is in `qdx_ty_utils`. The expressions of the checked tree use neither. Only the record of a whole program has `Shapes` in it. `AddressCase` and `NestedCase` had a type and have none now, since it is always the type of the only field of that case. `NumberRead`, which `BlockForm` contains, moved from `compiler/check/builtins` with the numbers themselves.
- **The kinds of numbers** of the language, such as `u8`, are turned into a size by `qdx_ty_utils`, so `qdx_abi` needs no package for them.
- **Which registers** take arguments and results is decided in the code generator, as in Cranelift and LLVM. `qdx_abi` says only which kind a word needs. The lists are in `places/places.qdx` today, and only `codegen`, `runtime` and `places` read them.
- **Left out** are `layout/coroutine.rs`, vectors without a fixed size and the `repr` options, which qdx does not have, and `layout/ty.rs`, whose trait asks a type for its fields while the layout is worked out. Here the fields are described first.
- **One difference in the folders.** `rustc` has `layout.rs` beside `layout/`. In qdx a folder is a module of its own and two modules cannot use each other, so `layout.qdx` is inside `layout/`.

The compiler writes the same programs as before it was built.

## `qdx_target`

- **Job.** Say which targets there are and what each one needs.
- **In.** The name of a target, as `x86_64-linux`.
- **Out.** Its processor and the level it needs, its OS, the oldest version it runs on, and whether its programs can run from memory.
- **Must not know.** Registers, instructions, file formats, and the types of a program.
- **Uses.** Nothing.

```
compiler/target/src/
  target.qdx          the targets, found by name, and what each one needs
```

`rustc_target` has one file for each of its targets, and with them how each one passes arguments and the names of its registers. Two targets fit in one file here. Registers and the passing of arguments are not in it, because `rustc` gives that work to LLVM, and `qdx` does it in the code generator.

## `qdx_x86`

- **Job.** Turn one instruction into bytes.
- **In.** An instruction, its registers, its place in memory and its number.
- **Out.** The bytes.
- **Must not know.** What a register is used for, labels, where the code will be, the OS, and anything of `qdx`.
- **Uses.** Nothing.

The model is `cranelift-assembler-x64`, read on 2 January 2027 at commit `85de7f2`. `rustc` has no package for this, since LLVM or Cranelift writes its instructions. In both of those it is a part of its own, below the one that chooses instructions and registers.

```
compiler/x86/src/
  registers.qdx       the registers and their numbers
  operands.qdx        a register, or a place in memory made of a base, an index and an offset
  rex.qdx             how most instructions begin, and how their operands are written
  vex.qdx             how vector instructions and some others begin
  encoding.qdx        the description of an instruction, and writing one from it
  features.qdx        what a processor can have, and what each level has
  instructions/       the descriptions, a file for each kind, as mov.qdx, add.qdx, shift.qdx and jmp.qdx,
                      and the beginnings they share in forms.qdx
compiler/x86/fuzz/    a program that has objdump read random instructions back
```

| File | In `cranelift-assembler-x64` |
| --- | --- |
| `registers.qdx` | `gpr.rs`, `xmm.rs` |
| `operands.qdx` | `mem.rs` |
| `rex.qdx`, `vex.qdx` | `rex.rs`, `vex.rs` |
| `encoding.qdx` | `meta/src/dsl/encoding.rs`, `meta/src/generate/format.rs` |
| `features.qdx` | `features.rs`, `meta/src/dsl/features.rs`, and the levels in `codegen/meta/src/isa/x86.rs` |
| `instructions/` | `meta/src/instructions/` |

- **An instruction is described once, on one line,** close to how the manual of Intel writes it. Cranelift writes `rex(0x3).w().r()` for adding a register or memory of 64 bits to a register. Here the same line is a constant made by a `const fn`, so the compiler works it out and no build script is needed. Cranelift generates Rust code from its lines. What many lines share is a `const fn` of its own in `forms.qdx`, so `vector("\xFE")` is the whole description of `vpaddd`.
- **Registers are operands.** `mov_rcx_rax` and 169 others like it had a register in their name and bytes of their own. Now there is one description for each form of an instruction.
- **Each form has its own name.** Adding two registers can be written in two ways of the same length. Where the code generator used both, it now uses one.
- **No other package writes the bytes of an instruction.** Before, 90 places in 23 files did. What is left outside is data, and the `int3` that fills the room between functions.
- **A distance that is not known yet** is left to the caller. `qdx_x86` writes the bytes before it. Labels, jumps to them and the order of code are not in it, as in Cranelift, where they are in `machinst/buffer.rs`. The tree of code in `x86/code.qdx` is written again in the code generator.
- **Tested against another program.** Cranelift writes random instructions and has a disassembler of Intel read them back. The fuzzer in `compiler/x86/fuzz` does the same with `objdump`, for every description. It is not part of `check`, which needs no other program, as `fuzz/windows` is not.
- **Each instruction says what processor it needs.** Its description names the feature, as in `vector("\xFE").needs(Avx2())`, and one without a name works on every x86-64 processor. In Cranelift each line of `meta/src/instructions/` ends the same way, as in `(_64b | compat) & avx`. The names are those of the manual of Intel, in `features.qdx`, which also says which of them the level x86-64-v3 has.
- **What a program may use comes from its target.** `processor_level` in `qdx_target` gives the level, which is 3 for both targets today. A test in `compiler/x86/fuzz` holds every description against it, so an instruction that is too new is found before a program stops on someone's machine. Once two targets differ in level, the code generator asks `is_in_level` before it picks an instruction. Each feature was compared with what the GNU assembler accepts on 2 January 2027. Where a form needs more for a register than for memory, as `vbroadcastss`, the description names the larger need.
- **AVX-512** comes as a third way to begin an instruction, in `evex.qdx` beside `rex.qdx` and `vex.qdx`, as in `evex.rs`. It needs features first, since x86-64-v3 does not have it.
- **Left out** are registers that are not chosen yet (the trait `Registers`), because instructions are written here after the registers are chosen.

Measured on 2 January 2027, writing the instructions of the compiler itself takes 1.47 s where it took 1.40 s, because an instruction is put together from several small pieces. The whole build takes as long as before, 17.8 s.

## `qdx_object`

- **Job.** Write files in the formats of ELF and PE, and the debug file of Windows.
- **In.** What the caller wants in the file, section by section.
- **Out.** The bytes of the file, and where each section is.
- **Must not know.** Which compiler made the bytes, which sections a program of `qdx` has, and how to save or run a file.
- **Uses.** Nothing.

An object file here is any file of the ELF or PE family, and an executable is one of them. The model is the library `object` of Rust, read on 2 January 2027 at commit `410a041`. Cranelift and `rustc` use it. They write one file for each part of a program and a linker joins them. `qdx` has the whole program at once, so it writes the executable itself and nobody has to install a linker.

```
compiler/object/src/
  elf/                the numbers and sizes of ELF
  pe/                 the numbers and sizes of PE
  write/              the table of names
    elf/              Writer, and the records of the format as bytes
    pe/               Writer, imports, relocations, resources, icons, versions, the debug directory and the checksum
    pdb/              the debug file
compiler/object/fuzz/ a program that has readelf and objdump read random files back
```

| Folder | In `object` |
| --- | --- |
| `elf/`, `pe/` | `elf.rs`, `pe.rs` |
| `write/write.qdx` | `write/string.rs` |
| `write/elf/` | `write/elf/writer.rs`, `write/elf/encoder.rs` |
| `write/pe/writer.qdx` | `write/pe.rs` |
| The rest of `write/pe/`, and `write/pdb/` | Nothing that writes these was found in it |

- **The caller decides what is in the file.** It reserves a section in a `Writer`, gets its place, and writes its bytes later. The size of a page, of a block of the file, of the stack and the address of the program are all given by the caller. So the sections of a `qdx` program and their order are in the compiler, in `link/files/linux` and `link/files/windows`.
- **First the places, then the bytes,** as in `write/pe.rs`, since code needs the addresses of imports before it is complete. An ELF file is written in one go and its headers are put before it at the end, as `SinglePhase` does.
- **Names are written once.** A name that is the end of another is found inside it, as in `write/string.rs`. So a name gets a number first and a place when all are known.
- **Not taken over** is the record `Object`, which lays out a `.o` file by itself. `object` does not use it for executables either.
- **Later** comes reading, as a folder `read/` beside `write/`, and writing `.o` files with their symbols and relocations. Both are for C, which needs its own design. Joining files in `qdx` itself keeps the promise of `manifest.md` that every machine makes the same program, which a linker of the system does not. Mach-O comes with a target for macOS.

## `qdx_ast` and `qdx_hir`

Today one tree has two meanings. The parser makes it, `resolve` puts full names in the place of the written ones, and the checker reads the same kind of tree. Counted on 2 January 2027, its types are named in 670 places of `check`, 235 of `parse` and 217 of `resolve`. `rustc` has a tree for each meaning.

| Package | Job | In `rustc` |
| --- | --- | --- |
| `qdx_ast` | The code as it was written | `rustc_ast` |
| `qdx_hir` | The same code with every name looked up and short forms written out | `rustc_hir` |

```
tokens -> parse -> qdx_ast -> resolve -> qdx_hir -> check -> checked tree
```

- **`qdx_ast` must not know** what a name means, whether it is a record or a union, and anything that is worked out. It uses only `qdx_span`. A number is kept as the text it was written with, as in `token::Lit` of `rustc_ast`, and is read on the way to `qdx_hir`.
- **A written type is its own kind,** with its place in the source, as `Ty` of `rustc_ast/src/ast.rs`. Today a written type has no room for its place, so the parser puts it behind the name as text (`pack_site`), and `resolve` takes it off again. That goes.
- **It has every branch of a `target os` block.** Today the parser is told the OS and keeps only its branch, so a file is read again for each OS. `incremental.md` (`I1`) wants it read once, and `resolve` picks the branch then.
- **Nothing written is lost.** Lifetimes are in it, which the parser takes out of a type today. A type can have a number in it, which fixed arrays need (`arrays.md`).
- **The parser writes nothing out.** Names such as `%items`, which it makes for a `for` today, belong to the next step.
- **A name is a record** with its text and its place, and not plain text, which leaves room for `macro` (Where macros run).
- **`resolve` makes the second tree,** as `rustc_ast_lowering` does. A derive becomes an `impl` there. What a `for` goes through is known only to the checker, so it turns one into a plain loop.
- **`qdx_hir` has the types of `qdx_ty`** where a type is written, since a name is looked up by then.

All three are built, on 2 January 2027. These parts are left.

- **A type holds the name of its declaration as text,** and not its number as in `rustc`. The checker, `ir` and `codegen` name the copies of a function by such texts, as in `show[Point]@std/fmt`. Measured that day on the compiler building itself, making those texts is 4% of the time and comparing types 1%, while `ir` is 49%. So the numbers come with `qdx_thir` and `qdx_mir`, which name a copy by its function and its types.
- **A local name is text too.** It gets a number with `qdx_thir`.
- **Checks are not part of the lowering.** Where `break` can be is checked in `check/func/loops.qdx`, as in `rustc_hir_typeck/loops.rs`, and `pub` in `compiler/privacy`, as in `rustc_privacy`. One check is still there, which refuses a change to what a `for` goes through. It moves to the borrow check.
- **The operators are those of `qdx_ast`,** as `rustc_hir` uses those of `rustc_ast`. `++` has a case of its own in `qdx_hir`, since it calls a function that is looked up by name.
- **The parser and the lowering are folders of the compiler.** They become `qdx_parse` and `qdx_ast_lowering` when errors have a package of their own, since both use `compiler/report`.

## `qdx_thir`

Status: built on 2 January 2027, and the checker writes it. Macros, copies and the old `ir` still read the old tree, which is made from the new one in `check/checked/from_thir.qdx` and `old_matches.qdx`. Both files go with the old tree. The model is THIR of `rustc` (`rustc_middle/src/thir.rs`, and `rustc_mir_build/src/thir`, which makes it), read on 2 January 2027 at commit `8fa4b7b`.

- **Job.** A program after its types are checked. Every name is looked up, every expression has its type, and an operator on a type of the program is already the call it stands for. `qdx_mir` is made from it.
- **In.** The `qdx_hir` of a function and what the checker found out about it.
- **Must not know.** How a value is stored, and anything about registers or the target.
- **Uses.** `qdx_span`, `qdx_ast` for the operators, and `qdx_ty`.

```
qdx_hir -> check -> qdx_thir -> macros and copies -> qdx_mir
```

### What changes

| | Today | In `qdx_thir` | In `rustc` |
| --- | --- | --- | --- |
| The type of an expression | In some kinds of expression, and worked out again elsewhere | On every expression | `Expr.ty` |
| A type | The whole type, copied to each place | A number into the table of the function | `Ty` and `TyKind` |
| A function that is called | Text, as `show[Point]@std/fmt` | The number of its declaration, and its types | `Instance` |
| A variable | Text | A number, with a list of the variables in the function | `LocalVarId` |
| Operators | `ArithOp` and `CompareOp` | `BinOp` of `qdx_ast` | `BinOp` of MIR |
| A borrow | A record of the type `&T` | `Borrow` and `Deref` | `Borrow` and `Deref` |

- **The table of types is small.** Counted on the compiler building itself on 2 January 2027, after the copies are made, there are 24,765 functions with 586,647 expressions. Types are written in 180,587 places and only 5,945 of them are different. So a number on every expression is 4.7 MB, and comparing two types is comparing two numbers.
- **`Ty` becomes the number and `TyKind` what it stands for,** as in `rustc`. A `TyKind` has the numbers of the types inside it and not those types, so `Vec[Vec[i64]]` is three entries. That is what makes each type stored once, and why it cannot be the same as the type the checker has today, which holds the types inside it whole.
- **A number is as fast as the pointer of `rustc`.** Measured on 2 January 2027 with 300 million steps from entry to entry in a list of 6,075. With entries of two words a step took 3.2 ns by pointer in Rust, and 2.6 ns by number in Rust and in `qdx`. With six words it took 3.5, 3.7 and 5.8 ns. The likely cause of the last one is that `qdx` stores a record of more than two words behind an address (`inline-records.md`). A region also moves the values it gives back, so an address could not say which type it is, for the same reason OCaml numbers such values (Filliâtre and Conchon, "Type-Safe Modular Hash-Consing", 2006). How often a type is looked up, and what that costs, is counted when the checker writes the new tree.
- **The checker keeps its own type for now.** It makes types in most of the places that do, and the rest of `check` is written again after MIR. Where it writes the tree, it puts each type into the table.
- **The table says which types have a type parameter inside,** as `TypeFlags` in `rustc`, so a copy can leave the others alone. Whether a type is copied or moved, holds a borrow or needs a drop depends on its declaration and its `impl`s, which the table does not know. `rustc` answers those in `rustc_ty_utils` (`common_traits.rs`, `needs_drop.rs`) and keeps the answers. Here they come in `qdx_ty_utils`.
- **A fixed array is a type from the start.** `TyKind` has an array with its item and its length, and an argument of a type is a type or a number, as `GenericArg` in `rustc`. The tree has an array of written items, and one value repeated, as `Array` and `Repeat` of THIR. No program can write one until the storage is there (`arrays.md`).
- **There is room for more.** A number type with some of its numbers left out (`pattern-types.md`) is one more kind in the table. A variable keeps its name and its place in the source, which `--debug` needs.
- **What the compiler makes gets a number too.** A closure, the body a trait gives and the function that starts a program are declarations that come after those of the source.
- **A borrow is said as one,** because the check of borrows has to see which place is borrowed.

### Where it differs from THIR

- **Each function has its own table of types,** with its own list of variables and of functions it calls. One table for the program would have to be copied whole for each function that is checked in a region. A copy of a generic function then fills in its table once, and its tree stays as it is.
- **The tree stays nested.** `rustc` keeps the expressions of a function in lists, and an expression has the numbers of its parts. It can, since it makes THIR once and then only reads it. Here macros and the copies of generic functions write parts of the tree anew, which is simple when a part holds its own parts.
- **It is copied for each set of types.** `rustc` copies MIR instead. `mir.md` says why this is not possible here yet.
- **It has what macros need.** Those are code as a value, the place where code is put in, and an expression that depends on a type which is not known yet.
- **Nothing says where a temporary value ends** (`Scope`, `temp_scope_id`). It is needed when values are dropped (`O1`).

### What does not go into it

The folders `checked`, `builtins` and `hash` have about 4,500 lines and were planned as one package. They do four jobs, which `rustc` keeps apart.

| Today | Goes to | In `rustc` |
| --- | --- | --- |
| The tree in `checked/checked.qdx` | `qdx_thir` | `rustc_middle/src/thir.rs` |
| The operations of the machine, in `builtins` and `checked/machine_ops.qdx` | `intrinsic.qdx` of `qdx_ty`, since MIR has them too | `rustc_middle/src/ty/intrinsic.rs` |
| The types those take and give | Stays with the checker | `rustc_hir_analysis/src/check/intrinsic.rs` |
| `layout`, `numbering`, `spaces` and the part of `spread` that asks how a type is stored | `qdx_ty_utils` | `rustc_ty_utils/src/layout.rs` |
| What changes the functions to store less, in `wrappers` and the rest of `spread` | Stays for the old `ir`, and is written again as passes of MIR | `rustc_mir_transform` |
| `hash` | Stays a folder. It reads the new tree | Nothing with this job |

### Files

```
compiler/thir/src/
  thir.qdx            the tree
compiler/ty/src/      new beside the files of today
  context/            the table of types, in a module of its own while the checker has its own type
  instance.qdx        a function and its types
  intrinsic.qdx       the operations of the machine
```

### Order of work

After each step the compiler makes the same programs as before. So nothing that changes the language is built in between.

Before them, on 2 January 2027, each file came to be read once for every OS, which is the first part of `I1` (`incremental.md`).

1. `Ty` and `TyKind`, and the table of types, with arrays and numbers as arguments. Built on 2 January 2027.
2. `intrinsic.qdx`, and `qdx_ty_utils` with the layouts. Built on 2 January 2027.
3. `qdx_thir`, and the checker writes it, with types, numbers for variables, places, patterns and the operators of `qdx_ast`. Built on 2 January 2027, with `qdx_mir` made from it.
4. `Instance` in the place of names. The copies and the macros use it. A type is worked out once for each set of types a function is copied for, and not in every place it stands (`I3`).
5. What else reads the tree, which is `ambient`, `loops`, `hash`, `test` and the old `ir`. `ir` and `codegen` go on with names as text, so each `Instance` has its text made once, for them.

- **It is not expected to save much time by itself.** `ir` takes about half of the time and keeps its texts until `qdx_mir` takes its place.
- **`check/loops` goes with the old `ir`.** It turns each loop into a function that calls itself. In MIR a loop is blocks, so `qdx_mir` is made from the tree before that.

### How the table of types is passed

Each function has its own table. It is passed along as `&mut` to what makes a type, and as a borrow to what reads one. Counted on 2 January 2027, about 140 functions of the compiler make a type. About 25 of them work on the finished tree, in `mono`, `macros`, `hash`, `ambient`, `loops` and `ir`, and the others are in the checker and before it. The functions that call those 25 pass it on too, and how many they are is not counted. Nothing global is needed.
