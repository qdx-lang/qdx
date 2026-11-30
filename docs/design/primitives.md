# Back to primitives

Status: decided 27 November 2026, partly built. The docs fixes, the closures that escaped the flow analysis through a `vec`, an ambient or a `let mut` name, the removal of the `heap_size()` guard in union unboxing, the counter slots defined once in `core/sys`, statements that end at their block without `;`, and benchmarks as library code over the `opaque` primitive are built and documented in `docs/content/internals.md`, and the messages and help text the review found are fixed and documented in `docs/content/commands.md` and `docs/content/errors.md`. Landlock was removed on 30 November 2026: a test cannot reach an OS call directly, through a function value, through a closure, or by decoding a function from its hash, since a function that uses `io` cannot be a value, so Landlock guarded only against a test that breaks memory safety to attack its own runner. What remains is below. A review of the work added between 24 and 27 November found places where the compiler learned about one library, where a number was picked by feel, and where docs and tests drifted from the project's rules. Every feature involved works and the suite passes, so this design moves code to where it belongs without changing what programs can do. It comes before `P10e` in `roadmap.md`, because the benchmark changes below decide how later optimizations are measured.

The test for each item is the one in Reasons for the rules in `docs/content/internals.md`. When a feature needs the compiler, find the smallest thing only the compiler can do, make it a general primitive, and write the rest in `core` or `std`. If that smallest thing still names a library, it is not small enough yet.

## Capabilities

The compiler finds the `io` capability by looking for an ambient called `io` in `core/sys` (`find_io_ambient` in `compiler/check/ambient.qdx`) and gates `raw_kernel_call` on it. Builtins declared in `core` with a `using` contract were the first answer, but they needed a rule that only `core` may declare one, and the gate would still sit on a Linux mechanism. `targets.md` settles it instead. The entry binds every `()` ambient, tests get none, the portable functions declare what they need, and the compiler gates nothing, so this design no longer has a step for it.

## Numbers picked by feel

Every chosen number in the source, with its reason or "no reason recorded", is now listed under Chosen numbers in `docs/content/internals.md`. The items below are the ones this review set out to change.

- **`mutant_timeout_ms = 1000`** in `compiler/test/mutants/mutants.qdx`. A mutant that loops forever has to be stopped, but a fixed second is too long for most tests and too short for a slow one. The bound will be the unmutated test's own instruction count times a factor that is stated and justified, checked with the counting the compiler already has, so the result is the same on every machine.
- **Two inlining passes** in `compiler/ir/inline.qdx` (`inline_once().inline_once()`, from `P10b`). A second pass was added because one pass left calls that only became inlinable after it, and nothing shows that two is always enough, so the count is a number picked by feel. Repeating until a pass inlines nothing does not end, since a pass keeps the functions it inlines and two functions that call each other are inlined again every time. Bounding the passes and the size of a copied body was measured on 30 November 2026 and dropped, because every bound was slower than two passes, so two stays until the `P10` work makes a call cheap enough that copying large bodies stops paying.
- **`bench_compare_rounds = 30`, `default_warmup_runs = 3`, `default_timed_samples = 15` and `min_timed_ns`** in `compiler/bench/bench.qdx` and `std/bench`. Each needs a stated reason or a derivation, such as stopping when the confidence interval is narrow enough, and otherwise becomes a required option. `bench_outside_share = 40` follows from the 95% interval and stays, with that reason written next to its use in `docs/content/commands.md`.

## Tests that pin no rule

The commits that brought pure coverage to 100% added tests such as `ast_helpers_build_and_query_declarations` and `lowered_and_ir_passes_optimize_program`. They run code so that it counts as covered, but their names state no rule and many cannot name the mutation that would make them fail. Each test added on 24 to 26 November is either renamed to the rule it pins or deleted. `--mutants` shows which ones guard something, since a test that kills no mutant pins nothing. Coverage then stops being a target and becomes a way to find code no rule explains, which is either missing a test or should be deleted.

Done on 30 November 2026 for the 58 such tests still in the tree. 44 already named their rule. Six checked only that a pass produced something, or that an accessor returned its field, and were deleted: `check_resolved_program_checks_records_unions_traits_and_closures`, `lowered_and_ir_passes_optimize_program`, `with_names_resolved_resolves_decls_and_closures`, `resolved_traits_and_funcs_substitute_constants` (which never checked a substitution), `program_hashes_and_shapes_return_stored_metadata` and `capture_helpers_extract_values_and_types`. Three were renamed to the rule they pin. Five each check several real rules and remain to be split, one test per rule: `ast_helpers_build_and_query_declarations`, `command_parsed_handles_single_multi_options_and_errors`, `help_text_formats_single_and_multi_command_clis`, `shapes_inspect_records_unions_views_and_fields` and `loose_words_checks_scalar_record_eligibility`.

## Open questions

- A block statement whose value is `()` can still be written with `;` after its brace, so `if a { b(); };` and `if a { b(); }` are two forms of one thing. Refusing the `;` would follow the one-form rule, and the tree has about 700 lines ending in `};`, many of them `let` statements that keep theirs. The owner decides before anything is refused.

- `qdx test`, `--coverage` and `--mutants` build their programs from `run_tests@std/testing` and exclude `@std/testing` from mutation (`compiler/test/run/run.qdx`, `compiler/test/coverage/coverage.qdx`, `compiler/test/mutants/mutants.qdx`). That is the command layer naming its runner, as `qdx bench` will name its own, rather than the language naming a library. It may be acceptable there, and reflection over declarations (`R2`) could remove it later.
- The statistics in `compiler/bench/bench.qdx` compare runs from separate processes, so they belong to the tool and not to `std/bench`. Whether they stay in the compiler binary or move to `tasks/` is open.

## Order of work

1. The numbers picked by feel.
2. The tests that pin no rule.

## Checked and found sound

The same review probed the rest of the new work, and these held. Updating a `vec` in place never changed an older copy, whether that copy was kept in a record, a tuple, a closure's captures, a list of earlier versions or across a region, or when two updates started from one value. SIMD arithmetic wraps, survives a region inside records and lists, and refuses operators a lane width lacks. The test cache reran a test after a function it calls changed. `std/cli` suggests the closest spelling for a mistyped command or option and exits with status 2. Notes find their `note` type through the same lookup list syntax uses, which predates this work. The closure flow analysis numbers sites the same way in every round and stops when a round adds nothing.
