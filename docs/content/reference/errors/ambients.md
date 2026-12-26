---
title: Ambients and mutability
weight: 11
---

Messages about ambients, capabilities and names that cannot change.

## uses ambient ... which is not bound by any 'with'

```qdx
ambient depth: i64

fn main() -> i64 { depth }
```

```error
'main' uses ambient 'depth' which is not bound by any 'with'
```

Bind the ambient with `with depth = ... { ... }` (or `with mut` for an `ambient mut`) around the call. A `test` gets the same error for any ambient it uses without binding it, apart from a capability, which has its own message below.

## uses the capability ..., which a test is not given

```qdx
fn greet() -> i64 { print("hi") }

test greet_writes_nothing_back { greet() == 0 }

fn main() -> i64 { greet() }
```

```error
test 'greet_writes_nothing_back' uses the capability 'io', which is not available in tests
```

A test reaches the OS through its subject, here through `print`, which asks for `io`. A test runs in a known state, so test the part of the subject that works on values, and keep the part that reads or writes in a function that `main` calls. A test that reaches `arg` or `arg_count` gets the same message for the `arguments` capability because tests must produce the same result on every run. Pass the value the function needs as a parameter instead.

## is a capability and cannot be bound with 'with'

```qdx
fn shout() -> i64 { with io = () { print("granted") } }

fn main() -> i64 { shout() }
```

```error
'io' is a capability and cannot be bound with 'with'
```

A capability such as `io` is a permission, so no code can grant it to itself. Declare it in `using` on a `pub fn` and let the call reach it from `main`, which holds every capability.

## runs code outside the program, so the ambient it names in 'using' must be a capability of type ()

```qdx
ambient depth: i64

extern qdx {
  fn raw_args() -> i64 using (depth)
}

fn main() -> i64 { with depth = 1 { raw_args() } }
```

```error
'raw_args' runs code outside the program, so the ambient it names in 'using' must be a capability of type ()
```

A function in an [`extern qdx` block]({{< relref "/reference/language/ambients" >}}) gives a result that can change between two runs of the same program, so it has to stand behind a capability, which a test is never given. A test can bind an ambient such as `depth` itself, so naming one does not keep the call out of tests. Name a capability such as `io` or `arguments` instead. A function that names nothing in `using` is refused while parsing, with `'raw_args' runs code outside the program, so it must name the capability it needs in 'using'`, and so is one with a body or type parameters, since the compiler provides the body.

## is in an 'extern qdx' block, but the compiler provides no such primitive

```qdx
extern qdx {
  fn raw_poke(at: pointer, value: i64) -> i64 using (io)
}

fn main() -> i64 { 0 }
```

```error
'raw_poke' is in an 'extern qdx' block, but the compiler provides no such primitive
```

An `extern qdx` block declares only the primitives whose result can change between runs, which are `raw_kernel_call`, `raw_args`, `raw_number_of`, `raw_pointer_at`, `raw_store_pointer` and `raw_pointer_word`. Every other built-in, `raw_poke` among them, computes only from its arguments and the memory the program made, so it needs no capability and is called directly.

## pub fn ... uses ambient ... without declaring 'using (...)'

```qdx
ambient depth: i64

pub fn current() -> i64 { depth }

fn main() -> i64 { with depth = 1 { current() } }
```

```error
pub fn 'current' uses ambient 'depth' without declaring 'using (depth)'
```

List every ambient a `pub fn` reaches and does not bind itself in `using (...)`. Conversely, declaring an ambient that is never used says `pub fn '...' declares unused ambient '...' in 'using'`, and an `impl` function cannot use an ambient not declared on its trait (`impl Function '...' uses ambient '...' not declared on trait '...'`). A function that uses an ambient cannot be taken as a function value, and a closure cannot mutate an `ambient mut`.

## cannot assign to immutable binding / read-only ambient

```qdx
fn main() -> i64 {
  let x = 1;
  x = 2;
  x
}
```

```error
cannot assign to immutable binding 'x'. Declare it with 'let mut'
```

Only `let mut` bindings and `ambient mut` declarations can be assigned with `=`. Assigning to a read-only `ambient` says `cannot assign to read-only ambient '...'`, binding an `ambient mut` with plain `with` says `mutable ambient '...' must be bound with 'with mut'` (and the reverse for a read-only ambient), and capturing a `let mut` variable in a closure says `a closure cannot capture mutable variable '...'`.
