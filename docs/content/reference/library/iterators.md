---
title: Iterators
weight: 5
---

Lazy, zero-allocation iterator chains in `std/iter/`.

## `Iterator` and `DoubleEndedIterator`

An iterator produces values one at a time through `next(&mut self) -> Option[Item]` and runs chains through `fold` and `try_fold` without allocating intermediate collections. A `for` loop accepts any `Iterator`.

```text
pub trait Iterator[out Item] {
  fn next(self: &mut self) -> Option[Item]
  fn size_hint(self: &self) -> (i64, Option[i64])
  fn fold[S, F: fn(S, Item) -> S](self, start: S, step: F) -> S
  fn try_fold[S, R: Try[S, Res], Res, F: fn(S, Item) -> R](self, start: S, step: F) -> R
  ...
}

pub trait DoubleEndedIterator[out Item]: Iterator[Item] {
  fn next_back(self: &mut self) -> Option[Item]
  fn rev(self) -> RevIter[self]
}
```

## Constructors

| Function | Result | Meaning |
| --- | --- | --- |
| `empty[T]()` | `EmptyIter[T]` | An iterator that yields nothing. |
| `once(value: T)` | `OnceIter[T]` | An iterator that yields `value` once. |
| `repeat(value: T)` | `RepeatIter[T]` | An infinite iterator yielding clones of `value` (`T: Clone`). |
| `repeat_n(value: T, count: i64)` | `RepeatNIter[T]` | Yields `count` clones of `value` (`T: Clone`). |
| `range(start: i64, end: i64)` | `RangeIter` | Yields `start`, `start + 1`, ..., `end - 1` (also `DoubleEndedIterator`). |

## Adapters

| Method | Result | Meaning |
| --- | --- | --- |
| `it.map(f)` | `MapIter[I, F]` | Transforms each item with `f`. |
| `it.filter(keep)` | `FilterIter[I, P]` | Keeps items where `keep(&item)` is true. |
| `it.filter_map(f)` | `FilterMapIter[I, F]` | Maps and keeps `Some` results. |
| `it.flat_map(f)` | `FlatMapIter[I, F, J]` | Maps each item to an iterator and flattens them. |
| `it.flatten()` | `FlattenIter[I, J]` | Flattens an iterator of iterators. |
| `it.take(n)` | `TakeIter[I]` | Yields at most `n` items. |
| `it.skip(n)` | `SkipIter[I]` | Skips the first `n` items. |
| `it.take_while(keep)` | `TakeWhileIter[I, P]` | Yields items while `keep(&item)` holds. |
| `it.skip_while(drop)` | `SkipWhileIter[I, P]` | Drops items while `drop(&item)` holds, then yields the rest. |
| `it.step_by(step)` | `StepByIter[I]` | Yields every `step`-th item. Stops if `step <= 0`. |
| `it.map_while(f)` | `MapWhileIter[I, F]` | Yields `Some` results from `f`, stopping at the first `None()`. |
| `it.enumerate()` | `EnumerateIter[I]` | Yields `(index, item)` pairs starting at `0`. |
| `it.zip(other)` | `ZipIter[A, B]` | Yields `(a, b)` pairs until either iterator ends. |
| `it.chain(other)` | `ChainIter[A, B]` | Yields all items of `it`, then all items of `other`. |
| `it.inspect(f)` | `InspectIter[I, F]` | Calls `f(&item)` on each item before yielding it. |
| `it.fuse()` | `FuseIter[I]` | Always yields `None()` after the first `None()`. |
| `it.peekable()` | `PeekableIter[I, T]` | Adds `peek(&mut self)` (`T: Clone`) and `next_if(&mut self, check)`. |
| `it.scan(state, f)` | `ScanIter[I, S, F]` | Threads mutable `state` through `f(&mut state, item) -> Option[U]`. |
| `it.cycle()` | `CycleIter[I]` | Repeats a cloneable iterator forever (`I: Clone`). |
| `it.rev()` | `RevIter[I]` | Reverses a `DoubleEndedIterator`. |
| `it.copied()` | `CopiedIter[I]` | Copies `&T` items (`T: Copy`). |
| `it.cloned()` | `ClonedIter[I]` | Clones `&T` items (`T: Clone`). |

## Consumers

| Method | Result | Meaning |
| --- | --- | --- |
| `it.fold(start, step)` | `S` | Reduces all items left to right. |
| `it.try_fold(start, step)` | `R` | Reduces while `step` returns `Continue` (`R: Try[S, Res]`). |
| `it.try_for_each(f)` | `R` | Runs `f(item)` while it returns `Continue` (`R: Try[(), Res]`). |
| `it.try_reduce(step)` | `Result[Option[T], E]` | Reduces without a starting value, stopping on `Err`. |
| `it.reduce(step)` | `Option[Item]` | Reduces without a starting value. |
| `it.for_each(f)` | `()` | Calls `f(item)` on every item. |
| `it.any(holds)`, `it.all(holds)` | `bool` | Short-circuiting existential / universal checks. |
| `it.find(holds)`, `it.find_map(f)` | `Option[Item]`, `Option[U]` | First matching item or mapped `Some`. |
| `it.position(holds)` | `Option[i64]` | Index of the first matching item. |
| `it.nth(n)` | `Option[Item]` | Advances to and returns the `n`-th item. |
| `it.count()`, `it.last()` | `i64`, `Option[Item]` | Number of items, or the last item. |
| `it.sum()`, `it.product()` | `i64` | Sum or product of an `Iterator[i64]`. |
| `it.min()`, `it.max()` | `Option[T]` | Smallest or largest item (`T: Order`). |
| `it.min_by(key)`, `it.max_by(key)` | `Option[Item]` | Smallest or largest item by key (`K: Order`). |
| `it.iter_eq(other)`, `it.iter_cmp(other)` | `bool`, `i64` | Element-wise equality (`Equal`) or ordering (`Order`). |
| `it.collect()`, `it.partition(keep)`, `it.unzip()` | `Vec[T]`, `(Vec[T], Vec[T])`, `(Vec[A], Vec[B])` | Materializes items into `Vec`s (in `std/collections/vec/`). |
