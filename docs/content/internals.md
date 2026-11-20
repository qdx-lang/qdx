---
title: Internals
weight: 9
---

This page is for working on qdx itself. It explains how the compiler is put together and what code it produces, how the repository builds itself, and why the language has the rules it has.

## The compiler

The compiler is a qdx program in `compiler/`. It reads source files and writes one executable, in stages that each take the output of the one before. Each stage is a directory of its own, and so is each set of declarations that more than one stage shares. A directory exposes only what the stages after it call, and no two directories depend on each other, so the table below is also the order in which they may use one another: each uses only directories in rows above it.

| Directory | Exposes | Holds |
| --- | --- | --- |
| `compiler/names` | Identities and addresses, with `bare_name`, `identity_in` and `module_of`, and the names of `core` and the world and test runtimes. | How a declaration's identity is written, and hiding `core`'s address in messages. |
| `compiler/ast` | The syntax tree, and functions on types: `type_name`, `substituted`, `instance_label`. | What the parser makes and the checker reads. |
| `compiler/elf` | `elf_image` | The bytes of an executable file around the machine code. |
| `compiler/report` | `fail`, `fail_program`, `position_text` | Writing an error and ending the compiler. |
| `compiler/lex` | `token`, `tokenize`, `address_path_of` | Turning the bytes of a file into tokens, each with its file, line and column. |
| `compiler/builtins` | The built-in functions' signatures and the names, unions and signatures a world declaration makes. | What the resolver and the checker both need to know about names no source file declares. |
| `compiler/workspace` | `loaded_program_at`, `directory_of` | Reading the program's directory, `core` and every directory an address reaches. |
| `compiler/parse` | `parse_program` | Recursive descent from tokens to one syntax tree for the program. |
| `compiler/resolve` | `with_names_resolved`, `program_suggestions` | Turning every name in a body into the identity it means, the rules for `pub`, and the rule that no two directories depend on each other. |
| `compiler/checked` | The checked tree, and the record and union shapes it carries. | What the checker gives lowering, and the shapes the code generator reads. |
| `compiler/check` | `check_program` | Constants, types, worlds and the copies of generic functions. Takes the syntax tree and gives the checked tree, or an error. |
| `compiler/ir` | `lowered` | The checked tree in A-normal form, where the optimising passes work and which the code generator reads. |
| `compiler/codegen` | `emitted_program` | Machine code as bytes, directly from the IR. |

`main.qdx` exposes nothing. It reads the command line and runs the stages. `runtime/` beside it holds qdx source that `main.qdx` keeps as constants with `embed`, so it becomes part of the compiler when the compiler is built: `world.qdx`, the world runtime added to any program that declares a world, and `tests.qdx`, the test runtime added by `--tests`. Everything else the syntax needs is ordinary source in `core`. The parser writes the bare name a piece of syntax stands for into it (`nil` and `cons` in a list literal, `appended` in `++`, `equals` and `order` in comparisons, and `part` in a derived body), and the resolver looks that name up from the file like any other. A list literal is then checked as such and written into the checked tree as the cases the two names found.

**Tests.** The parser reads a function's tests after its body, and gives each one as a function with no parameters, marked with its subject and any `stops` message. Name resolution, constants, layering and type checking then treat a test's body like any other, and the test's name is a symbol of its own kind, so a call to it is refused. The test rules work on the checked tree:
- **The facts:** one walk over the body collects whether it calls the subject, which names it reads, which functions it calls, any `expect`, and any use of the argument built-ins.
- **The claim uses the subject:** the `let`s whose values come from the subject, directly or through earlier such `let`s, are followed in order, and the claim must read one of them or call the subject itself.
- **Arguments:** after every body is checked, the functions each test calls are followed until one uses an argument built-in or none is left.

**Test builds.** With `--tests`, the compiler adds the test runtime, `runtime/tests.qdx`, which shows values and writes reports. After checking, it rewrites each test of the program's directory:
- **Value tests:** the claim becomes a check of each part in turn. A comparison keeps its two sides in locals, compares them, and on failure calls the runtime with the test's header, the claim and the part as text, and both sides shown.
- **Source text:** each token keeps its spelling. The parser quotes a test's claim from the tokens after the body's last `;`, and splits it into parts at each `and` outside brackets. Tokens touching in the source are joined directly, and any other gap becomes one space, so the text is the source's own, with each line break or run of spaces made one space. A claim never has to be printed back from the syntax tree, so new syntax needs no printing code.
- **Stop tests:** the body's value is kept, and reaching the end reports that it returned.
- **The entry point:** a generated function replaces `main` as the place the executable starts. With no argument it prints the listing. With one, it compares the argument with each test's name and calls that test.
- **Printers:** after the generic copies are made, the compiler writes one function for each type a report shows, as it writes the copy routines of regions. Each one turns a value into a shape, which is a small union declared in the test runtime that can be an atom such as a number or text, a named node with its fields, or a list of items. A record or union gives a node, a list goes through a helper that calls itself last so a long list needs no stack, and an opaque type shows through its view.
- **Reports:** the runtime alone turns shapes into text. It decides whether a value is flat, and for values that are not, walks both shapes together to the first point where they differ, so the generated code holds no report logic.

**The test runner.** `qdx test` builds the test executable in memory and keeps it in a memory file, as `run` does, then runs it once for the listing and once for each test with `run_image`.
- **Starting a test:** the new process sends its output to files named from the runner's directory, then moves into the test's directory and starts the executable from the memory file, with an empty environment.
- **Waiting:** the runner blocks SIGINT and SIGTERM and turns them into a file descriptor, then waits on that and on a descriptor for the test's process together. Whichever becomes readable first decides: the test ended, or the runner was told to stop, in which case it kills the test and reports it as hanging.
- **Judging:** the runner compares the exit status and, for a `stops` test, the stop's message.

**Only what main reaches.** After code generation, the compiler follows every call and address in the generated code from `main` and leaves out each part nothing reaches. Tests, unused library functions and routines no comparison needs never reach an executable.

**Errors.** Every stage reports a problem the same way: it calls `fail` with a position and a message, which writes the line and ends the compiler. There is no recovery and no second error, so a stage can assume everything before it succeeded.

**The lexer** walks the bytes with an index and builds the token list backwards, reversing it once at the end. Its main function therefore calls itself in last position, and the length of a file costs no stack.

**The parser** is recursive descent, with one function per rule of the [grammar]({{< relref "language#grammar" >}}). Nothing is mutated: each function takes the remaining tokens and returns a record of what it read and the tokens after it. Before parsing, it scans every file for `record`, `component`, `union` and `world` followed by a name, which gives it the full set of type names in advance.

**Modules.** Every declaration has an identity, which is the text the rest of the compiler knows it by. In the program's own directory it is the bare name. Anywhere else it is the name with its directory, in the form a program writes, such as `joined@core`, `read_file@std/io` or `step@engine/physics`. The world and test runtimes are modules too, with names no source file can write, so their helpers cannot be reached. The parser gives each declaration and each type its identity as it reads them, knowing each file's directory from its path. Between parsing and checking, `compiler/resolve` rewrites every name in every body to an identity: a name with an address must be `pub` in that directory, and a bare name is looked up in the file's directory, then among the `pub` names of `core`, then among the built-ins. A name with the address `core` is refused, because `core`'s names are only ever written bare. Nothing in the compiler names `std`; any root not found in the workspace is looked up beside the compiler binary as a bundled root. From there on the compiler works on identities alone, and two directories' names can never collide. A function that takes `self` has its `self` type's name in its identity, in brackets after the rest, as `len@core[list]` or `moved[point@shapes]`. The impl functions of a trait are named the same way, so the brackets mean the same thing everywhere, and the name and the address are read from the text before them. The resolver also enters the identity without the brackets, `len@core`, as a family that stands for every `self` function of that name in the directory, so a name resolves to the family as it would to any declaration. A dot call without an address is the exception to resolving once, because its function depends on the type of the value before the dot. The resolver gives it the identity a bare name would have and marks it. The checker then tries the value type's directory (for functions declared for that type, not unrelated traits), the identity the resolver gave, `core` and the built-ins in turn, and asks each family for the member labelled with the value's type, so the first directory that declares the name for that type wins. When a message is written, the address of `core` is left out, so a name reads the way the program wrote it.

**Opaque types.** The resolver treats the cases of a `pub opaque` union as private, so another directory cannot name them. A case or record can also be reached without a name, through the type its position expects, or by `match` and `.field`. The checker therefore knows the directory of the function it is checking, and refuses making, matching or reading the fields of an opaque type from any other directory. A `compared as` or `ordered as` function is checked once against its type, and the checked tree records it for the type. A derived function on the type then calls it on each value of the type it takes, inside a region when the result is an `int` or a `bool`, so the view's values are given back as soon as the call ends. The clause also records the `ordered` trait as seen from its file, and `compared as` refuses to derive that trait.

**Directories do not depend on each other.** With every name resolved, the resolver knows for each use of a name which directory it is in and which directory declares it. A use of a function, constant, record, union, case or world in another directory, in a body, a signature or a field, makes the first directory depend on the second. If any directory can reach itself that way, the program is rejected, and the message lists each step around the circle with the name that makes it. The world and test runtimes are left out, because a program cannot write their names.

A dot call settled by the checker is counted by the identity the resolver gave it, which covers a call that falls back to the file's directory or `core`. A call that finds its function beside the value's type adds nothing, and the rule still holds, because a directory can only hold a value of a type from `b` if something it names already leads to `b`. That is a type it writes itself, or the signature or field type of a name it uses, and the walk counts both. So a call to `make@a()` that returns a type of `b` counts `a`, `a`'s signature counts `b`, and any circle through the dot call is already a circle through those names. The check can therefore stay in the resolver, before checking, and needs no pass over the checked code.

One dot call escapes that argument. When the resolver's directory declares the name only for other types, the checker passes it over and may settle the call in `core`, which the resolver never counted and which the value's type does not lead to. The resolver hands its graph of directories to the checker for this case, and the checker adds that one step and asks whether the directory it reached can lead back. Only `core/sys` sits below `core`, so the search is rare and short.

**Constants** are worked out first inside the checker. Each constant's expression has the constants it names put in, is checked like any expression, and is computed to a literal. Then every use of a constant in a function body, where no parameter, `let` or pattern of that name is in scope, is replaced by that literal, so the checker and the code generator never see a constant.

**The checker** first enters every top-level name in one symbol table, a `map` from the name to whatever it declares, whether that is a record, a union, a union case with its number, a function's signature, a constant, a world, a built-in or a family of `self` functions. A family lists its members, takes its place in the table like any declaration and so collides with a plain name, and grows with each member, so only two members for one type collide. A second declaration of any name is an error that says what already holds it, and every later question about a name, such as which record a call makes or which function it calls, is one lookup in that table. Then it checks each function body, computing a type for every expression. Each expression is checked knowing the type its position expects, if there is one, so an argument expects its parameter's type, a field value its field's type and a function body its result type.

Checking returns each expression as a node of the checked tree, a second tree type in `compiler/checked` that holds only what the code generator needs and has every decision already made.

- A field access is the field's position.
- A `match` is a switch whose arms carry their case numbers.
- A region carries the type it keeps, and a comparison the type it compares.
- A call is either a function call, a built-in or a world operation.
- A record or case being made carries its tag and the slot of each field.
- A world operation carries the world's kept versions and field counts.

Forms that only the parser makes cannot be written in the checked tree, and forms that only the checker makes cannot be written in the syntax tree. The code generator never looks a name up and never checks anything again. It knows locals only as a map from each name to its place, and the program's records and unions only to lay out what a region copies.

**Type parameters.** A type carries its arguments, and its printed name, such as `seq[int]`, is its identity: no two types print alike, so comparing types with `==` and comparing their names agree, and the routines that copy a type out of a region are named after it. A generic body is checked once, with each type parameter as a type of its own that allows only what its traits give. A comparison of `int`, `bool`, `bytes`, `entity` or a world becomes a node that records the type, so the code generator compares words, or calls the routine for `bytes`, which compares with `repe cmpsb`. Any other comparison is a call to the `equals` or `order` its file sees, checked like any call to a trait function. The checker keeps both forms in one node and the type they depend on, and when a function is copied for its types, the copy keeps the machine comparison if the type became one the machine compares and the call otherwise. A non-generic function goes through the same step with no types put in. The checker writes the type arguments it works out for each call into the tree, so `done()` comes out as `done[int]()`. After checking, the checker follows the calls from every function without type parameters, makes a copy of each generic function for each set of type arguments it finds, named like `count[int]`, with the types put in, and gives the code generator those copies instead of the generic functions. Every value is one word, so the copies differ in code only where a region copies by type.

**The IR.** Between checking and code generation, `compiler/ir` lowers every function to A-normal form, and the code generator reads that form directly. In it every operand is a number, a truth value, a bytes literal or a name, and every value that has parts is computed in a step of its own and named. The names the lowering makes hold `%`, which no source name can, so each such temporary is named once in its function and used once, in the order the source evaluated it. Branches, blocks, regions and the arms of a `match` stay terms inside the value that holds them, so every name keeps its scope. A value bound by `let` and computed by an `if` or `match` is a join point: the steps after it are where every branch continues.

Four passes work on this form, in this order, with reachability run again after inlining:
- **Reachability** keeps only the functions `main` reaches, counting as roots every function at a privileged address and every view, which the code generator calls without a call in the source. The library's unused functions are then never generated.
- **Filling cells in place** handles a function whose result, in some branch, is a record or union case made right after the function calls itself, with that call's value as one field, as `cons(head: f(x), tail: tail.mapped())` is. Such a function gets a twin with two more parameters, the address of the field still to be filled and the first cell made. Where the function made its cell after the call returned, the twin makes the cell first with that field empty, writes the cell's address into the field the call before left empty, and calls itself last with the new empty field, so the calls become a loop. Where the function gave back a value, the twin writes it into the empty field and gives back the first cell. The original function becomes one call to the twin with both new parameters 0, which inlining then puts in its callers; a 0 field address means no cell is made yet, so the first cell is the result. A list of any length is then built front to back in constant stack.
- **Inlining** replaces each call to a function that is called from exactly one place, or whose whole body is one call, by the function's body, as a block that first binds the parameters to the arguments. A parameter whose argument is already a variable is renamed to it instead of bound, unless the body binds that name too or the variable is a temporary the lowering made, which must stay used once. A function that calls itself is never inlined, nor `main`, nor a function already being inlined further up, so mutual recursion stops. The parameters and the names the lowering made are renamed with a suffix that holds `%`, so they cannot meet the caller's names. The function's own definition is left as it was; reachability, run again, drops it unless something still calls it.
- **Unboxing** keeps a record as its fields wherever nothing needs it whole. A `let` whose value is a block ending in a record, as an inlined constructor leaves, has the block's steps moved out in front of it, each name given a fresh suffix. A field read of a record that a `let` still in scope made becomes the field's value. A parameter that is never bound again and only has its fields read becomes one parameter for each field read, when every call passes a record made at the call, and the calls pass those fields; when some call has only a record made elsewhere, splitting would cost it a read for each field, so the parameter stays whole. A temporary that is now read somewhere else becomes an ordinary `let`, so it is still worked out where it was written. So does a temporary of a record no longer made, when working it out can stop the program or be seen: a call, a built-in, a world operation, a division, a remainder or a shift. Last, a `let` of a record, a field read or a name that nothing reads is dropped. Only the functions where one of these applies are rebuilt. `main`, the functions at a privileged address and the views keep their parameters, because the code generator calls them.

The rule needs no limit on size: the body is generated once either way, and the call, the frame and the return are saved.

**The code generator** returns machine code as a value: a tree whose leaves are bytes and whose nodes know their total size. A jump over a block is computed from the block's size, so nothing is patched afterwards. Two things are left as placeholders, the address of another function and the start of the current one, and a last pass fills them in while writing the tree into a buffer of exactly the right size. That write is the only place in the compiler where memory is changed after it is made.

Each leaf says what its bytes are, so a pass over the tree can tell them apart:
- **One instruction:** a plain instruction, a call, an address of another part, or a region profile counter update with its trailing bytes. No instruction is split across two leaves.
- **A relative instruction:** a jump or an address of nearby data, written as its opcode and a distance from its own end.
- **A repeated string instruction:** `rep movsb` and its kind.
- **Data:** bytes literals and error messages, kept inside the code with a jump around them.

**Counting instructions.** With `--count-instructions`, every part but the start routine is rewritten once its code is complete. A first walk gives each leaf's old offset and its new one. The second walk puts `pushfq`, an increment of a counter below `r13` and `popfq` before each instruction, so flags set before it reach the instruction after it unchanged. A repeated string instruction instead adds `rcx` before and subtracts it after, which counts the bytes it handled. Every relative instruction gets a new distance, from the new offsets of its own end and of its target, so a jump lands on the counting code of the instruction it targeted. A target that is not the start of a leaf stops the compiler. The counter is one more word pushed by the start routine, below the heap start and profile counter pointer, so it starts at zero when `main` is called, and the start routine writes it out when `main` returns.

## Generated code

Every value of the IR is computed into `rax` and then kept in a place: a register, a frame slot, or `rax` itself. `rax`, `rcx` and `rdx` are scratch for the operations; `rbx`, `rsi`, `rdi` and `r8` to `r12` hold values.

**Places.** Before a function is generated, one walk numbers its values in the order their code is emitted, branches in place, and notes where each name is last read and where the registers are lost: at a call, at a built-in other than the rotations and `byte_at`, at a world operation, at making a record or union value, at joining bytes, at a comparison done by a routine, and at the end of a region. A temporary read only by the next step, before that step loads anything else into `rax`, stays in `rax` and is never stored. A temporary that nothing reads is not computed. Every other name, parameters included, gets a register by linear scan when its life crosses none of those points and a register is free, and a frame slot otherwise. A point crosses a name's life only when it lies on a path to one of its reads. The walk notes which arm of each `match` and `if` every position is in, so a call in one arm does not cost a name that only another arm reads. A name bound twice in one function, which the source can do in different scopes, always gets a frame slot. The walk runs inside a region, and only the registers it chose and the temporaries nothing reads are kept.

**Operators.** A binary operator loads its left side into `rax` and applies the operation with its right side where that side is: a register, a frame slot, or a number that fits in 32 bits. When the right side is the temporary in `rax`, an operation whose order does not matter takes its left side as the operand instead; otherwise the right side goes to `rcx` first. A comparison that decides an `if` and is read nowhere else is not computed where it is written; the `if` compares and jumps on the opposite condition at once, with no 0 or 1 made. A chain of `++` whose pieces are read nowhere else is joined in one allocation.

The rotations and `byte_at` take their two arguments in `rax` and `rcx`, where other built-ins push theirs. A rotation by a written count is one instruction with the count in it.

`x & 0xffffffff` is a 32-bit move into `eax`, from a register, a frame slot or `eax` itself, because writing a 32-bit register clears the upper half.

A shift by a written count from 0 to 63 is one instruction with the count in it, and a written count of 64 or more gives its result with no shift. Division and remainder by a written number other than 0 and -1 need neither test. Every other count and divisor is tested as below.

**Calls.** The calling convention is the compiler's own and is not compatible with C. The first eleven arguments go in `rdi`, `rsi`, `rdx`, `r10`, `r8`, `r9`, `rax`, `rcx`, `r11`, `rbx` and `r12`, which starts with the kernel's own order. The caller moves them there all at once: moves from register to register first, in an order that never overwrites a register another move still reads, with `xchg` where two or more read each other in a circle, then loads from frame slots, numbers and bytes literals, which no move reads. Arguments past the eleventh are pushed first, left to right, and the callee removes them with `ret`, so argument number `i` of `n`, from 11 on, is at `rbp + 16 + 8 * (n - 1 - i)`. Every value register is the caller's to keep: none survives a call. The result comes back in `rax`. The world runtime calls pass their arguments the same way.

**Entry.** A function pushes `rbp` and sets it to the stack pointer, then pushes each register parameter that got a frame slot and moves each one that got a register there, again all at once.

**Locals.** A `let` with a register moves `rax` there. One with a frame slot pushes `rax`, and the name then refers to a fixed position below `rbp`, known from how many values are already on the stack at that point. At the end of a block its pushed locals are removed in one step.

**if and match.** An `if` tests `rax` and jumps over the first branch when it is zero, or compares and jumps on the opposite condition at once, as above. A comparison of two worlds is the exception: it calls the world runtime directly and tests `rax`. A `match` pushes the value it is matching on. Each arm but the last compares the case number at the start of the value's block with its own and jumps to the next arm if they differ.

**Self tail calls.** The new arguments go to the argument registers, as for a call, the stack is reset to the frame, and control jumps to the entry pushes and moves. With more than eleven arguments, the registers and the caller's slots are filled by one parallel move. Each move runs once nothing still to come reads its target, and a slot is copied to a slot with `push` and `pop` on memory, so no register is needed. When the moves left form a circle, one target is pushed below the frame first and read from there. A written number too large for 32 bits, or a bytes literal, going to a slot needs a register, so such a call still pushes every argument and pops them into place.

**Reserved registers.** Three are set at program start and used for nothing else.

| Register | Holds |
| --- | --- |
| `r13` | The stack pointer as the kernel left it, which points at the argument count. |
| `r14` | The end of the memory the heap has been given. |
| `r15` | The next free address on the heap. |

**Allocation.** Making a record, a union value or new bytes calls one shared routine with a size. It returns `r15` and moves `r15` up. If that passes `r14`, it first asks the kernel with `brk` to double the heap, or to extend it to the page boundary past `r15` if doubling is not enough. Doubling keeps the number of system calls to the logarithm of the heap's size; one per page made allocating outside a region about 20% slower. The kernel maps the pages only when they are first touched, so a doubled heap uses no more memory than an exact one. If the kernel refuses the doubled size, the routine asks for the exact one, and if it refuses that too, the program stops with `error: out of memory`.

**Regions.** A region pushes `r15` as its mark and runs its block. If the value is an `int`, a `bool`, `never` or a record with no fields, the heap is zeroed back to the mark and nothing is copied. Otherwise the region loads the address of the copy routine for the value's type and calls the evacuation routine.

Records and unions carry no type in memory, so the compiler writes two routines for each type a region's value can reach, and for `bytes`:

- **Copy** takes an address. One outside the region comes back unchanged. One already copied comes back as its forwarding address. Otherwise the block is copied to the end of the scratch copy, its scan routine is recorded beside it, and its final address is recorded as its forwarding address and returned. A union's size is found from its case number.
- **Scan** takes a copied block, calls the copy routine of each field that holds a block, writes back the address it gets, and returns the block's size.

The evacuation routine keeps the region's bounds in `rbx` and `r12`, and uses `r8` to `r11` for its scratch areas, which hold the forwarding addresses, the scan routine of each copied block, the copies themselves and the end of the copies. No other code runs while it works, so nothing else needs them kept. It takes scratch memory of three times the region from the heap, copies the value, then scans the copies in order until it reaches their end. That is a breadth-first copy with no recursion, so a value of any depth needs no stack. Each pointer is written with its final address while the copy is made. Last, the copies move down to the mark in one step, and everything from their new end to the end of the copy area is zeroed. The rest of the scratch memory was never written, so it is still zero and the heap above the value reads as zero, as allocation expects.

A shared block is copied once, and blocks below the mark are never touched. The copy puts the value first, so inside a moved value a block can point to a later one. What holds is that nothing made before a region points into it.

**Comparisons.** The code generator compares only what the machine compares. Records, unions and lists reach it as calls to `equals` and `order` in `core`, which are ordinary functions, so a comparison deep through a field other than the last uses stack for each level.

- **`int`, `bool` and `entity`** compare the two words.
- **`bytes`** calls one routine with the two values in `rax` and `rcx`. It compares the common length with `repe cmpsb`, then the lengths, and gives -1, 0 or 1.
- **A world version** calls `qdx_world_equal` in the world runtime. It compares the last step's results, the root's counts and free list, and every entity slot, then the component values of live entities that hold each component. A pool whose top page is the same in both versions is skipped, and a version that is no longer kept is unequal to every other version.

**Start of the heap.** Before calling `main`, the start routine pushes the heap's current end, so it sits one word below the stack pointer the kernel left, in `r13`. `heap_size()` subtracts it from `r15`. It is a size, not an address, so it is the same on every run. Below it comes the profile counters' address, which is zero without `--profile-regions`.

**Region profile.** With `--profile-regions`, the start routine first takes four words per region from the heap, then pushes the start of the heap and the counters' address, which sits two words below `r13`. The counters are taken before the start of the heap is noted, so `heap_size()` does not count them. Nothing frees them, because every region's mark is above them. Each region, when it ends, adds to its counters through that address. After `main` returns, the start routine writes one line per region with two small routines, one for text and one for a number in decimal, and exits with `main`'s result. The counters of a region are found at layout time from its position in the source, so code generation needs no running count.

**Runtime errors.** Every check is a test followed by a conditional jump to a small stop routine placed after all the functions, so a check that passes falls through to the next instruction. Each stop routine loads the address and length of its message, stored right after it, and calls a shared routine that writes the message to standard error and exits with status 1. There is one stop routine for each distinct message, and a message holds the place of its check, so two checks share one only where they are the same check, as `slice`'s two range tests are. A division first tests the divisor, and stops if it is zero. A divisor of -1 is handled without the processor's divide instruction, which would fault on the smallest `int`. A shift compares its count with 63 as an unsigned number, so one test sends both a negative count and a count of 64 or more away from the shift instruction, which would use only the count's low six bits. There, a negative count stops the program the same way, and a large one gives 0, or the sign copied into every bit for `>>`.

**Layout.** The file starts with a 64-byte file header and a 56-byte program header. The code follows, beginning with a start routine, the allocation routine and the runtime error routine, then the `bytes` comparison routine, the generated region routines and every reachable function in order, and ending with the stop routines of the checks. A bytes literal sits inside the function that uses it, with a jump around it. All jumps and calls are relative, so the kernel can load the program at any address.

## Bootstrapping

The compiler is written in qdx, so compiling it needs a compiler. The repository carries one, already built, as `bootstrap/qdx`. It is the only file in the repository that is not source.

The build makes three compilers from the same source, each with the command `<compiler> build compiler -o <output>`. Each compiler reads `core/` and the standard library in `std/` from the directory above its own, so a seed knows only the libraries its source knew. The table gives each build in turn.

| Built | By | Meaning |
| --- | --- | --- |
| `build/qdx1` | `bootstrap/qdx` | The new source, compiled by the old compiler. |
| `build/qdx2` | `build/qdx1` | The new source, compiled by the new compiler. |
| `build/qdx3` | `build/qdx2` | The same again. |

`qdx2` and `qdx3` must be identical. If the new compiler cannot reproduce itself, the build stops. `qdx1` may differ, because the old compiler may generate code differently from the new one.

**Changing the language takes two steps.** The bootstrap compiler has to be able to compile the compiler's own source, so the compiler cannot start using a feature in the same change that adds it. To add something the compiler or the library will use:

1. Add the feature to the compiler, without using it anywhere in `compiler/`, `core/` or `std/`. Build, reseed, commit.
2. Use it. Build, reseed, commit.

Removing a feature goes the other way: stop using it and reseed, then remove it and reseed. A feature that only other programs will use needs one step.

**If the binary is lost.** The git tag `ocaml-seed` marks the last commit at which the compiler could be built without itself, from an earlier version written in OCaml. Building from there and walking forward through the commits, reseeding at each, recovers it. This has never been tried.

## When to add a test

A test exists to protect one rule of the language, the library or the engine, and its name states the rule: `subtraction_groups_left_to_right`, `match_must_cover_every_case`.

Before adding one, name the change to the project's own code that would make it fail. If there is no such change, the test is checking the processor or the kernel and does not belong.

A test of the language is a case that holds its whole program, so it never depends on where it is kept or on another test. A case or a `test` that writes a file writes it in its own directory, which the build gives it empty.

[Building and testing qdx]({{< relref "building#the-tests" >}}) describes the layout of the tests and how to add one.

## Reasons for the rules

**Nothing is changed after it is made.** The engine must give the same result every time for the same inputs, and must be able to keep an old state while computing a new one. Both are simple when values cannot change. The `raw_` functions are the exception, and they exist so that the library and the engine can be written in qdx and not in another language.

**No loops.** A loop is only useful with something that changes. A function calling itself in last position costs the same, and the compiler guarantees it.

**One form for each construct.** The language is meant to be written by programs as well as people. A writer that has never seen qdx does better when there is exactly one accepted form and the error for any other says what was wanted.

**Every match is complete.** A `match` that could skip a case would let a new case be added without anyone revisiting the code that handles the union. Requiring every case turns that into a list of compile errors.

**No comments.** A comment can stop matching the code it describes, and nothing checks it. Names are checked.

**No automatic conversions.** Mixing a number with text or a truth value is almost always a mistake, so each conversion is a visible function call.

**A directory is a module, with no imports.** Programs are written by agents as well as people, and agents find code by searching text. The rules are chosen so that one search settles what a name means:
- **Addresses:** a name from another directory carries that directory's path, so `rg "pub fn step" engine/physics/` finds its one definition.
- **Collisions:** two directories cannot collide, because every reference between them carries a path and the file system keeps paths unique.
- **The library:** a bare name looks in its own directory before the library, so adding a name to the library never breaks a program.
- **Imports:** a wrong or missing import is one of the most common mistakes in generated code, and with no import statements there is none to get wrong.

**Directories form layers.** No two directories may depend on each other. The compiler finds every dependency from the addresses alone, so a program declares nothing extra. A list of allowed dependencies per directory was rejected, because it would only repeat what the addresses already say.

**The compiler knows a few primitives, and the rest is source.** The compiler knows values (`int`, `bool` and `bytes` with the operations the machine has for them, raw memory and `raw_kernel_call`), shapes (records, unions and `match`), abstraction (functions, type parameters, traits and derived bodies) and memory (regions). Everything else, `list`, `maybe`, comparison, showing and hashing included, is a declaration in `core` or a library. Where syntax needs one of them, as a list literal needs `nil` and `cons`, it stands for a bare name looked up from the file, so the compiler never holds the identity or the directory of anything in `core` or `std`. Every library feature taught to the compiler would be one more thing to change as the libraries grow, so a need is met by a general primitive that libraries build on, and the compiler can settle while `core` and `std` grow. When library code runs slower than the compiler's own code did, the optimiser is what changes, not where the feature lives.

**`core` beside `std`.** The library holds two kinds of code. The language's vocabulary, which is `list`, `maybe`, `map`, the functions on them and on the primitive types, output and the everyday traits, is used by every program, so it lives in `core` and is written bare. Files, processes, hash algorithms and the rest of what a program asks of the system are used by a few programs each, and such a call is clearer when it says where it comes from, so they live in addressed modules under `std`. Rust draws the same line between its `core` and `std`. When both kinds sat in one flat `std` behind a special rule, all of it was loaded in every compilation, which made every build of `tasks/` about 14% slower for 200 lines of `shown`, `hashed` and `encoded` it did not use, and every private helper shared one namespace, which is why SHA-256 put `sha256_` in front of every name. `core` cannot depend on `std`, because directories form layers, so the Linux numbers and system call wrappers live in `core/sys`, which `core` uses and `std` addresses, and there is one system layer.

**`core` hashes with no algorithm.** `hashed` says how a value is fed to a hash and `hasher` says what a hash state does, as Rust's `Hash` and `Hasher` do. Each algorithm is a directory of `std/crypto` with its state type and an `impl hasher`, so the address appears once, where the algorithm is chosen, as in `value.hash(sha256_start@std/crypto/sha256()).finished()`, and a faster algorithm can be added beside SHA-256 without touching `core`.

**Values are compared by contents.** Values never change, so a value has no identity apart from its contents, and two values with the same contents are the same value. `==` follows the fields with nothing written per type, and stopping at the first difference is what makes `<` field by field. A type whose layout is not its meaning, such as a balanced tree, hides its layout as an opaque type and names the one function it is compared through. Then no code outside it can tell two equal values apart. A comparison never fails while the program runs: everything that cannot be compared is refused when compiling.

**Bit operators have no order with arithmetic.** Languages disagree on where they go: `a + b << c` is `(a + b) << c` in C and Rust and `a + (b << c)` in Go, and C puts `&` below `==` only because B used `&` for both meanings. A writer used to one language would get a program that compiles and means something else, so qdx accepts neither reading and asks for parentheses, as Zig and Carbon do. Comparisons still come after the bit operators, because the other reading of `x & 1 == 0` cannot type-check.

**A shift by n is n shifts by one.** C leaves large counts undefined, Java and the processor use only the low bits, and Rust behaves differently in its debug and release builds. qdx has one build and wrapping arithmetic, so `x << n` is `x` times 2 to the `n`, wrapped, for every count, and `(1 << n) - 1` is right at 64. A negative count has no such meaning and stops the program, as division by zero does.

**One integer type.** `>>>` gives the shift that fills with zeros, as in Java, instead of an unsigned type. 32-bit algorithms keep their words in a non-negative `int`, and 64-bit ones need only `>>>`. An unsigned type would bring conversions, a second meaning for `<`, and a type for every literal. A hexadecimal literal names the 64 bits, so constants from published algorithms are written as published.

**`~` for the complement.** Go and Carbon write `^a`. `~` is what C, Java, JavaScript, Python and C# write, so it is what a writer reaches for, and `^` keeps one meaning.

**Derived functions are checked where they are written.** A derived body is checked once against its trait and its `needs`, then unrolled for each type, so a mistake in generic code shows at its definition and the result costs what a hand-written `impl` would. Template-style code, as in Zig's `comptime` and C++26 reflection, is checked only when it is used and needs a step limit to end. A generic representation of types, as in GHC's `Generics`, is checked but asks the writer for type-level encodings that agents rarely get right, and costs nothing only if inlining removes the encoding completely. Reflection at run time, as in Go and Java, costs time and is not checked. Walking the fields of declared types covers comparison, showing, hashing and encoding, so checking at the definition gives up nothing they need.

**No register survives a call.** A value live across a call gets a frame slot. Registers a callee must save would keep such a value without a store, but every tail call would have to restore them first, which general tail calls would make a cost on every loop, and a function that used one would save it whether its caller needed it or not. For the same reason the callee removes its stack arguments, so a tail call leaves the stack where its caller expects it. Registers are given by linear scan over the order the code is emitted, one pass per function, because graph colouring needs an interference graph for every function on every build and gains only fewer moves in large ones. The code generator reads the IR itself, not a tree raised back from it, so the allocator sees the IR's names, scopes and join points.

**Everything is built here.** The compiler writes machine code and the executable format itself, the library talks to the kernel itself, and the build is a qdx program. Nothing outside the repository can change how a program behaves.

These choices have costs today: code is longer than it would be with loops and function values, building long text or long lists the obvious way can be slow, and memory is not reclaimed during a run outside regions and the engine's own stores. [Status]({{< relref "status" >}}) separates the costs that are meant to stay from the ones that are not done yet.
