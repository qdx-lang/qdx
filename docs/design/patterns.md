# Union patterns (`U3`, `U4`)

Status: `U4` (`case(..)` wildcard-field patterns and compacting flat compiler unions) approved 17 December 2026 and scheduled first; `U3` (nested union patterns) remains deferred. Or-patterns (`U2`) are built and documented under Unions and match in `docs/content/language/records.md` and in `docs/content/internals/generated-code.md` and `docs/content/internals/reasons.md`.

## Wildcard field patterns and compact unions (`U4`)

Matching cases whose fields are all ignored currently repeats `_` for every field (`v_world(_, _, _, _, _) | v_binary(_, _, _, _, _) | v_compare(_, _, _, _)`), and flat 60-case unions such as `machine_op` (`m_simd_*` with 25 cases, `m_raw_*` with 18 cases) force ~20 compiler passes to repeat the same long arm lists.

### Design

1. **`case(..)` pattern (Rust / Gleam syntax):** Writing `..` inside a case pattern's parentheses ignores all fields of that case regardless of arity (`v_world(..) | v_binary(..) | v_compare(..)`).
   - **Exhaustiveness is 100% preserved.** Every case name is still listed explicitly, so adding a new case to a union still produces a compile error at every `match`.
   - **No field-count churn.** Adding or removing a field on a case no longer breaks unrelated `match` arms that ignored all of its fields.
   - **Rules:** `..` stands alone as the only item in `case(..)`; it is refused on fieldless cases (`nil(..)` → write `nil()`), and binds no names (so it combines freely with `|` arms that bind no names).
2. **Compact flat compiler unions:** Group flat `machine_op` families into nested unions following the existing `m_float(op: float_op)` pattern (`m_simd(op: simd_op)`, `m_raw(op: raw_op)`, `m_vec(op: vec_op)`), shrinking 60-arm compiler matches to a handful of category arms while keeping full exhaustiveness within each category.

### Order of work (`U4`)

1. **Parser and checker:** Accept `..` in case patterns (`compiler/parse/`, `compiler/source/ast.qdx`, `compiler/check/`), refuse `case(..)` on zero-field cases, and add `.case` tests and docs (`docs/content/language/records.md`, `docs/content/errors/records.md`).
2. **Migrate compiler matches:** Replace multi-`_` ignored patterns with `case(..)` across `compiler/` and `std/`.
3. **Group `machine_op`:** Split `m_simd_*`, `m_raw_*`, and `m_vec_*` into nested unions (`simd_op`, `raw_op`, `vec_op`) like `m_float(float_op)`, reseed, and verify `build/qdx2 == build/qdx3`.

---

## Nested union patterns (`U3`)

Status: deferred, 24 November 2026. Recounted after `G1` and `F1b` at 118 arms across the workspace (69 `cons`, 31 `some`, 18 other, with 116 in `compiler/` and 2 in `core/`). Roughly half (54 `cons(head, tail)` matching `head` on multi-case statement/AST unions) read no better flattened, leaving ~64 sites (`some(...)`, `cons(_, nil())`, small inner unions), almost all internal to `compiler/`.

When an arm of a `match` only opens a second `match` on a field it bound, the code repeats the outer case and indents the real work a level deeper.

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
  some(d_record(decl)) => some(value: decl),
  none() | some(d_builtin_type() | d_builtin_function(_) | d_world(_)
    | d_union(_) | d_case(_, _, _) | d_constant() | d_function(_)
    | d_test() | d_trait(_) | d_family(_, _)) => none()
}
```

- **Union and tuple patterns (`L2`).** A nested pattern looks at a union case inside a field of a union case. Tuples are built, so the same pattern matrix and Maranget decision tree naturally extend to tuple patterns such as `match (xs, ys) { (nil(), nil()) => ..., (cons(hx, tx), cons(hy, ty)) => ... }`, collapsing parallel multi-list matches across `compiler/` and `std/`. Records and literals remain outside patterns, so reading a record's field stays a dot expression in the arm's body.
- **Top-level cases are still all named.** Every outer case must appear at the top level of the `match`, and `_ =>` stays forbidden, while `_` and nested case patterns may appear in field positions.
- **Usefulness checking.** The checker runs Maranget's usefulness check over the pattern matrix. It refuses a missing combination with a pattern that shows it, as in `match on 'option[declared]' is missing: some(d_test())`, and an arm that earlier arms already cover, as in `pattern 'cons(_, tail)' is already covered`.
- **Order inside nested matches.** Because `_` may appear in a field, as in `cons(st_let(name, _, _), tail)` followed by `cons(_, tail)`, arms that overlap match from top to bottom and the first that matches wins.

## Code

`U3` lives in the front end (`compiler/source`, `compiler/parse` and `compiler/check`), and `compiler/check/checked`, `compiler/ir` and `compiler/codegen` do not change. A `match` whose arms are all flat goes through the existing path. A `match` with any nested pattern runs the usefulness check and becomes a decision tree of the flat switches that already exist, nested inside each other.

## Order of work

Every compiler step ends with `bootstrap/qdx run tasks -- check`, `bootstrap/qdx bench benches/ --compare before --fail-on-regression` and a reseed (`bootstrap/qdx run tasks -- seed`).

1. **Build `U3` (if revisited).** Recount the nested matches first, since the count above is from 24 November 2026. Extend `pattern` with nested patterns, write the usefulness check and the lowering to a decision tree in `compiler/check/`, and add `.case` files and docs. Reseed.
2. **Use it.** Rewrite the nested matches left in the workspace, reseed again, and delete this file.

## Sources

- Luc Maranget, *Warnings for pattern matching* (JFP 2007): <https://moscova.inria.fr/~maranget/papers/warn/index.html>
- Luc Maranget, *Compiling pattern matching to good decision trees* (ML 2008): <https://moscova.inria.fr/~maranget/papers/ml05e-maranget.pdf>
