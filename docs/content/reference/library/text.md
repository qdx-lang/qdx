---
title: Text and bytes
weight: 2
---

The functions of `string`, `char` and `bytes`.

## Strings

In `std/text/string/`, for the type [`string`]({{< relref "/reference/language/types#text" >}}). Positions count bytes from zero, so `len` and `slice` need no walk through the text. A position given to `slice`, `char_at` or `char_end` must be between two characters, and any other stops the program with a message.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `s.len()` | `i64` | The length of `s` in bytes. | |
| `s.byte_at(at: i64)` | `u8` | The byte at `at`, for reading text whose marks are ASCII. Stops if `at` is outside `s`. | |
| `s.slice(start: i64, end: i64)` | `string` | The text from `start` up to, not including, `end`. | Two byte tests and a copy of the range. |
| `s.is_boundary(at: i64)` | `bool` | Whether `at` is between two characters of `s`, or at either end. | |
| `s.char_at(at: i64)` | `char` | The character that starts at `at`. | |
| `s.char_end(at: i64)` | `i64` | The position after the character that starts at `at`. | |
| `s.chars()` | `Vec[char]` | Every character in order. | Grows with `s`. |
| `s.starts_at(part: string, at: i64)` | `bool` | Whether `part` appears in `s` at position `at`. | |
| `s.starts_with(start: string)` | `bool` | Whether `s` starts with `start`. | |
| `s.ends_with(ending: string)` | `bool` | Whether `s` ends with `ending`. | |
| `s.strip_prefix(prefix: string)` | `Option[string]` | What follows `prefix`, or `None()` if `s` does not start with it. | Copies the rest. |
| `s.strip_suffix(suffix: string)` | `Option[string]` | What comes before `suffix`, or `None()` if `s` does not end with it. | Copies the rest. |
| `s.repeat(count: i64)` | `string` | `s` written `count` times. Stops if `count` is negative. | One allocation, filled by doubling. |
| `s.contains(part: string)` | `bool` | Whether `part` appears anywhere in `s`. | As `index_of`. |
| `s.index_of(part: string, from: i64)` | `Option[i64]` | The first position of `part` at or after `from`, or `None()`. | Up to the length of `s` times the length of `part`. |
| `s.split(separator: string)` | `Vec[string]` | The pieces of `s` between separators, one more than there are separators. Stops if `separator` is empty. | As `index_of`, and a copy of each piece. |
| `s.lines()` | `Vec[string]` | `s` split at each line end. A line end at the very end adds no empty item. | A copy of each line. |
| `s.trim()` | `string` | `s` without ASCII white space at its ends, which is the space and the five characters from `\t` to `\x0d`. | Copies the rest. |
| `s.replace(old: string, new: string)` | `string` | `s` with every `old` changed to `new`, from left to right. Stops if `old` is empty. | As `split`, and a copy. |
| `s.ascii_lower()`, `s.ascii_upper()` | `string` | `s` with the case of its ASCII letters changed. Every other character stays as it is. | Copies `s`. |
| `b.is_utf8()` | `bool` | Whether the bytes `b` are valid UTF-8. | Reads `b`. |
| `b.to_string()` | `Result[string, Utf8Error]` | The bytes `b` as a string, or `InvalidUtf8(at: i64)` with the first position that belongs to no character. | Reads `b`, 32 bytes at a time while they are ASCII, and copies nothing. |

`s.quote()`, in `std/fmt/`, is `s` as a string literal. It leaves characters beyond ASCII as they are and writes a control character as `\u{...}`. `join`, on the [collections page]({{< relref "/reference/library/collections" >}}), makes one string of a list of them, and `parse` and `to_text`, on the [bytes page]({{< relref "/reference/library/numbers#integers" >}}), go between text and numbers.

```qdx
fn main() -> i64 {
  let line = "  name=Zoë;  age=31 ";
  let parts = line.trim().split(";");
  let raw: bytes = "Zo\xc3";
  let wrong = raw.to_string();
  print("split: {}", parts);
  print("contains: {}", line.contains("Zoë"));
  print("lines: {}", "one\ntwo\n".lines());
  print("index_of: {}", line.index_of("=", 7));
  print("replaced: {}", line.trim().replace("=", ": "));
  print("strip_prefix: {}", line.trim().strip_prefix("name="));
  print("repeat: {}", "-=".repeat(3));
  print("ascii_upper: {}", line.slice(7, 11).ascii_upper());
  print("chars: {}", line.slice(7, 11).chars());
  print("to_string: {}", wrong);
  0
}
```

```output
split: Vec["name=Zoë", "  age=31"]
contains: true
lines: Vec["one", "two"]
index_of: Some(value: 17)
replaced: name: Zoë;  age: 31
strip_prefix: Some(value: "Zoë;  age=31")
repeat: -=-=-=
ascii_upper: ZOë
chars: Vec['Z', 'o', 'ë']
to_string: Err(error: InvalidUtf8(at: 2))
```

Joining many small pieces one at a time with `++` copies the text again each time, so the time grows with the square of its length. `join` on a list of pieces copies each one once.

Two strings are equal when their bytes are, so two that look alike can differ, as `é` written as one character and as an `e` followed by an accent. Upper and lower case beyond ASCII would need the tables of Unicode, which the library does not hold.

## Characters

In `std/text/char/`, for the type `char`. `u32(c)` gives a character's number, and these go the other way and to text.

| Function | Result | Meaning |
| --- | --- | --- |
| `c.to_string()` | `string` | The text of the character `c`, which takes one to four bytes. |
| `code.to_char()` | `Option[char]` | The character with the `u32` number `code`, or `None()` for a surrogate and for a number above `0x10FFFF`. |

```qdx
fn main() -> i64 {
  let first = 'ë';
  let next = (u32(first) + 1).to_char().unwrap();
  print("{} {} {:?}", first, next, next.to_string());
  0
}
```

```output
ë ì "ì"
```

## Bytes

`bytes` is raw data, and text is a [`string`]({{< relref "/reference/library/text" >}}). In `std/bytes/`, built on the built-ins `byte`, `byte_at` and `slice` and the operators `++`, `==` and `<`. Positions count from zero. A function that "stops the program" writes a message to standard error and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `data.starts_at(part: bytes, at: i64)` | `bool` | Whether `part` appears in `data` at position `at`. | |
| `data.index_of_byte(wanted: u8, from: i64)` | `i64` | The first position at or after `from` holding the byte `wanted`. The length of `data` if there is none. | |
| `lowest_set_bit@std/bytes(mask: u32)` | `i64` | The position of the lowest set bit of `mask`, counted from 0, such as the first byte that fits in the mask `movemask` gives. -1 when `mask` is 0. | Four instructions. |
| `data.repeat(count: i64)` | `bytes` | `data` written `count` times. Stops if `count` is negative. | One allocation, filled by doubling. |
| `data.hex_of()` | `string` | Two lower-case hexadecimal digits for each byte, as published digests are written. | Twice the length of `data`. |

`show` writes `data` as a literal, with `\n`, `\t`, `\\`, `\"`, and `\x` and two lower-case digits for any other byte outside printable ASCII. A hole `{}` writes it the same way, so `print_bytes` is what writes the data itself.

```qdx
fn main() -> i64 {
  let data: bytes = "a=b\xff";
  print("hex_of: {}", data.hex_of());
  print("slice: {}", data.slice(1, 4));
  print("byte_at: {}", data.byte_at(0));
  print("starts_at: {}", data.starts_at("=b", 1));
  print("index_of_byte: {}", data.index_of_byte('=', 0));
  print_bytes(&(65.byte() ++ "\n"));
  0
}
```

```output
hex_of: 613d62ff
slice: "=b\xff"
byte_at: 97
starts_at: true
index_of_byte: 1
A
```
