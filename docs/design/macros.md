# Macros, what is left (`K2`)

Status: 26 December 2026. Macros are built and documented in `docs/content/reference/language/macros.md` and `docs/content/internals/compiler.md`, with the reasons in `docs/content/internals/reasons.md`. Left are the modes that come with ownership, and reading code, which waits until something needs it.

## With ownership

`O1` (`ownership.md`) gives every value one owner, and macros come before it. `&T` does not exist until then, so the macros written first take `Code[T]` everywhere, and `O1` adds the modes with the rest of `std`.

**The type of a piece says how it holds its value**, in the spelling used everywhere else. `by_case` and `held.get` follow from it and need no other versions.

| A macro takes | Its fields are | Used for |
| --- | --- | --- |
| `Code[&T]` | `Code[&F]` | Showing, comparing, hashing, writing JSON |
| `Code[&mut T]` | `Code[&mut F]` | Changing fields in place |
| `Code[T]` | `Code[F]`, moved out of the value | Making a new value from an old one |

**Mistakes are found in two places.**

- Within one block, a move or a borrow is checked where the macro is written, with each `$` standing for a value of its type.
- Across blocks it is checked when the macro runs, in the finished function. Two blocks that each move the variable `v`, or one owned piece put in twice, are found there. The error names the macro and the call, and the program is never built.

**Lifetimes.** A piece names none, because a block or a `region` never does. The borrows in it are checked in the finished function.

**Fields a macro does not use** are dropped with the value, and a `linear` one is refused, as in any other function.

A wrong move or borrow within one block is found where the macro is written, and one across blocks when the macro runs.

## Reading code

A macro can take apart the code it is given with the form that writes it.

```qdx
match piece {
  code { $left + $right } => ...,
  _ => ...
}
```

This `match` needs the `_` that others do not have, since code has no fixed list of cases. The three libraries do not need it, so it is built when something does. It also lets a call mean something else when its argument is written another way, so a library should use it for speed or for messages.

## Open

- **Declarations.** A macro that makes functions or types needs names made from text. Nothing planned needs it. `R2` can give a list of declarations without it.

## Rejected

- **Tokens or a syntax tree as a second way to write code.** Tokens change less than the tree, and what a library writes in `code` changes less than both. A second way would also be the one place where nothing is checked.
- **Only ordinary code with types as values**, as Zig's `comptime`. It covers the same uses, but a mistake in generic code shows when someone uses it.
- **A constraint as a condition**, as in `if T: Show { ... } else { ... }`. An `impl` added or removed elsewhere would make the code take the other branch without an error.
- **The name of a group of functions as a constraint**, as in `F: deps`. A declared trait says in one place what it is, and a walk needs neither.
- **`extern` and permissions in the compiler.** The same source would no longer give the same program, a macro for Windows could not run on Linux, and building a project would run the code of its libraries against the outside.
