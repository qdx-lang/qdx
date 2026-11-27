# Performance

Status: active roadmap (revised 27 November 2026). Completed passes are documented in `docs/content/internals.md`, benchmark commands in `docs/content/commands.md`, and current numbers in `docs/bench/`.

## Requirements

1. Clean code is never slower than hand-flattened code. A program written with records costs no more instructions than the same program with the records' fields passed one by one.
2. No optimisation changes what a program does, writes or where it stops, on any machine.
3. Every decision is a function of the program alone. There is no profiling, no learned model and no number picked by feel, so any limit comes from a measured size or from the machine.
4. Everything is built here, as the rest of the compiler is.
5. Every step is measured before and after, and a step that does not pay is dropped.
6. Library code is never slower than the compiler's own code. When library code is slower, the optimiser is what changes.

## Measuring

- **Deterministic gate:** `bootstrap/qdx bench benches/ --save before` before a change and `--compare before --fail-on-regression` after. Instruction counts, `P1a` classes (`push_pop`, `mem`, `branch`, `call`, `div`, `rep`), and `heap` bytes are exact and machine-independent (0.00% noise).
- **Wall-clock gate:** `bootstrap/qdx bench benches/ --time --compare before --layout-seeds 3` runs 30 interleaved A/B pairs pinned to one core with 95% binomial confidence intervals across seeded code layouts (`--layout-seed`).
- **Benchmarks:** Standalone files in `benches/` (`allocation`, `blake3`, `sha256_parameters`, `sha256_records`, `sha256_lists`, `vec`), with current machine-independent and per-machine numbers in `docs/bench/`.

## Built foundation

Already landed and documented in `docs/content/internals.md`:

- **IR & unboxing:** ANF IR, single-call and branch-free inlining, unrolling over fixed values and written shapes, record/union parameter and return unboxing (`P7`, `P7b`), static uniqueness in-place `vec` updates (`V1`), copy elimination, stopping paths last.
- **Heap & regions:** Doubling bump heap, zero-clear regions with 2× scratch evacuation (`P3b`), loop regions, pointer-free register return out of regions (`P7b`).
- **Backend (`x1` = x86-64-v3):** 10-register linear allocator, BMI1/BMI2 bit ops (`rorx`, `andn`, `shlx`/`shrx`/`sarx`), general tail calls, 256-bit AVX2 SIMD (`u8x32`..`i64x4`, `S2`), exact instruction + `P1a` counting (`P1a`), deterministic benchmarking (`B1`).

## Roadmap

**Priority rule:** General-purpose optimisations (**Stage 1**) always take priority as long as concrete general-purpose headroom remains (identified via `qdx bench` and `--symbols` disassembly). Once qdx-specific whole-program superpowers (**Stage 2**: IPRA, closure devirtualisation, automatic SoA/auto-vectorisation, fork-join parallelism) land, apples-to-apples comparisons against reference compilers (`gcc -O2`, Rust) lose their baseline meaning and we would mostly be racing ourselves. Squeeze Stage 1 dry first, then unlock Stage 2.

None of these passes preclude a future C ABI: `extern "C"` / `#[repr(C)]` / `using (ffi)` isolates the ABI boundary via thin trampolines while keeping internal calls unconstrained.

### Stage 1 — General-purpose (match & beat `gcc -O2`)

1. **`P10a` (built, `1d8f300`) — Bounds-check elimination & loop-invariant hoisting (LICM).** `vec/sum` dropped `24.0 → 7.0 insns/op` (`-70.8%`), `1.47 → 5.49 Gops/s` (3.8×).
2. **`P10b` (built, `c8c01f0`) — 2-pass branch-free inlining, 3-operand `lea` fusion, frame `andn`.** `sha256_parameters` dropped `56.2 → 53.7 insns/B` (`-4.5%`, `414.7 MB/s`).
3. **`P10c` (built, `2fb7ec2`) — Intra-function ephemeral union unboxing.** `vec/pop` dropped `60.0 → 36.0 insns/op` (`-40.0%`), `0 B/pop`. *(Note: `unions.qdx` currently skips functions calling `heap_size()` as a coarse observer guard; refine to a per-step allocation barrier if `heap_size()` ever appears in hot code.)*
4. **`P10d` (built, `1163792`) — Static constant data in ELF `.rodata`.** Deduplicated `to_const(data: bytes)` blocks referenced via `c_rip` (`lea` / 32-byte aligned `vmovdqu`) for bytes literals, empty `vec`, SIMD constants, and pointer-free constant `v_make` values (`nil()`, `missing()`, constant records/unions). `blake3/65536` dropped `-3.5%` instructions (`411,812 → 397,344`, `-85.0%` branches `34,054 → 5,118`, `1,973.4 MB/s`; `blake3/16384` `2,177.6 MB/s`).
5. **`P10e` — Register-keeping in-place `vec` ops, SIB store, `len - 1` BCE & local CSE.**
   - Mark `m_vec_truncated_in_place` and `m_vec_with_at_in_place` register-keeping (direct register args, no `push/pop` or caller spills), emit single-instruction SIB stores `mov [base + idx*8 + 16], val`, and isolate `m_vec_pushed_in_place`'s cold growth path so the fast path (`len < cap`) keeps live loop variables in registers.
   - Extend `checks.qdx` BCE to prove `0 <= n - 1 < n` when `n == v.len()` and `n != 0` / `n > 0` (eliminating both bounds checks in `vec/pop`), and add local CSE for repeated pure expressions (e.g. `len - 1`).
   - *Target:* `vec/pop` `36.0 → ~10 insns/op` (~3.5×), `vec/push` `39.2 → ~14 insns/op` (~2.8×).
6. **`P10f` — Tail-loop rotation, memory-operand ALU fusion & in-place induction increment.**
   - Rotate self-tail-recursive loops (`if cond { base } else { body; self(...) }`) so the hot back-edge is a single conditional branch (`jge exit; top: ...; cmp; jl top`, halving loop branches).
   - Fuse unchecked `vec`/`bytes` loads into memory-operand ALU instructions (`add reg, [base + idx*8 + 16]`) and update tail-call induction variables in place (`add $1, reg` instead of `lea 1(reg), tmp; mov tmp, reg`).
   - *Target:* `vec/sum` `7.0 → 4.0 insns/op` (`-43%`, ~8–9 Gops/s scalar), `-50%` loop branches across `vec/*`, `allocation`, and crypto loops.
7. **`P10g` — Record vs flattened-parameter parity (`sha256_records` → `sha256_parameters`).**
   - Inspect disassembly of `sha256_records` (`58.7/B`, `5.3 KB` heap) vs `sha256_parameters` (`53.7/B`, `48 B` heap) and close the remaining 5 insns/B and 5.3 KB heap gap via general-purpose IR/codegen passes (Requirement 1).

### Stage 2 — qdx-specific superpowers (beyond C/Rust)

Start only after Stage 1 general-purpose opportunities are exhausted:

8. **`P12` — Interprocedural register allocation (IPRA, ABI-free internal calls).** Compute exact clobber sets per internal function so callers never spill untouched registers; pass 8–12 arguments and return multi-word values directly in registers across internal calls.
   - *Target:* 15–25% fewer instructions/spills across non-inlined hot calls and self-compilation.
9. **`P13` — Closed-world closure devirtualisation.** Use `compiler/check/flow.qdx`'s closed callee sets to lower 1–2 target `v_call_indirect` sites into direct `v_call` + inlining.
   - *Target:* Zero-overhead `mapped`/`folded`/`sorted_by` matching hand-written loops.
10. **`P14` — Unboxed & automatic SoA `vec[Record]` + pure loop auto-vectorisation.** With no interior pointers and zero aliasing, store `vec[Record]` unboxed inline (and SoA for hot field-subset loops), and auto-vectorise simple pure tail-loops (`vec/sum`, `vec/map`) to AVX2 (`u64x4`/`u32x8`).
    - *Target:* `vec/sum` from `~4` to `~1.5 insns/op` (~15–20 Gops/s, 3–4× faster than scalar C).
11. **`P11` — Lock-free deterministic fork-join (`join(f, g)`).** Run pure divide-and-conquer calls across cores over atomic heap chunks with compile-time data-race freedom (designed in `parallelism.md`).
    - *Target:* `blake3` from `~2.0 GB/s` (1 core) to `10–15 GB/s` (multi-core RAM ceiling).

## Rejected

- **Reference counting** (Perceus, Lean) needs a count in every block and a test at run time, which works against the bump heap and regions.
- **E-graphs** gained about 0.1% in Cranelift, where several forms of each value were kept.
- **Sea of nodes** was abandoned by V8 in favour of a plain control-flow graph, which halved its compile time.
- **Graph colouring and backtracking register allocators** give 10 to 20% more than linear scan for thousands of extra lines.
- **Copy-and-patch, learned inlining and superoptimisation** in the compiler would each need a tool from outside.
- **Inline assembly** ties a program to one target, and the compiler cannot check it.

## Sources

- Instruction counts as the gate: <https://sqlite.org/cpu.html>, <https://www.npopov.com/2020/05/10/Make-LLVM-fast-again.html>
- Layout bias: Mytkowicz et al., ASPLOS 2009; Curtsinger and Berger, ASPLOS 2013 <https://people.cs.umass.edu/~emery/pubs/stabilizer-asplos13.pdf>
- Rigorous timing: Kalibera and Jones <https://ar5iv.labs.arxiv.org/html/2007.10899>
- Constructed product results: Baker-Finch, Glynn and Peyton Jones, JFP 2004
- Flattening arguments and results: Elsman 2025 <https://elsman.com/pdf/ml25-deep-flattening.pdf>
- Reuse without counts: Mazur et al. 2001 <https://ar5iv.labs.arxiv.org/html/cs/0110037>
- Deterministic parallelism: Westrick et al., POPL 2020; Blelloch et al., PPoPP 2012 <https://jshun.csail.mit.edu/determ.pdf>
- E-graph results in Cranelift: <https://www.cfallin.org/blog/2026/04/09/aegraph>; sea of nodes: <https://v8.dev/blog/leaving-the-sea-of-nodes>
