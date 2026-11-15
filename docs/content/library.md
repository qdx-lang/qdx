---
title: Library
weight: 5
---

Every function a program can call: the ones the compiler provides, and the standard library in `std/`. The standard library is ordinary qdx source, and a program gets it by naming the files on the command line, as in `std/*.qdx`.

Since every top-level name is shared, every name on this page is also a name you cannot declare yourself.

## Built in

Provided by the compiler. No file is needed.

| Function | Result | Meaning |
| --- | --- | --- |
| `halt(status: int)` | `never` | Ends the program with that exit status. |
| `len(b: bytes)` | `int` | The number of bytes in `b`. |

## Bytes

In `std/bytes.qdx`. Positions count from zero. A function that "stops the program" writes a message to standard error and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `byte(value: int)` | `bytes` | One byte with that value. | |
| `byte_at(b: bytes, index: int)` | `int` | The byte at `index`. Stops the program if `index` is outside `b`. | |
| `slice(b: bytes, start: int, end: int)` | `bytes` | The bytes from `start` up to, not including, `end`. Stops the program if the range is outside `b`. | Copies the range. |
| `concat(a: bytes, b: bytes)` | `bytes` | `a` followed by `b`. | Copies both. |
| `concat3(a, b, c)` `concat4(a, b, c, d)` `concat5(a, b, c, d, e)` | `bytes` | The same for more pieces. | Copies all. |
| `bytes_equal(a: bytes, b: bytes)` | `bool` | Same length and content. | |
| `bytes_less(a: bytes, b: bytes)` | `bool` | Whether `a` sorts before `b`, byte by byte. | |
| `starts_at(text: bytes, part: bytes, at: int)` | `bool` | Whether `part` appears in `text` at position `at`. | |
| `ends_with(text: bytes, ending: bytes)` | `bool` | Whether `text` ends with `ending`. | |
| `contains(text: bytes, part: bytes)` | `bool` | Whether `part` appears anywhere in `text`. | Up to length of `text` times length of `part`. |
| `index_of_byte(text: bytes, wanted: int, from: int)` | `int` | The first position at or after `from` holding the byte `wanted`. The length of `text` if there is none. | |
| `with_byte_replaced(text: bytes, old: int, new: int)` | `bytes` | A copy with every byte `old` changed to `new`. | Copies `text`. |
| `int_to_text(value: int)` | `bytes` | The number in decimal, with `-` in front if negative. | |
| `text_to_int(text: bytes)` | `int` | The number written in `text` as decimal digits. Stops the program on any other byte, including `-`. | |
| `little_endian(count: int, value: int)` | `bytes` | The lowest `count` bytes of `value`, lowest first. | |

```qdx
fn shown(holds: bool) -> bytes { if holds { "true" } else { "false" } }

fn main() -> int {
  print(concat3("slice: ", slice("hello", 1, 4), "\n"));
  print(concat3("concat: ", concat("ab", "cd"), "\n"));
  print(concat3("byte_at: ", int_to_text(byte_at("A", 0)), "\n"));
  print(concat3("byte: ", byte(65), "\n"));
  print(concat3("bytes_equal: ", shown(bytes_equal("ab", "ab")), "\n"));
  print(concat3("bytes_less: ", shown(bytes_less("ab", "b")), "\n"));
  print(concat3("contains: ", shown(contains("hello", "ell")), "\n"));
  print(concat3("ends_with: ", shown(ends_with("game.qdx", ".qdx")), "\n"));
  print(concat3("index_of_byte: ", int_to_text(index_of_byte("a=b", byte_at("=", 0), 0)), "\n"));
  print(concat3("int_to_text: ", int_to_text(0 - 45), "\n"));
  print(concat3("text_to_int: ", int_to_text(text_to_int("120") + 3), "\n"));
  print(concat3("with_byte_replaced: ",
    with_byte_replaced("a-b-c", byte_at("-", 0), byte_at("+", 0)), "\n"))
}
```

```output
slice: ell
concat: abcd
byte_at: 65
byte: A
bytes_equal: true
bytes_less: true
contains: true
ends_with: true
index_of_byte: 1
int_to_text: -45
text_to_int: 123
with_byte_replaced: a+b+c
```

## Lists of bytes

In `std/list.qdx`.

```text
union bytes_list { bytes_nil(), bytes_cons(head: bytes, tail: bytes_list) }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `one_bytes(item: bytes)` | `bytes_list` | A list with that single item. | |
| `bytes_count(items: bytes_list)` | `int` | The number of items. | Stack grows with the length. |
| `appended(items: bytes_list, more: bytes_list)` | `bytes_list` | `items` followed by `more`. | Stack grows with the length of `items`. |
| `reversed(items: bytes_list)` | `bytes_list` | The items in opposite order. | |
| `sorted(items: bytes_list)` | `bytes_list` | The items ordered by `bytes_less`. | Grows with the square of the length. |
| `joined(items: bytes_list, separator: bytes)` | `bytes` | The items in one run, with `separator` between each two. | Grows with the square of the total length. |
| `same_bytes_lists(a: bytes_list, b: bytes_list)` | `bool` | Equal items in the same order. | |
| `lines(text: bytes)` | `bytes_list` | `text` split at each line end. A line end at the very end adds no empty item. | Stack grows with the number of lines. |

```qdx
fn main() -> int {
  let fruit = bytes_cons(head: "pear", tail: bytes_cons(head: "apple", tail: one_bytes("fig")));
  print(concat3("joined: ", joined(fruit, ", "), "\n"));
  print(concat3("sorted: ", joined(sorted(fruit), ", "), "\n"));
  print(concat3("reversed: ", joined(reversed(fruit), ", "), "\n"));
  print(concat3("appended: ", joined(appended(fruit, one_bytes("plum")), ", "), "\n"));
  print(concat3("bytes_count: ", int_to_text(bytes_count(fruit)), "\n"));
  print(concat3("lines: ", joined(lines("one\ntwo\n"), " | "), "\n"))
}
```

```output
joined: pear, apple, fig
sorted: apple, fig, pear
reversed: fig, apple, pear
appended: pear, apple, fig, plum
bytes_count: 3
lines: one | two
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
| `files_equal(a: bytes, b: bytes)` | `bool` | Whether two files have the same content. |
| `make_directory(path: bytes)` | `int` | Creates a directory. Returns the kernel's answer, which is negative if it already exists. |
| `file_names(directory: bytes)` | `bytes_list` | The names in a directory, sorted, without `.` and `..`. Stops the program if it cannot be listed. |

For `mode`, use `mode_plain()` for an ordinary file and `mode_executable()` for a program.

```qdx
fn main() -> int {
  let path = "build/tests/library_page_note.txt";
  write_file(path, "kept\n", mode_plain());
  print(read_file(path));
  put(byte_at("!", 0));
  print("\n")
}
```

```output
kept
!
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
| `arg_count()` | `int` | The number of command-line arguments, counting the program's own name. |
| `arg(index: int)` | `bytes` | The argument at `index`. `arg(0)` is the program's name. Stops the program if `index` is outside the arguments. |
| `run_program(path: bytes, arguments: bytes_list, output_path: bytes, error_path: bytes)` | `int` | Runs another program and waits for it. Returns its exit status, or 128 plus the signal number if a signal ended it. |

`run_program` sends the other program's standard output to the file `output_path` and its standard error to `error_path`. An empty path leaves that stream where it is.

This program runs itself once more with an argument, and the second run stops with status 7.

```qdx
fn main() -> int {
  if arg_count() > 1 { halt(7) } else { run_program(arg(0), one_bytes("again"), "", "") }
}
```

```status
7
```

## Regions

In `std/region.qdx`. The compiler calls `region_evacuate(mark, root, table, root_type)` at the end of every [region]({{< relref "language#regions" >}}). It moves the region's value down to `mark`, keeping what the value shares, and gives back the rest of the heap. `table` describes the types the value can reach, and `root_type` says which of them the value has. Programs do not call it themselves.

## The raw layer

Provided by the compiler. These work on memory addresses and the operating system directly, and nothing checks their arguments. A wrong address or length ends the program without a message, or corrupts it.

The standard library is built on them in one careful pattern: allocate, fill in, hand the value out, never touch it again. Use them only to add something the library cannot express, and keep them behind a function with an ordinary name.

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
| `raw_heap_mark()` | `int` | The current end of the program's heap. |
| `raw_heap_reset(mark: int)` | `int` | Gives back everything allocated since `mark` was taken and fills it with zeros. Returns 0. |

After `raw_heap_reset(mark)`, every value made since that mark is gone, and using one is an error the language cannot detect.

This is how the library makes one byte:

```qdx
fn one_byte(value: int) -> bytes {
  let out = raw_alloc(1);
  raw_poke(raw_addr(out), value);
  out
}

fn main() -> int { print(concat(one_byte(65), "\n")) }
```

```output
A
```

## Kernel numbers

In `std/sys.qdx`. Each is a function that takes nothing and returns the number Linux uses on x86-64.

- **A system call with three arguments:** `kernel_call(number, a, b, c)`.
- **System calls:** `sys_read()`, `sys_write()`, `sys_open()`, `sys_close()`, `sys_lseek()`, `sys_mmap()`, `sys_munmap()`, `sys_dup2()`, `sys_fork()`, `sys_execve()`, `sys_wait4()`, `sys_mkdir()`, `sys_unlink()`, `sys_getdents64()`, `sys_memfd_create()`, `sys_execveat()`.
- **File descriptors:** `fd_stdout()`, `fd_stderr()`.
- **Exit statuses:** `status_failure()`, `status_of_signal_base()`.
- **Opening files:** `open_read_only()`, `open_write_only()`, `open_create()`, `open_exclusive()`, `open_directory()`, `at_empty_path()`.
- **Seeking:** `seek_from_start()`, `seek_from_end()`.
- **Mapping memory:** `protect_read()`, `protect_write()`, `map_private()`, `map_anonymous()`.
- **Permissions:** `mode_plain()`, `mode_executable()`, `mode_directory()`.
- **Directory entries:** `directory_entry_size_offset()`, `directory_entry_name_offset()`.
- **Sizes:** `word_size()`, `page_size()`, `byte_values()`.

## Helpers

The library's files also declare these functions for their own use. They can be called, but they are not meant to be, and they may change. They are listed because their names are taken.

`less_from()`, `contains_from()`, `fill_replaced()`, `digits_of_negative()`, `digits_to_int()`, `fill_little_endian()`, `store_word()`, `bytes_from_zero_terminated()`, `length_to_zero()`, `copy_raw()`, `same_raw()`, `reversed_onto()`, `inserted()`, `sorted_into()`, `lines_from()`, `create_file()`, `names_in_directory()`, `names_in_entries()`, `write_fully()`, `read_fully()`, `environment_addr()`, `pointer_array()`, `fill_pointers()`, `run_as_child()`, `redirect()`, `exit_status_of()`, `region_no_block()`, `region_bytes_type()`, `region_table_word()`, `region_type_entry()`, `region_case_of()`, `region_field_count()`, `region_field_type()`, `region_block_words()`, `region_holds()`, `region_forward_slot()`, `region_type_slot()`, `region_copied()`, `region_field_moved()`, `region_fields_moved()`, `region_children_moved()`, `region_scanned()`.
