---
title: Programs
weight: 1
---

- A program is a directory, or one source file. It is made of every `.qdx` file in that directory, the [prelude]({{< relref "/reference/language/modules#modules" >}})'s modules, and every other directory its code [addresses]({{< relref "/reference/language/modules#modules" >}}).
- A file contains declarations of functions (each optionally followed by its tests), constants, statics, ambients, records, unions, traits and impls, along with [`target os` blocks]({{< relref "/reference/language/modules#code-for-each-os" >}}) and [`extern qdx` blocks]({{< relref "/reference/language/ambients" >}}). They can appear in any order and in any file.
- Execution starts at `main`, declared in the program's own directory as `fn main() -> i64` or `fn main() -> Result[i64, E]` where `E` has `Show` (or is `never`). When `main` returns `i64` or `Ok(value: status)`, that number is the exit status. When it returns `Err(error)`, the program writes `error: ` and the shown error to standard error and exits with status 1. The operating system keeps the lowest eight bits.
- There are no comments.

```qdx
fn main() -> i64 { 42 }
```

```status
42
```

## Names

The first letter of a name says what it is, and the compiler refuses a name that starts with the other kind.

| Starts with | Names | Examples |
| --- | --- | --- |
| A capital letter | Records, unions and their cases, traits, type parameters | `Point`, `Some`, `Show`, `T` |
| A small letter or `_` | Functions, tests, parameters, variables, fields, constants, statics, ambients, notes | `len`, `first_name`, `io` |

The types built into the language are small, such as `i64`, `bool`, `string`, `bytes`, `char`, `pointer`, `never` and `f32x8`. A function in an [`extern`]({{< relref "/reference/language/ambients" >}}) block keeps the name its library gives it, as `NtClose` does. The library writes `FirstName` for types and `first_name` for the rest, which the compiler does not check.

## How a program runs

**Order.** Evaluation is strict and left to right, so operands, call arguments and record fields are evaluated in the order written, and the lines of a block run in order. A `match` evaluates its value once.

**Numbers.** `+`, `-`, `*` and `<<` wrap around past either end of the range. `/` rounds toward zero and `%` is what remains, with the sign of the left side. Dividing by zero stops the program with an error. A shift takes its count modulo the width of the type. The smallest `i64` divided by -1 gives the smallest `i64`. Floats are never wrapped, and a float result too large for its type stops the program, as [floating-point types]({{< relref "/reference/language/types#floating-point-types" >}}) describes.

```qdx
fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count(-7 / 2 == -3) + count(-7 % 2 == -1) + count(9223372036854775807 + 1 < 0)
}
```

```status
3
```

**Values.** Every scalar value is one 64-bit word, except that an integer, a float, a `bool` or a union without fields takes only the bytes it needs in a `Vec`, a record, a tuple or a union case. A block is rounded up to a multiple of 8 bytes, so a record of four `u8` takes 8. An integer is the number (extended to 64 bits) and a `bool` is 0 or 1. A union case without fields is its number, counted from 0. When one case holds a single text, record, tuple with items, `Vec` or function and no other case needs a block, a value of that case is that text or record itself, so `Some(name)` costs nothing over `name`. A record of one field is that field, so `Metres(value: 3)` is the number. A record or tuple of two words, such as `Point(x: 1, y: 2)`, is stored as those words inside a record, a union case or a `Vec`. Bytes, other records, other union values with fields, `Vec`s and closures are the address of a block of memory, so passing one to a function copies nothing. The eight SIMD vector types are 256-bit (32-byte) values kept in `ymm` registers and stored inline in records, unions and `Vec`s. Floats are kept in the same registers and take 4 or 8 bytes in memory.

**Memory.** Blocks come from one heap, which grows as values are made. A [region]({{< relref "/reference/language/regions" >}}) gives back what was made inside it, except its value. Nothing else is freed while a program runs. Bytes literals are stored in the executable and cannot be written to.

**Start and end.** A program starts by calling `main` and ends when it returns. `halt` ends it at once. When `main` returns `Result[i64, E]`, `Ok(value: status)` ends with `status`, and `Err(error)` writes `error: ` and `error.show()` to standard error and ends with status 1. A division by zero, a float that does not fit its type, running out of memory and `panic` end it with status 1 after writing a message to standard error.

**The executable.** On `x86_64-linux`, the compiler writes one static, position-independent ELF executable with no shared libraries and no C library. It runs on an x86-64-v3 processor with Linux 5.14 or later. On an older machine, the first instruction or system call it lacks stops the program with `error: this program needs an x86-64-v3 processor and Linux 5.14 or later` and exit status 1. Nothing is checked in advance, so a program on a supported Linux machine pays nothing for the check. On `x86_64-windows`, the compiler writes a 64-bit PE executable that imports only `ntdll.dll` and requires an x86-64-v3 processor with Windows 10 version 1809 or later.

**The icon.** A Windows program shows the icon its own directory declares as a constant named `icon`, in the `windows` branch of a `target os` block, holding the bytes of a `.ico` file. The compiler writes each image of the file into the executable, where Explorer and the taskbar find them. An `icon` declared outside that branch, or one that is not an icon file, is refused on any machine.

```text
fn main() -> i64 { 0 }

target os {
  linux => { },
  windows => {
    const icon: bytes = embed("art/mosaic.ico")
  }
}
```
