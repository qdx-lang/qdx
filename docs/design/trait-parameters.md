# Traits as parameters (`G1`)

Status: approved, 24 December 2026. Steps 1 to 4 of the order of work are built, and replaced `f.type`, `needs` on a type parameter and the rules around them in step 4 of `macros.md`. Next is step 5 of `macros.md`.

## Problem

Going through the fields of a type means running one function on values of different types. Step 4 of `macros.md` made that possible with rules that exist only for macros.

| Rule before step 4 | Why it existed |
| --- | --- |
| `f.type` is a type that belongs to the name `f` | The type of a field has no other name |
| `f` is named before its type is used, and cannot be `let mut` | So that `f.type` always means one type |
| A value of type `f.type` cannot leave the place where `f` is bound | So that two fields are never mixed up |
| `T: needs measured` speaks about the fields of `T` | A macro has to say what it uses on `f.type` |

They have to be learned before the first macro can be read, and they help nobody who does not write macros.

qdx already has a general way to say "one function for values of different types", which is a function value with a type parameter of its own, as in `fn[F: Show](F) -> string`. The type of a field can be that `F`. One thing is missing. A library function that takes such a value has to write the trait, so `std` would need one `fold` for `Show`, another for `Hash`, and could never have one for a trait of the program.

## The feature

A trait can be a parameter wherever a type can, which is in functions, records, unions, traits and impls.

```qdx
fn map_both[trait C, A: C, B: C, R](a: A, b: B, f: fn[F: C](F) -> R) -> (R, R) { (f(a), f(b)) }

fn main() -> i64 {
  print("{}", map_both(3, true, fn[F: Show]|x| x.show()));
  0
}
```

`C` stands for `Show` in this call, as `R` stands for `string`.

### Three parts

1. **`trait C`** among the type parameters of a declaration.
2. **A closure can write its type parameters**, as `fn[F: Show]|x| x.show()`. The spelling is the one its type already has. It says which traits the body uses, and it gives the body the name `F`.
3. **A named generic function can be passed as such a value.** `map_both(3, true, loud)` works for a `fn loud[T: Show](x: T) -> string`. Today only a closure is accepted.

### Rules

- **`C` is used as a constraint**, alone as in `F: C`, or with named traits as in `F: C + Show`. The body can use the named ones on an `F`.
- **`C` stands for a set of traits**, which can be one, several or none. Their order does not matter.
- **The call decides what `C` is**, from the functions it is given. It is every trait they ask for together, without the ones the signature names itself. A function that asks for fewer is accepted, since a value with more traits has those too. A call can also write `C` with the other type arguments, as in `map_both[Show, i64, bool, string](...)`.
- **A function knows nothing about its own `C`.** It can only pass a value with `F: C` on to something that asks for `C`, so its body is checked where it is written.
- **A trait keeps its arguments.** `F: Equal` means that an `F` is compared with an `F`, as it does everywhere else.
- **A closure without written parameters stays as it is** where the expected type already names the traits. Where that type has a `C`, the closure has to write them.

### In records, unions, traits and impls

```qdx
record Rule[trait C] { name: string, run: fn[F: C](F) -> string }

fn apply[trait C, A: C](r: Rule[C], value: A) -> string {
  let run = r.run;
  r.name ++ " " ++ run(value)
}

fn main() -> i64 {
  let plain = Rule(name: "plain", run: fn[F: Show]|x| x.show());
  print("{} {}", apply(plain, 1), apply(plain, true));
  0
}
```

- **`C` is part of the type.** `plain` is a `Rule[Show]`, which is not a `Rule[Hash]`. `Rule[Show + Hash]` and `Rule[Hash + Show]` are one type.
- **Making a value decides `C`** as a call does, and a type that is written out names it.
- **A trait and its impls** take one in the same way, as in `trait Visitor[trait C] { fn visit[F: C](self, value: F) -> string }` with `impl Visitor[Show] for Printer`.

## Storing such a closure

A closure with a type parameter can be put in a record, a union, a list or an option. That works today, and it stays when ownership comes.

`ownership.md` has two forms of closure, and both apply.

- **Static** is the ordinary form, as in `G: fn[F: C](F) -> R`. Each closure gets its own copy of the function it is passed to, and its calls can be inlined.
- **Dynamic** is written `dyn fn[F: C](F) -> R`, behind `&`, `box`, `rc` or `arc` as any other `dyn`.

An ordinary `dyn fn` holds the address of its code. This one cannot hold one address, since an `i64` and a `string` need different code. It holds the number of the closure, and the compiler makes one table of addresses for each type the program calls such closures with. The whole program is known when it is compiled, so every type and every closure is known too. A call reads the address from the table of its type, which is one read more than an ordinary `dyn` call.

- **The caller picks the table when the program is compiled**, because it knows the type of the value it passes.
- **Only what is used is made.** A closure gets code for a type when a call with that type can reach it.
- **It does not cross into another language.** An `extern` cannot take one, since the other side cannot name a type.

`ownership.md` gets this as a part of its section on closures.

## Fields with it

```qdx
record FieldInfo { name: string, index: i64, notes: List[Note], at: Place }
record Case[T] { name: string, index: i64, notes: List[Note], at: Place, fields: List[FieldInfo] }
record Field[T, F] { name: string, index: i64, notes: List[Note], at: Place }

left[T](self: Case[T]) -> FieldsLeft[T]
next[T, trait C, R](self: FieldsLeft[T], none: fn() -> R, some: fn[F: C](Field[T, F], FieldsLeft[T]) -> R) -> R

fold[T, trait C, S](self: Case[T], start: S, step: fn[F: C](S, Field[T, F]) -> S) -> S
map[T, trait C, R](self: Case[T], step: fn[F: C](Field[T, F]) -> R) -> List[R]

get[T, F](self: Held[T], f: Field[T, F]) -> Code[F]
with[T, F](self: Field[T, F], piece: Code[F]) -> Made[T]
```

- **`F` is an ordinary type parameter.** It ends with the closure, so nothing of that type can leave it, and no rule has to say so.
- **`c.fields`** gives the names and notes without the types, for a macro that needs only those.
- **`next` opens one field.** It gives the first field and the ones after it, or calls `none` when no field is left. It is the only one of these the compiler has to provide.
- **`fold` and `map` are ordinary library functions** over `next`, and so is anything else a library wants to write.
- **`fold` is on the case** and not on `Held`, since JSON reading and command lines go through a type without having a value. A macro reads the field itself with `held.get(f)`.
- **`by_case`, `if_case`, `by_index` and `make`** stay as they are.

`fold` shows that a library can use the feature for its own closures.

```qdx
pub const fn fold[T, trait C, S](self: Case[T], start: S, step: fn[F: C](S, Field[T, F]) -> S) -> S {
  fold_fields_left(self.left(), start, step)
}

const fn fold_fields_left[T, trait C, S](fields: FieldsLeft[T], done: S, step: fn[F: C](S, Field[T, F]) -> S) -> S {
  fields.next(|| done, fn[F: C]|f, rest| fold_fields_left(rest, step(done, f), step))
}
```

The first example of `macros.md` becomes this.

```qdx
const fn hash_code[T](value: Code[T], state: Code[i64]) -> Code[i64] {
  by_case(value, |c, held| c.fold(state, fn[F: Hash]|so_far, f| {
    let part = held.get(f);
    code { $part.hash($so_far) }
  }))
}
```

### Errors

- **A trait the closure did not write** is an error where the macro is written.
- **A field without a trait the closure asks for** is an error at the call that uses the macro, naming the field, its type and the trait, as now.
- **Every field that is opened is checked**, even one whose code would not use the trait. `fold` and `map` open all of them. `derived needs` already works this way. Step 4 checks only the fields that are used, which cannot be read from the source.

The signature of `hash_code` no longer mentions `Hash`. A reader finds it in the closure, and a user finds it in the error.

## The three libraries

### `std/fmt`

```qdx
const fn fill_code[T](values: Code[T], template: string, ending: string) -> Code[string] {
  by_case(values, |c, held| {
    let given = c.fields.len();
    let problem = template_problem(template, 0, 0, given);
    if problem != "" { raw_stop(problem) };
    let before = text_after(template, -1, given, ending);
    c.fold(code { $before }, fn[F: Display + Show + Spell]|text, f| {
      let hole = hole_code(held.get(f), options_in(template, f.index));
      let after = text_after(template, f.index, given, ending);
      code { $text ++ $hole ++ $after }
    })
  })
}
```

`hole_code` and the functions under it stay as they are in `macros.md`.

### JSON

Reading is the hard case. The code for one field contains the code for all the fields after it, so that it can stop at the first error. `next` fits this, since the function calls itself for the fields that are left.

```qdx
const fn fields_code[T](c: Case[T], members: Code[Map[string, Json]], left: FieldsLeft[T], done: List[Made[T]])
  -> Code[Result[T, Misfit]] {
  left.next(|| whole_code(c, members, done), fn[F: FromJson]|f, rest| {
    let key = key_of(f.name, f.notes);
    code {
      match read_member[F]($members, $key) {
        Ok(member) => $(fields_code(c, members, rest, Cons(head: f.with(code { member }), tail: done))),
        Err(problem) => Err(error: problem)
      }
    }
  })
}

const fn whole_code[T](c: Case[T], members: Code[Map[string, Json]], done: List[Made[T]]) -> Code[Result[T, Misfit]] {
  let keys = c.fields.map(|f| key_of(f.name, f.notes));
  let whole = c.make(done);
  code {
    match known_only($members, $keys) {
      Ok(_) => Ok(value: $whole),
      Err(problem) => Err(error: problem)
    }
  }
}
```

This is the `fields_code` of `macros.md` in the same shape, with `left.next` in place of the `match` on the list. Writing JSON is a plain `fold`.

### `std/cli`

```qdx
const fn command_spec_of[T](c: Case[T]) -> CommandSpec {
  let checked = c.fold(empty_check_acc(), fn[F: CliField]|acc, f| {
    let spec = cli_field_spec[F](f.name, f.notes);
    stop_on(f.at, spec.error);
    let added = acc_with_items(acc, spec.items);
    stop_on(f.at, added.error);
    added.acc
  });
  ...
}

const fn build_code[T](index: Code[i64], items: Code[List[ItemSpec]], tokens: Code[ParsedTokens]) -> Code[T] {
  by_index[T, T](index, |c| c.make(c.map(fn[F: CliField]|f| {
    let name = f.name;
    let notes = f.notes;
    f.with(code { cli_field_parse[F]($name, $notes, $items, $tokens) })
  })), code { panic("invalid command index") })
}
```

## What was tried

On the compiler of 24 December 2026, with step 4 built.

| Question | Answer |
| --- | --- |
| Can a macro that calls itself field by field read a record? | Yes. A small reader in the shape above, with `f.type` in place of `F`, is a case in the suite. It stops at a bad field and at a missing one |
| Can a closure with a type parameter be stored? | Yes. Two of them, one holding a name from around it, worked in records in a list, each called with an `i64` and a `string` |
| Does a closure with a type parameter hold names from around it? | Yes, in a program |
| Does one run inside a macro? | Yes, for one call with two types |
| Can a named generic function be passed as one? | It could not. Step 1 added it |
| Does checking every field cost `std/fmt` anything? | No. `print` already refuses a value that lacks any of the three traits |

`next` was compiled in step 4, and the reader of records above runs on it. Stored closures are a union with a `match` today, so the tables are new.

## Costs

- **Run time.** None in macros, whose closures are gone before the program exists. In a program, a static one costs what the code written by hand would, and a `dyn` one costs one read more than an ordinary `dyn` call. Until ownership is built, both cost what they cost today.
- **Time to compile.** One copy of the closure for each type of field, as with `f.type` before. On 20 records of 40 fields each, step 4 takes 91.5 ms where `f.type` took 78.8 ms, and 36.6 MiB instead of 26.4 MiB, for the same program. That is about 16 µs for each field.
- **Learning.** Few languages have this, and Rust is not one of them. A writer of macros meets `fn[F: Hash]|...|`, and only a writer of libraries meets `trait C`.

## Order of work

Each step ends with the whole suite, coverage and the benchmarks, and with its pages in `docs/content`.

1. **Closures that write their type parameters**, and named generic functions passed as values. `language/functions.md` has a section on functions that work for every type. (Built.)
2. **`trait C` in functions**, tested by ordinary programs. `language/generics.md` describes it. (Built.)
3. **`trait C` in records, unions, traits and impls**, in the same section. (Built.)
4. **`std/reflect` on top of it**, and the removal of `f.type`, of `needs` on a type parameter and of their rules. `language/macros.md` is rewritten. (Built.)
   Before `next` can work, the compiler has to turn stored generic functions into a `match` after macros run, and not before as it does now. A macro learns the type of a field while it runs, and it then calls `some` with that type, which no `match` made earlier can hold. The evaluator therefore calls such a function itself, by copying it for the type. Functions copied for the program after that can use macros too, so running macros and copying repeat until nothing new is needed.
5. **Step 5 of `macros.md`.**

The static and `dyn` forms, with the tables, are built with the closures of `O1`.

`field.type` and `derived needs` in derived bodies stay until step 7 of `macros.md` moves those bodies to macros.

## Rejected

- **Keeping `f.type` and `needs`.** They work, but only macros use them.
- **A `fold` provided by the compiler** that accepts a function with any constraints. It needs no `trait C`, but it is a rule for one function that no signature can express.
- **One `fold` for each trait.** A trait of the program could never have one.
- **Checking only the finished code**, as Rust's derive macros do. A mistake in a macro would show when someone uses it.

## Sources

- Haskell, whose `hcfoldMap` takes a constraint and a function for every type that has it, at <https://hackage.haskell.org/package/sop-core/docs/Data-SOP.html>
- Notes on the same idea for Rust, which was not adopted, at <https://gist.github.com/Centril/baebf170a8a588e0cc269305e126d2b7>
- Rust's unstable binders over types, which work in `where` clauses only, at <https://doc.rust-lang.org/unstable-book/language-features/non-lifetime-binders.html>
- Scala 3, which names the type of a field and looks the trait up while the macro runs, at <https://docs.scala-lang.org/scala3/reference/contextual/derivation-macro.html>
