---
title: Status
weight: 1
---

What exists and what does not. These pages describe the `main` branch as of 14 December 2026. The language has no version numbers yet and can change on any day, so the git history is the record of what has changed.

If something is not listed under "Works today", assume it does not exist, even if another language has it. The engine is a separate library, [qdx-lang/engine](https://github.com/qdx-lang/engine), with its own status.

## Works today

**The language**

- Functions, `let`, `let mut` (local SSA-lowered mutable bindings), blocks, `if` (with optional `else` defaulting to `()`), and calls in last position, to the function itself or any other, that run in constant stack.
- Parameters whose argument is known when compiling (`const name: T`), with a copy of the function for each value, and a last parameter that takes the rest of the arguments as a tuple (`..name: T`).
- Compiler-threaded ambient values (`[pub] ambient name: T`, `[pub] ambient mut name: T`), `with` / `with mut` scoping and shadowing, automatic whole-program inference for private functions, explicit `using (...)` contracts on `pub fn` and `trait` methods, `extern qdx` blocks declaring OS primitives under capabilities, `extern "<library>"` blocks through which a Windows program calls a system library such as `ntdll.dll`, and the `io` and `arguments` capabilities of the prelude, implicitly provided in `main` and erased to zero runtime instructions.
- Calls with `self`, where a function whose first parameter is `self` is called with a dot, so a chain of calls reads in the order it runs.
- Traits, which name functions a type can have, with an `impl` for each type and constraints such as `T: shown + equality` on a generic function, all resolved when the program is compiled. Traits take type parameters, so one type can have several `impl`s of a trait chosen by their inputs, and every operator on a type the machine does not handle calls a trait in `std/ops`.
- Derived functions and general reflection methods (`fold_fields`, `fold_fields_with`, `map_fields`, `map_fields_with`, `build_case`) over a type's fields, compile-time notes (`#[key = value, flag]`) on types, cases, fields and `main` (`#[name = "...", version = "..."]`), read via `field.notes`, `type_notes[T]()`, `case_notes_at[T](i)` and `value.case_notes()`, and compile-time refusals (`refuse(message)`), which every record and union without its own `impl` then has.
- The types `bool`, `bytes` for raw data and `never`, integers of every common width (`u8` to `u64` and `i8` to `i64`), and the full 8-type 256-bit AVX2 integer SIMD family (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`), with wrapping arithmetic, conversions written `u32(x)`, and number literals typed by how they are used.
- The types `string`, which is always valid UTF-8, and `char`, with literals typed by how they are used and checked when compiling, `\u{...}`, `++`, comparisons, and conversions to `bytes` and `u32`.
- Floating-point types `f16`, `bf16`, `f32`, `f64` and `f128`, with literals, `+`, `-`, `*`, `/`, negation, comparisons and conversions, the same bits on every machine, and no NaN or infinity, because a calculation that would give one stops the program. The 256-bit vectors `f32x8` and `f64x4` follow the same rules in every lane.
- Closed traits, such as `integer`, whose functions are checked once for every listed type.
- Records, field assignment on a `let mut`, an `ambient mut` or a `&mut` parameter (`p.x = v`, `p.a.b = v`), `&mut` parameters, arbitrary-arity tuples (`()`, `(T,)`, `(A, B, ...)`, `t.0`, `let (a, b) = ...`), unions, and `match` with or-patterns (`a() | b() => ...`) that must cover every case.
- Results (`result[T, E]`, with `result[(), E]` for success with nothing to return), `?` with automatic single-case error-union wrapping, and `main` returning `result[i64, E]`.
- `==` and `<` on records, unions and lists, by their contents.
- `test` declarations after a function, checked on every compile, and `qdx test`, which runs each test in its own process and directory, with reports that show the values a failing claim compared.
- Opaque types, which hide their cases and fields from other directories and are compared through a function they name.
- Type parameters on records, unions and functions, with type arguments worked out at each use.
- Lists of any type, with literals and `++`, and dynamic contiguous arrays `vec[T]` with O(1) indexing, `push`, `with_at`, `truncate`, `pop` (`vec_pop[T]`) and `++`.
- Function values, `fn(A) -> B`, and closures (`|a, b| ...`) that capture values, known by the BLAKE3 hash of their code, so equal code and captures are an equal value, and compared, ordered, hashed, shown, encoded, decoded and reported like any other value.
- Bit operators on every integer type, rotations, and hexadecimal literals.
- Modules, where each directory is a module whose names stay private unless marked `pub`, and another directory's name is written with its address, as in `step@engine/physics`. There are no imports, and no two directories may depend on each other.
- `target os` blocks, which declare what differs per operating system with a branch for every OS the compiler builds for.
- Errors reported with file, line and column, reporting multiple independent type and signature errors together.
- A defined runtime error for division by zero.
- Regions, which give back the memory a block used and keep only its value.

**The toolchain**

- A compiler written in qdx that compiles itself and produces Linux x86-64 executables directly (`--target`, `--layout-seed`, `--symbols`), and Windows x86-64 executables (`--target x86_64-windows`) with a program database for `--symbols`.
- Compile-and-run from memory, with arguments (`qdx run`), and workspace output cleanup (`qdx clean`). A Windows program runs under WSL from a file in `build/run/` that is removed when it ends.
- Cached test execution (`qdx test`, `--no-cache`), mutation testing (`--mutants`) and static test/OS-reachability coverage (`--coverage`).
- A profile of every region's memory use, with `--profile-regions`.
- An exact count of the instructions a program runs, with `--count-instructions`.
- Deterministic benchmarking (`qdx bench`) of ordinary programs through `measure@std/test/bench` and `chosen_size@std/test/bench`, exact instruction, instruction-class and heap baselines (`--save`, `--compare`, `--fail-on-regression`), and pinned wall-clock timing (`--time`, `--layout-seeds`, `--pin-cpu`).
- Local libraries copied into `build/libs/` and pinned in `qdx.lock` (`qdx add`, `qdx update`, `qdx verify`), and external commands found on `PATH` as `qdx-<name>`.
- A build program in qdx that rebuilds the compiler, checks it reproduces itself, and runs the tests and every example in these pages.

**The standard library**

- Raw `bytes`, with slicing, joining, comparing, finding a byte, readers for numbers, and hexadecimal text.
- Functions on `string` and `char`, for reading by position and by character, searching, splitting, trimming, replacing, the case of ASCII letters, decimal parsing into any integer or float type (`parse` returning `result[T, parse_error]`), and a checked conversion from bytes. The whole library takes and gives `string` for text.
- Functions for `f16`, `bf16`, `f32` and `f64`, which are showing as the shortest text that reads back, square root, rounding, `mul_add`, `min`, `max` and `abs`, their bits as integers, and operations and conversions that give `none()` where the plain ones stop, with the exponentials and logarithms `exp`, `exp2`, `exp_m1`, `ln`, `log2`, `log10` and `ln_1p`, and with `pow`, `cbrt`, `hypot`, `sin`, `cos`, `tan`, the inverses `asin`, `acos`, `atan` and `atan2`, and the hyperbolic `sinh`, `cosh`, `tanh`, `asinh`, `acosh` and `atanh`. `f128` has the exponentials, logarithms, `pow`, `cbrt` and `hypot`.
- Printing with templates whose holes are checked when compiling (`print`, `print_part`, `print_error`, `print_error_part`, `format`), and `panic`, with named holes, widths, alignment, digits and number bases, where any value that can be shown fills a hole, through the traits `displayed` and `formatted`.
- SHA-256 and BLAKE3.
- Showing, hashing, encoding and test-reporting any value whose types allow it, through the traits `shown`, `hashed`, `encoded`, `decoded` (returning `result[..., decode_error]`) and `reported`, plus the `std/test` runner.
- Lists of any type with [equality]({{< relref "/language/generics#type-parameters" >}}) or [ordering]({{< relref "/language/generics#type-parameters" >}}) (`reverse`, `sort`, `sort_by`, `map`, `filter`, `fold`, `any`, `all`, `first_where`, `contains`), and joining a list of strings or bytes (`join`).
- Optional values (`option[T]` with `map`, `unwrap`, `unwrap_or`, `ok_or`), results (`result[T, E]` with `map`, `map_err`, `unwrap`, `unwrap_or`, `is_ok`, `is_err`), hash maps (`map[K, V]`) and balanced ordered maps (`ordered_map[K, V]` in `std/collections/ordered_map`).
- JSON (`std/encoding/json`), read strictly by RFC 8259 into a program's own records and unions, with errors that name the place in the document, and written on one line or indented.
- Declarative command-line parsing (`std/cli`), deriving argument parsing, `--help`, three-line errors with exit status 2, and compile-time declaration checks from annotated unions and records.
- Files, directories, standard input (`read_stdin`, `read_stdin_line`), command-line arguments, and running other programs, returning `io_error`.

## Not there yet

These are intended, and nothing below works today.

**The language**

- Freeing memory outside regions. A value kept from before a region is never freed, except the state a function calling itself last keeps through a region each round, which replaces the last round's.
- Loops are not planned. Repetition stays a function that calls itself.

**The toolchain**

- Remote libraries fetched over the network with `qdx add`.
- Commands that let the tool itself describe the language, such as its grammar, its built-ins, and why a given program was rejected.
- A debugger.
- Any target other than `x86_64-linux` and `x86_64-windows`. On `x86_64-linux`, qdx supports an x86-64-v3 processor with Linux 5.14 or later, and a program on an older machine stops with a message where it first falls short.
- Part of a Windows program. A program built for `x86_64-windows` prints, reads its standard input and its arguments, reads the clock, works with files and directories, starts other programs and grows its stack as deep as memory allows, but an interrupt ends a program it is watching without `watch_interrupted()`. `qdx test --mutants` and `--coverage` build only for the machine they run on.

**The standard library**

- Mathematical functions such as `sin`, `exp` and `log`.

## Known problems

- A `raw_` function given a wrong address crashes or corrupts the program.
- Joining many small pieces of text one at a time with `++` takes time that grows with the square of the size.
- `fixed_mul` wraps around, without warning, when its second value is larger than about two billion.
- Recovering a lost `bootstrap/qdx` through the `ocaml-seed` tag has never been tried.
- Leaving a region that keeps a value takes scratch memory of twice what the region used, which stays reserved on the heap afterwards.
- An address held as an `i64` is not moved when a region ends. If it points into the region, it is wrong afterwards.
