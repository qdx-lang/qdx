---
title: Input, output and processes
weight: 5
---

## Input and output

Standard output is in `std/output.qdx`, in the root of `std`, and stopping a program in `core/panic/`. Both are written bare. `status_failure` is the exit status 1 that `panic` ends with. `io: ()` in `core/capability/` is the capability every function that reaches the OS needs, from `raw_kernel_call` up to `print`. `main` is given it and a test is not.

| Function | Result | Meaning |
| --- | --- | --- |
| `print(template text: string, ..values)` | `i64` | Writes `text` with the values in its [holes]({{< relref "/library/io#templates" >}}), and a line end, to standard output. Returns 0. |
| `print_part(template text: string, ..values)` | `i64` | As `print`, with no line end. |
| `print_error(template text: string, ..values)` | `i64` | As `print`, to standard error. |
| `print_error_part(template text: string, ..values)` | `i64` | As `print_error`, with no line end. |
| `print_bytes(data: bytes)` | `i64` | Writes `data` to standard output as it is, for output that is not text. |
| `format(template text: string, ..values)` | `string` | The text `print_part` would write, as a value. In `core/fmt/`. |
| `put(value: u8)` | `u8` | Writes one byte to standard output. Returns `value`. |
| `panic(template text: string, ..values)` | `never` | Writes `text` with its values and a line end to standard error, then ends the program with status 1. |

### Templates

A template is text with a hole for each value. `{}` takes the next value after the template, and `{name}` the variable or constant of that name where the call is. A hole writes its value as a reader wants it, so text goes in as it is. `{:?}` and `{name:?}` write it with `show`, as it would be written in source. `{{` and `}}` write a brace.

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 {
  let name = "mira";
  print("{name} is {} years old", 31);
  print("{name:?} is at {}", point(x: 1, y: 2));
  print("{{\"done\": {}}}", true);
  print("bye")
}
```

```output
mira is 31 years old
"mira" is at point(x: 1, y: 2)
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

Every type with `shown` can fill a hole. A type chooses what `{}` writes with an `impl` of [`displayed`]({{< relref "/library/traits#showing" >}}). A function of a program's own takes a template with a [`template` parameter]({{< relref "/language/functions#parameters-known-when-compiling" >}}), and fills it with `values.fill(text, "")`, as `format` does:

```qdx
fn warn[T: formatted](template text: string, ..values: T) -> i64 using (io) {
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

Files, directories and paths are in `std/io/io.qdx` and take the address `@std/io`. For `mode`, use `mode_plain@std/io` for an ordinary file and `mode_executable@std/io` for a program. Functions that fail return a `result` with `io_error@std/io`:

```text
pub union io_error {
  not_found(path: string), permission_denied(path: string), already_exists(path: string),
  not_a_directory(path: string), is_a_directory(path: string), no_space(path: string),
  not_text(path: string, at: i64), name_not_text(name: bytes),
  other(path: string, code: i64)
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `read_text@std/io(path: string)` | `result[string, io_error@std/io]` | The whole content of a file that holds text. Anything but valid UTF-8 gives `not_text` with the first wrong position. |
| `read_file@std/io(path: string)` | `result[bytes, io_error@std/io]` | The whole content of a file. |
| `read_stdin@std/io()` | `result[bytes, io_error@std/io]` | All bytes from standard input until end of input. |
| `read_stdin_line@std/io()` | `result[option[string], io_error@std/io]` | The next line from standard input without its trailing `\n`, or `none()` at end of input. A line that is not valid UTF-8 gives `not_text`. |
| `write_text@std/io(path: string, content: string, mode: i64)` | `result[(), io_error@std/io]` | As `write_file`, with text. |
| `write_file@std/io(path: string, content: bytes, mode: i64)` | `result[(), io_error@std/io]` | Replaces the file at `path` with `content`, with the given permissions. A device or a pipe at `path`, such as `/dev/null`, is written in place and kept. A directory gives `is_a_directory`. |
| `make_directory@std/io(path: string)` | `result[(), io_error@std/io]` | Creates a directory, giving `already_exists` if it exists. |
| `make_directories@std/io(path: string)` | `result[(), io_error@std/io]` | Creates a directory and every directory above it that is missing. Directories that already exist are left as they are, so making the same path twice succeeds. |
| `remove_tree@std/io(path: string)` | `result[(), io_error@std/io]` | Removes a file, or a directory with everything inside it, whatever the names there are. A path that does not exist is already removed, so it succeeds. |
| `file_names@std/io(directory: string)` | `result[list[string], io_error@std/io]` | The names in a directory, sorted, without `.` and `..`. A name that is not valid UTF-8 gives `name_not_text` with its bytes, so none is skipped. `names_in@std/sys/fs` reaches such names. |
| `name.name_as_text@std/io()` | `result[string, io_error@std/io]` | The `bytes` of a name the OS gave, as a `string`, or `name_not_text` with those bytes. |
| `stat_file@std/io(path: string)` | `result[file_stat@std/io, io_error@std/io]` | The size and modification time (`size`, `mtime_sec`, `mtime_nsec`) of a file or directory. |
| `rename_file@std/io(from: string, to: string)` | `result[(), io_error@std/io]` | Atomically renames `from` to `to`, replacing `to` if it exists. |
| `io_error_from@std/io(path: string, failure: os_failure@std/sys/fs)` | `io_error@std/io` | Names `path` in the `io_error` case that matches an OS failure. |
| `r.or_io_error@std/io(path: string)` | `result[T, io_error@std/io]` | Keeps the value of a `result[T, os_failure@std/sys/fs]`, or names `path` in the `io_error` for its failure. |
| `is_file@std/io(path: string)` | `bool` | Whether `path` can be opened for reading and is not a directory. |
| `is_directory@std/io(path: string)` | `bool` | Whether `path` can be opened as a directory. |
| `path.directory_part@std/io()` | `string` | The part of `path` up to and including its last `/`. Empty if it has none. |
| `path.after_last_slash@std/io(index: i64)` | `i64` | The position after the last `/` before `index`. 0 if there is none. |

```qdx
fn shown(holds: bool) -> string { if holds { "true" } else { "false" } }

fn main() -> i64 {
  let path = "build/tests/library_page_note.txt";
  write_text@std/io(path, "kept\n", mode_plain@std/io).unwrap();
  print_part("{}", read_text@std/io(path).unwrap());
  put('!');
  print_bytes("\n");
  print("is_file: {}", shown(is_file@std/io(path)));
  print("is_directory: {}", shown(is_directory@std/io(path.directory_part@std/io())));
  print("directory_part: {}", path.directory_part@std/io());
  print("after_last_slash: {}", path.slice(path.after_last_slash@std/io(path.len()), path.len()))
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

The arguments a program was started with are in `std/arguments.qdx`, in the root of `std`, and written bare. Both functions use the capability `arguments: ()` from `core/capability/`, which `main` is given and a test is not. On Windows they split the command line the way the Microsoft C runtime does.

| Function | Result | Meaning |
| --- | --- | --- |
| `arg_count()` | `i64` | The number of command-line arguments, counting the program's own name. |
| `arg(index: i64)` | `string` | The argument at `index`. `arg(0)` is the program's name. Stops the program with `arg: index is outside the arguments` if `index` is outside them. |

The rest is in `std/process/`. Every name here takes the address `@std/process`. A `command` describes a program or in-memory `image` to run, its arguments, optional working `directory`, `stdin`/`stdout`/`stderr` (`stdio`: `inherit()`, `null()`, `file(path)`, `piped()`, `merge_with_stdout()`), environment (`env_mode`: `inherit_env()` or `clear_env()`, `env: list[env_var]`, `env_remove: list[bytes]`) and optional `timeout_ms`.

| Function | Result | Meaning |
| --- | --- | --- |
| `command_of@std/process(path: string, arguments: list[string])` | `command@std/process` | A `command` targeting the executable at `path`, inheriting streams and environment. Update fields with `with { ... }`. |
| `image_command@std/process(program: image@std/process, arguments: list[string])` | `command@std/process` | A `command` targeting the in-memory or loaded `image`, with an empty environment by default. |
| `cmd.spawn()` | `result[child@std/process, io_error@std/io]` | Starts `cmd` without waiting and returns a `child` handle (with `.handle`, `.stdin`, `.stdout`, `.stderr`). |
| `cmd.run()` | `result[wait_outcome@std/process, io_error@std/io]` | Starts `cmd` and waits for it, watching for interrupts and any `timeout_ms` (`completed(status)`, `timed_out()` or `interrupted()`). |
| `cmd.output()` | `result[command_output@std/process, io_error@std/io]` | Runs `cmd` with piped `stdout` and `stderr`, reading both concurrently without deadlocking, and returns `command_output(status, stdout, stderr)`. |
| `cmd.output_with_input(data: bytes)` | `result[command_output@std/process, io_error@std/io]` | Runs `cmd` with piped `stdin`, `stdout` and `stderr`, feeding `data` while draining both outputs concurrently without deadlocking. |
| `cmd.combined_output()` | `result[command_output@std/process, io_error@std/io]` | Runs `cmd` with `stderr` merged into `stdout`, returning all combined output in `stdout` and `""` in `stderr`. |
| `cmd.measure()` | `result[program_usage@std/process, io_error@std/io]` | Runs `cmd` and returns its exit status, CPU times, peak memory and fault counts. |
| `child.id()` | `i64` | The child process id. |
| `child.wait()` | `result[exit_status@std/process, io_error@std/io]` | Waits for `child` to finish and returns `exited(code)` or `signaled(signal)`. |
| `child.wait_watched()` | `result[wait_outcome@std/process, io_error@std/io]` | Waits for `child` while honoring its `timeout_ms` and interrupt signals. |
| `child.try_wait()` | `result[option[exit_status@std/process], io_error@std/io]` | Checks without blocking whether `child` has finished. |
| `wait_any@std/process(children: list[child@std/process])` | `result[(i64, exit_status@std/process), io_error@std/io]` | Blocks until any child in `children` finishes and returns its list index and `exit_status`. |
| `child.kill()` | `result[(), io_error@std/io]` | Force-kills `child` (`SIGKILL` on Linux, `NtTerminateProcess` on Windows). |
| `child.terminate()` | `result[(), io_error@std/io]` | Requests graceful termination of `child` (`SIGTERM` on Linux, `NtTerminateProcess` on Windows). |
| `child.wait_usage()` | `result[program_usage@std/process, io_error@std/io]` | Waits for `child` and returns its resource usage. |
| `status.code()` | `i64` | The exit code, or `128 + signal` when ended by a signal. |
| `status.is_success()` | `bool` | `true` only when `status` is `exited(code: 0)`. |
| `reader.read(max_bytes: i64)` | `result[bytes, io_error@std/io]` | Reads up to `max_bytes` from a `pipe_reader` (empty on EOF). |
| `reader.read_all()` | `result[bytes, io_error@std/io]` | Reads until EOF and closes the `pipe_reader`. |
| `reader.close()` / `writer.close()` | `result[(), io_error@std/io]` | Closes a `pipe_reader` or `pipe_writer`. |
| `writer.write(data: bytes)` | `result[(), io_error@std/io]` | Writes all of `data` to a `pipe_writer`. |
| `image_of@std/process(code: bytes)` | `result[image@std/process, io_error@std/io]` | An image of the executable in `code`. On Linux it is held in memory, with no file written to disk. |
| `image_at@std/process(path: string)` | `result[image@std/process, io_error@std/io]` | An image of the executable at `path`. |
| `own_image@std/process()` | `result[image@std/process, io_error@std/io]` | An image of this program's own executable. |
| `img.close()` | `result[(), io_error@std/io]` | Releases an `image` once nothing will run it again. |
| `img.exec(arguments: list[string])` | `io_error@std/io` | Replaces this program with `img`, returning only if that fails. |
| `own_path@std/process()` | `result[string, io_error@std/io]` | The path of this program's own executable. |
| `own_id@std/process()` | `i64` | This program's process id. |
| `current_directory@std/process()` | `result[string, io_error@std/io]` | This program's current working directory. |
| `set_current_directory@std/process(path: string)` | `result[(), io_error@std/io]` | Changes this program's current working directory to `path`. |
| `exit@std/process(code: i64)` | `never` | Exits this program immediately with `code`. |
| `environment_variable@std/process(name: string)` | `option[string]` | The value of the environment variable `name`, or `none()`. |
| `environment_variables@std/process()` | `list[env_var@std/process]` | Every environment variable this program was started with. |
| `available_cpus@std/process()` | `i64` | The number of CPU cores available to this process. |
| `pin_to_cpu@std/process(core: i64)` | `result[(), io_error@std/io]` | Pins this process to `core`. |

```text
union stdio { inherit(), null(), file(path: string), piped(), merge_with_stdout() }
union env_mode { inherit_env(), clear_env() }
record env_var { name: string, value: string }
union exit_status { exited(code: i64), signaled(signal: i64) }
union wait_outcome { completed(status: exit_status), timed_out(), interrupted() }
record command_output { status: exit_status, stdout: bytes, stderr: bytes }
```

This program runs itself once more with an argument, and the second run stops with status 7.

```qdx
fn main() -> i64 {
  if arg_count() > 1 { halt(7) } else { command_of@std/process(arg(0), ["again"]).spawn().unwrap().wait().unwrap().code() }
}
```

```status
7
```

## Command lines

In `std/cli/cli.qdx`. Declares the `command_line` trait (over `cli_field`, `cli_option_value` and `cli_scalar`) to derive argument parsing, `--help` output, three-line error messages with exit status 2, and compile-time declaration checks from an ordinary union (one case per subcommand) or record (single command). Fields and cases are configured with [notes]({{< relref "/language/generics#notes-and-refusals" >}}): `#[about = "..."]`, `#[help = "..."]`, `#[positional]`, `#[at_least_one]`, `#[after_dash]`, `#[short = "o"]`, `#[long = "..."]`, `#[default = ...]` and `#[value = "name"]` (which overrides the option's placeholder in usage and help text, such as `--save <name>`, instead of using the field name).

```text
pub union cli_outcome { cli_help(text: string), cli_error(text: string) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `parsed_command@std/cli[T](program_name: string)` | `T` | Parses `arg(1)` onward into `T`. Prints `--help` and exits with 0, or prints an error and exits with 2. |
| `command_parsed@std/cli[T](program_name: string, arguments: list[string])` | `result[T, cli_outcome@std/cli]` | Pure parser for tests and tools. Returns the parsed command or `cli_help` / `cli_error`. |
| `help_text@std/cli[T](program_name: string)` | `string` | The compact `--help` overview for `T` (or the full help of a single-command record). |
| `help_all_text@std/cli[T](program_name: string)` | `string` | The full `--help-all` reference listing every subcommand and option of `T`. |
| `name.cli_spelling@std/cli()` | `string` | Converts underscores in `name` to hyphens. |
| `usage_line@std/cli[T](program_name: string, command: string)` | `string` | The `usage:` line of the command named `command`, or of the one command a record declares. |
| `refused_command_line@std/cli[T](program_name: string, command: string, problem: string, fix: string)` | `never` | Writes `error: ` and `problem`, then `fix`, then the command's usage line to standard error, and exits with 2, for a mistake found after parsing. |

`status_bad_command_line@std/cli` is 2, the status `parsed_command` exits with on a bad command line, for a program that finds a mistake in a value after parsing.
