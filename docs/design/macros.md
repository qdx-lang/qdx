# Code that writes code (`K2`)

Status: approved, 24 December 2026. Steps 1 to 7 are built, so macros run and go through the fields and cases of a type, and templates, JSON and command lines are made with them. One evaluator works out macros, constants, notes, `embed` and copies for `const` parameters, and values known when compiling are stored once. `derived` and everything built around it went on 25 December 2026, and each type now lists its traits in `#[derive(...)]`. Step 8 waits until something needs it. The evaluator runs every number type, vectors, `Vec` and the functions of `std/math`. It replaces `const-fn.md` (`K1`) and keeps its `const fn`.

## Problem

qdx has no single model of code that runs in the compiler. It has a piece for each need that came up.

| Need | Piece today | Size |
| --- | --- | --- |
| Constants and notes | An evaluator in `compiler/check/declare/consts` | 550 lines |
| `refuse` and `const` parameters | A second evaluator in `compiler/check/refuse`, which works out what it can and leaves the rest | 1,139 lines |
| Going through the fields of a type | Five forms, unrolled by `compiler/check/derive` | 2,083 lines |
| Asking about a type | 15 built-in functions, `refuse` among them | |

- **The compiler guesses.** A `refuse` sits in code that also runs in the program, so the evaluator has to work out which conditions around it are known. `K1` tried to write that down as a rule and needed an exception for a loop's running result, for `?` and for the choice of a union case.
- **Libraries work around it.** `std/cli` has three trait functions that only make placeholder values, because `build_case` must build something even when the library only wants to check the fields.
- **More pieces are planned.** Array lengths in types (`A1`), a list of the program's declarations (`R2`) and claims about known values (`V1`) each need code that runs in the compiler.

## Requirements

In order of importance.

1. **The source shows what runs where.** Whether code runs in the compiler or in the program is read from the text, and never depends on what the compiler manages to work out.
2. **Generated code costs what the same code written by hand would.**
3. **A macro is checked where it is written**, even when nothing uses it.
4. **A macro can never put a badly typed program through.**
5. **Libraries depend on the language and not on the compiler.** The lexer, the parser and the trees can change without breaking them.
6. **One form.** Simple and complex macros are written the same way.
7. **A call to a macro looks like any other call.** There is no syntax defined by a library.

## Form

### Two stages

Code runs either in the compiler or in the program.

- The body of a **`const fn`** can run in the compiler.
- **`code { ... }`** is code for the program, written inside a `const fn` or a `$`. Its type is `Code[T]`, where `T` is the type of the value the code gives.
- **`$`** goes the other way. It runs something in the compiler and puts the result in the code around it.

```qdx
const fn power_code(base: Code[i64], exponent: i64) -> Code[i64] {
  if exponent == 0 { code { 1 } }
  else {
    let rest = power_code(base, exponent - 1);
    code { $base * $rest }
  }
}

fn cube(n: i64) -> i64 { $(power_code(code { n }, 3)) }
```

`cube` is compiled as `n * (n * (n * 1))`. The `if` and the recursion are gone before the program exists.

### Rules

- **`$` has two spellings.** `$name` puts in a name, and `$(...)` puts in the result of an expression. `$value.show()` is therefore a call in the program on the code that `value` holds.
- **A name belongs to the stage that made it.** `n` above is a name of the program, so only `code { n }` can mention it. `exponent` is a name of the compiler, so the program sees it only through `$exponent`. Types, constants and the `const` parameters of an ordinary function belong to both and are written without `$`.
- **What `$` takes.** A `Code[T]`, or a value made of numbers, `bool`, `char`, `string`, `bytes`, vectors and functions, and records, unions, tuples, lists, `Vec`s and maps of these. A value becomes the code that makes it, and costs what the same value written out costs.
- **`$` in an ordinary function** uses only types, constants, `const` parameters, `code` blocks and calls of `const fn`. It runs once for each copy of the function, after its type and `const` parameters are known.
- **`$` in a `const fn`** outside a `code` block makes the function an ordinary one that can also run in the compiler. Its names are names of the program, and its `code` blocks go inside the `$`. When it runs in the compiler, the code that the `$` gives runs there too. `panic` needed this in step 5, since the text it stops with is made by a `$`, and `equals` and `order` need it in step 7.
- **A piece runs each time it is put in.** A macro that needs a value twice binds it first, as in `code { let v = $value; v * v }`.
- **Names keep their meaning.** A name in a `code` block is looked up in the file the block is written in, so it can be a private function of the library. A name bound in a block never meets one of the caller.
- **`code {` always starts a block.** A variable called `code` just before a `{` is written in parentheses. No source in the repository has that today.
- **No `code` inside `code`** except within a `$`, so there are two stages and never three.
- **No `?` in a `code` block.** It would return from a function the block cannot see. A `match` on the result says the same.

### `const fn`

As in `const-fn.md`, `const fn` is part of a signature and makes the body part of the interface.

**A `const fn` can do anything that depends only on its arguments, on other `const fn`s and on the project's files, which it reads with `embed`.** This is wider than the list of `K1`.

| | |
| --- | --- |
| Allowed | Closures, `let mut`, `&mut`, floats, vectors, every built-in that always gives the same result, raw memory in a buffer the function made, and an ambient that is bound while the compiler runs |
| Refused | System calls, `extern` functions, `io` and `arguments`, addresses as numbers, the size of the heap, a call of an ordinary `fn`, and `case_number`, `function_hash` and `program_tests`, which ask about the finished program |

- **Trait functions.** A trait function can be a `const fn`, and every `impl` then writes it too. A `const fn` can also call a trait function that is not one, such as `equals` on a `T`. The `impl` it reaches when it runs in the compiler has to be a `const fn`, or the build fails and names that `impl`. So only the types that macros use need one. A derived body that is a `const fn` in a trait function that is not one is written `const derived`, as `equals` and `order` are.
- **`embed`** is a function any `const fn` can call, so a library can read a file as `std` can. Its path starts at the root of the project and means the same file wherever it is written. It takes no absolute path and no `..`. A `const fn` that calls it runs only in the compiler.
- **Floats.** Every target is x86-64 today, so the compiler and the program calculate alike. A target of another family has to be checked for the bits of a NaN.

An ordinary call of a `const fn` still runs in the program. It runs in the compiler when a `$`, a constant or a note calls it. A function that takes or returns a `Code[T]`, a `Case[T]` or a `Field[T]` can run only there.

### Constants and notes

A constant is a `const fn` without parameters, and each use of it stands for its value. So one evaluator works out constants, notes and macros.

```qdx
const mask: u32 = 0xFFFFFFFF

const page: i64 = 4096

const limits: Limits = limits_of(page)
```

- **A constant always writes its type.** Everything declared at the top level does, and types are worked out only inside a body. Constants had no type before, and each use gave them one. Of about 1,675 constants in `std`, the compiler and the benchmarks, at most 37 were used at more than one type.
- **A constant promises its value and not a place.** The compiler can put it into the code, copy it or store it once, and a use of it never takes heap. A value that has to be in the binary is a `static` (`state.md`).
- **A constant is worked out once,** and only when something uses it or when it is in the program's own directory, where a mistake in an unused one is still an error.
- **An operator means the same in a constant as in a function.** `+`, `-` and `*` wrap in both. A constant that must not wrap says so, as in `count.checked_mul(width).unwrap()`, which fails the build.
- **A note works like a constant** and holds a `string`, an `i64` or a `bool`. It writes no type, since no other code can name it.
- **A constant holds a value of any type.** One whose type exists only in the compiler, such as `Code[T]`, is used inside a `$`.

### Values stored once

A value known when compiling takes no heap, wherever it is written. That holds for a constant, for what a `$` gives and for a value written out in a function. Before this step it held only for a value without an address in it. A record of two numbers took nothing, a record with a text took 16 bytes at each use and a list of five numbers took 80.

- **Where it is.** The value and everything it points to are written into the executable once, and equal parts share one copy.
- **Its addresses.** The program can be loaded anywhere, so the addresses inside stored values are filled in when it starts. Windows does that from the `.reloc` section. On Linux the start routine does it and then makes the pages read-only. A program without such values does neither.
- **Regions** leave an address outside their own memory as it is, so a stored value is neither copied nor given back.
- **Updates in place.** A stored `Vec` is never owned, so `push` and `with_at` on it make a copy first. That copy is the only heap it can lead to.

## Types as data

`std/reflect` gives a type's shape as ordinary values. The compiler fills them in, and everything else is library code.

```qdx
cases_of[T]() -> List[Case[T]]
type_name[T]() -> string
type_notes[T]() -> List[Note]
```

- **`Case[T]`** has `name`, `index`, `notes`, `at` and `fields`. A record or a tuple is one case. A tuple's case has the name `""`, as today.
- **`Field[T, F]`** is a field of type `F`, with `name`, `index`, `notes` and `at`. `fields` lists a `FieldInfo` for each field, which has the same parts and no type.
- **`at`** is the place in the source, used by errors.

An opaque type shows its fields only in its own directory. Elsewhere a macro works on the value its view gives.

### Fields of different types

The fields of a type have different types, so no single `Code[T]` fits all of them. A macro goes through them with a closure that has a type parameter of its own, which stands for the type of the field.

```qdx
const fn hash_code[T](value: Code[T], state: Code[i64]) -> Code[i64] {
  by_case(value, |c, held| c.fold(state, fn[F: Hash]|so_far, f| {
    let part = held.get(f);
    code { $part.hash($so_far) }
  }))
}
```

`trait-parameters.md` has the design. Step 4 was first built with a type `f.type` for each field and a `needs` on type parameters, and both are gone.

### Going through the cases of a union

A list of `match` arms cannot be checked where it is written, because nobody knows yet whether it covers every case. So no macro builds one. Two functions write the `match` instead.

```qdx
by_case[T, R](value: Code[T], arm: fn(Case[T], Held[T]) -> Code[R]) -> Code[R]
if_case[T, R](value: Code[T], c: Case[T], then: fn(Held[T]) -> Code[R], other: Code[R]) -> Code[R]
```

- **`by_case`** calls `arm` once for each case and writes a `match` with those arms. It covers every case because the compiler wrote it. For a record or a tuple there is one case and no `match`.
- **`if_case`** tests for one case. Two values side by side are a `by_case` on the left and an `if_case` on the right, which gives one arm for each case where two `by_case` would give the square of that.
- **`Held[T]`** holds the fields of the case the value has.

### Making a value

`f.with(piece)` pairs a field with a `Code[F]` and gives a `Made[T]`. `c.make(pieces)` takes one `Made[T]` for each field, in any order, and gives a `Code[T]`. The pieces run in the order of the fields. A piece of the wrong type is an error where the macro is written, and a missing or repeated field is one when it runs.

### Choosing fields

A macro can choose which fields it opens. Every field it opens must have the traits its closure asks for, and a missing trait is an error as before.

```qdx
choose[T](self: Case[T], keep: fn(FieldInfo) -> bool) -> FieldsLeft[T]
field_holds[explicit X, T](self: Case[T], f: FieldInfo) -> bool
as_field[explicit X, T, F](self: Field[T, F]) -> Option[Field[T, X]]
keep[T](self: Held[T], f: FieldInfo) -> Made[T]
```

- **The choice uses only what the type itself says**, which is the name, the notes, the place and the type of a field. It cannot ask which traits a field has. An `impl` added or removed elsewhere therefore changes nothing or gives an error, and never takes another branch.
- **`field_holds`** tells whether a value of the field's type can have an `X` in it.
- **`as_field`** gives the field as a `Field[T, X]` when its type is `X`. The compiler answers it, since a library cannot make a `Field`.
- **`keep`** passes a field on unchanged to `make`.

### Walking a tree

Two functions of `std/reflect` are written with these. Both stop at the nearest `X`s inside a value and reach them through lists, records and unions.

```qdx
fold_parts[explicit X, T, S](self: T, start: S, step: fn(S, X) -> S) -> S
map_parts[explicit X, T](self: T, step: fn(X) -> X) -> T
```

A walk is then an ordinary function on the type it is about.

```qdx
fn deps(self: Expr, acc: List[string]) -> List[string] {
  match self.kind {
    KCall(name, _, args) => args.fold(Cons(head: name, tail: acc), |found, e| e.deps(found)),
    others => self.kind.fold_parts[Expr](acc, |found, e| e.deps(found))
  }
}
```

**`fold_parts` is for a walk where one type matters.** It goes straight through every other type, so a walk that also treats an `Arm` in its own way would never call its function for `Arm`, and nothing would say so. A walk where several types matter is a trait. Its default body opens the fields that can hold the type the walk is about, and each type on the way has an `impl`, which is empty where the type needs nothing of its own.

```qdx
trait Free {
  fn free(self, bound: List[string], found: List[string]) -> List[string] {
    $(fold_holding[Expr](code { self }, code { found }, fn[F: Free]|so_far, part| code { $part.free(bound, $so_far) }))
  }
}

impl Free for Kind {}

impl[T: Free] Free for List[T] {}
```

A type on the way without an `impl` is an error, so a type added to the tree later stops the build until every such walk says what it means there. `map_holding` does the same for a walk that builds the value again, and `map_holding_with` for one where each part also gets the state the one before left.

- **A call writes the type arguments marked `explicit`**, and the others are worked out.
- **`others` is allowed only when its arm hands the whole value on to a function.** A plain catch-all would silently take in every case added later.

## Default bodies in place of `derived`

`derived` comes from the time before macros, when the language had no ordinary way to read the fields of a type. It does two jobs at once. It writes a body once for all types, which a macro now does. It also gives the trait to every record and union without anyone writing so. Deleting an `impl` then usually gives no error, and the type goes back to the derived version.

A trait function can have a default body instead, and a type has a trait only when an `impl` says so.

```qdx
trait Show {
  fn show(self) -> string { $(show_code(code { self })) }
}

impl Show for Point {}
```

- **The body is ordinary code.** It has no keyword and can use a macro as any other code can.
- **An `impl` that leaves a function out takes the default body**, as in Rust. A function the trait does not have is an error, so a misspelled name never takes a default by accident.
- **A trait can ask for another**, as in `trait Display: Show`. Every type with `Display` then has `Show`, and a default body can call `show`. This replaces `needs`.
- **A default body works with the trait's parameters at their defaults**, when all of them have one. `Equal[R = self]` can then compare two values of one type field by field, which it could not do for any `R`. An `impl` with other arguments, such as `impl Equal[i64] for Meters`, writes the function. This is the rule `derived` had.
- **`equals`, `order` and `hash` are `const fn` in their traits**, and every `impl` follows. They depend only on the values they are given, and they run in the compiler for every type.
- **Tuples have one `impl` in `std`**, as in `impl Show for Tuple {}`, which holds for tuples of every size. A tuple has the trait when all its items do. The compiler writes the `impl` out once for each size the program uses, as a generic `impl` over the items. A program can do the same for a trait of its own.
- **A trait without an `impl` for the type is an error** where it is used.
- **A field without a trait the body needs is an error at the `impl`**, naming the field.
- **`derived` goes away everywhere**, with `derived needs`, `const derived`, `others => derived` and derived functions outside traits. Functions that share a name for different types stay.

`is_simple`, `when_missing` and `spelling` in `std` are already default bodies in all but name, since their `derived` bodies look at no field.

Two traits of `std/fmt` exist only because of `derived`, and they go with it.

- **`Format` becomes an ordinary function.** `fill` goes through the values of a call with a macro, which any generic function can do. The items need `Display` and `Show` and never `Format` itself, so the rule for tuples would not fit the trait.
- **`Spell` joins `Display`.** Its functions say how options such as `{:>5}` treat a value, and almost every type takes their default bodies. A type that is printed then lists `Show` and `Display`, and never a third trait.

### `#[derive(...)]`

Most types need several traits whose default bodies do all the work. As in Rust, a record or union lists them above its declaration.

```qdx
#[derive(Equal, Show)]
record Point { x: i64, y: i64 }
```

This means the same as two `impl`s and nothing more.

```qdx
impl Equal for Point {}

impl Show for Point {}
```

- **Nothing is given that is not listed.** A trait that is missing from the list is an error where it is used.
- **Every function of a listed trait has a default body.** A trait with a function that has none is an error at its name in the list, since only an `impl` can write that function.
- **A type has one `impl` of a trait.** A type with its own version leaves the trait out of the list and writes the `impl`. Doing both is an error, and so is listing a trait twice.
- **On a generic type every type parameter has the trait.** `#[derive(Show)]` on `Box[T]` means `impl[T: Show] Show for Box[T] {}`. A type for which this asks too much writes the `impl`.
- **A trait is listed by its name alone.** A trait with parameters takes their defaults, as `Equal` does. Any other arguments need an `impl`.
- **It stands only on a record or a union.** Tuples, lists and other types without a declaration of their own use `impl`.
- **It is not a note.** The compiler reads it and `type_notes` does not list it, so `derive` cannot be the name of a note.

An empty `impl` stays valid, because types without a declaration need it.

### What was tried

A copy of the compiler had the functions above and six of the walks in `compiler/` written with them on 25 December 2026. It had no default bodies.

| Question | Answer |
| --- | --- |
| Does a walk cost more as an ordinary function with a closure? | No. A walk over a small tree ran 5.5% fewer instructions, and the time of the converted compiler did not change measurably |
| Does the compiler still give the same result? | Yes. It built itself to the same bytes twice, and built the unconverted source to the same bytes as before |
| Does the new form take longer to compile? | Not measurably, for six walks |
| Does a walk that treats several types in its own way fit? | Not with `fold_parts`, which gave a wrong answer without an error. As a trait it gave the right one, and leaving out an `impl` was an error |
| Can a macro look inside a closure? | Yes, in an `impl` for `Function`. Comparing, ordering, hashing, showing, saving and loading in `std/function` ran as macros and gave the same output as before |
| What if a macro makes a new closure of the type it looks inside? | It works. The compiler sees the new closure after macros have run and goes round again |

In an `impl` for `Function`, a function type has one case for each closure that can reach the call, with the values it holds as fields, and a last case for functions that hold nothing. The compiler already gathers these closures before macros run. The number of such a case is known only when the program is finished, so a macro gets it as code from `c.number()`.

Comparing two lists of closures ran 4.7% more instructions in the trial, since a `by_case` on the first value and an `if_case` on the second test the case of the second again after both numbers were found equal. `by_same_case(left, right, arm, other)` takes both values apart at once and tests each once. With it the comparison runs 4.8% fewer instructions than before, and showing, ordering, hashing, saving and loading closures run no more.

### The hash of a function

Two functions are equal when their code has the same hash. The documentation says that this hash is the same in every build. On 25 December 2026 it was not. A function that compares closures, or that calls a stored generic one, got another hash when an unrelated closure was added to the program. The hash is taken after the compiler has written every closure of the program into such a function.

- **The hash is taken before anything that depends on the whole program**, which is after macros have run and before closures are matched with their calls.
- **A call of an `impl` for `Function` counts by the written body of that `impl`**, before its macros run, together with the functions this body calls. Counting it by its name is not enough, since a change in the body would then leave the hash of its callers the same.
- **A stored generic closure counts by its generic body**, so the name of the function around it does not matter. Its type parameters count by position.
- **`qdx test` has a hash of its own**, taken from the finished program. A test that compares two closures holding a `Point` reaches the `equals` of `Point`, but the written body of the `impl` for `Function` does not name it, so with the hash above an edit to that `equals` would leave an old result in place.
- **A macro can ask for the hash.** The compiler first finishes that function and every function it calls. One that needs its own hash is refused as "'itself' is needed to compile itself".

This needs `std/function` written with macros, since the written body of an `impl` for `Function` has no closures in it only then. A trial compared 300 pairs of functions in macros and in the program and got the same answers. The hash is taken as soon as macros have run and only the hashes are kept, so a build takes the same time and memory as before.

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

## What is checked when

qdx already checks generic code that nothing uses. On 24 December 2026 `fn add_one[T](x: T) -> T { x + 1 }` and a derived body with `sum + field.value` were both refused in programs that never called them. A `code` block is checked the same way, with each `$` standing for a variable of a known type.

| Mistake | Found |
| --- | --- |
| A wrong type, an unknown name or a missing trait in a `code` block | Where the macro is written |
| A piece of the wrong type put in a block | Where the macro is written |
| A name used in the wrong stage | Where the macro is written |
| A wrong move or borrow within one block, once `O1` is built | Where the macro is written |
| A wrong move or borrow across blocks, once `O1` is built | When the macro runs |
| A type whose field lacks a trait | At the call, naming the field |
| A field missing from `make`, or a piece used outside the block that bound its names | When the macro runs |
| A template that does not fit its values, or any other `panic` of the macro | When the macro runs |
| Valid code that does the wrong thing | By tests |

The compiler checks the finished function once more, whatever the macro did. If that check ever finds a wrong type, the compiler has a bug, and the message says so.

### Promises

1. A macro can fail to compile. It can never make a badly typed program compile.
2. The same source gives the same program on every machine. A macro cannot read the clock, the network or the environment, and it reads only files of the project, which are part of the source.
3. A macro reaches only the names and fields its own directory can reach.
4. What a build depends on is in signatures, since only a `const fn` runs in the compiler.
5. A library that uses `code` breaks only when the language it is written in changes.

### Errors

`refuse` goes away. Code in the compiler fails the build the way code in the program stops it.

- **`panic`** in the compiler is an error at the call that ran the macro.
- **`fail_at(place, message)`** is the same at another place, such as `f.at` for a field with a bad note.

Both name the macro and the call. A `$` in a derived body stands in a library, whose place tells the program's writer nothing, so the call is then the nearest one outside the library, found by going up through the callers. A derived or generic function of the program itself has the same trouble, since its `$` stands for every type, so the call is then the nearest one in a function written for no type. `std/fmt` cannot use `panic` in the macro behind `panic`, so it uses `raw_stop`, which `panic` is made of.

### Macros that never end

There is no limit on steps, since any number would be picked by feel, and a large but honest table would hit it. Two things stand in its place.

- **A repeated call is an error.** A `const fn` depends only on its arguments, so a call inside a call with the same arguments can never end. The compiler compares each call with a saved earlier one and moves the saved one forward at doubling distances, which finds any repetition while keeping one call. A buffer made with `raw_alloc` counts by what it held at the time of the call. The message is "'spelled_code' calls itself with the same arguments, so it never ends".
- **A macro that grows forever** is not found this way, as a function calling itself with `n + 1` is not. It runs until it is interrupted or memory runs out, and the compiler then names the macro that was running and the call that ran it.

`most_calls_followed` stays only where it is about speed, for a call with known arguments that is worked out early and is otherwise left for run time.

## The three libraries

These are the test of the design. They were written before `trait-parameters.md`, which has the parts of each that go through fields as they are written now. Each is written in full where it changes, with addresses left out. Functions that are not shown stay as they are, and those a macro calls get `const`, such as `template_problem` and the trait function `spelling`.

### `format`

```qdx
pub trait Format {
  fn fill(self, const template: string, const ending: string) -> string const derived needs Display + Show + Spell {
    $(fill_code(code { self }, template, ending))
  }
}

const fn fill_code[T: needs Display + Show + Spell](values: Code[T], template: string, ending: string) -> Code[string] {
  by_case(values, |c, held| {
    let given = c.fields.len();
    let problem = template_problem(template, 0, 0, given);
    if problem != "" { raw_stop(problem) };
    let before = text_after(template, -1, given, ending);
    c.fields.fold(code { $before }, |text, f| {
      let hole = hole_code(held.get(f), options_in(template, f.index));
      let after = text_after(template, f.index, given, ending);
      code { $text ++ $hole ++ $after }
    })
  })
}

const fn hole_code[F: Display + Show + Spell](value: Code[F], options: string) -> Code[string] {
  if options == "" { code { $value.display() } }
  else if options == "?" { code { $value.show() } }
  else {
    let problem = options_problem(options, spelling[F]());
    if problem != "" { raw_stop(problem) };
    pad_code(sign_code(plain_code(value, options), options), options, spelling[F]())
  }
}

const fn plain_code[F: Display + Show + Spell](value: Code[F], options: string) -> Code[string] {
  let kind = kind_of(options);
  let base = base_of(kind);
  let digits = digits_of(options);
  let upper = kind == "X";
  if base != 0 { code { $value.spell($base, $upper) } }
  else if digits >= 0 { code { $value.spell($digits, false) } }
  else if kind == "?" { code { $value.show() } }
  else { code { $value.display() } }
}

const fn sign_code(text: Code[string], options: string) -> Code[string] {
  let prefix = prefix_of(kind_of(options));
  let prefixed = if writes_prefix(options) { code { $prefix ++ $text } } else { text };
  if writes_plus(options) { code { with_plus($prefixed) } } else { prefixed }
}

const fn pad_code(text: Code[string], options: string, spelling: string) -> Code[string] {
  let width = width_of(options);
  let fill = fill_of(options);
  let align = align_for(options, spelling);
  if width == 0 { text }
  else if fills_with_zeros(options) { code { fill_with_zeros($text, $width) } }
  else { code { pad($text, $fill, $align, $width) } }
}
```

`format`, `print` and `panic` keep their signatures. Every test on `options` runs in the compiler and is visibly there. In `fill` before, the same tests looked like code of the program, and the evaluator removed them.

This part is built. Programs run as fast as before and are slightly smaller. Compiling takes 3% longer for a program with one `print`, 7% for `tasks` and 1% for the compiler, measured on 24 December 2026.

### JSON

```qdx
pub trait FromJson {
  fn when_missing() -> Option[self] derived { None() }
  fn read_value(value: Json) -> Result[self, Misfit] derived { $(read_code[self](code { value })) }
}

pub trait ToJson {
  fn to_value(self) -> Json derived { $(write_code(code { self })) }
}

const fn check_shape[T]() -> () {
  cases_of[T]().fold((), |done, c| {
    if c.name == "" { panic(no_names_in_a_tuple) };
    if not is_record[T]() and c.fields.len() > 0 { fail_at(c.at, fields_in_a_union) };
    let nothing: List[string] = [];
    c.fields.fold(nothing, |taken, f| {
      let problem = note_problem(f.name, f.notes, taken);
      if problem != "" { fail_at(f.at, problem) };
      Cons(head: key_of(f.name, f.notes), tail: taken)
    });
    done
  })
}

const fn write_code[T: needs ToJson](value: Code[T]) -> Code[Json] {
  check_shape[T]();
  by_case(value, |c, held| {
    if is_record[T]() {
      let members = c.fields.fold(code { empty_map[string, Json]() }, |done, f| {
        let key = key_of(f.name, f.notes);
        let member = held.get(f);
        code { $done.with_entry($key, $member.to_value()) }
      });
      code { JsonObject(members: $members) }
    } else {
      let key = key_of(c.name, c.notes);
      code { JsonString(value: $key) }
    }
  })
}

const fn read_code[T: needs FromJson](value: Code[Json]) -> Code[Result[T, Misfit]] {
  check_shape[T]();
  if is_record[T]() {
    match cases_of[T]() {
      Nil() => panic("a record has one case"),
      Cons(c, _) => code {
        match place_here($value.as_object()) {
          Ok(members) => $(fields_code(c, code { members }, c.fields, [])),
          Err(problem) => Err(error: problem)
        }
      }
    }
  } else {
    code {
      match place_here($value.as_string()) {
        Ok(key) => $(case_code[T](code { key })),
        Err(problem) => Err(error: problem)
      }
    }
  }
}

const fn fields_code[T: needs FromJson](c: Case[T], members: Code[Map[string, Json]], left: List[Field[T]],
  done: List[Made[T]]) -> Code[Result[T, Misfit]] {
  match left {
    Nil() => {
      let keys = c.fields.map(|f| key_of(f.name, f.notes));
      let whole = c.make(done);
      code {
        match known_only($members, $keys) {
          Ok(_) => Ok(value: $whole),
          Err(problem) => Err(error: problem)
        }
      }
    },
    Cons(f, rest) => {
      let key = key_of(f.name, f.notes);
      code {
        match read_member[f.type]($members, $key) {
          Ok(member) => $(fields_code(c, members, rest, Cons(head: f.with(code { member }), tail: done))),
          Err(problem) => Err(error: problem)
        }
      }
    }
  }
}

const fn case_code[T](key: Code[string]) -> Code[Result[T, Misfit]] {
  let unknown: Code[Result[T, Misfit]] = code { Err(error: Misfit(path: "", problem: UnknownCase(found: $key))) };
  cases_of[T]().reverse().fold(unknown, |other, c| {
    let name = key_of(c.name, c.notes);
    let whole = c.make([]);
    code { if $key == $name { Ok(value: $whole) } else { $other } }
  })
}
```

- `fields_code` shows how a macro stops at the first error without `?`. Each field's `match` holds the code for the fields after it, so `member` is in scope where the record is made.
- `call_case`, which looks for a union's case while the program runs, is gone. The keys of a record are no longer collected while the program runs either.
- `is_record[T]()` moves to `std/reflect`, since `std/cli` asks the same question. The compiler answers it, because comparing the names of a type and its case goes wrong for an opaque type seen through a view.
- The bodies are written `derived needs FromJson` and `derived needs ToJson`, so a field without the trait is found at the call, as it was before. The keys follow the `rename_all` of the type, which the code above leaves out.
- This part is built. Reading and writing run 0.1% faster, a program that does both compiles 5% faster, and it is 7% smaller, measured on 24 December 2026.

### `std/cli`

```qdx
pub trait CommandLine {
  fn commands() -> List[CommandSpec] derived needs CliField { $(command_specs[self]()) }
  fn build(index: i64, items: List[ItemSpec], tokens: ParsedTokens) -> self derived needs CliField {
    $(build_code[self](code { index }, code { items }, code { tokens }))
  }
}

const fn command_specs[T: needs CliField]() -> List[CommandSpec] {
  if about_in(type_notes[T]()) == "" {
    panic("command_line type '{}' needs an #[about = \"...\"] note", type_name[T]())
  };
  cases_of[T]().map(|c| command_spec_of(c))
}

const fn command_spec_of[T: needs CliField](c: Case[T]) -> CommandSpec {
  let checked = c.fields.fold(empty_check_acc(), |acc, f| {
    let spec = cli_field_spec[f.type](f.name, f.notes);
    stop_on(f.at, spec.error);
    let added = acc_with_items(acc, spec.items);
    stop_on(f.at, added.error);
    added.acc
  });
  if is_record[T]() { CommandSpec(name: "", about: about_in(type_notes[T]()), items: checked.items) }
  else {
    let name = written_name(c.name, c.notes, type_notes[T]());
    if name == "help" { fail_at(c.at, "'help' is reserved. Use '--help' instead") };
    if about_in(c.notes) == "" { fail_at(c.at, "subcommand '" ++ name ++ "' needs an #[about = \"...\"] note") };
    CommandSpec(name: name, about: about_in(c.notes), items: checked.items)
  }
}

const fn stop_on(at: Place, problem: Option[string]) -> () {
  match problem {
    Some(message) => fail_at(at, message),
    None() => ()
  }
}

const fn about_in(notes: List[Note]) -> string { notes.note_text_of("about").unwrap_or("") }

const fn build_code[T: needs CliField](index: Code[i64], items: Code[List[ItemSpec]], tokens: Code[ParsedTokens]) -> Code[T] {
  by_index[T, T](index, |c| c.make(c.fields.map(|f| {
    let name = f.name;
    let notes = f.notes;
    f.with(code { cli_field_parse[f.type]($name, $notes, $items, $tokens) })
  })), code { panic("invalid command index") })
}

pub trait CliOptionValue {
  const fn cli_opt_spec() -> ChoiceSpec derived {
    ChoiceSpec(is_group: true, value_kind: "", flags: group_flags[self](), error: None())
  }
  fn cli_opt_parse(name: string, notes: List[Note], items: List[ItemSpec], tokens: ParsedTokens) -> Option[self] derived {
    $(group_code[self](code { tokens }))
  }
}

const fn group_flags[T]() -> List[GroupFlag] {
  cases_of[T]().map(|c| {
    let spelling = flag_spelling(c.name, c.notes, type_notes[T]());
    let help = c.notes.note_text_of("help").unwrap_or("");
    if c.fields.len() > 0 { fail_at(c.at, "flag-group union case '" ++ c.name ++ "' cannot have fields") };
    if spelling == "--help" or spelling == "--help-all" { fail_at(c.at, "'" ++ spelling ++ "' is reserved for help") };
    if help == "" { fail_at(c.at, "flag '" ++ spelling ++ "' needs a #[help = \"...\"] note") };
    GroupFlag(name: c.name, spelling: spelling, help: help)
  })
}

const fn flag_spelling(name: string, notes: List[Note], of_type: List[Note]) -> string {
  "--" ++ written_name(name, notes, of_type)
}

const fn group_code[T](tokens: Code[ParsedTokens]) -> Code[Option[T]] {
  let nothing: Code[Option[T]] = code { None() };
  cases_of[T]().reverse().fold(nothing, |other, c| {
    let spelling = flag_spelling(c.name, c.notes, type_notes[T]());
    let whole = c.make([]);
    code { if $tokens.flags.contains($spelling) { Some(value: $whole) } else { $other } }
  })
}
```

- The list of commands is worked out by ordinary code and put in the program as a value.
- `cli_scalar_placeholder`, `cli_opt_placeholder` and `cli_field_placeholder` are gone from their traits and every `impl`, and so are `collect_commands`, `check_cases_about` and `find_active_flag`.
- `cli_field_spec`, `cli_opt_spec` and `cli_scalar_kind` become `const fn` in their traits. `cli_field_parse` stays code of the program.
- The names and the notes of fields and cases are checked for `rename` too, which the code above leaves out, and `ChoiceSpec` has no `error`, since a flag group stops at the case with the mistake.
- This part is built. The program of the `std/cli` case that parses commands runs 54% fewer instructions, is 33% smaller and compiles 10% faster, measured on 24 December 2026.
- `by_index[T, R](index: Code[i64], arm: fn(Case[T]) -> Code[R], other: Code[R]) -> Code[R]` is a library function of `std/reflect` that writes a search over `index` with `if`.

### What writing them showed

- None of the three needs a list of `match` arms, a name made from text or a new declaration.
- Trait parameters, `held.get`, `f.with` and `c.make` are the only new things the checker has to understand about fields.
- A `$` in a `const fn` was missing, and is now under Rules.
- They are longer than bodies with `fold_fields`, since a `$` takes only a name without parentheses and values are often bound first.

## Reading code

A macro can take apart the code it is given with the form that writes it.

```qdx
match piece {
  code { $left + $right } => ...,
  _ => ...
}
```

This `match` needs the `_` that others do not have, since code has no fixed list of cases. The three libraries do not need it, so it is built when something does. It also lets a call mean something else when its argument is written another way, so a library should use it for speed or for messages.

## Inside the compiler

1. **Parsing.** A `code` block is parsed as ordinary source, with `$` as one more kind of expression.
2. **Checking.** Every body is checked, `const fn` and `code` blocks included. A stage is kept with each name.
3. **Copying and running.** When a copy of a function is made for its types and `const` arguments, its `$` are run and their code is put in. The new code can call functions that have no copy yet, so copying goes on until nothing new is needed. Type arguments may only shrink on the way, as for generic functions today.
4. **Finishing.** The function is checked once more, neighbouring literals of a `++` chain are joined as `folding.qdx` does now, and the function goes on to `compiler/ir`.

A macro has to be complete before it runs. One that needs its own result to be compiled is refused, as "'fill_code' is needed to compile itself".

The evaluator runs the checked tree. It knows every value it meets, so the unknown value of today's evaluator is gone, and with it the evaluation of both branches of an `if`.

## What goes and what stays

| Today | After |
| --- | --- |
| `refuse` | `panic` and `fail_at` in the compiler |
| `case_name`, `case_notes`, `case_count`, `case_name_at`, `case_notes_at` | Fields of `Case[T]`, and `function_count` for the functions of a type |
| `fold_fields`, `fold_fields_with`, `map_fields`, `map_fields_with`, `build_case` | `by_case`, `if_case` and `make`, and `fold_parts` and `map_parts` for walks |
| `derived` bodies in traits, `derived needs`, `const derived` | Default bodies, and an `impl` for each type that has the trait |
| `derived` functions outside traits, `others => derived` | Ordinary functions, and `others` that hands the whole value on |
| `type_name`, `type_notes`, `type_holds` | Stay, and run in the compiler |
| `case_index`, `case_number` | Stay, since they read a value while the program runs |
| `function_hash`, `function_at`, `function_hash_at`, `program_tests` | Stay for now, see Open |
| The evaluator for constants and the one for refusals | One evaluator |

`const` parameters stay as they are for the writer.

## Costs

- **A large move.** The five forms are written 163 times in 68 files of `std` and `compiler`, and 54 cases in `tasks/cases` use them. 115 functions of `compiler/` are walks. 69 of them are written for one type and 46 for several.
- **More lines.** Each type that is shown, compared or hashed needs an `impl` for it. `std` and `compiler` have 783 records and unions, and how many of them need one is not counted.
- **Time to compile.** Each copy of `format` runs a macro. Today's evaluator already works through the same bodies, so the difference has to be measured and is not known.
- **More to write** for a simple derived body, as noted above.
- **None at run time**, which each step has to show.

## Open

- **Pieces inside closures, to be built next.** A closure in a `code` block cannot take in a piece that names a variable of the program, as `|x| x * $n` does with `code { n }`. The piece will stand where its `$` is, and the closure will hold the variables it names, as if it were written by hand. A piece then runs at every call of the closure, and `let by = $n;` before the closure runs it once. This needs the type of each variable a piece names.
- **The place of an error in a test, to be fixed next.** A macro that stops inside a `test` names a line of `std/test/run` and not the test.
- **A derived `==` against one written by hand.** On a union of 5 cases the derived one was about 4% slower on 25 December 2026, and on 20 cases no difference was measured. The cause is not known.
- **Testing a macro** needs no form of its own. A test can use a macro through `$`, the decision to refuse can be a function that gives an `Option` or a `Result`, and a case of `testing.md` shows the refusal itself.
- **Names.** `case`, `Field`, `Held`, `made`, `by_case` and `fail_at` are first choices. The compiler has functions called `case` and `cases_of` already.
- **Declarations.** A macro that makes functions or types needs names made from text. Nothing planned needs it. `R2` can give a list of declarations without it.

## Order of work

Each step ends with the whole suite, coverage, and `bootstrap/qdx bench benches/ --compare` against the step before. The time to build the compiler is compared with `command time compare`.

1. **Syntax.** `const fn`, `code { ... }` and `$`.
2. **Checking.** The list of what a `const fn` may use, the stage of each name, and `Code[T]`.
3. **The evaluator.** Running `const fn`, putting code in, and the errors with both places. It runs after the copies for types are made. The code in a `const fn` is copied with it, so the functions that code calls already have their copies, and only the types of fields in step 4 need copying and running to take turns. What a `const fn` may use grows with what the evaluator runs.
4. **Types as data.** `cases_of`, `by_case`, `if_case`, `make`, and the fields of `trait-parameters.md`.
5. **`std/fmt`, then JSON, then `std/cli`,** as written above. (Built.) If one of them needs something this document does not have, the design is changed before the next.
6. **Removing `refuse`** and its evaluator, with constants, notes and `embed` moved to the new one. (Built.)
7. **Removing `derived`,** in parts that each end as a step does.
   1. Choosing fields, `fold_parts`, `map_parts`, `explicit` type arguments and `others` in ordinary functions. (Built.)
   2. The walks of `compiler/` where one type matters, as ordinary functions. (Built.)
   3. Default bodies, and traits that ask for others. (Built.)
   4. The walks where several types matter, as traits. (Built.)
   5. `std/function` with macros, and the hash of a function as written above. (Built.)
   6. One `impl` for tuples, `#[derive(...)]`, and the traits of each type written above it. (Built. `Equal`, `Order`, `Hash`, `Show`, `Display`, `Encode`, `Decode`, `Report` and the traits for JSON and command lines have default bodies. Nothing in `std` or `compiler` is written with `derived` any more.)
   7. Removing `derived`, the five forms and the built-ins they need. (Built. `case_name`, `case_notes`, `case_name_at` and `case_notes_at` went too, and `case_count` became `function_count`, which takes only function types. `find_case` is written with a macro.)
8. **Reading code,** when something needs it.

`docs/content` and `bootstrap/qdx` follow with each step that changes the language.

## Rejected

- **Exceptions in the rule for `refuse`**, a `const { ... }` block and a `refuses` clause in the signature. Each makes `refuse` better and leaves the other pieces.
- **Macros over tokens**, as Rust's procedural macros. They run before types are known, and templates, JSON and command lines all depend on the types of fields.
- **Tokens or a syntax tree as a second way to write code.** Tokens change less than the tree, and what a library writes in `code` changes less than both. A second way would also be the one place where nothing is checked.
- **Only ordinary code with types as values**, as Zig's `comptime`. It covers the same uses, but a mistake in generic code shows when someone uses it.
- **A limit on steps**, for the reason under Macros that never end.
- **A constraint as a condition**, as in `if T: Show { ... } else { ... }`. An `impl` added or removed elsewhere would make the code take the other branch without an error.
- **The name of a group of functions as a constraint**, as in `F: deps`. A declared trait says in one place what it is, and a walk needs neither.
- **`extern` and permissions in the compiler.** The same source would no longer give the same program, a macro for Windows could not run on Linux, and building a project would run the code of its libraries against the outside.

## Sources

- Scala 3, whose typed quotes give the rule that well typed quotes make well typed code, and whose reflection API gives it up: <https://docs.scala-lang.org/scala3/reference/metaprogramming/macros.html>, <https://docs.scala-lang.org/scala3/reference/metaprogramming/reflection.html>
- Rust's procedural macros over tokens: <https://doc.rust-lang.org/reference/procedural-macros.html>
- Zig, whose `print` checks its template with `comptime` code: <https://ziglang.org/documentation/master/>
- C++26 `consteval` blocks: <https://wg21.link/p3289>
- D, whose `format` checks its template with a function run at compile time: <https://github.com/dlang/phobos/blob/master/std/format/package.d>
