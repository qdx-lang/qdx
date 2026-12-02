# Nested union patterns

Status: deferred, 24 November 2026. Or-patterns (`U2`) are built and documented under Unions and match in `docs/content/language.md` and under Generated code and Reasons for the rules in `docs/content/internals.md`. What is left is nested union patterns (`U3`), recounted after `G1` and `F1b`: 118 arms across the workspace (69 `cons`, 31 `found`, 18 other; 116 in `compiler/` and 2 in `core/`). Roughly half (54 `cons(head, tail)` matching `head` on multi-case statement/AST unions) read no better flattened, leaving ~64 sites (`found(...)`, `cons(_, nil())`, small inner unions), almost all internal to `compiler/`. Deferred (`R1`, notes and refusals, was prioritised and built first).

When an arm of a `match` only opens a second `match` on a field it bound, the code repeats the outer case and indents the real work a level deeper. The count taken before `U2` found 106 such arms across `compiler/`, `core/`, `std/`, `engine/` and `tasks/`, where 54 open a `match` on `cons`, 33 on `found` and 19 on other union cases. Many of the `cons` ones will become list functions once `F1b` adds closures, and `G1` changes how code around `found` is written, so the count has to be taken again before this design is built.

## Requirements

In order of importance:

1. **Exhaustiveness stays intact.** Every top-level union case is still named, so adding a case to a union breaks every `match` on it until a decision is made for the new case.
2. **One form and clear errors.** There is no catch-all `_ =>` arm, and a missing combination is reported with a concrete pattern that would not be covered.
3. **No cost at run time.** A nested match reads each value's case number at most once.
4. **No cost for flat matches.** A `match` whose arms are all flat patterns is checked and compiled exactly as it is today.

## Meaning

A union case pattern may stand in a field slot of another union case pattern, so an outer `match` need not open a second `match` only to look at one field.

```text
arm         = pattern { "|" pattern } "=>" expression
            | "others" "=>" "derived" expression ;
pattern     = name "(" [ arg-pattern { "," arg-pattern } ] ")" ;
arg-pattern = sub-pattern { "|" sub-pattern } ;
sub-pattern = pattern | name | "_" ;
```

Every union case is written with parentheses, as `nil()` is, while a binder such as `x` has none, so a nested pattern cannot be confused with a binder and needs no capitalisation rule or lookahead in the resolver. A `|` inside an argument needs no extra parentheses either, because `,` and `)` end each argument.

```qdx
match self.declared_named(name) {
  found(d_record(decl)) => found(value: decl),
  missing() | found(d_builtin_type() | d_builtin_function(_) | d_world(_)
    | d_union(_) | d_case(_, _, _) | d_constant() | d_function(_)
    | d_test() | d_trait(_) | d_family(_, _)) => missing()
}
```

- **Union and tuple patterns (`L2`).** A nested pattern looks at a union case inside a field of a union case. Tuples are built, so the same pattern matrix and Maranget decision tree naturally extend to tuple patterns such as `match (xs, ys) { (nil(), nil()) => ..., (cons(hx, tx), cons(hy, ty)) => ... }`, collapsing parallel multi-list matches across `compiler/` and `core/`. Records and literals remain outside patterns, so reading a record's field stays a dot expression in the arm's body.
- **Top-level cases are still all named.** Every outer case must appear at the top level of the `match`, and `_ =>` stays forbidden, while `_` and nested case patterns may appear in field positions.
- **Usefulness checking.** The checker runs Maranget's usefulness check over the pattern matrix. It refuses a missing combination with a pattern that shows it, as in `match on 'maybe[declared]' is missing: found(d_test())`, and an arm that earlier arms already cover, as in `pattern 'cons(_, tail)' is already covered`.
- **Order inside nested matches.** Because `_` may appear in a field, as in `cons(st_let(name, _, _), tail)` followed by `cons(_, tail)`, arms that overlap match from top to bottom and the first that matches wins.

## Code

`U3` lives in the front end (`compiler/source`, `compiler/parse` and `compiler/check`), and `compiler/check/checked`, `compiler/ir` and `compiler/codegen` do not change. A `match` whose arms are all flat goes through the existing path. A `match` with any nested pattern runs the usefulness check and becomes a decision tree of the flat switches that already exist, nested inside each other.

## Order of work

Every compiler step ends with `bootstrap/qdx run tasks -- check`, `bootstrap/qdx bench benches/ --compare before --fail-on-regression` and a reseed (`bootstrap/qdx run tasks -- seed`).

1. **Done (24 November 2026):** Recounted nested `match` blocks after `G1` and `F1b` (118 arms; see Status above).
2. **Build `U3` (if revisited).** Extend `pattern` with nested patterns, write the usefulness check and the lowering to a decision tree in `compiler/check/`, and add `.case` files and docs. Reseed.
3. **Use it.** Rewrite the nested matches left in the workspace, reseed again, and delete this file.

## Sources

- Luc Maranget, *Warnings for pattern matching* (JFP 2007): <https://moscova.inria.fr/~maranget/papers/warn/index.html>
- Luc Maranget, *Compiling pattern matching to good decision trees* (ML 2008): <https://moscova.inria.fr/~maranget/papers/ml05e-maranget.pdf>
