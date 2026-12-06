---
title: A tour of qdx
weight: 1
---

A few short programs that show what is different about qdx. Each one is compiled and run whenever the project builds, and the output or compiler message under it is what actually came out.

## Tests live under the code

A test sits right after the function it checks and is compiled with every build. Moving or deleting the function takes its tests along, and since qdx has no comments, the tests are also its documentation.

```qdx
record roll { a: i64, b: i64 }

fn score(self: roll) -> i64 {
  let sum = self.a + self.b;
  if self.a == self.b { sum * 2 } else { sum }
}
test doubles_count_twice { roll(a: 6, b: 6).score() == 24 }
test others_count_once { roll(a: 2, b: 5).score() == 7 }

fn main() -> i64 {
  let r = roll(a: 3, b: 3);
  print("scored " ++ r.score().to_text() ++ "\n")
}
```

```output
scored 12
```

## Errors are values

A function that can fail returns a `result`. Writing `?` after a call returns early with its error, and when the outer error type has a case that holds the inner one, `?` puts the error in that case. Nothing is thrown.

```qdx
union port_error { parse(error: parse_error), zero() }

fn port(text: bytes) -> result[i64, port_error] {
  let n = text.parse()?;
  if n > 0 { ok(value: n) } else { err(error: zero()) }
}

fn main() -> i64 {
  print(port("8080").show() ++ "\n");
  print(port("0").show() ++ "\n");
  print(port("80a").show() ++ "\n")
}
```

```output
ok(value: 8080)
err(error: zero())
err(error: parse(error: invalid_digit(at: 2)))
```

## Names carry their address

There are no import statements. A name from another directory is written with that directory's path after `@`, so a search for the name finds its definition, and adding a call leaves the top of the file alone.

```qdx
fn main() -> i64 {
  print("abc".sha256@std/crypto/sha256().hex_of() ++ "\n")
}
```

```output
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
```

## Signatures say what a function reaches

A `pub fn` lists the capabilities its body uses, such as `io` for files and printing, so a caller can tell from the signature alone whether it touches the outside world. The compiler refuses one that leaves a capability out.

```qdx
pub fn greet(name: bytes) -> i64 {
  print("hello, " ++ name ++ "\n")
}

fn main() -> i64 { greet("qdx") }
```

```error
1:5: error: pub fn 'greet' uses ambient 'io' without declaring 'using (io)'
```

## Tests cannot reach the machine

Tests get no `io` and no arguments, so whether one passes depends only on its code. That is what lets `qdx test` keep results under a hash of the code they ran.

```qdx
fn greet(name: bytes) -> i64 {
  print("hello, " ++ name ++ "\n")
}
test greet_says_hello { greet("qdx") == 0 }

fn main() -> i64 { greet("qdx") }
```

```error
4:1: error: test 'greet_says_hello' uses the capability 'io', which is not available in tests
```

## Every case is handled

A `match` covers every case of a union and has no catch-all arm, so adding a case to a union makes the compiler point at each `match` that does not handle it yet.

```qdx
union light { red(), amber(), green() }

fn next(self: light) -> light {
  match self {
    red() => green(),
    green() => amber()
  }
}

fn main() -> i64 { 0 }
```

```error
4:3: error: match on 'light' is missing: amber
```
