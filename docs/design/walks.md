# Derived functions outside traits

Status: proposed 28 November 2026, not yet built. A trait function can have a `derived` body, written once over a type's fields, and an `impl` can end a `match` with `others => derived`, which hands every case it does not write to that body. This design gives both to every family of functions that take `self`, and adds one shape function, `type_holds`, so a function written once over fields can leave out the fields that cannot matter to it. A walk over a tree is then a derived function with the cases a pass cares about written out, which is what the walkers in `compiler/` become, but nothing here is about walks.

## What is wrong today

Derived bodies are the general way qdx writes code once over any type's fields, and `others` is the general way to write a few cases and inherit the rest, but both exist only inside traits. Code that needs them without a trait has nothing.

The compiler's passes show it. `layout.md` replaced each pass's set of walkers, such as `escaped_in_term`, `escaped_in_steps`, `escaped_in_arms` and `escaped_in_value`, with one call to a traversal that takes a closure, such as `values_folded` in `compiler/ir/ir.qdx`. 37 walker functions moved that way, and three costs showed.

- **Each value is dispatched twice.** The traversal and the closure each match on the value's kind, so a walk that reaches every function, such as `fn_refs` in `compiler/ir/checks.qdx`, cost the compiler building `tasks` 98,600 more instructions, 0.019%, than the walk written by hand.
- **The closure still lists every case.** A `match` has no `_ =>` arm, so a closure that handles one case writes the other 16 as patterns of underscores.
- **Each shape of walk is its own traversal.** Folding over values, over bound names, over each `let`, with a scope, stopping early and rewriting are each four functions written by hand, so the walkers move into `ir.qdx` instead of going away.

A trait for each pass would avoid them, but a trait is a named capability that other code can ask for, which a pass is not. Its derived body would also call the trait on every field, including positions, types and operators, and each of those would need an `impl` that does nothing, so the walk would enter every type tree, which a walk written by hand never does.

## Requirements

In order of importance:

1. **General, not shaped by one use.** Each addition is a form qdx already has, made available in more places, or a shape function that answers a question about types. None knows about walks, folds or tests.
2. **One form.** A derived body is written the same way in a trait and in a family of functions, and `others` means the same in both.
3. **Written code costs what code written by hand costs.** A derived body is unrolled for each type, a branch on a constant about types is removed before code is made, and a case already matched is read once.
4. **Checked once, where it is written,** as derived bodies are today.

## A derived function in a family

Functions that take `self` share a name across types, as `language.md` describes under modules. One function of a family may be written with `self` and no type, followed by `derived` and a body, as a trait function's derived body is.

```qdx
fn escaped(self, seen: map[bytes, bool]) -> map[bytes, bool] derived {
  fold field in self from s = seen { if type_holds[field.type, value]() { field.value.escaped(s) } else { s } }
}
```

It serves every record and union for which the family has no function written, and is unrolled for each type it is called on, as a trait's derived body is. Everything about derived bodies holds for it unchanged: `fold`, `build`, `part`, the `field` names and the shape functions work in it, the body is checked once with each field known only to have the family's function, and a call on a field whose type cannot have the function is refused with that field. A family has at most one derived function, and a type that has a written function uses that one.

The body is ordinary code, so it takes whatever form the job needs. A rewrite makes the case again with `build like self`, a fold passes state through `fold`, and a fold whose body is `if s { s } else { field.value.f() }` stops at the first `true`, since the fold is unrolled one field after another and an `if` leaves its other branch alone.

## `type_holds`

`type_holds[A, B]()` is `true` when a value of type `A` can contain a value of type `B`, either because `A` is `B` or because one of its fields can, through every type a field can hold. It is a shape function, like `type_name[T]()`, and works in any function. A generic type is followed through its arguments, so `list[step]` holds what `step` holds, and an `opaque` type from another directory through its view, since its fields cannot be seen. Function types hold nothing, since a function value's captured values are not its fields.

In a derived body it answers, for each field, whether the field can matter. `field.type` already names the field's type in a `build`, and here it works in a `fold` as well. Once the body is unrolled for a type, `type_holds[field.type, value]()` is a constant for each field, so the branch it guards is removed before any code is made, and a field whose type cannot have the function, such as `pos` or `i64`, is never called on and needs nothing written.

## `others` in a family, on a case already known

A function of a family with a derived function may end a `match` with `others => derived self.f(...)`, which gives every case it does not write to the derived function, as an `impl` does with its trait's derived body.

The `match` may be on `self`, when `self` is a union, or on a field of `self` whose type is a union, as `self.kind` is in `value`. Each case not written out gets the derived body for `self`'s type unrolled with that field's case known, so the case's fields are reached directly and the case is read once. The same holds in an `impl`, which today allows the `match` only on `self`.

```qdx
fn escaped(self: value, seen: map[bytes, bool]) -> map[bytes, bool] {
  match self.kind {
    v_binary(_, _, _, left, right) => right.atom_named(left.atom_named(seen)),
    v_builtin(_, args) | v_world(_, _, _, _, args) => args.folded(seen, |more, a| a.atom_named(more)),
    others => derived self.escaped(seen)
  }
}
```

With the derived `escaped` above, `f.body.escaped(empty_map())` walks a whole body. `term`, `list[step]`, `step`, `ir_arm` and `value_kind` use the derived function, `value` uses its written one, and an atom or a position is never entered, as the walk written by hand never enters them. The four walkers of `escaped` in `ir/unroll.qdx` become these two functions.

The rules `others` has stay. It is the last arm, it stands alone, and its body is the derived call of the same function with the same arguments.

## What it takes to write a pass

- **A pass whose arguments do not change on the way down** writes a derived function and the functions for the types whose cases it handles.
- **A pass whose `let` changes what later steps see**, such as `sites` in `ir/unroll.qdx`, also writes its functions for `list[step]`, passing the scope from each step to the next, for `term`, giving the result the scope after the steps, and for `ir_arm` when an arm's binders matter. A family may have a function for a concrete instance such as `list[step]`, so nothing else is needed.
- **A pass that splices steps in front of a value**, such as `simplified` in `ir/unroll.qdx`, returns them with the value and writes the functions for `list[step]` and `term` that place them.

## What happens to the closure traversals

`values_folded`, `names_folded`, `values_and_lets_folded`, `values_folded_scoped`, `any_value_scoped` and `operands_folded` in `ir/ir.qdx` stay until the passes that use them are rewritten, and each is deleted when nothing uses it. `operands_folded`, which reads the atoms of one value and enters nothing, may stay as an ordinary function if passes still use it then.

`P10h` in `performance.md` stays, since a closure given to a library function such as `folded` meets the same double match, but walkers no longer depend on it.

## Order of work

1. Built: `type_holds[A, B]()`, `field.type` in a `fold`, and an `if` on a condition known once a derived body is unrolled keeping only the branch it takes, documented under derived functions and shape functions in `language.md`.
2. Built: a derived function in a family, with `others` in the family's other functions and functions for one instance of a generic type, lowered to a trait whose name no source can write and whose `impl`s are the family's written functions, documented under derived functions without a trait in `language.md`.
3. Built: a type needs a derived function only on the fields the unrolled body calls it on. When a field's type lacks the function, the check unrolls the body for the type with that field's value replaced by a name nothing else uses, and refuses only when a call of the function takes that name first. The search for the name, `calls_on_probe` in `check/derive.qdx`, was first written by hand, since a derived version could not be built before this step was seeded, and is now a derived function with one written function for `expr_kind`, replacing four walkers over `expr`, `block`, `build_form` and `maybe[block]`.
4. Half built: `others` in a `match` on `self` gives each case the derived body unrolled for it, with `fold` and `build like` over `self` reaching the case's binders directly, so the case is read once and no separate derived function is made, for a derived function without type parameters of its own. Still to build: `others` in a `match` on a union field of `self`, such as `self.kind`, where the call the derived body of `self`'s type makes on that field is replaced by the field type's derived body unrolled for the known case.
5. Built: `fn_refs` in `ir/checks.qdx` is a derived function with one written function for `atom`. On the same compiler it builds `tasks` in 6,800 more instructions than the seven walkers written by hand, 0.0013%, against 97,300 for the closure traversal. Getting there took two general changes measured on their own: a `match` arm no longer loads a field whose name the function never reads, since a derived `fold` names every field, and an `if` on a condition known once a generic function is copied, such as `type_holds[T, atom]()` in the derived function for `list[T]`, keeps only its branch.
6. The passes already moved onto closure traversals rewritten in this form, then step 1 of `layout.md` continued, deleting each traversal when its last user goes.
