# Function values

Status: decided 20 November 2026, not built.

qdx has no function values. A function can only be called by its name, so behaviour a caller wants to choose has to be a new type with its own `impl`, and a list of things to run, such as a program's tests, can only be written by the compiler. With function values, a function is a value like any other, which can be passed, kept in a record or a list, compared, hashed, shown and saved, and called through the value. This design gives their meaning, how they live with regions, traits and the optimiser, and how the test harness of `testing.md` uses them first.

## Requirements

In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once writes and calls a function value correctly. The forms are the ones agents already know.
2. **Mistakes caught where they are made.** A function value is typed, a call through one is checked like any call, and a value that cannot have a trait is refused where the trait is needed.
3. **Clean code is never slower.** Passing a known function costs no more than calling it directly, as requirement 1 of `performance.md` asks.
4. **Deterministic.** Comparing, hashing and saving a function value give the same result on every run, build and machine.
5. **Searchable where it can be.** Taking a function's value names it, so a search finds every place a function is used as a value, and a function type says what a call through it can reach.
6. **The memory rules hold.** Values never change, nothing made before a region points into it, and registers never need to be found.
7. **The cost of building it** in the compiler, which never justifies weakening a requirement above it.

## Meaning

### Types and values

`fn(int, bytes) -> bool` is the type of a function that takes an `int` and a `bytes` and gives a `bool`, the form Rust uses for function pointers and the one closest to how qdx declares a function. A function's name written as a value gives its value, as in `items.sorted_by(score_of)` or `step@engine/physics`. A generic function takes its type arguments, written or worked out from the expected type, as `first[int]`. A function that takes `self` is named the same way, and where its name belongs to several types, the expected type's first parameter chooses, as a dot call's value chooses.

A value of a function type is called like a function, as `pick(a, b)`, and the call is checked against the type. A local name or parameter of a function type hides a function of the same name, as any later name hides an earlier one. A function value cannot be called with a dot, because a dot call finds its function by the type of the value before it.

A test cannot be taken as a value in source, as it cannot be called. Only the list of the program's tests in `testing.md` holds them.

### Closures

A closure is written where a function value is expected, with its parameters' types taken from that expected type. The written form is Rust's `|a, b| a + b`, which agents write most, and it is checked with the benchmark harness in `docs/bench/` before it is built. A closure captures the values of the names it uses from around it. Values never change, so capturing a value and capturing the name mean the same thing, and there is no choice of how to capture.

### Equality, hashing, showing and saving

Function values are compared by contents, as every qdx value is, and their contents are what they name.

- **A function** is equal to another value when both name the same function with the same type arguments. Two different functions that happen to behave alike are different values, as two different union cases with the same meaning are.
- **A closure** is equal to another when both are made at the same place in the source and their captured values are equal, as a record is equal field by field.
- **Hashing and saving** follow the same contents. A function is hashed and encoded as its identity, the text the compiler knows it by, such as `score_of@game/rules` or `len@core[list]`, and a closure as its place and its captured values.
- **Showing** a function gives its name as a program writes it, and a closure its place and captured values.
- **Order.** Function values have no order, as worlds have none.

A closure has `equatable`, `hashed`, `shown` or `encoded` when every value it captures has it, and using one where its captures lack the trait is refused with the capture named. Decoding a function finds its identity in a table of the functions whose values the program takes, so a saved value loads only into a program that still has that function, the same question any saved record raises about its type.

### Traits and function values

A trait is a property of a type, so `items.sorted()` sorts by the order the item type has everywhere. A function value is the caller's choice for one call, so `items.sorted_by(key)` sorts by whatever this caller asks. The library offers both where both are wanted, and they are two meanings, not two spellings of one. A function value never replaces an `impl`, because when every caller would pass the same function, the behaviour belongs to the type.

## Memory and calls

Every function value is one word, the address of a block whose first word points at the value's descriptor. A descriptor sits in the code and holds the function's entry, its identity, and for a closure the place it was made and its copy and scan routines.

- **A function** is a one-word block in the code, written once for each function whose value is taken. It is outside the heap, so a region returns it unchanged, as it returns any address outside the region.
- **A closure** is a heap block of its descriptor and its captured values. The block names its own copy and scan routines, because two closures of one function type can capture different things, so the type alone does not say how the block is laid out. This is the one kind of block that carries its routines, and evacuation calls them in place of the routines it finds by type. Values never change, so nothing else in the region rules moves.
- **Worlds** refuse function values in components, as they refuse text, because a component lives in the world's own stores and not on the heap.

A call through a value loads the descriptor and calls its entry with the value as one more argument, which a closure uses to reach its captures and a function ignores. Every value register is still the caller's to keep, so a call through a value is a call like any other for registers, tail calls and `stack.md`.

## The optimiser

qdx compiles the whole program and already copies each generic function for each set of types it is called with. A function whose function-typed parameter receives a known function or closure at a call is copied for that value in the same way, when the parameter is passed on unchanged in its own recursive calls, which is the rule that keeps generic copies finite. In the copy the call through the value is a direct call, so inlining, unboxing and filling cells in place all apply, and `items.mapped(double)` costs what the same walk written by hand costs. Only a value chosen while the program runs, such as one read from a list, stays a call through its descriptor, which is the cost of choosing at run time in any language.

## Searching

A function used as a value is written by name, so `rg "score_of"` finds every place it is passed, and the parameter's type says what any value passed there must be. What a call through a parameter reaches is found by searching for the callers of the function that takes it. That is one step more than a direct call needs, and the reason a trait stays the form for behaviour that belongs to a type.

## The list of tests, the first user

`testing.md` uses function values to give the program's tests to `std/testing` as data. The built-in `program_tests()` stands for a list literal of records the compiler writes, `[test_case(name: "...", ..., run: some_test), ...]`, with `test_case` looked up from the file that calls it, as a list literal's names are, and `run_tests` walks it as an ordinary list. Only function values, not closures, are needed for this, so it can be built as soon as the first step below lands.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed. They change `compiler/codegen/emit.qdx`, which `backend.md` is also reworking, so they are not built at the same time as a step of `P9`.

1. **Function values** (`F1a`) bring the type, taking a named function's value and calls through a value. They also bring equality, hashing, showing and encoding by identity, the descriptors, and copying a function for a known function argument, all documented in `language.md`, `internals.md` and `library.md`.
2. **Closures** (`F1b`) bring the written form chosen with the benchmark, captures, and closure blocks with their own copy and scan routines. They are compared by place and captures, and a function is copied for a known closure as for a known function.
3. **The library:** `sorted_by`, `mapped` and the other functions that take a caller's choice, where callers need them.

## Rejected

- **Comparing functions by address.** An address can change from one build to the next, which breaks determinism, and comparing what two functions do cannot be decided in general.
- **Representing every function value as a case of one union per function type,** which removes calls through an address. A call through a value chosen at run time becomes a `match` over every function of its type in the program, which grows with the program, and copying a function for a known value already removes the calls that matter.
- **Capturing names instead of values.** Values never change, so there is nothing a captured name could see that a captured value does not.
- **Calling a function value with a dot.** A dot call is found by the type of the value before it, and a second meaning would make every dot call ambiguous.

## Sources

- Zig's `builtin.test_functions` and `std.builtin.TestFn`, a list of name and function pointer that the default test runner walks: `lib/std/builtin.zig`, `lib/compiler/test_runner.zig`.
- Go's generated `_testmain.go`, which hands `testing.MainStart` a list of `{name, function}`: `src/cmd/go/internal/load/test.go`.
- Reynolds, Definitional interpreters for higher-order programming languages, 1972, for defunctionalization.
- Weeks, Whole-program compilation in MLton, 2006, for removing calls through function values in a whole program.
