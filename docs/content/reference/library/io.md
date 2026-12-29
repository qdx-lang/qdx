---
title: Input, output and processes
weight: 6
---

Printing, files, the arguments of a program, other processes and command lines.

## Input and output

Standard output is in `std/fmt/print.qdx`, and stopping a program in `std/runtime/panic/`. Both are written bare. `status_failure` is the exit status 1 that `panic` ends with. `io: ()` in `std/os/sys/` is the capability every function that reaches the OS needs, from `raw_kernel_call` up to `print`. `main` is given it and a test is not.

| Function | Result | Meaning |
| --- | --- | --- |
| `print(template text: string, ..values)` | `i64` | Writes `text` with the values in its [holes]({{< relref "/reference/library/io#templates" >}}), and a line end, to standard output. Returns 0. |
| `print_part(template text: string, ..values)` | `i64` | As `print`, with no line end. |
| `print_error(template text: string, ..values)` | `i64` | As `print`, to standard error. |
| `print_error_part(template text: string, ..values)` | `i64` | As `print_error`, with no line end. |
| `print_bytes(data: bytes)` | `i64` | Writes `data` to standard output as it is, for output that is not text. |
| `format(template text: string, ..values)` | `string` | The text `print_part` would write, as a value. In `std/fmt/`. |
| `put(value: u8)` | `u8` | Writes one byte to standard output. Returns `value`. |
| `panic(template text: string, ..values)` | `never` | Writes `text` with its values and a line end to standard error, then ends the program with status 1. |

### Templates

A template is text with a hole for each value. `{}` takes the next value after the template, and `{name}` the variable or constant of that name where the call is. A hole writes its value as a reader wants it, so text goes in as it is. `{:?}` and `{name:?}` write it with `show`, as it would be written in source. `{{` and `}}` write a brace.

```qdx
#[derive(Show, Display)]
record Point { x: i64, y: i64 }

fn main() -> i64 {
  let name = "mira";
  print("{name} is {} years old", 31);
  print("{name:?} is at {}", Point(x: 1, y: 2));
  print("{{\"done\": {}}}", true);
  print("bye")
}
```

```output
mira is 31 years old
"mira" is at Point(x: 1, y: 2)
{"done": true}
bye
```

Options after a colon say how a value is written, in this order, and each can be left out:

| Option | Meaning |
| --- | --- |
| `<`, `^` or `>` | Puts the value on the left, in the middle or on the right of its width. Without one, numbers go right and everything else left. A byte before it fills the space, as in `{:*^9}`. |
| `+` | Writes a plus in front of a number that is not negative. |
| `#` | Writes `0x`, `0o` or `0b` in front of a number in that base. |
| `0` | Fills a number's width with zeros after its sign and prefix. |
| a number | The least width, in bytes. A longer value is never cut. |
| `.` and a number | The digits after a float's dot. The exact value is rounded, with ties to the even digit. |
| `?` | Writes the value with `show`. |
| `x`, `X`, `o`, `b` | Writes a whole number in base 16, 8 or 2. A negative one gives the bits of its type. |

```qdx
fn main() -> i64 {
  print("[{:>6}] [{:*^6}] [{:6}]", "ab", "ab", 12);
  print("{:.2} {:08.3} {:+}", 3.14159, -1.5, 7);
  print("{:x} {:#06X} {:b}", 255, 255, 5)
}
```

```output
[    ab] [**ab**] [    12]
3.14 -001.500 +7
ff 0x00FF 101
```

The template is known when the program is compiled, so it is written out or a constant, and text that is only known at run time goes in a hole, as in `print("{}", text)`. Only a template written at the call can name variables. The number of holes is checked when the program is compiled, and nothing looks for holes when it runs. A template costs what joining its pieces with `++` would.

```qdx
fn main() -> i64 { print("{} and {}", 1) }
```

```error
this template has 2 holes but the call gives 1 value
```

Every type with [`Display`]({{< relref "/reference/library/traits#showing" >}}) can fill a hole. A record or a union gets it from `#[derive(Show, Display)]`, and then `{}` writes what `show` gives. An `impl` of `Display` chooses another text. A function of a program's own takes a template with a [`template` parameter]({{< relref "/reference/language/functions#parameters-known-when-compiling" >}}), and fills it with `values.fill(text, "")`, as `format` does:

```qdx
fn warn[T](template text: string, ..values: T) -> i64 using (io) {
  print("warning: {}", values.fill(text, ""))
}

fn main() -> i64 {
  let left = 3;
  warn("{left} of {} left", 10)
}
```

```output
warning: 3 of 10 left
```

### Files

Files, directories and paths are in `std/os/file.qdx` and take the address `@std/os`. For `mode`, use `mode_plain@std/os` for an ordinary file and `mode_executable@std/os` for a program. Functions that fail return a `Result` with `IoError@std/os`:

```text
pub union IoError {
  NotFound(path: string), PermissionDenied(path: string), AlreadyExists(path: string),
  NotADirectory(path: string), IsADirectory(path: string), NoSpace(path: string),
  NotText(path: string, at: i64), NameNotText(name: bytes),
  Other(path: string, code: i64)
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `read_text@std/os(path: &string)` | `Result[string, IoError@std/os]` | The whole content of a file that holds text. Anything but valid UTF-8 gives `NotText` with the first wrong position. |
| `read_file@std/os(path: &string)` | `Result[bytes, IoError@std/os]` | The whole content of a file. |
| `read_file_up_to@std/os(path: &string, limit: i64)` | `Result[bytes, IoError@std/os]` | At most `limit` bytes from the start of a file, including special files such as `/proc/meminfo` whose size is reported as 0. |
| `read_text_up_to@std/os(path: &string, limit: i64)` | `Result[string, IoError@std/os]` | As `read_file_up_to`, as text. |
| `read_stdin@std/os()` | `Result[bytes, IoError@std/os]` | All bytes from standard input until end of input. |
| `read_stdin_line@std/os()` | `Result[Option[string], IoError@std/os]` | The next line from standard input without its trailing `\n`, or `None()` at end of input. A line that is not valid UTF-8 gives `NotText`. |
| `stdin_is_terminal@std/os()`, `stdout_is_terminal@std/os()`, `stderr_is_terminal@std/os()` | `bool` | Whether the stream is a terminal and not a file or a pipe, as a program asks before it writes colours. On Windows a terminal is a console. |
| `write_text@std/os(path: &string, content: &string, mode: i64)` | `Result[(), IoError@std/os]` | As `write_file`, with text. |
| `write_file@std/os(path: &string, content: &bytes, mode: i64)` | `Result[(), IoError@std/os]` | Replaces the file at `path` with `content`, with the given permissions. A device or a pipe at `path`, such as `/dev/null`, is written in place and kept. A directory gives `IsADirectory`. |
| `make_directory@std/os(path: &string)` | `Result[(), IoError@std/os]` | Creates a directory, giving `AlreadyExists` if it exists. |
| `make_directories@std/os(path: &string)` | `Result[(), IoError@std/os]` | Creates a directory and every directory above it that is missing. Directories that already exist are left as they are, so making the same path twice succeeds. |
| `remove_tree@std/os(path: &string)` | `Result[(), IoError@std/os]` | Removes a file, or a directory with everything inside it, whatever the names there are. A path that does not exist is already removed, so it succeeds. |
| `file_names@std/os(directory: &string)` | `Result[Vec[string], IoError@std/os]` | The names in a directory, sorted, without `.` and `..`. A name that is not valid UTF-8 gives `NameNotText` with its bytes, so none is skipped. `names_in@std/os/sys/fs` reaches such names. |
| `name.name_as_text@std/os()` | `Result[string, IoError@std/os]` | The `bytes` of a name the OS gave, as a `string`, or `NameNotText` with those bytes. |
| `stat_file@std/os(path: &string)` | `Result[FileStat@std/os, IoError@std/os]` | The size and modification time (`size`, `mtime_sec`, `mtime_nsec`) of a file or directory. |
| `rename_file@std/os(from: &string, to: &string)` | `Result[(), IoError@std/os]` | Atomically renames `from` to `to`, replacing `to` if it exists. |
| `io_error_from@std/os(path: string, failure: &OsFailure@std/os/sys/fs)` | `IoError@std/os` | Names `path` in the `IoError` case that matches an OS failure. |
| `r.or_io_error@std/os(path: &string)` | `Result[T, IoError@std/os]` | Keeps the value of a `Result[T, OsFailure@std/os/sys/fs]`, or names `path` in the `IoError` for its failure. |
| `is_file@std/os(path: &string)` | `bool` | Whether `path` can be opened for reading and is not a directory. |
| `is_directory@std/os(path: &string)` | `bool` | Whether `path` can be opened as a directory. |
| `path.directory_part@std/os()` | `string` | The part of `path` up to and including its last `/`. Empty if it has none. |
| `path.after_last_slash@std/os(index: i64)` | `i64` | The position after the last `/` before `index`. 0 if there is none. |

```qdx
fn shown(holds: bool) -> string { if holds { "true" } else { "false" } }

fn main() -> i64 {
  let path = "build/tests/library_page_note.txt";
  write_text@std/os(&path, "kept\n", mode_plain@std/os).unwrap();
  print_part("{}", read_text@std/os(&path).unwrap());
  put('!');
  print_bytes("\n");
  print("is_file: {}", shown(is_file@std/os(&path)));
  print("is_directory: {}", shown(is_directory@std/os(&path.directory_part@std/os())));
  print("directory_part: {}", path.directory_part@std/os());
  print("after_last_slash: {}", path.slice(path.after_last_slash@std/os(path.len()), path.len()))
}
```

```output
kept
!
is_file: true
is_directory: true
directory_part: build/tests/
after_last_slash: library_page_note.txt
```

```qdx
fn main() -> i64 { panic("the sheet is empty") }
```

```stops
the sheet is empty
```

## Arguments and processes

The arguments a program was started with are in `std/os/arguments.qdx` and written bare, except for `args`, which takes its address because so many programs have a name of their own spelled that way. They use the capability `arguments: ()` from `std/os/sys/`, which `main` is given and a test is not. On Windows they split the command line the way the Microsoft C runtime does.

| Function | Result | Meaning |
| --- | --- | --- |
| `args@std/os()` | `Vec[string]` | Every argument after the program's own name. |
| `arg_count()` | `i64` | The number of command-line arguments, counting the program's own name. |
| `arg(index: i64)` | `string` | The argument at `index`. `arg(0)` is the program's name. Stops the program with `arg: index is outside the arguments` if `index` is outside them. |

The rest is in `std/os/exec/`. Every name here takes the address `@std/os/exec`. A `command` describes a program or in-memory `Image` to run, its arguments, optional working `directory`, `stdin`/`stdout`/`stderr` (`Stdio`: `Inherit()`, `Null()`, `File(path)`, `Piped()`, `MergeWithStdout()`), environment (`EnvMode@std/env`: `InheritEnv()` or `ClearEnv()`, `env: List[EnvVar@std/env]`, `env_remove: List[string]`) and optional `timeout_ms`.

| Function | Result | Meaning |
| --- | --- | --- |
| `command_of@std/os/exec(path: string, arguments: &[string])` | `command@std/os/exec` | A `command` targeting the executable at `path`, inheriting streams and environment. A setting is changed by giving the field of a `let mut` command a new value, as in `command.directory = Some(value: ".")`. |
| `image_command@std/os/exec(program: &Image@std/os/exec, arguments: &[string])` | `command@std/os/exec` | A `command` targeting the in-memory or loaded `Image`, with an empty environment by default. |
| `cmd.spawn()` | `Result[Child@std/os/exec, IoError@std/os]` | Starts `cmd` without waiting and returns a `Child` handle (with `.handle`, `.stdin`, `.stdout`, `.stderr`). |
| `cmd.run()` | `Result[WaitOutcome@std/os/exec, IoError@std/os]` | Starts `cmd` and waits for it, watching for interrupts and any `timeout_ms` (`Completed(status)`, `TimedOut()` or `Interrupted()`). |
| `cmd.output()` | `Result[CommandOutput@std/os/exec, IoError@std/os]` | Runs `cmd` with piped `stdout` and `stderr`, reading both concurrently without deadlocking, and returns `CommandOutput(status, stdout, stderr)`. |
| `cmd.output_with_input(data: &bytes)` | `Result[CommandOutput@std/os/exec, IoError@std/os]` | Runs `cmd` with piped `stdin`, `stdout` and `stderr`, feeding `data` while draining both outputs concurrently without deadlocking. |
| `cmd.combine_output()` | `Result[CommandOutput@std/os/exec, IoError@std/os]` | Runs `cmd` with `stderr` merged into `stdout`, returning all combined output in `stdout` and `""` in `stderr`. |
| `cmd.measure()` | `Result[ProgramUsage@std/os/exec, IoError@std/os]` | Runs `cmd` and returns its exit status, CPU times, peak memory and fault counts. |
| `child.id()` | `i64` | The child process id. |
| `child.wait()` | `Result[ExitStatus@std/os/exec, IoError@std/os]` | Waits for `child` to finish and returns `Exited(code)` or `Signaled(signal)`. |
| `child.wait_and_watch()` | `Result[WaitOutcome@std/os/exec, IoError@std/os]` | Waits for `child` while honoring its `timeout_ms` and interrupt signals. |
| `child.try_wait()` | `Result[Option[ExitStatus@std/os/exec], IoError@std/os]` | Checks without blocking whether `child` has finished. |
| `wait_any@std/os/exec(children: &[Child@std/os/exec])` | `Result[(i64, ExitStatus@std/os/exec), IoError@std/os]` | Blocks until any child in `children` finishes and returns its index and `ExitStatus`. |
| `child.kill()` | `Result[(), IoError@std/os]` | Force-kills `child` (`SIGKILL` on Linux, `NtTerminateProcess` on Windows). |
| `child.terminate()` | `Result[(), IoError@std/os]` | Requests graceful termination of `child` (`SIGTERM` on Linux, `NtTerminateProcess` on Windows). |
| `child.wait_usage()` | `Result[ProgramUsage@std/os/exec, IoError@std/os]` | Waits for `child` and returns its resource usage. |
| `status.code()` | `i64` | The exit code, or `128 + signal` when ended by a signal. |
| `status.is_success()` | `bool` | `true` only when `status` is `Exited(code: 0)`. |
| `reader.read(max_bytes: i64)` | `Result[bytes, IoError@std/os]` | Reads up to `max_bytes` from a `PipeReader` (empty on EOF). |
| `reader.read_all()` | `Result[bytes, IoError@std/os]` | Reads until EOF and closes the `PipeReader`. |
| `reader.close()` / `writer.close()` | `Result[(), IoError@std/os]` | Closes a `PipeReader` or `PipeWriter`. |
| `writer.write(data: &bytes)` | `Result[(), IoError@std/os]` | Writes all of `data` to a `PipeWriter`. |
| `image_of@std/os/exec(code: &bytes)` | `Result[Image@std/os/exec, IoError@std/os]` | An image of the executable in `code`. On Linux it is held in memory, with no file written to disk. |
| `image_at@std/os/exec(path: &string)` | `Result[Image@std/os/exec, IoError@std/os]` | An image of the executable at `path`. |
| `own_image@std/os/exec()` | `Result[Image@std/os/exec, IoError@std/os]` | An image of this program's own executable. |
| `img.close()` | `Result[(), IoError@std/os]` | Releases an `Image` once nothing will run it again. |
| `img.exec(arguments: &[string])` | `IoError@std/os` | Replaces this program with `img`, returning only if that fails. |
| `own_path@std/os()` | `Result[string, IoError@std/os]` | The path of this program's own executable. |
| `own_id@std/os()` | `i64` | This program's process id. |
| `own_peak_memory@std/os()` | `i64` | The most memory this program has used at once so far, in bytes. |
| `current_directory@std/os()` | `Result[string, IoError@std/os]` | This program's current working directory. |
| `set_current_directory@std/os(path: &string)` | `Result[(), IoError@std/os]` | Changes this program's current working directory to `path`. |
| `exit@std/os(code: i64)` | `never` | Exits this program immediately with `code`. |
| `environment_variable@std/os(name: &string)` | `Option[string]` | The value of the environment variable `name`, or `None()`. Stops the program if the value is not UTF-8; `variable@std/env` returns a `Result` instead. |
| `environment_variables@std/os()` | `Vec[EnvVar@std/env]` | Every environment variable this program was started with. Stops the program if a name or value is not UTF-8; `current@std/env` returns a `Result` instead. |
| `available_cpus@std/os()` | `i64` | The number of CPU cores available to this process. |
| `pin_to_cpu@std/os(core: i64)` | `Result[(), IoError@std/os]` | Pins this process to `core`. |

```text
union Stdio { Inherit(), Null(), File(path: string), Piped(), MergeWithStdout() }
union EnvMode@std/env { InheritEnv(), ClearEnv() }
record EnvVar@std/env { name: string, value: string }
union ExitStatus { Exited(code: i64), Signaled(signal: i64) }
union WaitOutcome { Completed(status: ExitStatus), TimedOut(), Interrupted() }
record CommandOutput { status: ExitStatus, stdout: bytes, stderr: bytes }
```

This program runs itself once more with an argument, and the second run stops with status 7.

```qdx
fn main() -> i64 {
  print("{}", if arg_count() > 1 { halt(7) } else { command_of@std/os/exec(arg(0), &["again"]).spawn().unwrap().wait().unwrap().code() })
}
```

```output
7
```

## Command lines

In `std/cli/cli.qdx`. Declares the `CommandLine` trait (over `CliField`, `CliOptionValue` and `CliScalar`) to derive argument parsing, `--help` output, three-line error messages with exit status 2, and compile-time declaration checks from an ordinary union (one case per subcommand) or record (single command). Fields and cases are configured with [notes]({{< relref "/reference/language/generics#notes" >}}): `#[about = "..."]`, `#[help = "..."]`, `#[positional]`, `#[at_least_one]`, `#[after_dash]`, `#[short = "o"]`, `#[default = ...]` and `#[value = "name"]` (which overrides the option's placeholder in usage and help text, such as `--save <name>`, instead of using the field name).

The type of the command line lists the trait, as in `#[derive(CommandLine@std/cli/derive)]`. A union without fields that is a group of flags, as in `measure: Option[Measure]`, lists `CliOptionValue@std/cli/derive`.

A field of type `Vec[string]` or `Vec[i64]` holds any number of words. With `#[positional]` it takes the rest of the positional words, and with `#[after_dash]` a `Vec[string]` takes everything after `--`.

Subcommands, options and the words of a union without fields are named as they are in the source. `#[rename_all = "kebab-case"]` on a type turns `LayoutSeed` and `layout_seed` into `layout-seed`, and `#[rename = "..."]` on a field or a case gives it a name of its own. JSON reads the same two notes, and [names in text]({{< relref "/reference/library/reflection#names-in-text" >}}) lists the styles.

```text
pub union CliOutcome { CliHelp(text: string), CliError(text: string) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `parse_command@std/cli[T](program_name: string)` | `T` | Parses `arg(1)` onward into `T`. Prints `--help` and exits with 0, or prints an error and exits with 2. |
| `try_parse_command@std/cli[T](program_name: string, arguments: &[string])` | `Result[T, CliOutcome@std/cli]` | Pure parser for tests and tools. Returns the parsed command or `CliHelp` / `CliError`. |
| `help_text@std/cli[T](program_name: string)` | `string` | The compact `--help` overview for `T` (or the full help of a single-command record). |
| `help_all_text@std/cli[T](program_name: string)` | `string` | The full `--help-all` reference listing every subcommand and option of `T`. |
| `usage_line@std/cli[T](program_name: string, command: string)` | `string` | The `usage:` line of the command named `command`, or of the one command a record declares. |
| `refuse_command_line@std/cli[T](program_name: string, command: string, problem: string, fix: string)` | `never` | Writes `error: ` and `problem`, then `fix`, then the command's usage line to standard error, and exits with 2, for a mistake found after parsing. |

`status_bad_command_line@std/cli` is 2, the status `parse_command` exits with on a bad command line, for a program that finds a mistake in a value after parsing.
