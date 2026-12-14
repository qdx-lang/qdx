# Strings and characters (`S5`)

Status: built, 14 December 2026, and documented in `docs/content/language/types.md`, `docs/content/library/text.md` and `docs/content/library/io.md`. The library, the compiler, `tasks` and the examples use the types. What is left of this document is what JSON gets from them, for `std/encoding/json` in `manifest.md`. The problem below describes qdx as it was before.

`string` becomes the type of text everywhere: in literals, in the library, in the compiler and in every example. `bytes` becomes the type of raw data. `char` is one character.

## Problem

Text is held in `bytes` today, and nothing says whether a `bytes` value is text.

1. **Nothing checks the encoding.** A name, a compressed file and a message have one type. Invalid UTF-8 passes through a program and is found by whoever reads its output.
2. **Text can be cut inside a character.** `slice` takes any two positions, so half of `é` is an ordinary result.
3. **There are no characters.** `'é'` is refused, and going through a text character by character has to be written by hand.
4. **Text beyond ASCII cannot be read in reports.** `"é".show()` gives `"\xc3\xa9"`.
5. **JSON would fix the mistake in place.** A library returning `bytes` for text would have to change with every program that uses it.

## Requirements

In order of importance:

1. **A `string` is always valid UTF-8,** and a `char` is always a character. Only `raw_` functions can break this.
2. **Text has one type.** Ordinary text code never names `bytes` and never converts. `"hi"` is a `string`, and what shows, joins, prints or parses text speaks `string`.
3. **It costs what `bytes` costs.** The layout is the same, and reading a string as bytes copies nothing.
4. **Raw data stays possible.** A program can still read any file, use any file name and print any byte.
5. **No tables of Unicode data in `core`.** They change with each Unicode version.

## The types

| Type | Holds | In memory |
| --- | --- | --- |
| `string` | Text, as valid UTF-8 | As `bytes`: a pointer to a length and the data |
| `char` | One Unicode scalar value, which is any code point but a surrogate | One word, and 4 bytes as an item or field |
| `bytes` | Any data | Unchanged |

All three are primitives. Literals and operators need the compiler for them, and the rest is ordinary source in `core/string` and `core/char`.

`==`, `<`, `++`, `len`, regions and constants run the same code for `string` as for `bytes`. Comparing UTF-8 byte by byte gives the order of the code points, so `<` needs nothing of its own. The types never mix, so `++` between a `string` and a `bytes` is an error that names both and the conversion to write.

## Literals

```qdx
let greeting = "Zoë";
let accent = 'ë';
let magic: bytes = "\x7fELF";
let is_dot = greeting.byte_at(0) == '.';
```

- **Between double quotes** is a `string`, unless its use needs `bytes`, as a number is an `i64` unless its use needs another type.
- **Between single quotes** is a `char`, unless its use needs a number. A number takes only an ASCII character, because 233 is the code point of `é` and not a byte of it.
- **Checked when compiling.** `"\xff"` is refused as a `string` and allowed as `bytes`.
- **A new escape.** `\u{e9}` is the character with that hexadecimal number, written with 1 to 6 digits. A number that is no character is refused.
- **`embed`** gives a literal, so it makes a `string` or a `bytes` by the same rule, and a file used as a `string` is checked when compiling.
- **A constant** of text serves both types, as a number constant serves every width it fits.

## Functions

Positions count bytes, as in Go and Rust, so `len` and `slice` need no walk through the text.

### Reading a string

| Function | Result | Meaning |
| --- | --- | --- |
| `s.len()` | `i64` | The length in bytes. |
| `s.byte_at(at)` | `u8` | The byte at `at`. A scanner for ASCII syntax needs no conversion. |
| `s.slice(start, end)` | `string` | The text between two positions. Stops the program if either is outside `s` or inside a character. |
| `s.is_boundary(at)` | `bool` | Whether `at` is between two characters, or at either end. |
| `s.char_at(at)` | `char` | The character starting at `at`. Stops inside a character. |
| `s.char_end(at)` | `i64` | The position after that character. |
| `s.chars()` | `vec[char]` | Every character in order. |

### Working with text

`starts_at`, `ends_with`, `contains`, `lines`, `quoted` and `parse` move to `string`, and `joined` serves a list of either type. These are new:

| Function | Result | Meaning |
| --- | --- | --- |
| `s.starts_with(start)` | `bool` | Whether `s` starts with `start`. |
| `s.index_of(part, from)` | `option[i64]` | The first position of `part` at or after `from`. |
| `s.split(separator)` | `list[string]` | The pieces between separators. |
| `s.trimmed()` | `string` | `s` without ASCII white space at its ends. |
| `s.replaced(old, new)` | `string` | `s` with every `old` changed to `new`. |
| `s.ascii_lower()`, `s.ascii_upper()` | `string` | `s` with the case of ASCII letters changed. |

A match of one valid string inside another always starts and ends between characters, so these need no checks of their own.

### Converting

| Function | Result | Meaning |
| --- | --- | --- |
| `s.to_bytes()` | `bytes` | The bytes of `s`. No work at run time. |
| `b.to_string()` | `result[string, utf8_error]` | `b` as a string, or `invalid_utf8(at: i64)` with the first wrong position. Copies nothing. |
| `raw_string(b)` | `string` | `b` with no check, for code that has already shown it to be valid. |
| `c.to_string()` | `string` | The text of one character. |
| `u32(c)` | `u32` | The code point of `c`. |
| `code.to_char()` | `option[char]` | The character with the code point `code`, or `none()`. |
| `raw_char(code)` | `char` | The same with no check, on which `to_char` is built. |

`to_string` follows Unicode's definition, so a longer form than needed, a surrogate and a number above `0x10FFFF` are all refused. It tests 32 bytes at a time with `u8x32` while they are ASCII, and walks one character at a time elsewhere.

### What `bytes` keeps

`len`, `byte_at`, `slice`, `++`, `index_of_byte`, `starts_at`, the readers such as `u32_le_at`, `hex_of`, which gives a `string`, and `joined`. Functions that only make sense for text leave it.

`joined` stays because the writers of executables, the hash of a function, `encoded` and whatever reads a pipe all collect pieces of raw data, and joining them with `++` in a recursion takes time that grows with the square of the length. It is one function over the closed trait `string | bytes`, so the two types never mix in a list.

## The library

| Today | Becomes |
| --- | --- |
| `show`, `to_text`, `print`, `print_error`, `panic`, `format` | Speak `string`. `print_bytes` writes raw data. |
| `template` parameters, `displayed`, `formatted` | Take and give `string`, so a template is checked as text. |
| `type_name`, `case_name`, `field.name`, notes | Give `string`. |
| `parse` | Reads a `string`. |
| `std/cli`, `std/testing`, `std/bench` | Speak `string`. |
| `read_file` | Still gives `bytes`. `read_text` beside it gives a `string`, or an `io_error` with the path and the wrong position. |
| `write_file` | Still takes `bytes`. `write_text` beside it takes a `string`. |
| `read_stdin_line` | Gives a `string`, or an error for invalid text. `read_stdin` still gives `bytes`. |
| Hashes in `std/crypto` | Read `bytes`, and give their digest as `bytes`. |

**Traits.** `equatable`, `ordered`, `hashed` and `encoded` work as for `bytes`. `decoded` also checks the text, and reports `invalid_text(at: i64)`, a new case of `decode_error`. `shown` writes a `string` as a literal, with characters beyond ASCII left readable and control characters as `\u{...}`.

**File names and arguments.** Linux allows any byte but two in a file name, and Windows allows half of a surrogate pair. Converting at every call would put the rare case in everyone's way, so the two layers that exist today divide the work:

- `std/io`, `std/process` and `arg` speak `string`. A file name that is not text is an `io_error` holding its bytes, and is never skipped. An argument or a variable of the environment that is not text stops the program with a message.
- `std/sys` speaks `bytes` and reaches everything. A backup tool uses it, and so does `remove_tree`, which has to delete a file whatever its name is.

## What JSON gets

- `parse` takes a `string`, so the document is checked once and no string inside it is checked again.
- Keys and text values are `string`. A `\u` escape becomes a `char`, so half of a surrogate pair is an error with its position.
- The scanner reads bytes with `byte_at` and takes values out with `slice`, whose two boundary tests read one byte each.

## The compiler's own source

Names, messages, paths and source text are `string`. Machine code, executables, hashes and the content of a literal, which can be either type, are `bytes`. A source file that is not valid UTF-8 is refused with the position of the first wrong byte.

`show`, `to_text`, `joined` and `panic` are shared by `core`, `std` and the compiler, so all of it moved together. Having two versions of each for a while would have meant changing every caller twice.

## Left out

- **Upper and lower case beyond ASCII, normal forms, and what a reader sees as one character.** These need Unicode tables, and belong in a `std/unicode` when a program needs them. Two strings that look alike can therefore be unequal, as in Rust and Go.
- **A function called `char_count` or `reversed`.** Both have several meanings for text. `s.chars().len()` says which one it counts.
- **Values inside literals outside a template.** `print("{name} is {age}")` reads its variables already, because a `template` parameter takes its literal apart when compiling. An ordinary literal stays plain text, and `format` gives the same result as a value.
- **Adding to a string in place.** Growing text with `++` in a recursion still takes time that grows with the square of its length. Fixing it needs spare room behind the text, which depends on the allocator of `ownership.md`. `joined` stays the answer until then.

## Other designs

- **Keep `bytes` and add a validity check.** It is enough for `qdx.json` alone and solves none of the other problems.
- **Add `string` and leave the library on `bytes`.** Every program would convert to print a name. It was the first draft of this document.
- **An opaque record around `bytes`.** Literals would need a rule in the compiler anyway, and each value costs a block. A list of 1,000 wrapped texts took 8,000 bytes more than a list of plain ones on 14 December 2026.
- **A string of code points.** Every character would have a number as its position, at up to four times the memory, and every file and socket would need converting.

## Tests

- **Validation:** every sequence of one to three bytes, and four-byte sequences at each limit of the definition, against a plain decoder written from the Unicode table. Each is also placed across a 32-byte edge.
- **Round trip:** every `char` through `to_string` and `char_at`.
- **Slicing:** each position of a text with characters of one to four bytes, where only boundaries are accepted.
- **Literals:** one case for each error, one constant used as both types, and `'a'` as a `char` and as a `u8`.
- **OS data:** a file name and an argument that are not UTF-8, through both layers.
- **Cost:** `qdx bench` shows the same instructions for `==`, `++` and `len` on both types, and the compiler's own build is compared before and after the move.

## What literals cost the checker

A literal whose place already decides its type needs no type variable, as with numbers. Measured on 14 December 2026 on the same source, with its 5,134 text literals, the compiler builds itself in about 1% more time than before the rule, and building `tasks` takes no measurably longer.

## What the move cost

Measured on 14 December 2026, `==`, `++` and `len` run the same number of instructions on both types. A `slice` of 16 bytes runs 130 on a `string` and 54 on `bytes`, because it tests that both ends are between characters. The compiler builds itself in about 3% more time than before the move, with 0.4% more memory.

## Order of work

1. **`std/encoding/json`,** as step 1 of `manifest.md`.

## Sources

- The Unicode Standard, section 3.9, table 3-7, for which byte sequences are valid UTF-8. <https://www.unicode.org/versions/latest/>
- RFC 8259, "The JavaScript Object Notation (JSON) Data Interchange Format", sections 7 and 8, for escapes and encoding. <https://www.rfc-editor.org/rfc/rfc8259>
- Keiser and Lemire, "Validating UTF-8 in less than one instruction per byte", 2021, if text beyond ASCII turns out to be slow. <https://arxiv.org/abs/2010.03090>
