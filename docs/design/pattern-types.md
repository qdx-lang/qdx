# Pattern types (`K5`)

Status: 28 December 2026, a draft. Nothing here is built. It comes after `O1` (`roadmap.md`). "Tested" means it was run on 28 December 2026.

## What it is for

A number type holds every number of its size, and often some of them make no sense. A divisor is never 0, and an error number of Linux is below 4096. Today that is written in a comment or checked again in each function. The compiler also cannot use the numbers that never occur, so `Option[u32]` needs room beside the number to say that there is none.

## The type

```text
u32 is 1..
u32 is 0..4096
i64 is ..0 | 1..
```

`T is pattern` is the type of the values of `T` that match the pattern. The end of a range is left out, as in a `for`.

- **It is a type of its own.** `Option[u32 is 1..]` and `Option[u32]` are different types, so each has its own layout.
- **Reading needs no mark.** It is accepted wherever a `T` is asked for, as a `Box[T]` is. Arithmetic gives a plain `T`, since the sum of two such numbers can be outside the pattern.
- **Two patterns that match the same values are one type,** so `u32 is 0..4 | 4..8` is `u32 is 0..8`.
- **Only integers and `char` at first.** A slice that is never empty and a union with some of its cases can follow.

## Making one

- **From a constant.** `let by: u32 is 1.. = 2` is checked when the program is compiled.
- **In a `match`.** `name is pattern` matches the values of the pattern and gives `name` the narrower type.

```text
fn checked_div(a: u32, b: u32) -> Option[u32] {
  match b {
    0 => None(),
    by is 1.. => Some(value: a.divide(by))
  }
}
```

A name without `is` keeps the type it has, so an arm never changes a type without saying so. A plain number is never accepted for a pattern type by itself.

## What it needs first

Patterns for numbers. `match n { 0 => ... }` is refused today with "expected a name but found number 0". **Tested.** A match on numbers has to cover all of them, by ranges or `_`, and the compiler says which are missing.

## Room for `None`

The compiler gives the cases of a union numbers that its other values never have (`docs/content/internals/generated-code.md`). A pattern type adds the numbers its pattern leaves out, so `Option[u32 is 1..]` takes 4 bytes in a `Vec` or a record, with 0 for `None()`.

Uses in this repository are the handles of Windows in `std/os/sys/process`, where 0 stands for none, and the file numbers of Linux there, where -1 does.

## What others do

Rust has this in its nightly compiler for ranges, with [the RFC still a draft](https://gist.github.com/joboet/0cecbce925ee2ad1ee3e5520cec81e30). Its [open question](https://github.com/rust-lang/rust/issues/123646) is whether such a type is a subtype of the plain one. As a subtype, `Option` of it must keep the layout of `Option` of the plain type, and the room is lost unless a record goes around it. As a type of its own, names bound by `x @ 42` in programs that exist would change type. qdx has no such programs to keep, and `is` is new, so it takes the second way.

## Open questions

- Whether `Vec[u32 is 1..]` can be read as `Vec[u32]`. Both have the same items, but a function that changes the second could put a 0 in the first.
- Whether a function can ask for one number of a set by a name, as `type Errno = u32 is 0..4096` would. qdx has no names for types that are not records or unions.
