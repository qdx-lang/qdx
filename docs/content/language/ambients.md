---
title: Ambients
weight: 11
---

An `ambient` is a named value declared at the top of a file, as in `ambient depth: i64`, that every call below a `with` can read without it being passed. `with depth = 5 { ... }` gives it a value for the block and every call made from it, and a nested `with` gives a new value for its own block and leaves the outer one as it was afterwards. A function that reads an ambient no `with` above it has bound is refused. Ambients follow the [module]({{< relref "/language/modules#modules" >}}) rules, so one is private unless declared `pub ambient`, and another directory writes it with its address.

An `ambient mut` can also be given a new value with `name = expr`, or a new value for one field with `name.field = expr`, bound with `with mut`. The new value is seen by the rest of the block and goes back to the caller, through calls, `if`, `match` and `region`, as if each function took the value and returned the new one with its result. Nothing is shared, so the value is never changed under another reader. Any update made before a `?` returns an error is preserved, so a caller that wants to discard updates on error opens its own `with mut` around the call. A `?` inside an `if`, `match`, block, `and` or `or` whose value is used later is refused in a function that changes an `ambient mut` or has a [`&mut` parameter]({{< relref "/language/functions#mut-parameters" >}}), because the update could not go back with the error, so the `?` goes on the whole value instead. `let mut x = expr;` follows the same rule for a name inside one function.

A private function needs no list of the ambients it uses, since the compiler works them out from its calls. A `pub fn` lists every ambient its body reaches and does not bind itself, as in `pub fn read_file(path: string) -> result[bytes, io_error] using (io)`, so its signature shows everything it depends on. A missing ambient and one listed but not used are both refused. A `trait` function's `using` is part of the trait, and an `impl` may use those ambients or fewer, so a trait without `using`, such as `equality`, has no `impl` that reaches one.

Calls, tuples and records work out their parts from left to right, which is part of the language rather than a choice of the compiler, so a program that updates an `ambient mut` inside call arguments gets the same result in every build. A closure that reads an ambient captures its value where the closure is made, as it captures any other name, so calling it later under another `with` still sees the first value. A closure cannot mutate an `ambient mut`, and a named function that uses an ambient cannot be taken as a function value.

An ambient of type `()`, such as `io` in `std/os/sys`, carries no value and stands for a permission, so it is called a capability. `main` has every capability, a test has none, and `with` cannot bind one. A function asks for a capability by naming it in `using`, even when nothing in its body uses it, and its callers then need it too. That is how `print` and `read_file@std/os` ask for `io`, and `arg_count` and `arg` ask for `arguments`, so a test that reaches them is refused.

A primitive whose result can change between two runs of the same program, which is `raw_kernel_call`, `raw_args`, `raw_number_of`, `raw_pointer_at`, `raw_store_pointer` or `raw_pointer_word`, is declared in an `extern qdx` block with the capability it needs. The compiler provides its body, and calls to it then ask for that capability like calls to any function, so a test never reaches one.

```qdx
extern qdx {
  fn raw_args() -> pointer using (io)
}

fn main() -> i64 { raw_word(raw_args()) - 1 }
```

```status
0
```

- Each function in the block names a capability in `using`, since a test can bind any other ambient itself. It has no body and no type parameters, and it takes `pub` like any function.
- The block declares only those six primitives, since every other built-in, such as `raw_poke`, computes only from its arguments and the memory the program made. `raw_store_pointer` is one of the six because `raw_word` can read what it wrote as a number, and `raw_pointer_word` because it can read a number that `raw_store` wrote as a pointer.
- The six are reached only through such a block, so no call to one escapes its capability. `std/ptr` declares `raw_number_of`, `raw_pointer_at`, `raw_store_pointer` and `raw_pointer_word` under `io`, `std/os/syscall/linux` declares `raw_kernel_call` and `raw_args` under `io`, which a program calls with the address `@std/os/syscall/linux`, and `std/os/sys/arguments` declares `raw_args` and `raw_pointer_word` again under `arguments` for `arg_count` and `arg`.

```qdx
ambient mut next: i64

fn fresh() -> i64 {
  let id = next;
  next = next + 1;
  id
}

fn main() -> i64 {
  let (sum, count) = with mut next = 10 {
    let a = fresh();
    let b = fresh();
    (a + b, next)
  };
  sum + count
}
```

```status
33
```
