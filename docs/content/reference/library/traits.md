---
title: Comparing, hashing, showing and encoding
weight: 5
---

The traits that let values be compared, hashed, shown and encoded, and the types that have them.

## Comparison and the other operators

In `std/ops/`. Each operator a type other than a machine number can take is a trait there, as [other types]({{< relref "/reference/language/operators#operators-on-other-types" >}}) lists. The traits `Equal` and `Order` give `==`, `!=`, `<`, `<=`, `>` and `>=` to a record or union with `#[derive(Equal, Order)]`, whose cases and fields they compare in order. Every integer and float type, `bytes`, `string` and `char` have `impl`s of both built on the machine comparisons, `bool` and the SIMD vectors have `Equal`, and the machine types have `impl`s of the arithmetic and bit traits they take, written with the machine operator itself. The arithmetic and bit traits have no default bodies, so a type writes an `impl` of them.

```text
pub trait Equal[R = self] {
  const fn equals(&self, other: &R) -> bool { ... }
}

pub trait Order[R = self] {
  const fn order(&self, other: &R) -> i64 { ... }
}

pub trait Add[R = self, out O = self] {
  fn add(self, other: R) -> O
}
```

## Cloning

In `std/clone/`. `x.clone()` gives a second value equal to `x` that shares no memory with it.

```text
pub trait Clone {
  const fn clone(&self) -> self { ... }
}
```

`bytes`, `string`, `Vec`, `List`, `Map`, `OrderedMap`, `Box`, `Option`, `Result`, tuples and function values have `Clone` when what they hold has it. A record or a union gets it with `#[derive(Clone)]`, which clones each field. An opaque type writes its own `impl`.

```qdx
#[derive(Clone)]
record Team { name: string, points: Vec[i64] }

fn twice[T: Clone](x: &T) -> (T, T) { (x.clone(), x.clone()) }

fn main() -> i64 {
  let (first, second) = twice(&Team(name: "red", points: [3, 1].to_vec()));
  print("{} {}", first.name, second.points);
  0
}
```

```output
red Vec[3, 1]
```

### `Copy`

A value with `Copy` is copied wherever it is used, so it is never moved. Numbers, `bool`, `char` and the SIMD vectors have it, and so do `Option`, `Result` and tuples when what they contain has it. A record or a union gets it with `#[derive(Copy)]`.

```qdx
#[derive(Copy, Show, Display)]
record Point { x: i64, y: i64 }

fn main() -> i64 {
  let start = Point(x: 1, y: 2);
  let path = [start, start].to_vec();
  print("{} {}", start, path.len())
}
```

```output
Point(x: 1, y: 2) 2
```

Every field has to have `Copy` too. A type with a `string`, a `Vec` or another value on the heap is refused, since copying it would give one value two owners. For a type with parameters, write `impl[T: Copy] Copy for Pair[T] {}`.

A function that clones a `T` asks for `T: Clone`. Types with `Copy` can have `Clone` as well, so that generic code and records can contain them, but `.clone()` written on one of them is refused as having no effect. A union without fields is copied even without `Copy`.

## Hashing

In `std/hash/`, the trait `Hasher` names what a hash state does, without choosing an algorithm, and the trait `Hash` feeds any value into any `H: Hasher`.

```text
pub trait Hasher {
  fn mix(self, value: i64) -> self
  fn mix_bytes(self, data: &bytes) -> self
}

pub trait Hash {
  const fn hash[H: Hasher](&self, state: H) -> H { ... }
}
```

Every integer and float type, `bool`, `bytes`, `string` and `char` have `Hash`. A record or a union with `#[derive(Hash)]` takes its case index and then each field in order, so two values hash alike only when they are equal.

In `std/src/crypto/sha256/sha256.qdx`, SHA-256 provides one-shot hashing and a `Digest@std/crypto/sha256` state with an `impl Hasher`. Because `Digest` is declared in `std/crypto/sha256`, `.finished()` is found by its type and takes no address, and `.mix()` and `.mix_bytes()` come from `Hasher`.

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `data.sha256@std/crypto/sha256()` | `bytes` | The 32-byte SHA-256 digest of the bytes `data`, as FIPS 180-4 defines it. | Proportional to the length of `data`. |
| `sha256_start@std/crypto/sha256()` | `Digest@std/crypto/sha256` | A SHA-256 hash state that has taken nothing yet. | |
| `d.mix(value: i64)` | `Digest@std/crypto/sha256` | `d` after taking the 8 bytes of `value`, lowest first. | |
| `d.mix_bytes(data: bytes)` | `Digest@std/crypto/sha256` | `d` after taking the length of `data` as an `i64`, then `data`. | Proportional to the length of `data`. |
| `d.finish()` | `bytes` | The 32-byte SHA-256 of everything `d` took. | |

A digest is compared with a published one as hexadecimal text:

```qdx
fn main() -> i64 {
  print("{}", "abc".sha256@std/crypto/sha256().hex_of())
}
```

```output
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
```

Any `Hash` value feeds into a chosen algorithm the same way:

```qdx
fn main() -> i64 {
  let a = [1, 2].hash(sha256_start@std/crypto/sha256()).finish();
  let b = [2, 1].hash(sha256_start@std/crypto/sha256()).finish();
  print("{}", if a != b and Some(value: "a").hash(sha256_start@std/crypto/sha256()).finish()
      == Some(value: "a").hash(sha256_start@std/crypto/sha256()).finish() { 0 } else { 1 })
}
```

```output
0
```

In `std/src/crypto/blake3/blake3.qdx`, BLAKE3 provides the same one-shot and `Hasher` interface with a 32-byte digest and a `Digest@std/crypto/blake3` state:

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `data.blake3@std/crypto/blake3()` | `bytes` | The 32-byte BLAKE3 digest of the bytes `data`. | Proportional to the length of `data`. |
| `blake3_start@std/crypto/blake3()` | `Digest@std/crypto/blake3` | A BLAKE3 hash state that has taken nothing yet. | |
| `d.mix(value: i64)` | `Digest@std/crypto/blake3` | `d` after taking the 8 bytes of `value`, lowest first. | |
| `d.mix_bytes(data: bytes)` | `Digest@std/crypto/blake3` | `d` after taking the length of `data` as an `i64`, then `data`. | Proportional to the length of `data`. |
| `d.feed(data: bytes)` | `Digest@std/crypto/blake3` | `d` after taking the raw bytes of `data` without a length prefix. | Proportional to the length of `data`. |
| `d.finish()` | `bytes` | The 32-byte BLAKE3 of everything `d` took. | |

```qdx
fn main() -> i64 {
  print("{}", "abc".blake3@std/crypto/blake3().hex_of())
}
```

```output
6437b3ac38465133ffb63b75273a8db548c558465d79db03fd359c6cd5bd9d85
```

In `std/src/hash/hash.qdx`, `FastHasher@std/hash/fast` provides a fast, deterministic 64-bit non-cryptographic `Hasher` intended for hash tables and in-memory indexing (not cryptographic security):

| Function | Result | Meaning | Cost |
| --- | --- | --- | --- |
| `hash64@std/hash/fast(value: T)` | `u64` | The 64-bit deterministic hash of any `T: Hash`. | Proportional to the size of `value`. |
| `fast_hasher_start@std/hash/fast()` | `FastHasher@std/hash/fast` | A 64-bit hash state that has taken nothing yet. | |
| `h.mix(value: i64)` | `FastHasher@std/hash/fast` | `h` after mixing `value`. | |
| `h.mix_bytes(data: bytes)` | `FastHasher@std/hash/fast` | `h` after mixing the length and 64-bit chunks of `data`. | Proportional to the length of `data`. |
| `h.finish()` | `u64` | The finalized 64-bit hash of everything `h` took. | |

## Showing

In `std/fmt/`. The trait `Show` writes any value the way it would be written in source, as `Some(value: [1, 2])`. Every integer and float type, `bool`, `bytes`, `string` and `char` have it, a list shows as `[...]`, and a record or union with `#[derive(Show)]` shows its fields. A map shows as its entries.

```text
pub trait Show {
  fn show(&self) -> string { ... }
}
```

```qdx
#[derive(Show)]
record Point { x: i64, y: i64 }

fn main() -> i64 {
  print("{} {}", [Some(value: Point(x: 1, y: -2)), None()].show(), "tab\t".show())
}
```

```output
[Some(value: Point(x: 1, y: -2)), None()] "tab\t"
```

The trait `Display` writes a value as the hole `{}` of a [template]({{< relref "/reference/library/io#templates" >}}) does. For a `string` and a `char` that is the text itself, and for every other type, `bytes` included, it is what `show` gives, unless the type's `impl` says otherwise. It asks for `Show`, and every function has a default body.

```text
pub trait Display: Show {
  fn display(&self) -> string { self.show() }

  const fn spelling() -> string { ... }

  fn spell(&self, how: i64, upper: bool) -> string { ... }
}
```

```qdx
#[derive(Show)]
record Version { major: i64, minor: i64 }

impl Display for Version {
  fn display(self: &Version) -> string { format("v{}.{}", self.major, self.minor) }
}

fn main() -> i64 { print("{} {:?}", Version(major: 1, minor: 4), Version(major: 1, minor: 4)) }
```

```output
v1.4 Version(major: 1, minor: 4)
```

The other two functions serve the options of a hole. `spelling[T]()` says whether `T` is a `"whole number"`, a `"float"` or `"text"`, and is `"text"` by default. `spell` writes a whole number in a base or a float with a number of digits, and only number types need it.

`values.fill(template, ending)` fills a template from the fields of a value, each of which needs `Display`. `print` calls it on the tuple of its arguments, which is how it takes any number of values.

## Encoding

In `std/encoding/binary/`. The traits `Encode` and `Decode` turn a value into bytes and back. Every integer and float type writes as many bytes as it is wide, lowest first, with `-0.0` written as `0.0`, a `bool` is one byte, a `char` is its number as a `u32`, and `bytes`, a `string` and a list give their length first. A record or a union with `#[derive(Encode, Decode)]` is written as its case index and its fields, and a map is written as its entries, so the bytes are the same on every machine and in every build. Two equal hash maps whose entries were added in a different order give different bytes.

```text
pub trait Encode {
  fn encode(&self, out: bytes) -> bytes { ... }
}

pub trait Decode {
  fn decode(input: &bytes, at: i64) -> Result[Part[self, i64], DecodeError] { ... }
}
```

`decode` reads one value starting at position `at` of `input` and gives it with the position just after it, so a value made of many fields is read in place and its bytes are copied only into the fields that hold bytes.

| Function | Result | Meaning |
| --- | --- | --- |
| `value.encode_value()` | `bytes` | `value.encode("")`, for any `T: Encode`. |
| `data.decode_value[T]()` | `Result[T, DecodeError]` | The value `data` encodes, for any `T: Decode`, or the `DecodeError` that stopped it. |
| `encode_fields@std/encoding/binary(c: Case[T], held: Held[T], out: Code[bytes])` | `Code[bytes]` | For [macros]({{< relref "/reference/language/macros#going-through-a-type" >}}). The code that writes every field of the case `c` after `out`. |
| `decode_fields@std/encoding/binary(c: Case[T], input: Code[&bytes], from: Code[i64], left: FieldsLeft[T], done: Vec[Made[T]])` | `Code[Result[Part[T, i64], DecodeError]]` | For macros. The code that reads the fields in `left` and makes the case `c` from them and from `done`. |

A `DecodeError` is `UnexpectedEnd()` when the bytes run out, as they do for a list, `Vec` or map whose length says it has more items than follow, `InvalidBool(byte: u8)` for a `bool` byte other than 0 or 1, `InvalidFloat(bits: u64)` for the bits of an infinity or a NaN, `InvalidText(at: i64)` for the position in the input where a `string` stops being valid UTF-8 or a `char` has the number of no character, and `UnknownCase(type_name: bytes, index: i64)` for a case index the type does not have. `NegativeLength(length: i64)` comes from a length below zero, `TrailingBytes(count: i64)` from bytes left after the value, and `UnknownFunction(hash: bytes)` from a [function value]({{< relref "/reference/library/traits#function-values" >}}) whose code the program does not hold.

```qdx
#[derive(Equal, Encode, Decode)]
union Move { Step(dx: i64, dy: i64), Wait() }

fn main() -> i64 {
  let moves = [Step(dx: 1, dy: -1), Wait()];
  print("{}", if moves.encode_value().decode_value[List[Move]]() == Ok(value: moves) { 0 } else { 1 })
}
```

```output
0
```

## Tuples

In `std/tuple/`. The record `Tuple` stands for every tuple type in an `impl`, so one `impl` serves tuples of every size. A tuple then has the trait when all its items have it. The record is opaque and never made.

```qdx
trait Priced { fn price(self) -> i64 }

impl Priced for i64 { fn price(self: i64) -> i64 { self } }

impl Priced for Tuple { fn price(self: Tuple) -> i64 { $(price_code(code { self })) } }

const fn price_code[T](value: Code[T]) -> Code[i64] {
  by_case(value, |c, held| c.fold(code { 0 }, fn[F: Priced]|so_far, f| {
    let item = held.get(f);
    code { $so_far + $item.price() }
  }))
}

fn main() -> i64 { print("{}", (1, 2).price() + (3, (4, 5), 6).price()) }
```

```output
21
```

The body takes the tuple apart with a [macro]({{< relref "/reference/language/macros#going-through-a-type" >}}), since the items have different types. The `impl` belongs in the directory of the trait.

## Function values

In `std/function/`. The record `Function` stands for every function type in an `impl`, so `impl Show for Function` gives `show` to `fn(i64) -> i64` and every other [function type]({{< relref "/reference/language/functions#function-values" >}}). It is opaque and never made. Its impls are written over the shape functions, and each function type used gets its own copy.

| Trait | For a function value or closure |
| --- | --- |
| `Equal`, `Order` | Compares the values' places among the program's functions and closures of their type, which follow the order of their hashes, then compares any captured values in order, so two values are equal when their code and captures are. |
| `Hash` | Mixes the 32-byte hash of the code, then hashes any captured values in order. |
| `Clone` | Gives the same function, with a clone of each captured value. |
| `Show` | `fn#` and the first 8 bytes of the hash in hex for a plain function, as `fn#76d1a0bc40c364d1`, or `closure#` with the hash and captured values in parentheses for a closure. |
| `Encode`, `Decode` | Writes the 32-byte hash followed by any captured values. Reading finds the function or closure with that hash by a binary search over the program's functions of that type, rebuilds any captures, and gives `UnknownFunction(hash)` when there is none. |
| `Report` | Reports differences by code hash and captured values, treating a plain function as flat and walking a closure's captures when they differ. |

```qdx
fn double(n: i64) -> i64 { n * 2 }

fn main() -> i64 {
  let saved = double.encode_value();
  match saved.decode_value[fn(i64) -> i64]() {
    Ok(f) => print("{}", f(21)),
    Err(_) => print("no function")
  }
}
```

```output
42
```

## Control flow and Try

In `std/ops/`. `ControlFlow[B, C]` tells a loop or fold whether to keep going with `Continue(value: C)` or stop early with `Break(value: B)`.

```text
pub union ControlFlow[B, C] {
  Continue(value: C),
  Break(value: B)
}

pub trait Try[out Output, out Residual] {
  fn from_output(value: Output) -> self
  fn from_residual(residual: Residual) -> self
  fn branch(self) -> ControlFlow[Residual, Output]
}
```

`ControlFlow[B, C]`, `Option[T]` and `Result[T, E]` implement `Try` with residuals `ControlFlow[B, never]`, `Option[never]` and `Result[never, E]`, so `try_fold`, `try_for_each` and `try_reduce` work uniformly with all three.
