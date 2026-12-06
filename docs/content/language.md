---
title: The language
weight: 2
---

Everything qdx has, on one page. Each rule comes with a program, and the status or output shown under it is what that program produced when the project was last built.

## Programs

- A program is a directory, or one source file. It is made of every `.qdx` file in that directory, `core`, and every other directory its code [addresses]({{< relref "#modules" >}}).
- A file contains declarations of functions (each optionally followed by its tests), constants, ambients, records, unions, components, worlds, traits and impls, along with [`target os` blocks](#code-for-each-os) and [`extern qdx` blocks](#ambients-and-let-mut). They can appear in any order and in any file.
- Execution starts at `main`, declared in the program's own directory as `fn main() -> i64` or `fn main() -> result[i64, E]` where `E` has `shown` (or is `never`). When `main` returns `i64` or `ok(value: status)`, that number is the exit status. When it returns `err(error)`, the program writes `error: ` and the shown error to standard error and exits with status 1. The operating system keeps the lowest eight bits.
- There are no comments.

```qdx
fn main() -> i64 { 42 }
```

```status
42
```

## Types

| Type | Values |
| --- | --- |
| `u8` `u16` `u32` `u64` | Whole numbers from 0 that fit in 8, 16, 32 or 64 bits. |
| `i8` `i16` `i32` `i64` | Whole numbers with a sign that fit in 8, 16, 32 or 64 bits, from -128 to 127 for `i8` and from -9223372036854775808 to 9223372036854775807 for `i64`. |
| `u8x32` `u16x16` `u32x8` `u64x4` `i8x32` `i16x16` `i32x8` `i64x4` | 256-bit [SIMD vectors](#simd-vectors) holding 32, 16, 8 or 4 integer lanes. |
| `bool` | `true` and `false`. |
| `bytes` | A fixed run of bytes, usually text. |
| `never` | No values. The type of an expression that does not finish. |
| `entity` | A handle to one entity of a world. It can be compared with `==` and `!=`, and has no arithmetic. |
| a record | One value for each declared field. |
| `(A, B, ...)` | A [tuple](#tuples) holding values by position (`()` for zero elements, `(T,)` for one). |
| a union | One of its declared cases, with that case's fields. |
| `name[type, ...]` | A record or union with [type parameters](#type-parameters), given its type arguments. |
| `list[T]` | A [list](#lists) of values of type `T`. |
| `vec[T]` | A [vector](#vectors) (contiguous growable array) of values of type `T`. |
| `fn(A, B) -> R` | A [function value](#function-values) taking an `A` and a `B` and giving an `R`. |
| a world | One version of that world. See [the engine]({{< relref "engine#worlds" >}}). |

Nothing is converted automatically from one type to another. The one exception is `never`, which is accepted wherever any type is expected.

### Integer types

Arithmetic on every integer type wraps around past either end in every build. Code that needs overflow detection uses `checked_add`, `saturating_add` and the rest on [the library page]({{< relref "library#integers" >}}), which cost a check only where they are called. Two integer types never mix, so `+`, `==` and every other operator require two values of the same type, and an error names both.

A conversion is a call with the type's name, as in `u32(x)` or `i64(x)`. It keeps the lowest bits that fit the new type and reads them as that type, so `u8(300)` is 44 and `i8(u8(200))` is -56, and widening a signed value fills with copies of its sign. `x.try_into()` gives `missing()` instead when the value does not fit the type its result goes to.

```qdx
fn main() -> i64 {
  let small: u8 = 200;
  let wrapped: u8 = small + 100;
  let fitted: maybe[i8] = small.try_into();
  if wrapped == 44 and i8(small) == -56 and fitted == missing() { 0 } else { 1 }
}
```

```status
0
```

A number with no written type takes its type from how it is used across the function, so `let x = 5` followed by a use that needs a `u32` makes `x` a `u32`. If nothing constrains its type, a number defaults to `i64`. Before a dot, it takes the integer type that declares the called function, so `65.byte()` is a `u8`. Counts and positions, such as `len()`, `slice` and `arg_count()`, stay `i64`.

## Literals

A number literal is decimal digits, or `0x` and 1 to 16 hexadecimal digits from `0`-`9`, `a`-`f` and `A`-`F`, with `_` allowed between digits (as in `1_000_000` or `0xff_00`), and its type comes from how it is used, as [integer types](#integer-types) describes. A decimal literal must fit its type as it is written, and a `-` written right before it counts, so `-128` fits an `i8`. A hexadecimal literal gives the bits of its type and must fit its width, so `0xFF` is 255 as a `u8` and -1 as an `i8`, and `0xFFFFFFFFFFFFFFFF` is -1 as an `i64`. A `bytes` literal sits between double quotes on one line. Inside it, `\n` is a line end, `\t` a tab, `\\` a backslash, `\"` a double quote, and `\x41` the byte with that hexadecimal value, written with two hexadecimal digits.

```qdx
fn main() -> i64 { "a\tb\n\\\"\x41".len() }
```

```status
7
```

A character literal is one byte between single quotes, and it is a number literal with the value of that byte: `'a'` is 97, so `b.byte_at(i) == 'a'` compares two `u8`s. It takes the same escapes, except that it writes its own quote as `\'` and a double quote as plain `"`.

```qdx
fn main() -> i64 { if 'a' == 97 and '\n' == 10 and '\'' == 39 and '"' == 34 { 1 } else { 0 } }
```

```status
1
```

## Names

A name is made of letters, digits and underscores and cannot start with a digit. The reserved words are `fn`, `record`, `union`, `let`, `if`, `else`, `match`, `true`, `false`, `and`, `or`, `not`, `region`, `component`, `world`, `keeps`, `const`, `pub`.

Every top-level name is unique within its directory, because functions, tests, constants, ambients, records, unions, union cases, components, worlds and traits all share one set of names there, and none of them can take the name of a built-in function or a built-in type. A function that takes `self` is the exception, because it belongs to its `self` type, so one directory can declare `size` for `point` and `size` for `box`. Two such functions still need different `self` types. Two concrete types with the same name and different arguments differ, so `total` can be declared for `list[step]` and for `list[arm]`, and a call finds the one whose type matches the value before the dot. A `self` whose type has a type parameter, as `list[T]` has, covers every type of that name, so it stays the only function of its name for `list`, and a `self` whose type is a type parameter covers every type, so its name is the only one of that name in the directory. A plain function, constant or type cannot share a name with a function that takes `self`. A built-in that takes `self` belongs to its type in the same way, so a program can declare `len` for its own type but not for `bytes`. Names made by `let`, parameters and `match` patterns are separate, and a later one hides an earlier one, or a constant of the same name.

## Modules

A directory is a module. All the `.qdx` files in it share their names, with no imports. A subdirectory is a separate module.

A name is written in one of two ways.

- **Bare**, as `parts.joined(", ")`. It is looked up in the directory of the file, then in `core`, then in the root of `std`, the files directly in `std/`, and the first place that declares it wins. So a program can declare its own `sorted` or `found`, and a name added to `core` or `std` later can never break it. The root of `std` is read only when a bare name is found in neither the file's directory nor `core`, and a `pub` name there may not repeat one in `core`, so a bare name has one meaning.
- **With an address**, as `step@engine/physics(w)`. The address is the path of another directory, written from the workspace, which is the directory the compiler runs in. The first part of the path is a root, one of the workspace's top-level directories. The name must be declared `pub` there.

A declaration is private to its directory unless `pub` comes before it. `pub` goes before `fn`, `record`, `union`, `const`, `ambient`, `component`, `world` and `trait`. The fields of a `pub` record and the cases of a `pub` union are public with it, and so are the functions and unions a `pub` world makes. A `pub` declaration cannot use a private type, because no other directory could name it.

```text
arena/                 a program
  main.qdx             fn main() -> i64 { area@arena/shapes(box(width: 2, height: 3)) }
  shapes/
    shapes.qdx         pub union shape { circle(radius: i64), box(width: i64, height: i64) }
                       pub fn area(s: shape) -> i64 { ... }
                       fn rounded(value: i64) -> i64 { ... }
```

- An address follows the name and comes before type arguments, as in `pair@shapes[i64, i64]` and `first@shapes(items, 0)`.
- `core` is part of the language. It is kept beside the compiler and its names are always written bare, so `hasher@core` is refused. It is also the directory of the integer types, `bool` and `bytes` for [dot calls](#calls-with-self).
- The standard libraries under `std` (`std/bench`, `std/cli`, `std/crypto/blake3`, `std/crypto/sha256`, `std/io`, `std/os/linux`, `std/process`, `std/sys/clock`, `std/sys/fs`, `std/sys/process`, `std/testing`) are ordinary modules kept beside `core`, loaded only when a program addresses them, as `read_file@std/io(path)`.
- The cases in a `match` are found in the union being matched, so an arm never has an address.
- A record or case being made is found in the type its position expects, so `box(width: 2, height: 3)` needs no address where a `shape@arena/shapes` is expected. With no expected type, write `box@arena/shapes(width: 2, height: 3)`.
- Two directories can declare the same name without a collision, because every reference from one to the other carries the path.
- Every function in the program's own directory, and in the directories inside it that the program uses, is checked whether anything calls it or not. A function in any other directory is checked when the program reaches it, from `main`, a test or another function being checked, so a large library costs only what is used.
- No two directories may depend on each other, directly or through others. A directory depends on another when it uses a name declared there, in a body, a signature or a field. So the directories of a program always form layers, and two functions that call each other belong in one directory.
- The facts about the machine are in `core/machine` and Linux's own calls and numbers in `std/os/linux`, each a directory of its own written with its address, as in `page_size@core/machine` and `sys_write@std/os/linux`. The [library]({{< relref "library#the-machine" >}}) lists them.

To find what a name means, search the directory in its address for `pub fn step`. For a bare name, search the file's own directory, then `core/`, then the files directly in `std/`. A bare name after a dot is searched first in the directory of the value's type, before the file's directory or `core/`, using its receiver type (for example `fn size(self: point`).

### Opaque types

A record or union declared `pub opaque` can be named, passed on and returned by other directories, but only its own directory can make its cases, read its fields or `match` on it. Other directories use the functions it makes `pub`. This is how a type keeps an invariant on its contents, such as a tree that must stay balanced, since no other code can build one by hand. Its fields may use the directory's private types, since no other directory sees them.

```text
pub opaque union bag ordered as bag_entries { empty_bag(), bag_node(name: bytes, rest: bag) }

pub fn bag_entries(b: bag) -> list[entry] { ... }
```

Two values of an opaque type can hold the same thing in different layouts, so comparing their layouts would give the wrong answer. An opaque type therefore says how it is compared, after its name and type parameters:

- `compared as f`: `a == b` means `f(a) == f(b)`. The type has no order.
- `ordered as f`: the same, and `a < b` means `f(a) < f(b)`.
- Neither: the type cannot be compared at all.

`f` is a function of the same directory, with no constraints and the same type parameters as the type, taking one value of the type. Its result must be comparable, or ordered for `ordered as`. The meaning holds everywhere, inside the type's own directory too. A record or list that holds an opaque value compares that field through `f` as well. The values `f` makes for a comparison are given back as soon as it ends.

`opaque`, `compared`, `ordered` and `as` are contextual words rather than reserved keywords, so they mean this only in these places.

## Code for each OS

A `target os` block declares what differs between the operating systems the compiler can build for. It has a branch for each OS, and each branch holds declarations.

```qdx
target os {
  linux => {
    const path_separator = "/"
  },
  windows => {
    const path_separator = "\\"
  }
}

fn main() -> i64 { path_separator.len() }
```

```status
1
```

- Every OS has a branch, `linux` and `windows`, and there is no `_` branch, just as a `match` has no catch-all arm. A block without a branch for an OS is refused, and the error lists the missing OSes.
- A branch holds declarations written as at the top level of a file, with `pub`, notes and tests as anywhere else. A name declared in a branch belongs to its directory like any other, used bare there and with its address elsewhere.
- A build keeps the branch for the OS it builds for, and checks the whole program again for every other OS, so a mistake in another OS's branch is caught on any machine. A name declared in the branches for only some OSes can be used only from those branches. This adds one extra type-checking pass per additional OS.
- A block sits at the top level of a file, never inside a branch or a function. A function whose body differs per OS calls a function that the block declares, so every OS's version is in one place.

## Functions

A function names each parameter with its type, and its result type after `->`. The body is a block, and the block's value is the result. There is no `return`. Arguments are passed by position.

```qdx
fn area(width: i64, height: i64) -> i64 { width * height }

fn main() -> i64 { area(6, 7) }
```

```status
42
```

## Calls with `self`

A function whose first parameter is named `self` is called with a dot, so `value.name(rest)` calls `name` with `value` as its first argument. Every other function is called with its arguments in brackets. Each function has one form, decided by its declaration, and the compiler refuses the other form and shows the right one.

```qdx
record point { x: i64, y: i64 }

fn moved_right(self: point, by: i64) -> point { point(x: self.x + by, y: self.y) }

fn main() -> i64 {
  point(x: 1, y: 2)
    .moved_right(10)
    .moved_right(30)
    .x
}
```

```status
41
```

- **Declaring.** Inside the body, `self` is a parameter like any other. Its type is written as any other is, including with type parameters, as in `fn count[T](self: list[T]) -> i64`.
- **Calling.** The value before the dot is the first argument, so it is worked out before the arguments in brackets. An address and type arguments follow the name, as in `p.shown@texts()` and `items.count[bytes]()`.
- **Finding the function.** A dot call looks first for a function declared for the type of the value before the dot in that type's directory, then in the file's own directory, then in `core`, then among the built-ins, and the first that declares the name for that type wins. A directory that declares the name only for other types is passed over, so a program's own `contains` for `point` leaves `text.contains("a")` to `core`. Trait functions belong to their traits rather than to a type's directory, so a program's own `trait shown` still wins over `core`'s `shown` on `bool` and `list`. The directory of the integer types, `bool` and `bytes` is `core`. For a type parameter it looks in the directory of each trait the parameter is constrained by. So once a program holds a world from `engine/physics`, `w.step()` needs no address, and a type's own function wins over one of the same name declared elsewhere. A function found this way takes no address, and the compiler refuses one. A function declared anywhere else is written with its address.
- **A value typed by its use.** A bare case such as `box(width: 2, height: 3)` gets its type from where it is used, so before a dot it has no type to look in. The call is then found by name, in the file's own directory and then `core`, and that function's `self` gives the value its type. If the type's own directory also declares the name, the compiler refuses the call rather than pick one silently, and the value is written with its address, as `box@arena/shapes(width: 2, height: 3)`. If the directory found declares the name for more than one type, nothing gives the value a type, so it needs its address in the same way.
- **Fields and calls.** `p.x` reads a field and `p.moved_right(1)` calls a function, so the brackets tell them apart. A `self` function cannot share its name with a field of its `self` type.
- **Chains** may break before a dot, so a pipeline can put one step on each line and read in the order it runs.
- **Records and union cases** are not functions, so they are always made as `point(x: 1, y: 2)`.

A function takes `self` when its first parameter is the value it works on, which is the value a reader would name as the subject of the call, as in `items.len()`, `text.slice(0, 4)`, `n.to_text()` and `m.with_entry(key, value)`. It stays a plain call in four cases.

- Its first argument is a message, or a position an error is reported at, as in `panic("negative score")`.
- Its first argument is a number or a `bool` that selects something, as in `arg(0)` and `largest[u32]()`.
- It hands its first argument to the system, such as a path, a file descriptor or an address, as in `read_file(path)` and `halt(7)`.
- Its first arguments are parts of equal standing with no subject among them, as in `area(width, height)` above.

[The library]({{< relref "library" >}}) shows each function in the form it is called.

## Function values

A function's name written where a value goes gives the function as a value, whose type `fn(A, B) -> R` lists the parameter types and the result. A value of that type is called like a function, and the call is checked against its type.

```qdx
record rule { name: bytes, apply: fn(i64) -> i64 }

fn double(n: i64) -> i64 { n * 2 }

fn twice(k: i64) -> i64 { k * 2 }

fn run(self: rule, value: i64) -> i64 { (self.apply)(value) }

fn main() -> i64 {
  let first = rule(name: "a", apply: double);
  let second = rule(name: "a", apply: twice);
  print(first.show() ++ " " ++ (first == second).show() ++ " " ++ first.run(21).to_text() ++ "\n")
}
```

```output
rule(name: "a", apply: fn#332ae74088cee6e2) true 42
```

- **Naming one.** A generic function takes its type arguments, written as `first[i64]` or worked out from the type expected where it is used. A `self` function is named the same way, and when its name belongs to several types the expected type's first parameter chooses, so `let size_of: fn(box) -> i64 = size` picks the `size` for `box`. A name that still matches more than one function is refused. A test cannot be taken as a value.
- **Calling one.** `f(a, b)` calls the value `f`. A field holding a function is called through brackets, as in `(self.apply)(value)`, because `self.apply(value)` is a dot call, and a dot call finds its function by the type of the value before the dot. A parameter or `let` of a function type hides a function of the same name, as any later name hides an earlier one.
- **What a value is.** A function value is its code. Two functions with the same parameter types, result and body are the same value whatever they and their parameters are called, which is why `first == second` is true above. Renaming a function never changes its value, while editing its body does. The code is known by its BLAKE3 hash, worked out from the checked body, so the hash is the same in every build and on every machine.
- **Traits.** Every function type has `equatable`, `ordered`, `hashed`, `shown`, `encoded`, `decoded` and `reported` from `core`, and any trait a program derives, so a record or union holding functions keeps every trait it derives. Values are ordered by their hashes. `show` gives `fn#` and the first 16 hex digits of the hash, never a name. Encoding writes the 32-byte hash, and decoding finds the function of the program with that hash and type, or gives `unknown_function(hash)` when the program has none, so a saved value never loads as different code. A closure that captures values goes through them as well, after its code, as described below.
- **Shape functions.** The functions and closures of type `F` a program takes as values are its cases, in ascending order of hash. `case_count[F]()` counts them, `f.case_index()` gives a value's place, `function_hash_at[F](index)` gives the 32-byte hash at a place, and `f.function_hash()` gives a value's own. `function_at[F](index)` gives the function at a place, and stops the program outside them or at a closure, which cannot be made without its captured values. `case_name` and `case_name_at` are refused, since a function value has no name. In a derived body, `fold` walks a closure's captured values in order, with no names, and finds none in a plain function, and `build self case` makes the function at that place, or the closure there from the values its body builds.
- **Where they cannot go.** A world's component holds only integers (`u8` to `u64`, `i8` to `i64`), `bool` and `entity`, so it cannot hold a function.

A closure writes a function where its value is used, as in `|a, b| a * 10 + b`, or `|| 7` for one with no parameters. Its parameter and result types come from the function type expected where it is written, so they are never written on the closure, and a closure with no expected type, as in `let f = |x| x + 1`, is refused with the form that gives it one. The body is an expression, so a longer one is a block, as in `|x| { let y = x * 2; y + 1 }`.

```qdx
fn twice[T](f: fn(T) -> T, x: T) -> T { f(f(x)) }

fn add_one(n: i64) -> i64 { n + 1 }

fn main() -> i64 {
  let inc: fn(i64) -> i64 = |x| x + 1;
  print(twice(|s| s ++ "!", "hi") ++ " " ++ (inc == add_one).show() ++ "\n")
}
```

```output
hi!! true
```

A closure is a function whose code is its body, so `|x| x + 1` is the same value as `add_one` above, with the same hash. A closure may also use the names of the function around it, such as a `let` or a parameter, and it captures their values when it is made. Values never change, so there is nothing more to choose about how a name is captured.

```qdx
fn adder(k: i64) -> fn(i64) -> i64 { |x| x + k }

fn main() -> i64 {
  let five = adder(5);
  print(five(10).to_text() ++ " " ++ (five == adder(5)).show() ++ " " ++ (five == adder(6)).show() ++ " " ++ five.show() ++ "\n")
}
```

```output
15 true false closure#e3a69cfa5d4a341e(5)
```

A closure's contents are its code and its captured values, so two closures made apart are equal when both match. `show` gives `closure#`, the first 16 hex digits of the code's hash, and the captured values in the order the body first uses them, never their names. Ordering, hashing and encoding go through the captured values after the code, and decoding rebuilds the closure from them. A trait used on a function type is required on a closure's captured values only where that closure can reach the trait's use, or for every closure of the type when the trait constructs values from outside, as `decode` does. When a captured value lacks the trait, the closure is refused where it is written, naming the captured variable, its type and the place the trait is used. That way, a closure capturing a value with no `==` or `<`, such as a world, can still be called, passed and kept even in a program that compares or shows other closures of the same type.

A trait is the form for behaviour that belongs to a type, so `items.sorted()` sorts by the order the item type has everywhere. A function value is the caller's choice for one call. Use a function value only when callers choose different behaviour for the same type, since a search for a function's name finds where it is passed but not what a call through a parameter reaches.

## Tests

A function's tests come right after its body. Each states one rule the function keeps, as a name, and checks it with one claim.

```qdx
fn round_score(first_die: i64, second_die: i64) -> i64 {
  let sum = first_die + second_die;
  if first_die == second_die { sum * 2 } else { sum }
}
test a_double_scores_twice_the_sum { round_score(6, 6) == 24 }
test any_other_roll_scores_the_sum { round_score(2, 5) == 7 }

fn main() -> i64 { round_score(1, 2) }
```

```status
3
```

- **Where:** a test can stand only after a function's body, or after another test of the same function. That function is its subject. Since qdx has no comments, a function's tests are also its documentation, and moving or deleting a function takes its tests with it.
- **Name:** a test's name shares the directory's names with its functions, so it must be unique there. Name it after the rule, as above. A test cannot be called.
- **Body:** a block of `let`s, then the claim, which is the block's value and must be a `bool`.
- **The claim** is made of comparisons and calls joined with `and`, with no parentheses around any group of them, and any call may follow `not`. It cannot contain `or`, `if` or `match`, so write one test for each case and put any other work in a `let` or a function. `expect` cannot be used in a test.
- **The subject:** the body must call its subject, and the claim must use that call's result, directly or through `let`s. A test that checks only the library or the language is refused.
- **Capabilities:** a test is given no [capability](#ambients-and-let-mut), so one that reaches `print`, a file, another program, `arg` or `arg_count` is refused, and its result never depends on the command line.

A test that checks that its subject stops the program writes `stops` and the message, the text after `error:` in what the program writes:

```text
fn checked_score(points: i64) -> i64 { if points < 0 { panic("negative score") } else { points } }
test negative_scores_stop stops "negative score" { checked_score(-1) }
```

Tests are checked every time a program is compiled, and never run as part of it. An executable holds only `main` and what it reaches. [`qdx test`]({{< relref "commands#run-the-tests" >}}) runs them, each in its own process, and reports a failing claim with the values it compared.

`test` and `stops` are contextual words rather than reserved keywords, so they mean this only in these places.

## Constants

A constant names a value that the compiler works out once. It is made of literals, other constants and operators. A `bool` or `bytes` constant has that type, while a number constant is untyped. It is computed with exact precision and no wrapping, and each use gives it a type just like a literal written there, so `const mask = 0xFFFFFFFF` is a `u32` where a `u32` is needed and must fit wherever it is used. It is used by its name, without parentheses.

```qdx
const page = 4096

const word = 8

const words_per_page = page / word

fn main() -> i64 { words_per_page - 500 }
```

```status
12
```

Constants can appear in any order. A constant defined in terms of itself, or one that divides by zero, is a compile error.

`embed(path)` in a constant is the contents of a file, read when the program is compiled, as `bytes`. The path is made of literals and constants, and is relative to the directory of the source file that holds the constant. It may not start with `/` or contain `..`, so it stays inside that directory. A missing file is a compile error. `embed` cannot be used outside a constant.

```text
const greeting = embed("data/greeting.txt")
```

## Blocks and let

A block is a sequence in braces. Every line but the last ends with a semicolon and is either a `let` or an expression whose value is dropped. The last line has no semicolon and is the value of the block. A block that is empty or ends with a semicolon produces `()`.

A statement that starts with `if`, `match`, `with`, `region` or `{` ends at its closing brace, as in Rust, so it needs no semicolon when its value is `()`, as `if late { count = count + 1; }` is. Such a statement whose value is not `()` is refused, since nothing would use it, and an operator right after its brace is refused too, since the statement has already ended. Writing it in parentheses makes it an ordinary expression again, as in `(if a { 1 } else { 2 }) + 3`.

`let` names a value from the next line to the end of its block. The name cannot be assigned again, but a later `let` can reuse it. A type may be written after the name: `let total: i64 = 0;`. A tuple can be taken apart in a `let`, including nested tuples and `_` to ignore an element: `let (a, _) = pair;`.

```qdx
fn main() -> i64 {
  let sum = 2 + 3;
  let sum = sum * 2;
  let inner = { let sum = 100; sum + 1 };
  sum + inner
}
```

```status
111
```

## Operators

From loosest to tightest:

| Operators | Operands | Result |
| --- | --- | --- |
| `or` | `bool` | `bool` |
| `and` | `bool` | `bool` |
| `not` | `bool` | `bool` |
| `==` `!=` | two values of one type that can be [compared](#comparing-values) | `bool` |
| `<` `<=` `>` `>=` | two values of one type that has an [order](#comparing-values) | `bool` |
| `&` `\|` `^` `<<` `>>` `>>>` | two integers or SIMD vectors of one type (16-, 32- and 64-bit lanes for shifts), or for a shift any integer count | the type of the left side |
| `+` `-` | two integers or SIMD vectors of one type | that type |
| `++` | two `bytes`, two lists of one type, or two `vec`s of one type | the same |
| `*` `/` `%` | two integers of one type (and `*` on 16- and 32-bit SIMD vectors) | that type |
| `-` `~` before a value | an integer (and `~` on a SIMD vector) | its type |
| `.field`, `.0`, `?` | a record, a tuple, or a `result` or `maybe` | the field's or element's type, or its unwrapped value |

The six comparisons share one level and do not chain, so an expression holds at most one without parentheses. `+`, `-` and `++` share one level. Arithmetic groups from left to right. `.field`, calls and `?` share the tightest level and group from left to right, as in `read_file@std/io(path)?.len()`. `and` and `or` skip their right side when the left side already decides the result.

`/` rounds toward zero and `%` has the sign of its left side. Dividing by zero stops the program, and the smallest value of a signed type divided by -1 gives itself. An unsigned type compares by its unsigned value.

The bit operators work on the bits of their type's width:

| Operator | Result |
| --- | --- |
| `a & b` | each bit set in both |
| `a \| b` | each bit set in either |
| `a ^ b` | each bit set in exactly one |
| `~a` | each bit flipped, the same as `a ^ -1` |
| `a << n` | the bits moved left by `n`, with zeros coming in: `a` times 2 to the `n`, wrapped |
| `a >> n` | the bits moved right by `n`, with copies of the sign bit coming in: `a` divided by 2 to the `n`, rounded down |
| `a >>> n` | the bits moved right by `n`, with zeros coming in |

A shift by `n` is `n` shifts by one, so a count of the width or more gives 0, or -1 for a negative `a` under `>>`. `>>` brings in zeros for an unsigned type. A negative count stops the program with an error.

A bit operator has no order with arithmetic or with a different bit operator, so mixing them needs parentheses: `(x >> 4) & 15`, not `x >> 4 & 15`. `&`, `|` and `^` chain with themselves, as in `a | b | c`, and group from the left. Shifts do not chain. Comparisons come after all of them, so `x & 1 == 0` is `(x & 1) == 0`.

```qdx
fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count((12 & 10) == 8) + count((12 | 10) == 14) + count((12 ^ 10) == 6) + count(~0 == -1)
    + count(1 << 64 == 0) + count(-7 >> 1 == -4) + count(-1 >>> 60 == 15) + count(0xff == 255)
}
```

```status
8
```

```qdx
fn main() -> i64 { 2 + 3 * 4 - 10 / 4 - 7 % 4 }
```

```status
9
```

```qdx
fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count(1 < 2 and not (2 < 1)) + count(false or 3 >= 3) + count(true != false)
}
```

```status
3
```

### Comparing values

`==` and `!=` ask whether two values are the same, and `<`, `<=`, `>` and `>=` put them in order. Both sides have one type, and the right side takes its type from the left, so `items == []` needs nothing more.

| Type | Same when | Order |
| --- | --- | --- |
| an integer type | Same number | By value (unsigned for `u8` to `u64`) |
| `bool` | Same value | None |
| `entity` | Same entity | None |
| `bytes` | Same bytes | Byte by byte, each a value from 0 to 255. A shorter run that starts the longer one comes first, so `"ab" < "abc"` and `"ab" < "b"`. |
| a record or tuple | Every field or element is the same | Field by field, in declared order |
| a union, list or `vec` | Same case and every field is the same | By case, in declared order, then field by field. For a list or `vec`, item by item, with a shorter one that starts the longer one first. |
| a SIMD vector | Every lane is the same | None |
| a function value | Same code hash (and same captured values for a closure) | By code hash, then captured values |
| an [opaque type](#opaque-types) | Through its view, if it gives one | Through its view, if it gives `ordered as` |
| a world | Same contents: see [comparing worlds]({{< relref "engine#comparing-worlds" >}}) | None |

A record, union or list can be compared when all its field types can be, and has an order when all its field types have one. A value is never compared by its address in memory, so two records made apart with the same fields are equal. Comparing two values takes time that grows with the part they share.

Integer types, `bool`, `bytes`, `entity` and worlds are compared by the machine. Every other type is compared by ordinary functions: `a == b` is `a.equals(b)`, `a != b` is `not a.equals(b)`, and `a < b` is `a.order(b) < 0`, with the names looked up from the file as the brackets of a list are. The traits `equatable` and `ordered` give `equals` and `order` to every record and union whose fields have them, by derived bodies, and a directory can write its own `impl` for one of its types instead. In a generic function, each comparison on a type parameter is worked out for the type it is copied for, so comparing `i64` keys in a generic map costs the same machine comparison as it does anywhere else. A derived comparison follows a field of the same type in its last position in constant stack, as the `tail` of a list, and any other such field uses stack, which grows as needed.

```qdx
record point { x: i64, y: i64 }

fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count(point(x: 1, y: 9) == point(x: 1, y: 9)) + count(point(x: 1, y: 9) < point(x: 2, y: 0))
    + count([1, 2] < [1, 3]) + count([1] < [1, 2])
}
```

```status
4
```

`++` appends bytes, lists or `vec`s. For `bytes`, `a ++ b` is the bytes of `a` followed by the bytes of `b`. It sits on the same level as `+` and `-`, and nothing is converted automatically, so a number goes through `to_text` first. A chain such as `a ++ b ++ c` is allocated in one piece, evaluating its parts left to right and copying each once into a single block.

```qdx
fn main() -> i64 {
  let x = 7;
  print("x is " ++ x.to_text() ++ "\n")
}
```

```output
x is 7
```

## if

`if` chooses between blocks and produces the value of the one it runs. The condition is a `bool` and every branch produces the same type. When `else` is omitted, it defaults to `else { () }`, so the `then` branch must produce `()` (or `never`).

```qdx
fn digits(self: i64) -> i64 {
  if self < 10 { 1 } else if self < 100 { 2 } else { 3 }
}

fn main() -> i64 { 5.digits() * 100 + 50.digits() * 10 + 500.digits() }
```

```status
123
```

## Tuples

A tuple groups unnamed values of any types in order. `()` is the empty tuple, `(T,)` holds one value and needs the trailing comma so it is not read as a value in parentheses, and `(A, B, ...)` holds any number of values. The same forms write a tuple's type and its value, and the values are worked out left to right.

An element is read by its position from 0, as in `t.0` and `t.1`, and a position past the end is refused when the program is compiled, naming the tuple's type and its size. A `let` takes a tuple apart with as many names as it has elements, as in `let (a, b) = t;`. `_` skips an element, a name can itself be a tuple of names, as in `let ((a, b), c) = t;`, and a type may follow the names, as in `let (a, b): (i64, bytes) = t;`. A `let` with the wrong number of names is refused.

A tuple has every [derived function]({{< relref "#derived-functions" >}}) its element types have, including `==`, `<`, `show`, hashing, encoding and test reports, and reflection sees its elements as fields named `0`, `1` and so on. `show` writes it as it is written in source, so `(1, "hi")` shows as `(1, "hi")`.

```qdx
fn swap[A, B](p: (A, B)) -> (B, A) { (p.1, p.0) }

fn main() -> i64 {
  let (a, b) = swap((10, 32));
  a + b
}
```

```status
42
```

## Ambients and `let mut`

An `ambient` is a named value declared at the top of a file, as in `ambient depth: i64`, that every call below a `with` can read without it being passed. `with depth = 5 { ... }` gives it a value for the block and every call made from it, and a nested `with` gives a new value for its own block and leaves the outer one as it was afterwards. A function that reads an ambient no `with` above it has bound is refused. Ambients follow the [module]({{< relref "#modules" >}}) rules, so one is private unless declared `pub ambient`, and another directory writes it with its address.

An `ambient mut` can also be given a new value with `name = expr`, bound with `with mut`. The new value is seen by the rest of the block and goes back to the caller, through calls, `if`, `match` and `region`, as if each function took the value and returned the new one with its result. Nothing is shared, so the value is never changed under another reader. Any update made before a `?` returns an error is preserved, so a caller that wants to discard updates on error opens its own `with mut` around the call. `let mut x = expr;` follows the same rule for a name inside one function.

A private function needs no list of the ambients it uses, since the compiler works them out from its calls. A `pub fn` lists every ambient its body reaches and does not bind itself, as in `pub fn read_file(path: bytes) -> result[bytes, io_error] using (io)`, so its signature shows everything it depends on. A missing ambient and one listed but not used are both refused. A `trait` function's `using` is part of the trait, and an `impl` may use those ambients or fewer, so a trait without `using`, such as `equatable`, has no `impl` that reaches one.

Calls, tuples and records work out their parts from left to right, which is part of the language rather than a choice of the compiler, so a program that updates an `ambient mut` inside call arguments gets the same result in every build. A closure that reads an ambient captures its value where the closure is made, as it captures any other name, so calling it later under another `with` still sees the first value. A closure cannot mutate an `ambient mut`, and a named function that uses an ambient cannot be taken as a function value.

An ambient of type `()`, such as `io` in `core`, carries no value and stands for a permission, so it is called a capability. `main` has every capability, a test has none, and `with` cannot bind one. A function asks for a capability by naming it in `using`, even when nothing in its body uses it, and its callers then need it too. That is how `print` and `read_file@std/io` ask for `io`, and `arg_count` and `arg` ask for `arguments`, so a test that reaches them is refused.

A primitive whose result can change between two runs of the same program, which is `raw_kernel_call`, `raw_args`, `raw_arg_count` or `raw_arg`, is declared in an `extern qdx` block with the capability it needs. The compiler provides its body, and calls to it then ask for that capability like calls to any function, so a test never reaches one.

```qdx
extern qdx {
  fn raw_arg_count() -> i64 using (arguments)
}

fn main() -> i64 { raw_arg_count() - 1 }
```

```status
0
```

- Each function in the block names a capability in `using`, since a test can bind any other ambient itself. It has no body and no type parameters, and it takes `pub` like any function.
- The block declares only those four primitives, since every other built-in, such as `raw_poke`, computes only from its arguments and the memory the program made.
- The four are reached only through such a block, so no call to one escapes its capability. `core` declares `raw_arg_count` and `raw_arg` for `arg_count` and `arg`, and `std/os/linux` declares `raw_kernel_call` and `raw_args`, which a program calls with the address `@std/os/linux`.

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

## Records

A record groups named fields. It is made by writing its name with every field named once, in any order. A field is read with a dot. A record cannot be changed after it is made.

```qdx
record point { x: i64, y: i64 }

fn moved_right(self: point, by: i64) -> point { point(x: self.x + by, y: self.y) }

fn main() -> i64 { point(x: 3, y: 4).moved_right(10).x }
```

```status
13
```

To make a new record with chosen fields changed and the rest kept from an existing record, write `with` and the new fields in braces:

```qdx
record player { name: bytes, x: i64, y: i64 }

fn moved_by(self: player, dx: i64, dy: i64) -> player {
  self with { x: self.x + dx, y: self.y + dy }
}

fn main() -> i64 {
  let start = player(name: "mira", x: 3, y: 4);
  let next = start.moved_by(10, 0) with { y: 20 };
  start.x + next.x + next.y
}
```

```status
36
```

- **Order and immutability.** `base` is evaluated once before any updated field, and the updated fields are evaluated in the order written. The old value is never changed.
- **Rules.** At least one field must be named, and at least one field of the record must stay unchanged (if every field changes, construct the record by name instead). A field can appear at most once and must keep the base record's type, including any type arguments.
- **Syntax and scope.** `with` is contextual, so a variable or field can still be named `with`. `value.step() with { x: 1 }` and `value with { x: 1 } with { y: 2 }` need no parentheses, while reading a field on the result writes `(value with { x: 1 }).y`. An [opaque record](#opaque-types) can be updated only in the directory that declares it.

## Unions and match

A union is a type with several named cases. Every case is written with parentheses, with or without fields, and a case value is made the way a record is.

`match` takes a union value and runs the arm for its case. It must have exactly one arm for every case, in any order. An arm gives one or more case patterns joined with `|`, then `=>` and an expression. Each pattern names a case and one new name for each of its fields in declared order. `_` ignores a field, binds nothing and may appear more than once. When an arm joins cases with `|`, every alternative must bind the same names (outside `_`) with the same concrete types, even if those fields sit at different positions or in a different order. All arms produce the same type. There is no catch-all arm, so adding a case to a union makes every `match` on it an error until it is handled. The one exception is [`others`](#derived-functions), which hands the remaining cases to a derived function inside an `impl` (and cannot be combined with `|`).

```qdx
union shape { circle(radius: i64), rectangle(width: i64, height: i64), square(side: i64), nothing() }

fn area(self: shape) -> i64 {
  match self {
    circle(radius) => radius * radius * 3,
    rectangle(width, height) => width * height,
    square(side) => side * side,
    nothing() => 0
  }
}

fn kind_code(self: shape) -> i64 {
  match self {
    circle(_) | nothing() => 0,
    rectangle(x, _) | square(x) => x
  }
}

fn main() -> i64 {
  rectangle(width: 6, height: 7).area() + nothing().kind_code() + square(side: 5).kind_code()
}
```

```status
47
```

A union may refer to itself, which is how a list is built.

```qdx
union numbers { no_numbers(), number_then(first: i64, rest: numbers) }

fn total(self: numbers, sum: i64) -> i64 {
  match self {
    no_numbers() => sum,
    number_then(first, rest) => rest.total(sum + first)
  }
}

fn main() -> i64 {
  number_then(first: 1, rest: number_then(first: 2, rest: no_numbers())).total(0)
}
```

```status
3
```

## Errors and `?`

A function that can fail returns `result[T, E]` (`ok(value: T)` or `err(error: E)`), and one that succeeds with nothing to give returns `result[(), E]` with `ok(value: ())`. Postfix `?` unwraps a `result` or `maybe`: on `ok(value)` or `found(value)` it evaluates to `value`, and on `err(error)` or `missing()` it returns that failure from the enclosing function, including from inside calls, `if`, `match`, blocks, and `region`s. To use `?` on a `maybe` inside a function returning a `result`, convert it first with `.ok_or(error)`.

When the error inside `?` differs from the enclosing function's error type `E`, and `E` is a union with exactly one case whose single field has that inner error's type, `?` automatically wraps the inner error in that case. `main` may return `result[i64, E]` for any `E` with `shown` (or `never`).

```qdx
union port_error { parse(error: parse_error), missing_port() }

fn parse_positive(text: bytes) -> result[i64, port_error] {
  let n = text.parse()?;
  if n > 0 { ok(value: n) } else { err(error: missing_port()) }
}

fn check_port(text: bytes) -> result[(), port_error] {
  parse_positive(text)?;
  ok(value: ())
}

fn main() -> result[i64, port_error] {
  let port = region { parse_positive("8080")? };
  check_port(port.to_text())?;
  ok(value: port - 8080)
}
```

```status
0
```

## Type parameters

A record or union can take type parameters in brackets after its name. Each use of the type gives them: `pair[bytes, i64]` is a `pair` whose `A` is `bytes` and whose `B` is `i64`, and it is a different type from `pair[i64, i64]`. A type parameter is written as a capital letter by convention, and it cannot be the name of a type.

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

record pair[A, B] { first: A, second: B }

fn total(self: seq[i64], sum: i64) -> i64 {
  match self {
    done() => sum,
    more(head, tail) => tail.total(sum + head)
  }
}

fn main() -> i64 {
  let p = pair(first: "items", second: more(head: 20, tail: more(head: 22, tail: done())));
  p.second.total(0)
}
```

```status
42
```

The type arguments of a record or case being made are worked out by the compiler, first from the type its position expects and then from its field values. Above, `p.second` gets `seq[i64]` from the 20, and the inner `done()` gets `i64` from the `more` around it. Where nothing settles them, as in `let nothing = done();`, write them in brackets after the name (`done[i64]()`) or annotate the `let` (`let nothing: seq[i64] = done();`).

A function can take type parameters too. Its type arguments are worked out at each call from the arguments and the expected result, or written in brackets: `count[bytes](names, 0)`.

```qdx
union seq[T] { done(), more(head: T, tail: seq[T]) }

fn count[T](self: seq[T], so_far: i64) -> i64 {
  match self {
    done() => so_far,
    more(_, tail) => tail.count(so_far + 1)
  }
}

fn main() -> i64 {
  more(head: "a", tail: done()).count(0) + more(head: 7, tail: more(head: 8, tail: done())).count(0)
}
```

```status
3
```

A value whose type is a type parameter can be stored, handed on, returned and kept through a region, but a generic function or declaration cannot add to it or look inside it, and can compare it only when the parameter has a constraint.

A function's type parameter can carry constraints, each of which names a [trait](#traits), and several are joined with `+`, as in `T: shown + equatable`. `core` declares the two traits behind comparison, which every record and union derives from its fields.

- `T: equatable` takes any type that `==` works on, and lets the function use `==` and `!=` on its `T` values.
- `T: ordered` takes any type that has an order, and lets the function use all six comparisons, with `==` worked out by `order`.

Each copy of the function compares the way its type does, as [comparing values](#comparing-values) describes. The compiler checks the constraint at each call, so a mistake is reported where the function is called, not inside it. Records and unions cannot put a constraint on their type parameters.

```qdx
fn smaller[T: ordered](a: T, b: T) -> T { if a < b { a } else { b } }

fn main() -> i64 {
  if smaller("pear", "fig") == "fig" { smaller(7, 5) } else { 0 }
}
```

```status
5
```

There is no way to ask that a type parameter support `+`, so a function that needs it is written for the concrete type.

A generic function that calls itself, directly or through other generic functions, passes its own type parameters on unchanged, or a part of them, as a function on `list[list[i64]]` may call itself on a `list[i64]`. The compiler makes one copy of each generic function for each set of type arguments it is called with, and this rule keeps that number finite, because the type arguments can only shrink.

## Traits

A trait names functions that a type can have. Inside a trait, `self` stands for the type that has it, so a first parameter written as plain `self` is a value of that type and the function is [called with a dot](#calls-with-self). An `impl` gives one type its own version of each function, written as an ordinary function with the type filled in.

```qdx
trait shown {
  fn show(self) -> bytes
}

record point { x: i64, y: i64 }

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

impl shown for point {
  fn show(self: point) -> bytes { "(" ++ self.x.show() ++ ", " ++ self.y.show() ++ ")" }
}

fn twice[T: shown](value: T) -> bytes { value.show() ++ " " ++ value.show() }

fn main() -> i64 { print(twice(point(x: 1, y: 2)) ++ "\n") }
```

```output
(1, 2) (1, 2)
```

- **Calls.** `p.show()` calls the version for the type of `p`, chosen when the program is compiled, so it costs the same as a call to an ordinary function. A trait function without a `self` parameter, such as `fn start() -> self`, is called with its type in brackets, as in `start[point]()`.
- **Constraints.** A generic function that calls a trait function on its `T` declares `T` with that trait, and each call to the generic function needs an `impl` for the type it is given.
- **The impl.** It gives every function of the trait, each with the trait's parameters and result where `self` is the type, and nothing else. It takes no `pub`.
- **Type parameters of a trait function.** A trait function can take type parameters of its own, with constraints, as in `fn fed[M: mixer](self, state: M) -> M`, and a call works them out from its arguments as for any generic function. The `impl` writes them in the same order with the same constraints, under any names it likes, as `fn fed[N: mixer](self: pair, state: N) -> N`. A derived body uses them as the trait wrote them.
- **Generic types.** One `impl` serves every instance of a generic type. It takes the type's parameters in brackets, each once, with the constraints its functions need, as in `impl[T: shown] shown for list[T]`. A type such as `list[bool]` then has the trait only when `bool` has `shown`.
- **One per type.** An `impl` of a trait for a type lives in the directory that declares the trait or the one that declares the type, or beside the trait when the type is built in. So a workspace has at most one `impl` for each trait and type.
- **Names.** A trait's functions belong to the trait's directory, so another directory writes them with its address, as in `p.show@texts()`.

`equatable` and `ordered` are ordinary traits with derived bodies, so a type gets them from its fields, or from `compared as` and `ordered as` on an opaque type, and its directory can write an `impl` that gives `==` or `<` another meaning for it. A world declaration gives its world `equatable`, `shown` and `reported` itself, comparing versions by contents.

Prefer small traits, each with one job, such as `shown` or `hashed`, to large bundles. A small closed set of choices stays a union with a `match`, which keeps every case written out.

### Closed traits

A closed trait lists its types after `=` and has no functions, as Go's type sets do. Every listed type has it with nothing more written, and no `impl` can give it to another type.

```qdx
trait whole = u8 | i16 | i64

fn doubled[T: whole](self: T) -> T { self + self }

fn narrowed[T: whole](value: i64) -> T { T(value) }

fn main() -> i64 {
  let small: u8 = 200;
  let wrapped: i16 = narrowed(65530);
  i64(small.doubled()) + i64(wrapped)
}
```

```status
138
```

- **Checked for every member.** A function whose type parameter has a closed trait is checked once for each listed type, with the parameter replaced by that type. Its body may use whatever every member allows, such as operators, comparisons, conversions written `T(x)` or `i64(x)`, number literals and functions called with a dot, so a literal that one member cannot hold is an error even when no call uses that member. A function that compiles therefore works for every member.
- **Copies.** A call uses the checked copy for its type, so `self + self` for a `u8` is one 8-bit addition, with no call in between.
- **Impls.** An `impl` for the parameter of a closed trait, as in `impl[T: whole] shown for T`, is an `impl` for each member, checked as that member's own.
- **Defaults.** When nothing at a call decides a type parameter whose closed trait lists only integer types, it becomes `i64`, as a number literal does, so `arg(1).parse().unwrap() + 1` reads an `i64`.

### Derived functions

A trait function can have a `derived` body, written once over a type's fields. Every record and union without its own `impl` of the trait then has the trait, provided every field the body calls the trait on has it too, so adding a field or a case needs no edit anywhere else.

```qdx
trait shown {
  fn show(self) -> bytes derived {
    let inside = fold field in self from text = "" {
      text ++ (if field.index == 0 { "" } else { ", " }) ++ field.name ++ ": " ++ field.value.show()
    };
    self.case_name() ++ "(" ++ inside ++ ")"
  }
}

impl shown for i64 {
  fn show(self: i64) -> bytes { self.to_text() }
}

record point { x: i64, y: i64 }

union shape { circle(centre: point, radius: i64), dot() }

fn main() -> i64 { print(circle(centre: point(x: 1, y: 2), radius: 3).show() ++ "\n") }
```

```output
circle(centre: point(x: 1, y: 2), radius: 3)
```

Inside a derived body, `self` is a value of some record or union whose shape is not known, and these forms work on it.

- **`fold field in value from state = start { body }`** runs `body` once for each field of `value`, in declaration order, with `state` holding the result so far, and gives the last result. For a union it goes through the fields of the case the value holds. In the body, `field.value` is the field, `field.name` its name as bytes, `field.index` its position from 0 and `field.notes` its [notes](#notes-and-refusals) as a `list[note]`.
- **`fold field in left, right from state = start { body } else { other }`** goes through two values side by side as `field.left` and `field.right`, and gives `other` when they hold different cases of a union.
- **`build self from state = start { body }`** makes a record. The body runs once per field and gives a `part(value: ..., state: ...)`, whose value becomes that field and whose state goes on to the next field. The result is a `part[self, S]` with the new record and the last state.
- **`build self case index from state = start { body } else { other }`** makes the case at `index`, and gives `other` when there is no such case.
- **`build like value from state = start { body }`** makes a value of the same case as `value`, with `field.value` giving each old field.

In a `build` or a `fold`, `field.type` is the type of the field, written where a type goes, as in `decode[field.type](input)`. An `if` whose condition is known once the body is unrolled for a type, such as `if type_holds[field.type, leaf]() { ... } else { ... }`, keeps only the branch it takes for each field, so the other branch is not checked for that field. `part[V, S]` is a record of `core`, found by name from the file the body is written in, as the brackets of a list are.

The same forms work in an `impl`'s functions, where `self` has the `impl`'s type, so a trait without a derived body can still walk a type's fields once. The forms are unrolled for that type before the body is checked, so each field has its own type there, and the body may use anything that type has.

```qdx
trait summed {
  fn total(self) -> i64
}

impl summed for i64 {
  fn total(self: i64) -> i64 { self }
}

record point { x: i64, y: i64, z: i64 }

impl summed for point {
  fn total(self: point) -> i64 { fold field in self from sum = 0 { sum + field.value.total() } }
}

fn main() -> i64 { point(x: 1, y: 2, z: 3).total() }
```

```status
6
```

The shape functions inspect a type and work in any function, not only a derived body. `value.case_index()`, `value.case_name()` and `value.case_notes()` return the case a value holds and its notes. `case_count[T]()` counts the cases of `T`, `case_name_at[T](index)` returns the name of the case at `index` (or `""` past the last), and `case_notes_at[T](index)` returns its notes (or `[]` past the last). `type_name[T]()` returns the type's name without its directory, and `type_notes[T]()` returns the notes attached to `T`. `type_holds[A, B]()` is `true` when a value of `A` can contain a value of `B`, either because `A` is `B` or because one of its fields can reach `B` through any field type, generic type argument or opaque type's fields. A function type holds nothing, since a closure's captured values are not fields. A non-union type has one case named after the type, so a record gives 0, its own name and its own notes. In a generic function each call is evaluated for the concrete type it is copied for. On an `opaque` type every shape function except `type_name` and `type_notes` is refused, since the cases are hidden. `case_named[T](name)` in `core` finds a case by name as a `maybe[i64]`, built on `case_count` and `case_name_at`.

### Notes and refusals

A `record`, a `union`, a union case or a field can carry notes written in `#[...]` before it (and before `pub` on a public type). Each entry is a flag (`#[positional]`) or a name and a constant `bytes`, `i64` or `bool` expression (`#[short = "o", default = "build/out"]`). Several `#[...]` groups may be stacked. Notes have no effect by themselves. Instead, reflection reads them as `list[note]` (`core/note.qdx`) through `field.notes`, `type_notes[T]()`, `case_notes_at[T](index)` and `value.case_notes()`.

The one exception is `main`, whose notes the compiler reads to name the program in its executable. In the program's own directory, `main` can carry `name` and `version`, both bytes and given together.

```qdx
#[name = "mosaic", version = "1.2.0"]
fn main() -> i64 { 0 }
```

The name is printable ASCII without `"` or `\`, and the version is one to four numbers between dots, each at most 65,535. On Linux both go into the executable as the package metadata of UAPI.8 ("Package Metadata for Executable Files"), which `systemd-coredump`, `systemd-analyze inspect-elf` and `readelf --notes` show. On Windows they go in as the same metadata, and as the version information that a file's Properties in Explorer shows.

Inside a `derived` body or an `impl`, `refuse(message)` (type `never`) refuses the type at compile time with `message` when it is reachable after constant evaluation of the unrolled body, pointing at the field, case or declaration being expanded. Dead branches eliminated at compile time cost nothing at run time.

```qdx
#[about = "Server settings"]
record settings {
  #[help = "Port number", default = 8080]
  port: i64
}

trait documented {
  fn check_docs(self) -> bool derived {
    fold field in self from ok = true {
      if not field.notes.has_note("help") {
        refuse("field '" ++ field.name ++ "' needs a 'help' note")
      } else { ok }
    }
  }
}

impl documented for i64 { fn check_docs(self: i64) -> bool { true } }

fn main() -> i64 {
  let s = settings(port: 8080);
  if s.check_docs() { type_notes[settings]().len() } else { 0 }
}
```

```status
1
```

The body is checked once, where the trait is written. All a field is known to have is the trait being derived, so `field.value.show()` is allowed and `field.value + 1` is not. A body that needs more of the fields says so, as in `derived needs equatable`, which lets it use `field.left == field.right`.

- **When a type has the trait.** It has its own `impl`, or it is a record or union whose field types all have the needs and have the trait wherever the body, unrolled for the type, calls a trait function on the field. A field the body only passes along, or leaves out with a branch that is known once the body is unrolled, needs nothing. Otherwise a use of the trait for it is refused with the field that lacks it.
- **Opaque types.** Their fields are never taken apart. A derived function runs on the value the type's `compared as` or `ordered as` function gives, so a `map` is shown as its entries. An opaque type without a view needs an `impl` beside it.
- **Cost.** Each `fold` and `build` becomes plain code for each type, one step per field, so it costs what a hand-written `impl` would.

A pass over a tree usually handles a few cases and rebuilds the rest unchanged. Inside an `impl`, a `match` can end with an `others` arm that gives every case not written out to the derived version of the same function, which applies the function to each field and rebuilds the case. Calls on the fields still reach the `impl`, so the cases written out are used all the way down.

```qdx
trait renamed {
  fn rename(self, suffix: bytes) -> self derived {
    let rebuilt = build like self from state = suffix { part(value: field.value.rename(state), state: state) };
    rebuilt.value
  }
}

impl renamed for i64 {
  fn rename(self: i64, suffix: bytes) -> i64 { self }
}

impl renamed for bytes {
  fn rename(self: bytes, suffix: bytes) -> bytes { self }
}

union term { name(text: bytes), number(value: i64), add(left: term, right: term) }

impl renamed for term {
  fn rename(self: term, suffix: bytes) -> term {
    match self {
      name(text) => name(text: text ++ suffix),
      others => derived self.rename(suffix)
    }
  }
}

fn main() -> i64 {
  let t = add(left: name(text: "x"), right: add(left: number(value: 1), right: name(text: "y")));
  if t.rename("1") == add(left: name(text: "x1"), right: add(left: number(value: 1), right: name(text: "y1"))) { 0 } else { 1 }
}
```

```status
0
```

`others` is allowed only as the last arm of a `match` in an `impl` or in a function of a family with a derived function, below, and its body is the derived call of that same function, written after `derived`. The `match` is on `self`, or on a field of `self` whose type is a union, and every other `match` still covers each case by hand. Each case `others` stands for runs the derived body unrolled for that case, so the value's case is read once, and the derived body's parameters stand for the function's own in order, whatever they are named.

### Derived functions without a trait

Functions that take `self` and share a name, as described under calls with `self`, can have a derived function of their own. It is written once, with `self` and no type, followed by `derived` and a body, as a trait function's derived body is, and it serves every record and union for which no function of the family is written. The family's other functions take what it takes, with `self` given a type, and a call on a type with its own function uses that one.

```qdx
record leaf { n: i64 }

union tree { node(left: tree, right: tree), tip(value: leaf, weight: i64) }

fn leaves(self, sum: i64) -> i64 derived {
  fold field in self from s = sum { if type_holds[field.type, leaf]() { field.value.leaves(s) } else { s } }
}

fn leaves(self: leaf, sum: i64) -> i64 { sum + self.n }

fn main() -> i64 {
  let t = node(left: tip(value: leaf(n: 2), weight: 7), right: tip(value: leaf(n: 3), weight: 9));
  t.leaves(0)
}
```

```status
5
```

Everything about derived bodies holds for it unchanged, and a function of the family can end a `match` with `others => derived self.f(...)`, which gives the cases it does not write to the derived function. A function of the family may be for one instance of a generic type, such as `list[i64]`, which then comes before the derived function for that instance while other lists use the derived one. The `weight` above needs no `leaves`, since the derived body calls it only on fields that can hold a `leaf`.

A record that keeps its case in one field alongside shared fields is walked by matching on that field. For each case `others` covers, the compiler runs the record's derived body with that field's case already known. The body's call on that field then goes straight to the field type's derived body for that case, unless the field's type defines its own function, which is called as usual.

```qdx
record leaf { n: i64 }

union form { tip(value: leaf), fork(left: node, right: node), hidden(inner: node) }

record node { line: i64, form: form }

fn leaves(self, sum: i64) -> i64 derived {
  fold field in self from s = sum { if type_holds[field.type, leaf]() { field.value.leaves(s) } else { s } }
}

fn leaves(self: leaf, sum: i64) -> i64 { sum + self.n }

fn leaves(self: node, sum: i64) -> i64 {
  match self.form {
    hidden(_) => sum,
    others => derived self.leaves(sum)
  }
}

fn main() -> i64 {
  let hiding = node(line: 3, form: hidden(inner: node(line: 4, form: tip(value: leaf(n: 3)))));
  node(line: 1, form: fork(left: node(line: 2, form: tip(value: leaf(n: 2))), right: hiding)).leaves(0)
}
```

```status
2
```

## Lists

Every program has this union, declared in `core`:

```text
union list[T] { nil(), cons(head: T, tail: list[T]) }
```

`[a, b, c]` is the list of those items, in order: `cons(head: a, tail: cons(head: b, tail: cons(head: c, tail: nil())))`. All items have one type. `[]` is `nil()`, and it takes its item type from where it stands, which can be an argument, a field, a function's result, a `let` with a type, or the other side of `++`. A list is read with `match` on `nil()` and `cons(head, tail)`.

`xs ++ ys` is the items of `xs` followed by those of `ys`. It copies `xs` and shares `ys`, so its cost grows with the length of `xs`. Neither list changes.

```qdx
fn total(self: list[i64], sum: i64) -> i64 {
  match self {
    nil() => sum,
    cons(head, tail) => tail.total(sum + head)
  }
}

fn main() -> i64 {
  let first = [10, 20];
  let none: list[i64] = [];
  (first ++ none ++ [12]).total(0)
}
```

```status
42
```

`xs.len()` is the number of items in a list, as it is the number of bytes in `bytes`.

The brackets and `++` stand for ordinary names, looked up from the file where they are written as any bare name is. `[a, b]` is `cons(head: a, tail: cons(head: b, tail: nil()))` and `[]` is `nil()`, and `a ++ b` is `a.appended(b)` unless `a` is `bytes`. Nothing reserves `list`, `nil`, `cons` or `appended`, so a directory that declares its own `nil` changes what `[]` means in its own code, as declaring its own `sorted` changes `sorted`.

## Vectors

`vec[T]` is an immutable contiguous array of values of type `T` with O(1) indexing. Like every other value in qdx, updating a vector produces a new vector and leaves any earlier binding unchanged. When the compiler proves a vector is not read again after `pushed`, `with_at` or `truncated`, it performs the update in place with no runtime reference counting.

A vector starts from `empty_vec()`, `vec_with_capacity(n)` or `list.to_vec()`, and `core/vec.qdx` provides `at`, `with_at`, `pushed`, `truncated`, `pop` (returning `vec_pop[T]` with `vec_empty()` and `vec_item(value, rest)`), `++` (via `appended`), `sorted_by` and the rest on [the library page]({{< relref "library#dynamic-arrays" >}}). `v.len()` gives the number of items, and `vec[T]` implements `equatable`, `ordered`, `hashed`, `shown`, `encoded`, `decoded` and `reported` over its items when `T` does.

## SIMD vectors

The eight 256-bit integer vector types `u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4` and `i64x4` hold fixed-width integer lanes directly in `ymm` registers. `+`, `-`, `&`, `|`, `^`, `~`, `==` and `!=` work on all eight types, `*` works on 16-bit and 32-bit lanes, and `<<`, `>>` and `>>>` work on 16-bit, 32-bit and 64-bit lanes. Lane-wise comparisons (`cmpeq`, `cmpgt`, `movemask`), rotations (`rotate_right`), shuffles (`shuffle_bytes`, `unpack_*`, `permute_*`), zero-cost bitcasts (`as_u8x32`..`as_i64x4`) and unaligned 32-byte `bytes` loads (`u8x32_le_at`..`i64x4_le_at`) are listed under [Built in]({{< relref "library#built-in" >}}) and [SIMD vectors]({{< relref "library#simd-vectors" >}}) on the library page. SIMD vectors are first-class values. They can be stored inline in `record` and `union` fields (including `maybe[V]`, `result[V, E]` with `?`, and `list[V]`), held as 32-byte contiguous elements in `vec[V]`, and evacuated across `region` boundaries. The closed trait `simd` in `core/simd.qdx` covers all eight types and implements `equatable`, `shown`, `hashed` and `reported`. Narrower 128-bit vector types are deferred, and floating-point vector types require a deterministic scalar float type first.

## never

A function that does not come back is declared to return `never`. The built-in `halt` is one, and the library's `panic` is another. Because `never` is accepted as any type, a branch that stops the program can sit next to a branch that produces a value.

```qdx
fn checked(self: i64) -> i64 {
  if self < 0 { halt(9) } else { self }
}

fn main() -> i64 { (-1).checked() }
```

```status
9
```

## Repetition

There are no loops. Repetition is a function that calls itself, with whatever changes passed as a parameter.

A call that is the last thing a function does reuses the caller's stack frame, whichever function it calls, so a function calling itself, or functions calling each other, can repeat without limit. "Last" means the call is the value of the function body, or of an `if` branch, a `match` arm, the final line of a block or the right side of `and` or `or` in that position, since `a or b` is `if a { true } else { b }`. A call inside a `region` is not last, because the region still has the value to copy when the call returns. A function that makes a record or union case directly around the value of its call to itself, such as `cons(head: x, tail: tail.doubled())`, also runs in constant stack by filling the new cell in place.

```qdx
fn count_down(remaining: i64) -> i64 {
  if remaining == 0 { 7 } else { count_down(remaining - 1) }
}

fn main() -> i64 { count_down(10000000) }
```

```status
7
```

Any other call uses stack until it returns. The stack grows as the calls need it, so recursion is limited only by the memory the system gives the program, as the heap is, and when the system has no more, the program writes `error: out of memory` and exits with 1.

## Regions

`region` followed by a block runs the block, then gives back all the memory the block used except what its value needs. The value is moved down to where the heap ended when the region began, and the heap ends right after it.

```qdx
union ints { ints_end(), ints_cell(value: i64, next: ints) }

fn upto(n: i64, acc: ints) -> ints {
  if n == 0 { acc } else { upto(n - 1, ints_cell(value: n, next: acc)) }
}

fn total(self: ints, acc: i64) -> i64 {
  match self {
    ints_end() => acc,
    ints_cell(value, next) => next.total(acc + value)
  }
}

fn main() -> i64 {
  let before = heap_size();
  let small = region { upto(100000, ints_end()); upto(3, ints_end()) };
  let kept = heap_size() - before;
  print(small.total(0).to_text() ++ " " ++ kept.to_text() ++ "\n")
}
```

```output
6 80
```

The region made 100,004 list cells. Only the four that make up its value are kept: three cells of 24 bytes and the end of the list, 8 bytes.

- The value can have any type. A value of an integer type, `bool`, `never`, `entity` or a world keeps nothing.
- A part of the value made before the region began is not moved. A part the value reaches twice is moved once and stays shared.
- Leaving a region does not clear the space the region used. When the value stays on the heap, it reserves scratch memory of twice what the region used (plus a bitmap of one bit per word), copies the kept part once, and moves it down to the mark. When the value stays off the heap, such as an `i64` or a world, it reserves nothing.
- Removing a region never changes what a program computes, only how much memory it holds. To see what each region uses and keeps, compile with [`--profile-regions`]({{< relref "commands#profile-regions" >}}).
- Nothing made before a region and still in use is freed. When a function calling itself last passes a `region`'s value directly as an argument and its other arguments hold only numbers or comparisons, each round's new state replaces the last round's instead of accumulating. A value replaced outside any region still stays on the heap for the rest of the run, or can live in the [engine's world]({{< relref "engine" >}}).
- An address held as an `i64`, such as one from `raw_addr`, is not moved. If it points into the region, it is wrong after the region ends.

## Built-in functions

These functions are provided by the compiler and safe to call anywhere. The ones that take a position check it, and stop the program with the place of the call if it is outside.

| Function | Result | Meaning |
| --- | --- | --- |
| `halt(status: i64)` | `never` | Ends the program with that exit status. |
| `expect(holds: bool)` | `i64` | Returns 0 if `holds` is true, and stops the program with the place of the call if not. |
| `b.len()` | `i64` | The number of bytes in `b`. Given a list or `vec`, the number of its items. |
| `opaque[T](value: T)` | `T` | Returns `value` unchanged while preventing the optimiser from folding or removing it. |
| `heap_size()` | `i64` | The number of bytes the program's values take on the heap now. It is 0 when `main` starts, and the same on every run. |
| `value.byte()` | `bytes` | One byte holding the `u8` `value`. |
| `b.byte_at(index: i64)` | `u8` | The byte at `index`, counting from 0. |
| `b.u16_le_at(index: i64)`, `b.u32_le_at(index: i64)`, `b.u64_le_at(index: i64)` | `u16`, `u32`, `u64` | The number in the bytes from `index`, lowest byte first. |
| `b.slice(start: i64, end: i64)` | `bytes` | The bytes from `start` up to, not including, `end`. |
| `raw_arg_count()`, `raw_arg(index: i64)` | `i64`, `bytes` | The number of command-line arguments and the one at `index`, reached only through an `extern qdx` block. A program calls `arg_count` and `arg` from `core`, which need the `arguments` capability. |
| `no_entity()` | `entity` | A handle that matches no entity in any world. |
| `x.rotate_right(count: i64)`, `x.rotate_left(count: i64)` | the type of `x` | The bits of `x` rotated by `count` modulo the width of its type, so a `u32` rotates 32 bits. |
| `x.swap_bytes()` | the type of `x` | The bytes of `x` in reverse order, for every integer type from 16 bits up. |
| `a.add_overflows(b)`, `a.sub_overflows(b)`, `a.mul_overflows(b)` | `bool` | Whether the operator would wrap in the type of `a` and `b`. |
| `x.compare_with(y)`, `b.compare_with(other: bytes)` | `i64` | -1, 0 or 1 as the first sorts before, equal to or after the second, which is how `order` is written for every integer type and `bytes`. |

A rotation takes any count, negative or large, modulo the width of its type, as the processor's own rotation instruction does, so it gives the same result on every machine and is one instruction where the machine has one. Writing it with shifts, as `(x >> n) | (x << (32 - n))` on a `u32`, needs `n` from 1 to 31 and costs several operations.

Each world declaration adds its own functions, listed on [the engine]({{< relref "engine#what-a-world-declaration-makes" >}}) page.

Everything else that works on bytes, lists, files and processes is the [standard library]({{< relref "library" >}}), written in qdx on top of these.

The compiler also provides the `raw_` functions, which work on memory and the operating system directly. They are listed in the [library]({{< relref "library" >}}).

## How a program runs

**Order.** Evaluation is strict and left to right, so operands, call arguments and record fields are evaluated in the order written, and the lines of a block run in order. A `match` evaluates its value once.

**Numbers.** `+`, `-`, `*` and `<<` wrap around past either end of the range. `/` rounds toward zero and `%` is what remains, with the sign of the left side. Dividing by zero, or shifting by a negative count, stops the program with an error. The smallest `i64` divided by -1 gives the smallest `i64`.

```qdx
fn count(holds: bool) -> i64 { if holds { 1 } else { 0 } }

fn main() -> i64 {
  count(-7 / 2 == -3) + count(-7 % 2 == -1) + count(9223372036854775807 + 1 < 0)
}
```

```status
3
```

**Values.** Every scalar value is one 64-bit word. An integer is the number (extended to 64 bits) and a `bool` is 0 or 1. An `entity` and a world version are numbers looked up in the world's storage, which lives outside the heap. Bytes, records, union values, `vec`s and closures are the address of a block of memory, so passing one to a function copies nothing. The eight SIMD vector types are 256-bit (32-byte) values kept in `ymm` registers and stored inline in records, unions and `vec`s.

**Memory.** Blocks come from one heap, which grows as values are made. A [region](#regions) gives back what was made inside it, except its value. Nothing else is freed while a program runs. Bytes literals are stored in the executable and cannot be written to.

**Start and end.** A program starts by calling `main` and ends when it returns. `halt` ends it at once. When `main` returns `result[i64, E]`, `ok(value: status)` ends with `status`, and `err(error)` writes `error: ` and `error.show()` to standard error and ends with status 1. A division by zero, a negative shift count, running out of memory and `panic` end it with status 1 after writing a message to standard error.

**The executable.** On `x86_64-linux`, the compiler writes one static, position-independent ELF executable with no shared libraries and no C library. It runs on an x86-64-v3 processor with Linux 5.14 or later. On an older machine, the first instruction or system call it lacks stops the program with `error: this program needs an x86-64-v3 processor and Linux 5.14 or later` and exit status 1. Nothing is checked in advance, so a program on a supported Linux machine pays nothing for the check. On `x86_64-windows`, the compiler writes a 64-bit PE executable that imports only `ntdll.dll` and requires an x86-64-v3 processor with Windows 10 version 1809 or later.

## Grammar

Square brackets mean optional, braces mean repeated zero or more times, a bar separates alternatives, and text in quotes is written as shown.

```text
letter  = "a" ... "z" | "A" ... "Z" | "_" ;
digit   = "0" ... "9" ;
name    = letter { letter | digit } ;
integer = digit { digit | "_" } | "0x" hex { hex | "_" } ;
bytes   = '"' { any byte except '"', "\" and line end | escape } '"' ;
escape  = "\n" | "\t" | "\\" | '\"' | "\x" hex hex ;
character = "'" ( any byte except "'", "\" and line end | character-escape ) "'" ;
character-escape = "\n" | "\t" | "\\" | "\'" | "\x" hex hex ;
hex     = digit | "a" ... "f" | "A" ... "F" ;

program     = { declaration | target-os | extern-qdx } ;
declaration = notes [ "pub" ] ( function | constant | ambient | record | union | component | world | trait )
            | notes "pub" "opaque" ( record | union ) | impl ;
target-os   = "target" "os" "{" [ os-branch { "," os-branch } ] "}" ;
os-branch   = name "=>" "{" { declaration } "}" ;
extern-qdx  = "extern" "qdx" "{" { extern-fn } "}" ;
extern-fn   = [ "pub" ] "fn" name "(" [ typed-names ] ")" "->" type using ;
notes       = { "#[" note-item { "," note-item } "]" } ;
note-item   = name [ "=" expression ] ;
trait       = "trait" name ( "{" { trait-function } "}" | "=" type { "|" type } ) ;
trait-function = "fn" name [ fn-type-params ] "(" [ trait-params ] ")" "->" type [ using ] [ "derived" [ "needs" reference { "+" reference } ] block ] ;
trait-params   = ( "self" | name ":" type ) { "," name ":" type } ;
impl        = "impl" [ fn-type-params ] reference "for" type "{" { function } "}" ;
address     = "@" segment { "/" segment } ;
segment     = "a" ... "z" { "a" ... "z" | digit | "_" } ;
reference   = name [ address ] ;
constant    = "const" name "=" expression ;
ambient     = "ambient" [ "mut" ] name ":" type ;
using       = "using" "(" reference { "," reference } ")" ;
function    = "fn" name [ fn-type-params ] "(" [ typed-names ] ")" "->" type [ using ] block { test }
            | "fn" name "(" "self" { "," name ":" type } ")" "->" type [ using ] "derived" [ "needs" reference { "+" reference } ] block ;
test        = "test" name [ "stops" bytes ] block ;
record      = "record" name [ type-params ] [ view ] "{" [ noted-fields ] "}" ;
union       = "union" name [ type-params ] [ view ] "{" case { "," case } "}" ;
view        = ( "compared" | "ordered" ) "as" name ;
type-params = "[" name { "," name } "]" ;
fn-type-params = "[" fn-type-param { "," fn-type-param } "]" ;
fn-type-param  = name [ ":" reference { "+" reference } ] ;
type-args   = "[" type { "," type } "]" ;
case        = notes name "(" [ noted-fields ] ")" ;
component   = "component" name "{" [ typed-names ] "}" ;
world       = "world" name "keeps" integer "{" reference { "," reference } "}" ;
typed-names = name ":" type { "," name ":" type } ;
noted-fields = notes name ":" type { "," notes name ":" type } ;
type        = "u8" | "u16" | "u32" | "u64" | "i8" | "i16" | "i32" | "i64"
            | "u8x32" | "u16x16" | "u32x8" | "u64x4" | "i8x32" | "i16x16" | "i32x8" | "i64x4"
            | "bool" | "bytes" | "never" | "entity" | "vec" "[" type "]" | tuple-type | fn-type | name "." "type" | reference [ type-args ] ;
tuple-type  = "(" [ type "," [ type { "," type } ] ] ")" ;
fn-type     = "fn" "(" [ type { "," type } ] ")" "->" type ;

block     = "{" { statement } [ expression ] "}" ;
statement = "let" [ "mut" ] name [ ":" type ] "=" expression ";"
          | "let" "(" name { "," name } ")" "=" expression ";"
          | expression ";"
          | ( if | match | with-expr | region | block ) [ ";" ] ;

expression     = or ;
or             = and { "or" and } ;
and            = not { "and" not } ;
not            = "not" not | comparison ;
comparison     = operands [ compare operands ] ;
operands       = additive | unary bits unary { bits unary } ;
bits           = "&" | "|" | "^" | "<<" | ">>" | ">>>" ;
compare        = "==" | "!=" | "<" | "<=" | ">" | ">=" ;
additive       = multiplicative { ( "+" | "-" | "++" ) multiplicative } ;
multiplicative = unary { ( "*" | "/" | "%" ) unary } ;
unary          = ( "-" | "~" ) unary | update ;
update         = access { "with" "{" name ":" expression { "," name ":" expression } "}" } ;
access         = primary { "." ( call | name | integer ) | "(" [ expression { "," expression } ] ")" | "?" } ;
primary        = integer | bytes | character | "true" | "false" | reference [ type-args ]
               | assign | call | make | closure | if | match | with-expr | region | block | list | tuple | fold | build
               | "(" expression ")" ;
assign         = reference "=" expression ;
with-expr      = "with" [ "mut" ] reference "=" expression { "," [ "mut" ] reference "=" expression } block ;
tuple          = "(" ")" | "(" expression "," [ expression { "," expression } ] ")" ;
closure        = ( "|" [ name { "," name } ] "|" | "||" ) expression ;
fold           = "fold" name "in" expression [ "," expression ] from [ "else" block ] ;
build          = "build" ( "self" [ "case" expression ] | "like" expression ) from [ "else" block ] ;
from           = "from" name "=" expression block ;
list           = "[" [ expression { "," expression } ] "]" ;
call           = reference [ type-args ] "(" [ expression { "," expression } ] ")" ;
make           = reference [ type-args ] "(" name ":" expression { "," name ":" expression } ")" ;
if             = "if" expression block [ "else" ( if | block ) ] ;
match          = "match" expression "{" arm { "," arm } "}" ;
arm            = pattern { "|" pattern } "=>" expression
               | "others" "=>" "derived" expression ;
pattern        = name "(" [ name { "," name } ] ")" ;
region         = "region" block ;
```

- Spaces, tabs and line ends separate tokens and otherwise mean nothing.
- Lists never end with a comma.
- With nothing between the parentheses, `point()` makes a record or union case if `point` is one, and calls a function otherwise.
- After a dot, a name followed by an address, type arguments or `(` is a call, and a name alone reads a field.
- A type name can be used before, or in a different file from, its declaration.
- `trait`, `impl`, `for`, `target`, `os` and `extern` are contextual words only where an item starts, so they can still name a variable or a field. Inside a trait, `self` is also a type.
- `fold` and `build` start an expression only when a name follows them, and `derived` and `needs` only after a trait function's result type. `with` starts a record update only right after an `access` expression. In a type, `field.type` names the type of the field a `build` is making.
- An address is one token: no space comes between the name, the `@` and the path.
