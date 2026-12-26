---
title: Side effects and ambients
weight: 12
---

In chapter 6 you learned that tests can't print or read files. The compiler can check this because functions in qdx declare which side effects they have. This chapter explains how that works, and how to use the same feature for your own data.

## Declaring side effects

A public function that prints has to say so in its signature.

```qdx
fn main() -> i64 { greet("mira") }

pub fn greet(name: string) -> i64 {
  print("hello, {name}")
}
```

```error
pub fn 'greet' uses ambient 'io' without declaring 'using (io)'
```

`print` needs the capability `io`, which covers input and output. `greet` calls `print`, so it needs `io` too. You declare that with `using`.

```qdx
fn main() -> i64 { greet("mira") }

pub fn greet(name: string) -> i64 using (io) {
  print("hello, {name}")
}
```

```output
hello, mira
```

This is useful when you call code that you haven't written. If a public function has no `using`, it can't print, access files or use the network, and neither can any function it calls.

You don't need `using` for private functions, because the compiler works it out. `main` has access to all capabilities. Tests have none.

There is one more capability you have already used. `arguments` is needed to read the command-line arguments.

## Ambients

`io` is an example of an ambient, a value that functions can use without receiving it as a parameter. You can define your own.

They are useful for values that many functions need. In this example, every line has to know how far it is indented.

```qdx
fn main() -> i64 {
  with indent = 0 {
    write_line("game night");
    with indent = 2 {
      write_line("dice");
      with indent = 4 { write_line("mira 17") };
      write_line("darts")
    }
  }
}

ambient indent: i64

fn write_line(text: string) -> i64 {
  print("{}{text}", " ".repeat(indent))
}
```

```output
game night
  dice
    mira 17
  darts
```

`ambient indent: i64` declares the ambient, and `with indent = 2 { ... }` sets its value for a block. The value applies to everything called from that block. After the block, the previous value is restored.

Unlike a global variable, an ambient always has to be set before it is used. The compiler checks this.

```qdx
fn main() -> i64 { write_line("dice") }

ambient indent: i64

fn write_line(text: string) -> i64 {
  print("{}{text}", " ".repeat(indent))
}
```

```error
which is not bound by any 'with'
```

## Mutable ambients

Functions can change an `ambient mut`. Here it is used to assign numbers to players.

```qdx
fn main() -> i64 {
  with mut next_number = 1 {
    let mira = sign_up("mira");
    let tomas = sign_up("tomas");
    print("{mira}");
    print("{tomas}")
  }
}

ambient mut next_number: i64

fn sign_up(name: string) -> string {
  let number = next_number;
  next_number = next_number + 1;
  format("{number} {name}")
}
```

```output
1 mira
2 tomas
```

Use ambients only when you really need them. Parameters are easier to follow. An ambient makes sense if you would otherwise pass the same parameter through many functions that don't use it themselves.

## Summary

- Public functions declare the capabilities they need with `using`.
- An ambient is a value that is available to all functions called inside a `with` block.
- `ambient mut` can be changed by those functions.

## Exercises

1. Make `read_scores` from chapter 10 print each line. What do you have to change, and what happens to its tests?
2. Which functions of the score program have no side effects?
3. Define an ambient `quiet` of type `bool`, and a function `say` that prints a message only if `quiet` is `false`.

{{< answer "Answer to exercise 3" >}}
```qdx
fn main() -> i64 {
  with quiet = false { say("the game begins") };
  with quiet = true { say("nobody hears this") }
}

ambient quiet: bool

fn say(text: string) -> i64 {
  if quiet { 0 } else { print("{text}") }
}
```

```output
the game begins
```
{{< /answer >}}
