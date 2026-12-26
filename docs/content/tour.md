---
title: A tour of qdx
layout: plain
description: A few short programs that show what is different about qdx.
---

A few short programs that show what is different about qdx. Each one is compiled and run whenever the project builds, and the output or compiler message under it is what actually came out.

## Every case is handled

A `match` covers every case of a union and has no catch-all arm, so adding a case to a union makes the compiler point at each `match` that does not handle it yet.

```qdx
union Light { Red(), Amber(), Green() }

fn next(self: Light) -> Light {
  match self {
    Red() => Green(),
    Green() => Amber()
  }
}
~
~fn main() -> i64 { 0 }
```

```error
4:3: error: match on 'Light' is missing: Amber
```

## One search finds any name

There are no import statements. A name from another directory carries that directory's path after `@`, so people and agents find its definition with one search, and adding a call leaves the top of the file alone.

```qdx
fn main() -> i64 {
  if is_file@std/os("notes.txt") {
    print("the notes are here")
  } else {
    print("no notes yet")
  }
}
```

```output
no notes yet
```

## Tests live under the code

A test sits right after the function it checks and is compiled with every build. Moving or deleting the function takes its tests along, and since qdx has no comments, the tests are also its documentation.

```qdx
union Visitor {
  Child(),
  Adult(),
  Group(size: i64)
}

fn price(self: Visitor) -> i64 {
  match self {
    Child() => 5,
    Adult() => 10,
    Group(size) => size * 8
  }
}
test a_group_pays_8_each {
  Group(size: 4).price() == 32
}

fn main() -> i64 {
  print("{}", Group(size: 4).price())
}
```

```output
32
```

## Loops and lists read as you expect

A `for` goes through a list or a range. What changes is declared with `let mut`, and everything else keeps its value. `Vec` is the everyday list.

```qdx
fn main() -> i64 {
  let prices = [30, 12, 45].to_vec();
  let mut total = 0;
  for price in prices { total = total + price; }
  let cheap = prices.filter(|p| p < 40);
  print("{total} in all, and the cheap ones are {cheap}")
}
```

```output
87 in all, and the cheap ones are Vec[30, 12]
```

## Errors are values

A function that can fail returns a `Result`. Writing `?` after a call returns early with its error, and when the outer error type has a case that holds the inner one, `?` puts the error in that case. Nothing is thrown.

```qdx
#[derive(Show)]
union PortError { Parse(error: ParseError), Zero() }

fn port(text: string) -> Result[i64, PortError] {
  let n = text.parse()?;
  if n > 0 { Ok(value: n) } else { Err(error: Zero()) }
}

fn main() -> i64 {
  print("{}", port("8080").show());
  print("{}", port("0").show());
  print("{}", port("80a").show())
}
```

```output
Ok(value: 8080)
Err(error: Zero())
Err(error: Parse(error: InvalidDigit(at: 2)))
```

## Derives are ordinary code

`#[derive(ToJson)]` writes the function that turns a record into JSON. The derive is a [macro]({{< relref "/reference/language/macros" >}}) written in qdx, so a program can write its own in the same way, and the code it makes is checked like any other.

```qdx
#[derive(ToJson@std/encoding/json/derive)]
record User { name: string, age: i64 }

fn main() -> i64 {
  let user = User(name: "ann", age: 31);
  print("{}", user.to_json@std/encoding/json())
}
```

```output
{"name":"ann","age":31}
```

## Signatures say what a function reaches

A `pub fn` lists the capabilities its body uses, such as `io` for files and printing, so a caller can tell from the signature alone whether it touches the outside world. The compiler refuses one that leaves a capability out.

```qdx
pub fn greet(name: string) -> i64 {
  print("hello, {}", name)
}

fn main() -> i64 { greet("qdx") }
```

```error
1:5: error: pub fn 'greet' uses ambient 'io' without declaring 'using (io)'
```

## Tests cannot reach the machine

Tests get no `io` and no arguments, so whether one passes depends only on its code. That is what lets `qdx test` keep results under a hash of the code they ran.

```qdx
fn greet(name: string) -> i64 {
  print("hello, {}", name)
}
test greet_says_hello { greet("qdx") == 0 }

fn main() -> i64 { greet("qdx") }
```

```error
4:1: error: test 'greet_says_hello' uses the capability 'io', which is not available in tests
```

## Learn it

The [book]({{< relref "/book" >}}) teaches all of this from the beginning, one small step at a time. If you already know another language well, [Coming from other languages]({{< relref "/book/other-languages" >}}) is shorter.
