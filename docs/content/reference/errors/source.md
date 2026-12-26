---
title: Reading the source
weight: 1
---

Messages about text that is not yet a program, such as a wrong literal or a missing bracket.

## unexpected character

```qdx
fn main() -> i64 { 1 # 2 }
```

```error
unexpected character '#'
```

The character is not part of the language. Common causes are `!` and `#`. See [coming from other languages]({{< relref "/book/other-languages" >}}).

## '&&' is written 'and'

```qdx
fn main() -> i64 { if true && false { 1 } else { 0 } }
```

```error
'&&' is written 'and'
```

The boolean operators are words: `and`, `or` and `not`. `||` gives `'||' is written 'or'`. `&` and `|` on their own are [bit operators]({{< relref "/reference/language/operators" >}}) and take two integers of one type.

## a number cannot be followed directly by a letter

```qdx
fn main() -> i64 { 12abc }
```

```error
a number cannot be followed directly by a letter
```

Put a space or an operator between them. Names cannot start with a digit, and there are no number suffixes. A hexadecimal literal starts with `0x` in lower case, so `0X10` gives this message too.

## 0x must be followed by hexadecimal digits

```qdx
fn main() -> i64 { 0x }
```

```error
0x must be followed by hexadecimal digits (0-9, a-f or A-F)
```

Write at least one digit after `0x`, as in `0xFF`.

## has more than 16 hexadecimal digits

```qdx
fn main() -> i64 { 0x10000000000000000 }
```

```error
number 0x10000000000000000 has more than 16 hexadecimal digits and does not fit in 64 bits
```

A hexadecimal literal gives the bits of its integer type (up to 64 bits), so it holds at most 16 digits. Leading zeros count too.

## number does not fit in its integer type

```qdx
fn main() -> i64 { 9223372036854775808 }
```

```error
number 9223372036854775808 does not fit in i64 (-9223372036854775808 to 9223372036854775807)
```

A decimal literal must fit the range of its integer type (from `-9223372036854775808` to `9223372036854775807` for `i64`, and up to `18446744073709551615` for `u64`). A hexadecimal literal must fit the type's width (`0xFF` for `u8`, up to 16 digits for 64-bit types).

## number ... is too large for ...

```qdx
fn main() -> i64 {
  let distance: f32 = 1e39;
  if distance > 0.0 { 0 } else { 1 }
}
```

```error
number 1e39 is too large for f32
```

A float literal must be at most the largest value of its type, about 3.4e38 for `f32` and 1.8e308 for `f64`. One with more digits than its type holds is rounded, and one too close to zero becomes zero.

## a string literal must end on the line it starts on

```qdx
fn main() -> i64 { "abc
".len() }
```

```error
a string literal must end on the line it starts on
```

Close the quote on the same line. For a line end inside the text, write `\n`.

## unknown escape

```qdx
fn main() -> i64 { "a\qb".len() }
```

```error
unknown escape '\q'
```

After a backslash only `n`, `t`, `\`, `x`, `u` and the literal's own quote are accepted: `"` in a string literal, `'` in a character literal. For a backslash itself, write `\\`.

## a character literal holds exactly one character

```qdx
fn main() -> i64 { 'ab' }
```

```error
a character literal holds exactly one character, as in 'a' or '\n'
```

A character literal is one character or one escape. For text, use double quotes: `"ab"`.

## \x... is a byte and not a character

```qdx
fn main() -> i64 { '\xe9' }
```

```error
\xe9 is a byte and not a character, so write \u{e9} for the character with that number
```

In a character literal `\x` goes up to `\x7f`, because a larger byte is only part of a character.

## \u must be followed by 1 to 6 hexadecimal digits in braces

```qdx
fn main() -> i64 { "\u{}".len() }
```

```error
\u must be followed by 1 to 6 hexadecimal digits in braces, as in \u{e9}
```

The digits are the number Unicode gives the character. A number that names none, such as `\u{d800}`, is refused too.

## ... is not an ASCII character

```qdx
fn main() -> i64 { let n: u8 = 'é'; i64(n) }
```

```error
'é' is not an ASCII character, so it is a char and cannot be used as a number
```

A character literal can be a number only up to 127, where its number is also its one byte. The number of any character `c` is `u32(c)`.

## a string holds valid UTF-8

```qdx
fn main() -> i64 {
  let name: string = "ab\xff";
  name.to_bytes().len()
}
```

```error
a string holds valid UTF-8, but the byte at position 2 of this text belongs to no character, so it can only be bytes
```

Write a character beyond ASCII as itself or with `\u{...}`, and give data the type `bytes`.

## \x must be followed by two hexadecimal digits

```qdx
fn main() -> i64 { "\x4".len() }
```

```error
\x must be followed by two hexadecimal digits (0-9, a-f or A-F)
```

Write exactly two digits: `\x04`, `\xff`.

## have no order between them

```qdx
fn main() -> i64 { 1 + 2 & 3 }
```

```error
'+' and '&' have no order between them. Write (a + b) & c or a + (b & c)
```

A bit operator next to arithmetic, or next to a different bit operator, needs parentheses to say which comes first. The message shows both ways. `&`, `|` and `^` can repeat without parentheses, as in `a | b | c`.

## does not chain

```qdx
fn main() -> i64 { 1 << 2 << 3 }
```

```error
'<<' does not chain. Write (a << b) << c or a << (b << c)
```

A shift takes one shift after another only with parentheses. Usually one shift by the sum is meant: `1 << (2 + 3)`.

## ... is shifted by 0 to ..., but this count is ...

```qdx
fn main() -> i64 {
  let flag: u8 = 1;
  i64(flag << 8)
}
```

```error
'u8' is shifted by 0 to 7, but this count is 8
```

A count written as a number or a constant has to be below the width of the type on the left, since a larger one would wrap and give something nobody means. Convert the value to a wider type first, as in `u16(flag) << 8`. In a function with a type parameter the count has to fit each type the function is used with. A vector goes by the width of its lanes. A count known only when the program runs is not checked and takes its value modulo the width.

## expected ... but found ...

The compiler expected one token and found another. The first part is what it expected.

```qdx
fn main() -> i64 { 1 + }
```

```error
expected an expression but found '}'
```

Common forms and their causes:

| Message | Usual cause |
| --- | --- |
| `expected an expression but found '}'` | An operator with nothing after it. |
| `expected a name but found ')'` | A comma after the last item of a list. |
| `expected a name but found number 3` | An arm or a declaration where a name is required. |
| `expected ')' but found ...` | A missing comma or closing parenthesis. |
| `expected '->' but found '{'` | A function without a result type. |
| `expected '}' but found ...` | Two expressions in a block with no semicolon between them. |
| `a statement that starts with 'if' ends at its block, so put it in parentheses to use its value with an operator, ...` | An `if`, `match`, `with`, `region` or block at the start of a line followed by an operator. |
| `expected 'fn', 'record', 'union', 'const', 'trait' or 'impl' but found ...` | Something other than a declaration at the top level of a file or in a branch of a `target os` block. |
| `expected 'os' after 'target' but found ...` | `target` at the start of an item without `os` after it, as in `target arch`. |

## a statement ending in a block must be ()

```qdx
fn main() -> i64 {
  if true { 1 } else { 2 }
  0
}
```

```error
a statement ending in a block with no ';' must be () but is i64
```

An `if`, `match`, `with`, `region` or block that starts a line and is not the block's last line is a statement on its own, so its value would be lost. Write `let` before it to keep the value, or end it with `;` to drop it on purpose.

## 'if' without 'else' produces ()

```qdx
fn main() -> i64 { if true { 1 } }
```

```error
'else' branch must be i64 but is ()
```

An `if` without an `else` has an implicit `else { () }`, so its `then` branch must also produce `()` (or `never`). Add an `else` branch when the `if` produces another type.

## a block ending with ';' produces ()

```qdx
fn main() -> i64 { let n = 1; }
```

```error
result of 'main' must be i64 but is ()
```

A block that ends with a semicolon produces `()`. Remove the semicolon after the last expression, or add the value the block should produce.

## unknown type

```qdx
fn main() -> Decimal { 1 }
```

```error
unknown type 'Decimal'. Known types include integers (u8 to i64), floats (f16, bf16, f32 and f64), bool, string, char, bytes, never, pointer, Vec[T], SIMD vectors (such as u32x8), tuples, function types (fn(A) -> B), and declared records and unions
```

Use one of the built-in types or declare a record or union with that name. A function that succeeds with nothing to return gives `Result[(), E]`, since `()` is the type with nothing in it. When exactly one directory the program already uses has a `pub` type with that name, the message names it instead of listing the known types, as in `unknown type 'point'. Did you mean point@shapes?`.

## int is written i64

```qdx
fn main() -> int { 0 }
```

```error
'int' is written 'i64'
```

`int` means 32 bits in C, Java and C# and 64 in Go and Swift, so qdx writes the width. The same message answers `int(x)` when nothing named `int` is declared.
