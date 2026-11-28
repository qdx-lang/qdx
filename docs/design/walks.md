# Derived walks

Status: proposed 28 November 2026, not yet built. A pass over a tree names the few cases it cares about and leaves every other case to a walk derived from the tree's types, as `others => derived` already does inside an `impl`. Two limits keep that form from serving the compiler's own passes, and this design removes both, so the walkers in `compiler/` are written this way instead of with closures given to traversals.

## What is wrong today

`layout.md` replaces each pass's set of walkers, such as `escaped_in_term`, `escaped_in_steps`, `escaped_in_arms` and `escaped_in_value`, with one call to a traversal that takes a closure, such as `values_folded` in `compiler/ir/ir.qdx`. 37 walker functions were replaced that way, and three costs showed.

- **Each value is dispatched twice.** The traversal and the closure each match on the value's kind, so a walk that reaches every function, such as `fn_refs` in `compiler/ir/checks.qdx`, cost the compiler building `tasks` 98,600 more instructions, 0.019%, than the walk written by hand.
- **The closure still lists every case.** A `match` has no `_ =>` arm, so a closure that handles one case writes the other 16 as a pattern of underscores.
- **Each shape of walk is its own traversal.** Folding over values, over bound names, over each `let`, with a scope, stopping early and rewriting are each four functions written by hand over `term`, `list[step]`, `list[ir_arm]` and `value`, so the walkers move into `ir.qdx` instead of going away.

qdx already has the form that has none of these. In an `impl`, a `match` ends with `others => derived self.f(...)`, which gives every case not written out to the trait's derived body, and that body is unrolled for each type into plain code, so it costs what a walk written by hand costs. It does not serve the IR for two reasons.

- **A derived body reaches every field.** A `value` holds positions, types, operators and machine operations, and the derived body calls the trait on each of them, so each needs an `impl` that does nothing, and the walk goes into every type tree, which a hand-written walk never does.
- **`others` reads the case again.** It calls the derived version of the function, which matches on the case that the arm already knows, and an `impl` for `value` that matches on `self.kind` is not a form `others` takes.

## Requirements

In order of importance:

1. **A pass writes only the cases it cares about.** Adding a case to the IR changes no pass that does not care about it, and a pass that does still has to name it, since a written `match` without `others` covers every case.
2. **It costs what the walk written by hand costs.** Each case is read once, and a field that cannot lead to a written case is not entered.
3. **No rule about the compiler's trees.** Both changes are general, so every library gets them, and the compiler learns nothing about the IR.
4. **The derived body stays checked once,** where the trait is written, as today.

## Fields that lead nowhere

In a derived body, `field.reaches_impl` is `true` when the field's type has an `impl` of the trait being derived, or is a record or union one of whose fields' types does, followed through every type it can hold. It is a constant for each field once the body is unrolled for a type, like `field.index`, so the branch it guards is removed before any code is made.

```qdx
trait escapes {
  fn escaped(self, seen: map[bytes, bool]) -> map[bytes, bool] derived {
    fold field in self from s = seen { if field.reaches_impl { field.value.escaped(s) } else { s } }
  }
}
```

A type needs the trait only for the calls left after the unrolled body's constant branches are removed, so `pos`, `ty` and `i64` fields need no `impl` here. The rule that a type has a derived trait when its fields do is applied to those calls, and one left on a field whose type lacks the trait is refused as today, naming the field.

Following types is a fact the compiler already has from the declarations, the same walk that decides whether a type can hold a function value. A generic type is followed through its arguments, so `list[step]` reaches what `step` reaches. An `opaque` type from another directory is followed through its view, since its fields cannot be seen.

## `others` on a case already known

A `match` in an `impl` may be on `self`, when `self` is a union, or on a field of `self` whose type is a union, as `self.kind` is in `value`. `others` gives each case not written out the derived body of the function for `self`'s type, unrolled with that field's case known, so the fields of the case are reached directly and the case is read once.

```qdx
impl escapes for value {
  fn escaped(self: value, seen: map[bytes, bool]) -> map[bytes, bool] {
    match self.kind {
      v_binary(_, _, _, left, right) => right.atom_named(left.atom_named(seen)),
      v_builtin(_, args) | v_world(_, _, _, _, args) => args.folded(seen, |more, a| a.atom_named(more)),
      others => derived self.escaped(seen)
    }
  }
}
```

`term`, `step`, `ir_arm`, `list[step]` and `value_kind` get `escapes` from their fields with nothing written, since each reaches `value`, so `f.body.escaped(empty_map())` walks a whole body. The four walkers of `escaped` in `ir/unroll.qdx` become the trait and the `impl` for `value`.

The `others` arm keeps the rules it has. It is the last arm, it stands alone, and its body is the derived call of the same function.

## Passes that carry a scope

A pass whose `let` changes what later steps see, such as `sites` in `ir/unroll.qdx`, needs the scope after the steps for the result. The derived body of `term` gives the steps and the result the same arguments, so such a pass writes the `impl` for `term` itself, walking its steps with a plain function of its own that passes the scope from each step to the next, and leaves `value` and everything below it to the derived body. An `impl` for `list[step]` alone is not possible, since an `impl` for a generic type serves all its instances.

## Rewrites

A pass that rewrites the tree uses `build like self`, as the example under derived functions in `language.md` does, with `if field.reaches_impl { field.value.f(...) } else { field.value }`. A pass that splices steps in front of a value, such as `simplified` in `ir/unroll.qdx`, returns them with the value and writes the `impl` for `term` that places them, as the scoped passes do.

## What happens to the closure traversals

`values_folded`, `names_folded`, `values_and_lets_folded`, `values_folded_scoped`, `any_value_scoped` and `operands_folded` in `ir/ir.qdx` stay until the passes that use them are rewritten as traits, and each is deleted when nothing uses it. `operands_folded`, which reads the atoms of one value and descends nowhere, may stay as an ordinary function if passes still use it then.

`P10h` in `performance.md` stays, since closures given to library functions such as `folded` meet the same double match, but walkers no longer depend on it.

## Order of work

1. `field.reaches_impl`, with the needs of a derived type found after the unrolled body's constant branches are removed, and the docs under derived functions in `language.md`.
2. `others` in a `match` on a union field of `self`, with each case's derived body unrolled for that case.
3. `fn_refs` in `ir/checks.qdx` rewritten as a trait and measured against the walk written by hand, which it must match, before any other pass moves.
4. The passes already moved onto closure traversals rewritten as traits, then step 1 of `layout.md` continued in this form, deleting each traversal when its last user goes.
