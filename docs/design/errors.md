# Errors

Status: decided 21 November 2026, not built. The union results in registers it waited for are built, and it comes before `integers.md`.

qdx has no general way for a function to say that it failed and why, and `std` reports a failure in two ways that do not agree. `read_file` stops the program when the file cannot be opened, while `make_directory` gives back the kernel's negative error number as an `int`. `maybe` says that something is missing but not why, and `text_to_int` stops the program on text that is not a number. A program has no way to handle a failure that something outside it causes, such as a missing file or bad input, except by stopping. This design makes such failures values, as Rust, Go, Swift and Zig do, with a `result` type, the `?` operator to pass a failure up, and errors in `std` that say what went wrong.

## Requirements

In order of importance:

1. **The forms agents expect.** An agent that has written Rust writes `result`, `ok`, `err`, `?` and an error union correctly on the first attempt.
2. **Every place that can fail is visible.** A call that can fail says so in its type, and passing a failure on is written at the call, so no failure leaves a function where nothing shows it.
3. **No cost on a correct run.** A call that succeeds allocates nothing it would not allocate without errors, and `?` costs the one test of the case that reading the value needs anyway.
4. **Failures and bugs stay apart.** A failure that the world outside the program can cause is a value the caller handles. A bug, such as an index out of range or a broken invariant, still stops the program, since no caller can handle it.
5. **The compiler knows its primitives only.** `result` and the error types are `core` and `std` code. The compiler turns `?` into calls by name, as it turns `[a, b]` into `cons` and `nil` and `==` into `equals`.

## Meaning

### `result`

`core` declares

```text
union result[T, E] { ok(value: T), err(error: E) }
```

and a function that can fail gives a `result`. A caller reads it with `match`, as any union:

```qdx
fn port_of(text: bytes) -> result[int, parse_error] { text.parse() }

fn main() -> int {
  match port_of("8080") {
    ok(value) => value - 8080,
    err(_) => 1
  }
}
```

A function that succeeds with nothing to give gives `result[unit, E]`, where `unit` is a record with no fields that `core` declares, as Rust's `()` and Kotlin's `Unit` are, so success is `ok(value: unit())`.

`core` also gives `result` and `maybe` the functions agents reach for in Rust.

| Function | Result | Meaning |
| --- | --- | --- |
| `r.unwrap()`, `m.unwrap()` | the value | The value, or a stop that shows the error, for a failure the program states cannot happen. |
| `r.unwrap_or(fallback)`, `m.unwrap_or(fallback)` | the value | The value, or `fallback`. |
| `r.is_ok()`, `r.is_err()` | `bool` | Which case `r` holds. |
| `m.ok_or(error)` | `result` | `ok` with the value of `m`, or `err` with `error` when `m` is missing. |

Rust's `expect(message)` is left out, since `expect` is a built-in that a library function cannot share a name with. `map`, `and_then` and the rest that take a function come with function values, as `functions.md` sets out.

### `?`

`expression?` reads the value of a `result` or `maybe` and passes a failure up. For a `result`, `ok(value)` gives `value` and the expression goes on, and `err(error)` leaves the function at once with `err(error: error)` as its result. For a `maybe`, `found(value)` gives `value` and `missing()` leaves with `missing()`. `?` binds tighter than any operator, like the dot after a value, so `read_file(path)?.len()` reads the file, passes on its failure, and takes the length of its bytes.

```qdx
fn total_size(first: bytes, second: bytes) -> result[int, io_error@std/io] {
  ok(value: read_file@std/io(first)?.len() + read_file@std/io(second)?.len())
}
```

The function holding a `?` must give a `result` or a `maybe` itself, matching what `?` is applied to, and anything else is a compile error that says so. A `?` on a `maybe` inside a function that gives a `result` is an error that points to `ok_or`, as in Rust.

The compiler finds `ok`, `err`, `found` and `missing` by name from the file, as it finds `cons` and `nil` for a list in brackets, so it knows the four names and nothing of the types that declare them.

`?` leaves the function from wherever it stands, inside a call's arguments, an `if`, a `match` arm, a block or a `region`. Inside a `region`, the region ends first and keeps the failure, as it keeps any value it gives. A call whose result a `?` reads is not the last thing the function does, so it is not a tail call.

### Error types

An error type is an ordinary union, one case for each way an operation can fail, with fields that say what happened:

```text
union parse_error { empty(), invalid_digit(at: int), too_large(), too_small() }
```

`shown` derives its text, so `err(error: invalid_digit(at: 2))` shows as `invalid_digit(at: 2)`, and `equatable` lets a test compare an error with the one it expects.

### Passing on a different error type

A function that calls things failing in different ways declares one error union with a case for each kind of failure it passes on, each case holding the inner error as its only field:

```qdx
union config_error { reading(error: io_error@std/io), port(error: parse_error) }

fn configured_port(path: bytes) -> result[int, config_error] {
  ok(value: read_file@std/io(path)?.parse()?)
}
```

When the error a `?` passes on is not the function's error type, and the function's error type is a union with exactly one case whose only field has that error's type, `?` puts the error in that case, so above an `io_error` becomes `reading(error: ...)` and a `parse_error` becomes `port(error: ...)`. With no such case, or more than one, the compiler gives an error that names the type to add a case to, or the cases that clash. This is what Rust programs write with a `From` implementation for each inner error, usually derived with `#[from]`, and qdx states it with the union alone, since a qdx trait cannot take the inner error as a type parameter.

### `main`

`main` may give `result[int, E]` for any `E` with `shown`, as Rust's `main` may give a `Result`, so a program can use `?` all the way up. `ok(status)` ends the program with that status, and `err(error)` writes `error: ` and the error's shown text to standard error and ends it with status 1, as `panic` does. `main` that gives `int` stays as it is.

### What still stops the program

A bug stops the program with its place, as today, because no caller could do anything better with it. That covers an index outside `bytes` or a list, division by zero, a negative shift count, running out of memory, an `expect` that does not hold, and `panic`. `unwrap` on an `err` or a `missing` is a `panic`, since a program that calls it states that the failure cannot happen.

## `std` and `core`

### `std/io`

`std/io` declares

```text
union io_error {
  not_found(path: bytes), permission_denied(path: bytes), already_exists(path: bytes),
  not_a_directory(path: bytes), is_a_directory(path: bytes), no_space(path: bytes), other(path: bytes, code: int)
}
```

made from the kernel's error number, as Rust's `io::ErrorKind` is, keeping the number in `other` for anything else. `read_file`, `write_file`, `make_directory` and `file_names` give a `result` with it, where today they stop the program or give the kernel's number.

### `std/process`

`run_program`, `run_program_measured` and `run_image` give `result[..., io_error]`. A failure the parent sees, such as no process to start, is an `err` at once. A program that cannot be run, such as a missing path, fails inside the child, after `fork`, where today the child stops itself. The child writes the kernel's error number into a pipe that the kernel closes when `execve` succeeds, and the parent reads it, as `posix_spawn` and Rust's `Command` do, so the caller gets `err(error: not_found(path: ...))` instead of a child that stopped with a message.

### `core`

`text_to_int` becomes `text.parse()`, giving `result[int, parse_error]`, and `integers.md` makes `parse` generic over every integer type and writes `int` as `i64`, as it does across the tree. `decode` in `core/encoded.qdx`, which stops on input that ends early, gives a `result` with its own error union.

## Cost

A `result` is a union, and a union value today is the address of a block made on the heap, so every `ok(value: ...)` would allocate on a run with nothing wrong. Union results in registers, built before this design under Unions returned as fields in `docs/content/internals.md`, remove that. A function whose every result is a union case made there gives the case number in `rax` and the case's fields in the next registers, as records returned as fields do, and a `match` or a `?` on the result tests the case number in a register with no load. A correct run then pays one compare and one branch for each `?`, which the code that reads the value needs anyway, and nothing for a `result` it returns. Requirement 3 holds only with that step, and holds for a `result` a caller matches on or passes up with `?`, while one that a caller keeps whole, in a list for instance, is made there as before.

## Code

`?` is lowered in the IR, not in the code generator. The steps after the `?` become the arm for `ok` or `found`, and the arm for `err` or `missing` gives the function's result, through every `if`, `match`, block and `region` between the `?` and the function body. Lowering already puts every value the source nests into its own `let` in the order the source evaluates it, so a `?` inside a call's arguments is at a `let` of its own, and the steps after that `let` are what it guards. A `?` inside a `region` gives the failure as the region's value and passes it on from where the region ends. The wrapping of one error in another is a case made in the arm for `err`, decided when the program is checked.

`main` that gives a `result` is called by a small function the compiler writes, which reads the case of the result, gives the status of an `ok`, and for an `err` writes the error's `show` and stops with 1, finding `show` by name as it finds `ok` and `err`.

This is the most machinery the design adds to the compiler. It takes the rest of a function as the guarded part, through nested `if`s, `match` arms and regions, where Rust's `?` is a `return` into a function body that already has one. qdx has no `return`, and adding one only for `?` would be a second way to leave a function.

## What changes in existing code

- `read_file`, `write_file`, `make_directory`, `file_names`, `run_program`, `run_program_measured` and `run_image` give `result`, and their callers in `tasks/`, `compiler/` and `std` pass the failure on with `?` or handle it.
- `text_to_int` becomes `parse`, and its callers handle `parse_error`.
- `decode` gives a `result`, and the decoders of `encoded` follow.
- The compiler's own reports of a program's mistakes stay as they are, since they stop the compiler with a message on purpose.

## Order of work

Each step is its own set of commits, with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed at the end, and a case for each rule it adds, named after the rule.

1. **`result`, `unit` and the functions on `result` and `maybe`** in `core`.
2. **`?`** for `result` and `maybe`, with the wrapping of one error union in another, and `main` that gives a `result`.
3. **`parse_error` and `parse`**, replacing `text_to_int`, and `decode` with its error.
4. **`io_error`** and the functions of `std/io` and `std/process`, with the pipe that carries a failed `execve` back, and their callers.
5. **The docs** of the language and the library, after which this file is deleted.

## Rejected

- **Exceptions,** as in Java, Python and C#. Any call could leave a function with nothing at the call to show it, which agents miss, and leaving many frames at once needs either bookkeeping on every call or tables to unwind with, and has to end every region it passes, where a value going up is a value like any other. Requirements 2 and 3 rule them out.
- **Several results with an error beside them,** as in Go. qdx has no tuples, and a caller can ignore the error and use the value, where a `result` has no value to use until its case is read.
- **The kernel's number as the result,** as `make_directory` does today. It mixes the value with the failure and says nothing a reader can see.
- **A conversion trait for errors,** as Rust's `From`. A qdx trait cannot take the inner error as a type parameter, and a union with a case for each inner error states the same thing with no `impl` to write.
- **The compiler knowing `result` and `maybe` as types.** It would know a library's types where finding four names, as for lists and comparisons, keeps it to its primitives.
- **A `return` statement for `?` to use.** A second way to leave a function, where taking the rest of the function as the guarded part needs none.
- **`expect(message)` on `result`.** `expect` is a built-in, so `core` cannot declare it, and `unwrap` covers the same ground.

## Sources

- Rust's `Result`, the `?` operator, `main` returning `Result`, and `From` for errors: <https://doc.rust-lang.org/book/ch09-02-recoverable-errors-with-result.html>
- Rust's `io::ErrorKind`: <https://doc.rust-lang.org/std/io/enum.ErrorKind.html>
- Rust's `IntErrorKind`: <https://doc.rust-lang.org/std/num/enum.IntErrorKind.html>
- Go's errors as values: <https://go.dev/blog/errors-are-values>
- Swift's error handling: <https://docs.swift.org/swift-book/documentation/the-swift-programming-language/errorhandling/>
- Zig's error unions and `try`: <https://ziglang.org/documentation/master/#Errors>
- A pipe closed by a successful `execve`, through `O_CLOEXEC`: <https://man7.org/linux/man-pages/man2/pipe.2.html>, <https://man7.org/linux/man-pages/man2/execve.2.html>
