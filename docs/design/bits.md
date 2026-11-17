# Bits

Status: designed, 17 November 2026. Not built.

Bitwise operators on `int`, and hexadecimal numbers. SHA-256, ChaCha20-Poly1305, X25519 and DEFLATE are built on them, which the libraries step of `modules.md` needs, as do the seeded generators planned in `testing.md`. Code today fakes them: the world runtime tests mask bits with `/` and `%` by powers of two, and `std/io.qdx` joins open flags with `+`.

## Findings

- Languages disagree on where these operators sit. `a + b << c` is `(a + b) << c` in C, Java, Rust and Python and `a + (b << c)` in Go. `a & b + c` is `a & (b + c)` in C and Rust and `(a & b) + c` in Go. Code written from one language's habit silently means something else in another.
- C puts `&` below `==` by accident. It came from B, where `&` was also the logical and. Ritchie kept it when he added `&&` because existing code relied on it, and later said changing it would have been better. Java, JavaScript, C# and PHP copied it. Rust, Go, Python, Zig and Carbon put the bitwise operators above comparisons.
- Zig and Carbon arrived independently at a partial order: operators with no defined order between them cannot be mixed without parentheses. In both, `&`, `|` and `^` chain only with themselves and shifts do not chain. Carbon also gives arithmetic and bitwise operators no order between them.
- Developers often do not know these rules. Derek Jones's ACCU experiments are summarized as experienced developers failing precedence questions in about a third of cases.
- Shift counts outside the width: undefined in C, masked to the low bits in Java, a stop in Rust's debug builds and masked in its release builds, a programming error in Carbon. Go defines a shift by `n` as `n` shifts by one, so a large count gives 0, or -1 for a negative number shifted right, and a negative count stops the program. Swift does the same but shifts the other way for a negative count.
- Languages with unsigned types choose the right shift from the left operand's type. Java and JavaScript, which have only signed integers, add `>>>` for the shift that fills with zeros. Java has done its cryptography this way for decades.
- Kotlin and OCaml use words (`and`, `shl`, `land`, `lsl`). Kotlin users report that these read badly in bit-heavy code and are confused with the boolean words.
- Java lets a hexadecimal literal name any bit pattern of its type, so `0xffff_ffff` is the `int` -1.

## Decisions

### Operators

| Operator | Meaning |
| --- | --- |
| `a & b` | and of each bit |
| `a \| b` | or of each bit |
| `a ^ b` | exclusive or of each bit |
| `~a` | every bit flipped, the same as `a ^ -1` |
| `a << n` | shifted left by `n`, filling with zeros |
| `a >> n` | shifted right by `n`, copying the sign bit: `a` divided by 2 to the `n`, rounded down |
| `a >>> n` | shifted right by `n`, filling with zeros |

Operands are `int`. `&` and `|` on `bool` are refused with a hint to use `and` and `or`, which skip their right side. None of these characters means anything in qdx today, and type arguments use `[ ]`, so `>>` never closes a type.

`~` rather than Go's and Carbon's `^a`: it is the spelling of C, Java, JavaScript, Python and C#, so it is what code is written with by habit, and `^` keeps one meaning.

### Order

- `~` and `-` before a value bind tighter than any binary operator.
- `&`, `|` and `^` each chain with themselves, grouping from the left: `a ^ b ^ c`.
- Shifts do not chain.
- A bitwise operator or shift cannot stand next to a different bitwise operator, a shift, or any of `+`, `-`, `*`, `/`, `%` and `++` without parentheses. `x >> 4 & 15` is refused, and `(x >> 4) & 15` is written.
- Comparisons bind looser than all of them, so `x & mask == 0` is `(x & mask) == 0`. The reading C gives it would not type-check.
- The message for a refused mix shows both readings: `'&' and '+' have no order between them: write (a & b) + c or a & (b + c)`.

This is the rule qdx already has for comparisons, which do not chain.

### Shift counts

A shift by `n` is `n` shifts by one. A count of 64 or more gives 0, or -1 for a negative number under `>>`. So `x << n` is `x` times 2 to the `n`, wrapped, as `+` and `*` wrap, and `(1 << n) - 1` is right at `n = 64`. A negative count stops the program with `shift count is negative`, as division by zero does, and is a compile error in a constant.

### No unsigned type

32-bit algorithms keep their words in a non-negative `int`, where `>>` and `>>>` agree. 64-bit mixing needs only `>>>`. An unsigned type would bring conversions, a second meaning for `<` and a type for every literal, and needs its own design if it is ever needed.

### Hexadecimal numbers

- `0x` then 1 to 16 hexadecimal digits, `0`-`9`, `a`-`f`, `A`-`F`. `0X` is not accepted.
- The digits are the 64-bit pattern: `0xFFFFFFFFFFFFFFFF` is -1, `0x8000000000000000` the smallest `int`. Seventeen or more digits is an error. Decimal numbers keep their limit.
- `\x` escapes accept lowercase digits too.
- No `_` separators and no `0b` numbers. Nothing planned needs them.

### Left out

- Rotate operators. Rotation is a short function in `std`, written with SHA-256.
- Unsigned comparison, counting bits and counting leading zeros. Built-ins, added when code needs them.

## Order of work

1. The lexer: the symbols, longest first, and `0x` numbers.
2. The parser: one level for these operators between the unary operators and comparisons, the chaining and mixing rules, and the message with both readings.
3. The checker: `int` operands, and the hints for `bool`.
4. Constants: the same operators, with a negative shift count refused.
5. Code generation: `and`, `or`, `xor`, `not`, and `shl`, `sar` and `shr` with the count checked.
6. Cases for each rule, the docs, and a reseed.
7. Then, as its own change: the world runtime's masks, `std`'s flags and the compiler's hex digits written with the new operators.

## Sources

- Carbon: <https://docs.carbon-lang.dev/docs/design/expressions/bitwise.html>, <https://docs.carbon-lang.dev/proposals/p001191-bitwise-and-shift-operators.html>
- Zig: <https://ziglang.org/documentation/master/#Operators>
- Go: <https://go.dev/ref/spec#Operators>
- Swift SE-0104: <https://github.com/swiftlang/swift-evolution/blob/main/proposals/0104-improved-integers.md>
- Java: <https://docs.oracle.com/javase/specs/jls/se21/html/jls-3.html#jls-3.10.1>, <https://docs.oracle.com/javase/specs/jls/se21/html/jls-15.html#jls-15.19>
- C's history: <https://ericlippert.com/2020/02/27/hundred-year-mistakes/>
- Developer knowledge of precedence: <http://www.knosof.co.uk/cbook/accu06a.pdf>
- Kotlin: <https://discuss.kotlinlang.org/t/strange-missing-infix-operators/9131>
