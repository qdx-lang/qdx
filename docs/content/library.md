---
title: Library
weight: 5
---

This page lists the functions and types qdx comes with. Some are provided by the compiler. The language's vocabulary is in `core/` and the facts about the machine in `core/machine/`, while the standard libraries are in `std/` and under it, with Linux's own calls and numbers in `std/os/linux/`.

- **`core/`** is part of the language. It is ordinary qdx source added to every program, and its `pub` names are always written bare. A built-in's name cannot be declared again, but a `core` name can, in which case a program's own declaration wins in its directory.
- **The root of `std/`**, the files directly in it, holds everyday names that need the OS, such as `print`. Its `pub` names are written bare, like `core`'s, and it is read only when a program names one of them.
- **The directories under `std/` and `core/machine/`** are ordinary modules whose names carry their addresses, such as `read_file@std/io(path)`, `run_program@std/process(...)`, `data.sha256@std/crypto/sha256()` and `page_size@core/machine`. They are loaded only when a program addresses them.

What a library's files declare without `pub` is private to its directory.

A function whose first parameter is the value it works on is called with a dot, and its row shows it that way: `text.starts_at(part: bytes, at: i64)` is called as `"qdx".starts_at("d", 1)`. Every other function is called with its arguments in brackets, as its row shows. See [calls with `self`]({{< relref "language#calls-with-self" >}}).

## Built in

Provided by the compiler. No file is needed. Positions count from zero. A built-in that "stops the program" writes the file, line and column of the call and the message to standard error, and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `halt(status: i64)` | `never` | Ends the program with that exit status. | |
| `raw_stop(message: bytes)` | `never` | Writes `message` to standard error and exits with status 1. | |
| `expect(holds: bool)` | `i64` | Returns 0 if `holds` is true. Otherwise stops the program with `expect: the condition is false`. | |
| `b.len()` | `i64` | The number of bytes in `b`. Given a `vec`, the number of its items. Given a list, the number of its items. | For a list, grows with its length. |
| `empty_vec[T]()` | `vec[T]` | An empty dynamic array of `T`. | Allocates nothing. |
| `vec_with_capacity[T](cap: i64)` | `vec[T]` | An empty dynamic array with space reserved for `cap` items. Stops if `cap` is negative. | One allocation. |
| `v.vec_at(index: i64)` | `T` | The item of `v` at `index`. Stops if `index` is outside `v`. | One load and one bounds check. |
| `v.vec_with_at(index: i64, value: T)` | `vec[T]` | A `vec` with `value` at `index`. Stops if `index` is outside `v`. | |
| `v.vec_pushed(value: T)` | `vec[T]` | A `vec` with `value` appended at the end. | |
| `v.vec_truncated(new_len: i64)` | `vec[T]` | A `vec` shortened to `new_len` items. Stops if `new_len` is outside `0..len`. | |
| `heap_size()` | `i64` | The number of bytes the program's values take on the heap now. 0 when `main` starts. | |
| `opaque[T](value: T)` | `T` | `value` unchanged. The compiler assumes nothing about what comes out, so it cannot work the result out while compiling, call a function value it hides directly, or remove the work that made `value`. `std/bench` uses it to keep a measured body from being optimized away. | A push and a pop, or one vector move. |
| `value.byte()` | `bytes` | One byte holding the `u8` `value`. | |
| `b.byte_at(index: i64)` | `u8` | The byte of `b` at `index`. Stops the program if `index` is outside `b`. | |
| `b.u16_le_at(index: i64)`, `b.u32_le_at(index: i64)`, `b.u64_le_at(index: i64)` | `u16`, `u32`, `u64` | The number in the 2, 4 or 8 bytes of `b` from `index`, lowest byte first. Stops the program if any of them is outside `b`. | One load and one bounds check. |
| `b.slice(start: i64, end: i64)` | `bytes` | The bytes of `b` from `start` up to, not including, `end`. Stops the program if the range is outside `b`. | Copies the range. |
| `raw_arg_count()` | `i64` | The number of command-line arguments, counting the program's own name. It is reached only through an `extern qdx` block that names a capability, as `core` declares it under `arguments` for `arg_count`, which programs call. | |
| `no_entity()` | `entity` | A handle that matches no entity in any world. See [worlds]({{< relref "engine#worlds" >}}). | |
| `x.rotate_right(count: i64)` | the type of `x` | The bits of `x` rotated right by `count` modulo the width of its type, so a `u32` rotates 32 bits and a `u64` 64. | One instruction, or two for a signed type narrower than 64 bits. |
| `x.rotate_left(count: i64)` | the type of `x` | The bits of `x` rotated left by `count` modulo the width of its type. | As `rotate_right`. |
| `a.add_overflows(b)`, `a.sub_overflows(b)`, `a.mul_overflows(b)` | `bool` | Whether `a + b`, `a - b` or `a * b` would wrap in the type of `a` and `b`, which must be the same integer type. | The operation in that width and a read of the processor's flag. |
| `x.swap_bytes()` | the type of `x` | The bytes of `x` in reverse order, for every integer type from 16 bits up. | As `rotate_right`. |
| `x.compare_with(y)` | `i64` | -1, 0 or 1 as `x` is less than, equal to or greater than `y`, both of one integer type, comparing an unsigned type by its unsigned value. The `order` of every integer type is written with it. | One comparison. |
| `b.compare_with(other: bytes)` | `i64` | -1, 0 or 1 as the bytes `b` sort before, equal or after `other`, byte by byte and then by length. The `order` of `bytes` is written with it. | Grows with the common length. |
| `raw_arg(index: i64)` | `bytes` | The argument at `index`. `raw_arg(0)` is the program's name. Stops the program, naming the place, if `index` is outside the arguments. It is reached only through an `extern qdx` block, as `core` declares it for `arg`, which programs call. | Copies the argument. |
| `embed(path: bytes)` | `bytes` | The contents of the file at `path`, read when the program is compiled. Only in a [constant]({{< relref "language#constants" >}}). | |
| `u8x32_splat(v)` .. `i64x4_splat(v)` | `u8x32` .. `i64x4` | A 256-bit SIMD vector with every lane set to `v`. | One broadcast. |
| `b.u8x32_le_at(offset: i64)` .. `b.i64x4_le_at(offset: i64)` | `u8x32` .. `i64x4` | 32 bytes loaded little-endian from `b` at `offset`. Stops if outside `b`. | One `vmovdqu` and bounds check. |
| `v.to_bytes()` | `bytes` | A 32-byte `bytes` copy of `v` in little-endian lane order. | One 32-byte allocation. |
| `v.lane(index: i64)` | lane type | The scalar element at `index`. Stops if `index` is outside the vector. | |
| `v.as_u8x32()` .. `v.as_i64x4()` | target vector type | Zero-cost `as_` bitcast between any two 256-bit SIMD vector types (`as_u8x32`, `as_i8x32`, `as_u16x16`, `as_i16x16`, `as_u32x8`, `as_i32x8`, `as_u64x4`, `as_i64x4`). | Zero instructions. |
| `a.andn(b)` | same vector | Bitwise `(~a) & b` across all 256 bits. | One `vpandn`. |
| `a.cmpeq(b)`, `a.cmpgt(b)` | same vector | Lane-wise equality or greater-than mask (all 1s per true lane, 0 per false lane). | |
| `v.movemask()` | `u32` | 32-bit mask built from the most significant bit of each byte of `v`. | One `vpmovmskb`. |
| `v.simd_shl(n)`, `v.simd_shr(n)`, `v.simd_shr_zero(n)` | same vector | Lane-wise shifts on 16/32/64-bit SIMD vectors (also written `<<`, `>>`, `>>>`). | |
| `v.rotate_right(count: i64)` | same vector | Lane-wise right rotation on 32-bit and 64-bit SIMD vectors (`u32x8`, `i32x8`, `u64x4`, `i64x4`). | |
| `v.shuffle_bytes(mask)` | same vector | In-lane 16-byte lookup/shuffle using `mask` (`vpshufb`). | One `vpshufb`. |
| `a.unpack_lo32(b)`, `a.unpack_hi32(b)`, `a.unpack_lo64(b)`, `a.unpack_hi64(b)` | same vector | Interleave low or high 32-bit or 64-bit lanes within each 128-bit half. | One `vpunpck*`. |
| `a.permute_lo128(b)`, `a.permute_hi128(b)` | same vector | Combine the low (`0x20`) or high (`0x31`) 128-bit halves of `a` and `b`. | One `vperm2i128`. |

```qdx
fn main() -> i64 { i64("abc".byte_at(3)) }
```

```stops
1:30: error: byte_at: index is outside the bytes
```

## Dynamic arrays

In `core/vec.qdx`. `vec[T]` is an immutable contiguous array with O(1) indexing, built on `empty_vec`, `vec_with_capacity`, `len`, `vec_at`, `vec_with_at`, `vec_pushed` and `vec_truncated`. `vec[T]` implements `equatable`, `ordered`, `hashed`, `shown`, `encoded`, `decoded` and `reported` when `T` does, and supports `++` through `appended`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `v.at(index: i64)` | `T` | The item at `index`. Stops if `index` is outside `v`. | One load and one bounds check. |
| `v.get(index: i64)` | `maybe[T]` | `found` with the item at `index`, or `missing()` outside `v`. | |
| `v.with_at(index: i64, value: T)` | `vec[T]` | A `vec` with `value` at `index`. Stops if `index` is outside `v`. | |
| `v.pushed(value: T)` | `vec[T]` | A `vec` with `value` appended at the end. | |
| `v.truncated(new_len: i64)` | `vec[T]` | A `vec` shortened to `new_len` items. Stops if `new_len` is outside `0..len`. | |
| `v.pop()` | `vec_pop[T]` | `vec_empty()` when empty, or `vec_item(value, rest)` with the last item and the shortened `vec`. | |
| `v.last()` | `maybe[T]` | `found` with the last item, or `missing()` when empty. | |
| `v.is_empty()` | `bool` | Whether `v.len() == 0`. | |
| `v.cleared()` | `vec[T]` | An empty `vec` (`v.truncated(0)`). | |
| `v.without_last()` | `vec[T]` | `v` without its last item. Stops when empty. | |
| `v.sliced(start: i64, end: i64)` | `vec[T]` | A new `vec` with items from `start` up to `end`. Stops if outside `v`. | Copies the range. |
| `v.appended(back: vec[T])` | `vec[T]` | `v` followed by `back` (also written `v ++ back`). | |
| `items.to_vec()`, `v.to_list()` | `vec[T]`, `list[T]` | Convert between `list[T]` and `vec[T]`. | Linear. |
| `v.reversed()` | `vec[T]` | The items of `v` in reverse order. | |
| `v.contains(item: T)` | `bool` | Whether `item` appears in `v`, for `T: equatable`. | |
| `v.mapped(f: fn(T) -> U)` | `vec[U]` | Each item transformed by `f`. | |
| `v.filtered(keep: fn(T) -> bool)` | `vec[T]` | Items for which `keep` is true. | |
| `v.folded(start: S, step: fn(S, T) -> S)` | `S` | Reduces `v` from left to right. | |
| `v.any(holds: fn(T) -> bool)`, `v.all(holds: fn(T) -> bool)` | `bool` | Whether any or every item satisfies `holds`. | |
| `v.first_where(holds: fn(T) -> bool)` | `maybe[T]` | The first item satisfying `holds`, or `missing()`. | |
| `v.sorted()`, `v.sorted_by(key: fn(T) -> K)` | `vec[T]` | Stable merge sort by item order or by `key`. | O(n log n). |

## SIMD vectors

In `core/simd.qdx`. The closed trait `simd` covers all eight 256-bit integer vector types (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`), implementing `equatable`, `shown`, `hashed` and `reported`.

| Function | Result | Meaning |
| --- | --- | --- |
| `u32x8_from(a0..a7)`, `i32x8_from(a0..a7)` | `u32x8`, `i32x8` | Pack 8 scalar 32-bit lanes into a 256-bit vector. |
| `u64x4_from(a0..a3)`, `i64x4_from(a0..a3)` | `u64x4`, `i64x4` | Pack 4 scalar 64-bit lanes into a 256-bit vector. |

## Bytes

In `core/bytes.qdx`, built on the built-ins `byte`, `byte_at` and `slice` and the operators `++`, `==` and `<`. Positions count from zero. A function that "stops the program" writes a message to standard error and exits with status 1.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `text.starts_at(part: bytes, at: i64)` | `bool` | Whether `part` appears in `text` at position `at`. | |
| `text.ends_with(ending: bytes)` | `bool` | Whether `text` ends with `ending`. | |
| `text.contains(part: bytes)` | `bool` | Whether `part` appears anywhere in `text`. | Up to length of `text` times length of `part`. |
| `text.index_of_byte(wanted: u8, from: i64)` | `i64` | The first position at or after `from` holding the byte `wanted`. The length of `text` if there is none. | |
| `text.with_byte_replaced(old: u8, new: u8)` | `bytes` | A copy with every byte `old` changed to `new`. | Copies `text`. |
| `data.hex_of()` | `bytes` | Two lower-case hexadecimal digits for each byte, as published digests are written. | Twice the length of `data`. |
| `text.quoted()` | `bytes` | `text` as a bytes literal: between double quotes, with `\n`, `\t`, `\\`, `\"`, and `\x` and two lower-case digits for any other byte outside printable ASCII. | |

```qdx
fn shown(holds: bool) -> bytes { if holds { "true" } else { "false" } }

fn main() -> i64 {
  print("hex_of: " ++ "\x01\x02".hex_of() ++ "\n");
  print("quoted: " ++ "a\tb\x01".quoted() ++ "\n");
  print("slice: " ++ "hello".slice(1, 4) ++ "\n");
  print("byte_at: " ++ i64("A".byte_at(0)).to_text() ++ "\n");
  print("byte: " ++ 65.byte() ++ "\n");
  print("contains: " ++ shown("hello".contains("ell")) ++ "\n");
  print("ends_with: " ++ shown("game.qdx".ends_with(".qdx")) ++ "\n");
  print("index_of_byte: " ++ "a=b".index_of_byte('=', 0).to_text() ++ "\n");
  print("to_text: " ++ (-45).to_text() ++ "\n");
  print("parse: " ++ ("120".parse().unwrap() + 3).to_text() ++ "\n");
  print("with_byte_replaced: " ++ "a-b-c".with_byte_replaced('-', '+') ++ "\n")
}
```

```output
hex_of: 0102
quoted: "a\tb\x01"
slice: ell
byte_at: 65
byte: A
contains: true
ends_with: true
index_of_byte: 1
to_text: -45
parse: 123
with_byte_replaced: a+b+c
```

## Integers

In `core/integer.qdx`. `integer` is the [closed trait]({{< relref "language#closed-traits" >}}) `u8 | u16 | u32 | u64 | i8 | i16 | i32 | i64`, and each function below is written once over it, so it works for every integer type and its checked copy for one type is that type's own code. Every integer type has `equatable`, `ordered`, `shown`, `hashed`, `encoded` and `decoded`, and `encode` writes as many bytes as the type is wide, lowest first.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `largest[T]()`, `smallest[T]()` | `T` | The largest and smallest value of the integer type `T`. | A few instructions. |
| `a.checked_add(b)`, `a.checked_sub(b)`, `a.checked_mul(b)` | `maybe[T]` | `found` with the result, or `missing()` where the operator would wrap. | One overflow check. |
| `a.saturating_add(b)`, `a.saturating_sub(b)`, `a.saturating_mul(b)` | `T` | The result, or the largest or smallest value of `T` where the operator would wrap. | One overflow check. |
| `x.try_into()` | `maybe[U]` | `found` with `x` as the integer type `U` its result goes to, or `missing()` when the value does not fit `U`. | Two conversions and two comparisons. |
| `x.to_text()` | `bytes` | `x` in decimal, with `-` in front if negative. | |
| `text.parse()` | `result[T, parse_error]` | The number written in `text` as decimal digits, as the integer type `T` its result goes to, or `i64` when nothing says. A `-` in front is allowed for a signed type. Gives `parse_error`: `empty()`, `invalid_digit(at: i64)`, `too_large()` or `too_small()`, the last two meaning outside the range of `T`. | |
| `x.to_le_bytes()`, `x.to_be_bytes()` | `bytes` | The bytes of `x`, as many as its type is wide, lowest first or highest first, for every type from 16 bits up. | |
| `b.u16_be_at(index: i64)`, `b.u32_be_at(index: i64)`, `b.u64_be_at(index: i64)` | `u16`, `u32`, `u64` | The number in the bytes of `b` from `index`, highest byte first, as network formats and SHA-256 write numbers. | One load, one bounds check and one byte swap. |
| `b.i16_le_at(index: i64)`, `b.i32_le_at(index: i64)`, `b.i64_le_at(index: i64)`, `b.i16_be_at(index: i64)`, `b.i32_be_at(index: i64)`, `b.i64_be_at(index: i64)` | `i16`, `i32`, `i64` | The signed number in the bytes of `b` from `index`, lowest or highest byte first. | As the unsigned readers. |

```qdx
fn main() -> i64 {
  let small: u8 = 250;
  let wide: i64 = 300;
  let fitted: maybe[u8] = wide.try_into();
  let port: u16 = "8080".parse().unwrap();
  let word: u32 = 0x01020304;
  print("largest: " ++ largest[u16]().to_text() ++ "\n");
  print("checked_add: " ++ small.checked_add(10).show() ++ "\n");
  print("saturating_add: " ++ small.saturating_add(10).to_text() ++ "\n");
  print("try_into: " ++ fitted.show() ++ "\n");
  print("parse: " ++ port.to_text() ++ "\n");
  print("to_be_bytes: " ++ word.to_be_bytes().hex_of() ++ "\n");
  print("u32_be_at: " ++ "\x01\x02\x03\x04".u32_be_at(0).to_text() ++ "\n");
  0
}
```

```output
largest: 65535
checked_add: missing()
saturating_add: 255
try_into: missing()
parse: 8080
to_be_bytes: 01020304
u32_be_at: 16909060
```

## Comparison

In `core/compare.qdx`. The traits `equatable` and `ordered` give `==`, `!=`, `<`, `<=`, `>` and `>=` to records and unions by deriving `equals` and `order` from their cases and fields. Every integer type, `bool`, `bytes` and `entity` have `impl`s built on the machine comparisons.

```text
pub trait equatable {
  fn equals(self, other: self) -> bool derived { ... }
}

pub trait ordered {
  fn order(self, other: self) -> i64 derived { ... }
}
```

## Hashing

In `core/hashed.qdx`, the trait `hasher` names what a hash state does, without choosing an algorithm, and the trait `hashed` feeds any value into any `H: hasher`.

```text
pub trait hasher {
  fn mixed(self, value: i64) -> self
  fn mixed_bytes(self, data: bytes) -> self
}

pub trait hashed {
  fn hash[H: hasher](self, state: H) -> H derived { ... }
}
```

Every integer type, `bool` and `bytes` have `hashed`, and a record or union derives it by taking its case index and then each field in order, so two values hash alike only when they are equal. `entity` has no `impl`, because a handle only means something inside its world.

In `std/crypto/sha256/sha256.qdx`, SHA-256 provides one-shot hashing and a `digest@std/crypto/sha256` state with an `impl hasher`. Because `digest` is declared in `std/crypto/sha256`, `.finished()` is found by its type and takes no address, and `.mixed()` and `.mixed_bytes()` come from `hasher`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `data.sha256@std/crypto/sha256()` | `bytes` | The 32-byte SHA-256 digest of the bytes `data`, as FIPS 180-4 defines it. | Proportional to the length of `data`. |
| `sha256_start@std/crypto/sha256()` | `digest@std/crypto/sha256` | A SHA-256 hash state that has taken nothing yet. | |
| `d.mixed(value: i64)` | `digest@std/crypto/sha256` | `d` after taking the 8 bytes of `value`, lowest first. | |
| `d.mixed_bytes(data: bytes)` | `digest@std/crypto/sha256` | `d` after taking the length of `data` as an `i64`, then `data`. | Proportional to the length of `data`. |
| `d.finished()` | `bytes` | The 32-byte SHA-256 of everything `d` took. | |

A digest is compared with a published one as hexadecimal text:

```qdx
fn main() -> i64 {
  print("abc".sha256@std/crypto/sha256().hex_of() ++ "\n")
}
```

```output
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
```

Any `hashed` value feeds into a chosen algorithm the same way:

```qdx
fn main() -> i64 {
  let a = [1, 2].hash(sha256_start@std/crypto/sha256()).finished();
  let b = [2, 1].hash(sha256_start@std/crypto/sha256()).finished();
  if a != b and found(value: "a").hash(sha256_start@std/crypto/sha256()).finished()
      == found(value: "a").hash(sha256_start@std/crypto/sha256()).finished() { 0 } else { 1 }
}
```

```status
0
```

In `std/crypto/blake3/blake3.qdx`, BLAKE3 provides the same one-shot and `hasher` interface with a 32-byte digest and a `digest@std/crypto/blake3` state:

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `data.blake3@std/crypto/blake3()` | `bytes` | The 32-byte BLAKE3 digest of the bytes `data`. | Proportional to the length of `data`. |
| `blake3_start@std/crypto/blake3()` | `digest@std/crypto/blake3` | A BLAKE3 hash state that has taken nothing yet. | |
| `d.mixed(value: i64)` | `digest@std/crypto/blake3` | `d` after taking the 8 bytes of `value`, lowest first. | |
| `d.mixed_bytes(data: bytes)` | `digest@std/crypto/blake3` | `d` after taking the length of `data` as an `i64`, then `data`. | Proportional to the length of `data`. |
| `d.finished()` | `bytes` | The 32-byte BLAKE3 of everything `d` took. | |

```qdx
fn main() -> i64 {
  print("abc".blake3@std/crypto/blake3().hex_of() ++ "\n")
}
```

```output
6437b3ac38465133ffb63b75273a8db548c558465d79db03fd359c6cd5bd9d85
```

## Showing

In `core/shown.qdx`. The trait `shown` writes any value the way it would be written in source, as `found(value: [1, 2])`. Every integer type, `bool` and `bytes` have it, a list shows as `[...]`, and a record or union derives it from its fields. A map shows as its entries.

```text
pub trait shown {
  fn show(self) -> bytes derived { ... }
}
```

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 {
  print([found(value: point(x: 1, y: -2)), missing()].show() ++ " " ++ "tab\t".show() ++ "\n")
}
```

```output
[found(value: point(x: 1, y: -2)), missing()] "tab\t"
```

## Encoding

In `core/encoded.qdx`. The traits `encoded` and `decoded` turn a value into bytes and back. Every integer type writes as many bytes as it is wide, lowest first, a `bool` is one byte, and `bytes` and a list give their length first. A record or union derives both from its case index and fields, and a map is written as its entries, so the bytes are the same on every machine and in every build.

```text
pub trait encoded {
  fn encode(self, out: bytes) -> bytes derived { ... }
}

pub trait decoded {
  fn decode(input: bytes) -> result[part[self, bytes], decode_error] derived { ... }
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `value.encoded_value()` | `bytes` | `value.encode("")`, for any `T: encoded`. |
| `data.decoded_value[T]()` | `result[T, decode_error]` | The value `data` encodes, for any `T: decoded`, or the `decode_error` that stopped it. |

A `decode_error` is `unexpected_end()` when the bytes run out, `invalid_bool(byte: u8)` for a `bool` byte other than 0 or 1, and `unknown_case(type_name: bytes, index: i64)` for a case index the type does not have. `negative_length(length: i64)` comes from a length below zero, `trailing_bytes(count: i64)` from bytes left after the value, and `unknown_function(hash: bytes)` from a [function value](#function-values) whose code the program does not hold.

```qdx
union move { step(dx: i64, dy: i64), wait() }

fn main() -> i64 {
  let moves = [step(dx: 1, dy: -1), wait()];
  if moves.encoded_value().decoded_value[list[move]]() == ok(value: moves) { 0 } else { 1 }
}
```

```status
0
```

## Function values

In `core/function.qdx`. The record `function` stands for every function type in an `impl`, so `impl shown for function` gives `show` to `fn(i64) -> i64` and every other [function type]({{< relref "language#function-values" >}}). It is opaque and never made. Its impls are written over the shape functions, and each function type used gets its own copy.

| Trait | For a function value or closure |
| --- | --- |
| `equatable`, `ordered` | Compares the values' places among the program's functions and closures of their type, which follow the order of their hashes, then compares any captured values in order, so two values are equal when their code and captures are. |
| `hashed` | Mixes the 32-byte hash of the code, then hashes any captured values in order. |
| `shown` | `fn#` and the first 8 bytes of the hash in hex for a plain function, as `fn#332ae74088cee6e2`, or `closure#` with the hash and captured values in parentheses for a closure. |
| `encoded`, `decoded` | Writes the 32-byte hash followed by any captured values. Reading finds the function or closure with that hash by a binary search over the program's functions of that type, rebuilds any captures, and gives `unknown_function(hash)` when there is none. |
| `reported` | Reports differences by code hash and captured values, treating a plain function as flat and walking a closure's captures when they differ. |

```qdx
fn double(n: i64) -> i64 { n * 2 }

fn main() -> i64 {
  let saved = double.encoded_value();
  match saved.decoded_value[fn(i64) -> i64]() {
    ok(f) => f(21),
    err(_) => 0
  }
}
```

```status
42
```

## Lists

In `core/list.qdx`. Declares the type `list[T]`, with its cases `nil` and `cons`, the record `part[V, S]` that `fold` and `build` carry their state in, and the functions on lists. List literals and `++` are written as [lists]({{< relref "language#lists" >}}) describes.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `items.len()` | `i64` | The number of items. | Grows with the length. |
| `items.appended(back: list[T])` | `list[T]` | The items followed by those of `back`, which `items ++ back` stands for. | Copies `items` and shares `back`, so it grows with the length of `items`. |
| `items.reversed()` | `list[T]` | The items in opposite order, for any item type `T`. | |
| `items.sorted()` | `list[T]` | The items stably ordered by `<`, for any [ordered]({{< relref "language#type-parameters" >}}) item type `T`. | Grows as $n \log n$. |
| `items.sorted_by(key: fn(T) -> K)` | `list[T]` | The items stably ordered by `key`, for any [ordered]({{< relref "language#type-parameters" >}}) key type `K`. | Grows as $n \log n$. |
| `items.mapped(f: fn(T) -> U)` | `list[U]` | The list of `f(item)` for each item, in order. | Constant stack, grows with the length. |
| `items.filtered(keep: fn(T) -> bool)` | `list[T]` | The items for which `keep` is true, in order. | Constant stack, grows with the length. |
| `items.folded(start: S, step: fn(S, T) -> S)` | `S` | `step` applied from left to right, starting from `start`. | Constant stack, grows with the length. |
| `items.any(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for some item. Stops at the first match. | Grows with the length. |
| `items.all(holds: fn(T) -> bool)` | `bool` | Whether `holds` is true for every item. Stops at the first mismatch. | Grows with the length. |
| `items.first_where(holds: fn(T) -> bool)` | `maybe[T]` | `found` with the first item for which `holds` is true, or `missing()`. | Grows with the length. |
| `items.joined(separator: bytes)` | `bytes` | The items of a `list[bytes]` in one run, with `separator` between each two. With `""` nothing goes between them. | Copies the total length once for each doubling of the item count. |
| `items.contains(item: T)` | `bool` | Whether some item equals `item`, for any [equatable]({{< relref "language#type-parameters" >}}) item type `T`. | Grows with the length. |
| `text.lines()` | `list[bytes]` | The bytes `text` split at each line end. A line end at the very end adds no empty item. | |

```qdx
fn main() -> i64 {
  let fruit = ["pear", "apple", "fig"];
  print("joined: " ++ fruit.joined(", ") ++ "\n");
  print("sorted: " ++ fruit.sorted().joined(", ") ++ "\n");
  print("reversed: " ++ fruit.reversed().joined(", ") ++ "\n");
  print("contains: " ++ bool_text(fruit.contains("fig")) ++ "\n");
  print("lines: " ++ "one\ntwo\n".lines().joined(" | ") ++ "\n")
}

fn bool_text(holds: bool) -> bytes { if holds { "true" } else { "false" } }
```

```output
joined: pear, apple, fig
sorted: apple, fig, pear
reversed: fig, apple, pear
contains: true
lines: one | two
```

## Results

In `core/result.qdx`. A value that is either a result or an error. A function that succeeds with nothing to return gives `result[(), E]` and `ok(value: ())`.

```text
union result[T, E] { ok(value: T), err(error: E) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `r.is_ok()` | `bool` | Whether `r` holds `ok`. |
| `r.is_err()` | `bool` | Whether `r` holds `err`. |
| `r.unwrap()` | `T` | The value of `ok`, or stops the program showing `E` (`E: shown`). |
| `r.unwrap_or(fallback: T)` | `T` | The value of `ok`, or `fallback` when `r` holds `err`. |
| `r.mapped(f: fn(T) -> U)` | `result[U, E]` | `ok` with `f(value)`, or the `err` unchanged. |
| `r.mapped_err(f: fn(E) -> F)` | `result[T, F]` | `err` with `f(error)`, or the `ok` unchanged. |

## Maybe

In `core/maybe.qdx`. A value that may be missing:

```text
union maybe[T] { missing(), found(value: T) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `m.unwrap()` | `T` | The value of `found`, or stops the program if `m` is `missing`. |
| `m.unwrap_or(fallback: T)` | `T` | The value of `found`, or `fallback` when `m` is `missing`. |
| `m.ok_or(error: E)` | `result[T, E]` | `ok` with the value of `m`, or `err` with `error` when `m` is `missing`. |
| `m.mapped(f: fn(T) -> U)` | `maybe[U]` | `found` with `f(value)`, or `missing()`. |

## Cases and notes

In `core/cases.qdx` and `core/note.qdx`, written over the [shape functions]({{< relref "language#derived-functions" >}}) and [notes]({{< relref "language#notes-and-refusals" >}}).

```text
pub union note_value { note_flag(), note_text(value: bytes), note_int(value: i64), note_bool(value: bool) }
pub record note { name: bytes, value: note_value }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `case_named[T](name: bytes)` | `maybe[i64]` | The number of the case of `T` called `name`, counted from 0, or `missing()` when `T` has none. A type that is not a union has one case, named after the type. | Grows with the number of cases. |
| `notes.has_note(name: bytes)` | `bool` | Whether `notes` (`list[note]`) contains a note named `name`. | Grows with the length. |
| `notes.note_of(name: bytes)` | `maybe[note_value]` | `found` with the first value for `name`, or `missing()`. | Grows with the length. |
| `notes.note_text_of(name: bytes)` | `maybe[bytes]` | `found` with the text value of the first `note_text` named `name`, or `missing()`. | Grows with the length. |
| `notes.note_int_of(name: bytes)` | `maybe[i64]` | `found` with the `i64` value of the first `note_int` named `name`, or `missing()`. | Grows with the length. |
| `notes.note_bool_of(name: bytes)` | `maybe[bool]` | `found` with the `bool` value of the first `note_bool` named `name`, or `missing()`. | Grows with the length. |

## Maps

In `core/map.qdx`. A map from keys to values, kept in key order as a balanced tree. The key type is [ordered]({{< relref "language#type-parameters" >}}). A map never changes. `with_entry` returns a new map and leaves the old one unchanged, sharing all entries except those on the path to the changed key.

`map[K, V]` is an [opaque type]({{< relref "language#opaque-types" >}}). No program outside `core` can inspect or construct its tree directly, so every map stays balanced. Two maps are equal when they hold the same entries, whatever order the entries went in, and they are ordered by their entries in key order. Comparing them takes time that grows with the entry count.

```text
pub record map_entry[K, V] { key: K, value: V }
```

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `empty_map()` | `map[K, V]` | A map with no entries. Its types come from where it stands, as in `let m: map[bytes, i64] = empty_map();`. | |
| `m.map_entries()` | `list[map_entry[K, V]]` | Every entry, in key order. Maps compare as this list does. | Grows with the entry count. |
| `m.with_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value`, replacing any value it held. | Grows with the logarithm of the entry count. |
| `m.with_first_entry(key: K, value: V)` | `map[K, V]` | `m` with `key` holding `value` if `key` held nothing, and `m` itself if it did. | Grows with the logarithm of the entry count. |
| `m.value_of(key: K)` | `maybe[V]` | The value `key` holds, or `missing()`. | Grows with the logarithm of the entry count. |
| `m.contains(key: K)` | `bool` | Whether `m` holds an entry for `key`. | Grows with the logarithm of the entry count. |
| `m.map_height()` | `i64` | The number of levels in the tree: 0 for an empty map, and at most about 1.44 times the base-2 logarithm of the entry count. It describes the tree, not the entries, so two equal maps can have different heights. It exists to check the balance. | |

```qdx
fn shown(self: maybe[i64]) -> bytes {
  match self {
    missing() => "none",
    found(value) => value.to_text()
  }
}

fn main() -> i64 {
  let empty: map[bytes, i64] = empty_map();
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

Standard output is in `std/output.qdx`, in the root of `std`, and stopping a program in `core/stop.qdx`. Both are written bare. `status_failure` is the exit status 1 that `panic` ends with. `io: ()` in `core/io.qdx` is the capability every function that reaches the OS needs, from `raw_kernel_call` up to `print`. `main` is given it and a test is not.

| Function | Result | Meaning |
| --- | --- | --- |
| `print(b: bytes)` | `i64` | Writes `b` to standard output. Returns 0. Adds no line end. |
| `put(value: u8)` | `u8` | Writes one byte to standard output. Returns `value`. |
| `panic(message: bytes)` | `never` | Writes `message` and a line end to standard error, then ends the program with status 1. |
| `print_error(b: bytes)` | `i64` | Writes `b` to standard error. Returns 0. Adds no line end. |

Files, directories and paths are in `std/io/io.qdx` and take the address `@std/io`. For `mode`, use `mode_plain@std/io` for an ordinary file and `mode_executable@std/io` for a program. Functions that fail return a `result` with `io_error@std/io`:

```text
pub union io_error {
  not_found(path: bytes), permission_denied(path: bytes), already_exists(path: bytes),
  not_a_directory(path: bytes), is_a_directory(path: bytes), no_space(path: bytes),
  other(path: bytes, code: i64)
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `read_file@std/io(path: bytes)` | `result[bytes, io_error@std/io]` | The whole content of a file. |
| `read_stdin@std/io()` | `result[bytes, io_error@std/io]` | All bytes from standard input until end of input. |
| `read_stdin_line@std/io()` | `result[maybe[bytes], io_error@std/io]` | The next line from standard input without its trailing `\n`, or `missing()` at end of input. |
| `write_file@std/io(path: bytes, content: bytes, mode: i64)` | `result[(), io_error@std/io]` | Replaces the file at `path` with `content`, with the given permissions. A device or a pipe at `path`, such as `/dev/null`, is written in place and kept. A directory gives `is_a_directory`. |
| `make_directory@std/io(path: bytes)` | `result[(), io_error@std/io]` | Creates a directory, giving `already_exists` if it exists. |
| `make_directories@std/io(path: bytes)` | `result[(), io_error@std/io]` | Creates a directory and every directory above it that is missing. Directories that already exist are left as they are, so making the same path twice succeeds. |
| `remove_tree@std/io(path: bytes)` | `result[(), io_error@std/io]` | Removes a file, or a directory with everything inside it. A path that does not exist is already removed, so it succeeds. |
| `file_names@std/io(directory: bytes)` | `result[list[bytes], io_error@std/io]` | The names in a directory, sorted, without `.` and `..`. |
| `stat_file@std/io(path: bytes)` | `result[file_stat@std/io, io_error@std/io]` | The size and modification time (`size`, `mtime_sec`, `mtime_nsec`) of a file or directory. |
| `rename_file@std/io(from: bytes, to: bytes)` | `result[(), io_error@std/io]` | Atomically renames `from` to `to`, replacing `to` if it exists. |
| `io_error_from@std/io(path: bytes, failure: os_failure@std/sys/fs)` | `io_error@std/io` | Names `path` in the `io_error` case that matches an OS failure. |
| `r.or_io_error@std/io(path: bytes)` | `result[T, io_error@std/io]` | Keeps the value of a `result[T, os_failure@std/sys/fs]`, or names `path` in the `io_error` for its failure. |
| `is_file@std/io(path: bytes)` | `bool` | Whether `path` can be opened for reading and is not a directory. |
| `is_directory@std/io(path: bytes)` | `bool` | Whether `path` can be opened as a directory. |
| `path.directory_part@std/io()` | `bytes` | The bytes `path` up to and including its last `/`. Empty if it has none. |
| `path.after_last_slash@std/io(index: i64)` | `i64` | The position after the last `/` before `index`. 0 if there is none. |

```qdx
fn shown(holds: bool) -> bytes { if holds { "true" } else { "false" } }

fn main() -> i64 {
  let path = "build/tests/library_page_note.txt";
  write_file@std/io(path, "kept\n", mode_plain@std/io).unwrap();
  print(read_file@std/io(path).unwrap());
  put("!".byte_at(0));
  print("\n");
  print("is_file: " ++ shown(is_file@std/io(path)) ++ "\n");
  print("is_directory: " ++ shown(is_directory@std/io(path.directory_part@std/io())) ++ "\n");
  print("directory_part: " ++ path.directory_part@std/io() ++ "\n");
  print("after_last_slash: " ++ path.slice(path.after_last_slash@std/io(path.len()), path.len()) ++ "\n")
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
fn main() -> i64 { panic("the sheet is empty") }
```

```stops
the sheet is empty
```

## Arguments and processes

The arguments a program was started with are in `core/arguments.qdx` and written bare. Both functions use the capability `arguments: ()`, which `main` is given and a test is not.

| Function | Result | Meaning |
| --- | --- | --- |
| `arg_count()` | `i64` | The number of command-line arguments, counting the program's own name. |
| `arg(index: i64)` | `bytes` | The argument at `index`. `arg(0)` is the program's name. Stops the program with `arg: index is outside the arguments` if `index` is outside them. |

The rest is in `std/process/process.qdx`. Every name here takes the address `@std/process`.

| Function | Result | Meaning |
| --- | --- | --- |
| `run_program@std/process(path: bytes, arguments: list[bytes], output_path: bytes, error_path: bytes)` | `result[i64, io_error@std/io]` | Runs another program and waits for it. Gives its exit status (or 128 plus the signal number if a signal ended it), or an `io_error` if starting fails, including in the child process after `fork`. |
| `image_of@std/process(code: bytes)` | `result[i64, io_error@std/io]` | Holds the bytes of an executable in memory and gives the file descriptor for it, which `run_image` and `exec_image` take, with no file written to disk. |
| `own_image@std/process()` | `result[i64, io_error@std/io]` | The file descriptor of this program's own executable, so it can run itself again. |
| `own_path@std/process()` | `result[bytes, io_error@std/io]` | The path of this program's own executable. |
| `own_id@std/process()` | `i64` | This program's process id, which no other running program shares. |
| `close_image@std/process(image: i64)` | `result[(), io_error@std/io]` | Closes an image once nothing will run it again. |
| `exec_image@std/process(image: i64, arguments: list[bytes])` | `io_error@std/io` | Replaces this program with the executable held in `image`, keeping the environment, so `arguments` start with the name the program sees as its own. It returns only when that fails, giving the reason. |
| `run_image@std/process(image: i64, arguments: list[bytes], directory: bytes, output_path: bytes, error_path: bytes)` | `result[run_outcome@std/process, io_error@std/io]` | Runs the executable held in the file descriptor `image`, inside `directory`, with an empty environment, and waits for it. Gives `exited(status)`, or `interrupted()` if this program received SIGINT or SIGTERM meanwhile. In that case the other program is sent SIGTERM and waited for, so one that handles it can report before it ends. |
| `run_image_timeout@std/process(image: i64, arguments: list[bytes], directory: bytes, output_path: bytes, error_path: bytes, timeout_ms: i64)` | `result[timed_outcome@std/process, io_error@std/io]` | Like `run_image`, and kills the child process with `SIGKILL` after `timeout_ms` milliseconds, giving `timed_exited(status)`, `timed_out()` or `timed_interrupted()`. |
| `run_program_measured@std/process(path: bytes, arguments: list[bytes], output_path: bytes, error_path: bytes)` | `result[program_usage@std/process, io_error@std/io]` | Runs another program as `run_program` does, and also gives the processor time it used, in its own code and in the kernel, in microseconds as the kernel counts them, and how many pages it touched for the first time. |

`run_program`, `run_image` and `run_program_measured` send the other program's standard output to the file `output_path` and its standard error to `error_path`, both named from where this program runs. An empty path leaves that stream where it is.

```text
union run_outcome { exited(status: i64), interrupted() }
union timed_outcome { timed_exited(status: i64), timed_out(), timed_interrupted() }
record program_usage { status: i64, cpu_microseconds: i64, minor_faults: i64 }
```

This program runs itself once more with an argument, and the second run stops with status 7.

```qdx
fn main() -> i64 {
  if arg_count() > 1 { halt(7) } else { run_program@std/process(arg(0), ["again"], "", "").unwrap() }
}
```

```status
7
```

## Command lines

In `std/cli/cli.qdx`. Declares the `command_line` trait (over `cli_field`, `cli_option_value` and `cli_scalar`) to derive argument parsing, `--help` output, three-line error messages with exit status 2, and compile-time declaration checks from an ordinary union (one case per subcommand) or record (single command). Fields and cases are configured with [notes]({{< relref "language#notes-and-refusals" >}}): `#[about = "..."]`, `#[help = "..."]`, `#[positional]`, `#[at_least_one]`, `#[after_dash]`, `#[short = "o"]`, `#[long = "..."]`, `#[default = ...]` and `#[value = "name"]` (which overrides the option's placeholder in usage and help text, such as `--save <name>`, instead of using the field name).

```text
pub union cli_outcome { cli_help(text: bytes), cli_error(text: bytes) }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `parsed_command@std/cli[T](program_name: bytes)` | `T` | Parses `arg(1)` onward into `T`. Prints `--help` and exits with 0, or prints an error and exits with 2. |
| `command_parsed@std/cli[T](program_name: bytes, arguments: list[bytes])` | `result[T, cli_outcome@std/cli]` | Pure parser for tests and tools. Returns the parsed command or `cli_help` / `cli_error`. |
| `help_text@std/cli[T](program_name: bytes)` | `bytes` | The formatted `--help` text for `T`. |
| `name.cli_spelling@std/cli()` | `bytes` | Converts underscores in `name` to hyphens. |
| `usage_line@std/cli[T](program_name: bytes, command: bytes)` | `bytes` | The `usage:` line of the command named `command`, or of the one command a record declares. |
| `refused_command_line@std/cli[T](program_name: bytes, command: bytes, problem: bytes, fix: bytes)` | `never` | Writes `error: ` and `problem`, then `fix`, then the command's usage line to standard error, and exits with 2, for a mistake found after parsing. |

`status_bad_command_line@std/cli` is 2, the status `parsed_command` exits with on a bad command line, for a program that finds a mistake in a value after parsing.

## Testing

In `core/report.qdx`, the trait `reported`, `report_file`, the `difference` and `outcome` unions, and the claim helpers build test failure reports without IO. Every integer type, `bool`, `bytes`, `list[T]`, `vec[T]`, `simd` and `function` has an `impl` of `reported`, and records and unions derive it from their fields.

| Function | Result | Meaning |
| --- | --- | --- |
| `claim_differs(part: bytes, left: T, right: T)` | `outcome` | Failure report for a comparison that did not hold, showing flat values in full and finding the first difference (with `left.txt` and `right.txt`) for larger values. |
| `claim_untrue(part: bytes, returned: bool)` | `outcome` | Failure report for a call claim that returned `false` (or `true` after `not`). |
| `stop_missed(returned: T)` | `outcome` | Failure report for a `stops` test whose body returned instead of stopping (with `returned.txt` when non-flat). |

In `std/testing/testing.qdx`, `test_case`, `listing_line@std/testing`, `listing_text@std/testing`, `failure_report@std/testing`, `named_test@std/testing`, `run_named_test@std/testing`, `run_test_cases@std/testing` and `run_tests@std/testing` (over the compiler's `program_tests()`) list and run tests and write their report files through `std/io`.

## Benchmarking

In `std/bench/bench.qdx`, used by benchmark programs run with [`qdx bench`]({{< relref "commands#run-benchmarks" >}}).

```text
record bench_snap { insns: i64, push_pop: i64, mem: i64, branch: i64, call: i64, div: i64, rep: i64, heap: i64 }
```

| Function | Result | Meaning |
| --- | --- | --- |
| `chosen_size@std/bench(sizes: list[i64])` | `i64` | Returns the size requested by `qdx bench`, or the first item of `sizes` when the program is run on its own. Uses `io`. |
| `measure@std/bench[T](label: bytes, unit: bytes, scale: i64, f: fn() -> T)` | `T` | Runs `f` through `opaque`, measures its instruction counts and heap use (or wall-clock samples under `--time`) and returns `f`'s result. Uses `io`. |
| `verified@std/bench(right: bool)` | `i64` | Returns 0 when `right` is true, and stops the program with `the benchmark's result is wrong` otherwise. |
| `pattern_bytes@std/bench(n: i64)` | `bytes` | Deterministic `n`-byte input buffer for benchmarks. |
| `random_i64_vec@std/bench(n: i64, seed: i64)` | `vec[i64]` | Deterministic `vec[i64]` of `n` pseudo-random numbers from `seed`. |
| `random_i64_list@std/bench(n: i64, seed: i64)` | `list[i64]` | Deterministic `list[i64]` of `n` pseudo-random numbers from `seed`. |

## The raw layer

Provided by the compiler. These work on memory addresses and the operating system directly, and nothing checks their arguments. A wrong address or length ends the program without a message, or corrupts it.

The standard library uses them only to talk to the kernel, passing a buffer or a path to a system call and reading what the kernel filled in. Text, lists and everything else are built on the safe built-ins. Use the raw functions only to reach something the kernel offers that the library does not, and keep them behind a function with an ordinary name.

| Function | Result | Meaning |
| --- | --- | --- |
| `raw_alloc(length: i64)` | `bytes` | New bytes of that length, all zero. A zero byte follows the last one, so the address can be given to the kernel as a C string. |
| `raw_addr(b: bytes)` | `i64` | The address of the first byte of `b`. |
| `raw_peek(address: i64)` | `i64` | The byte at that address, 0 to 255. |
| `raw_poke(address: i64, value: i64)` | `i64` | Writes the lowest eight bits of `value` at that address. Returns `value`. |
| `raw_word(address: i64)` | `i64` | The 64-bit value at that address. |
| `raw_store(address: i64, value: i64)` | `i64` | Writes `value` as 64 bits at that address. Returns `value`. |
| `raw_copy(from: i64, to: i64, count: i64)` | `i64` | Copies `count` bytes from one address to another. Returns 0. |
| `raw_kernel_call@std/os/linux(number: i64, a: i64, b: i64, c: i64, d: i64, e: i64, f: i64)` | `i64` | Makes a Linux system call with six arguments and returns the kernel's answer. A negative answer is an error code. Uses `io`. |
| `raw_args@std/os/linux()` | `i64` | The address of the argument count the kernel left on the stack. The argument pointers follow it. Uses `io`. |
| `raw_pages(count: i64)` | `i64` | The address of `count` new pages of zeros outside the heap, or 0 when the OS gives no memory. |
| `raw_pages_freed(at: i64, count: i64)` | `i64` | Gives back the `count` pages `raw_pages` gave at `at`. Returns 0. |
| `raw_counted(word: i64)` | `i64` | One of the counts `--count-instructions` keeps, named by a word of `core/machine` such as `counted_instructions_word`, as it stands when it is read. |

Memory on the heap is given back only by a [region]({{< relref "language#regions" >}}), and pages from `raw_pages` only by `raw_pages_freed`. To see how much of the heap is in use, call `heap_size()`.

This is how the library makes one byte:

```qdx
fn one_byte(self: i64) -> bytes {
  let out = raw_alloc(1);
  raw_poke(raw_addr(out), self);
  out
}

fn main() -> i64 { print(65.one_byte() ++ "\n") }
```

```output
A
```

## The OS layer

`std/sys` holds OS-specific code grouped by area, with every OS's implementation side by side in a [`target os` block]({{< relref "language#code-for-each-os" >}}). `std/io` and the root of `std` are written once on it, so a program uses them and seldom needs this layer itself. Its Windows branches are not written yet, and each of their functions stops with a message that names it, as in `std/sys/fs: 'standard_output' is not built for Windows yet`.

`std/sys/fs` works on files, directories and the standard streams through a `file` handle. Every name here takes the address `@std/sys/fs`. A failure is an `os_failure`, whose cases are `no_entry()`, `denied()`, `exists()`, `not_directory()`, `is_directory()`, `no_space()` and `other_failure(code)`, and `io_error_from@std/io` names its path. `entry_info` holds an entry's `kind` (`regular_entry()`, `directory_entry()` or `special_entry()`), `size`, `mtime_sec` and `mtime_nsec`. Each function that reaches the OS uses `io`.

| Function | Result | Meaning |
| --- | --- | --- |
| `open_reading(path: bytes)` | `result[file, os_failure]` | Opens a file to read. |
| `open_directory(path: bytes)` | `result[file, os_failure]` | Opens a directory to list. |
| `create_new(path: bytes, mode: i64)` | `result[file, os_failure]` | Creates a file that must not exist yet, with the permissions `mode`, and opens it to write. |
| `open_rewriting(path: bytes)` | `result[file, os_failure]` | Opens an existing file, such as a device, to write over. |
| `f.close_file()` | `result[(), os_failure]` | Closes a handle. |
| `f.read_into(to: i64, length: i64)` | `result[i64, os_failure]` | Reads up to `length` bytes to the address `to` and returns how many bytes were read, or 0 at end of file. |
| `f.write_from(from: i64, length: i64)` | `result[i64, os_failure]` | Writes up to `length` bytes from the address `from` and returns how many bytes were written. |
| `f.write_whole(from: i64, length: i64)` | `result[(), os_failure]` | Writes all `length` bytes from the address `from`, as many times as it takes. Written once for every OS on `write_from`. |
| `f.file_size()` | `result[i64, os_failure]` | The size of an open file, leaving it to be read from the start. |
| `f.names_in()` | `result[list[bytes], os_failure]` | The names in an open directory, without `.` and `..`, in no order. |
| `entry_at(path: bytes)` | `result[entry_info, os_failure]` | What is at `path`, following links. |
| `renamed(from: bytes, to: bytes)` | `result[(), os_failure]` | Moves an entry, replacing one at `to`. |
| `file_removed(path: bytes)` | `result[(), os_failure]` | Removes a file. |
| `directory_removed(path: bytes)` | `result[(), os_failure]` | Removes an empty directory. |
| `directory_made(path: bytes)` | `result[(), os_failure]` | Makes a directory. |
| `standard_input()`, `standard_output()`, `standard_error()` | `file` | The program's standard streams. |
| `failure_of(kernel_result: i64)` | `os_failure` | On Linux only: the failure a negative Linux error number stands for. |

`std/sys/process` starts other programs and waits for them. Every name here takes the address `@std/sys/process`. A child that cannot start gives a `spawn_failure`, which holds the `os_failure` and the `child_step` it happened in, one of `program_step()`, `output_step()`, `error_step()` and `directory_step()`, and `std/process` names the path of that step. `status_of_signal_base` is 128, and a child that a signal ended has 128 plus the signal's number as its status, on every OS.

| Function | Result | Meaning |
| --- | --- | --- |
| `spawn_program(path: bytes, arguments: list[bytes], output_path: bytes, error_path: bytes)` | `result[child, spawn_failure]` | Starts a program with this one's environment. |
| `spawn_image_watched(image: file@std/sys/fs, arguments: list[bytes], directory: bytes, output_path: bytes, error_path: bytes)` | `result[watched, spawn_failure]` | Starts the executable in `image` inside `directory` with no environment, and watches for this program being interrupted while it runs. |
| `c.wait_status()` | `result[i64, os_failure@std/sys/fs]` | Waits for a child and gives its status. |
| `c.wait_usage()` | `result[child_usage, os_failure@std/sys/fs]` | Waits for a child and gives its status, processor time and minor page faults. |
| `w.wait_watched(timeout_ms: maybe[i64])` | `result[watch_end, os_failure@std/sys/fs]` | Waits for a watched child, giving `watch_exited(status)`, or killing it and giving `watch_timed_out()` after the time or `watch_interrupted()` when this program is interrupted. |
| `image_of(code: bytes)` | `result[file@std/sys/fs, os_failure@std/sys/fs]` | Holds an executable in memory. |
| `own_image()` | `result[file@std/sys/fs, os_failure@std/sys/fs]` | This program's own executable. |
| `own_path()` | `result[bytes, os_failure@std/sys/fs]` | The path of this program's own executable. |
| `own_id()` | `i64` | This program's process id. |
| `exec_image(image: file@std/sys/fs, arguments: list[bytes])` | `os_failure@std/sys/fs` | Replaces this program with the executable in `image`, returning only when that fails. |
| `pinned_to_cpu(cpu: i64)` | `result[(), os_failure@std/sys/fs]` | Keeps this program on one processor from now on, as `qdx bench --pin-cpu` does. |

`std/sys/clock` reads time. Its one function, `monotonic_nanoseconds@std/sys/clock()`, gives nanoseconds from a fixed point in the past that never jumps, which suits measuring how long something takes. It uses `io`.

## The machine

In `core/machine/`, a directory of its own. A program writes each of these names with the address `@core/machine`. They hold on every OS qdx targets.

```qdx
fn main() -> i64 { word_bits@core/machine }
```

```status
64
```

- **Sizes:** `word_size`, `bits_per_byte`, `word_bits`, `page_size`, `byte_values` and `cache_line_size`, the bytes the processor's caches move as one line.
- **Counted instructions:** `counted_instructions_word`, `counted_push_pops_word`, `counted_memory_word`, `counted_branches_word`, `counted_calls_word`, `counted_divisions_word` and `counted_repeats_word`, which name the counts of `--count-instructions` that the code generator writes and `raw_counted` reads.

## Linux

In `std/os/linux/`, a directory of its own, holding what only Linux has. A program writes each of these names with the address `@std/os/linux`. It uses only the `io` capability from `core` and `word_size` from `core/machine`. A program that calls Linux this way runs only on Linux, so code meant for every OS uses `std/io` and `std/process` instead.

```qdx
fn main() -> i64 {
  let message = "written by the kernel\n";
  kernel_call@std/os/linux(sys_write@std/os/linux, fd_stdout@std/os/linux, raw_addr(message), message.len());
  0
}
```

```output
written by the kernel
```

Each number is a [constant]({{< relref "language#constants" >}}) holding the value Linux uses on x86-64.

- **A system call with three arguments:** `kernel_call(number, a, b, c)` (uses `io`).
- **The primitives under them:** `raw_kernel_call` and `raw_args`, declared in an `extern qdx` block under `io`. They can only be reached through an `extern qdx` block, so calling them through `@std/os/linux` requires the `io` capability.
- **System calls:** `sys_read`, `sys_write`, `sys_open`, `sys_close`, `sys_stat`, `sys_lseek`, `sys_mmap`, `sys_munmap`, `sys_mremap`, `sys_dup2`, `sys_pipe2`, `sys_getpid`, `sys_fork`, `sys_execve`, `sys_wait4`, `sys_mkdir`, `sys_rename`, `sys_unlink`, `sys_rmdir`, `sys_chdir`, `sys_readlink`, `sys_getdents64`, `sys_memfd_create`, `sys_execveat`, `sys_kill`, `sys_poll`, `sys_rt_sigprocmask`, `sys_signalfd4`, `sys_pidfd_open`, `sys_sched_setaffinity`, `sys_getcpu`, `sys_clock_gettime`.
- **Errors:** `error_not_permitted`, `error_no_entry`, `error_access`, `error_exists`, `error_not_directory`, `error_is_directory`, `error_no_space`, `error_no_such_call`, positive Linux error numbers (`kernel_call` returns their negation, such as `-error_no_entry@std/os/linux`), and `older_machine`, the message a program stops with when the machine lacks something it needs.
- **The oldest machine a program runs on:** `processor_level`, which is `x86-64-v3`, and `linux_minimum`, which is `5.14`. `older_machine` is made from both.
- **File descriptors:** `fd_stdin`, `fd_stdout`, `fd_stderr`.
- **Resource use from `wait4` and clocks:** `usage_size`, `usage_user_time_offset`, `usage_system_time_offset`, `usage_minor_faults_offset`, `time_value_microseconds_offset`, `microseconds_per_second`, `clock_monotonic` and `nanoseconds_per_second`.
- **File metadata from `stat`:** `stat_size`, `stat_mode_offset`, `stat_file_size_offset`, `stat_mtime_sec_offset` and `stat_mtime_nsec_offset`, and `file_type_mask`, `file_type_regular` and `file_type_directory`, which tell a regular file and a directory apart from a device in the mode.
- **Signals:** `signal_interrupt`, `signal_kill`, `signal_terminate`, `signal_block`, `signal_unblock`, `poll_readable`.
- **Opening files:** `open_read_only`, `open_write_only`, `open_create`, `open_exclusive`, `open_truncate`, `open_directory`, `open_close_on_exec`, `at_empty_path`.
- **Seeking:** `seek_from_start`, `seek_from_end`.
- **Mapping memory:** `protect_read`, `protect_write`, `map_private`, `map_anonymous`, `remap_may_move`.
- **Permissions:** `mode_directory`.
- **Directory entries:** `directory_entry_size_offset`, `directory_entry_name_offset`.
- **Paths:** `longest_path`, the most bytes the kernel accepts in a path.

One helper passes this program's environment to a program it starts.

| Function | Result | Meaning |
| --- | --- | --- |
| `environment_addr@std/os/linux()` | `i64` | The address of this program's environment, to hand on to a program it starts. Uses `io`. |
