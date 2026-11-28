# Passes as derived functions

Status: proposed 28 November 2026. Derived functions in a family, `others` in a `match` on `self` or on a union field of `self`, and `type_holds` are built and documented under derived functions in `docs/content/language.md`, with the reasons and the lowering under Reasons for the rules in `docs/content/internals.md`. `fn_refs` in `ir/checks.qdx` and `calls_on_probe` in `check/derive.qdx` are written this way. What is left is moving the passes that use the closure traversals in `ir/ir.qdx` onto the same form.

## What it takes to write a pass

- **A pass whose arguments do not change on the way down** writes a derived function and the functions for the types whose cases it handles.
- **A pass whose `let` changes what later steps see**, such as `sites` in `ir/unroll.qdx`, also writes its functions for `list[step]`, passing the scope from each step to the next, for `term`, giving the result the scope after the steps, and for `ir_arm` when an arm's binders matter. A family may have a function for a concrete instance such as `list[step]`, so nothing else is needed.
- **A pass that splices steps in front of a value**, such as `simplified` in `ir/unroll.qdx`, returns them with the value and writes the functions for `list[step]` and `term` that place them.

## What happens to the closure traversals

`values_folded`, `names_folded`, `values_and_lets_folded`, `values_folded_scoped`, `any_value_scoped` and `operands_folded` in `ir/ir.qdx` stay until the passes that use them are rewritten, and each is deleted when nothing uses it. `operands_folded`, which reads the atoms of one value and enters nothing, may stay as an ordinary function if passes still use it then.

`P10h` in `performance.md` stays, since a closure given to a library function such as `folded` meets the same double match, but walkers no longer depend on it.

## Order of work

1. The passes already moved onto closure traversals rewritten in this form, each measured as the compiler building `tasks` against the version it replaces, then step 1 of `layout.md` continued, deleting each traversal when its last user goes, and this file deleted.
