---
title: System layers
weight: 11
---

What the library uses to talk to the operating system and to memory. Most programs need only [Input, output and processes]({{< relref "/reference/library/io" >}}).

## The raw layer

Provided by the compiler. These work on memory addresses and the operating system directly, and nothing checks their arguments. A wrong address or length ends the program without a message, or corrupts it.

The standard library uses them only to talk to the kernel, passing a buffer or a path to a system call and reading what the kernel filled in. Text, lists and everything else are built on the safe built-ins. Use the raw functions only to reach something the kernel offers that the library does not, and keep them behind a function with an ordinary name.

| Function | Result | Meaning |
| --- | --- | --- |
| `raw_alloc(length: i64)` | `bytes` | New bytes of that length, all zero. A zero byte follows the last one, so the address can be given to the kernel as a C string. |
| `raw_addr(b: bytes)` | `pointer` | The address of the first byte of `b`. |
| `raw_peek(at: pointer)` | `i64` | The byte at that address, 0 to 255. |
| `raw_poke(at: pointer, value: i64)` | `i64` | Writes the lowest eight bits of `value` at that address. Returns `value`. |
| `raw_word(at: pointer)` | `i64` | The 64-bit value at that address. |
| `raw_store(at: pointer, value: i64)` | `i64` | Writes `value` as 64 bits at that address. Returns `value`. |
| `raw_copy(from: pointer, to: pointer, count: i64)` | `i64` | Copies `count` bytes from one address to another. Returns 0. |
| `put_data@std/collections/list(at: pointer, data: bytes)` | `pointer` | Copies `data` to the memory at `at`, and gives the place after it. |
| `raw_kernel_call@std/os/syscall/linux(number: i64, a: i64, b: i64, c: i64, d: i64, e: i64, f: i64)` | `i64` | Makes a Linux system call with six arguments and returns the kernel's answer. A negative answer is an error code. Uses `io`. |
| `raw_args@std/os/syscall/linux()` | `pointer` | The address of the argument count the kernel left on the stack. The argument pointers follow it. Uses `io`. |
| `raw_pages(count: i64)` | `pointer` | The address of `count` new pages of zeros outside the heap, or `no_pointer()` when the OS gives no memory. |
| `raw_free_pages(at: pointer, count: i64)` | `i64` | Gives back the `count` pages `raw_pages` gave at `at`. Returns 0. |
| `raw_count(word: i64)` | `i64` | One of the counts `--profile` and `qdx bench` keep, named by a word of `std/runtime` such as `counted_instructions_word`, as it stands when it is read. |
| `raw_offset(at: pointer, by: i64)` | `pointer` | The address `by` bytes after `at`, or before it for a negative `by`. |
| `at.offset(by: i64)` | `pointer` | `raw_offset(at, by)`, written as a method in `std/ptr/`. |
| `raw_store_pointer(at: pointer, value: pointer)` | `pointer` | Writes `value` as 64 bits at `at`, for the structures the kernel reads, such as an argument list. Returns `value`. It is reached only through an `extern qdx` block that names a capability, and `std/ptr/` declares it under `io`. |
| `raw_pointer_word(at: pointer)` | `pointer` | The 64-bit value at `at`, read as a pointer. It is reached only through an `extern qdx` block that names a capability, and `std/ptr/` declares it under `io`. |
| `raw_number_of(at: pointer)` | `i64` | The number of the address, which changes from one run to the next. It is reached only through an `extern qdx` block that names a capability, and `std/ptr/` declares it under `io`. |
| `raw_pointer_at(number: i64)` | `pointer` | The address with that number. It is reached only through an `extern qdx` block that names a capability, and `std/ptr/` declares it under `io`. |
| `no_pointer()` | `pointer` | The pointer that is no address. `raw_pages` gives it when the OS gives no memory, and it ends the lists the kernel reads. |
| `raw_heap_offset(at: pointer)` | `i64` | How far `at` lies past the start of the heap, or -1 when it is not in the heap. The same program gives the same offset on every run. |
| `raw_page_offset(at: pointer)` | `i64` | Where `at` lies within its page, from 0 to the page size less one. It is the same on every run for an address in the program's image, its heap or its pages. |

Two kinds of raw functions work on floats rather than memory. They let a program see or make the infinity and the NaN that a float never holds.

| Function | Result | Meaning |
| --- | --- | --- |
| `a.raw_add(b)`, `a.raw_sub(b)`, `a.raw_mul(b)`, `a.raw_div(b)`, `a.raw_sqrt()` | the type of `a` | `a + b`, `a - b`, `a * b`, `a / b` or the square root of `a`, which is an infinity or a NaN where the operation would stop. For `f32` and `f64` only. |
| `x.raw_f32()` | `f32` | The `f64` `x` rounded to an `f32`, which is an infinity where `f32(x)` would stop. |
| `raw_f32_from_bits(bits: u32)`, `raw_f64_from_bits(bits: u64)` | `f32`, `f64` | The float with those bits. |
| `raw_f32x8_from_bits(bits: u32x8)`, `raw_f64x4_from_bits(bits: u64x4)` | `f32x8`, `f64x4` | The float vector whose lanes have those bits, with no instruction of its own. |
| `raw_f16_from_bits(bits: u16)`, `raw_bf16_from_bits(bits: u16)` | `f16`, `bf16` | The float with those bits. The bits of a signaling NaN, a NaN whose first fraction bit is 0, stop the program as an `f16`. |
| `raw_f128_from_words(high: u64, low: u64)` | `f128` | The `f128` whose upper 64 bits are `high` and lower 64 bits are `low`. `std/math/generic/number` builds every `f128` operation on it. |
| `x.raw_high_word()`, `x.raw_low_word()` | `u64` | The upper or lower 64 bits of the `f128` `x`. |

An infinity or a NaN breaks every rule of floats, so test the bits before anything else reads the value. `x.float_to_bits()` gives them, and the exponent in them is all ones for these values only.

Two more make text without checking it, for code that has already shown it to be valid. Anything else breaks the rule that a `string` is valid UTF-8 and a `char` is a character, on which every later use relies.

| Function | Result | Meaning |
| --- | --- | --- |
| `raw_string(b: bytes)` | `string` | `b` as a `string`. Copies nothing. |
| `raw_char(number: u32)` | `char` | The character with that number. |

A `pointer` is an address whose number pure code cannot read, since the OS places memory somewhere new on every run. Two pointers compare with `==` and `!=`, and nothing orders, adds or hashes one, so a result that depends on where memory lies can only come through `raw_number_of`, or through `raw_store_pointer` and a read of what it wrote, and both need a capability. A pointer shows, and a test reports it, by where it lies in a way that is the same on every run, as `heap+416` for a place in the heap, `page+16` for any other place by its position within its page, or `no_pointer()`. Two pointers into different pages at the same position show the same, so a failing test can print the same text for both sides. In machine code a pointer is one word.

Memory on the heap is given back only by a [region]({{< relref "/reference/language/regions" >}}), and pages from `raw_pages` only by `raw_free_pages`. To see how much of the heap is in use, call `heap_size()`.

This is how the library makes one byte:

```qdx
fn one_byte(self: i64) -> bytes {
  let out = raw_alloc(1);
  raw_poke(raw_addr(out), self);
  out
}

fn main() -> i64 { print("{}", 65.one_byte().to_string().unwrap()) }
```

```output
A
```

## The OS layer

`std/os/sys` holds OS-specific code grouped by area, with every OS's implementation side by side in a [`target os` block]({{< relref "/reference/language/modules#code-for-each-os" >}}). `std/os` and `std/os/exec` are written once on it, so a program uses them and seldom needs this layer itself. Its Windows branches give all of `std/os/sys/fs`, `std/os/sys/process`, the arguments and the clock.

`std/os/sys/arguments` reads the arguments this program was started with, which `arg_count` and `arg` in `std/os` are written on. Every name here takes the address `@std/os/sys/arguments`, and each function that reads the arguments uses `arguments`.

| Function | Result | Meaning |
| --- | --- | --- |
| `argument_count()` | `i64` | The number of arguments, counting the program's own name. |
| `argument(index: i64)` | `bytes` | The argument at `index`, which the caller keeps inside the arguments. |
| `arguments_in_command_line(line: bytes)` | `Vec[bytes]` | The arguments in a Windows command line, split as the Microsoft C runtime splits them. A blank or tab outside quotes ends an argument, a quote starts or ends a quoted part, a run of backslashes is halved only before a quote, and an odd run escapes that quote. The program's name, which comes first, ends at the first blank outside quotes and takes its backslashes as they are. |

On Linux the arguments are read from the stack the kernel left, through `raw_args` declared under `arguments`. On Windows they are split from the command line in the process parameters on each call, through `RtlGetCurrentPeb` and `RtlUnicodeToUTF8N` declared under `arguments`, so reading them never needs `io`.

`std/os/sys/fs` works on files, directories and the standard streams through a `File` handle. Every name here takes the address `@std/os/sys/fs`. A failure is an `OsFailure`, whose cases are `NoEntry()`, `Denied()`, `Exists()`, `NotDirectory()`, `IsDirectory()`, `NoSpace()` and `OtherFailure(code)`, and `io_error_from@std/os` names its path. `EntryInfo` holds an entry's `kind` (`RegularEntry()`, `DirectoryEntry()` or `SpecialEntry()`), `size`, `mtime_sec` and `mtime_nsec`. Each function that reaches the OS uses `io`.

| Function | Result | Meaning |
| --- | --- | --- |
| `open_reading(path: bytes)` | `Result[File, OsFailure]` | Opens a file to read. |
| `open_directory(path: bytes)` | `Result[File, OsFailure]` | Opens a directory to list. |
| `create_new(path: bytes, mode: i64)` | `Result[File, OsFailure]` | Creates a file that must not exist yet, with the permissions `mode`, and opens it to write. Windows has no such permissions, so it ignores `mode`. |
| `open_rewriting(path: &bytes)` | `Result[File, OsFailure]` | Opens an existing file, such as a device, to write over. |
| `f.close_file()` | `Result[(), OsFailure]` | Closes a handle. |
| `f.read_into(to: pointer, length: i64)` | `Result[i64, OsFailure]` | Reads up to `length` bytes to the address `to` and returns how many bytes were read, or 0 at end of file. |
| `f.write_from(from: pointer, length: i64)` | `Result[i64, OsFailure]` | Writes up to `length` bytes from the address `from` and returns how many bytes were written. |
| `f.write_whole(from: pointer, length: i64)` | `Result[(), OsFailure]` | Writes all `length` bytes from the address `from`, as many times as it takes. Written once for every OS on `write_from`. |
| `f.file_size()` | `Result[i64, OsFailure]` | The size of an open file, leaving it to be read from the start. |
| `f.names_in()` | `Result[List[bytes], OsFailure]` | The names in an open directory, without `.` and `..`, in no order. |
| `entry_at(path: &bytes)` | `Result[EntryInfo, OsFailure]` | What is at `path`, following links. |
| `rename(from: &bytes, to: &bytes)` | `Result[(), OsFailure]` | Moves an entry, replacing one at `to`. |
| `remove_file(path: &bytes)` | `Result[(), OsFailure]` | Removes a file. |
| `remove_directory(path: &bytes)` | `Result[(), OsFailure]` | Removes an empty directory. |
| `directory_made(path: &bytes)` | `Result[(), OsFailure]` | Makes a directory. |
| `standard_input()`, `standard_output()`, `standard_error()` | `File` | The program's standard streams. On Windows each reads its handle from the process parameters and uses `io`. |
| `failure_of(kernel_result: i64)` | `OsFailure` | On Linux only: the failure a negative Linux error number stands for. |
| `bytes_until_zero(from: pointer)` | `bytes` | On Linux only: a copy of the bytes at `from` up to the first zero byte, as Linux leaves names and arguments. |
| `failure_of_status(status: u32)` | `OsFailure` | The failure a Windows status stands for. |
| `done_by_windows(status: u32)` | `Result[(), OsFailure]` | Nothing for `status_success@std/os/syscall/windows`, and otherwise the failure the status stands for. |

`std/os/sys/process` starts other programs and waits for them. Every name here takes the address `@std/os/sys/process`. A child that cannot start gives a `SpawnFailure`, which holds the `OsFailure` and the `ChildStep` it happened in, one of `ProgramStep()`, `InputStep()`, `OutputStep()`, `ErrorStep()` and `DirectoryStep()`, and `std/os/exec` names the path of that step. `status_of_signal_base` is 128, and on Linux a child that a signal ended has 128 plus the signal's number as its status. Windows has no signals, and a child's status there is its whole 32-bit exit code, so one that crashed has the status of its exception, such as 3221225477 for an access violation. A `Child` and a `watched` child are records of each OS's own, a process id on Linux and a process handle on Windows. An `Image` is an executable to run, whose fields each OS's branch keeps to itself. On Linux it holds an open file, and on Windows a path and whether `image_of` made the file.

On Windows, `CreateProcessW` starts every program, given its path and a command line that quotes each argument so `arguments_in_command_line@std/os/sys/arguments` splits it back as it was. The parent opens the files for the child's streams and hands them on as inheritable copies, or copies of its own streams where a path is empty. `image_of` writes the executable to a new file in the directory named by `TEMP`, and closing the image removes it. `exec_image` starts the program, waits for it and ends this one with its status, since Windows cannot replace a running program. Windows sends Ctrl+C to every program on the console, so the child ends with this program, and `wait_and_watch` never gives `WatchInterrupted()` there.

| Function | Result | Meaning |
| --- | --- | --- |
| `spawn_program(path: &bytes, arguments: &[bytes], options: &SpawnOptions)` | `Result[SpawnedChild, SpawnFailure]` | Starts a program with the given `SpawnOptions` (directory, `StdioSpec` streams, environment). |
| `spawn_image(program: &Image, arguments: &[bytes], options: &SpawnOptions)` | `Result[SpawnedChild, SpawnFailure]` | Starts an `Image` with the given `SpawnOptions`. |
| `c.wait_exit()` | `Result[ExitStatus, OsFailure@std/os/sys/fs]` | Waits for a child and gives `Exited(code)` or `Signaled(signal)`. |
| `c.try_wait_exit()` | `Result[Option[ExitStatus], OsFailure@std/os/sys/fs]` | Checks without blocking whether a child has exited. |
| `wait_any_exit(children: &[Child])` | `Result[(i64, ExitStatus), OsFailure@std/os/sys/fs]` | Waits until any child in `children` exits and returns its index and status. |
| `wait_any_usage_exit(children: &[Child])` | `Result[(i64, ChildUsage), OsFailure@std/os/sys/fs]` | Waits until any child in `children` exits and returns its index, status, processor time and peak memory. |
| `c.wait_usage()` | `Result[ChildUsage, OsFailure@std/os/sys/fs]` | Waits for a child and gives its status, processor time and minor page faults. |
| `c.wait_and_watch(timeout_ms: Option[i64])` | `Result[WatchEnd, OsFailure@std/os/sys/fs]` | Waits for a child, giving `WatchCompleted(status)`, or killing it and giving `WatchTimedOut()` after the time or `WatchInterrupted()` when this program is interrupted. |
| `c.kill_child()` | `Result[(), OsFailure@std/os/sys/fs]` | Sends `SIGKILL` (or `NtTerminateProcess`) to `c`. |
| `c.terminate_child()` | `Result[(), OsFailure@std/os/sys/fs]` | Sends `SIGTERM` (or `NtTerminateProcess`) to `c`. |
| `read_both_pipes(out: &File, err: &File)` | `Result[(bytes, bytes), OsFailure@std/os/sys/fs]` | Drains both pipes concurrently (via `poll` on Linux) and closes them. |
| `communicate_pipes(in_file: &File, out_file: &File, err_file: &File, input: &bytes)` | `Result[(bytes, bytes), OsFailure@std/os/sys/fs]` | Feeds `input` to `in_file` while draining `out_file` and `err_file` concurrently, closing all three. |
| `image_of(code: &bytes)` | `Result[Image, OsFailure@std/os/sys/fs]` | An image of the executable in `code`, held in memory on Linux and in a new file in `TEMP` on Windows. |
| `image_at(path: &bytes)` | `Result[Image, OsFailure@std/os/sys/fs]` | An image of the executable at `path`. |
| `own_image()` | `Result[Image, OsFailure@std/os/sys/fs]` | An image of this program's own executable. |
| `i.close_image()` | `Result[(), OsFailure@std/os/sys/fs]` | Lets go of an image, closing its file on Linux and removing the file `image_of` made on Windows. |
| `own_path()` | `Result[bytes, OsFailure@std/os/sys/fs]` | The path of this program's own executable. |
| `own_id()` | `i64` | This program's process id. |
| `own_peak_memory()` | `i64` | The most memory this program has used at once so far, in bytes. |
| `current_directory()` | `Result[bytes, OsFailure@std/os/sys/fs]` | This program's current working directory. |
| `set_current_directory(path: &bytes)` | `Result[(), OsFailure@std/os/sys/fs]` | Changes this program's current working directory to `path`. |
| `exit_now(code: i64)` | `never` | Exits this program immediately with `code`. |
| `environment_variable(name: &bytes)` | `Option[bytes]` | The value of an environment variable, read on Linux from the block after the arguments and on Windows through `RtlQueryEnvironmentVariable_U`. |
| `environment_variables()` | `Vec[EnvEntry]` | Every environment variable in this program's environment. |
| `exec_image(program: &Image, arguments: &[bytes])` | `OsFailure@std/os/sys/fs` | Replaces this program with the executable in `program`, returning only when that fails. On Windows it runs the program and ends this one with its status. |
| `available_cpus()` | `i64` | The number of CPU cores available to this process (`sched_getaffinity` on Linux, `GetSystemInfo` on Windows). |
| `pin_to_cpu(cpu: i64)` | `Result[(), OsFailure@std/os/sys/fs]` | Keeps this program on one processor from now on, as `qdx bench --pin-cpu` does. |

`std/os/sys/clock` reads time. Its one function, `monotonic_nanoseconds@std/os/sys/clock()`, gives nanoseconds from a fixed point in the past that never jumps, which suits measuring how long something takes. It uses `io`.

## System calls

In `std/os/syscall/`, the calls every OS has, with what only one OS has in `std/os/syscall/linux` and `std/os/syscall/windows` below. `print` and the files of `std/os/sys/fs` are written on them.

| Function | Result | Meaning |
| --- | --- | --- |
| `read@std/os/syscall(handle: i64, to: pointer, length: i64)` | `i64` | Reads at most `length` bytes into `to`. Gives how many it read, 0 at the end of the stream, or less than 0 when the OS refuses. |
| `write@std/os/syscall(handle: i64, from: pointer, length: i64)` | `i64` | Writes at most `length` bytes from `from`. Gives how many it wrote, or less than 0 when the OS refuses. |
| `standard_input@std/os/syscall()`, `standard_output@std/os/syscall()`, `standard_error@std/os/syscall()` | `i64` | The handles of the three standard streams. |

## The machine

In `std/arch/` (written `@std/arch`) for target architecture sizes and `std/runtime/` (written `@std/runtime`) for the slots of the instruction counters. They hold on every OS qdx targets.

```qdx
fn main() -> i64 { print("{}", word_bits@std/arch) }
```

```output
64
```

- **Sizes:** `word_size`, `bits_per_byte`, `word_bits`, `page_size`, `byte_values` and `cache_line_size`, the bytes the processor's caches move as one line.
- **Counted instructions:** `counted_instructions_word`, `counted_push_pops_word`, `counted_memory_word`, `counted_branches_word`, `counted_calls_word`, `counted_divisions_word` and `counted_repeats_word`, which name the counts of `--profile` and `qdx bench` that the code generator writes and `raw_count` reads.
- **Returned words:** `first_returned_word` and `words_beside_registers`, which name where the code generator puts the words of a result that do not fit in registers, and how many there can be.
- **Allocations:** `alloc_count_word`, `alloc_bytes_word` and `allocation_counter_words`, which name the slots that keep the number of heap allocations and their bytes when `alloc_code_counted` runs, as `--stats` reads them, and how many slots those are.

## Linux

In `std/os/syscall/linux/`, a directory of its own, holding what only Linux has. A program writes each of these names with the address `@std/os/syscall/linux`. It uses only the `io` capability from the prelude and `word_size` from `std/arch`. Its functions, which call Linux, are declared in the `linux` branch of a [`target os` block]({{< relref "/reference/language/modules#code-for-each-os" >}}), so only code in a `linux` branch can call them, and a call from anywhere else is refused on every machine. Its numbers are constants that any code can read. Code meant for every OS uses `std/os` and `std/os/exec` instead.

```qdx
target os {
  linux => {
    fn written(message: string) -> i64 using (io) {
      kernel_call@std/os/syscall/linux(sys_write@std/os/syscall/linux, fd_stdout@std/os/syscall/linux, raw_number_of(raw_addr(message.to_bytes())), message.len())
    }
  },
  windows => {
    fn written(message: string) -> i64 using (io) { print_part("{}", message) }
  }
}

fn main() -> i64 {
  written("written by the kernel\n");
  0
}
```

```output
written by the kernel
```

Each number is a [constant]({{< relref "/reference/language/functions#constants" >}}) holding the value Linux uses on x86-64.

- **A system call with three arguments:** `kernel_call(number, a, b, c)` (uses `io`).
- **The primitives under them:** `raw_kernel_call` and `raw_args`, declared in an `extern qdx` block under `io`. They can only be reached through an `extern qdx` block, so calling them through `@std/os/syscall/linux` requires the `io` capability.
- **System calls:** `sys_read`, `sys_write`, `sys_open`, `sys_close`, `sys_stat`, `sys_lseek`, `sys_mmap`, `sys_munmap`, `sys_mremap`, `sys_dup2`, `sys_pipe2`, `sys_getpid`, `sys_fork`, `sys_execve`, `sys_wait4`, `wait_no_hang`, `sys_getrusage`, `sys_getcwd`, `sys_mkdir`, `sys_rename`, `sys_unlink`, `sys_rmdir`, `sys_chdir`, `sys_readlink`, `sys_sched_getaffinity`, `sys_getdents64`, `sys_exit_group`, `sys_memfd_create`, `sys_execveat`, `sys_kill`, `sys_poll`, `sys_rt_sigprocmask`, `sys_signalfd4`, `sys_pidfd_open`, `sys_sched_setaffinity`, `sys_getcpu`, `sys_clock_gettime`, `sys_ioctl`, `sys_socket`, `sys_flock`, `sys_getuid`, `sys_getgid`, `sys_personality`, `sys_pivot_root`, `sys_prctl`, `sys_mount`, `sys_umount2`, `sys_sethostname`, `sys_setdomainname`, `sys_symlinkat`, `sys_fchmodat`, `sys_unshare`, `sys_utimensat`, `sys_prlimit64`, `sys_statx`, `sys_clone3`, `sys_mount_setattr`, `sys_fsync`, `sys_ftruncate`, `sys_umask`, `sys_setpgid`, `sys_setsid`, `sys_openat`, `sys_mkdirat`, `sys_unlinkat`, `sys_linkat`, `sys_readlinkat`, `sys_renameat2`, `sys_getrandom`, `sys_copy_file_range`, `sys_chroot`, `sys_setns`, `sys_open_tree`, `sys_move_mount`, `sys_seccomp`, `sys_landlock_create_ruleset`, `sys_landlock_add_rule`, `sys_landlock_restrict_self`.
- **Errors:** `error_not_permitted`, `error_no_entry`, `error_interrupted`, `error_again`, `error_access`, `error_busy`, `error_exists`, `error_cross_device`, `error_not_directory`, `error_is_directory`, `error_invalid`, `error_no_space`, `error_read_only_fs`, `error_no_such_call`, `error_not_empty`, positive Linux error numbers (`kernel_call` returns their negation, such as `-error_no_entry@std/os/syscall/linux`), and `older_machine`, the message a program stops with when the machine lacks something it needs.
- **The oldest machine a program runs on:** `processor_level`, which is `x86-64-v3`, and `linux_minimum`, which is `5.14`. `older_machine` is made from both.
- **File descriptors:** `fd_stdin`, `fd_stdout`, `fd_stderr`.
- **Resource use from `wait4` and `getrusage`, and clocks:** `usage_of_self`, `usage_size`, `usage_user_time_offset`, `usage_system_time_offset`, `usage_max_rss_offset`, `usage_minor_faults_offset`, `usage_major_faults_offset`, `usage_swaps_offset`, `usage_inblock_offset`, `usage_oublock_offset`, `usage_msgsnd_offset`, `usage_msgrcv_offset`, `usage_signals_offset`, `usage_voluntary_switches_offset`, `usage_involuntary_switches_offset`, `bytes_per_kibibyte`, `time_value_microseconds_offset`, `microseconds_per_second`, `clock_monotonic` and `nanoseconds_per_second`.
- **File metadata from `stat` and `statx`:** `stat_size`, `stat_mode_offset`, `stat_file_size_offset`, `stat_mtime_sec_offset` and `stat_mtime_nsec_offset`; `statx_size`, `statx_mode_offset`, `statx_file_size_offset`, `statx_mtime_sec_offset`, `statx_mtime_nsec_offset`, `statx_mask_type`, `statx_mask_mode`, `statx_mask_mtime`, `statx_mask_size`, `statx_mask_basic_stats`; and `file_type_mask`, `file_type_regular`, `file_type_directory` and `file_type_symlink`, which tell a regular file, directory and symbolic link apart from a device in the mode.
- **Signals:** `signal_interrupt`, `signal_kill`, `signal_terminate`, `signal_child`, `signal_block`, `signal_unblock`, `poll_readable`, `poll_writable`, `poll_error`, `poll_hangup`.
- **Opening files and `*at` flags:** `open_read_only`, `open_write_only`, `open_create`, `open_exclusive`, `open_truncate`, `open_directory`, `open_no_follow`, `open_path`, `open_close_on_exec`, `at_empty_path`, `at_fdcwd`, `at_symlink_nofollow`, `at_remove_dir`, `at_recursive`, `rename_no_replace`, `rename_exchange`, `utime_now`, `utime_omit`.
- **Seeking:** `seek_from_start`, `seek_from_end`.
- **Mapping memory:** `protect_read`, `protect_write`, `map_private`, `map_anonymous`, `remap_may_move`.
- **Permissions:** `mode_directory`.
- **Directory entries:** `directory_entry_size_offset`, `directory_entry_name_offset`.
- **Paths:** `longest_path`, the most bytes the kernel accepts in a path.
- **Namespaces and `clone3`:** `clone_pidfd`, `clone_new_mount`, `clone_new_cgroup`, `clone_new_uts`, `clone_new_ipc`, `clone_new_user`, `clone_new_pid`, `clone_new_net`, `clone_args_size`, `clone_args_flags_offset`, `clone_args_pidfd_offset`, `clone_args_exit_signal_offset`.
- **Mounts:** `mount_read_only`, `mount_no_suid`, `mount_no_dev`, `mount_no_exec`, `mount_remount`, `mount_bind`, `mount_recursive`, `mount_private`, `mount_shared`, `umount_detach`, `open_tree_clone`, `open_tree_close_on_exec`, `move_mount_from_empty_path`, `move_mount_to_empty_path`, `mount_attr_read_only`, `mount_attr_no_suid`, `mount_attr_no_dev`, `mount_attr_no_exec`, `mount_attr_size`, `mount_attr_set_offset`, `mount_attr_clear_offset`, `mount_attr_propagation_offset`.
- **File locks:** `lock_shared`, `lock_exclusive`, `lock_non_blocking`, `lock_unlock`.
- **Process controls and limits:** `prctl_set_pdeathsig`, `prctl_set_no_new_privs`, `personality_no_randomize`, `rlimit_cpu`, `rlimit_file_size`, `rlimit_core`, `rlimit_open_files`, `rlimit_address_space`, `rlimit_infinity`.
- **Terminals:** `ioctl_get_terminal`, which only a terminal answers, and `terminal_settings_size`, the room its answer needs.
- **Sockets and network interfaces:** `af_inet`, `sock_stream`, `sock_dgram`, `sock_close_on_exec`, `ioctl_get_if_flags`, `ioctl_set_if_flags`, `if_flag_up`, `if_flag_loopback`, `if_flag_running`, `ifreq_size`, `ifreq_flags_offset`.
- **Seccomp:** `seccomp_set_mode_filter`, `seccomp_filter_flag_tsync`, `seccomp_ret_kill_process`, `seccomp_ret_errno`, `seccomp_ret_allow`, `audit_arch_x86_64`, `seccomp_data_size`, `seccomp_data_nr_offset`, `seccomp_data_arch_offset`, `seccomp_data_args_offset`, `sock_fprog_size`, `sock_filter_size`.
- **Landlock:** `landlock_create_ruleset_version`, `landlock_rule_path_beneath`, `landlock_access_fs_execute`, `landlock_access_fs_write_file`, `landlock_access_fs_read_file`, `landlock_access_fs_read_dir`, `landlock_access_fs_remove_dir`, `landlock_access_fs_remove_file`, `landlock_access_fs_make_char`, `landlock_access_fs_make_dir`, `landlock_access_fs_make_reg`, `landlock_access_fs_make_sock`, `landlock_access_fs_make_fifo`, `landlock_access_fs_make_block`, `landlock_access_fs_make_sym`, `landlock_ruleset_attr_size`, `landlock_ruleset_attr_fs_offset`, `landlock_path_beneath_attr_size`, `landlock_path_beneath_access_offset`, `landlock_path_beneath_parent_fd_offset`.

One helper passes this program's environment to a program it starts.

| Function | Result | Meaning |
| --- | --- | --- |
| `environment_addr@std/os/syscall/linux()` | `i64` | The address of this program's environment, to hand on to a program it starts. Uses `io`. |

## Windows

In `std/os/syscall/windows/`, a directory of its own, holding what only Windows has. A program writes each of these names with the address `@std/os/syscall/windows`. Its functions are those of `ntdll.dll`, and `CreateProcessW` of `kernel32.dll`, which starts another program, since a process made through `ntdll.dll` alone is not registered with the Windows subsystem. Each is declared in an [`extern` block for the library]({{< relref "/reference/language/modules#calling-a-system-library" >}}) under `io`, in the `windows` branch of a `target os` block with the functions here that call them, so only code in a `windows` branch can call them, and a call from anywhere else is refused on every machine. Its numbers, `unicode_string_of`, `object_attributes` and `most_text_bytes` only lay out memory or count, so any code can use them and their tests run on every machine. Code meant for every OS uses `std/os` instead.

```qdx
target os {
  linux => {
    fn output_handle() -> i64 { fd_stdout@std/os/syscall/linux }
  },
  windows => {
    fn output_handle() -> i64 using (io) { standard_handle@std/os/syscall/windows(parameters_standard_output_at@std/os/syscall/windows) }
  }
}

fn main() -> i64 { print("{}", output_handle()) }
```

```output
1
```

Each number is a [constant]({{< relref "/reference/language/functions#constants" >}}) holding the value Windows uses on x86-64, and each status is written in hex as Microsoft writes it.

- **Functions of `ntdll.dll`:** `RtlGetCurrentPeb()`, `NtReadFile` and `NtWriteFile` (each taking a handle, three zeros, a status block, a buffer, a `u32` length and two null pointers), `NtWaitForSingleObject(handle, alertable, timeout)`, `NtQueryPerformanceCounter(counter, frequency)`, `NtCreateFile`, `NtClose`, `NtQueryInformationFile`, `NtQueryVolumeInformationFile`, `NtSetInformationFile`, `NtQueryFullAttributesFile`, `NtQueryDirectoryFile`, `RtlDosPathNameToNtPathName_U_WithStatus`, `RtlFreeUnicodeString`, `RtlUTF8ToUnicodeN`, `RtlUnicodeToUTF8N`, `RtlQueryEnvironmentVariable_U`, `RtlGetLastWin32Error`, `NtQueryInformationProcess`, `NtSetInformationProcess`, `NtTerminateProcess` and `NtDuplicateObject`, each with the parameters Microsoft documents. Each status is a `u32`.
- **The functions of `kernel32.dll`:** `CreateProcessW` (whose result is 0 when it fails, after which `RtlGetLastWin32Error` gives the reason as a Win32 error code), `CreatePipe`, `SetHandleInformation`, `GetSystemInfo`, `GetCurrentDirectoryW`, `SetCurrentDirectoryW`, `WaitForMultipleObjects`, `GetEnvironmentStringsW`, `FreeEnvironmentStringsW` and `ExitProcess`.
- **Statuses:** `status_success`, `status_timeout`, which `NtWaitForSingleObject` gives when the time runs out, `status_pending`, `status_end_of_file`, `status_pipe_broken`, `status_no_more_files`, `status_access_denied`, `status_object_name_not_found`, `status_object_name_collision`, `status_object_path_not_found`, `status_disk_full`, `status_file_is_a_directory`, `status_not_a_directory`.
- **Process parameters:** `peb_process_parameters_at`, the place in the PEB that leads to them, `parameters_standard_input_at`, `parameters_standard_output_at` and `parameters_standard_error_at`, the places of the standard handles in them, `parameters_command_line_at`, the place of the command line, and `parameters_image_path_at`, the place of the path of this program's executable.
- **Processes:** `current_process`, the handle that always means this program, `process_basic_information` with `basic_information_size`, `basic_exit_status_at` and `basic_process_id_at`, `process_vm_counters` with `vm_counters_size`, `vm_page_faults_at` and `vm_peak_working_set_at`, `process_times` with `times_size`, `times_kernel_at` and `times_user_at`, and `process_affinity_mask`, the information classes of `NtQueryInformationProcess` and `NtSetInformationProcess` and their layouts.
- **Starting a program:** `startup_information_size`, `startup_flags_at`, `startup_input_at`, `startup_output_at` and `startup_error_at`, the layout of the `STARTUPINFOW` that `CreateProcessW` reads, with `startup_uses_standard_handles` as its flag, `process_information_size`, `information_process_at` and `information_thread_at`, the layout of what it gives back, and `create_unicode_environment`, which says an environment block is UTF-16.
- **Handles:** `object_inherit`, which lets a program started with inherited handles have the handle, and `duplicate_same_access`, which gives a copy the rights of its source.
- **Win32 errors:** `error_file_not_found`, `error_path_not_found`, `error_access_denied`, `error_directory`.
- **Terminals:** `volume_information_device` and `device_information_size`, for asking what kind of device a handle is, and `device_console`, the kind a console is.
- **Reading and writing:** `io_status_block_size` and `io_status_information_at`, where the status block holds the bytes moved, and `longest_transfer`, the most bytes one call moves, since the length is a `u32`.
- **Opening files:** the access rights `access_delete`, `access_synchronize`, `access_list_directory`, `access_generic_read` and `access_generic_write`, `share_all`, which lets other handles read, write and delete, the dispositions `disposition_open`, `disposition_create` and `disposition_overwrite`, and the options `option_directory_file`, `option_synchronous_io` and `option_non_directory_file`.
- **Attributes:** `file_attribute_normal`, `file_attribute_directory`, `file_attribute_device`.
- **Information classes and their layouts:** `information_standard` with `standard_information_size` and `standard_end_of_file_at`, `information_rename` with `rename_information_name_length_at` and `rename_information_name_at`, `information_names` with `names_information_next_at`, `names_information_name_length_at` and `names_information_name_at`, `information_disposition` and `information_position`, and the result of `NtQueryFullAttributesFile` with `network_open_information_size`, `network_open_last_write_at`, `network_open_end_of_file_at` and `network_open_attributes_at`.
- **Names:** `unicode_string_size` and `unicode_string_buffer_at`, `longest_unicode_string_bytes`, the most even number of bytes a `UNICODE_STRING` holds, since its lengths are `u16`, and `object_attributes_size`, `object_attributes_name_at`, `object_attributes_flags_at` and `object_case_insensitive`, which names are matched with, as in every Windows program, though a directory that is case sensitive, as a WSL directory is, still tells names apart by case.
- **Time:** `ticks_per_second`, `ticks_per_millisecond`, `ticks_per_microsecond` and `nanoseconds_per_tick`, since Windows counts file times, processor time and time limits in ticks of 100 ns, and `unix_epoch_ticks`, the ticks from 1601 to 1970.

| Function | Result | Meaning |
| --- | --- | --- |
| `standard_handle(parameter_at: i64)` | `i64` | The handle at `parameter_at` in this program's process parameters, such as its standard output. Uses `io`. |
| `wide_text(text: bytes)` | `bytes` | The UTF-16 form of `text` read as UTF-8, ending in a zero unit, as Windows takes names and paths, and no longer than that. Uses `io`. |
| `unicode_string_of(buffer: pointer, length: i64, most: i64)` | `pointer` | A `UNICODE_STRING` over `buffer`, holding `length` bytes with room for `most`. |
| `environment_variable(name: &bytes)` | `Option[bytes]` | The value of the variable `name` in this program's environment, or `None()` if it has none. Uses `io`. |
| `narrow_text(wide: pointer, wide_bytes: i64)` | `bytes` | The UTF-8 form of the `wide_bytes` bytes of UTF-16 at `wide`. Uses `io`. |
| `most_text_bytes(wide_bytes: i64)` | `i64` | The most bytes of UTF-8 that `wide_bytes` bytes of UTF-16 can become, three for each unit. |
| `nt_path(path: &bytes)` | `Result[pointer, u32]` | The NT path of `path`, resolved from this program's directory, as a `UNICODE_STRING` that `RtlFreeUnicodeString` frees, or the status that refused it. Uses `io`. |
| `object_attributes(name: pointer)` | `pointer` | Object attributes naming `name` case-insensitively, as `NtCreateFile` takes them. |
