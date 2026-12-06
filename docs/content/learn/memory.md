---
title: Memory and regions
weight: 10
---

qdx has no garbage collector and no manual freeing. Values are made on one heap that only grows, and a `region` gives back what a piece of work made once its result is ready.

## The heap only grows

A value never changes, so making a new list or record takes new memory, and nothing is freed while the program runs. For a short program that is the whole story. This one builds a list of 100,000 numbers only to add them up, and the list stays on the heap afterwards.

```qdx
fn numbers(n: i64, acc: list[i64]) -> list[i64] {
  if n == 0 { acc } else { numbers(n - 1, cons(head: n, tail: acc)) }
}

fn main() -> i64 {
  let start = heap_size();
  let total = numbers(100000, []).folded(0, |sum, n| sum + n);
  let kept = heap_size() - start;
  print(total.to_text() ++ " " ++ kept.to_text() ++ "\n")
}
```

```output
5000050000 2400008
```

## Regions

`region` runs a block, then gives back all the memory the block made except what its value needs. Here the value is one number, so nothing is kept.

```qdx
fn numbers(n: i64, acc: list[i64]) -> list[i64] {
  if n == 0 { acc } else { numbers(n - 1, cons(head: n, tail: acc)) }
}

fn main() -> i64 {
  let start = heap_size();
  let total = region { numbers(100000, []).folded(0, |sum, n| sum + n) };
  let kept = heap_size() - start;
  print(total.to_text() ++ " " ++ kept.to_text() ++ "\n")
}
```

```output
5000050000 0
```

When the value is a list or a record, the region moves it down to where the heap stood when the region began, so only the value stays. A region never changes what a program computes, only how much memory it holds, so a region can be added wherever a step makes much more than it keeps.

## Seeing what a region keeps

`bootstrap/qdx run program.qdx --profile-regions` prints what each region used and kept. For the program above it reports `region runs 1, bytes used 2400008, most at once 2400008, kept 0`. [Regions]({{< relref "/language/regions" >}}) in the reference has the exact rules, and [the engine]({{< relref "/guides/engine" >}}) keeps state that lasts a whole run outside the heap.
