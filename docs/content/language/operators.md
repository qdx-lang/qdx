---
title: Operators
weight: 4
---

From loosest to tightest:

| Operators | Operands | Result |
| --- | --- | --- |
| `or` | `bool` | `bool` |
| `and` | `bool` | `bool` |
| `not` | `bool` | `bool` |
| `==` `!=` | two values of one type that can be [compared]({{< relref "/language/operators#comparing-values" >}}) | `bool` |
| `<` `<=` `>` `>=` | two values of one type that has an [order]({{< relref "/language/operators#comparing-values" >}}) | `bool` |
| `&` `\|` `^` `<<` `>>` `>>>` | two integers or SIMD vectors of one type (16-, 32- and 64-bit lanes for shifts), or for a shift any integer count | the type of the left side |
| `+` `-` | two integers, floats or SIMD vectors of one type | that type |
| `++` | two `string`s, two `bytes`, two lists of one type, or two `Vec`s of one type | the same |
| `*` `/` `%` | two integers of one type (and `*` and `/` on floats, and `*` on 16- and 32-bit SIMD vectors) | that type |
| `-` `~` before a value | an integer (and `-` on a float, and `~` on a SIMD vector) | its type |
| `.field`, `.0`, `?` | a record, a tuple, or a `Result` or `Option` | the field's or element's type, or its unwrapped value |

The operands listed are those the machine handles, and any other type takes an operator other than `++`, `and`, `or` and `not` from an `impl` in `std/ops`, as [other types](#operators-on-other-types) describes. The six comparisons share one level and do not chain, so an expression holds at most one without parentheses. `+`, `-` and `++` share one level. Arithmetic groups from left to right. `.field`, calls and `?` share the tightest level and group from left to right, as in `read_file@std/os(path)?.len()`. `and` and `or` skip their right side when the left side already decides the result.

`/` rounds toward zero and `%` has the sign of its left side. Dividing by zero stops the program, and the smallest value of a signed type divided by -1 gives itself. An unsigned type compares by its unsigned value.

On floats, `/` gives the nearest value to the exact quotient. Dividing by zero, and a result of `+`, `-`, `*` or `/` too large for the type, stop the program, as [floating-point types]({{< relref "/language/types#floating-point-types" >}}) describes.

The bit operators work on the bits of their type's width:

| Operator | Result |
| --- | --- |
| `a & b` | each bit set in both |
| `a \| b` | each bit set in either |
| `a ^ b` | each bit set in exactly one |
| `~a` | each bit flipped, the same as `a ^ -1` |
| `a << n` | the bits moved left by `n`, with zeros coming in: `a` times 2 to the `n`, wrapped |
| `a >> n` | the bits moved right by `n`, with copies of the sign bit coming in: `a` divided by 2 to the `n`, rounded down |
| `a >>> n` | the bits moved right by `n`, with zeros coming in |

`>>` brings in zeros for an unsigned type. A shift takes its count modulo the width of `a`, or of a lane of a vector, so on an `i64` a count of 64 shifts by 0 and one of 65 by 1. A count written as a number or a constant is refused when it is not from 0 to the width less one, since such a count is a mistake. Code that can reach the full width handles it on its own, as in `if n < 64 { x >> n } else { 0 }` for an unsigned `x`.

A bit operator has no order with arithmetic or with a different bit operator, so mixing them needs parentheses: `(x >> 4) & 15`, not `x >> 4 & 15`. `&`, `|` and `^` chain with themselves, as in `a | b | c`, and group from the left. Shifts do not chain. Comparisons come after all of them, so `x & 1 == 0` is `(x & 1) == 0`.

```qdx
fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count((12 & 10) == 8) + count((12 | 10) == 14) + count((12 ^ 10) == 6) + count(~0 == -1)
    + count(1 << 63 < 0) + count(-7 >> 1 == -4) + count(-1 >>> 60 == 15) + count(0xff == 255)
}
```

```status
8
```

```qdx
fn main() -> i64 { 2 + 3 * 4 - 10 / 4 - 7 % 4 }
```

```status
9
```

```qdx
fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count(1 < 2 and not (2 < 1)) + count(false or 3 >= 3) + count(true != false)
}
```

```status
3
```

## Comparing values

`==` and `!=` ask whether two values are the same, and `<`, `<=`, `>` and `>=` put them in order. When the machine compares them, both sides have one type. On any other type the right side chooses the `impl`, and when the left side's type has only one, the right side takes that `impl`'s type, so `items == []` needs nothing more.

| Type | Same when | Order |
| --- | --- | --- |
| an integer type | Same number | By value (unsigned for `u8` to `u64`) |
| a float type | Same number, with `0.0` and `-0.0` the same | By value |
| `bool` | Same value | None |
| `string`, `bytes` | Same bytes | Byte by byte, each a value from 0 to 255. A shorter run that starts the longer one comes first, so `"ab" < "abc"` and `"ab" < "b"`. |
| a record or tuple | Every field or element is the same | Field by field, in declared order |
| a union, list or `Vec` | Same case and every field is the same | By case, in declared order, then field by field. For a list or `Vec`, item by item, with a shorter one that starts the longer one first. |
| a SIMD vector | Every lane is the same | None |
| a function value | Same code hash (and same captured values for a closure) | By code hash, then captured values |
| an [opaque type]({{< relref "/language/modules#opaque-types" >}}) | Through its view, if it gives one | Through its view, if it gives `ordered as` |

A record, union or list can be compared when all its field types can be, and has an order when all its field types have one. A value is never compared by its address in memory, so two records made apart with the same fields are equal. Comparing two values takes time that grows with the part they share.

Integer and float types, `bool`, `string`, `char` and `bytes` are compared by the machine. Every other type is compared through the traits `Equal` and `Order` in `std/ops`, as [other types](#operators-on-other-types) below describes: `a == b` is `a.equals(b)`, `a != b` is `not a.equals(b)`, and `a < b` is `a.order(b) < 0`. `==` never falls back to `order`, so a type parameter declared only `Order` has no `==`. The two traits give `equals` and `order` to every record and union whose fields have them, by derived bodies, and a directory can write its own `impl` for one of its types instead. In a generic function, each comparison on a type parameter is worked out for the type it is copied for, so comparing `i64` keys in a generic map costs the same machine comparison as it does anywhere else. A derived comparison follows a field of the same type in its last position in constant stack, as the `tail` of a list, and any other such field uses stack, which grows as needed.

```qdx
#[derive(Order)]
record Point { x: i64, y: i64 }

fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count(Point(x: 1, y: 9) == Point(x: 1, y: 9)) + count(Point(x: 1, y: 9) < Point(x: 2, y: 0))
    + count([1, 2] < [1, 3]) + count([1] < [1, 2])
}
```

```status
4
```

`++` appends strings, bytes, lists or `Vec`s. For a `string` or `bytes`, `a ++ b` is the bytes of `a` followed by the bytes of `b`. It sits on the same level as `+` and `-`, and nothing is converted automatically, so a number goes through `to_text` first. A chain such as `a ++ b ++ c` is allocated in one piece, evaluating its parts left to right and copying each once into a single block.

```qdx
fn main() -> i64 {
  let x = 7;
  print("x is {}", x)
}
```

```output
x is 7
```

## Operators on other types

The machine handles every operator on integers, floats and SIMD vectors that they take, and the comparisons on `bool`, `char`, `bytes` and `string`. Any other operator calls a function of a trait in `std/ops`, with its left side first, and chooses the `impl` by the types of its two sides. So `-` on a `bool` and `+` on a `pointer` are refused because neither has an `impl`.

| Operator | Trait | Function |
| --- | --- | --- |
| `a == b`, `a != b` | `Equal[R = self]` | `equals(self, other: R) -> bool` |
| `a < b`, `a <= b`, `a > b`, `a >= b` | `Order[R = self]` | `order(self, other: R) -> i64` |
| `a + b` | `Add[R = self, out O = self]` | `add(self, other: R) -> O` |
| `a - b` | `Subtract[R = self, out O = self]` | `sub(self, other: R) -> O` |
| `a * b` | `Multiply[R = self, out O = self]` | `mul(self, other: R) -> O` |
| `a / b` | `Divide[R = self, out O = self]` | `div(self, other: R) -> O` |
| `a % b` | `Remainder[R = self, out O = self]` | `rem(self, other: R) -> O` |
| `-a` | `Negate[out O = self]` | `neg(self) -> O` |
| `a & b` | `BitAnd[R = self, out O = self]` | `bit_and(self, other: R) -> O` |
| `a \| b` | `BitOr[R = self, out O = self]` | `bit_or(self, other: R) -> O` |
| `a ^ b` | `BitXor[R = self, out O = self]` | `bit_xor(self, other: R) -> O` |
| `~a` | `BitNot[out O = self]` | `bit_not(self) -> O` |
| `a << b` | `ShiftLeft[R = i64, out O = self]` | `shift_left(self, other: R) -> O` |
| `a >> b` | `ShiftRight[R = i64, out O = self]` | `shift_right(self, other: R) -> O` |
| `a >>> b` | `ShiftRightZero[R = i64, out O = self]` | `shift_right_zero(self, other: R) -> O` |

The result has the type of the trait's output, so `Instant - Instant` can give a `Duration` and `Vector * f64` a `Vector` beside `Vector * Vector` giving an `f64`. A type gets arithmetic only from an `impl` its directory writes, since adding two values field by field is right for a vector and wrong for an `Instant`, while `Equal` and `Order` are derived from the fields. An operator on a type parameter takes the `impl` its constraint names, as in `T: Add`, and `std/ops` gives the machine types their `impl`s, so a function with `T: Add` takes `i64` as well as a library number. A closed trait such as `T: Integer` keeps each operator an instruction in every copy. `a.add(b)` and `a + b` call the same function. `++`, `and`, `or`, `not`, `?` and `.` cannot be given to another type.

When the right side fits no `impl` the operator is refused, and when it is a literal that fits more than one, it needs a type.

```qdx
record Instant { at: i64 }

record Duration { length: i64 }

impl Subtract[Instant, Duration] for Instant {
  fn sub(self: Instant, other: Instant) -> Duration { Duration(length: self.at - other.at) }
}

impl Add[Duration, Instant] for Instant {
  fn add(self: Instant, other: Duration) -> Instant { Instant(at: self.at + other.length) }
}

fn main() -> i64 {
  let gap = Instant(at: 9) - Instant(at: 4);
  (Instant(at: 1) + gap).at
}
```

```status
6
```
