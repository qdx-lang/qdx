# First-class tuples (`L2`)

Status: decided 26 November 2026, not yet built. Prerequisite for `C1` (`ambient.md`) and cleans up multi-value returns across `core`, `std`, `compiler` and `P11` (`join`).

## Motivation

Today, returning two or more values from a function or a `with` block requires declaring a one-off `record` (such as `vec_pop[T]`, `split`, `pair[A, B]`, `checked_batch`, or `got_*`). A full, arbitrary-arity tuple family removes that friction without introducing an arbitrary size cap (following qdx's rule that no number is picked by feel) and integrates directly with `P7` register-return unboxing and derived traits.

## Requirements

In order of importance:

1. **Full arbitrary-arity family.** No hard-coded maximum arity (no 2/3/8-element cap) and no hand-written per-arity `impl`s.
2. **Zero runtime cost.** Tuples use the same flat layout (`compiler/checked/layout.qdx`) and register-return / unboxing passes (`P7`, `P7b`, `unbox.qdx`) as ordinary records, including inline 32-byte SIMD (`ymm`) elements.
3. **All derived traits work automatically.** Structural `==`, `<`, `shown`, `hashed`, `encoded`, `decoded` and `reported` work on any tuple whose element types have those traits, through existing `fold`/`build` derivation.
4. **Familiar syntax for agents and people.** `(A, B)` types, `(a, b)` literals, `t.0` / `t.1` indexing, and `let (a, b) = expr` destructuring (with `_` to ignore elements and nested destructuring).
5. **No cost to programs that do not use tuples.**

## Syntax and semantics

- **Types:**
  - `()` — 0-tuple (empty tuple, 0 words). Existing `unit` in `core` stays unchanged for backwards compatibility.
  - `(T,)` — 1-tuple (trailing comma disambiguates from parenthesized type `(T)`).
  - `(T0, T1, ..., Tn)` — N-tuple for any $N \ge 2$ (optional trailing comma).
- **Expressions:**
  - `()` — empty tuple value.
  - `(e,)` — 1-tuple value (trailing comma disambiguates from grouped expression `(e)`).
  - `(e0, e1, ..., en)` — N-tuple value, evaluated left to right.
- **Indexing:**
  - `t.0`, `t.1`, `t.2`, ... — compile-time checked constant field index (`0 <= index < arity`). Out-of-range indices are compile-time errors naming the tuple type and arity.
- **Destructuring in `let`:**
  - `let (a, b) = expr;`
  - `let (a, _) = expr;` (`_` ignores an element without binding a name).
  - `let ((a, b), c) = expr;` (nested tuple destructuring).
  - Optional type annotation on the whole binding: `let (a, b): (i64, bytes) = expr;`.
  - Arity mismatch between pattern and value is a compile-time error.
- **Empty-tuple (`()`) ergonomics:**
  - An `if` without `else` (`if cond { body }`) is allowed when `body` has type `()` or `never`, and evaluates to `()` (eliminating boilerplate `} else { 0 };` branches).
  - A block ending in a statement followed by `;` (with no trailing expression) evaluates to `()`.
- **Traits and reflection:**
  - A tuple `(T0, T1, ...)` behaves as an anonymous positional record with fields named `"0"`, `"1"`, ... in declaration order.
  - `equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded`, `reported` and any user trait with a `derived` body work on tuples of any arity automatically.
  - `shown` formats `(1, "hi")` as `(1, "hi")` (and `()` as `()`, `(1,)` as `(1,)`).

## Compilation strategy

Tuples reuse almost the entire existing record machinery:

1. **AST & Parser (`compiler/ast`, `compiler/parse`):**
   - Add `t_tuple(items: list[ty])` to `ty`, `e_tuple(items: list[expr])` and `e_tuple_index(target: expr, index: i64)` to `expr`, and tuple destructuring patterns to `s_let`.
   - Lexer/parser already distinguish `.` followed by an integer literal from floating-point tokens (qdx has no floats); `t.0` parses cleanly as tuple index `0`.
2. **Type checker & unification (`compiler/check/`):**
   - Add `iv_tuple(items: list[itype])` to `itype` in `compiler/check/unify.qdx` (unifying element-wise, just like `iv_record` args).
   - Type-check `e_tuple`, `e_tuple_index`, and `let (...) = ...` destructuring (desugaring nested destructuring into sequential `s_bind` + `k_get` steps in `compiler/checked/`).
   - Extend `fold`/`build` unrolling (`compiler/check/unfold.qdx`) so derived traits walk `t_tuple` elements by positional index `0..N-1`.
3. **Layout, IR & Codegen (`compiler/checked/layout.qdx`, `compiler/ir/`, `compiler/codegen/`):**
   - `t_tuple(items)` computes its layout with the exact same `field_layout` / `block_layout` helper used by records (handling scalar and 32-byte `ymm` fields identically).
   - In `compiler/ir/lower.qdx`, `k_tuple` lowers to `v_make(tagged: false, case_index: 0, fields: ...)` and `k_tuple_get` lowers to `v_get(target, index, offset, ymm)` — **no new IR node or codegen instruction is needed**.
   - `P7` register return, `P7b` region return (flat and branched), and `unbox.qdx` record unboxing apply to tuples automatically.

## Order of work

1. Add `t_tuple`, `e_tuple`, `e_tuple_index`, `let (...)` destructuring, `else`-less `if` returning `()` and trailing-semicolon `()` blocks in `compiler/ast`, `compiler/parse`, `compiler/resolve` and `compiler/check` (including `iv_tuple` in `unify.qdx`).
2. Wire `t_tuple` through `compiler/checked/layout.qdx`, `compiler/check/unfold.qdx` (derived traits) and `compiler/ir/lower.qdx` (reusing `v_make`/`v_get`).
3. Add `.case` tests (0-tuple, 1-tuple, N-tuple, nested destructuring, SIMD elements in tuples, register return out of `region`, `==`/`<`/`show`/`hash`/`encode`/`decode`, and error messages), verify `tasks -- bench` stays at `1.000`, document in `docs/content/language.md`, and reseed.
