---
title: Library
weight: 5
---

This page lists every function a program can call without an address, which means the ones the compiler provides, the `pub` names of `core/` and the `pub` names of the standard library in `std/`. Both are ordinary qdx source that the compiler adds to every program. `core` is part of the language, so its names never take an address, and it is searched before `std`.

The directory `std/sys` is a separate part of the library that holds the Linux numbers and the functions that work on raw addresses. Its names always take an address, as in `page_size@std/sys`. See [the system layer](#the-system-layer).

A function whose first parameter is the value it works on is called with a dot, and its row shows it that way: `text.starts_at(part: bytes, at: int)` is called as `"qdx".starts_at("d", 1)`. Every other function is called with its arguments in brackets, as its row shows. See [calls with `self`]({{< relref "language#calls-with-self" >}}).

A built-in's name cannot be declared again, but a library name can, in which case a program's own `sorted` wins in its directory and the library's is written `sorted@std`. What the library's files declare without `pub` is private to it.

## Built in

Provided by the compiler. No file is needed. Positions count from zero. A built-in that "stops the program" writes the file, line and column of the call and the message to standard error, and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `halt(status: int)` | `never` | Ends the program with that exit status. | |
| `expect(holds: bool)` | `int` | Returns 0 if `holds` is true. Otherwise stops the program with `expect: the condition is false`. | |
| `b.len()` | `int` | The number of bytes in `b`. Given a list, the number of its items. | For a list, grows with its length. |
| `heap_size()` | `int` | The number of bytes the program's values take on the heap now. 0 when `main` starts. | |
| `value.byte()` | `bytes` | One byte with the value of the `int` `value`. Stops the program unless `value` is from 0 to 255. | |
| `b.byte_at(index: int)` | `int` | The byte of `b` at `index`. Stops the program if `index` is outside `b`. | |
| `b.slice(start: int, end: int)` | `bytes` | The bytes of `b` from `start` up to, not including, `end`. Stops the program if the range is outside `b`. | Copies the range. |
| `arg_count()` | `int` | The number of command-line arguments, counting the program's own name. | |
| `no_entity()` | `entity` | A handle that matches no entity in any world. See [worlds]({{< relref "engine#worlds" >}}). | |
| `x.rotate_right_32(count: int)` | `int` | The low 32 bits of the `int` `x` rotated right by `count` modulo 32. | One instruction. |
| `x.rotate_left_32(count: int)` | `int` | The low 32 bits of the `int` `x` rotated left by `count` modulo 32. | One instruction. |
| `x.rotate_right_64(count: int)` | `int` | All 64 bits of the `int` `x` rotated right by `count` modulo 64. | One instruction. |
| `x.rotate_left_64(count: int)` | `int` | All 64 bits of the `int` `x` rotated left by `count` modulo 64. | One instruction. |
| `x.compare_with(y: int)` | `int` | -1, 0 or 1 as the `int` `x` is less than, equal to or greater than `y`. The `order` of `int` is written with it. | One comparison. |
| `b.compare_with(other: bytes)` | `int` | -1, 0 or 1 as the bytes `b` sort before, equal or after `other`, byte by byte and then by length. The `order` of `bytes` is written with it. | Grows with the common length. |
| `arg(index: int)` | `bytes` | The argument at `index`. `arg(0)` is the program's name. Stops the program if `index` is outside the arguments. | Copies the argument. |
| `embed(path: bytes)` | `bytes` | The contents of the file at `path`, read when the program is compiled. Only in a [constant]({{< relref "language#constants" >}}). | |

```qdx
fn main() -> int { "abc".byte_at(3) }
```

```stops
1:26: error: byte_at: index is outside the bytes
```

## Bytes

In `std/bytes.qdx`, built on the built-ins `byte`, `byte_at` and `slice` and the operators `++`, `==` and `<`. Positions count from zero. A function that "stops the program" writes a message to standard error and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `text.starts_at(part: bytes, at: int)` | `bool` | Whether `part` appears in `text` at position `at`. | |
| `text.ends_with(ending: bytes)` | `bool` | Whether `text` ends with `ending`. | |
| `text.contains(part: bytes)` | `bool` | Whether `part` appears anywhere in `text`. | Up to length of `text` times length of `part`. |
| `text.index_of_byte(wanted: int, from: int)` | `int` | The first position at or after `from` holding the byte `wanted`. The length of `text` if there is none. | |
| `text.with_byte_replaced(old: int, new: int)` | `bytes` | A copy with every byte `old` changed to `new`. | Copies `text`. |
| `value.int_to_text()` | `bytes` | The `int` `value` in decimal, with `-` in front if negative. | |
| `text.text_to_int()` | `int` | The number written in `text` as decimal digits. Stops the program on any other byte, including `-`. | |
| `little_endian(count: int, value: int)` | `bytes` | The lowest `count` bytes of `value`, lowest first. | |
| `big_endian(count: int, value: int)` | `bytes` | The lowest `count` bytes of `value`, highest first, as network formats and SHA-256 write numbers. | |
| `data.hex_of()` | `bytes` | Two lower-case hexadecimal digits for each byte, as published digests are written. | Twice the length of `data`. |
| `text.quoted()` | `bytes` | `text` as a bytes literal: between double quotes, with `\n`, `\t`, `\\`, `\"`, and `\x` and two lower-case digits for any other byte outside printable ASCII. | |

```qdx
fn shown(holds: bool) -> bytes { if holds { "true" } else { "false" } }

fn main() -> int {
  print("big_endian: " ++ big_endian(2, 258).hex_of() ++ "\n");
  print("quoted: " ++ "a\tb\x01".quoted() ++ "\n");
  print("slice: " ++ "hello".slice(1, 4) ++ "\n");
  print("byte_at: " ++ "A".byte_at(0).int_to_text() ++ "\n");
  print("byte: " ++ 65.byte() ++ "\n");
  print("contains: " ++ shown("hello".contains("ell")) ++ "\n");
  print("ends_with: " ++ shown("game.qdx".ends_with(".qdx")) ++ "\n");
  print("index_of_byte: " ++ "a=b".index_of_byte('=', 0).int_to_text() ++ "\n");
  print("int_to_text: " ++ (-45).int_to_text() ++ "\n");
  print("text_to_int: " ++ ("120".text_to_int() + 3).int_to_text() ++ "\n");
  print("with_byte_replaced: " ++ "a-b-c".with_byte_replaced('-', '+') ++ "\n")
}
```

```output
big_endian: 0102
quoted: "a\tb\x01"
slice: ell
byte_at: 65
byte: A
contains: true
ends_with: true
index_of_byte: 1
int_to_text: -45
text_to_int: 123
with_byte_replaced: a+b+c
```

## Hashing

In `std/sha256.qdx`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `data.sha256()` | `bytes` | The 32-byte SHA-256 digest of the bytes `data`, as FIPS 180-4 defines it. | Proportional to the length of `data`. |

A digest is compared with a published one as hexadecimal text:

```qdx
fn main() -> int {
  print("abc".sha256().hex_of() ++ "\n")
}
```

```output
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
```

In `std/hashed.qdx`, a `digest` takes values one by one and gives the SHA-256 of all of them at the end. The trait `hashed` feeds any value into one, so `value.fingerprint()` is a stable hash of any value whose types have it, the same on every machine and in every build.

```text
pub trait hashed {
  fn hash(self, state: digest) -> digest derived { ... }
}
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_digest()` | `digest` | A digest that has taken nothing yet. | |
| `d.mixed(value: int)` | `digest` | `d` after taking the 8 bytes of `value`, lowest first. | |
| `d.mixed_bytes(data: bytes)` | `digest` | `d` after taking the length of `data` as an `int`, then `data`. | Proportional to the length of `data`. |
| `d.finished()` | `bytes` | The 32-byte SHA-256 of everything `d` took. | |
| `value.fingerprint()` | `bytes` | `value.hash(empty_digest()).finished()`, for any `T: hashed`. | Proportional to the size of `value`. |

`int`, `bool` and `bytes` have `hashed`, and a record or union derives it by taking its case index and then each field in order, so two values hash alike only when they are equal. `entity` has no `impl`, because a handle only means something inside its world.

In `core/hashed.qdx`, the trait `hasher` names what a hash state does, without saying which algorithm it runs. A state type gives an `impl` of it, and code that hashes asks for `H: hasher`.

```text
pub trait hasher {
  fn mixed(self, value: int) -> self
  fn mixed_bytes(self, data: bytes) -> self
}
```

## Showing

In `std/shown.qdx`. The trait `shown` writes any value the way it would be written in source, as `found(value: [1, 2])`. `int`, `bool` and `bytes` have it, a list shows as `[...]`, and a record or union derives it from its fields. A map shows as its entries.

```text
pub trait shown {
  fn show(self) -> bytes derived { ... }
}
```

```qdx
record point { x: int, y: int }

fn main() -> int {
  print([found(value: point(x: 1, y: -2)), missing()].show() ++ " " ++ "tab\t".show() ++ "\n")
}
```

```output
[found(value: point(x: 1, y: -2)), missing()] "tab\t"
```

## Encoding

In `std/encoded.qdx`. The traits `encoded` and `decoded` turn a value into bytes and back. An `int` is 8 bytes, lowest first, a `bool` is one byte, and `bytes` and a list give their length first. A record or union derives both from its case index and fields, and a map is written as its entries, so the bytes are the same on every machine and in every build.

```text
pub trait encoded {
  fn encode(self, out: bytes) -> bytes derived { ... }
}

pub trait decoded {
  fn decode(input: bytes) -> part[self, bytes] derived { ... }
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `value.encoded_value()` | `bytes` | `value.encode("")`, for any `T: encoded`. |
| `data.decoded_value[T]()` | `T` | The value `data` encodes, for any `T: decoded`. Stops the program if `data` ends early, holds a case or bool that does not exist, or has bytes left over. |

```qdx
union move { step(dx: int, dy: int), wait() }

fn main() -> int {
  let moves = [step(dx: 1, dy: -1), wait()];
  if moves.encoded_value().decoded_value[list[move]]() == moves { 0 } else { 1 }
}
```

```status
0
```

## Lists

The type `list[T]`, with its cases `nil` and `cons`, and the record `part[V, S]` that `fold` and `build` carry their state in, are in `core/list.qdx` with the two functions the syntax stands for. List literals and `++` are written as [lists]({{< relref "language#lists" >}}) describes. The rest is in `std/list.qdx`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `items.len()` | `int` | The number of items. | Grows with the length. |
| `items.appended(back: list[T])` | `list[T]` | The items followed by those of `back`, which `items ++ back` stands for. | Copies `items` and shares `back`, so it grows with the length of `items`. |
| `items.reversed()` | `list[T]` | The items in opposite order, for any item type `T`. | |
| `items.sorted()` | `list[T]` | The items ordered by `<`, for any [ordered]({{< relref "language#type-parameters" >}}) item type `T`. | Grows with the square of the length. |
| `items.joined(separator: bytes)` | `bytes` | The items of a `list[bytes]` in one run, with `separator` between each two. With `""` nothing goes between them. | Copies the total length once for each doubling of the item count. |
| `items.has_item(item: T)` | `bool` | Whether some item equals `item`, for any [equatable]({{< relref "language#type-parameters" >}}) item type `T`. | Grows with the length. |
| `text.lines()` | `list[bytes]` | The bytes `text` split at each line end. A line end at the very end adds no empty item. | |

```qdx
fn main() -> int {
  let fruit = ["pear", "apple", "fig"];
  print("joined: " ++ fruit.joined(", ") ++ "\n");
  print("sorted: " ++ fruit.sorted().joined(", ") ++ "\n");
  print("reversed: " ++ fruit.reversed().joined(", ") ++ "\n");
  print("has_item: " ++ bool_text(fruit.has_item("fig")) ++ "\n");
  print("lines: " ++ "one\ntwo\n".lines().joined(" | ") ++ "\n")
}

fn bool_text(holds: bool) -> bytes { if holds { "true" } else { "false" } }
```

```output
joined: pear, apple, fig
sorted: apple, fig, pear
reversed: fig, apple, pear
has_item: true
lines: one | two
```

## Maybe

In `core/maybe.qdx`. A value that may be missing:

```text
union maybe[T] { missing(), found(value: T) }
```

## Cases

In `core/cases.qdx`, written over the [shape functions]({{< relref "language#derived-functions" >}}).

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `case_named[T](name: bytes)` | `maybe[int]` | The number of the case of `T` called `name`, counted from 0, or `missing()` when `T` has none. A type that is not a union has one case, named after the type. | Grows with the number of cases. |

## Maps

In `std/map.qdx`. A map from keys to values, kept in key order as a balanced tree. The key type is [ordered]({{< relref "language#type-parameters" >}}). A map never changes: `with_entry` returns a new map and the old one stays as it was, sharing all but the entries on the path to the changed key.

`map[K, V]` is an [opaque type]({{< relref "language#opaque-types" >}}): no program outside the library can see or build its tree, so every map stays balanced. Two maps are equal when they hold the same entries, whatever order the entries went in, and they are ordered by their entries in key order. Comparing them takes time that grows with the entry count.

```text
pub record map_entry[K, V] { key: K, value: V }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map()` | `map[K, V]` | A map with no entries. Its types come from where it stands, as in `let m: map[bytes, int] = empty_map();`. | |
| `m.map_entries()` | `list[map_entry[K, V]]` | Every entry, in key order. Maps compare as this list does. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Grows with the logarithm of the entry count. |
| `m.value_of(key: K)` | `maybe[V]` | The value `key` holds, or `missing()`. | Grows with the logarithm of the entry count. |
| `m.has_key(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `int` | The number of levels in the tree: 0 for an empty map, and at most about 1.44 times the base-2 logarithm of the entry count. It describes the tree, not the entries, so two equal maps can have different heights. It exists to check the balance. | |

```qdx
fn shown(self: maybe[int]) -> bytes {
  match self {
    missing() => "none",
    found(value) => value.int_to_text()
  }
}

fn main() -> int {
  let empty: map[bytes, int] = empty_map();
  let scores = empty.with_entry("mira", 17).with_entry("ines", 9).with_entry("mira", 20);
  let first_kept = scores.with_first_entry("ines", 1).with_first_entry("tomas", 4);
  print("mira: " ++ scores.value_of("mira").shown() ++ "\n");
  print("tomas: " ++ scores.value_of("tomas").shown() ++ "\n");
  print("ines, first kept: " ++ first_kept.value_of("ines").shown() ++ "\n");
  print("tomas, first kept: " ++ first_kept.value_of("tomas").shown() ++ "\n");
  print("empty: " ++ empty.value_of("mira").shown() ++ "\n");
  print("same entries: " ++ (if first_kept == scores.with_entry("tomas", 4) { "yes" } else { "no" })
    ++ "\n")
}
```

```output
mira: 20
tomas: none
ines, first kept: 9
tomas, first kept: 4
empty: none
same entries: yes
```

## Input and output

In `std/io.qdx`.

| Function | Result | Meaning |
| --- | --- | --- |
| `print(b: bytes)` | `int` | Writes `b` to standard output. Returns 0. Adds no line end. |
| `put(value: int)` | `int` | Writes one byte to standard output. Returns `value`. |
| `panic(message: bytes)` | `never` | Writes `message` and a line end to standard error, then ends the program with status 1. |
| `read_file(path: bytes)` | `bytes` | The whole content of a file. Stops the program if it cannot be opened. |
| `write_file(path: bytes, content: bytes, mode: int)` | `int` | Replaces the file at `path` with `content`, with the given permissions. Stops the program if it cannot be created. |
| `make_directory(path: bytes)` | `int` | Creates a directory. Returns the kernel's answer, which is negative if it already exists. |
| `file_names(directory: bytes)` | `list[bytes]` | The names in a directory, sorted, without `.` and `..`. Stops the program if it cannot be listed. |
| `is_file(path: bytes)` | `bool` | Whether `path` can be opened for reading and is not a directory. |
| `is_directory(path: bytes)` | `bool` | Whether `path` can be opened as a directory. |
| `path.directory_part()` | `bytes` | The bytes `path` up to and including its last `/`. Empty if it has none. |
| `path.after_last_slash(index: int)` | `int` | The position after the last `/` before `index`. 0 if there is none. |
| `write_fully(fd: int, from: int, remaining: int)` | `int` | Writes `remaining` bytes from the address `from` to a file descriptor, repeating until all are written. Stops the program if the kernel refuses. |

For `mode`, use `mode_plain` for an ordinary file and `mode_executable` for a program. `status_failure` is the exit status 1 that `panic` ends with.

```qdx
fn shown(holds: bool) -> bytes { if holds { "true" } else { "false" } }

fn main() -> int {
  let path = "build/tests/library_page_note.txt";
  write_file(path, "kept\n", mode_plain);
  print(read_file(path));
  put("!".byte_at(0));
  print("\n");
  print("is_file: " ++ shown(is_file(path)) ++ "\n");
  print("is_directory: " ++ shown(is_directory(path.directory_part())) ++ "\n");
  print("directory_part: " ++ path.directory_part() ++ "\n");
  print("after_last_slash: " ++ path.slice(path.after_last_slash(path.len()), path.len()) ++ "\n")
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
fn main() -> int { panic("the sheet is empty") }
```

```stops
the sheet is empty
```

## Arguments and processes

In `std/process.qdx`.

| Function | Result | Meaning |
| --- | --- | --- |
| `run_program(path: bytes, arguments: list[bytes], output_path: bytes, error_path: bytes)` | `int` | Runs another program and waits for it. Returns its exit status, or 128 plus the signal number if a signal ended it. |
| `run_image(image: int, arguments: list[bytes], directory: bytes, output_path: bytes, error_path: bytes)` | `run_outcome` | Runs the executable held in the file descriptor `image`, inside `directory`, with an empty environment, and waits for it. Gives `exited(status)`, or `interrupted()` if this program received SIGINT or SIGTERM meanwhile. In that case the other program is sent SIGTERM and waited for, so one that handles it can report before it ends. |
| `run_program_measured(path: bytes, arguments: list[bytes], output_path: bytes, error_path: bytes)` | `program_usage` | Runs another program as `run_program` does, and also gives the processor time it used, in its own code and in the kernel, in microseconds as the kernel counts them, and how many pages it touched for the first time. |

`run_program`, `run_image` and `run_program_measured` send the other program's standard output to the file `output_path` and its standard error to `error_path`, both named from where this program runs. An empty path leaves that stream where it is.

```text
union run_outcome { exited(status: int), interrupted() }
record program_usage { status: int, cpu_microseconds: int, minor_faults: int }
```

This program runs itself once more with an argument, and the second run stops with status 7.

```qdx
fn main() -> int {
  if arg_count() > 1 { halt(7) } else { run_program(arg(0), ["again"], "", "") }
}
```

```status
7
```

## The raw layer

Provided by the compiler. These work on memory addresses and the operating system directly, and nothing checks their arguments. A wrong address or length ends the program without a message, or corrupts it.

The standard library uses them only to talk to the kernel, passing a buffer or a path to a system call and reading what the kernel filled in. Text, lists and everything else are built on the safe built-ins. Use the raw functions only to reach something the kernel offers that the library does not, and keep them behind a function with an ordinary name.

| Function | Result | Meaning |
| --- | --- | --- |
| `raw_alloc(length: int)` | `bytes` | New bytes of that length, all zero. A zero byte follows the last one, so the address can be given to the kernel as a C string. |
| `raw_addr(b: bytes)` | `int` | The address of the first byte of `b`. |
| `raw_peek(address: int)` | `int` | The byte at that address, 0 to 255. |
| `raw_poke(address: int, value: int)` | `int` | Writes the lowest eight bits of `value` at that address. Returns `value`. |
| `raw_word(address: int)` | `int` | The 64-bit value at that address. |
| `raw_store(address: int, value: int)` | `int` | Writes `value` as 64 bits at that address. Returns `value`. |
| `raw_copy(from: int, to: int, count: int)` | `int` | Copies `count` bytes from one address to another. Returns 0. |
| `raw_kernel_call(number: int, a: int, b: int, c: int, d: int, e: int, f: int)` | `int` | Makes a Linux system call with six arguments and returns the kernel's answer. A negative answer is an error code. |
| `raw_args()` | `int` | The address of the argument count the kernel left on the stack. The argument pointers follow it. |
Memory is given back only by a [region]({{< relref "language#regions" >}}). To see how much is in use, call `heap_size()`.

This is how the library makes one byte:

```qdx
fn one_byte(self: int) -> bytes {
  let out = raw_alloc(1);
  raw_poke(raw_addr(out), self);
  out
}

fn main() -> int { print(65.one_byte() ++ "\n") }
```

```output
A
```

## The system layer

In `std/sys/`, a directory of its own. A program writes each of these names with the address `@std/sys`. It uses nothing from the rest of the library.

```qdx
fn main() -> int {
  let message = "written by the kernel\n";
  kernel_call@std/sys(sys_write@std/sys, fd_stdout@std/sys, raw_addr(message), message.len());
  0
}
```

```output
written by the kernel
```

Each number is a [constant]({{< relref "language#constants" >}}) holding the value Linux uses on x86-64.

- **A system call with three arguments:** `kernel_call(number, a, b, c)`.
- **System calls:** `sys_read`, `sys_write`, `sys_open`, `sys_close`, `sys_lseek`, `sys_mmap`, `sys_munmap`, `sys_mremap`, `sys_dup2`, `sys_fork`, `sys_execve`, `sys_wait4`, `sys_mkdir`, `sys_unlink`, `sys_rmdir`, `sys_chdir`, `sys_readlink`, `sys_getdents64`, `sys_memfd_create`, `sys_execveat`, `sys_kill`, `sys_poll`, `sys_rt_sigprocmask`, `sys_signalfd4`, `sys_pidfd_open`, `sys_sched_setaffinity`, `sys_getcpu`.
- **File descriptors:** `fd_stdout`, `fd_stderr`.
- **Exit statuses:** `status_of_signal_base`.
- **Resource use from `wait4`:** `usage_size`, `usage_user_time_offset`, `usage_system_time_offset`, `usage_minor_faults_offset`, `time_value_microseconds_offset` and `microseconds_per_second`.
- **Signals:** `signal_interrupt`, `signal_kill`, `signal_terminate`, `signal_block`, `signal_unblock`, `poll_readable`.
- **Opening files:** `open_read_only`, `open_write_only`, `open_create`, `open_exclusive`, `open_directory`, `at_empty_path`.
- **Seeking:** `seek_from_start`, `seek_from_end`.
- **Mapping memory:** `protect_read`, `protect_write`, `map_private`, `map_anonymous`, `remap_may_move`.
- **Permissions:** `mode_directory`.
- **Directory entries:** `directory_entry_size_offset`, `directory_entry_name_offset`.
- **Sizes:** `word_size`, `bits_per_byte`, `word_bits`, `page_size`, `byte_values`, and `longest_path`, the most bytes the kernel accepts in a path.

Two functions prepare what the kernel takes when a program starts another. The compiler's `run` command starts a program from memory with them.

| Function | Result | Meaning |
| --- | --- | --- |
| `items.pointer_array()` | `bytes` | The addresses of the items of a `list[bytes]`, one word each, followed by a zero word: the form the kernel takes for a program's arguments. |
| `environment_addr()` | `int` | The address of this program's environment, to hand on to a program it starts. |
