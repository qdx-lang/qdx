# Stored closures that work for every type (`G1`)

Status: approved, 24 December 2026. `trait C` as a parameter is built and documented in `docs/content/reference/language/generics.md` and `docs/content/reference/language/functions.md`, and `std/reflect` is built on it. What is left is how such a closure is stored once `O1` is built. Today a stored one is a union with a `match`.

## Storing such a closure

A closure with a type parameter can be put in a record, a union, a list or an option. That works today, and it stays when ownership comes.

`ownership.md` has two forms of closure, and both apply.

- **Static** is the ordinary form, as in `G: fn[F: C](F) -> R`. Each closure gets its own copy of the function it is passed to, and its calls can be inlined.
- **Dynamic** is written `dyn fn[F: C](F) -> R`, behind `&`, `box`, `rc` or `arc` as any other `dyn`.

An ordinary `dyn fn` holds the address of its code. This one cannot hold one address, since an `i64` and a `string` need different code. It holds the number of the closure, and the compiler makes one table of addresses for each type the program calls such closures with. The whole program is known when it is compiled, so every type and every closure is known too. A call reads the address from the table of its type, which is one read more than an ordinary `dyn` call.

- **The caller picks the table when the program is compiled**, because it knows the type of the value it passes.
- **Only what is used is made.** A closure gets code for a type when a call with that type can reach it.
- **It does not cross into another language.** An `extern` cannot take one, since the other side cannot name a type.

A `dyn` call costs one read more than an ordinary `dyn` call. Both forms are built with the closures of `O1`.
