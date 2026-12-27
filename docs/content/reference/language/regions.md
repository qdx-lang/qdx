---
title: Regions
weight: 13
---

`region` followed by a block runs the block, then gives back all the memory the block used except what its value needs. The value is moved down to where the heap ended when the region began, and the heap ends right after it.

```qdx
union Ints { IntsEnd(), IntsCell(value: i64, next: Ints) }

fn upto(n: i64, acc: Ints) -> Ints {
  if n == 0 { acc } else { upto(n - 1, IntsCell(value: n, next: acc)) }
}

fn total(self: Ints, acc: i64) -> i64 {
  match self {
    IntsEnd() => acc,
    IntsCell(value, next) => next.total(acc + value)
  }
}

fn main() -> i64 {
  let before = heap_size();
  let small = region { upto(100000, IntsEnd()); upto(3, IntsEnd()) };
  let kept = heap_size() - before;
  print("{} {}", small.total(0), kept)
}
```

```output
6 48
```

The region made 100,003 list cells. Only the three that make up its value are kept, at 16 bytes each, 8 for the value and 8 for the address of the next one. The end of the list, `IntsEnd()`, has no fields, so it is a number and takes no memory.

- The value can have any type. A value of an integer type, `bool`, `never` or a union whose cases have no fields keeps nothing.
- A part of the value made before the region began is not moved. A part the value reaches twice is moved once and stays shared.
- Leaving a region does not clear the space the region used. When the value stays on the heap, it reserves scratch memory of twice what the region used (plus a bitmap of one bit per word), copies the kept part once, and moves it down to the mark. When the value stays off the heap, such as an `i64`, it reserves nothing.
- Removing a region never changes what a program computes, only how much memory it holds. To see what each region uses and keeps, run the program with [`--profile`]({{< relref "/reference/commands#find-where-a-program-spends-its-work" >}}).
- Nothing made before a region and still in use is freed. When a function calling itself last passes a `region`'s value directly as an argument and its other arguments hold only numbers or comparisons, each round's new state replaces the last round's instead of accumulating. A value replaced outside any region still stays on the heap for the rest of the run.
- An address held as an `i64`, such as one from `raw_addr`, is not moved. If it points into the region, it is wrong after the region ends.
