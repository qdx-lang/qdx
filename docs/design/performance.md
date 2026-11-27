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

Ordered from general-purpose wins (matching and beating `gcc -O2`) to qdx-specific whole-program optimisations enabled by closed-world compilation, zero aliasing, purity (`io@core/sys`), and static uniqueness. None of these preclude a future C ABI: `extern "C"` / `#[repr(C)]` / `using (ffi)` isolates the ABI boundary via thin trampolines while keeping internal calls unconstrained.

### Stage 1 — General-purpose (match & beat `gcc -O2`)

1. **`P10a` — Bounds-check elimination & loop-invariant hoisting (LICM).** Remove `v.at(i)` and `b.byte_at(i)` bounds checks proven by enclosing guards (`if i >= v.len()`), and hoist loop-invariant `len`/data-pointer loads out of self-tail-recursive loops.
   - *Target:* `vec/sum` from `24.0` to `~5–6 insns/op` (4–5× faster).
2. **`P10b` — x86-64 memory-operand ALU & `lea` 3-operand fusion.** Emit `add`/`xor`/`sub reg, [rbp-off]` directly from spilled slots without a temporary load, and fuse `a + b + const` and `base + idx * scale` into single `lea` instructions.
   - *Target:* `sha256_parameters` from `56.2` to `~38 insns/B`, `sha256_records` from `59.4` to `~40 insns/B` (matching/beating scalar `gcc -O2`, `>420 MB/s`).
3. **`P10c` — Intra-function ephemeral union unboxing.** Avoid heap allocation when a union case (`vec_item`, `found`, `ok`) is constructed and matched within the same function.
   - *Target:* `vec/pop` heap `22.9 MB → 0 B`; lower temporary allocation in compiler passes.
4. **`P10d` — Static constant data in ELF `.rodata`.** Emit constant `list`/`vec`/`record` literals (such as `sha256_round_constants()`) directly into `.rodata` instead of rebuilding them on the heap at runtime.
   - *Target:* `sha256_records` heap `5.3 KB → 48 B`.

### Stage 2 — qdx-specific superpowers (beyond C/Rust)

5. **`P12` — Interprocedural register allocation (IPRA, ABI-free internal calls).** Compute exact clobber sets per internal function so callers never spill untouched registers; pass 8–12 arguments and return multi-word values directly in registers across internal calls.
   - *Target:* 15–25% fewer instructions/spills across non-inlined hot calls and self-compilation.
6. **`P13` — Closed-world closure devirtualisation.** Use `compiler/check/flow.qdx`'s closed callee sets to lower 1–2 target `v_call_indirect` sites into direct `v_call` + inlining.
   - *Target:* Zero-overhead `mapped`/`folded`/`sorted_by` matching hand-written loops.
7. **`P14` — Unboxed & automatic SoA `vec[Record]` + pure loop auto-vectorisation.** With no interior pointers and zero aliasing, store `vec[Record]` unboxed inline (and SoA for hot field-subset loops), and auto-vectorise simple pure tail-loops (`vec/sum`, `vec/map`) to AVX2 (`u64x4`/`u32x8`).
   - *Target:* `vec/sum` from `~5` to `~1.5 insns/op` (~15–20 Gops/s, 3–4× faster than scalar C).
8. **`P11` — Lock-free deterministic fork-join (`join(f, g)`).** Run pure divide-and-conquer calls across cores over atomic heap chunks with compile-time data-race freedom (designed in `parallelism.md`).
   - *Target:* `blake3` from `1.8 GB/s` (1 core) to `10–15 GB/s` (multi-core RAM ceiling).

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
