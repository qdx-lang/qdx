# Unified codegen and IR register-class pipeline (`G1`)

Status: approved, 16 December 2026. Scheduled first ahead of `L4`, `N1` and `O1` to fix the float-in-region memory leak and eliminate the forked GPR-only vs mixed (GPR+YMM) codegen and IR paths.

## Problem

When SIMD (`ymm`) was added to the originally GPR-only backend, a parallel "mixed" path was bolted on alongside the GPR-only path. Once scalar floats (`f16`, `bf16`, `f32`, `f64`) were also placed in YMM registers, **every function touching a float** was diverted into that secondary path, exposing both a memory leak and widespread missing optimisations:

### 1. Float `region` memory leak (direct symptom)

Three gaps compound when a function with floats uses a `region` in a tail-recursive loop:

1. **`compiler/codegen/function/function.qdx` (lines 8–49):** `emitted_func` branches on `if not has_ymm_params and ymm_vars.is_empty()`. The `else` (mixed) branch hardcodes `loops = looping(mark: none(), ...)` and never calls `loop_regions_of`, so loop-region heap marks are never saved or reset across iterations. It also hardcodes `param_homes: none()`.
2. **`compiler/codegen/function/body/body.qdx` (lines 304–319):** The `ymm_vars` branch of `st_let` omits `.with_loop_now(self.is_loop_region(...))` (present only on the GPR branch at lines 339 and 345).
3. **`compiler/codegen/function/loops/loops.qdx` (lines 20–30):** `arith_operands` omits `v_builtin(m_float(_), args)` and pure `m_simd_*` operations, so float/SIMD accumulators are not recognised as `address_free` by `settled_free`.

### 2. Other forks from the same root cause

Across `compiler/codegen/` and `compiler/ir/`, the same GPR-vs-YMM split recurs:

- **Register allocation (`compiler/codegen/function/regalloc/allocation.qdx`, lines 276–303):** `if not has_ymm` splits allocation; the mixed branch drops `follows` and `wanted` register-coalescing hints (`empty_ordered_map()`).
- **Calls and tail calls (`compiler/codegen/function/body/call.qdx`, lines 3–37; `compiler/codegen/function/body/simd/simd.qdx`, lines 632–643):** `emitted_call` vs `emitted_mixed_call` split call emission. `emitted_mixed_call` falls back to non-tail `c_call` whenever stack arguments exist (`split.stack_bytes > 0`), and `call.qdx:27` disables tail calls whenever the caller has YMM parameters—causing stack growth on deep float recursion.
- **IR loop rotation (`compiler/ir/rotate/rotate.qdx`, lines 173, 189):** Bails out completely when `self.has_ymm_sig()` and hardcodes `carried.falses()` for `param_ymm`.
- **IR record/union unboxing (`compiler/ir/unbox/fields/facts.qdx`, lines 35–48; `compiler/ir/unbox/unbox.qdx`, line 719):** Refuses to unbox any record or union containing a float/YMM field (`not fields.any_ymm_field(ymm_vars)`), and `unbox.qdx` hardcodes `split_false_bools()` when splitting record parameters—preventing `vec3 { x: f64, y: f64, z: f64 }` and similar numeric records from unboxing.
- **Repeated YMM re-derivation:** Because IR bindings (`st_let`) do not record their register class, `function.qdx`, `body.qdx` (`value_returns_ymm_in`), `unbox/fields/plan.qdx` (`term_is_ymm_ir`), and `allocation.qdx` each re-walk terms to rediscover which names live in YMM.
- **Scattered 60-arm `machine_op` classification:** Roughly 20 files across `ir/` and `codegen/` each maintain their own hand-written `match` over all `m_*` variants to ask whether an op is pure, traps, allocates, writes memory, returns YMM, or is address-free. Adding a new op (such as `m_float(_)`) easily drifts silently in passes like `loops.qdx`.

### 3. Companion macro bug in `ambient.qdx` (blocks `L4` and float `let mut`)

- **`compiler/check/ambient/ambient.qdx` (lines 506–510):** `key_type_of` hardcodes `t_i64()` for all non-ambient `let mut` bindings, which corrupts join-point tuple layouts whenever a `let mut` holds a float or multi-word record across `if`/`match`/`region`.
- **`compiler/check/ambient/ambient.qdx` (lines 519–530, 998):** `env0` seeds only ambients (`rs`), not function parameters, which drops updates to a `mut` parameter whose first write happens inside a branch.

## Design: One unified pipeline

GPR-only is simply the special case of mixed (GPR+YMM) where `param_ymm` is all-false and `ymm_defs` is empty. Unifying the pipeline removes the duplicate branches while keeping zero overhead on GPR-only functions:

1. **Single function emission path (`function.qdx`):** Delete the `if not has_ymm_params and ymm_vars.is_empty()` fork. Always use `mixed_param_stack` + `entered_mixed` (when all `param_ymm` are `false`, `entered_mixed` emits zero YMM moves and identical stack displacements). Run `loop_regions_of` and `mark_code` unconditionally for all functions. Keep `param_homes` active whenever the function has register-only parameters.
2. **Single register allocator path (`allocation.qdx`):** Always use `mixed_param_defs` and `mixed_param_hints`, and always pass `follows` and `wanted` hints to `gpr_regs`. Run the `ymm_defs` linear scan only when `ymm_defs != []` (zero cost for GPR-only functions).
3. **Unified `st_let` and `loops.qdx`:** In `body.qdx`, compute `unread` and `loop_now = self.is_loop_region(...)` once before selecting GPR vs YMM emission. In `loops.qdx`, treat `v_builtin(m_float(_), args)` and pure `m_simd_*` operations as `arith_operands` so float/SIMD accumulators are recognised as `address_free`.
4. **Unified call and tail-call emission (`call.qdx` + `simd.qdx`):** Replace the `emitted_call` / `emitted_mixed_call` split with one byte-addressed argument/stack-handover emitter (`frame_handed_over_bytes(own_stack_bytes, passed_stack_bytes)`), restoring general tail calls for functions with float/YMM parameters and stack arguments.
5. **First-class register class in IR (`ir/tree` + `rotate` + `unbox`):** Record `is_ymm: bool` on IR bindings (or a single shared helper) so `rotate.qdx` propagates actual `carried` YMM flags and supports `has_ymm_sig()`, and `unbox.qdx` propagates field YMM flags instead of `split_false_bools()` (with float/YMM field unboxing enabled in `unbox/fields/`).
6. **Typed `let mut` joins (`ambient.qdx`):** Carry concrete types for local `mut` bindings in `amb_lower_ctx` (replacing the `t_i64()` fallback in `key_type_of`) and seed `env0` with tracked local parameters.
7. **Centralised `machine_op` properties (`compiler/check/checked`):** Replace scattered 60-arm `match m_*` tables with a single set of exhaustive query functions (`returns_ymm()`, `is_address_free()`, `may_trap()`, `allocates()`, `writes_memory()`) so every IR and codegen pass reads one source of truth.

## Guardrails against future drift

1. **No shadow pipelines.** New types or register classes (`f128`, `f32x8`, `[T; N]`, `O1`) must extend the single pipeline rather than adding `if has_X { ... } else { ... }` forks; the older path is always the special case where `X` is empty.
2. **Exhaustive central classification.** Keep per-op and per-type properties in one exhaustive `match` so qdx's no-catch-all rule forces every new `m_*` or `t_*` to declare all of its properties in one place.
3. **Fail loud, never fabricate types.** Replace silent compiler fallbacks like `unwrap_or(t_i64())` with `panic(...)` so missing metadata fails immediately in tests rather than emitting corrupt layout code.
4. **Cross-feature regression matrix (`tasks/cases/`).** Every new scalar/vector/aggregate representation must ship with four tests:
   - `type × region` (constant heap across a tail-recursive loop),
   - `type × deep tail call` (including stack arguments),
   - `type × let mut` (updated across `if`/`match` joins),
   - `type × record field` (unboxing and escaping a `region`).

## Order of work

1. **Unify `function.qdx`, `allocation.qdx`, `body.qdx` (`st_let`), and `loops.qdx`:** Fixes the float-in-region memory leak and deletes the primary GPR-vs-YMM fork. Add a regression test verifying constant heap size for a tail-recursive float loop with a `region`.
2. **Unify `call.qdx` + `simd.qdx`:** Merge `emitted_call` and `emitted_mixed_call` with byte-sized tail-call frame handover; add a deep tail-call test with float/YMM stack arguments.
3. **Fix `ambient.qdx` join typing and `env0` seeding:** Replace `t_i64()` fallbacks with real local types (and `panic` on missing entries) and add tests for `let mut` holding `f64` and multi-word records across `if`/`match`/`region`.
4. **Centralise `machine_op` properties and lift YMM bailouts in `ir/rotate` and `ir/unbox`:** Move `m_*` property queries to `compiler/check/checked`, propagate real YMM flags in `rotate.qdx` and `unbox.qdx`, run the 4-way cross-feature test matrix, and verify float benchmarks (`docs/bench/floats.md`) and `build/qdx2 == build/qdx3`.
