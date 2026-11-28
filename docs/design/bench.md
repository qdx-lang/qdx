# Deterministic Benchmarking Infrastructure (`B1`)

Status: built 27 November 2026 (`ff486f8`..`fd55ff1`). Replaced ad-hoc benchmark wrappers and `/tmp` scripts with a first-class, zero-noise, compiler-backed `qdx bench` family that lives in standalone benchmark files (never mixed into library source files).

## Motivation

Today qdx has three separate benchmarking mechanisms:

1. `tasks -- bench` (`tasks/bench.qdx`), which hard-codes 5 benchmarks (`sha256_*`, `allocation`, `compiler_builds_tasks`) and measures whole-process `--count-instructions` (mixing setup and measured work).
2. `tasks -- compare` (`tasks/compare.qdx`), which runs 30 interleaved A/B pairs with a 95% binomial confidence interval, but only for those same hard-coded benchmarks.
3. One-off scripts in `/tmp` for `blake3`, `vec[T]`, small-input latency, and scaling tables (`docs/bench/*.md`).

At the same time, benchmarking in other languages (e.g. Rust's `black_box`, `Bencher`, `Box<dyn Fn>`, Criterion) forces users to fight the optimiser with manual opaque wrappers and still produces noisy wall-clock numbers on laptops and VMs (where turbo boost, AVX2 downclocking, and hypervisor scheduling easily swing `MiB/s` by 25–40%).

qdx's whole-program compiler already has exact instruction counting (`--count-instructions` + `P1a` instruction classes), deterministic code layout (`--layout-seed`), region profiling (`--profile-regions`), and `heap_size()`. By teaching the compiler a single `measure` expression and a `#[bench]` entry signature on `fn main`, qdx can offer **zero-noise deterministic benchmarking by default** with zero `black_box` boilerplate and zero closure indirection.

## Requirements

1. **Zero boilerplate, zero `black_box`, zero closure indirection.** Users write plain qdx code inside `measure { ... }`. The compiler enforces the optimisation barrier automatically and compiles the measured body as direct straight-line machine code.
2. **Standalone benchmark files.** Benchmarks live in ordinary `.qdx` files anywhere the user places them (`qdx bench path/to/file.qdx` or `qdx bench path/to/dir`). Library modules (`core/`, `std/`, `compiler/`) stay completely clean of benchmark code.
3. **100% deterministic default gate (0.00% noise).** `qdx bench` reports exact `measure`-only instruction counts, `P1a` instruction classes (`push_pop`, `mem`, `branch`, `call`, `div`, `rep`), `inst/byte` or `inst/op`, kept `heap_bytes`, and `region_peak_bytes`. Setup and verification outside `measure` contribute **0 instructions and 0 bytes**.
4. **Correctness enforced on every run.** A benchmark `main` returns `bool` (just like `test`). Returning `false` fails the benchmark immediately so mis-optimised or empty code can never look "fast".
5. **Layout-independent and honest wall-clock comparisons.** `--compare` compares deterministic instruction/heap counts first (failing CI on regression with `--fail-on-regression`), and with `--time` runs 30 interleaved A/B pairs across multiple `--layout-seed` values with a non-parametric 95% confidence interval and a stability warning when CPU frequency drifts.
6. **Zero cost for normal programs.** Outside `qdx bench`, `measure { expr }` lowers to `expr` with zero overhead, and `qdx build` rejects `#[bench]` programs with a clear message pointing to `qdx bench`.

## Language Design

### 1. Entry Signature: `#[bench]` on `fn main`

A benchmark file is an ordinary `.qdx` file (or module directory) whose `fn main` carries a `#[bench]` note (reusing qdx's existing `#[...]` note system):

Fixed-size benchmark:

```qdx
#[bench(ops = 1_000_000)]
fn main() -> bool {
  let total = measure { 1_000_000.made(0) };
  total == 500_000_500_000
}
```

Parameterized scaling benchmark (single workload):

```qdx
#[bench(unit = "bytes", sizes = [64, 1024, 4096, 65536, 1_048_576, 16_777_216])]
fn main(n: i64) -> bool {
  let data = pattern_bytes@std/bench(n);
  let digest = measure { data.blake3@std/crypto/blake3() };
  digest.len() == 32
}
```

Multiple named workloads sharing setup in one file:

```qdx
#[bench(unit = "ops", sizes = [16_000, 64_000, 256_000, 1_000_000])]
fn main(n: i64) -> bool {
  let v = measure "push" { build_vec(0, n, empty_vec()) };
  let u = measure "with_at" { update_vec(0, n, 42, v) };
  let total = measure "pop" { drain_vec(u, 0) };
  total >= 0
}
```

Side-by-side comparison on the exact same input buffer:

```qdx
#[bench(unit = "bytes", sizes = [64, 1024, 65536, 1_048_576])]
fn main(n: i64) -> bool {
  let data = pattern_bytes@std/bench(n);
  let a = measure "blake3" { data.blake3@std/crypto/blake3() };
  let b = measure "sha256" { data.sha256@std/crypto/sha256() };
  a.len() == 32 and b.len() == 32
}
```

**Static rules (checked at compile time with file:line:col):**
- `#[bench]` is valid only on `fn main`.
- A `#[bench]` `main` must have signature `fn main() -> bool` or `fn main(n: i64) -> bool`.
- Allowed note keys:
  - `unit = "bytes"` or `unit = "ops"` (optional; determines `inst/B` + `MiB/s` vs `inst/op` + `ns/op`).
  - `sizes = [c1, c2, ...]` (required when `main` takes `n: i64`; each entry must be a positive constant `i64` expression; refused when `main` takes no parameters).
  - `ops = c` or `bytes = c` (optional scale for fixed-size `fn main() -> bool`).
- Unknown note keys or mistyped values are compile-time errors.
- Running `qdx build` or `qdx run` on a `#[bench]` file refuses with: `this program is a benchmark; run it with 'qdx bench'`.

### 2. The `measure` Expression

Syntax:
```text
measure = "measure" [ bytes ] [ "(" ( "bytes" | "ops" ) ":" expression ")" ] block ;
```

Semantics:
- `measure { body }` evaluates `body` and yields its value (same type as `body`).
- Optional label (`measure "push" { ... }`) names the measurement when a `main` contains multiple `measure` blocks; omitted defaults to the file/program name.
- Optional per-block scale (`measure "compress" (bytes: n) { ... }`) overrides the file-level unit/scale for that block.
- `measure` may not be nested inside another `measure` (compile-time error).

### 3. Ergonomic Sugar Included in `B1`

1. **Underscore digit separators in integer literals (`1_000_000`, `16_000`, `0xFF_FF`):**
   Tiny lexer addition (`compiler/lex/lexer.qdx`, ignored between digits). Makes benchmark sizes and expected constants readable everywhere in qdx.
2. **Automatic repetition for tiny inputs in `--time` mode:**
   In deterministic instruction mode (default), every `measure` runs **once** (already 100% exact). In `--time` mode, if a `measure` block takes `< 10 ms` (e.g. `64 B` BLAKE3 at `1.2 µs`), the generated bench harness automatically wraps repeated calls in a `region` and scales `iters` to hit a stable time window (~50 ms), reporting `ns/iter` and `MiB/s` without the user writing any loop.
3. **Standard deterministic generators in `std/bench`:**
   - `pattern_bytes@std/bench(n: i64) -> bytes`
   - `random_i64_vec@std/bench(n: i64, seed: i64) -> vec[i64]`
   - `random_i64_list@std/bench(n: i64, seed: i64) -> list[i64]`
   Eliminates copy-pasted LCG/buffer boilerplate across benchmark files.

## Compiler Design (Zero-Noise `v_measure`)

1. **AST / Check (`compiler/parse/`, `compiler/check/`):**
   - Parse `measure ["label"] [(unit: expr)] { ... }` as `e_measure` → `k_measure`.
   - Validate `#[bench(...)]` note on `fn main`, check `-> bool`, forbid nested `measure`, and check `qdx build` vs `qdx bench` entry mode.
2. **IR (`compiler/ir/`):**
   - Lower `k_measure` to `v_measure(label, unit, scale, body)`.
   - **Automatic optimisation barrier (no `black_box` needed):**
     - `unroll.qdx` and `copies.qdx` treat free variables entering `v_measure` as opaque inputs (never constant-folded from `setup` into `measure`).
     - `unbox.qdx` / dead-code pruning never eliminate `v_measure` or its result.
     - Inside `body`, **all** optimisations (`inline`, `unroll`, `unbox`, `P7`/`P7b`, `unique`, AVX2 SIMD) run at full strength — identical to production code!
3. **Codegen (`compiler/codegen/`):**
   - **Exact counter gating:** In `qdx bench` instruction-counting mode, `count.qdx` emits a counter-enable flag (`qdx_count_active`) initialized to `0`. At `v_measure` entry it resets all counters (`instructions`, `push_pop`, `mem`, `branch`, `call`, `div`, `rep`) and sets `qdx_count_active = 1`; at `v_measure` exit it sets `qdx_count_active = 0` and records the exact counts + `heap_size()` delta + `region` peak.
   - **Result:** Setup and verification code contribute **literally 0 instructions and 0 bytes**, with no dual-binary subtraction hack.
   - In `--time` mode, `v_measure` emits `clock_gettime(CLOCK_MONOTONIC)` + `heap_size()` + `getrusage` (`minor_faults`) directly around `body` (with automatic region-wrapped iteration scaling for sub-millisecond workloads), compiled with **no** instruction-counting instrumentation so wall-clock speed is 100% native.

## CLI: `qdx bench`

```sh
# 1. Default: 100% deterministic (0.00% noise) instructions, P1a classes, heap
qdx bench benches/blake3.qdx
qdx bench benches/                     # runs all benchmark files in directory
qdx bench benches/vec.qdx push         # filter by measure label
qdx bench benches/blake3.qdx --size 1048576

# 2. Save & compare deterministic baselines (CI gate & compiler-vs-compiler)
qdx bench benches/ --save base
qdx bench benches/ --compare base
qdx bench benches/ --compare base --fail-on-regression
bootstrap/qdx bench benches/ --save old && build/qdx bench benches/ --compare old

# 3. Honest wall-clock timing (pinned CPU, warmup, median + IQR, drift warning)
qdx bench benches/blake3.qdx --time

# 4. Layout-independent A/B time comparison (30 interleaved pairs × layout seeds)
qdx bench benches/ --compare base --time --layout-seeds 5
```

### Stability & Drift Detection (`--time`)
- Pins to a single logical CPU via `sched_setaffinity` (and warns if running under WSL2/VM where host frequency scaling is outside Linux control).
- Computes median and interquartile range (IQR). If `IQR / median > 5%`, prints a clear `[noisy: CPU frequency drift detected]` marker on that row rather than presenting misleading numbers as solid.
- `--compare --time` always uses interleaved A/B, B/A paired rounds (reusing the exact binomial 95% CI math from `tasks/compare.qdx`) and reports `new/old` ratio + 95% interval + layout-seed spread.

## Baseline Storage Format

Saved baselines (`build/bench/<name>.bench`, or a user-specified path) use a simple, diffable, line-oriented text format:
```text
blake3 64 bytes inst=2840 push_pop=12 mem=210 branch=44 call=2 div=0 rep=0 heap=48
blake3 1048576 bytes inst=6597909 push_pop=8618 mem=586218 branch=542977 call=1930 div=0 rep=296 heap=48
```
Deterministic, human-readable, and easy to parse in pure qdx with zero external dependencies.

## Phased Implementation Plan

1. **Phase 1 — Core syntax & deterministic instruction/heap gate:**
   - Underscore digit separators (`1_000_000`) in `compiler/lex/lexer.qdx`.
   - Constant integer-list note values (`sizes = [64, 1024, ...]`) in `compiler/parse/items.qdx`.
   - `measure ["label"] [(unit: expr)] { ... }` AST, typecheck, IR `v_measure` barrier, and exact counter gating in `compiler/codegen/count.qdx`.
   - `#[bench(...)] fn main([n: i64]) -> bool` validation and harness generation.
   - `qdx bench <path> [filter]` CLI subcommand (`compiler/bench/bench.qdx`) + `std/bench/bench.qdx` generators (`pattern_bytes`, `random_i64_vec`, `random_i64_list`).
   - Output table: `name`, `size`, `instructions`, `inst/unit`, `P1a` classes, `heap`.
2. **Phase 2 — Baselines & regression gate:**
   - `--save <name>`, `--compare <name>`, `--fail-on-regression`, and `--size <n>`.
   - Migrate `tasks/benchmarks/*` + `blake3` + `vec` onto `qdx bench` files so all permanent benchmarks run through one unified deterministic tool.
3. **Phase 3 — Honest `--time` & layout-seed A/B comparison:**
   - Native (uninstrumented) `--time` build with automatic sub-millisecond iteration scaling, CPU pinning, median + IQR, and frequency-drift warning.
   - `--compare <old-compiler-or-baseline> --time --layout-seeds <k>` with 30 interleaved A/B pairs and 95% binomial confidence intervals.
