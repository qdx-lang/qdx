# Fixed-width integers

Status: decided 21 November 2026, with closed traits and the overflow built-ins decided 22 November. Steps 1 to 3 of the order of work are built. It comes after `errors.md`, whose `result` and `parse_error` it uses.

qdx has one integer type, `int`, a signed 64-bit number that wraps around past either end. Code that works in other widths, such as SHA-256 with its 32-bit words, file formats and wire protocols, keeps its values in `int` and masks them by hand, so the width is a convention the reader has to know and the compiler cannot check. This design adds the integer types of every common width, types number literals from how they are used, and gives the rotations, byte readers and conversions names that take their width from the type.

## Requirements

In order of importance:

1. **The forms agents expect.** An agent that has written Rust, Go, Zig or Swift writes these types, literals, conversions and methods correctly on the first attempt.
2. **The width is in the type.** A value that holds 32 bits has a type that says so, and mixing widths is a compile error that names both types.
3. **No cost on a correct run.** Nothing is checked on every operation that only a failing program would need, as in the rest of qdx.
4. **The same program on every build.** No build mode changes what a program does.
5. **Machine code as tight as the width allows.** A `u32` sum is one 32-bit instruction, as it is in C.

## Decisions

- **The types** are `u8`, `u16`, `u32`, `u64`, `i8`, `i16`, `i32` and `i64`, the names Rust, Zig and Odin use. `int` is a second spelling of `i64`, so a program can write either and they are one type. The compiler, the docs, `core` and `std` use `i64`, which says its width the way every other integer type does, so an error about mixed widths reads "expected `u32`, found `i64`". `type_name[i64]()` and `type_name[int]()` both give `i64`.
- **Overflow wraps** in every type and every build, as `int` does today. A check on each `+`, `-` and `*` would cost every correct run an instruction, and x86-64 has no instruction that traps on overflow for free, so code that wants to know asks for it with the checked operations in `core`.
- **`>>>` stays.** It is the only way to shift a signed value right with zeros coming in without converting it.
- **`byte_at` gives a `u8`**, since a byte is what it reads.
- **Rotations and bit counts take their width from the type,** as in Rust, so `w.rotate_right(7)` rotates 32 bits of a `u32` and 64 of a `u64`. `rotate_right_32`, `rotate_left_32`, `rotate_right_64` and `rotate_left_64` are removed.
- **Literals take their type from how they are used,** by unification within each function, and one that nothing decides is `i64`.

## Meaning

### Types and values

| Type | Values | Bytes |
| --- | --- | --- |
| `u8` | 0 to 255 | 1 |
| `u16` | 0 to 65,535 | 2 |
| `u32` | 0 to 4,294,967,295 | 4 |
| `u64` | 0 to 18,446,744,073,709,551,615 | 8 |
| `i8` | -128 to 127 | 1 |
| `i16` | -32,768 to 32,767 | 2 |
| `i32` | -2,147,483,648 to 2,147,483,647 | 4 |
| `i64`, also written `int` | -9,223,372,036,854,775,808 to 9,223,372,036,854,775,807 | 8 |

Nothing is converted from one integer type to another unless the program says so. `len()`, `slice`, `arg_count()`, `heap_size()` and every other count and position stay `i64`.

### Literals

A number literal has no type of its own. It takes the type of the place it is written for, whether that is a `let` with a type, a parameter, a field, a function's result or the other side of an operator. A literal that nothing gives a type to is `i64`. A character literal such as `'a'` is a number literal with the value of its byte, so `b.byte_at(i) == 'a'` compares two `u8`s.

A decimal literal must fit its type as written, so `let x: u8 = 300` is a compile error that gives the range of `u8`. `-` stays an operator, but when it applies directly to a literal the checker folds the two before checking the fit, as Rust does, so `-128` fits `i8` and `-9223372036854775808` fits `i64`, which today has to be written in hexadecimal, while `x -1` still subtracts. A hexadecimal literal gives the bits of its type, and must fit in its width: `0xFF` is 255 as a `u8` and -1 as an `i8`, and `0x1FF` fits neither.

### Working out types

Types are worked out by unification inside each function, the method of Hindley and Milner that Rust, Haskell and Swift use, while every function still writes its parameter and result types in full. A literal, an empty list `[]`, a case made with no field to show its type arguments, such as `missing()`, and a `let` with no written type each start with an unknown type. Every use adds what it requires, so the two sides of an operator get one type, an argument gets its parameter's type and a field value gets its field's type. When the body is checked, an unknown that can only be an integer and was never decided becomes `i64`, as in Rust, where it becomes `i32`, and in Haskell's defaulting rules. Any other unknown that is still open is an error that says what to write, as today.

```qdx
fn main() -> i64 {
  let x = 5;
  let y: u32 = x + 1;
  let items = [];
  i64(y) + (items ++ [7]).len()
}
```

`x` is a `u32` here, because `y` needs `x + 1` to be one. `items` is a `list[i64]`, because `++` with `[7]` gives it the item type of the literal, which nothing else decides. When two uses disagree, the error names both places, so an agent sees why a name has the type it has.

The checker works in two phases for each function. The first gathers what every expression requires and solves it, and the second builds the checked tree with every type known, so no later part of the compiler sees an unknown.

### Operators

`+`, `-`, `*`, `/`, `%`, `&`, `|`, `^`, `-` before a value and `~` work on every integer type, with both sides of one type, and give that type. `-` before an unsigned value wraps, as `0 - x` does. The comparisons work on every integer type, with both sides of one type, and an unsigned type is ordered by its unsigned value.

The shifts `<<`, `>>` and `>>>` take a value of any integer type and a count of any integer type, and give the type of the value, so `x >> 3` needs nothing to type its `3`. A count of the width or more gives 0, or -1 for a negative value under `>>`, as a shift by one repeated that many times would. A negative count stops the program, as it does today. `>>` brings in copies of the sign bit for a signed type and zeros for an unsigned one, and `>>>` brings in zeros for every type.

`/` rounds toward zero and `%` has the sign of the left side. Dividing by zero stops the program. The smallest value of a signed type divided by -1 gives itself, as the smallest `i64` does today.

### Conversions

A conversion is a call with the type's name, such as `u32(x)` or `i64(x)`, and `int(x)` is the same as `i64(x)`. It keeps the lowest bits that fit the new width and reads them as the new type, as `as` does in Rust and conversions do in Go, so `u8(300)` is 44 and `i8(u8(200))` is -56. Widening keeps the value, filling with copies of the sign when the source is signed, and converting to the type a value already has is allowed and does nothing.

`core` gives one checked conversion, `x.try_into()`, which takes its target type from where its result goes, as in `let small: maybe[u8] = x.try_into()`, and gives `found(value)` when the value fits and `missing()` when it does not, as `try_into` does in Rust. It gives a `maybe` and not a `result`, because a conversion can fail only one way, by not fitting, and Rust's error for it carries nothing more. One generic function is one name to learn where a function for each type would be eight.

### Checked and saturating operations

`core` gives every integer type `checked_add`, `checked_sub` and `checked_mul`, which give `missing()` where the plain operator would wrap, and `saturating_add`, `saturating_sub` and `saturating_mul`, which stop at the type's largest or smallest value. They are written once over `integer` on the overflow built-ins under Overflow below, so a program pays for a check only where it asks for one, and the check is one flag read.

### Bytes and text

| Function | Result | Meaning |
| --- | --- | --- |
| `b.byte_at(index: i64)` | `u8` | The byte at `index`. |
| `value.byte()` | `bytes` | One byte holding the `u8` `value`. The range check it makes today on an `i64` goes, since a `u8` cannot be out of range. |
| `b.u16_le_at(index)`, `b.u16_be_at(index)`, and the same for `u32`, `u64`, `i16`, `i32` and `i64` | that type | The number in the bytes from `index`, lowest byte first or highest byte first, with one bounds check. |
| `x.to_le_bytes()`, `x.to_be_bytes()` | `bytes` | The bytes of `x`, as many as its width, lowest first or highest first, for every type from 16 bits up. |
| `x.swap_bytes()` | the type of `x` | The bytes of `x` in reverse order. |
| `x.to_text()` | `bytes` | `x` in decimal, with `-` in front if negative. |
| `text.parse()` | `result` of the type its value goes to and `parse_error` | The number written in `text`, as decimal digits with `-` allowed for a signed type, or the `parse_error` of `errors.md` that says why not, as in `let port: result[u16, parse_error] = arg(1).parse()`. |

The readers carry the width in their names, as Go's `binary.BigEndian.Uint32` does, because the index alone does not say how many bytes to read, and a name a reader can see beats a type worked out from somewhere else. A `u8` has `byte()` and no `to_le_bytes` or `to_be_bytes`, since one byte has no order. `to_text` is the plain text of a number, as `Display` is in Rust, where `show` is the form that `shown` derives for every type, which quotes `bytes` and names a record's fields, as `Debug` does. The two agree on integers, as they do in Rust.

`errors.md` has already replaced `text_to_int` with `parse` for `i64`, giving a `result` with `parse_error`, and this design makes it generic over every integer type, with `too_large` and `too_small` meaning outside the range of the type asked for. `to_le_bytes`, `to_be_bytes` and `to_text` replace `little_endian(count, value)`, `big_endian(count, value)` and `int_to_text`, since the type now gives what the count and the name used to. The readers and `swap_bytes` are what reading SHA-256's input needs, where it now reads each word a byte at a time, as target 4 in `performance.md` measures.

### Rotations and bit counts

Every integer type has `rotate_left(count)` and `rotate_right(count)`, which rotate the bits of its width by `count` taken modulo the width, as the processor's rotation does. `count_ones`, `leading_zeros` and `trailing_zeros` follow the same pattern when a program first needs them, as step 2 of `performance.md` sets out, each counting within the type's width and giving the width for 0.

### Traits

`equatable`, `ordered`, `shown`, `hashed`, `encoded` and `decoded` hold for every integer type. `encode` writes the width's bytes, lowest first, so a `u32` takes 4 bytes where it would take 8 as an `i64`. A world component field may have any integer type, as it may be an `i64` today.

### Closed traits

Code written once for every integer type uses a closed trait, the type sets of Go. `core` declares

```qdx
pub trait integer = u8 | u16 | u32 | u64 | i8 | i16 | i32 | i64
```

A closed trait lists its member types and has no functions, and every member has it with nothing else written, while no other type can be given it. The compiler knows one general rule about closed traits and nothing about `integer` itself. A function with a type parameter bounded by a closed trait is checked once for each member, with the parameter replaced by that member, so its body may do whatever every member allows: operators, comparisons, conversions such as `T(x)` and `i64(x)`, literals that fit every member, built-ins such as `rotate_right`, and calls needing traits every member has. An error shows the member it failed for, since the member stands where the parameter was written, as in "number 300 does not fit in u8 (0 to 255)". Each copy is the checked code of one member, so a generic `a + b` is the one instruction of that width, with no call.

An impl for a closed trait's parameter, as in `impl[T: integer] shown for T`, is an impl for each member, checked as each member's own.

This is stronger than the other ways languages write generic integer code. Zig and C++ check a generic body only for the types it is used with, so an error appears at a distant call or not at all. Swift turns a literal into `T` when the program runs and stops it there if the literal does not fit, Haskell's `fromInteger` lets it wrap, and Rust's standard library writes each function once per type with macros. Here a generic function that compiles is correct for every member, and a caller can never reach an error inside it.

### Overflow

Every integer type has the built-ins `a.add_overflows(b)`, `a.sub_overflows(b)` and `a.mul_overflows(b)`, which tell whether the plain operator would wrap. Each is the operation in its operand's width followed by a read of the processor's carry or overflow flag, as Rust's `overflowing_add`, Swift's `addingReportingOverflow`, Zig's `@addWithOverflow` and C23's `ckd_add` are. `core` writes the checked and saturating operations, `try_into`, `parse` and `to_text` once each over `integer` on top of them.

### Bounds

`largest[T]()` and `smallest[T]()` give the bounds of an integer type, as `T.max` and `T.min` do in Swift. They are `core` code over `integer`: `T(0) - T(1)` has every bit set, which is the largest value of an unsigned type and -1 of a signed one, so the largest signed value is that shifted right by one with `>>>`, and the smallest value is `~largest[T]()`.

### Constants

A number constant has no type of its own, as in Go. It is a named literal, so each use gives it a type as it would a literal written there, and it must fit that type. `const word_mask = 0xFFFFFFFF` is then a `u32` where a `u32` is expected and an `i64` where nothing says otherwise. The compiler works a constant out exactly, with no wrapping, so `(1 << 32) - 1` is 4,294,967,295 wherever it is used, and a constant that does not fit a use is an error at that use. A `bytes` or `bool` constant keeps its type, as today.

## Representation and code

Every integer value still takes one 64-bit word, in a register, a frame slot, a record field or a list cell, so regions, records, worlds and calls are unchanged. The word always holds the value in its canonical form, extended to 64 bits with zeros for an unsigned type and with copies of the sign for a signed one. `&`, `|`, `^`, `~`, the comparisons, `/`, `%` and the right shifts of canonical values give canonical results, so they need nothing more. `+`, `-`, `*`, `-` before a value and `<<` on a narrower type are followed by a zero or sign extension of their width, which for `u32` is free, because an x86-64 instruction on 32-bit registers clears the upper half of its result, so a `u32` sum is one 32-bit `add`. A `u32` constant that does not fit a signed 32-bit number becomes the number of the 32-bit instruction itself, where an `i64` would need it loaded whole. Unsigned types compare with the unsigned conditions and divide with `div`. A conversion is one `movzx`, `movsx`, `movsxd` or 32-bit `mov`, or nothing when the canonical form already fits. Working a masked `i64` sum out in 32-bit instructions, under Operators in `docs/content/internals.md`, still applies to code that keeps masking by hand, and is what this representation does for every `u32`.

The readers are one load of their width with one bounds check, and a big-endian reader adds one `bswap`, or is one `movbe`. The compiler gives `core` the loads of 2, 4 and 8 bytes lowest first and `swap_bytes`, and `core` writes the readers and `to_le_bytes` and `to_be_bytes` on them.

## What changes in existing code

- `std/crypto/sha256` and the three `tasks/benchmarks/sha256_*` move to `u32`, read their input with `u32_be_at`, and drop every `& word_mask`.
- Every `byte_at` whose result takes part in `i64` arithmetic, such as the decimal parser in `core/bytes.qdx` and the decoders in `core/encoded.qdx`, converts it with `i64(...)`.
- `int_to_text`, `little_endian`, `big_endian` and the rotations with a width in their name are replaced across `core`, `std`, `compiler` and `tasks`.
- Every `int` in `core`, `std`, `compiler`, `tasks` and the docs is written `i64`, so the code the compiler and its library show agents uses one name.
- The language page, the library page and Generated code in `internals.md` describe the types, the conversions, the operators and the canonical form.

## Order of work

Each step is its own set of commits, with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed at the end, and a case for each rule it adds, named after the rule.

1. **Unification and defaulting** with `i64` as the only integer type. Number literals, `[]`, cases with no field to show their type arguments and untyped `let`s get unknown types solved inside each function, so `let items = []` followed by a use works today. The compile time of the compiler building `tasks` is measured before and after.
2. **The types.** Built.
3. **Built-ins.** Built, except that `byte` still takes an `i64` beside a `u8` and the rotations with a width in their name remain, until step 5 moves their callers.
4. **Closed traits and overflow.** The parser reads `trait name = A | B`, every member has the trait, an impl of it is refused, a function bounded by it is checked once per member and copied from that member's checked code, and an impl for its parameter becomes one impl per member. Then the built-ins `add_overflows`, `sub_overflows` and `mul_overflows`.
5. **`core`.** The trait `integer`, the impls for every trait above, `largest` and `smallest`, the checked and saturating operations, `try_into`, the readers, `to_le_bytes` and `to_be_bytes`, `to_text`, and `parse` made generic.
6. **Moving existing code.** `int` becomes `i64` across the tree, SHA-256 and its benchmarks move to `u32`, every `byte` takes a `u8`, and `int_to_text`, `little_endian`, `big_endian` and the old rotations go. The SHA-256 numbers in `performance.md` are measured again.
7. **The docs** of the language, the library and the internals, after which this file is deleted.

## Rejected

- **Stopping on overflow,** as Swift and Zig do in their safe builds. It catches overflow bugs where they happen, but every `+`, `-` and `*` would pay a test and a branch on a correct run, since x86-64 has no free trap for it, and requirement 3 rules that out. Code that needs to know asks with the checked operations.
- **Stopping on overflow in some builds only,** as Rust does in debug builds or a test build could. The same program would then behave one way under one build and another way under another, which requirement 4 rules out.
- **Separate `int` and `i64` types.** They would hold the same values, so every place they meet would need a conversion that can never change anything. Separating them only pays if `int` might one day mean something else, such as a number with no limit, and qdx's priorities point to a `bigint` in `std` for that instead.
- **`int` as the name the compiler prints.** It hides the width in exactly the messages sized types make common, and means 32 bits in C, Java and C# but 64 in Go and Swift, where `i64` means one thing everywhere.
- **Removing `>>>`.** On unsigned types it does what `>>` does, but on signed types it is the only shift with zeros coming in that needs no conversion.
- **Rotations with the width in their name beside the width-free ones.** Two forms of one operation, where the width-free one is what Rust does and the type already says the width.
- **Typing a literal only from where it is written,** as qdx types values today. `let x = 5` followed by a `u32` use would be an error that the reader can see the fix for, and the established method removes it.
- **A literal suffix such as `5u32`.** Unification types every literal that a use decides, and a `let` with a type covers the rest.
- **Constants with a written type,** `const mask: u32 = ...`, as in Rust. A constant would then need new syntax, and one written for `u32` could not serve as an `i64`, where a constant with no type of its own fits every use it fits, as Go's do.
- **A conversion or parser for each type,** such as `x.try_u32()` and `text.to_u32()`. Eight names for each job, where one generic `try_into` and one `parse` take their type from where their result goes.
- **A trait the compiler knows for operators on type parameters.** It would make the compiler know a library trait, where a closed trait is a general rule that `integer` is one use of.
- **Operators on a type parameter as calls by name to an `integer` trait with functions,** which the first version of this design chose. Literals and conversions in generic code would then need more named functions, such as `from_i64` beside `T(x)`, a literal that does not fit a type could only wrap or stop the program, and each operator would be a call until inlining removed it. A closed trait checks every member where the function is written and needs none of those names.
- **Checked operations written with comparisons,** as in `if (b >= 0 and a + b < a) ...`. Each width and sign needs its own reasoning, which is where such code goes wrong, where the processor's flag is exact for every width.
- **Checking a generic function only for the types it is used with,** as Zig and C++ templates do. An error would show at a distant call, and a member nobody has used yet would never be checked.
- **A minus sign that is part of the literal as it is read.** `x -1` would read as `x` followed by a literal, where folding a minus into the literal it applies to keeps the operator and fixes the fit.
- **`to_le_bytes` and `to_be_bytes` on `u8`.** They would do what `byte()` does, since one byte has no order.

## Sources

- Rust integer types, literal inference with `i32` as the default, `wrapping_`, `checked_` and `saturating_` operations and `try_from`: <https://doc.rust-lang.org/book/ch03-02-data-types.html>, <https://doc.rust-lang.org/std/primitive.u32.html>
- Rust's debug-only overflow checks and the `int` to `isize` renaming: <https://rust-lang.github.io/rfcs/0560-integer-overflow.html>, <https://rust-lang.github.io/rfcs/0544-rename-int-uint.html>
- Haskell's defaulting rules for number literals, section 4.3.4 of the report, as GHC's guide sums them up: <https://ghc.gitlab.haskell.org/ghc/doc/users_guide/exts/type_defaulting.html>
- Go's conversions between integer types: <https://go.dev/ref/spec#Conversions>
- Swift's overflow operators: <https://docs.swift.org/swift-book/documentation/the-swift-programming-language/advancedoperators/>
- The binary search overflow in the Java library: <https://research.google/blog/extra-extra-read-all-about-it-nearly-all-binary-searches-and-mergesorts-are-broken/>
- Milner, A theory of type polymorphism in programming, JCSS 1978, and Damas and Milner, Principal type-schemes for functional programs, POPL 1982, on Hindley-Milner type inference
