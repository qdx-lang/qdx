# Value-semantics field assignment and `&mut` parameters (`L4`)

Status: approved, 16 December 2026. Revised 18 December 2026 to replace consume-and-return `mut` parameters with `&mut` parameters that keep value semantics, following the rewrite of `ownership.md`. Scheduled ahead of `O1` so ownership analysis is built directly on the final record-update syntax without carrying record `with { ... }`.

## Motivation

Today qdx updates a record with ML-style `base with { field: value }`. That has three drawbacks for a language aiming at a systems-language surface with pure value semantics:

1. **Nested updates are noisy.** Updating a nested field requires repeating every enclosing record (`a with { b: a.b with { c: 1 } }`).
2. **`let mut` and `ambient mut` have an awkward gap.** Updating a field on a `let mut` or `ambient mut` record still forces `state = state with { count: state.count + 1 };` instead of `state.count = state.count + 1;`.
3. **Record `with` duplicates syntax with ambient `with`.** Removing record `with { ... }` leaves `with` with a single meaning (binding an `ambient`) and gives every mutable update one uniform systems-language form.

## Design

### Field assignment (`p.x = expr`, `p.a.b = expr`)

Any binding declared `mut` (`let mut`, `ambient mut`) or passed as a `&mut` parameter may update a record field or nested field path in place syntactically:

```qdx
record player { name: string, x: i64, y: i64 }

pub fn move_by(self: &mut player, dx: i64, dy: i64) {
  self.x = self.x + dx;
  self.y = self.y + dy;
}
```

- **Pure value semantics.** `p.x = v` never mutates another binding that holds a copy of the old value (`let a = p; p.x = 10;` leaves `a.x` unchanged). A `&mut` is never held in a record, so there is no mutable aliasing and no hidden reference.
- **Lowering.** `p.a.b = v` lowers to rebuilding each record along the path and rebinding `p` (semantically identical to `p = p with { a: p.a with { b: v } }`, using the existing `let mut` and `ambient mut` SSA/rebinding machinery). When `p` is statically unique (`compiler/ir/unique`, and always for a `&mut` parameter under `O1`), the backend updates the field in place with zero allocation and zero copy.
- **Rules.**
  - The root name must be a `let mut`, an `ambient mut`, or a `&mut` parameter. Assigning to a field of an immutable `let`, `ambient`, or any other parameter is a compile error.
  - Every intermediate and final segment must be a valid field of a record type, and `v` must match the field's concrete type (including type arguments).
  - An opaque record's fields may be assigned only in the directory that declares the record (matching the visibility rule of record construction).
  - As with `x = expr`, compound forms (`+=`, `-=`, `++`) are not added.

### `&mut` parameters

Any function parameter, including `self`, may take `&mut T`:

```qdx
pub fn move_by(self: &mut player, dx: i64, dy: i64)
```

- **Value semantics.** `p.move_by(1, 2)` means exactly what `p = p.moved_by(1, 2)` would. The caller passes a `let mut`, an `ambient mut` or its own `&mut` parameter, and sees the changed value when the call returns.
- **Rebinding and fields.** Inside the body, `&mut` permits rebinding (`x = expr`) and field assignment (`x.f = expr`).
- **One access at a time.** A call that passes `&mut v` may not pass `v` in any other argument, so `f(&mut v, &v)` is refused.
- **Lowering.** A `&mut` to a whole binding passes its words in registers and returns them changed, as an `ambient mut` is lowered today, because no value is placed on the stack and passed by its address (`reasons.md`).
- **Part of the type.** The mode is part of the function's type (`fn(&mut player, i64, i64)`) and of `trait` signatures.

Returning a `&mut`, its lifetimes, and exclusivity across statements come with `O1` (`ownership.md`).

### Removal of record `with { ... }`

Following *"One form for each construct"* (`docs/content/internals/reasons.md`), record `with { ... }` is removed rather than kept alongside field assignment. Ambient `with name = expr { ... }` and `with mut name = expr { ... }` stay unchanged.

Where a record needs every field set at once, construct it by name (`point(x: 1, y: 2)`). Where an inline expression previously wrote `expr with { f: v }`, write a `let mut` binding before the call (or a block `{ let mut tmp = expr; tmp.f = v; tmp }`).

### Interaction with `O1` (Ownership)

`L4` pairs directly with `O1` (`ownership.md`):

- `O1` writes every parameter's mode (`T`, `&T` or `&mut T`), and `L4` adds the `&mut` form first.
- An owned `let mut` or a `&mut` parameter is statically unique, so `p.x = v` overwrites `p.x` in place and deterministically drops the previous value of `p.x` if it is owned.
- A field is changed through `&mut` without moving it out, as in `state.items.push(x)`.

## Order of work

1. **Parser and AST:** Accept `&mut T` on function parameters (including `self`) and in function types, and field-path assignment statements (`name.f1...fn = expr`).
2. **Checker:** Verify the `mut` or `&mut` root requirement, record field types, opaque-record directory visibility, and that a call passing `&mut v` passes `v` nowhere else.
3. **IR lowering:** Lower field-path assignments to record construction and `let mut` / `ambient mut` rebinding, verifying that `compiler/ir/unique` keeps in-place updates intact.
4. **Migrate existing code:** Convert the ~568 record `with { ... }` sites across `compiler/`, `std/`, `engine/`, `examples/`, and `tasks/cases/`.
5. **Remove record `with { ... }`:** Drop record-`with` parsing, checking, and lowering; update `docs/content/language/records.md`, `docs/content/learn/records.md`, `docs/content/errors/records.md`, and `docs/content/guides/differences.md`; reseed and verify `build/qdx2 == build/qdx3`.
