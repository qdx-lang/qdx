---
title: Memory
weight: 13
---

So far we haven't thought about memory at all, and for small programs you don't need to. This chapter is about programs that run for a long time or process a lot of data.

## The heap

Strings, records and collections are stored in an area of memory called the heap. `heap_size` returns the number of bytes in use.

```qdx
fn main() -> i64 {
  let before = heap_size();
  let total = add_squares(100000);
  print("{total}");
  print("{} bytes more", heap_size() - before)
}

fn add_squares(count: i64) -> i64 {
  let mut squares = empty_vec();
  for n in 0..count { squares = squares.push(n * n); }
  squares.fold(0, |sum, square| sum + square)
}
```

If you run this program, you will see that it uses about 2 MB more at the end than at the beginning. The function returned a single number, but the `Vec` it created is still in memory.

qdx has no garbage collector, and it doesn't free memory automatically yet. When a program ends, the operating system reclaims all of its memory. For a program that reads a file, prints a result and exits, that is all you need.

## Regions

A `region` block frees all the memory that was allocated inside it, except for its result.

```qdx
fn main() -> i64 {
  let before = heap_size();
  let total = region { add_squares(100000) };
  let after = heap_size();
  print("{total}");
  print("{} bytes more", after - before)
}

fn add_squares(count: i64) -> i64 {
  let mut squares = empty_vec();
  for n in 0..count { squares = squares.push(n * n); }
  squares.fold(0, |sum, square| sum + square)
}
```

```output
333328333350000
0 bytes more
```

The result can have any type, including a string or a `Vec`. A region never changes the result of your program. It only changes how much memory the program uses.

## Where to use regions

A region is most useful around code that allocates a lot of memory but returns something small. The body of a loop is often a good place, because the memory is then freed on every iteration.

```qdx
fn main() -> i64 {
  let before = heap_size();
  let mut best = 0;
  for evening in 1..200 {
    let points = region { play(evening) };
    if points > best { best = points; }
  }
  let after = heap_size();
  print("{best}");
  print("{} bytes more", after - before)
}

fn play(evening: i64) -> i64 {
  let mut rounds = empty_vec();
  for round in 0..100 { rounds = rounds.push(round * evening % 13); }
  rounds.fold(0, |sum, points| sum + points)
}
```

```output
614
0 bytes more
```

To see how much memory your regions free, run the program with `--profile`. It also shows which functions do the most work.

```sh
bootstrap/qdx run program.qdx --profile
```

Start without regions, and add them only if a program uses too much memory. One or two in the right places are usually enough.

This part of qdx is going to change. The plan is that memory will be freed automatically as soon as a value is no longer used.

## Where to go next

You now know the parts of qdx that you will use every day. Here are some ideas for what to do next.

- Write a small program that you need yourself. This is the best way to learn any language.
- Compare your score program with the one in `examples/scores`.
- Read the source of the library. `std/collections/vec` contains most of what you used in chapter 4.
- Learn about [macros]({{< relref "/reference/language/macros" >}}), which generate code at compile time. `#[derive(...)]` is built with them.
- Use the [reference]({{< relref "/reference" >}}) when you need the details of a feature or a function.

## Exercises

1. Add a region to the score program. Does it make a difference for a small file?
2. In the first program of this chapter, make `count` ten times larger. How much memory does it use, with and without a region?
