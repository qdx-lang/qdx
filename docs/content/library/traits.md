---
title: Comparing, hashing, showing and encoding
weight: 3
---

## Comparison and the other operators

In `std/ops/`. Each operator a type other than a machine number can take is a trait there, as [other types]({{< relref "/language/operators#operators-on-other-types" >}}) lists. The traits `equality` and `ordering` give `==`, `!=`, `<`, `<=`, `>` and `>=` to records and unions by deriving `equals` and `order` from their cases and fields. Every integer and float type, `bytes`, `string` and `char` have `impl`s of both built on the machine comparisons, `bool` and the SIMD vectors have `equality`, and the machine types have `impl`s of the arithmetic and bit traits they take, written with the machine operator itself. The arithmetic and bit traits have no derived functions.

```text
pub trait equality[R = self] {
  fn equals(self, other: R) -> bool derived { ... }
}

pub trait ordering[R = self] {
  fn order(self, other: R) -> i64 derived { ... }
}

pub trait addition[R = self, out O = self] {
  fn add(self, other: R) -> O
}
```

## Hashing

In `std/hash/`, the trait `hasher` names what a hash state does, without choosing an algorithm, and the trait `hashed` feeds any value into any `H: hasher`.

```text
pub trait hasher {
  fn mixed(self, value: i64) -> self
  fn mixed_bytes(self, data: bytes) -> self
}

pub trait hashed {
  fn hash[H: hasher](self, state: H) -> H derived { ... }
}
```

Every integer and float type, `bool`, `bytes`, `string` and `char` have `hashed`, and a record or union derives it by taking its case index and then each field in order, so two values hash alike only when they are equal.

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
  print("{}", "abc".sha256@std/crypto/sha256().hex_of())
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
  if a != b and some(value: "a").hash(sha256_start@std/crypto/sha256()).finished()
      == some(value: "a").hash(sha256_start@std/crypto/sha256()).finished() { 0 } else { 1 }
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
| `d.fed(data: bytes)` | `digest@std/crypto/blake3` | `d` after taking the raw bytes of `data` without a length prefix. | Proportional to the length of `data`. |
| `d.finished()` | `bytes` | The 32-byte BLAKE3 of everything `d` took. | |

```qdx
fn main() -> i64 {
  print("{}", "abc".blake3@std/crypto/blake3().hex_of())
}
```

```output
6437b3ac38465133ffb63b75273a8db548c558465d79db03fd359c6cd5bd9d85
```

In `std/hash/hash.qdx`, `fast_hasher@std/hash/fast` provides a fast, deterministic 64-bit non-cryptographic `hasher` intended for hash tables and in-memory indexing (not cryptographic security):

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `hash64@std/hash/fast(value: T)` | `u64` | The 64-bit deterministic hash of any `T: hashed`. | Proportional to the size of `value`. |
| `fast_hasher_start@std/hash/fast()` | `fast_hasher@std/hash/fast` | A 64-bit hash state that has taken nothing yet. | |
| `h.mixed(value: i64)` | `fast_hasher@std/hash/fast` | `h` after mixing `value`. | |
| `h.mixed_bytes(data: bytes)` | `fast_hasher@std/hash/fast` | `h` after mixing the length and 64-bit chunks of `data`. | Proportional to the length of `data`. |
| `h.finished()` | `u64` | The finalized 64-bit hash of everything `h` took. | |

## Showing

In `std/fmt/`. The trait `shown` writes any value the way it would be written in source, as `some(value: [1, 2])`. Every integer and float type, `bool`, `bytes`, `string` and `char` have it, a list shows as `[...]`, and a record or union derives it from its fields. A map shows as its entries.

```text
pub trait shown {
  fn show(self) -> string derived { ... }
}
```

```qdx
record point { x: i64, y: i64 }

fn main() -> i64 {
  print("{} {}", [some(value: point(x: 1, y: -2)), none()].show(), "tab\t".show())
}
```

```output
[some(value: point(x: 1, y: -2)), none()] "tab\t"
```

The trait `displayed` writes a value as the hole `{}` of a [template]({{< relref "/library/io#templates" >}}) does. For a `string` and a `char` that is the text itself, and for every other type, `bytes` included, it is what `show` gives, unless the type has an `impl` of its own.

```text
pub trait displayed {
  fn display(self) -> string derived { ... }
}
```

```qdx
record version { major: i64, minor: i64 }

impl displayed for version {
  fn display(self: version) -> string { format("v{}.{}", self.major, self.minor) }
}

fn main() -> i64 { print("{} {:?}", version(major: 1, minor: 4), version(major: 1, minor: 4)) }
```

```output
v1.4 version(major: 1, minor: 4)
```

The trait `formatted` fills a template from the fields of a value, with `values.fill(template, ending)`. Every tuple whose items can fill a hole has it, which is how `print` takes any number of values. The trait `spelled` writes numbers for the options of a hole. `spelling[T]()` says whether `T` is a `"whole number"`, a `"float"` or `"text"`, and `spell` writes a whole number in a base or a float with a number of digits. A program's own types have it derived as text.

## Encoding

In `std/encoding/binary/`. The traits `encoded` and `decoded` turn a value into bytes and back. Every integer and float type writes as many bytes as it is wide, lowest first, with `-0.0` written as `0.0`, a `bool` is one byte, a `char` is its number as a `u32`, and `bytes`, a `string` and a list give their length first. A record or union derives both from its case index and fields, and a map is written as its entries, so the bytes are the same on every machine and in every build. Two equal hash maps whose entries were added in a different order give different bytes.

```text
pub trait encoded {
  fn encode(self, out: bytes) -> bytes derived { ... }
}

pub trait decoded {
  fn decode(input: bytes, at: i64) -> result[part[self, i64], decode_error] derived { ... }
}
```

`decode` reads one value starting at position `at` of `input` and gives it with the position just after it, so a value made of many fields is read in place and its bytes are copied only into the fields that hold bytes.

| Function | Result | Meaning |
| --- | --- | --- |
| `value.encoded_value()` | `bytes` | `value.encode("")`, for any `T: encoded`. |
| `data.decoded_value[T]()` | `result[T, decode_error]` | The value `data` encodes, for any `T: decoded`, or the `decode_error` that stopped it. |

A `decode_error` is `unexpected_end()` when the bytes run out, as they do for a list, `vec` or map whose length says it has more items than follow, `invalid_bool(byte: u8)` for a `bool` byte other than 0 or 1, `invalid_float(bits: u64)` for the bits of an infinity or a NaN, `invalid_text(at: i64)` for the position in the input where a `string` stops being valid UTF-8 or a `char` has the number of no character, and `unknown_case(type_name: bytes, index: i64)` for a case index the type does not have. `negative_length(length: i64)` comes from a length below zero, `trailing_bytes(count: i64)` from bytes left after the value, and `unknown_function(hash: bytes)` from a [function value]({{< relref "/library/traits#function-values" >}}) whose code the program does not hold.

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

In `std/function/`. The record `function` stands for every function type in an `impl`, so `impl shown for function` gives `show` to `fn(i64) -> i64` and every other [function type]({{< relref "/language/functions#function-values" >}}). It is opaque and never made. Its impls are written over the shape functions, and each function type used gets its own copy.

| Trait | For a function value or closure |
| --- | --- |
| `equality`, `ordering` | Compares the values' places among the program's functions and closures of their type, which follow the order of their hashes, then compares any captured values in order, so two values are equal when their code and captures are. |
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
