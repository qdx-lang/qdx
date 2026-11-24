# Reflection and traits

Status: mostly built, 24 November 2026. Traits, `impl`, constraints, coherence, derived functions with `fold`, `build` and `part`, the `others` arm, shape functions, compile-time notes (`#[key = value, flag]`, `core/note.qdx`, `field.notes`, `type_notes`, `case_notes_at`, `case_notes`) and compile-time refusals (`refuse(message)`) are built and documented in [traits](../content/language.md#traits), [derived functions](../content/language.md#derived-functions) and [notes and refusals](../content/language.md#notes-and-refusals), with `equatable`, `ordered`, `shown`, `encoded`, `decoded`, `hasher`, `hashed`, `reported` and `note` in `core/`. Why derived bodies are checked where they are written, and the options rejected for them, is under Reasons for the rules in `docs/content/internals.md`. Reflection over declarations (`R2`) and the command line (`K1` in `commands.md`) are still to build.

The command line of `commands.md` needs two things reflection cannot do yet, notes and refusals. A third, seeing declarations and not only the fields of values, comes last, because no planned work needs it now. All three are general primitives, so every library gets them, and none teaches the compiler anything about command lines or tests.

## Requirements

The requirements apply to both sides, the agent writing generic code and the agent calling it. In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once writes a derived function such as a generic `hash` or `serialize` correctly, and calling one is no different from calling any other function. The forms follow what agents already know, which in practice means Rust's traits and derives and Zig's `comptime` field loops, rather than anything invented for qdx.
2. **Mistakes caught where they are made.** Generic code is type-checked once at its definition, the way qdx generics already are, so an error never surfaces later at a distant use as it does with C++ templates or Zig `comptime`. When a type cannot have a trait, using it where the trait is required fails at that use, with the reason.
3. **Fewest tokens over the whole task**, weighted as in `commands.md`, so learning counts most, then retries, then reading and writing.
4. **No drift.** Behaviour derived from a type follows the type automatically, so adding a field or a case needs no edit anywhere else.
5. **The module rules hold.** Reflection cannot see inside an `opaque` type from another directory and uses the type's declared view instead, just as `==` does. It cannot reach names that are not `pub`.
6. **Zero run-time cost.** Everything is resolved and specialized at compile time, with no type information at run time and no indirect calls, so the generated code costs no more than the hand-written version, as requirement 1 of `performance.md` demands.
7. **Deterministic and terminating.** Fields come in declaration order, so serialized bytes and hashes are stable across builds and machines. Compile-time work ends because of its structure, recursing over a type's parts with each type visited once, and never because of a step limit, which would be a number picked by feel.
8. **Exhaustiveness where it was chosen.** Code that matches cases by hand still has to cover every case.
9. **No user-defined syntax.** Generic code is ordinary qdx functions, and every call site is an ordinary call an agent can find with a search.
10. **Readable by people.**
11. **The cost of building it** in the compiler and the language, which never justifies weakening a requirement above it.

The usual project constraints still hold outside this ranking, so everything is built here, no number is picked by feel, and the compiler enforces the rules. Above all of them stands the rule that the compiler knows only primitives (Reasons for the rules in `docs/content/internals.md`), so a need is met by a general primitive that libraries build on, never by teaching the compiler one library's feature.

## Primitives still to add

- **Notes.** A type, a case or a field can carry notes, which are constant values that only reflection reads, as `field.notes` in a derived body. The command line keeps its descriptions, short spellings and defaults in them. The written form is the one agents most expect, decided with the benchmark harness in `docs/bench/`, and the obvious candidate is the attribute form of Rust's `clap` derive, which is how most agents have seen command lines declared.
- **Refusals.** A derived body can refuse a type with a message, at compile time, while it is unrolled for that type. The message points at the declaration it refuses, so a library reports a mistake in a type the way the compiler reports its own errors, which keeps requirement 2.
- **Declarations.** A `fold` can walk the program's tests as it walks a type's fields. The test harness of `testing.md` gets its tests from a list of function values (Function values in `language.md`) and does not wait for this, but this could later give `std/testing` the same list, and it is the general form for finding declarations, such as functions by their notes. Each step has the test's name, subject, place and claim text as `bytes`, its `stops` message as a `maybe[bytes]`, and `run`, the test as a function value that gives its outcome. The program's tests are those of its own directory, in source order, which keeps requirement 7. The body is checked once against those types, as a derived body is checked against its trait, which keeps requirement 2, and it is unrolled when the program is compiled, one step per test, which keeps requirement 6. Tests are the first kind it covers because they are the declarations a library already finds, through `program_tests()`. Functions with notes, such as the handlers of a command line, are the next kind it can cover, in the same form. The written form follows `fold field in self`, and like notes it is fixed with the benchmark harness.

## Command lines with them

A tool declares its command line as an ordinary union with a case per subcommand, and puts the spellings and descriptions on it as notes. `std` declares the `command_line` trait, whose derived parser finds the subcommand with `case_named`, builds the case with `build`, and reads each field from the arguments by the notes on it. Help and errors come from the same notes, and a declaration the notes make invalid, such as two items with one spelling, is refused at compile time by the derived body. The author of a tool writes only the union.

## Rejected

- **A `command` declaration in the compiler.** It would give the compiler a parser, help and errors that only command lines use. Notes and refusals give `std` what it needs to write them instead.

## Evidence

- **Command lines are a use case for reflection.** C++26 adopted static reflection (P2996) in June 2025, and one of its showcase examples is a command-line parser that takes its flags from a struct's member names.
- **Agents.** No study measures LLM accuracy on reflection or metaprogramming directly. Accuracy falls for forms that are rare in training data, which is why the written form of notes is chosen by what agents type and not by taste.

## Order of work

1. Notes and refusals, with cases for each and the written form of notes chosen by the benchmark.
2. The command line of `commands.md`, as `command_line` in `std`.
3. Reflection over declarations, starting with the program's tests, with cases.

## Sources

- Reflection for C++26, P2996: <https://open-std.org/JTC1/SC22/WG21/docs/papers/2025/p2996r11.html>
