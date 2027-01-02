# The packages of the compiler

Status: 2 January 2027. The manifest (`manifest.md`), which makes packages possible, is built as far as they need. `qdx_span` is built with `span.qdx` and `source_map.qdx`. Its other files are added with the packages that use them. `qdx_lexer` is built. `qdx_abi` is built without `conventions.qdx` and `callconv/registers.qdx`, which come with the code generator. `qdx_target` is built. `qdx_x86` is built. The others follow one at a time, from the lowest up.

## How a package is designed

`rustc` is the model wherever its division is good. Code is written to fit the design and is not only moved. Each package answers four questions.

1. What is its one job?
2. What goes in, and what comes out?
3. What must it not know?
4. Which packages does it use? Those are always below it, so there is never a circle.

"Uses nothing" means no other package of the compiler. Every package uses `std`, which has what `rustc` keeps in `rustc_arena`, `rustc_index`, `rustc_hashes`, `rustc_serialize` and most of `rustc_data_structures`.

## The lowest packages

```
parse                 uses span and lexer, and turns lengths into positions
span   lexer   abi    use nothing of each other
```

## Where macros run

`rustc` runs macros on tokens, before it knows any type, in `rustc_expand`. That division does not fit qdx. A `const fn` that returns code runs on the checked tree, and it takes turns with the copying of generic functions. A macro can need a new copy, and that copy can have macros in it. So no package stands between `parse` and `resolve` for them, and what runs code in the compiler gets its own package above the checked tree and above the copies. The closest in `rustc` is `rustc_const_eval`.

The `macro` of `macros.md` is different, since it can make declarations. It waits until after `O1`, and nothing is built for it before. The lowest packages only leave room for it.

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
- **Left out** are `hygiene.rs`, since macros work on typed code, `edition.rs`, `profiling.rs`, `macros.rs` and `fatal_error.rs`. `caching_source_map_view.rs` waits until looking up lines is slow. `lib.rs` is a mix of 2,934 lines and is not copied as one file.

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

- **Fields are described, not given as types.** The rules need to know how a field is stored, how many different values it has, whether it is always an address, and the cases it has if it is a union. `CaseShape` holds this for one case. One function, `number_union`, numbers a union alone and a union with others nested in it, where there were two. `qdx_ty_utils` will work these out from a type and ask `qdx_abi`. Until it is a package, `compiler/check/checked` does. `rustc` does it the same way.
- **This removes the circle inside `check/checked`.** `Shapes` keeps the numbers of union cases, and the code that makes those numbers reads `Shapes`. Once the numbers are a type of `qdx_abi`, `qdx_checked` uses `qdx_abi` and nothing of `qdx_ty_utils`. `AddressCase` and `NestedCase` had a type and have none now, since it is always the type of the only field of that case. `NumberRead`, which `BlockForm` contains, moved from `compiler/check/builtins` with the numbers themselves.
- **The kinds of numbers** of the language, such as `u8`, are turned into a size by `qdx_ty_utils`, so `qdx_abi` needs no package for them.
- **Which registers** take arguments and results is decided in the code generator, as in Cranelift and LLVM. `qdx_abi` says only which kind a word needs. The lists are in `places/places.qdx` today, and only `codegen`, `runtime` and `places` read them.
- **Left out** are `layout/coroutine.rs`, vectors without a fixed size and the `repr` options, which qdx does not have, and `layout/ty.rs`, whose trait asks a type for its fields while the layout is worked out. Here the fields are described first.
- **One difference in the folders.** `rustc` has `layout.rs` beside `layout/`. In qdx a folder is a module of its own and two modules cannot use each other, so `layout.qdx` is inside `layout/`.

The compiler writes the same programs as before it was built.

## `qdx_target`

- **Job.** Say which targets there are and what each one needs.
- **In.** The name of a target, as `x86_64-linux`.
- **Out.** Its processor, its OS, the oldest version it runs on, and whether its programs can run from memory.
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
| `instructions/` | `meta/src/instructions/` |

- **An instruction is described once, on one line,** close to how the manual of Intel writes it. Cranelift writes `rex(0x3).w().r()` for adding a register or memory of 64 bits to a register. Here the same line is a constant made by a `const fn`, so the compiler works it out and no build script is needed. Cranelift generates Rust code from its lines. What many lines share is a `const fn` of its own in `forms.qdx`, so `vector("\xFE")` is the whole description of `vpaddd`.
- **Registers are operands.** `mov_rcx_rax` and 169 others like it had a register in their name and bytes of their own. Now there is one description for each form of an instruction.
- **Each form has its own name.** Adding two registers can be written in two ways of the same length. Where the code generator used both, it now uses one.
- **No other package writes the bytes of an instruction.** Before, 90 places in 23 files did. What is left outside is data, and the `int3` that fills the room between functions.
- **A distance that is not known yet** is left to the code generator. `qdx_x86` writes the bytes before it. Labels, jumps to them and the order of code stay in the code generator, as in `machinst/buffer.rs` of Cranelift. The tree of code in `x86/code.qdx` goes there.
- **Tested against another program.** Cranelift writes random instructions and has a disassembler of Intel read them back. The fuzzer in `compiler/x86/fuzz` does the same with `objdump`, for every description. It is not part of `check`, which needs no other program, as `fuzz/windows` is not.
- **Left out** are AVX-512 (`evex.rs`), since programs need only an x86-64-v3 processor, and the list of what a processor can do (`features.rs`), since every program needs the same. Registers that are not chosen yet (the trait `Registers`) are left out too, because instructions are written here after the registers are chosen.

Measured on 2 January 2027, writing the instructions of the compiler itself takes 1.47 s where it took 1.40 s, because an instruction is put together from several small pieces. The whole build takes as long as before, 17.8 s.
