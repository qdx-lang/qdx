---
title: Regions
weight: 11
---

`region` followed by a block runs the block, then gives back all the memory the block used except what its value needs. The value is moved down to where the heap ended when the region began, and the heap ends right after it.

```qdx
union ints { ints_end(), ints_cell(value: i64, next: ints) }

fn upto(n: i64, acc: ints) -> ints {
  if n == 0 { acc } else { upto(n - 1, ints_cell(value: n, next: acc)) }
}

fn total(self: ints, acc: i64) -> i64 {
  match self {
    ints_end() => acc,
    ints_cell(value, next) => next.total(acc + value)
  }
}

fn main() -> i64 {
  let before = heap_size();
  let small = region { upto(100000, ints_end()); upto(3, ints_end()) };
  let kept = heap_size() - before;
  print(small.total(0).to_text() ++ " " ++ kept.to_text() ++ "\n")
}
```

```output
6 48
```

The region made 100,003 list cells. Only the three that make up its value are kept, at 16 bytes each, 8 for the value and 8 for the address of the next one. The end of the list, `ints_end()`, has no fields, so it is a number and takes no memory.

- The value can have any type. A value of an integer type, `bool`, `never`, `entity`, a world or a union whose cases have no fields keeps nothing.
- A part of the value made before the region began is not moved. A part the value reaches twice is moved once and stays shared.
- Leaving a region does not clear the space the region used. When the value stays on the heap, it reserves scratch memory of twice what the region used (plus a bitmap of one bit per word), copies the kept part once, and moves it down to the mark. When the value stays off the heap, such as an `i64` or a world, it reserves nothing.
- Removing a region never changes what a program computes, only how much memory it holds. To see what each region uses and keeps, compile with [`--profile-regions`]({{< relref "/tools/commands#profile-regions" >}}).
- Nothing made before a region and still in use is freed. When a function calling itself last passes a `region`'s value directly as an argument and its other arguments hold only numbers or comparisons, each round's new state replaces the last round's instead of accumulating. A value replaced outside any region still stays on the heap for the rest of the run, or can live in the [engine's world]({{< relref "/guides/engine" >}}).
- An address held as an `i64`, such as one from `raw_addr`, is not moved. If it points into the region, it is wrong after the region ends.
