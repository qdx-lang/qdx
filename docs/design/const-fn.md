# Functions run at compile time (`K1`)

Status: replaced by `macros.md` (`K2`) on 24 December 2026, because its rule for guards needed exceptions for code already in `std`. `K2` keeps `const fn` and the list of what its body may use. Approved 22 December 2026. Settles the open proposal on compile-time refusals that read other directories' bodies.

## Problem

`ownership.md` holds that what a program means is checked one directory at a time, from the `pub` signatures of other directories and never from their bodies. `refuse` breaks that rule today.

`compiler/check/refuse/refuse.qdx` evaluates a body that holds a `refuse` and follows calls into any function of the program. `fill` in `std/fmt` calls `to_text`, `std/cli/derive` calls `acc_with_items@std/cli/spec`, and all of them call `unwrap_or` and `note_text_of` from the prelude. Trait calls on a field's type, such as `spelling[field.type]()` and `cli_field_spec[field.type]`, reach an `impl` in whatever directory declares the type, which is often the user's. A change to any of those bodies can make a call start or stop being refused with no signature changed.

The evaluator's fallback makes it worse. A condition it cannot decide at the top of the body makes it evaluate both branches, so a `refuse` in either one fires. It stops deciding after `most_calls_followed` calls, so a guard that is false but slow to work out refuses a valid type. A guard of `deep(200000) != 0` refuses, while `deep(10) != 0` passes. When the unknown value is the message, the error says the message must be known at compile time and names the wrong cause.

## Rule

A function written `const fn` makes its body part of its interface, as a `pub const` makes its value part of its interface today. A refusal reads only constants, `const` parameters, reflection forms and calls to `const fn`.

```qdx
pub const fn unwrap_or[T](self: Option[T], fallback: T) -> T {
  match self {
    Some(value) => value,
    None() => fallback
  }
}
```

- **Declaring one.** `const fn` and `pub const fn` are written before the name, and the word is part of the signature. A function type has no `const` form, so a closure is never a `const fn`.
- **Traits.** A trait function written `const fn` is const in every `impl`, and each `impl` writes `const fn` itself. A missing `const` in the `impl` is refused, and so is one the trait does not ask for. Its derived body is a `const fn` too.
- **What its body may use.** Literals, constants, its parameters, `let`, `if`, `match`, records, unions, tuples, reflection forms, calls to other `const fn`, and the built-ins the evaluator can run. Those built-ins are one list in `compiler/check/builtins`, holding the integer and `bool` operators, the comparisons, `len`, `byte_at`, `slice`, `byte`, `++`, `case_number`, and `raw_alloc`, `raw_addr`, `raw_offset`, `raw_peek`, `raw_poke` and `raw_copy` on a buffer the body made. Ambients, `using`, `let mut`, `&mut` parameters, closures, calls through a function value, floats, `extern` functions and system calls are refused. The checker checks a body against this list in its own directory, so a body that compiles as a `const fn` can always be evaluated.
- **What a guard may read.** Every condition of an `if` and every value a `match` takes apart on the way from the start of a body to a `refuse`, and the message itself, must be known at compile time. Such a value is built from literals, constants, `const` parameters, reflection forms such as `field.name`, `field.notes`, `field.index` and `case_name_at[T](i)`, `let` names bound to such values, and calls to `const fn` with such arguments. `field.value` and any other run-time value are not. The checker checks this where the derived body or `impl` is written, so the evaluator never meets an unknown guard.
- **Running out of calls.** `most_calls_followed` stays, because a recursive `const fn` may not end. Reaching it is an error at the `refuse` that names the limit, and never a value the evaluator treats as unknown.

## Errors

Each error is one sentence, as `general-rules` asks of messages the compiler gives.

- A guard that calls a function that is not const: "this 'refuse' depends on 'deep', which is not a 'const fn', so its answer is not part of any signature".
- A guard that reads a run-time value: "this 'refuse' depends on 'field.value', which is only known when the program runs".
- A `const fn` that calls one that is not: "'to_text' is a 'const fn' but calls 'show', which is not one".
- A `const fn` that uses something the list leaves out: "'parse' is a 'const fn', so it cannot read the ambient 'io'".
- Running out of calls: "checking this 'refuse' took more than 100000 calls, so a 'const fn' it reaches may never end".

## Interaction with existing features

- **Copies for `const` parameters.** `compiler/check/refuse/copies.qdx` and `folding.qdx` still follow any body when they fold a copy, since folding only changes speed. A refusal reached in a copy follows the rules above, which the guard check already ensures.
- **Incremental checking (`I1`).** The body of a `pub const fn` goes into its directory's interface hash with its signature, so editing it rebuilds the directories that use it, as editing a `pub const` does.
- **Speed.** Nothing changes at run time, since every refusal and every `const fn` call is resolved before lowering. The evaluator follows fewer bodies, so checking a program with refusals gets slightly faster.

## Order of work

1. **Syntax.** Parse `const fn` and `pub const fn`, in traits and `impl`s too, and carry the flag into the checked tree.
2. **Checker.** Check a `const fn` body against the list, with the list held in `compiler/check/builtins`, and check that an `impl` matches its trait's `const`.
3. **Guards.** Check at each derived body and `impl` that every guard of a `refuse`, and its message, is known at compile time.
4. **Evaluator.** Follow only calls to `const fn`, drop the evaluation of both branches under an unknown condition, and report running out of calls as its own error.
5. **Library.** Mark the functions that `std/fmt`, `std/encoding/json` and `std/cli` reach from a refusal as `const fn`, including the trait functions `spelling` and `cli_field_spec` and the prelude helpers they need, such as `unwrap_or`, `ok_or`, `note_text_of` and `to_text`.
6. **Docs and reseed.** Describe `const fn` in `docs/content/language/functions.md` and `docs/content/language/generics.md`, update the refusal paragraphs of `docs/content/internals/compiler.md`, add the reason to `docs/content/internals/reasons.md`, and reseed `bootstrap/qdx`.
