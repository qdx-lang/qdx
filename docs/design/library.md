# `Vec` in place of the linked list (`S1`)

Status: 26 December 2026. The layout of `std`, the prelude, `std/hash` and the hash `Map` are built and documented in `docs/content/reference/library/` and `docs/content/internals/`. What `compiler/` builds for itself is a `Vec`, and the walks through its other lists use `fold`, `map`, `filter`, `any` and `all`. What is left is below. The collections themselves are in `collections.md`.

## The two types

- **`Vec[T]` is the everyday type,** and `[1, 2, 3].to_vec()` makes one. `[1, 2, 3]` alone makes a fixed array once those are built (`arrays.md`). The chain moves to `LinkedList@std/collections/linked_list`, for the few programs that need it, and the name `List` goes away, so nobody takes the slow one by accident.
- **Why before the representation of `O1`.** A record holds its fields inline, so one with a chain in it would hold the whole first item (`ownership.md`, The audit).

## The first item and the rest

About 300 places in the checker and the resolver take the parsed program, the types and names apart as a first item and the rest. The parser passes its remaining tokens through 146 functions in the same way. All of them wait for `&[T]` and its pattern.

```text
fn sum(items: &[i64], total: i64) -> i64 {
  match items {
    [] => total,
    [first, ..rest] => sum(rest, total + first)
  }
}
```

- **`rest` copies no item.** It is a borrowed `&[T]`, which is where the rest starts and how many items it has.
- **It is read-only for now and has no lifetimes,** since no value changes before `O1`. `O1` adds them.
- **It costs what the linked list costs.** Measured on 26 December 2026, a walk written as this pattern will be lowered runs as many instructions, allocates nothing and takes less time, because `unbox` already passes the two parts apart.

## What stays linked

- Lists that many holders share on purpose, such as the paths of copies and the instances that wait to be made in the checker.
- `std/crypto/sha256` keeps its list of round constants for now. The optimiser writes out all 64 rounds when a list of known numbers is passed to a function that calls itself, and it does not do so for a `Vec` or a `for`, which makes hashing take 2.3 times the instructions. The constants become a fixed array, whose length is known (`arrays.md`), and unrolling a walk over one belongs to the LIR. That has to be there before this list goes.

## Order of work

1. `&[T]` and `[first, ..rest]`.
2. The 300 places and the parser, once.
3. The chain moves to `std/collections/linked_list`, `[1, 2, 3]` makes a fixed array, and `List` is gone. This waits for `A1`. Until then `[1, 2, 3]` makes a `List`, so that its meaning changes only once.
