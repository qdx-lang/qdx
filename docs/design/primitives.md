# Back to primitives

Status: decided 27 November 2026, not yet built. A review of the work added between 24 and 27 November found places where the compiler learned about one library, where a number was picked by feel, and where docs and tests drifted from the project's rules. Every feature involved works and the suite passes, so this design moves code to where it belongs without changing what programs can do. It comes before `P10e` in `roadmap.md`, because the benchmark changes below decide how later optimizations are measured.

The test for each item is the one in Reasons for the rules in `docs/content/internals.md`. When a feature needs the compiler, find the smallest thing only the compiler can do, make it a general primitive, and write the rest in `core` or `std`. If that smallest thing still names a library, it is not small enough yet.

## Closures that escape the flow analysis

A closure that captures a value without a trait is refused where it is written if it can reach a use of that trait, as `docs/content/language.md` promises under function values. Which closures can reach a use is worked out by `compiler/check/flow.qdx`, built on 24 November. `vec` came on 25 November and `let mut` and ambients on 26 November, and the analysis was never taught about them, so a closure that passes through any of the three is lost. Each of these compiles and runs, where the direct form is refused.

```qdx
component position { x: i64, y: i64 }
world arena keeps 8 { position }

fn main() -> i64 {
  let w = arena_new();
  let f: fn(i64) -> i64 = |x| if w == w { x } else { 0 };
  let g: fn(i64) -> i64 = |x| x + 1;
  let v = empty_vec().pushed(f);
  if v.at(0) < g { 1 } else { 2 }
}
```

The same happens with `with chosen = f { ... }` where a called function compares the ambient `chosen`, and with `let mut h = g; h = f;` before `h < g`. The comparison then gives an answer instead of the refusal, so a program depends on an order the language says does not exist.

The cause is the default. In `flow_expr`, any expression the analysis does not model gives the empty value, meaning it holds no function, which is unsafe whenever the real value can hold one. Every `vec` builtin, `k_ambient` and `k_set` take that path. The fix has two parts.

- **A safe default.** An expression the analysis does not model gives every closure of the function type when its type can hold that function type, and the empty value only when it cannot. A construct added later is then too strict until it is modelled, never unsound.
- **Modelling the three.** A `vec` is a site with one slot for all its items, written by `pushed` and `with_at` and read by `at` and the other readers. A mutable local and an ambient each keep one value that joins every assignment and every `with` binding, which is coarser than following each assignment but safe and enough for the variants.

Three tests pin the rule, one per path, each claiming the closure above is refused. Making the `vec` builtins, `k_ambient` or `k_set` give the empty value again makes the matching test fail. Worlds are not a path, since a component holds only `i64`, `bool` and `entity`.

## Builtins declared in core

The compiler finds the `io` capability by looking for an ambient called `io` in `core/sys` (`find_io_ambient` in `compiler/check/ambient.qdx`), and then gates `raw_kernel_call` on it. The gate is right, but the compiler should not know where the capability lives.

Builtins will be declared in `core` source with a signature and no body, as in `pub builtin fn raw_kernel_call(number: i64, a: i64, b: i64, c: i64, d: i64, e: i64, f: i64) -> i64 using (io)` in `core/sys`. The compiler keeps the machine operation behind each name, and the declaration in `core` gives it its type, its visibility and its `using` contract, which are checked like any function's. A builtin declared nowhere cannot be called, so the table in `compiler/builtins/builtins.qdx` shrinks to machine operations as entries move into `core`, one at a time.

## Capabilities bound at the entry

`main` gets `io` today because the compiler provides that one ambient there. The general rule is that the program's entry binds every ambient whose type is `()`. Such an ambient carries no value, so it can only mean permission, which makes it a capability without any new syntax or note. `main` holds every capability and passes them down through inference and `using`, as it does `io` now.

Tests are not entries, so they get no capabilities, and a test that reaches an OS call fails with the ordinary error that the ambient is not bound by any `with`. That replaces the name check on `raw_kernel_call` in `compiler/check/tests.qdx` (`forbidden_test_reason`). Command-line arguments become a second capability declared beside `io` in `core/sys`, which replaces the check on `raw_args` in the same place, so tests need no rule of their own.

## Benchmarks as library code

`measure` is a keyword, `#[bench]` is parsed by the compiler, and `compiler/check/bench.qdx` (400 lines) types both, calls `bench_begin_counted` and `bench_end_counted` from `std/bench` by name, and loads `std/bench` into every bench program from `compiler/workspace/workspace.qdx`. Of all that, only the barriers need the compiler. A barrier on each value the body reads stops the optimizer computing the result at compile time, and a barrier on the result stops it deleting the body.

Those barriers become one primitive, `opaque[T](x: T) -> T`, declared in `core` like any builtin. It returns its value unchanged, and the optimizer may assume nothing about what comes out, which is what `m_bench_barrier` already does. `measure` becomes a function in `std/bench` that takes the body as a closure.

```qdx
pub fn measure[T](label: bytes, f: fn() -> T) -> T using (io@core/sys) {
  let body = opaque(f);
  let before = bench_begin_counted();
  let result = opaque(body());
  bench_end_counted(before, label, "", 0);
  result
}
```

Passing the closure through `opaque` hides which closure it is, so its captured values, which are exactly the values the body reads, cannot be folded as constants. The body itself is still compiled and optimized normally inside the closure. A bench file becomes an ordinary program whose `main` hands its cases and sizes to a runner in `std/bench`, and `qdx bench` builds and runs it with counting, as it does now.

The call through `opaque(f)` costs the same few instructions on every `measure`. `std/bench` already measures an empty start and stop and subtracts it, and it will measure an empty closure call the same way. Before the old form is deleted, every benchmark's counts must match its saved baseline once that fixed cost is subtracted. A larger difference means the barriers do a different job, and the cause has to be found first.

This deletes `e_measure` and its cases across the compiler, the `#[bench]` parsing, `compiler/check/bench.qdx` and the extra module in the loader. `opaque` is also usable by any program or test, where `measure` was usable only in bench programs.

## Counter slots defined once

The slots that `--count-instructions` writes are laid out in `compiler/codegen/count.qdx` (`count_slot = -(5 * word)` and the six after it), and `std/bench` reads the same slots through its own copies of the offsets (`bench_count_offset = 40` up to `bench_rep_offset = 88`). Moving the slots in one place leaves the other reading the wrong words with no error. The offsets will be constants in `core/sys`, which the compiler already reads for `word_size` and `page_size`, and both sides will use them.

## Union unboxing and `heap_size()`

`compiler/ir/unions.qdx` skips any function that calls `heap_size()` (`value_uses_heap_size`), so a program that measures its heap gets slower code than the same program without the measurement. `heap_size()` reports what the program allocates, and an optimization may change that, as removing records that were never needed already did on 20 November. The guard goes, and so does its mention in Generated code in `docs/content/internals.md`. A test or baseline that pins an exact heap figure is updated to the new figure.

## Numbers picked by feel

- **`mutant_timeout_ms = 1000`** in `compiler/mutants.qdx`. A mutant that loops forever has to be stopped, but a fixed second is too long for most tests and too short for a slow one. The bound will be the unmutated test's own instruction count times a factor that is stated and justified, checked with the counting the compiler already has, so the result is the same on every machine.
- **Two inlining passes** in `compiler/ir/inline.qdx` (`inline_once().inline_once()`, from `P10b`). A second pass was added because one pass left calls that only became inlinable after it, and nothing shows that two is always enough, so the count is a number picked by feel. Every pass removes each function it inlines, so repeating until a pass inlines nothing always ends, and the result no longer depends on how deep a chain is. The extra compile time is measured on `compiler_builds_tasks` before it lands.
- **`bench_compare_rounds = 30`, `default_warmup_runs = 3`, `default_timed_samples = 15` and `min_timed_ns`** in `compiler/bench.qdx` and `std/bench`. Each needs a stated reason or a derivation, such as stopping when the confidence interval is narrow enough, and otherwise becomes a required option. `bench_outside_share = 40` follows from the 95% interval and stays, with that reason written next to its use in `docs/content/commands.md`.

## Tests that pin no rule

The commits that brought pure coverage to 100% added tests such as `ast_helpers_build_and_query_declarations` and `lowered_and_ir_passes_optimize_program`. They run code so that it counts as covered, but their names state no rule and many cannot name the mutation that would make them fail. Each test added on 24 to 26 November is either renamed to the rule it pins or deleted. `--mutants` shows which ones guard something, since a test that kills no mutant pins nothing. Coverage then stops being a target and becomes a way to find code no rule explains, which is either missing a test or should be deleted.

## Messages and help text

- **`qdx bench` options hide their defaults.** `--layout-seeds` and `--pin-cpu` are `maybe[i64]` with the default written by hand in the help text ("(default: 1)"), so `std/cli` cannot show it as `[default: ...]` the way it does for `-o`, and the text can drift from the code. They become fields with real defaults. `--pin-cpu` defaulting to CPU 0 is also a number picked by feel, since on a machine with P-cores and E-cores the first CPU says nothing about which kind it is, so it becomes required with `--time`.
- **`<save>` and `<compare>`** are the field names shown as placeholders, where `<name>` says what to type.
- **`--help` appears under `qdx clean`** in `qdx --help`, as if it were an option of that command only. It belongs on its own line after the commands.
- **A short SIMD load stops with "simd_le_at: offset is outside the bytes"** (`compiler/codegen/simd.qdx`), naming an internal operation the program never wrote. The message names the function that was called, as in `u8x32_le_at`.

## Landlock and the static check

Tests were confined to their directory with Landlock on 24 November, and on 26 November the compiler began refusing any test that reaches an OS call. Since then a test body cannot touch the filesystem at all, so Landlock only confines the runner in `std/testing`, which is trusted library code. Each test process still pays for `prctl`, the ruleset, an `open` and three Landlock calls. That cost is measured per test, and unless Landlock is shown to guard something the static check misses, it goes, which also removes the Landlock constants from `core/sys`. After the capabilities step the static check is the ordinary "not bound" error, so the argument is the same.

## Block statements without `;`

An `if` used as a statement needs a trailing `;` before the next `let`, and leaving it out gives "expected '}' but found keyword 'let'". Agents coming from Rust leave it out every time. A statement that ends in a block (`if`, `match`, `with`, `region` or a plain block) and has the value `()` will end without `;`, and that is its only form. A block statement whose value is not `()` gets an error saying the value is unused.

## Docs

- `tuples.md` is built. What it decided goes into `docs/content/language.md` and `internals.md` where it is missing, and the file is deleted. `bench.md` follows once the benchmark step is built, since that step changes what it describes.
- The status entries from 24 to 27 November are rewritten in the style of the earlier entries. Each says in plain sentences what a user can now do, with one headline figure, and leaves out internal function names, bold figures and lists hung off colons.
- The em-dashes in the design docs (34 across six files) are rewritten as ordinary sentences.

## Open questions

- `qdx test`, `--coverage` and `--mutants` build their programs from `run_tests@std/testing` and exclude `@std/testing` from mutation (`compiler/testing.qdx`, `compiler/coverage.qdx`, `compiler/mutants.qdx`). That is the command layer naming its runner, as `qdx bench` will name its own, rather than the language naming a library. It may be acceptable there, and reflection over declarations (`R2`) could remove it later.
- The statistics in `compiler/bench.qdx` (886 lines) compare runs from separate processes, so they belong to the tool and not to `std/bench`. Whether they stay in the compiler binary or move to `tasks/` is open.

## Order of work

1. Docs, including deleting `tuples.md`, the status rewrite and the em-dashes.
2. Closures that escape the flow analysis, first among the code steps because programs that the language refuses are compiled today.
3. The `heap_size()` guard.
4. Counter slots defined once.
5. Block statements without `;`.
6. Builtins declared in `core`, then capabilities bound at the entry.
7. `opaque` and benchmarks as library code, then deleting `bench.md`.
8. The numbers picked by feel, and the messages and help text.
9. Measuring Landlock against the static check, and removing it if it guards nothing.
10. The tests that pin no rule.

## Checked and found sound

The same review probed the rest of the new work, and these held. Updating a `vec` in place never changed an older copy, whether that copy was kept in a record, a tuple, a closure's captures, a list of earlier versions or across a region, or when two updates started from one value. SIMD arithmetic wraps, survives a region inside records and lists, and refuses operators a lane width lacks. The test cache reran a test after a function it calls changed. `std/cli` suggests the closest spelling for a mistyped command or option and exits with status 2. Notes find their `note` type through the same lookup list syntax uses, which predates this work. Apart from the three paths above, the closure flow analysis is sound in what it models. It follows calls, indirect calls, captures, record and union fields, `match` bindings and `?`, it numbers sites the same way in every round, and it stops when a round adds nothing.
