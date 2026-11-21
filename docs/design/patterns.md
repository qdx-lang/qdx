# Match patterns

Status: `U2` (or-patterns) Step 1 built and seeded 21 November 2026, Step 2 (`compiler/` cleanup) remains; `U3` (nested union patterns) conditional on re-measuring after `G1` and `F1b`.

Every `match` in qdx today names one case per arm, so cases that share an answer must repeat its expression in every arm. Across `compiler/`, `core/`, `std/`, `engine/` and `tasks/`, 111 `match` blocks repeat an identical arm body five or more times across separate union cases (such as `expr_kind`, `value_kind`, `ty` and `declared`), and 106 `match` arms immediately open a second `match` on one of their bound names (54 on `cons`, 33 on `found` and 19 on other union cases). This design adds two compatible extensions while keeping the rule that `match` covers closed unions with no catch-all `_ =>` arm: or-patterns across flat union cases (`U2`), and nested union patterns (`U3`, conditional on `U2` and on how many nested `match` blocks remain once `G1` and `F1b` land).

## Requirements

In order of importance:

1. **Exhaustiveness stays intact.** Every top-level union case is still named explicitly, so adding a case to a union breaks every `match` on it until a decision is made for the new case.
2. **Full binder support, not just empty arms.** Alternatives in an or-pattern may bind variables whenever every alternative binds the same names with the same concrete types, even when a name appears at different field positions or in a different order.
3. **Zero body duplication and smaller, faster machine code.** An arm body is type-checked, lowered, register-allocated and emitted once, so shared arms shrink both the binary and compiler work instead of duplicating code or triggering false register spills.
4. **One form and clear errors.** No leading `|`, no catch-all `_ =>`, and exact compile-time errors naming the conflicting cases on binder mismatch, type mismatch or duplicate cases.
5. **No run-time overhead.** Or-patterns eliminate redundant tag checks and duplicate arm bodies; nested patterns compile to a decision tree over existing switches that reads each value's tag at most once.

## Meaning

### Or-patterns (`U2`)

A `match` arm may list one or more case patterns separated by `|` before `=>`. A line break may come before or after `|` as in any expression.

```text
arm     = pattern { "|" pattern } "=>" expression
        | "others" "=>" "derived" expression ;
pattern = name "(" [ name { "," name } ] ")" ;
```

Empty or ignored fields, fields of different arities, same-slot binders and differently positioned or reordered binders all work in the same form.

```qdx
match op {
  c_eq() | c_ne() => true,
  c_lt() | c_le() | c_gt() | c_ge() => false
}
```

```qdx
match e.kind {
  e_neg(operand) | e_complement(operand) | e_not(operand) => operand.has_others(),
  e_int(_) | e_bool(_) | e_bytes(_) | e_var(_) => false,
  ...
}
```

```qdx
union node { named(label: bytes, value: int), tagged(value: int, flag: bool), empty() }

match n {
  named(_, x) | tagged(x, _) => x + 1,
  empty() => 0
}
```

- **Same bound names.** Every alternative in an arm must bind the exact same set of variable names (ignoring `_`). Missing or extra names are refused at compile time, as in `pattern for 'tagged' must bind the same names as 'named': missing 'x'` or `extra 'y'`.
- **Same concrete types.** After substituting the union's type arguments, each bound name must have the same concrete type across every alternative in the arm, or the compiler reports `binder 'x' has type bool in 'tagged', but type int in 'named'`. Thus `left(x) | right(x)` is accepted on `either[int, int]` and refused on generic `either[A, B]`.
- **Single-pattern rules hold.** Within each alternative, the field count must match (`'pair' has 2 field(s) but the pattern names 1`) and a binder name cannot repeat (`pattern names 'x' more than once`).
- **Exhaustiveness and duplicates.** Every case may appear at most once across all alternatives of all arms (`case 'c_eq' is matched more than once`), every case of the union must be covered (`match on 'comparison' is missing: c_ge`), and `_` in place of a pattern is refused (`a match has no catch-all arm: give an arm for every case`).
- **Arm type errors.** A single-pattern arm keeps `'<case>' arm must be <want> but is <got>`; a multi-pattern arm reports `'<c1> | <c2>' arm must be <want> but is <got>`.
- **`others` interaction.** Inside an `impl`, `others` cannot be combined with `|` (`'others' cannot be combined with '|'; write it as its own arm at the end of the match`). Earlier arms may use `|`, and `others` generates arms only for cases not covered by any alternative of those earlier arms.
- **Order independence.** Because every union case still belongs to exactly one arm, arm order has no semantic effect in `U2`.

### Nested union patterns (`U3`, conditional)

`U3` allows a union case pattern inside a field slot of another union case pattern, so an outer `match` need not open a second `match` solely to inspect one field. `U3` depends on `U2` because collapsing the unselected inner cases concisely relies on inner `|`, and is conditional on re-measuring nested `match` sites after `G1` (`result`) and `F1b` (closures) land. Of the 106 immediate nested `match` blocks measured today, 54 unpack `cons` (many of which `F1b` list combinators will replace) and 33 unpack `found` (which `G1` error handling will add to); `U3` is built only if the remaining nested `match` count after both settle justifies a pattern-matrix compiler.

```text
arm         = pattern { "|" pattern } "=>" expression
            | "others" "=>" "derived" expression ;
pattern     = name "(" [ arg-pattern { "," arg-pattern } ] ")" ;
arg-pattern = sub-pattern { "|" sub-pattern } ;
sub-pattern = pattern | name | "_" ;
```

Because every union case in qdx requires parentheses (`nil()` vs a binder `x`), nested patterns have zero syntax ambiguity without capitalisation rules or resolver lookahead, and inner `|` inside arguments needs no extra parentheses because `,` and `)` bound each argument.

```qdx
match self.declared_named(name) {
  found(d_record(decl)) => found(value: decl),
  missing() | found(d_builtin_type() | d_builtin_function(_) | d_world(_)
    | d_union(_) | d_case(_, _, _) | d_constant() | d_function(_)
    | d_test() | d_trait(_) | d_family(_, _)) => missing()
}
```

- **Union patterns only.** Nested patterns inspect union cases inside union case fields; records and literals are not pattern forms, and reading a record field stays a dot expression in the arm body.
- **Top-level exhaustiveness holds.** Every outer case must still appear at the top level of the `match` (`_ =>` stays forbidden), while `_` and nested case patterns may appear inside field positions.
- **Usefulness checking.** The checker runs a Maranget pattern-matrix usefulness check to refuse both missing combinations with a concrete witness (`match on 'maybe[declared]' is missing: found(d_test())`) and unreachable or already-covered arms (`pattern 'cons(_, tail)' is already covered`).
- **Top-to-bottom order inside nested matches.** Because `_` is allowed in sub-fields (`cons(st_let(name, _, _), tail)` followed by `cons(_, tail)`), overlapping nested arms match from top to bottom and the first matching arm wins.

## Code

### `U2` across front end, IR and code generator

Unlike record updates (`U1`), `U2` must **not** desugar in the checker by copying arm bodies across cases. Duplicating an 18-case arm body bloats checked trees and IR, slows every compiler pass, inflates binary size, and marks any `let` local inside the duplicated body as bound twice in `compiler/codegen/emit.qdx`'s liveness pass (`seen`/`twice`), forcing values out of registers and into stack slots. Instead, an arm stays one shared body through IR and machine code generation.

1. **`compiler/ast/ast.qdx`.** Add `pub record pattern { at: pos, case_name: bytes, binders: list[bytes] }` and replace `case_name` and `binders` on `arm` with `patterns: list[pattern]`.
2. **`compiler/parse/parser.qdx`.** In `parse_arm` and `parse_case_arm`, parse one or more `pattern` entries separated by `|`, refusing `_` in any pattern position and refusing `others` combined with `|`.
3. **`compiler/resolve/resolve.qdx` and `compiler/resolve/cycles.qdx`.** Collect all non-`_` binder names of the arm once (matching the canonical bound names of the first pattern) when walking `arm.body`.
4. **`compiler/check/`.** Update `calls.qdx` (`typed_match`, `typed_later_arms`, `arm_typed`, `arm_env`) to validate every `pattern` in `arm.patterns` (case existence, arity, no repeated binder within a pattern, no duplicate case across the `match`, identical bound-name set and concrete substituted field types across alternatives), type-check `arm.body` **once**, and emit one `arm@compiler/checked` holding `cases: list[case_match]`. Update `consts.qdx`, `derive.qdx` (flattening all alternative `case_name`s in `others_filled` and `has_others`), `instances.qdx`, `tests.qdx`, `runner.qdx` and `demand.qdx`.
5. **`compiler/checked/checked.qdx` and `compiler/ir/ir.qdx`.** Add `pub record case_match { case_index: int, binders: list[bytes] }` and `pub record ir_case { case_index: int, binders: list[bytes] }`, replace `case_index` and `binders` on `arm` and `ir_arm` with `cases: list[case_match]` and `cases: list[ir_case]`, and provide `bound_names()` returning the non-`_` binder names in canonical declaration order.
6. **`compiler/ir/` passes.** `lower.qdx` lowers each `arm` once into one `ir_arm`. `copies.qdx`, `inline.qdx`, `fields.qdx`, `unbox.qdx` and `trmc.qdx` traverse `bound_names()` and `body` once per arm. `unroll.qdx` records `bound_names()` once in `binds_in_arms` and `switches_in_arms`, and in `simplified_switch` finds the `ir_case` matching `case_index` so each alternative binds its own field positions cleanly.
7. **`compiler/codegen/emit.qdx`.**
   - `live_arms` calls `binders_defined(head.bound_names())` once per arm under a single `arm_mark`, so locals inside the shared body are never counted twice.
   - **Common-layout fast path** (when an arm has zero bound variables, or every `ir_case` binds each variable from the same field slot). If it is the last arm in the `match`, emit zero tag comparisons and fall straight into one `fields_bound` and one `body`; otherwise load the tag word into `rax` once, emit `cmp rax, idx; je body` for each `case_index`, jump to `later_code` if none matches, and emit one `fields_bound` and one shared `body`.
   - **General different-slot path** (when alternatives read the same variable from different slots or orders, as in `named(_, x) | tagged(x, _)` or `a(x, y) | b(y, x)`). Assign each variable in `bound_names()` its single canonical target (its allocated register, or a fixed frame slot `local_disp(depth + k)` if unallocated in a register), emit a compact field-load stub per `ir_case` using the existing two-pass `overwriting` order (preserving scrutinee registers until all fields are read) and jump into the single shared `body` (with the last case falling through directly).

### `U3` in the checker (conditional)

`U3` lives entirely inside the front end (`compiler/ast`, `compiler/parse` and `compiler/check`), leaving `compiler/checked`, `compiler/ir` and `compiler/codegen` unchanged. Matches whose arms are all flat patterns bypass the decision-tree builder and run the direct `U2` path so existing code pays zero compile time; matches containing any nested pattern run Maranget usefulness checking and expand into a decision tree of nested `U2` `k_switch` nodes.

## Order of work

Every compiler step ends with `bootstrap/qdx run tasks -- check`, `tasks -- bench`, `tasks -- compare` and a reseed.

1. **`U2` feature.** Implement `U2` across `compiler/` without using `|` arms inside `compiler/` yet. Add `.case` files under `tasks/cases/language/` covering zero-binder arms, mixed arity, same-slot binders, different-slot and swapped-order binders (both in registers and spilled to the frame), generic unions, `others` with earlier `|` arms, constant unrolling and inlining over `|` arms, and every compile error. Document `U2` in `docs/content/language.md`, `docs/content/errors.md` and `docs/content/status.md`. Reseed.
2. **`U2` compiler cleanup.** Collapse repetitive `match` arms across `compiler/` using `|` (measuring binary size and `tasks -- bench` / `tasks -- compare` to confirm neutral or faster execution and fewer instructions). Reseed.
3. **`U3` nested union patterns (conditional).** Once `G1` and `F1b` land, re-measure remaining nested `match` blocks across the workspace. If justified, extend `pattern` with nested sub-patterns, implement Maranget usefulness checking and decision-tree lowering to `k_switch` inside `compiler/check/`, add `.case` tests and docs, reseed, clean up remaining nested matches across the codebase, reseed again, and remove this file once settled.

## Rejected

- **Catch-all `_ =>` arms.** Silently absorbs new union cases when a union grows, removing qdx's main safeguard during refactoring.
- **Leading `|` before the first arm.** Adds a second spelling for the same construct and breaks qdx's one-form rule.
- **Literal `int` or `bytes` `match`.** A repository scan found only 15 chains of three or more `==` comparisons (mostly character escapes in the lexer), and open types force catch-all arms that `if / else if` already handle directly.
- **`if` guards on `match` arms.** A repository scan found only 24 trivial fallback guards, and runtime conditions break both arm order independence and one-arm-per-case exhaustiveness.
- **Checker duplication for `U2`.** Copying arm bodies per case inflates IR and binary size and causes false `twice` register spills in `compiler/codegen/emit.qdx`.

## Sources

- Rust Reference on patterns and or-patterns: <https://doc.rust-lang.org/reference/patterns.html#or-patterns>
- OCaml Manual on pattern matching: <https://ocaml.org/manual/5.3/patterns.html>
- Luc Maranget, *Warnings for pattern matching* (JFP 2007): <https://moscova.inria.fr/~maranget/papers/warn/index.html>
- Luc Maranget, *Compiling pattern matching to good decision trees* (ML 2008): <https://moscova.inria.fr/~maranget/papers/ml05e-maranget.pdf>
