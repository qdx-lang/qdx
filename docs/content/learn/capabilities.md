---
title: Capabilities
weight: 8
---

Some values are needed far down a chain of calls, and passing them through every function in between is noise. qdx declares such a value once at the top of a file as an ambient. An ambient that carries no data and stands for permission to use the machine is called a capability.

## Ambients

An `ambient` is declared at the top of a file with its type. `with` gives it a value for a block and for every call made from that block, and a `with` inside gives a new value for its own block only.

```qdx
ambient indent: i64

fn line(text: bytes) -> bytes { "        ".slice(0, indent) ++ text ++ "\n" }

fn main() -> i64 {
  with indent = 2 {
    print(line("outer"));
    with indent = 4 { print(line("inner")) };
    print(line("outer again"))
  }
}
```

```output
  outer
    inner
  outer again
```

`line` reads `indent` without taking it as a parameter. A function that reads an ambient no `with` above it has bound is refused, so a forgotten value is a compile error.

## Ambients that change

An `ambient mut` can be given a new value with `=`, and the change is seen by the rest of the block and by the caller, as if each function returned the new value along with its result.

```qdx
ambient mut next_id: i64

fn fresh() -> i64 {
  let id = next_id;
  next_id = next_id + 1;
  id
}

fn main() -> i64 {
  with mut next_id = 100 {
    let a = fresh();
    let b = fresh();
    print(a.to_text() ++ " " ++ b.to_text() ++ " " ++ next_id.to_text() ++ "\n")
  }
}
```

```output
100 101 102
```

## Capabilities

`io` and `arguments` are ambients that carry no value. `io` lets a program print, use files and run other programs, and `arguments` lets it read its command line. `main` has both, and a test has neither.

A private function needs no list of what it uses, since the compiler works it out. A `pub fn` lists every ambient and capability it reaches after `using`, so its signature tells a caller whether it touches the machine.

```qdx
pub fn greet(name: bytes) -> i64 using (io) {
  print("hello, " ++ name ++ "\n")
}

fn main() -> i64 { greet("qdx") }
```

```output
hello, qdx
```

Leaving `using (io)` out is refused, and so is a test that reaches `greet`, as the [tour]({{< relref "/learn/tour#signatures-say-what-a-function-reaches" >}}) shows. [Ambients]({{< relref "/language/ambients" >}}) in the reference has the full rules.
