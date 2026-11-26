# Compiler-threaded ambient values and capabilities (`C1`)

Status: Phases 1–3 landed 26 November 2026 (read-only `ambient`/`with`/`using`, local `let mut` + `ambient mut`/`with mut`, and `io@core/sys` capability gating with zero-cost `()` erasure); Phase 4 (`ambient collect`/`reduce` with `P11` `join`) pending `P11`. Depends on `L2` (`tuples.md`). Addresses the two open design questions in `docs/content/status.md` (state threaded through calls and context passed down unchanged) while unifying static purity for `qdx test`, `P11` fork-join parallelism and `T3` deterministic simulation testing.

## Motivation

Because qdx has pure immutable values and no mutable aliasing, code that walks a tree or runs a compiler/engine pass currently pays a steep boilerplate tax in two places:

1. **Threaded state.** A function that computes a result and updates state (a fresh-name counter `next: i64`, a type `solver`, a list of `errors`, a PRNG state) must take the state as a parameter and wrap `(result, new_state)` in a single-purpose return record. `compiler/ir/` alone defines 30 `got_*` records (`got_taken`, `got_flat`, `got_rewritten`, `got_args`, ...), and callers must manually thread `t.next` into the next call — an error-prone pattern where accidentally passing the old `self.next` is a silent bug.
2. **Unchanged context.** Read-only tables and settings (`ctx`, `shapes`, `bound`, `seen`, `counting`) are passed by hand through every layer of a call tree; 179 functions in the repository take five or more parameters.

At the same time, three other parts of qdx need a static boundary for side effects and environment access:

- **`qdx test`** forbids OS calls in tests (currently checked by a separate static reachability pass and Landlock).
- **`P11` (`parallelism.md`)** requires `join(left, right)` branches to be pure and free of conflicting external I/O or shared mutable state.
- **`E1` / `T3` (`testing.md`)** need deterministic simulation testing where game/engine code runs against a real clock/PRNG in production and a seeded fake clock/PRNG in tests without rewriting the engine.

Rather than copying full multi-shot algebraic effects (with effect-row polymorphism `/ <e1, e2 | r>` and stack-copying continuations), qdx can leverage its **whole-program compiler**, **monomorphization**, **closure specialization** (`compiler/ir/known.qdx`), **register-return unboxing** (`P7`) and **static uniqueness** (`compiler/ir/unique.qdx`) to let the compiler shoulder the threading work at **zero runtime cost**.

## Requirements

In order of importance:

1. **Value semantics and bit-for-bit determinism stay intact.** There are no mutable references, no aliasing pointers and no data races. Every program behaves identically to explicit pure state-passing.
2. **Zero runtime cost.** Passing a read-only ambient costs the same as passing a parameter; updating a `mut` ambient costs the same as returning the updated value in registers (`P7`) or updating a unique `vec[T]` in place (`unique.qdx`). No heap closures, no indirect calls, no stack switching.
3. **Zero boilerplate inside a module.** Private `fn` declarations never need to list ambient parameters or effect rows; the compiler infers transitive ambient usage across the call graph.
4. **Explicit contracts at module boundaries.** `pub fn` declarations state their ambient requirements explicitly, so a caller or coding agent sees a function's full dependencies (including `io`) on one line.
5. **Higher-order functions stay clean.** `list.mapped`, `list.folded`, `vec.mapped` and similar functions require no effect-row type parameters (`[T, U, E]`).
6. **Module rules hold.** Ambient slots follow qdx's normal module addressing and visibility (`pub ambient` vs private `ambient`), making name collisions impossible.
7. **Deterministic parallelism (`P11`).** Read-only ambients and associative accumulators (`collect` / `reduce`) work safely and deterministically inside `join(left, right)`; uncoordinated `mut` writes and `io` inside `join` are compile-time errors.

## Model

An **ambient** is a named, typed slot declared at module level (just like a `const` or `record`), addressed with qdx's normal module rules (bare inside its directory, `@module` from outside):

```qdx
ambient ctx: context
ambient mut next: i64
ambient collect errors: list[bytes]
pub ambient io: unit
```

There are four kinds of ambient slots, all lowered by the same compiler mechanism:

1. **Read-only (`ambient name: T`).** Flows down the call tree unchanged. Any function in scope may read `name` as an ordinary value of type `T`.
2. **Auto-threaded state (`ambient mut name: T`).** Flows down the call tree, may be updated (`name = expr` or `name.push(x)`), and flows back up to the enclosing `with` block.
3. **Deterministic accumulator (`ambient collect name: list[T]` or `ambient reduce name: T = identity by combine`).** May be appended/accumulated (`emit name value`), and combines deterministically across `P11` `join(left, right)` branches in fixed tree order (`combine(left_acc, right_acc)`).
4. **Capability token (`ambient io: unit`, `ambient mut rng: prng`, `ambient clock: fn() -> i64`).** Ordinary ambient slots used to gate OS calls or inject deterministic test doubles.

### Local `let mut` (shared update model)

Alongside `ambient mut`, qdx allows function-local `let mut name = expr;` bindings updated with the same `name = expr` syntax:

```qdx
let mut total = 0;
if flag {
  total = total + 1
};
total
```

Local `let mut` has **no pointers and no aliasing** — it lowers to pure SSA bindings (joining across `if`/`match` branches just like `ambient mut`), keeps zero runtime overhead, unifies local and ambient updates under one rule, and pairs cleanly with `vec[T]` static uniqueness (`compiler/ir/unique.qdx`).

### Providing an ambient: `with`

A `with` expression binds one or more ambient slots for the dynamic extent of its body:

```qdx
// Read-only context
with ctx = declared, shapes = prog_shapes {
  check_funcs(prog.funcs)
}

// Auto-threaded state (extracting both body result and final state via L2 tuple)
let (out, count) = with mut next = 0 {
  let out = transform(tree);
  (out, next)
};

// Deterministic accumulator (returning the collected list as the block's last expression)
let errors = with collect errors {
  check_record_types(prog.records);
  check_union_types(unions);
  check_func_types(prog.funcs);
  errors
};
```

Shadowing an ambient with a nested `with` creates a fresh inner binding for the nested block and restores the outer binding on exit.

### Concrete before / after

**Before (`compiler/ir/fields.qdx`):**

```qdx
record got_taken { next: i64, term: term }

fn taken_result(self: taking, v: value, bound: map[bytes, i64], tail_of_fields: bool) -> got_taken {
  match v.kind {
    v_if(cond, then_term, else_term) => {
      let t = self.taken_term(then_term, bound, tail_of_fields);
      let e = self.at_next(t.next).taken_term(else_term, bound, tail_of_fields);
      got_taken(next: e.next, term: term(steps: [], result: value(at: v.at,
        kind: v_if(cond: cond, then_term: t.term, else_term: e.term))))
    },
    ...
  }
}
```

**After (with `ambient mut next: i64` and `ambient counts: map[bytes, i64]`):**

```qdx
fn taken_result(v: value, bound: map[bytes, i64], tail_of_fields: bool) -> term {
  match v.kind {
    v_if(cond, then_term, else_term) => {
      let t = taken_term(then_term, bound, tail_of_fields);
      let e = taken_term(else_term, bound, tail_of_fields);
      term(steps: [], result: value(at: v.at,
        kind: v_if(cond: cond, then_term: t, else_term: e)))
    },
    ...
  }
}
```

No `got_taken` record, no `self.at_next(t.next)`, no chance of passing stale `self.next`, and identical register-level machine code.

## Rules and semantics

### Module boundaries (`fn` vs `pub fn`)

- **Private `fn`:** The compiler infers the exact set of ambients each private function reads, mutates or collects by computing a fixed point over the call graph. No annotation is needed.
- **`pub fn`:** Must declare any ambients that escape its body with a `using (...)` clause:
  ```qdx
  pub fn read_file(path: bytes) -> result[bytes, io_error] using (io@core/sys)
  ```
  If a `pub fn` reaches an ambient not listed in `using (...)` (and not bound by an internal `with`), the compiler reports an error naming the missing ambient and the call chain. Listing an unused ambient in `using (...)` is also refused so signatures never drift.
- **Entry points:**
  - `main` implicitly has `io@core/sys` available.
  - `test` declarations have **no** ambients available by default; reaching `io@core/sys` inside a `test` is a compile-time error.

### Higher-order functions and closures

- **Direct / specialized higher-order calls (`xs.mapped(|x| ...)`):** No effect-row annotations are needed on `list.mapped`, `list.folded`, `vec.mapped`, etc. When a local closure references an ambient slot and is passed to a higher-order function, `compiler/ir/known.qdx` specializes the callee for that closure; the ambient-threading pass then threads the ambient through the specialized copy.
- **Escaping function values (`fn(A) -> B` stored in a record, list or map):** Escaping closures remain **pure** (cannot capture ambient slots) in v1. This preserves structural equality, ordering, BLAKE3 code hashing and serialization of function values (`docs/content/language.md`) without changing their representation.

### Interaction with `region`, tail calls and `P11` (`join`)

- **Tail calls:** Because read-only ambients lower to extra parameters and `mut`/`collect` ambients lower to extra parameters + `P7` register-returned fields, tail calls between functions sharing the same ambient set remain constant-stack tail calls.
- **`region`:** If a `region` body updates a `mut` or `collect` ambient, the updated ambient value survives the region alongside the block's result. Scalar ambients (`i64`, `bool`, pointer-free records) return in registers via `P7b` with zero evacuation; heap ambients (`vec[T]`, `list[T]`) are evacuated with the result.
- **`P11` `join(left, right)`:**
  - **Read-only ambients:** Allowed in both branches (immutable, zero synchronization).
  - **`io`:** Forbidden inside `join` (compile-time error).
  - **Outer `mut` ambients:** Mutating an ambient bound *outside* `join` is a compile-time error (prevents schedule-dependent results and data races). A branch may still open a local `with mut` for its own work.
  - **`collect` / `reduce` ambients:** Allowed inside `join`. Each branch starts from the slot's identity value (`[]` / `empty`), accumulates locally with zero locking, and at the `join` barrier the results are merged as `combine(left_acc, right_acc)` in fixed tree order — guaranteeing bit-for-bit determinism across any core count.

## Compilation strategy (zero-cost lowering)

Ambient threading compiles away completely before code generation, adding zero runtime primitives:

1. **Check (`compiler/check/`):**
   - Resolve `ambient` declarations using existing module resolution (`compiler/resolve/`).
   - Type-check `with` blocks, ambient reads, `mut` updates and `emit` statements.
   - Run a deterministic call-graph fixed point to infer each function's ambient set `(reads, muts, collects)` — skipping programs that declare no ambients (zero cost for existing builds).
   - Verify `pub fn` `using (...)` clauses, verify every ambient is bound by an enclosing `with` (or `main` for `io`), and enforce `test` and `join` restrictions.
2. **Specialization (`compiler/ir/known.qdx`):**
   - Existing closure specialization turns `xs.mapped(|x| ...)` into a direct specialized copy of `mapped`.
3. **Ambient lowering (`compiler/ir/ambient.qdx`, before `with_records_unboxed`):**
   - For each function using read-only ambients `r1..rk`, append `r1..rk` to its parameters and pass them at every call site.
   - For each function updating `mut`/`collect` ambients `m1..mj`, append `m1..mj` to its parameters, thread the SSA value of each `mi` sequentially through statements/branches, and wrap `(result, m1..mj)` in a flat return record.
   - Existing `P7` (`compiler/ir/fields.qdx`) immediately unboxes that return record into registers (`rax, rdx, rcx, ...`), and existing `unique.qdx` lowers unique `vec[T]` ambient updates to in-place mutations.
   - For `join(left, right)` with active `collect`/`reduce` ambients, each thunk starts with the identity value and returns `(branch_result, branch_acc)`, and the parent merges `combine(left_acc, right_acc)` after `join`.

## Settled design decisions

1. **Extracting final `mut`/`collect` state from `with`:** `with` is an ordinary expression block and always evaluates to its body's last expression (no special `with` destructuring form). To return both a result and final ambient state, the block returns a tuple (`L2`), e.g. `let (out, count) = with mut next = 0 { let out = transform(tree); (out, next) };`.
2. **Early return (`?`) and `mut`/`collect` ambients:** Updates made before `?` exits with `err(e)` **persist** to the caller. This is zero-cost under state-passing lowering and matches error/log accumulation during partial failure; callers that want transactional rollback open a local `with mut x = x { ... }`.
3. **`trait` methods and `using`:** A `trait` method's `using (...)` clause is part of its contract. An `impl` may use at most the ambients listed on the `trait` method (using fewer — being purer — is always allowed). Traits without `using` (such as `equatable`, `ordered`, `hashed`, `shown`) are guaranteed pure for every `impl`.
4. **Register budget overflow:** `P7` returns up to 11 scalar words in registers. If a function's combined result and threaded `mut`/`collect` ambients exceed 11 words, lowering falls back cleanly to a boxed return record rather than imposing a language-level limit.
5. **Evaluation order in argument lists and literals:** Left-to-right evaluation order for call arguments, tuple elements and record fields (already followed by ANF lowering in `compiler/ir/lower.qdx`) is a fixed language guarantee so `mut` ambients remain deterministic across builds and optimisations.

## Rejected

- **Global mutable variables.** Violate qdx's value semantics, break test isolation, and make `P11` parallelism unsafe.
- **Full multi-shot algebraic effects (delimited continuations / `resume`).** Require stack copying or heap-allocated continuation frames, add runtime overhead, and are unnecessary for context, state, accumulation and capabilities.
- **Explicit effect-row polymorphism (`/ <e1, e2 | r>`) on every higher-order function.** Pollutes `core/` signatures (`mapped`, `folded`, `filtered`) and increases LLM/human error rates; whole-program specialization makes it unnecessary.

## Order of work (when approved)

1. **Read-only `ambient` + `with` + `pub using`:** Add AST/parse/resolve/check inference and parameter-passing lowering; verify zero instruction regression on `tasks -- bench` and refactor a `compiler/check/` pass to measure clarity and token savings.
2. **Local `let mut` and `ambient mut` auto-threading:** Add SSA `name = expr` lowering for local `let mut` and `ambient mut` + `region` survival; eliminate `got_*` records in `compiler/ir/` and verify `tasks -- bench` stays at `<= 1.000`.
3. **Capability gating (`io@core/sys`):** Gate `raw_kernel_call` on `io@core/sys`, auto-provide in `main`, forbid in `test`; replace ad-hoc OS-call checks in `qdx test` with the general type check.
4. **Deterministic `ambient collect` / `reduce`:** Add accumulator slots and `P11` `join` tree-combining once `P11` lands; wire `E1`/`T3` `random` and `clock` capabilities.
