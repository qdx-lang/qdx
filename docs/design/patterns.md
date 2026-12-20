# Union patterns (`U3`, `U4`)

Status: `U4` approved 17 December 2026 and scheduled first. It was redesigned on 18 December 2026 so that every part makes programs faster, and layouts, hashes and encodings change freely. `U3` (nested union patterns) remains deferred. Or-patterns (`U2`) are built and documented under Unions and match in `docs/content/language/records.md` and in `docs/content/internals/generated-code.md` and `docs/content/internals/reasons.md`.

## Wildcard field patterns and compact unions (`U4`)

Matching cases whose fields are all ignored repeats `_` for every field (`v_world(_, _, _, _, _) | v_binary(_, _, _, _, _) | v_compare(_, _, _, _)`). Flat unions such as `machine_op`, with 25 `m_simd_*` and 18 `m_raw_*` cases, make about 20 compiler passes repeat the same long arm lists.

Grouping those cases the way unions are stored today would cost speed. Every case with fields is a heap block, so `m_float(op: float_op)` is a block that points to a second block, and making one allocates twice. A case that holds only a fieldless union, as `t_int(kind: int_kind)` does, allocates a block for one byte. An arm also compares the case number once for every case it names, so a dispatch on `machine_op` runs up to about 60 compares in a row.

### Design

1. **`case(..)` pattern (Rust / Gleam syntax).** Writing `..` inside a case pattern's parentheses ignores all fields of that case regardless of arity (`v_world(..) | v_binary(..) | v_compare(..)`).
   - Every case name is still listed, so adding a case to a union still breaks every `match` on it.
   - Adding or removing a field no longer breaks arms that ignored all of its fields.
   - `..` stands alone as the only item in `case(..)`. It is refused on fieldless cases (`nil(..)` → write `nil()`), and binds no names, so it combines freely with `|` arms that bind no names.
   - Run time: nothing changes, since an ignored field is already never loaded.
2. **Cases packed into their number.** A case whose fields are all fieldless unions or `bool` holds no block. Its value is a number, the case's first number plus its fields packed in bits, each field taking the bits its count of values needs. `t_int(kind: int_kind)` and `fo_compare(by: float_comparison, kind: float_kind)` become numbers.
   - Run time: making one is one `lea`, or a constant, where it allocated before. Reading a field is a `sub` for a lone field, or a shift and a mask. A region copies nothing for it, since it is below every address.
   - Every number of a union, counted in declaration order across its whole space (see 3), stays below `lowest_address` (`0x10000`, the bound below which neither Linux, through `vm.mmap_min_addr`, nor Windows maps memory, and below the image and the heap). The first case that would pass it, and every case after, keeps a block.
3. **Nested unions share one space of numbers.** A case with exactly one field whose type is a union, after its type arguments are put in, stores no block of its own. Its value is the inner union's value, and the inner union's numbers and block tags take a range of their own inside the outer's. A union and every union nested in it this way form one space, numbered together, and each case of the space keeps one number and one tag wherever it is used.
   - Run time: making `m_simd(op)` costs nothing, reading `op` costs nothing, and matching `m_simd(op)` is one range check. `some(d)` of an `option[declared]` allocates nothing.
   - A case is nested only when it is the only case of its union with one field of that type, and the inner union does not hold the outer one in a field, directly or through other unions. Every other case keeps its block. So `t_vec(elem: ty)` inside `ty` keeps its block, and so do the ten `m_vec_*(elem: ty)` cases and `m_opaque(of: ty)` of `machine_op`.
   - An inner union is nested only when exactly one case of all the union instances the program uses claims it this way. When two cases claim the same inner union, as the `err` cases of `result[bytes, io_error]` and `result[child, io_error]` both claim `io_error`, neither is nested and both keep their blocks. So every space is a tree, an inner union never gains a tag from an outer union it is not used in, and a nested union's numbers are always one run. The choice is made once, after every instance is known, and it changes only speed, never what a program means. Sharing one space between every outer union of an inner one was rejected, because `io_error` would then carry a tag for the 14 results that hold it, and would read it on every match.
   - The `change` and `part` unions a `world` declares never nest and are never nested, since the world runtime in `compiler/parse/runtime/world.qdx` reads them from memory as blocks with a byte tag and word fields.
   - A fieldless inner union never nests, and its case packs as step 2 says. Nesting moves an inner union's numbers away from 0, and a packed field stores its value's own bits, so a fieldless union must keep the numbers 0 to n−1 wherever another case packs it. Making such a case costs a `lea` and reading its field a `sub`, where nesting would cost nothing.
   - The space decides block tags on all its block cases together, by today's rule: none when only one case has a block, a byte up to 256 such cases, a word beyond. An inner union used on its own keeps its space's numbers and tags.
4. **Arms test in one step.** An arm whose numbers form one run is one range check (`sub`, `cmp`, `ja`). Otherwise, when every number it tests is below 64, it is one `bt` against a mask. A `match` with at least `jump_table_arms` arms, whose numbers all lie below 256, jumps through a table of 32-bit distances indexed by the number, with no range check first, since a case number is always one of its union's. `jump_table_arms` is 4, measured on the compiler building itself: tables from 4 arms took 1.81% of its instructions away, from 8 arms 1.76% and from 16 arms 1.52%, and 4 against 8 made no difference in time. Each entry is a distance from its own end, so counting instructions moves it like a jump, and that costs a fifth instruction in the dispatch.
   - Run time: a dispatch on the grouped `machine_op` is a handful of range checks and one inner `match`, instead of up to about 60 compares.
5. **Case numbers in `std`.** `std/hash`, `std/encoding/binary`, derived `equals` and derived `order` work by `case_index`, the declared position, so hashes and encodings stay the same across compiler versions and layouts. Reading the raw number in their place was rejected, because a packed field's bits ignore the field type's own `equals`, so two values equal by it would hash differently, and because an encoding would then change with every layout. `case_index` costs one read of the number for a union with no packed or nested case, where every number is its case's index, and a match over the cases otherwise. Derived `equals` keeps its paired match, which is one dispatch on the left value and one compare of the right value's case. `build_case` checks its index against the count once and then halves the range, so decoding a union takes `log2(n)` compares instead of up to `n`. The built-in `case_number` gives the raw number for reflection, and costs nothing.

### Order of work (`U4`)

Every compiler step ends with `bootstrap/qdx run tasks -- check`, `bootstrap/qdx test --coverage`, `bootstrap/qdx bench benches/ --compare before --fail-on-regression` and a reseed (`bootstrap/qdx run tasks -- seed`).

1. **Parser and checker.** Accept `..` in case patterns (`compiler/parse/`, `compiler/source/ast.qdx`, `compiler/check/`), refuse `case(..)` on fieldless cases, and add `.case` tests and docs (`docs/content/language/records.md`, `docs/content/errors/records.md`).
2. **Arm tests.** Range checks, `bt` masks and jump tables in `compiler/codegen`. Measure `jump_table_arms` with `qdx bench` and with `command time compare` on the compiler building itself, and record the number and its reason here.
3. **Packed cases.** The layout in `compiler/check/checked/layout.qdx`, making, matching and reading fields, `case_number`, `case_index` read as the number where every number is its index, and the halving dispatch of `build_case`. Extend the generated test that fills every shape of record and union and takes it through regions and `vec`s (`storage.md`).
4. **Nested spaces.** Numbering a space, the same pieces as step 3, and the copy and scan routines of regions, with the same generated test.
5. **Group `machine_op` and migrate.** Split `m_simd_*`, `m_raw_*` and `m_vec_*` into `m_simd(op: simd_op)`, `m_raw(op: raw_op)` and `m_vec(op: vec_op)`, replace multi-`_` patterns with `case(..)` across `compiler/` and `std/`, and verify `build/qdx2 == build/qdx3`.
6. **Record the results.** Before and after numbers for each step here, and the new layout and arm tests in `docs/content/internals/generated-code.md`.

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
