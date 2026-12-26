---
title: Tests
weight: 8
---

Messages about where a test stands and what its claim may be.

## a test follows the function it checks

```qdx
record Pair { left: i64 }

test lonely { 1 == 1 }

fn main() -> i64 { 0 }
```

```error
a test follows the function it checks
```

A [test]({{< relref "/reference/language/tests" >}}) belongs to the function just above it. Move it under that function's body or its other tests.

## test ... does not call ..., the function it belongs to

```qdx
fn double(n: i64) -> i64 { n * 2 }
test doubles { 2 == 2 }

fn main() -> i64 { 0 }
```

```error
test 'doubles' does not call 'double', the function it belongs to
```

A test checks its function, so its body calls it. A test that checks only the library or the language has no place in the program. If the test belongs to another function, move it under that one.

## test ... does not call ... on a type that uses the body it follows

```qdx
trait Sized { fn size(self) -> i64 }

record Dot { x: i64 }

record Line { x: i64 }

impl Sized for Dot { fn size(self: Dot) -> i64 { 1 } }

impl Sized for Line {
  fn size(self: Line) -> i64 { self.x }
  test size_is_one { Dot(x: 3).size() == 1 }
}

fn main() -> i64 { 0 }
```

```error
test 'size_is_one' does not call 'size' on a type that uses the body it follows
```

The call goes to the `impl` for `Dot`, so a mistake in the one for `Line` would not make this test fail. Call the function on a type of the `impl` the test stands in, here `Line(x: 3).size() == 3`. A test of a default body in a `trait` calls it on a type whose `impl` leaves the function out.

## ... has no body here, so its tests follow it in the impls

```qdx
trait Sized {
  fn size(self) -> i64
  test size_is_x { Line(x: 3).size() == 3 }
}

record Line { x: i64 }

impl Sized for Line { fn size(self: Line) -> i64 { self.x } }

fn main() -> i64 { 0 }
```

```error
'size' has no body here, so its tests follow it in the impls
```

Move the test into the `impl`, under the body it checks.

## the claim of test ... does not use the result of ...

```qdx
fn double(n: i64) -> i64 { n * 2 }
test ignores_it { let x = double(1); 2 == 2 }

fn main() -> i64 { 0 }
```

```error
the claim of test 'ignores_it' does not use the result of 'double'
```

The claim must depend on the call, directly or through `let`s, or it would hold whatever the function does.

## test ... must produce bool

```qdx
fn double(n: i64) -> i64 { n * 2 }
test counts { double(1) }

fn main() -> i64 { 0 }
```

```error
test 'counts' must produce bool, or be declared with stops "message"
```

Write what the value should be, as in `double(1) == 2`. For a function that should stop the program, declare the test with `stops` and the message.

## 'or' cannot join the parts of a claim

```qdx
fn double(n: i64) -> i64 { n * 2 }
test either { double(1) == 2 or double(2) == 4 }

fn main() -> i64 { 0 }
```

```error
'or' cannot join the parts of a claim. Write one test for each case
```

A claim that holds one way or another does not pin a rule. Each case gets its own test and name.

## a claim is comparisons, calls, names and fields joined with 'and'

```qdx
fn double(n: i64) -> i64 { n * 2 }
test branches { if double(1) == 2 { true } else { false } }

fn main() -> i64 { 0 }
```

```error
a claim is comparisons, calls, names and fields joined with 'and'. Move anything else into a let or a function
```

The claim has one shape so a failure can be reported part by part. Branches and other work go in a `let` before it, or in a function.

## a claim's parts are joined by 'and' without parentheses

```qdx
fn double(n: i64) -> i64 { n * 2 }
test grouped { double(1) == 2 and (double(2) == 4 and double(3) == 6) }

fn main() -> i64 { 0 }
```

```error
a claim's parts are joined by 'and' without parentheses. Remove the parentheses
```

The parts of a claim are what stands between its `and`s, as written. Parentheses around some of them would make that group one part, and a failure inside it could not say which comparison failed. `and` gives the same result however it is grouped, so the parentheses add nothing.

## a test's claim is its value

```qdx
fn double(n: i64) -> i64 { n * 2 }
test checks { expect(double(1) == 2); double(1) == 2 }

fn main() -> i64 { 0 }
```

```error
a test's claim is its value. Write the condition as the claim, not inside 'expect'
```

## ... is a test

```qdx
fn double(n: i64) -> i64 { n * 2 }
test doubles_one { double(1) == 2 }

fn main() -> i64 { if doubles_one() { 1 } else { 0 } }
```

```error
'doubles_one' is a test. Tests are run by the test runner, not called
```
