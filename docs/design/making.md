# Making values (`K4`)

Status: 27 December 2026, a draft. Nothing here is built. It comes after `O1` (`roadmap.md`), since `O1` rewrites the signatures of `std` anyway and nothing in `O1` waits for it. "Tested" means it was run on 27 December 2026.

## What is wrong today

- **A function that makes a value has no short name.** After a dot, qdx finds a function through the type of the value, as in `command.output()`. A function that makes the first value has nothing before the dot, so its name has to say the type, as `command_of`, `empty_map` and `vec_with_capacity` do.
- **Each of these names is taken in every program** when its type is in the prelude.
- **Changing two settings of a record takes a block.** `let mut updated = ...; updated.directory = ...; updated` is written around almost every `command_of` and `image_command`.

## A function of a type

```text
pub fn Command.new(path: string, arguments: &[string]) -> Command { ... }

Command@std/os/exec.new("ls", &["-l"])
Map[string, i64].new()
```

The dot means what it means after a value, which is to look in the type. `@` goes on naming a directory.

- **Only for functions that make the type, or that a trait asks of a type.** A function that starts from a value takes it as `self`, as today. So there is one place for each function.
- **It lives in the directory of its type,** beside the other functions, and `pub` and `const` mean what they mean for those.
- **In a trait** it is a function without `self`, so `T.decode(input, at)` says what `decode[T](input, at)` says now.
- **The prelude lists the type alone.** `Map` brings `Map.new`, and `empty_map` is no longer a name in every program.
- **A program's own type comes first.** This is so for types today, where a `Map` of the program is used and the one of `std` is reached with its address. **Tested.** When the program's own `Map` has no `new`, `Map.new()` is an error and never falls back to the one in `std`.

| Today | With it |
| --- | --- |
| `command_of("ls", &[])` | `Command.new("ls", &[])` |
| `image_of(code)`, `image_at(path)` | `Image.of(code)`, `Image.at(path)` |
| `empty_vec()`, `vec_with_capacity(10)` | `Vec.new()`, `Vec.with_capacity(10)` |
| `empty_map[string, i64]()` | `Map[string, i64].new()` |
| `decode[T](input, at)` | `T.decode(input, at)` |

## Functions that change one setting

A type with many settings, most of which keep their default, gets one function for each setting people change. It takes the value and gives it back changed, so calls follow each other.

```text
image_command(program, &["run"]).in_directory(".").with_stdout(File(path: "out.txt"))
```

`in_directory` was written as an ordinary function and works. **Tested.**

- **There is no second type.** Rust often has a builder beside the type and a last call that makes the value. Here the record is its own builder, and its fields stay public.
- **Not for every type.** `Point(x: 1, y: 2)` is short already, and the compiler names a field that is missing. `Point.new().with_x(1)` would compile without `y`.
- **The name is not that of the field,** since a function and a field of one type cannot share a name.

`Command` is the one type of `std` known to need them.

| Setting | Function |
| --- | --- |
| `directory` | `in_directory(path)` |
| `stdin`, `stdout`, `stderr` | `with_stdin(from)`, `with_stdout(to)`, `with_stderr(to)` |
| `env`, `env_remove` | `with_env(name, value)`, `without_env(name)` |
| `env_mode` | `with_own_env()` |
| `timeout_ms` | `with_timeout(ms)` |

## Open questions

- **Types the compiler knows,** such as `Vec`, `i64` and `string`, are declared in no directory. Functions after a value of one are found already, and `i64.parse("12")` should be found the same way.
- **Types without a name,** such as tuples and `&[T]`, are left out for now.
- **Two spellings of a trait function.** Whether `decode[T](...)` goes away once `T.decode(...)` works.
- **Which names of `std` change,** all at once or as each file is rewritten for `O1`.
- **The block `let mut updated = ...; updated`** is written 571 times in `compiler/`, `std/`, `tasks/`, `fuzz/` and `bench/`, mostly for records that need no such functions. That is a question for the language and not for this design.
