---
title: Lists and vectors
weight: 6
---

The three types that hold several items of one type, and how each is written.

## Lists

Every program has this union, declared in `std/collections/list`:

```text
union List[T] { Nil(), Cons(head: T, tail: List[T]) }
```

`[a, b, c]` is the list of those items, in order: `Cons(head: a, tail: Cons(head: b, tail: Cons(head: c, tail: Nil())))`. All items have one type. `[]` is `Nil()`, and it takes its item type from where it stands, which can be an argument, a field, a function's result, a `let` with a type, or the other side of `++`. A list is read with `match` on `Nil()` and `Cons(head, tail)`.

`xs ++ ys` is the items of `xs` followed by those of `ys`. It copies `xs` and shares `ys`, so its cost grows with the length of `xs`. Neither list changes.

```qdx
fn total(self: List[i64], sum: i64) -> i64 {
  match self {
    Nil() => sum,
    Cons(head, tail) => tail.total(sum + head)
  }
}

fn main() -> i64 {
  let first = [10, 20];
  let none: List[i64] = [];
  print("{}", (first ++ none ++ [12]).total(0))
}
```

```output
42
```

`xs.len()` is the number of items in a list, as it is the number of bytes in a `string` or in `bytes`.

The brackets and `++` stand for ordinary names, looked up from the file where they are written as any bare name is. `[a, b]` is `Cons(head: a, tail: Cons(head: b, tail: Nil()))` and `[]` is `Nil()`, and `a ++ b` is `a.append(b)` unless `a` is a `string` or `bytes`. Nothing reserves `List`, `Nil`, `Cons` or `append`, so a directory that declares its own `Nil` changes what `[]` means in its own code, as declaring its own `sort` changes `sort`.

## Vectors

`Vec[T]` is an immutable contiguous array of values of type `T` with O(1) indexing. Like every other value in qdx, updating a vector produces a new vector and leaves any earlier binding unchanged. When the compiler proves a vector is not read again after `push`, `with_at` or `truncate`, it performs the update in place with no runtime reference counting.

A vector starts from `empty_vec()`, `vec_with_capacity(n)` or `list.to_vec()`, and `std/collections/vec/` provides `at`, `with_at`, `push`, `truncate`, `pop` (returning `VecPop[T]` with `VecEmpty()` and `VecItem(value, rest)`), `++` (via `append`), `sort_by` and the rest on [the library page]({{< relref "/reference/library/collections#dynamic-arrays" >}}). `v.len()` gives the number of items, and `Vec[T]` implements `Equal`, `Order`, `Hash`, `Show`, `Encode`, `Decode` and `Report` over its items when `T` does.

## Slices

`&[T]` is a slice, a view of the items of a `Vec[T]`. `&v` makes one, and it copies no item. `&[1, 2, 3]` makes one from items written in place.

```qdx
fn total(items: &[i64], sum: i64) -> i64 {
  match items {
    [] => sum,
    [first, ..rest] => total(rest, sum + first)
  }
}

fn main() -> i64 {
  let prices = [10, 20, 12].to_vec();
  print("{}", total(&prices, 0))
}
```

```output
42
```

A `match` takes a slice apart. `[]` is the empty one, and `[first, ..rest]` is the first item and a slice of the others. A pattern can name several first items, and `..` alone leaves out the rest.

```qdx
fn describe(words: &[string]) -> string {
  match words {
    [] => "nothing",
    [only] => only,
    [first, second] => first ++ " and " ++ second,
    [first, ..] => first ++ " and more"
  }
}

fn main() -> i64 {
  print("{}", describe(&["salt", "pepper"]));
  print("{}", describe(&["salt", "pepper", "oil"]));
  0
}
```

```output
salt and pepper
salt and more
```

A `Vec` before a dot needs no `&`. When no function of that name takes the `Vec` itself, one whose `self` is `&[T]` gets it as a slice.

```qdx
fn total(self: &[i64]) -> i64 { self.fold(0, |sum, n| sum + n) }

fn main() -> i64 {
  let prices = [10, 20, 12].to_vec();
  print("{}", prices.total())
}
```

```output
42
```

- **Every length has an arm.** A `match` that leaves one out is refused, and the message shows the missing pattern.
- **A pattern in brackets takes only a slice,** so a `Vec` is matched as `match &v`.
- **A `for` walks a slice** as it walks a `Vec`.
- **A slice keeps its whole `Vec`.** A slice that leaves a [`region`]({{< relref "/reference/language/regions" >}}) takes every item of the `Vec` with it. `s.to_vec()` copies only the items of the slice.

The functions of a slice are on [the library page]({{< relref "/reference/library/collections#slices" >}}).

## SIMD vectors

The eight 256-bit integer vector types `u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4` and `i64x4` hold fixed-width integer lanes directly in `ymm` registers. `+`, `-`, `&`, `|`, `^`, `~`, `==` and `!=` work on all eight types, `*` works on 16-bit and 32-bit lanes, and `<<`, `>>` and `>>>` work on 16-bit, 32-bit and 64-bit lanes. Lane-wise comparisons (`cmpeq`, `cmpgt`, `movemask`), rotations (`rotate_right`), shuffles (`shuffle_bytes`, `unpack_*`, `permute_*`), zero-cost bitcasts (`as_u8x32`..`as_i64x4`) and unaligned 32-byte `bytes` loads (`u8x32_le_at`..`i64x4_le_at`) are listed under [Built in]({{< relref "/reference/library/builtin" >}}) and [SIMD vectors]({{< relref "/reference/library/simd" >}}) on the library page. SIMD vectors are first-class values. They can be stored inline in `record` and `union` fields (including `Option[V]`, `Result[V, E]` with `?`, and `List[V]`), held as 32-byte contiguous elements in `Vec[V]`, and evacuated across `region` boundaries. The closed trait `Simd` in `std/arch/simd/` covers all eight types and implements `Show`, `Hash` and `Report`, and `std/ops` gives them `Equal` and the operators they take. Narrower 128-bit vector types are deferred.

`f32x8` and `f64x4` hold 8 `f32` or 4 `f64` lanes and follow the rules of their lane type in every lane. `+`, `-`, `*`, `/` and `-` before a value work on them, and so do `float_sqrt`, `float_abs`, `float_min`, `float_max`, `float_floor`, `float_ceil`, `float_trunc` and `float_mul_add`, each one instruction for all lanes. A lane whose result would stop a float stops the program, with the same message. `==` and `!=` compare lane by lane, so `0.0` and `-0.0` are equal, and `float_to_bits` and `to_bytes` give `-0.0` as `0.0`. `cmpeq` and `cmpgt` give a `u32x8` or `u64x4` mask instead of a float vector, since a lane of all ones is a NaN. The bit operators, `%`, `~` and the bitcasts are not defined for them, because they could make a NaN or tell `0.0` from `-0.0`. `f16` and `bf16` have no vectors, since every step would convert them to `f32x8`.
