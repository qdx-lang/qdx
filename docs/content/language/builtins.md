---
title: Built-in functions
weight: 12
---

These functions are provided by the compiler and safe to call anywhere. The ones that take a position check it, and stop the program with the place of the call if it is outside.

| Function | Result | Meaning |
| --- | --- | --- |
| `halt(status: i64)` | `never` | Ends the program with that exit status. |
| `expect(holds: bool)` | `i64` | Returns 0 if `holds` is true, and stops the program with the place of the call if not. |
| `b.len()` | `i64` | The number of bytes in `b`. Given a list or `vec`, the number of its items. |
| `opaque[T](value: T)` | `T` | Returns `value` unchanged while preventing the optimiser from folding or removing it. |
| `heap_size()` | `i64` | The number of bytes the program's values take on the heap now. It is 0 when `main` starts, and the same on every run. |
| `value.byte()` | `bytes` | One byte holding the `u8` `value`. |
| `b.byte_at(index: i64)` | `u8` | The byte at `index`, counting from 0. |
| `b.u16_le_at(index: i64)`, `b.u32_le_at(index: i64)`, `b.u64_le_at(index: i64)` | `u16`, `u32`, `u64` | The number in the bytes from `index`, lowest byte first. |
| `b.slice(start: i64, end: i64)` | `bytes` | The bytes from `start` up to, not including, `end`. |
| `raw_arg_count()`, `raw_arg(index: i64)` | `i64`, `bytes` | The number of command-line arguments and the one at `index`, reached only through an `extern qdx` block. A program calls `arg_count` and `arg` from `core`, which need the `arguments` capability. |
| `no_entity()` | `entity` | A handle that matches no entity in any world. |
| `x.rotate_right(count: i64)`, `x.rotate_left(count: i64)` | the type of `x` | The bits of `x` rotated by `count` modulo the width of its type, so a `u32` rotates 32 bits. |
| `x.swap_bytes()` | the type of `x` | The bytes of `x` in reverse order, for every integer type from 16 bits up. |
| `a.add_overflows(b)`, `a.sub_overflows(b)`, `a.mul_overflows(b)` | `bool` | Whether the operator would wrap in the type of `a` and `b`. |
| `x.compare_with(y)`, `b.compare_with(other: bytes)` | `i64` | -1, 0 or 1 as the first sorts before, equal to or after the second, which is how `order` is written for every integer type and `bytes`. |

A rotation takes any count, negative or large, modulo the width of its type, as the processor's own rotation instruction does, so it gives the same result on every machine and is one instruction where the machine has one. Writing it with shifts, as `(x >> n) | (x << (32 - n))` on a `u32`, needs `n` from 1 to 31 and costs several operations.

Each world declaration adds its own functions, listed on [the engine]({{< relref "/guides/engine#what-a-world-declaration-makes" >}}) page.

Everything else that works on bytes, lists, files and processes is the [standard library]({{< relref "/library" >}}), written in qdx on top of these.

The compiler also provides the `raw_` functions, which work on memory and the operating system directly. They are listed in the [library]({{< relref "/library" >}}).
