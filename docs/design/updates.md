# Record updates

Status: Step 1 built and seeded 21 November 2026; Step 2 (replacing compiler record-update boilerplate) remains.

Values in qdx never change after they are made, so producing a new record with one or two fields changed means building the whole record again. Across `compiler/`, `core/` and `std/`, 132 record constructions copy 468 unchanged fields one by one (`field: self.field`), such as the 10-field `live` record in `compiler/codegen/emit.qdx` and the 9-field `program` record in `compiler/ast/ast.qdx` and `compiler/parse/items.qdx`, alongside dozens of single-purpose `with_*` helper functions. Adding a field to a large state record breaks every helper that copies it, even when the helper does not touch the new field. This design adds `value with { field: expr, ... }` to update chosen fields of an existing record without repeating the type name or copying unchanged fields by hand, while keeping full construction strict whenever a record is made from scratch.

## Requirements

In order of importance:

1. **Practical for everyday updates.** Changing one or two fields of a record does not copy the unchanged fields or repeat the type name and module address, and flows left to right after dot calls.
2. **One form, mistakes caught at compile time.** Every malformed or pointless update, such as an empty update, updating every field, repeating a field, writing `=` in place of `:`, or updating a non-record, is rejected at compile time with the right form shown.
3. **No mutation and no new run-time semantics.** The base value is never modified, evaluation is strict and left to right with the base evaluated once, and unchanged fields are copied by word (preserving structural sharing).
4. **Module and type rules hold.** A `pub opaque` record can be updated only in its own directory, and a generic record keeps its type arguments unchanged.
5. **No IR or code generator additions.** The checker desugars each update into existing checked nodes, so unboxing and later optimisations apply without teaching the backend anything new.

## Meaning

### Syntax and precedence

A record update writes the base expression, `with`, and a non-empty comma-separated list of `field: expr` initialisers in braces.

```qdx
record player { name: bytes, x: int, y: int, hp: int }

fn moved_by(self: player, dx: int, dy: int) -> player {
  self with { x: self.x + dx, y: self.y + dy }
}
```

- `with` is contextual rather than reserved, like `fold`, `build`, `derived`, `needs`, `opaque` and `as`, so existing names are never broken. It starts a record update only right after a primary or dot-access chain, a position where no other identifier can appear in qdx.
- In the grammar, `update` sits between `access` and `unary`:

```text
unary  = ( "-" | "~" ) unary | update ;
update = access { "with" "{" name ":" expression { "," name ":" expression } "}" } ;
```

- Placing `update` above `access` lets `p.moved(1) with { y: 0 }` and chained `p with { x: 1 } with { y: 2 }` parse without parentheses, while reading a field or calling a dot method right on the result writes `(p with { y: 0 }).x`.
- Inside `{ ... }`, a trailing comma is refused as in every other list in qdx. If `with` is not followed by `{`, the parser reports `expected '{' after 'with', as in value with { field: value }`. If `=` follows a field name instead of `:`, the parser reports `use ':' in a record update, as in value with { field: value }`. An empty `with {}` reports `a record update must change at least one field`.

### Evaluation order

Evaluation stays strict and left to right. The base expression is evaluated once before any updated field expression, and the field expressions are evaluated in the order written, before making the new record. An expression inside an updated field can still read the base variable, as in `self with { x: self.x + 1 }`.

### Types and rules

- **Records only.** The base expression must have a record type (`t_record`). A union, world, primitive type, `never` or unconstrained type parameter is refused with `'with' updates a record, but this is <type>`.
- **Opaque types.** A `pub opaque` record can be updated only in the directory that declares it. Outside that directory, the compiler refuses it with the existing opaque-fields message, `the fields of '<name>' are not visible outside <dir>, because it is opaque`.
- **Field checks.** Each named field must belong to the record (`record '<name>' has no field '<field>'`), may appear at most once (`field '<field>' of '<name>' is given more than once`), and must match the field's declared type (`field '<field>' of '<name>' must be <want> but is <got>`), with generic type parameters substituted from the base record's type arguments.
- **Not all fields.** Updating every field of the record leaves the base value unused and is refused with `all fields of '<name>' are updated; write <name>(...) instead`. If a record has zero fields, `with {}` is already refused as empty; if a record has one field, updating it updates every field and is refused by this rule.
- **Generic records preserve types.** An update keeps the base expression's exact type, including its type arguments, so updating `pair[int, bytes]` always gives `pair[int, bytes]`. Changing a type argument constructs the target type explicitly with `pair(...)`.
- **Single-level updates.** Dotted paths such as `self with { widths.sums: ... }` are not included in this design; nested records compose cleanly by nesting `with`.
- **Where it may appear.** A record update is an expression, so it works inside functions, blocks, `region` blocks, `test` bodies and comparisons, and is refused in `const` declarations like `make` and field access. Inside a trait's `derived` body it works on concrete record values, while updating `self` directly is refused because `self` has no known fields there.

## Code

The implementation stays entirely inside the front end (`compiler/ast`, `compiler/parse`, `compiler/resolve` and `compiler/check`), leaving `compiler/checked`, `compiler/ir` and `compiler/codegen` unchanged.

1. **`compiler/ast/ast.qdx`.** Add `e_update(base: expr, inits: list[init])` to `expr_kind`.
2. **`compiler/parse/parser.qdx`.** Call `self.update_loop(self.dot_loop(self.parse_primary(tokens)))` from `parse_unary`. When the next token has `ident_of() == "with"`, `update_loop` checks for `{`, parses one or more `name: expr` entries via `parse_update_inits`, refuses `with {}` and `=` in place of `:`, and loops so chained `with { ... } with { ... }` parses left-associatively. Add `e_update` arms to the exhaustive matches in `top_op` and across the later stages.
3. **`compiler/resolve/resolve.qdx` and `compiler/resolve/cycles.qdx`.** Walk `base` and `inits` as for `e_make` and `e_field`. No extra module dependency edge is recorded, because `base` already carries the record type by the same reasoning that covers dot calls in `docs/content/internals.md`.
4. **`compiler/check/`.** Add `e_update` handling in `consts.qdx` (refused as `not_constant_part`), `derive.qdx` (walks `base` and `inits` in `expanded`, returns `false` in `has_others` and `builds_a_record`, refused in `derived_call`), `runner.qdx` (`panic(unsplit)` in claim splitting), `tests.qdx` (`not_a_claim` at claim top level), and `check.qdx` (`typed_expr` calls `typed_update` in `calls.qdx`).
5. **Desugaring in `typed_update`.** Check `base` with `expected` as its expected type. Verify `t_record(record_name, args)`, check `check_representation_visible` using the `record_decl` from `record_named`, and resolve the record's field list via `fields_of(record_name, args)`. Validate each init against `fields`, type-check its value with the field's concrete type as `expected`, and reject empty updates and updates covering every field.
6. **Checked tree emitted.** Build a `k_make(tagged: false, case_index: 0, fields: ...)` whose `placed` list evaluates every updated field first in written order, followed by `k_get(target: k_var(name: base_name), index: slot)` for each omitted field in declared order.
   - If the checked `base` expression is already `k_var(v)` and none of the updated field expressions re-binds `v` in an inner block (note that qdx has no assignment, and any `let v = ...` inside a nested block shadows `v` only after its own right-hand side is evaluated, though placing `let` shadowing checks aside, binding a fresh variable whenever `base` is not a plain `k_var` — or binding uniformly when needed — guarantees soundness), emit `k_make` directly over `k_var(v)`.
   - Otherwise, wrap the `k_make` in `k_block(stmts: [s_bind(name: fresh, value: base_val)], result: k_make(...))`. Give `fresh` a unique name that contains a character source names cannot write and **does not start with `%`**, such as `"update:" ++ line ++ ":" ++ col` (with line and column from `e.at`), so it never collides with `compiler/ir/lower.qdx`'s `%` temporaries (`made_mark`) and never repeats within a function, which would cause `compiler/codegen/emit.qdx` to spill it to a frame slot.
   - Because `k_block` + `s_bind` + `k_make` + `k_get` are already lowered by `compiler/ir/lower.qdx` and optimised by `compiler/ir/unbox.qdx` and `compiler/ir/copies.qdx`, `compiler/checked`, `compiler/ir` and `compiler/codegen` need no changes.

## Order of work

Each step ends with the full suite (`bootstrap/qdx run tasks -- check`), `tasks -- bench`, `tasks -- compare` and a reseed.

1. **The feature.** Add `e_update`, parsing, name resolution and `typed_update` desugaring. Add `.case` files under `tasks/cases/language/` covering single-field and multi-field updates, evaluation order (left to right, base evaluated once), generic records, dot-call and chained updates, `opaque` visibility, and every compile error (`non-record`, unknown field, duplicate field, empty `with {}`, all fields updated, missing `{`, `=` instead of `:`, `const` rejection). Document `with` in `docs/content/language.md`, `docs/content/errors.md` and `docs/content/differences.md`. Reseed.
2. **Clean up compiler boilerplate.** Replace hand-written record-update boilerplate in `compiler/` (such as `live` and `pending` in `compiler/codegen/emit.qdx` and `program` in `compiler/ast/ast.qdx` and `compiler/parse/items.qdx`) where it improves clarity, and verify `tasks -- bench` and `tasks -- compare` stay neutral or faster. Reseed.
3. **Remove this design file** once built and documented.

## Rejected

- **Constructor spread syntax (`live(..self, next: 1)` or `live(next: 1, ..self)`).** It repeats the record type name and any `@module` address on every update, and wraps around dot chains instead of continuing them left to right. Putting `..self` at the end, as in Rust, also breaks left-to-right reading when `self` is computed by a call.
- **Parentheses instead of braces (`self with (next: 1)`).** Record declarations already use braces (`record live { ... }`), and braces match the form agents expect from C#, OCaml, F# and Lean.
- **Compiler-generated `.copy(...)` methods.** qdx has no default arguments and no compiler-synthesised methods per record type, and adding them would violate the rule that the compiler knows only primitives.
- **Dotted nested paths (`self with { widths.sums: ... }`) in this first version.** Nested paths add left-hand path syntax and cross-module `opaque` boundary rules for a pattern that appears rarely compared to flat updates, and can be added compatibly later.
- **Changing generic type arguments during an update.** Keeping the base record's exact type matches Rust, C#, Gleam and Elm, avoids ambiguity during unification (`integers.md`), and prevents accidental type changes.
- **Combining multiple base records, updating union cases, field shorthand (`x` for `x: x`) and implicit field scope (`self with { b: a + 1 }`).** Each violates qdx's one-form rules or requires knowing a dynamic union case.

## Sources

- C# `with` expressions on records: <https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/operators/with-expression>
- OCaml record functional update (`{ expr with field = value }`): <https://ocaml.org/manual/5.3/expr.html#ss:expr-records>
- Rust struct update syntax (`Struct { field: value, ..base }`): <https://doc.rust-lang.org/book/ch05-01-defining-structs.html#creating-instances-from-other-instances-with-struct-update-syntax>
- Gleam record updates: <https://tour.gleam.run/data-types/record-updates/>
- Elm record updates: <https://elm-lang.org/docs/records>
