# Macros, what is left (`K2`)

Status: 26 December 2026. Macros are built and documented in `docs/content/reference/language/macros.md` and `docs/content/internals/compiler.md`, with the reasons in `docs/content/internals/reasons.md`. Left are the modes that come with ownership, and reading code, which waits until something needs it. The section on `macro` is a draft of 27 December 2026.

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

## `macro`, the exit gate

A second word for code that is checked where it is used. Code is written the safe way first, and `macro` is for what the safe way cannot do.

| Word | Meaning |
| --- | --- |
| `fn` | Runs in the program. |
| `const fn` | An ordinary function that can also run in the compiler. One that returns `Code[T]` writes code, and that code is checked where it is written. |
| `macro` | Runs only in the compiler. What it writes is checked where it is used. |

```qdx
macro max(a: Code, b: Code) -> Code {
  code {
    let left = $a;
    let right = $b;
    if left > right { left } else { right }
  }
}

fn main() -> i64 { max!(3, 4) }
```

- **It can write any code**, which is expressions, statements, functions, types and `impl`s, with names made from text.
- **`Code` without a type** is a piece whose type is not known where the macro is written. `Code[i64]` and plain values are allowed too.
- **A call is written `name!(...)`** and its arguments are passed as code. The result goes where the call is, in a function, at the top of a file or in a `code` block. `!` alone is not used in qdx today.
- **Only `macro` has the `!`.** A `const fn` that writes code runs in `$(...)`, usually inside a function, so its caller sees an ordinary call with typed parameters. A macro can run an argument twice, add names and fail at the call, and the `!` says so.
- **It is not a value.** The program cannot call it, store it or pass it on. A macro can call any `const fn`, so the parts that calculate stay checked.

**What stays guaranteed.** The finished code gets the full type check, so a macro can stop a build and can never make a wrong program compile. Names bound in a macro never meet those of the caller unless the macro asks for it. A macro reads no files and no network. Syntax and names in a macro are checked where it is written, and only types wait. An error names the call and the line in the macro, and a command prints the code a macro made.

**This is an exception** to the rule in `reasons.md` that generic code is checked where it is written. It is kept to one word, which a search finds, and `std` uses it only where the safe way cannot do the job.

### When the safe way is enough

A `const fn` can ask for the type of a field with `f.as_field[X]()`, so it can also take many arguments of one type. This was tried on 27 December 2026 and works today.

```qdx
const fn pushes[E, T](start: Code[Vec[E]], items: Code[T]) -> Code[Vec[E]] {
  by_case(items, |c, held| c.fold(start, fn[F]|made, f| match f.as_field[E]() {
    Some(item) => {
      let value = held.get(item);
      code { $made.push($value) }
    },
    None() => fail_at(&f.at, "every item of a vec has the type of the first")
  }))
}

fn vec[E, T](first: E, ..others: T) -> Vec[E] {
  $(pushes[E, T](code { [first].to_vec() }, code { others }))
}
```

`as_field` is not there for `vec`. `fold_parts` and `map_parts` in `std/reflect` use it to find every part of one type in any value, which is how the compiler walks its own trees.

This `vec` has three limits.

- `let v: Vec[u8] = vec(1, 2, 3)` is refused, since the numbers become `i64` before the macro sees the `u8`.
- `vec()` needs a second function, since there is no first argument to give the type.
- The error for `vec(1, "a")` has no place of its own and shows `:0:0`. An item of a tuple should have the place of its argument.

A rest parameter with one type has none of them, and needs no macro. This is proposed and not built.

```qdx
pub fn vec[T](..items: Vec[T]) -> Vec[T] { items }
```

### What only `macro` can do

- The same `impl` for many types, written once.
- Functions made from a description, such as the client of a web API or the bindings of a C library.
- A changed copy of a function, such as one that remembers its results.

Nothing in `std` or the compiler needs one today. `std` has 49 `const fn`s that return code, and the compiler runs such functions in 71 places. In all of `std`, 62 `impl`s are written for one number type, and no trait has more than 8 of them. That code was written without `macro`, so libraries outside `std` will show more.

**When.** After `O1`, which changes how a piece holds its value, and when a library needs it.

### Still to decide

- **Names a reader cannot see.** After `getters!(User)` at the top of a file, nothing in the source says that `get_age` exists. Either the call lists the names it makes, or tools show them. Listing them is proposed, since a search for `get_age` then finds where it is made.
- **Order.** A macro that makes declarations runs before all names are known. A first idea is that it can use everything except what other macros make, and that a circle is an error.
- **Time.** What running these macros first costs a build has to be measured.

## Rejected

- **Tokens or a syntax tree as a second way to write code.** Tokens change less than the tree, and what a library writes in `code` changes less than both. A second way would also be the one place where nothing is checked. `macro` writes code with the same `code { ... }` and `$`.
- **Only ordinary code with types as values**, as Zig's `comptime`. It covers the same uses, but a mistake in generic code shows when someone uses it.
- **A constraint as a condition**, as in `if T: Show { ... } else { ... }`. An `impl` added or removed elsewhere would make the code take the other branch without an error.
- **The name of a group of functions as a constraint**, as in `F: deps`. A declared trait says in one place what it is, and a walk needs neither.
- **`extern` and permissions in the compiler.** The same source would no longer give the same program, a macro for Windows could not run on Linux, and building a project would run the code of its libraries against the outside.
