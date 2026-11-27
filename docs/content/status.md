---
title: Status
weight: 11
---

What exists, what does not, and what has changed. These pages describe the `main` branch as of 27 November 2026. The language has no version numbers yet.

If something is not listed under "Works today", assume it does not exist, even if another language has it.

## Works today

**The language**

- Functions, `let`, `let mut` (local SSA-lowered mutable bindings), blocks, `if` (with optional `else` defaulting to `()`), and calls in last position, to the function itself or any other, that run in constant stack.
- Compiler-threaded ambient values (`[pub] ambient name: T`, `[pub] ambient mut name: T`), `with` / `with mut` scoping and shadowing, automatic whole-program inference for private functions, explicit `using (...)` contracts on `pub fn` and `trait` methods, and `io@core/sys` capability gating on OS calls (`raw_kernel_call`), implicitly provided in `main` and erased to zero runtime instructions.
- Calls with `self`, where a function whose first parameter is `self` is called with a dot, so a chain of calls reads in the order it runs.
- Traits, which name functions a type can have, with an `impl` for each type and constraints such as `T: shown + equatable` on a generic function, all resolved when the program is compiled.
- Derived functions, written once in a trait with `fold` and `build` over a type's fields, compile-time notes (`#[key = value, flag]`) read via `field.notes`, `type_notes[T]()`, `case_notes_at[T](i)` and `value.case_notes()`, and compile-time refusals (`refuse(message)`), which every record and union without its own `impl` then has.
- The types `bool`, `bytes`, `never` and `entity`, integers of every common width (`u8` to `u64` and `i8` to `i64`), and the full 8-type 256-bit AVX2 integer SIMD family (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4`), with wrapping arithmetic, conversions written `u32(x)`, and number literals typed by how they are used.
- Closed traits, such as `integer`, whose functions are checked once for every listed type.
- Records, record updates (`value with { field: expr }`), arbitrary-arity tuples (`()`, `(T,)`, `(A, B, ...)`, `t.0`, `let (a, b) = ...`), unions, and `match` with or-patterns (`a() | b() => ...`) that must cover every case.
- Results (`result[T, E]`, `unit`), `?` with automatic single-case error-union wrapping, and `main` returning `result[i64, E]`.
- `==` and `<` on records, unions and lists, and `==` on world versions, by their contents.
- `test` declarations after a function, checked on every compile, and `qdx test`, which runs each test in its own process and directory, with reports that show the values a failing claim compared.
- Opaque types, which hide their cases and fields from other directories and are compared through a function they name.
- Type parameters on records, unions and functions, with type arguments worked out at each use.
- Lists of any type, with literals and `++`, and dynamic contiguous arrays `vec[T]` with $O(1)$ indexing, `pushed`, `with_at`, `truncated`, `pop` (`vec_pop[T]`) and `++`.
- Function values, `fn(A) -> B`, and closures (`|a, b| ...`) that capture values, known by the BLAKE3 hash of their code, so equal code and captures are an equal value, and compared, ordered, hashed, shown, encoded, decoded and reported like any other value.
- Bit operators on every integer type, rotations, and hexadecimal literals.
- Components and worlds, declared in the language.
- Modules, where each directory is a module whose names stay private unless marked `pub`, and another directory's name is written with its address, as in `step@engine/physics`. There are no imports, and no two directories may depend on each other.
- Errors reported with file, line and column, reporting multiple independent type and signature errors together.
- A defined runtime error for division by zero.
- Regions, which give back the memory a block used and keep only its value.

**The toolchain**

- A compiler written in qdx that compiles itself and produces Linux x86-64 executables directly.
- Compile-and-run from memory, with arguments.
- A profile of every region's memory use, with `--profile-regions`.
- An exact count of the instructions a program runs, with `--count-instructions`.
- Deterministic benchmarking (`qdx bench`) with `#[bench]`, `measure`, exact instruction/`P1a`/heap baselines (`--save`, `--compare`, `--fail-on-regression`), and pinned wall-clock timing (`--time`, `--layout-seeds`, `--pin-cpu`).
- A build program in qdx that rebuilds the compiler, checks it reproduces itself, and runs the tests and every example in these pages.

**The standard library**

- Bytes, with slicing, joining, comparing and searching, decimal parsing into any integer type (`parse` returning `result[T, parse_error]`), hexadecimal text, and bytes literals.
- SHA-256 and BLAKE3.
- Showing, hashing, encoding and test-reporting any value whose types allow it, through the traits `shown`, `hashed`, `encoded`, `decoded` (returning `result[..., decode_error]`) and `reported`, plus the `std/testing` runner.
- Lists of any [equatable]({{< relref "language#type-parameters" >}}) or [ordered]({{< relref "language#type-parameters" >}}) type (`reversed`, `sorted`, `sorted_by`, `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `contains`), and joining or splitting lists of bytes (`joined`, `lines`).
- Optional values (`maybe[T]` with `mapped`, `unwrap`, `unwrap_or`, `ok_or`), results (`result[T, E]` with `mapped`, `mapped_err`, `unwrap`, `unwrap_or`, `is_ok`, `is_err`), and balanced ordered maps (`map[K, V]`).
- Declarative command-line parsing (`std/cli`), deriving argument parsing, `--help`, three-line errors with exit status 2, and compile-time declaration checks from annotated unions and records.
- Files, directories, standard input (`read_stdin`, `read_stdin_line`), command-line arguments, and running other programs, returning `io_error`.

**The engine**

- Fixed-point arithmetic.
- Worlds of entities and components, with handles that detect stale references.
- Versions of a world that never change, share memory, and can be gone back to.
- A step that applies a list of changes in order and counts the ones it skipped.

## Not there yet

These are intended, and nothing below works today.

**The language**

- Freeing memory outside regions. A value kept from before a region is never freed, except the state a function calling itself last keeps through a region each round, which replaces the last round's.
- Loops are not planned. Repetition stays a function that calls itself.

**The toolchain**

- Pinned libraries in `build/libs/` with `qdx.lock`.
- Commands that let the tool itself describe the language, such as its grammar, its built-ins, and why a given program was rejected.
- A debugger.
- Any target other than Linux on x86-64. Of those, qdx supports only what it calls x1, an x86-64-v3 processor with Linux 5.14 or later, and a program on an older machine stops with a message where it first falls short.

**The standard library**

- Text handling beyond bytes, since there is no notion of characters or encodings.

**The engine**

- The game language, a declarative layer for writing a game's rules that produces the changes a step applies. Today the caller writes that part in qdx.
- Going through the entities that have a given component.
- The reason each skipped change was skipped. A step gives only a count.
- Text values in components.
- Seeded random numbers.
- A loop paced against a real clock.
- Drawing, input and sound.
- Saving and loading a world.
- A hash of a world, to compare versions made on different machines. `==` compares versions within one program.

## Undecided

- **Operators in traits.** A trait gives a type its functions, and `T: equatable` and `T: ordered` let a generic function compare its `T` values. Whether a type parameter can ask for `+` or other operators is open.
- **A distinct type for fixed-point numbers.** Today they are plain `i64`, so the compiler cannot catch one used as the other.
- **How many fraction bits fixed-point numbers have.** It is 16 today.
- **Freeing a world's storage.** Today it lives until the program ends, which suits a few long-lived worlds but not one made per replay.

## Known problems

- A closure that captures a value without a trait is not refused when it reaches a use of that trait through a `vec`, a `let mut` assignment or an ambient. The use then gives an answer the language says does not exist, such as an order between two closures that capture worlds.
- A `raw_` function given a wrong address crashes or corrupts the program.
- Joining many small pieces of text one at a time with `++` takes time that grows with the square of the size.
- `fixed_mul` wraps around, without warning, when its second value is larger than about two billion.
- Recovering a lost `bootstrap/qdx` through the `ocaml-seed` tag has never been tried.
- Leaving a region that keeps a value takes scratch memory of twice what the region used, which stays reserved on the heap afterwards.
- An address held as an `i64` is not moved when a region ends. If it points into the region, it is wrong afterwards.

## Changes

Newest first. A change that can break an existing program is marked.

**27 November 2026**

- Added `P10d` (static constant data in `.rodata` via deduplicated `to_const(data: bytes)` + `c_rip` `lea`/32-byte-aligned `vmovdqu` for bytes literals, empty `vec`, SIMD constants, and pointer-free constant `v_make` values): `blake3/65536` dropped **-3.5% instructions** (`411,812 → 397,344`) and **-85.0% branches** (`34,054 → 5,118`, **`1,973.4 MB/s`**; `blake3/16384` **`2,177.6 MB/s`**), with zero regressions.
- Added `P10c` (intra-function ephemeral union unboxing in `compiler/ir/unions.qdx`, fusing direct `v_make` and branch-produced `v_if`/`v_block` unions with their matching `v_switch`): `vec/pop/10000` dropped **-40.0% instructions** (`60.0 → 36.0 insns/op`), **-52.6% memory ops**, **-75.0% heap** (`312.5 KB → 78.1 KB`, `0 B` per pop, **254 Mops/s**), with zero regressions.
- Added `P10b` (2-pass branch-free inlining in `compiler/ir/inline.qdx`, 3-operand `lea disp32(base, index, 1)` fusion in `compiler/codegen/direct.qdx` + `emit.qdx`, and frame-source `andn`): `sha256_parameters/65536` dropped **-4.5% instructions** (`56.2 → 53.7 insns/B`, **-167K instructions**, calls `18,700 → 2,316`) and reached **`414.7 MB/s`** (`158.0 µs`, up from `385.0 MB/s`); `sha256_records` (`-1.1%`), `sha256_lists` (`-0.6%`), and `blake3` (`-0.4%` to `-1.3%`) all improved with zero regressions.
- Added `P10a` (bounds-check elimination + loop-invariant `len` hoisting in `compiler/ir/checks.qdx`, register-keeping `m_vec_at`, and direct x86-64 SIB loads for `m_vec_at_unchecked` / `m_byte_at_unchecked`): `vec/sum/10000` dropped **-70.8% instructions** (`24.0 → 7.0 insns/op`), **-90.9% memory ops** (`11.0 → 1.0 mem/op`), and sped up **3.8×** (`6.8 µs / 1.47 Gops/s → 1.8 µs / 5.49 Gops/s`, `0 B` heap).
- Added `B1` deterministic benchmarking (`qdx bench`): underscore digit separators (`1_000_000`, `0xFF_FF`), `#[bench]` / `#[bench(sizes = [...])]` entry signature (`fn main([n: i64]) -> bool`), `measure ["label"] [(bytes: expr | ops: expr)] { ... }` with compiler optimisation barrier (`m_bench_barrier`), calibrated zero-noise instruction/`P1a`/heap counting via `std/bench`, `--save`/`--compare`/`--fail-on-regression`, and `--time`/`--layout-seeds`/`--pin-cpu` with 30-pair interleaved A/B 95% CI. Migrated all benchmarks (`allocation`, `blake3`, `sha256_lists`, `sha256_parameters`, `sha256_records`, `vec`) to `benches/` and removed the legacy `tasks -- bench` and `tasks -- compare` infrastructure from `tasks/`.
- Added per-function `region` in `checked_func` (`compiler/check/items.qdx`) and selective test expansion (`wanted_test` in `compiler/check/tests.qdx`, `compiler/testing.qdx`, `compiler/mutants.qdx`): full cold `qdx test` dropped another 12%–32% with 13%–43% less RAM (`compiler/ast` `0.91 s / 717 MiB`, `compiler/checked` `0.59 s / 503 MiB`, `compiler/ir` `1.73 s / 1.37 GiB`), single-test cold runs dropped **12×–15×** (`compiler/ast` single test **`73 ms / 57 MiB`**, `compiler/ir` single test **`195 ms / 190 MiB`**), and `--mutants` dropped **2.2×–44×** (`std/io io_error_of` `316 ms`, `compiler/ir renamed_atom` `227 ms`).
- Fixed three compiler memory/time blowups affecting cold `qdx test`, `--mutants`, and self-compilation: restored `map[i64, var_info]` for persistent `solver.vars` in `compiler/check/unify.qdx` (avoiding $O(N^2)$ non-unique `vec` copies), collapsed $O(C^2)$ two-value `fold` arms in `compiler/check/derive.qdx` (`paired_arms`) into a single or-pattern arm per case (e.g. `75 × 75 → 75 × 2` for `machine_op`), and guarded `collect_after_reads` + added per-round `region` and `has_vec_update_term` skipping in `compiler/ir/unique.qdx`. Cold `qdx test` dropped up to **8.7×** (`compiler/checked` `7.45 s / 7.55 GiB → 0.85 s / 0.77 GiB`, `compiler/ir` `12.77 s / 8.07 GiB → 2.01 s / 2.10 GiB`, `compiler/ast` `7.34 s / 6.89 GiB → 1.31 s / 1.26 GiB`), `build compiler` dropped `9.94 s / 5.55 GiB → 3.82 s / 1.72 GiB`, and `compiler_builds_tasks` dropped **5.6%** (`514.9M → 486.1M` instructions). Updated `docs/bench/` (`blake3`, `sha256`, `vec`).

**26 November 2026**

- Added `C1` Phase 3 (`io@core/sys` capability gating): declared `pub ambient io: ()` in `core/sys`, gated `raw_kernel_call` on `io@core/sys`, implicitly provided `io@core/sys` in `main`, erased `()`-typed ambients to zero runtime instructions/registers during lowering, annotated `using (io@core/sys)` on IO `pub fn`s across `core/`, `std/`, and `compiler/`, and refactored `compiler/ir/fields.qdx` onto `ambient mut fields_next: i64` (removing 5 `got_*` records).
- Added `C1` Phase 2 (`let mut`, `ambient mut`, `with mut`, `name = expr`): unified zero-cost SSA state-threading across `if`, `match`, `region`, short-circuit `and`/`or`, and recursive calls via `L2` tuple returns and `P7`/`P7b` register unboxing.
- Added read-only compiler-threaded ambient values (`C1` Phase 1): module-level `[pub] ambient name: Type`, `with name = expr { ... }` scoping/shadowing, whole-program transitive inference for private functions, explicit `using (...)` contracts on `pub fn` and `trait` methods, and closure capture for higher-order calls (`xs.mapped(|x| ...)`).
- Added first-class arbitrary-arity tuples (`L2`): `()`, `(T,)`, `(A, B, ...)`, `.0`/`.1` indexing, nested `let` destructuring, `else`-less `if` and trailing-semicolon `()` blocks, zero-cost register return out of `region`, and automatic derived traits (`equatable`, `ordered`, `shown`, `hashed`, `encoded`, `decoded`, `reported`).
- Finished `P7b` branched-arm register joining (`v_if`/`v_switch`/`v_block` returning loose scalar records in registers without boxing or `@evacuate`), added `read_stdin` and `read_stdin_line` to `std/io` (with `fd_stdin` in `core/sys`), and added multi-error reporting for independent type and signature errors in `compiler/check` (`L1`).
- Modernized and optimized `core/`, `std/`, `tasks/` and `compiler/`: added empty-separator fast path to `joined`, switched `list.show`, `list.encode`, `vec.encode`, `hex_of`, `quoted` and ELF symbol table emission to linear/pairwise construction, made `list.decode` tail-recursive, added `u8x32` SIMD fast paths to `bytes.same_from`, `report.text_difference` and `lexer.unescaped`, switched `decoded_integer` to single-load readers, returned `cv4` in registers out of `region` in `blake3.compress_short_block` (`P7b`), dropped redundant per-block `region` in `std/crypto/sha256`, indexed `unroll.possible_params` and `demand` with maps, moved `unify` solver variables, `cli.edit_distance` and `tasks/compare` onto `vec[T]`, and cleaned up `?`, `with`, closures and or-patterns.

**25 November 2026**

- Pointer-free flat records returned from flat `region` bodies now return directly in registers with zero evacuation (`P7b`).
- Switched `list.sorted` from insertion sort to $O(n \log n)$ stable merge sort.

- Added the full 8-type 256-bit integer SIMD vector family (`u8x32`, `i8x32`, `u16x16`, `i16x16`, `u32x8`, `i32x8`, `u64x4`, `i64x4` via `t_simd(elem: int_kind)`), AVX2 VEX encoder (`compiler/codegen/vex.qdx`), 29 AVX2 machine operations (`compiler/codegen/simd.qdx`), `ymm1..ymm14` linear-scan register allocation (`ymm0` accumulator, `ymm15` scratch, 32-byte frame spills), `ymm0..ymm7` calling convention, inline 32-byte `ymm` fields in `record`s, `union`s (`maybe`, `result` + `?`, `list`), `vec[V]` (stride 32 B + in-place uniqueness + `region` evacuation), `core/simd.qdx` (closed trait `simd` with `equatable`, `shown`, `hashed`, `reported`, plus `u32x8_from`..`i64x4_from`), `u8x32` fast paths in `core/bytes.qdx` (`index_of_byte`, `contains`), and 8-way AVX2 chunk compression in `std/crypto/blake3/blake3_avx2.qdx` (`S2`). Single-core BLAKE3 jumped **2.71×** over zero-alloc scalar from `748 MiB/s` to **2,030 MiB/s (2.06 GiB/s peak)** (`6.29 instructions/byte`, **4.02× fewer instructions**, **112 B** constant heap). All 5 existing scalar benchmarks remain at `1.000`.
- Added static uniqueness analysis (`compiler/ir/unique.qdx`) and in-place machine operations (`m_vec_pushed_in_place`, `m_vec_with_at_in_place`, `m_vec_truncated_in_place`) for `vec[T]` (`V1` step 2). Interprocedural fixed-point analysis (with `region` boundary protection, `st_fields` tracking and inlined union-case ownership propagation) lowers unique `pushed`, `with_at` and `truncated` calls to in-place updates with zero runtime reference counting. At `N = 16,000`, `push` sped up **3,906×** (`285 ms → 0.073 ms`, `1.29 GiB → 256 KiB`), `with_at` **14,775×** (`561 ms → 0.038 ms`, `0 B` heap), `pop` **2,551×** (`273 ms → 0.107 ms`), and `sort_vec` **394×** (`775 ms → 1.96 ms`, beating `list.sorted_by` by **2.07×** with **4.60× less heap** at `N = 256,000`); `1,000,000` pushes run in **4.77 ms** (`4.8 ns/op`). Existing benchmarks remain at `1.000`.
- Added dynamic contiguous arrays `vec[T]` (`V1` step 1): `t_vec(elem)` type with inference (`iv_vec`), 7 machine primitives (`empty_vec`, `vec_with_capacity`, `len`, `vec_at`, `vec_with_at`, `vec_pushed`, `vec_truncated`), region evacuation with capacity trimming and pointer-aware scanning in `compiler/codegen/regions.qdx`, and `core/vec.qdx` (`vec_pop[T]`, `pop`, `at`, `with_at`, `pushed`, `truncated`, `get`, `last`, `sliced`, `appended`/`++`, `to_vec`, `to_list`, `reversed`, `mapped`, `filtered`, `folded`, `any`, `all`, `first_where`, `contains`, `sorted`, `sorted_by`, and `equatable`, `ordered`, `hashed`, `shown`, `encoded`, `decoded`, `reported` `impl`s). Every benchmark runs `1.000` of its previous instructions.
- Added centralized multi-word value layout (`size_of`, `align_of`, `reg_class`, `type_layout`, `field_layout`, `block_layout` and aligned byte-offset helpers) in `compiler/checked/layout.qdx` and wired `compiler/codegen/regions.qdx`, `compiler/codegen/emit.qdx`, `compiler/codegen/direct.qdx` and `compiler/ir/trmc.qdx` through it (`S2`/`A1` step 1). Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`).

**24 November 2026**

- Optimised `std/crypto/blake3/blake3.qdx` (`compress_words` for zero-allocation `parent_cv`, moving `compress_block` outside `region` in `compress_short_block` so `cv4` returns in registers across the entire Merkle tree, `hash_full_chunk`, and `>> 10` replacing `/ 1024`). Scalar BLAKE3 jumped **2.75×** from `270 MiB/s` to **715–767 MiB/s** (`1 GiB` in `1.37 s`, `25.26 inst/byte`, `0 div`, `296 rep`), with kept heap at `1 GiB` dropping from `64 MiB` to **112 B** constant.
- Added instruction-class counts (`push_pop`, `mem`, `branch`, `call`, `div`, `rep`) to `--count-instructions` in `compiler/codegen/count.qdx` and seeded deterministic code layout (`--layout-seed <N>`) to `qdx build` and `qdx run` (`P1a`). Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`).
- Added Trivial Compiler Equivalence (TCE, comparing post-optimisation x86-64 machine code hashes via BLAKE3) and condition-proven non-zero boundary filtering to `qdx test --mutants` in `compiler/mutants.qdx`, eliminating equivalent mutants before execution. Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`).
- Added mutation testing (`T2`, `qdx test --mutants <program> <function>`) in `compiler/mutants.qdx`. Mutates operators, comparisons, booleans and branches one at a time on `compiler/checked/` (without re-lexing, re-parsing or re-checking), evaluates the function's tests with early-exit and timeout protection (`run_image_confined_timeout@std/process` / `timed_outcome@std/process`), caches both passing (`build/test/results.bin`) and killed (`build/test/mutants.bin`) test-mutant pairs by BLAKE3 hash, reports only surviving mutants with source positions, and exits 0 iff every mutant is killed. Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`).
- Confined each test process to its empty working directory with Linux Landlock (`run_image_confined@std/process`, with `sys_prctl`, `sys_landlock_*`, `pr_set_no_new_privs`, `landlock_rule_path_beneath`, `landlock_fs_v1` and `open_path` in `core/sys`), so any filesystem access outside `build/test/<program>/<test>/` fails with `permission_denied`, enforcing test isolation at the kernel level for `T1` caching. Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`).
- Added two-tier BLAKE3 test result caching (`T1`) to `qdx test` under `build/test/`, with `--no-cache` to bypass it. Tier 1 (`build/test/dirs.bin`) tracks directory and file `stat` fingerprints (falling back to BLAKE3 content hashes on `mtime` changes) and skips compilation and process spawning completely on unchanged directories (`qdx test` across the workspace drops from ~1.36 s to ~33 ms warm). Tier 2 (`build/test/results.bin`) stores a sorted flat array of 32-byte BLAKE3 keys over `(compiler_hash, test_fn_hash, stops)` looked up via binary search before IR lowering, skipping IR, codegen and execution for unchanged tests even after comments, formatting or unrelated edits, and pruning cached test bodies when only a subset misses; failing tests are never cached. Eliminated the extra `.listing` spawn by carrying test metadata from the checker, and added `stat_file`, `file_stat` and `rename_file` to `std/io` (`sys_stat`, `sys_rename` and `stat_*` offsets in `core/sys`). Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`).
- Added `std/cli/cli.qdx` (`command_line`, `parsed_command`, `command_parsed`, `help_text`) deriving typed command-line parsing, `--help`, three-line error messages with closest-spelling suggestions and exit status 2, and compile-time declaration checks (`refuse`) from annotated unions and records, and moved `compiler/main.qdx` and `tasks/main.qdx` onto it (`qdx --help`, `qdx <subcommand> --help`, options in any order, `-o` defaulting to `build/out`). Fixed generic `impl` constraint checking in `compiler/check/derive.qdx` (`named_blocker` and `wanted_in`). Every benchmark runs the exact same number of instructions (`1.000`).
- Added compile-time notes (`#[key = value, flag]`) on records, unions, union cases and fields, `core/note.qdx` (`note`, `note_value`, `has_note`, `note_of`, `note_text_of`, `note_int_of`, `note_bool_of`), reflection accessors (`field.notes`, `type_notes[T]()`, `case_notes_at[T](index)`, `value.case_notes()`), and compile-time refusals (`refuse(message)` in derived bodies and impls, evaluated over the checked tree in `compiler/check/refuse.qdx` and pointing at the refused field, case or declaration). Every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`), with `compiler_builds_tasks` in 1.002 of the time (95%: 0.994 to 1.012).
- Moved test execution and reporting out of the compiler into `core/report.qdx` (`reported`, `outcome`, `claim_differs`, `claim_untrue`, `stop_missed`) and `std/testing/testing.qdx` (`test_case`, `run_tests@std/testing`), with `program_tests()` giving the program's tests as a list of function values (`fn() -> outcome`). Worlds now get `impl`s of `shown` and `reported` alongside `equatable`. **Breaking:** removed `qdx build --tests`; `qdx test` now builds from `run_tests@std/testing`, and `compiler/runtime/tests.qdx`, `compiler/check/runner.qdx` and `qdx_world_shown` are deleted. Every benchmark and `compiler_builds_tasks` run the same number of instructions (`1.000`).
- Added higher-order functions on plain `fn(A) -> B` types to `core`: `mapped`, `filtered`, `folded`, `any`, `all`, `first_where` and stable merge-sort `sorted_by` on `list[T]`, `mapped` on `maybe[T]`, and `mapped` and `mapped_err` on `result[T, E]`. With reachability-checked capture traits and closure unboxing, calls such as `entities.sorted_by(|e| w.get_pos(e).x)` and `items.mapped(|x| x + k)` capture worlds or locals freely and run without allocating a closure.
- A call that passes a locally created closure (such as one written at the call) to a parameter the callee only calls or passes on to such parameters now goes to a copy of the callee that takes the closure's captured values as extra parameters, turns indirect calls through it into direct calls, and drops the unused closure allocation. Summing 100,000 numbers through a capturing closure allocates 0 bytes instead of 16 and runs 0.297 of the instructions (`801,017` against `2,701,202`), matching the same program written with direct calls. Programs that take no function values skip the pass, so every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`), with `compiler_builds_tasks` in 0.984 of the time (95%: 0.955 to 0.998).
- A trait used on a function type now asks a closure's captured values for that trait only when the closure can reach the trait's use, worked out by a deterministic whole-program flow analysis during checking (`compiler/check/flow.qdx`) across calls, indirect calls, records, unions, captures and `?`, while variants that take no function value (such as `decode`) still cover every closure of that type. Variants leave out closures that cannot reach them, so a closure capturing a value without `==` or `<` (such as a `world`) can be called, passed and kept even in a program that compares, orders, hashes, shows or encodes other closures of the same type. Programs with no capturing closures skip the analysis, so every benchmark and `compiler_builds_tasks` run the exact same number of instructions (`1.000`), with `compiler_builds_tasks` in 0.996 of the time (95%: 0.985 to 1.003).

**22 November 2026**

- Closures capture the values of the names they use from the function around them, which a closure was refused for until now. A closure is made on the heap with its captured values, compared, ordered, hashed, shown, encoded and decoded through them after its code, copied out of a region with them, and refused where it is written when a captured value lacks a trait used on its function type, naming both. `function_at` now stops at a closure, which cannot be made without its captured values, and the new `function_hash_at[F](index)` gives the hash at any place. Programs that make no closure run the same code as before. The compiler builds `tasks` in 1.0038 of the instructions, 0.0013 of it from the compiler and the rest from reading the larger `core/function.qdx`, which every program pays at about 550 instructions a byte, and in 1.007 of the time (95%: 0.998 to 1.023).

- An `impl` for `function`, and a derived impl a function type needs, are now made for each function type in a last round of checking, after copying has followed every other call, instead of being copied from one generic body. Programs run the same instructions, and only the order of some functions in the image moves. The compiler builds `tasks` in the same number of instructions, in 1.005 of the time (95%: 0.993 to 1.020) with 13 fewer page faults.

- `fold` and `build` work in an `impl`'s functions as well as in a trait's derived body, unrolled for the `impl`'s type before the body is checked, so a trait without a derived body can walk a type's fields once. An `impl` for a type with no fields says so, and a misplaced `else` gets the same message as in a derived body.
- Added closures that use only their own parameters and names declared outside functions, written `|a, b| body` or `|| body`, with their types taken from the function type expected where they are written. A closure is lifted into a function of its own, so `|x| x + 1` is the same value as a named function with that code. A closure that uses a name of the function around it is refused for now, naming it. `||` where an expression starts is a closure with no parameters, and between two operands it still says `'||' is written 'or'`. Checking each function now carries the closures it holds, and the compiler builds `tasks` in 1.0024 of the instructions with 16 more page faults and no change in time that could be measured.
- A call that passes a named function to a parameter the callee calls through goes to a copy of the callee where those calls are direct, so they can be inlined like any other. A program that sums 100,000 numbers through a function argument twice and recurses 200,000 times through one runs 0.362 of the instructions it did, the same count as the program written with direct calls. A program that takes no function values skips the copying without walking anything.
- Added function values. A function's name used as a value gives a value of type `fn(A) -> B`, which is called like a function, kept in records, lists and unions, and known by the BLAKE3 hash of its checked code, so two functions with the same code are the same value. `core/function.qdx` gives every function type `equatable`, `ordered`, `hashed`, `shown`, `encoded` and `decoded`, written over the new shape functions `function_hash` and `function_at`, and derived traits reach function types too. A saved function value loads only as the same code, or gives the new `unknown_function` case of `decode_error`. A program that takes no function values runs the same code as before, and checks no `function` impl. The compiler builds `tasks` in 0.981 of the instructions with 1.01 of the page faults, most of them from reading `core/function.qdx`, but in about 1.035 of the time. That gap is within what code layout alone moves, and it stays unexplained until `P1a` can vary the layout or hardware counters can see the compiler.
- Finding the types a file declares looks only at the words that declare one, and an `impl` for a closed trait's parameter finds its functions by name. Compiling a program that uses nothing takes 0.874 of the instructions it did, and the compiler builds `tasks` in 0.956 of the instructions and about 0.965 of the time.
- Added `qdx build --symbols`, which writes a symbol table naming every function, so `objdump` and callgrind show where a program spends its instructions.
- **Breaking:** functions that take or give one byte use `u8`: `put`, `index_of_byte`, `with_byte_replaced` and the `byte` of `invalid_bool` in `decode_error`.
- **Breaking:** `int` is no longer a type. It is written `i64`, and the compiler says so wherever `int` is written as a type or a conversion.
- `core`, `std`, the engine, the compiler, the examples and the docs write `i64` where they wrote `int`.
- A number or a name whose integer type nothing has decided yet takes, before a dot, the only integer type that has the function, so `65.byte()` is a `u8`. **Breaking:** `byte` takes only a `u8`, so it can no longer stop the program, and a value worked out as an `i64` is converted first, as in `u8(code).byte()`.
- **Breaking:** removed `int_to_text`, `little_endian` and `big_endian` from `core`. `x.to_text()` writes any integer in decimal, and `to_le_bytes` and `to_be_bytes` write as many bytes as the type is wide, so `little_endian(4, n)` is `u32(n).to_le_bytes()`.
- SHA-256 in `std/crypto/sha256` works in `u32`, reading each word with one load. Hashing 16 MiB takes 0.866 of the cycles it did. **Breaking:** removed the built-ins `rotate_right_32`, `rotate_left_32`, `rotate_right_64` and `rotate_left_64`, which `rotate_right` and `rotate_left` on a `u32` or `u64` replace.
- Added `core/integer.qdx`, with the closed trait `integer` over every integer type and, written once over it, `largest` and `smallest`, the checked and saturating operations, `try_into`, `to_text`, `to_le_bytes` and `to_be_bytes`, and readers of signed and big-endian numbers from bytes. Every integer type has `equatable`, `ordered`, `shown`, `hashed`, `encoded` and `decoded`, and `encode` writes as many bytes as the type is wide. **Breaking:** `parse` gives the integer type its result goes to, `i64` when nothing says, and refuses a `-` for an unsigned type. Building `tasks` with the new `core` takes about 1.11 of the instructions it did.
- The lexer makes a position only for a token, finds a keyword by its first byte, and matches a symbol without copying the text. Compiling a program that uses nothing takes 0.83 of the instructions it did, and the compiler builds `tasks` in about 0.94 of the time.
- A build skips the tests of every directory other than the one it compiles, such as those of `core` and `std`, without reading them past their braces. Compiling a program that uses nothing takes 0.84 of the instructions it did.
- Added the built-ins `add_overflows`, `sub_overflows` and `mul_overflows` on every integer type, each the operation in the type's width and a read of the processor's flag, and `compare_with` on every integer type, which orders an unsigned type by its unsigned value.
- Added closed traits, written `trait whole = u8 | i16 | i64`. A function whose type parameter has one is checked once for each listed type, so its body can use operators, conversions, literals and dotted calls that every member allows, and an `impl` for that parameter is an `impl` for each member. A type parameter whose closed trait lists only integer types becomes `i64` when nothing decides it.
- Added the built-ins `rotate_right` and `rotate_left` on every integer type, which take their width from the type, `swap_bytes` on every integer type from 16 bits up, and `u16_le_at`, `u32_le_at` and `u64_le_at`, which read a number from bytes with one load and one bounds check. `byte` takes a `u8` with no range check. **Breaking:** `byte_at` gives a `u8`, so a byte used in `i64` arithmetic is converted with `i64(...)`.
- Added `result[T, E]`, `unit`, the `?` operator for `result` and `maybe` with single-case error-union wrapping, and `main` returning `result[int, E]`; added `unwrap`, `unwrap_or` and `is_ok`/`is_err` on `result`, and `unwrap`, `unwrap_or` and `ok_or` on `maybe`. **Breaking:** replaced `text_to_int` with signed `parse` returning `result[int, parse_error]`; changed `decode` and `decoded_value` to return `result[..., decode_error]`; added `io_error@std/io` and `io_error_of@std/io` and changed `read_file`, `write_file`, `make_directory` and `file_names` in `std/io` and `run_program`, `run_program_measured` and `run_image` in `std/process` (with `pipe2` child error reporting) to return `result[..., io_error@std/io]`. Added `sys_pipe2`, `open_close_on_exec` and `error_*` constants to `core/sys`.
- Leaving a region no longer clears the memory the region used, and keeping a value from it needs scratch of twice the region instead of three times. A region that keeps a small value out of 96 MB takes 36 ms instead of about 100.
- Every call in last position runs in constant stack, including functions that call each other and the right side of `and` and `or`. The compiler takes about 0.975 of the time it did.
- The stack grows as calls need it, limited only by the memory the system gives, instead of ending the program with no message past 8 MB. Comparing two values 1,000,000 levels deep through a first field now succeeds, and a recursion 50,000,000 calls deep takes 0.63 s.
- An arm or branch that stops the program, as one calling `panic` does, is placed after the ones that go on, so a loop runs straight through on its usual path, and small numbers and compares with 0 take shorter instructions. SHA-256 written with lists or records takes about 0.96 of the time, and the compiler about 0.975.

**21 November 2026**

- Compares joined by `and` and `or` jump as soon as one side decides instead of making a truth value first, and a number is loaded with the shortest instruction that holds it. The compiler runs 0.975 of the instructions it did and is 3% smaller.
- A function whose results are all union cases it makes gives back the case number and the fields in registers, and a `match` on its result tests the case number without the union being made. The compiler takes about 0.98 of the time it did, with 4% fewer page faults.
- Added or-patterns (`case1(...) | case2(...) => expr`) in `match` arms with full binder support across different positions and orders, keeping shared arm bodies unified through IR and code generation, and collapsed repetitive matches across the compiler. Building `tasks` runs 0.935 of the instructions it did, and the compiler is about 15% smaller.
- Added record updates (`value with { field: expr, ... }`), which build a new record with chosen fields replaced while keeping the rest unchanged, desugaring in the checker so existing optimisations apply.
- A function that calls itself last with the value of a region as an argument gives back each earlier round's state, so such a loop holds memory for one state however long it runs. SHA-256 written with records peaks at 32.8 MB instead of 48.9 MB on 16 MiB of input, and written with parameters runs about 0.92 of the time.
- Comparing two `bytes` values, which `==`, `<` and every map with `bytes` keys do, compares eight bytes at a time, and `len` keeps values in their registers. The compiler takes about 0.88 of the time it did.
- A list or other value written in the source and passed straight to a function that takes it apart is unrolled even when its elements are worked out, as in `[first, second].sum()`, so the value is never made. SHA-256 written with lists runs 0.524 of the instructions and about 0.29 of the time.
- A `match` reads the value it matches on from where the value already is, instead of copying it to the stack first. SHA-256 written with lists runs 0.825 of the instructions and about 0.96 of the time, and the compiler 0.920 of the instructions and about 0.975 of the time, with a binary 4% smaller.
- A parameter keeps the register its argument arrives in, a comparison of a number in a register compares it there, and a sum of two values that stay live is one `lea`. Allocating a million records runs 0.875 of the instructions and about 0.88 of the time, and SHA-256 written with records 0.862 of the instructions and about 0.96 of the time.
- A function that matches on a list or other value and calls itself with a part of it is unrolled where it is called with a value written in the source, including one passed unchanged through other functions, so each element gets its own copy of the body, with the element's numbers written into the code. SHA-256 written with records runs 0.635 of the instructions and about 0.77 of the time, written with parameters 0.619 and about 0.75, and written with lists 0.918 and about 0.94. The compiler runs about 1% more instructions building a program that unrolls nothing.
- A function whose body neither branches nor calls is inlined at every call, so the values around such a call keep their registers. SHA-256 written with lists runs 0.948 of the instructions and about 0.94 of the time, and a SHA-256 block written out round by round, calling small helpers from each round, runs 0.62 of the instructions and 0.61 of the cycles.
- A sum, difference, product, `&`, `|` or `^` that is only masked with `0xffffffff` is worked out in 32-bit instructions, so the mask costs nothing and a number in it fits the instruction whatever its size. SHA-256 runs about 0.97 of the instructions.
- A `let` whose value is another name costs nothing, which removes most of what inlining and unboxing leave behind. SHA-256 written with records runs 0.872 of the instructions and about 0.96 of the time, and allocating a million records 0.888 of the instructions and about 0.93 of the time.
- A function calling itself last copies the arguments it keeps on the stack through a free register instead of with `push` and `pop` on memory, and frees a register for this where none is left. SHA-256 written with records runs about 0.77 of the time, and written with parameters about 0.88.
- A function whose every result is a record it makes, a parameter it gives back whole, or a call to such a function, gives back the record's fields in registers and no longer makes it. SHA-256 written with records runs 0.847 of the instructions and about 0.93 of the cycles. The compiler runs about 2% more instructions building `tasks`.
- Each function reserves its whole frame with one instruction at entry, so a loop's tail call and the end of a block have nothing to undo. Allocating a million records runs 0.90 of the instructions and 12 to 23% fewer cycles.
- The code starts on a cache line, and a function that calls itself last is placed so that the point its loop jumps back to starts one, after padding that never runs. A frame offset within 128 bytes of `rbp` takes one byte instead of four, which made the compiler 9% smaller. Added `cache_line_size` to `core/sys`.
- Every branch of an `if` or `match` ends with its value in the register that value is kept in, the fields a `match` arm binds take registers, and a function calling itself last whose argument moves form a circle breaks it through a free register instead of memory. SHA-256 written with lists runs about 0.97 of the time, and written with records about 0.96.

**20 November 2026**

- Most values are computed straight into the register they are given instead of through `rax`, and making a record or joining bytes keeps every value not in `rax`, `rcx`, `rsi`, `rdi` or `r11`. SHA-256 written with records runs about 0.85 of the time, written with parameters about 0.93, and allocating a million records about 0.76.
- Values can be kept in `rcx` and `rdx` where no operation needs them as scratch, and when the registers run out, the value whose life ends last goes to the frame instead of the newest one. SHA-256 written with parameters runs 0.974 of the instructions and about 0.86 of the time.
- Programs need an x1 machine, an x86-64-v3 processor with Linux 5.14 or later. On an older machine, the first instruction or system call it lacks stops the program with a message, and nothing is checked in advance. A rotation by a written count is one `rorx`, `~a & b` is one `andn`, and a shift by a count in a register is `shlx`, `shrx` or `sarx`. SHA-256 written with parameters runs 0.941 of the instructions, and written with records 0.976 of the instructions and about 0.95 of the time. **Breaking:** a program, the compiler included, stops with a message on an older processor or kernel.
- A value read only in one arm of a `match` or `if` keeps its register across a call in another arm, a function calling itself last with more than eleven arguments moves them straight into place, and `x & 0xffffffff` is one 32-bit move. SHA-256 written with parameters runs 0.802 of the instructions, and written with records 0.929 of the instructions and about 0.91 of the time.
- Split the standard library into `core/` and addressed `std/` modules (`std/io`, `std/process`, `std/crypto/sha256`), moved the Linux system layer to `core/sys`, deleted `compiler/runtime/prelude.qdx` and the dead comparison routines of `compiler/codegen/order.qdx`, and removed the compiler's special rules for `std`. `equatable`, `ordered`, `bytes`, `list`, `map`, `shown`, `encoded`, `decoded`, `hashed` (now generic over `hasher`), `print`, `put` and `panic` live in `core/`. **Breaking:** file and path functions take `@std/io`, process functions and `pointer_array` take `@std/process`, SHA-256 takes `@std/crypto/sha256` (`sha256_start@std/crypto/sha256()` replaces `empty_digest` and `fingerprint`), Linux constants and helpers take `@core/sys`, and `has_item` and `has_key` are unified as `contains`.
- The code generator compiles the IR straight to machine code, keeps values in registers within a function, and passes the first eleven arguments in registers with the callee removing any stack arguments. Benchmarks run in 0.711 (`allocation`) to 0.932 (`sha256_parameters`) of their previous CPU time (`sha256_records` at 0.888, `sha256_lists` at 0.912).
- A function that makes a record or union case around the value of its call to itself, as `cons(head: x, tail: rest.mapped())` does, runs in constant stack, so building or mapping a list of a million items needs 23 KB of stack instead of about 55 MB.
- A record read only through its fields is no longer made, and a record parameter whose every call makes the record it passes is passed as its fields. Allocating a million records that are only read takes 0.043 of the time it did, and the SHA-256 written with records runs 0.583 of the instructions. `heap_size()` no longer counts a record that never needed making.
- The compiler no longer keeps a frame for every token of the program it reads, so a file of 8000 functions needs 599 KB of stack instead of about 9.8 MB, and building `tasks` needs 47 KB instead of 127 KB.
- Comparison is library code. `equatable` and `ordered` are traits with derived bodies, `equals` and `order`, and `==` and `<` on a record or union call them, while `int`, `bool`, `bytes`, `entity` and worlds stay machine comparisons, in generic code too. A directory may now write an `impl` of either trait for its own type. Added `compare_with` on `int` and `bytes`. Comparing records, unions and lists runs about 10% fewer instructions. **Breaking:** comparing two values deep through a field other than their last now uses stack, as the known problems say, and several comparison messages are worded as other trait messages are.

- The shape functions work in any function, not only a derived body, and each call in a generic function is worked out for the type it is copied for. Added `case_name_at[T](index)`. `case_named` is now an ordinary function of `core`, and `maybe` moved from `std` to `core`. A dot call passes over a plain function of the same name, as it does over a `self` function for another type. **Breaking:** a shape function on an `opaque` type, other than `type_name`, is refused.
- A function whose whole body is one call is inlined everywhere, and an argument that is already a variable is no longer copied when its function is inlined.
- List literals, `++` and the state of `fold` and `build` stand for ordinary names, `nil`, `cons`, `appended` and `part`, found from the file they are written in. `list`, `part`, `len` on lists and `appended` moved into `core/list.qdx`, and `list`, `nil` and `cons` are no longer reserved, so a directory that declares its own changes what the syntax makes there. `++` works on any type with an `appended`. The message for a left side without one now reads `left operand of '++' must be bytes or a type with 'appended', but is ...`.
- A function that takes `self` belongs to its `self` type, so one directory can declare `size` for `point` and `size` for `box`, and a program can declare `len` for its own type. A dot call takes the first directory that declares the name for the value's type, so a directory that declares it only for other types no longer hides the library's.

**19 November 2026**

- Added `core`, the part of the language kept as source beside `std`. A bare name is looked up in the file's own directory, then in `core`, then in `std`, and `core` is the directory of `int`, `bool` and `bytes` for dot calls. It starts with the trait `hasher`. **Breaking:** a name with the address `core` is refused, since `core`'s names are written bare.
- A trait function can take type parameters of its own, as in `fn hash[H: hasher](self, state: H) -> H`, and its `impl`s and derived bodies take them too.
- A dot call looks for its function in the directory of the value's type first, then in the file's own directory, then in the library. **Breaking:** an address that a dot call does not need is refused, and a call on a value that takes its type from its use is refused when the type's directory declares a function of the same name.

- A function in a directory the program only uses is checked when the program reaches it, so unused library code no longer costs every build. The program's own directories are still checked in full. Building `tasks/` runs 11% fewer instructions.
- Added the traits `hashed`, `shown`, `encoded` and `decoded` to the standard library, with `digest`, `fingerprint`, `encoded_value` and `decoded_value`, so any value can be hashed, shown and turned into bytes and back. A program's own declaration of one of these names still wins in its directory.
- A program's `test` can now reach a derived function. Before, the test runner dropped every function it had not read from source.
- The fields of a `pub opaque` type may use private types of its directory.
- Added the `others` arm. Inside an `impl`, a `match` may end with `others => derived self.f(...)`, which hands every case not written out to the derived version of `f`, so a pass over a tree writes only the cases it changes.
- Added derived functions. A trait function written `fn show(self) -> bytes derived { ... }` goes through a type's fields with `fold`, makes values with `build`, and asks about the type with `case_index`, `case_name`, `case_count`, `case_named` and `type_name`, so every record and union whose fields have the trait has it with no `impl`. **Breaking:** the prelude declares `part[V, S]`, so a program's own directory can no longer declare a top-level `part`.
- Added generic impls. `impl[T: shown] shown for list[T]` gives every `list[T]` whose `T` has `shown` the trait. A generic function may now call itself with a part of its type arguments, as such an impl does for the items of a `list[list[int]]`.
- Added traits. `trait shown { fn show(self) -> bytes }` names a function, `impl shown for point { ... }` gives a type its version, and a generic function asks for it as `T: shown`, with several joined by `+`. `equatable` and `ordered` are now traits declared in the prelude, with the same meaning. **Breaking:** an unknown constraint now says `'sortable' is not a trait`, and `trait`, `impl` and `for` start items.

- Added calls with `self`. A function whose first parameter is named `self` is called as `value.name(rest)`, and every other function as `name(arguments)`. The standard library, the engine and the compiler are written in the new form. **Breaking:** the built-ins `len`, `byte`, `byte_at`, `slice` and the rotations, the library functions shown with a dot on [the library page]({{< relref "library" >}}), and the functions a world declaration makes that take a version are now called with a dot, as in `text.len()`, and their plain form is an error that shows the right one.

**18 November 2026**

- A function called from exactly one place is inlined there, and functions `main` cannot reach are not generated.
- `==` and `<` on bytes compare with one machine instruction over the common length, instead of a loop in the prelude. The compiler runs 42% fewer instructions.
- The compiler lowers every function to an intermediate form and back before generating code, where later optimising passes will work. Programs build exactly as before.
- An operator keeps its left side in a register while a simple right side runs, instead of on the stack.

**17 November 2026**

- The rotations and `byte_at` take their arguments in registers, and a rotation by a written count is one instruction.
- A check that passes no longer jumps over its error message: each message moved to the end of the program.
- An `if` whose condition is a comparison jumps on the comparison directly.
- An operator whose operand is a number or a name no longer goes through the stack, and a shift by a written count or a division by a written number other than 0 and -1 is not tested. Programs run up to 27% fewer instructions.
- The heap doubles when it grows, instead of growing one page at a time, which makes allocating outside a region about 20% faster. A program the kernel will not give more memory now stops with `error: out of memory`; before, it went on and wrote past the end of its heap.
- `tasks -- bench` counts each benchmark built by the committed and by the new compiler.
- Added `tasks -- compare`, which times the benchmarks built by the committed and the new compiler against each other, and `run_program_measured` to the library.
- `sha256` rotates with `rotate_right_32` and runs 40% fewer instructions.
- Added the built-ins `rotate_right_32`, `rotate_left_32`, `rotate_right_64` and `rotate_left_64`, each one instruction. **Breaking:** their names are taken.
- Added `tasks -- bench`, which counts the instructions of the benchmarks in `tasks/benchmarks/`.
- Added `qdx build --count-instructions` and `qdx run --count-instructions`, which build a program that writes how many instructions it ran.
- `sha256` hashes each block inside a region and keeps no list per round, so it holds memory for one block at a time and runs about a third of the instructions it did.
- Added `sha256`, `hex_of`, `big_endian` and `quoted` to the standard library. Test reports and listings now write escapes such as `\x0a` with lower-case digits.
- A failing test's report quotes the claim from the source, so numbers keep their spelling, as in `0xFF` and `'a'`. **Breaking:** a claim can no longer put parentheses around a group of its `and` parts.
- Added the bit operators `&`, `|`, `^`, `~`, `<<`, `>>` and `>>>`, and hexadecimal literals such as `0xFF`. Mixing a bit operator with arithmetic or with a different bit operator needs parentheses. `&&` and `||` now say to write `and` and `or`, and `\x` escapes accept lower-case digits.
- `did you mean` now also suggests a type, and a name a world declaration makes, from a directory the program uses.
- A message about a file outside the program's own directory writes that directory's names without their address, as the file does.
- A name declared twice now says where the earlier declaration is.
- The build program moved from `build.qdx` to the `tasks/` directory. Run it with `bootstrap/qdx run tasks -- check`, or `-- seed` to reseed.
- Added `qdx build` and `qdx clean`. **Breaking:** `qdx <program> -o <output>` is now `qdx build <program> -o <output>`, and `qdx --tests` and `qdx --profile-regions` are now `qdx build --tests` and `qdx build --profile-regions`.
- A failing comparison of values that hold lists, nested values or several lines of text reports the path to the first difference and the two values there, and writes both in full to `left.txt` and `right.txt`.
- `qdx test` with no program runs the tests of every directory in the workspace that declares any, and reports a directory that does not compile as a failure without stopping the others. An interrupted run still names the test that was running.
- The compiler suite moved from `tests/` into case files in `tasks/cases/`, each holding a program and what the compiler must do with it, run in a workspace of its own. The tests of `std` and the engine's fixed-point numbers moved next to their functions as `test` declarations, and the build runs them with `qdx test`.
- Added `qdx test <program> [<test or function>]`, which runs each test in its own process and empty directory, prints only failures and a count, and reports a test that hangs when it is interrupted.
- Added `run_image` and `run_outcome` to `std/process.qdx`, and the numbers for directories, signals and polling to `std/sys`.
- Added `qdx --tests <program> -o <output>`, which builds the program's tests into an executable that lists them, or runs the one it is given and reports a failure with the claim and the values it compared.
- Added `test` declarations: `test name { claim }` after a function, or `test name stops "message" { ... }`. Each is checked when compiling and must call its function and use the result. Running them is not there yet.
- An executable holds only `main` and what it reaches, so unused library functions and every test are left out.
- `==` and `!=` compare two world versions by their contents, meaning the tick, the entities, the components and the result of the last step. A version that is no longer kept is equal only to itself. A record or union that holds a world can now be compared too.
- `map` is an opaque type. Two maps are equal when they hold the same entries, in whatever order the entries went in. Added `map_entry` and `map_entries`. **Breaking:** a program can no longer `match` on a map or make `map_node`; `empty_map()` is now a function, so a call like `let m: map[bytes, int] = empty_map();` is unchanged.
- `has_item` takes any equatable item type. **Breaking:** `same_texts` is gone. Write `a == b`.
- Added opaque types: `pub opaque record` and `pub opaque union` hide their cases and fields from other directories. An opaque type is compared through a function of its directory, named with `compared as` or `ordered as`, or not at all.
- Added `sys_mremap` and `remap_may_move` to `std/sys`.
- `==` and `!=` work on records, unions and lists, and compare their contents. `<`, `<=`, `>` and `>=` order them field by field, and lists item by item. A type that holds a world, or a `bool` for ordering, is refused with a message naming the field. `sorted` takes a list of records whose fields are ordered.
- A type parameter can be declared `T: equatable`, which allows `==` and `!=` on it. `T: ordered` still allows all six comparisons.
- The right side of a comparison takes its type from the left, so `items == []` compiles.

- No two directories may depend on each other, directly or through others. The compiler rejects a program whose directories use each other in a circle, and names each step. **Breaking:** two functions in different directories that call each other must move into one directory.
- The library's Linux numbers and raw-address helpers moved to `std/sys`, a directory written with its address: `page_size@std/sys`, `kernel_call@std/sys(...)`. `status_failure`, `mode_plain`, `mode_executable` and `write_fully` stay bare. **Breaking:** the `sys_`, `fd_`, `open_`, `seek_`, `protect_` and `map_` numbers, `kernel_call`, `word_size`, `page_size`, `byte_values`, `longest_path`, `environment_addr` and `pointer_array` need `@std/sys`, and `files_equal` is gone: compare two `read_file` results with `==`.
- Added `has_item`, `with_first_entry`, `is_file`, `is_directory`, `directory_part` and `after_last_slash` to the library.
- Added modules. A directory is a module, and a program is a directory or one file. A declaration is private to its directory unless `pub` comes before it. A name from another directory is written with its path from the workspace: `step@engine/physics(w)`. A bare name is looked up in the file's own directory, then in the standard library. **Breaking:** the command line takes one program, as in `qdx run game`, instead of a list of files, and the compiler now adds the standard library itself. `pub` is a reserved word, the engine's names need `@engine`, and the library's helper functions are private.
- The names the library and the prelude declare are no longer taken. A program can declare its own `sorted`, `found` or `map`, and reaches the library's with `sorted@std`.

**16 November 2026**

- Added `embed(path)`, which a constant uses to hold a file's contents, read when the program is compiled. **Breaking:** `embed` is a built-in name.
- Added `maybe[T]` and `map[K, V]` to the library, with `with_entry`, `value_of` and `map_height`. **Breaking:** `maybe`, `missing`, `found`, `map`, `empty_map`, `map_node` and the map's helpers are taken names.
- A function's type parameter can be declared `T: ordered`, which allows comparing its values and accepts `int` and `bytes`. The library's `sorted` takes a list of any ordered type.
- **Breaking:** the library's `bytes_equal` and `bytes_less` are gone. Write `a == b` and `a < b`.
- `==` and `!=` compare bytes by content, and `<`, `<=`, `>` and `>=` order them byte by byte. **Breaking:** `bytes_order` and `bytes_order_from` are taken names.
- A comparison whose left side stops the program, such as `halt(1) == 2`, no longer demands that the right side stop too.
- A world's step takes a `list[<world>_change]`, and a spawn takes a `list[<world>_part]`. **Breaking:** the generated unions `<world>_changes` and `<world>_parts` are gone. Write `arena_step(w, [change])` and `arena_spawn(parts: [part])`.
- The library uses `list[T]` in place of its own list of bytes. `reversed` takes any item type. **Breaking:** `bytes_list`, `bytes_nil`, `bytes_cons`, `one_bytes`, `bytes_count` and `appended` are gone, and `same_bytes_lists` is now `same_texts`. Write `[item]`, `len(items)` and `items ++ more`.
- Added `list[T]`, declared in every program, with literals `[a, b]`, and `++` and `len` for lists. **Breaking:** `list`, `nil`, `cons`, `list_appended` and `list_length` are taken names.
- Records, unions and functions can take type parameters, as in `union seq[T] { done(), more(head: T, tail: seq[T]) }` and `fn count[T](items: seq[T]) -> int`. Type arguments are worked out from the expected type and the values given, or written as `done[int]()`.
- Added `expect(holds)`, which stops the program with the place of the call when `holds` is false. **Breaking:** `expect` is a built-in name.
- `_` in a pattern stands for a field the arm ignores. **Breaking:** `_` can no longer be declared as a name.
- The fields of a record or union case can be named in any order when it is made. They are still evaluated in the order written.
- Added `++`, which appends bytes. A chain of them makes one block. **Breaking:** the built-in `concat` and the library's `concat3`, `concat4`, `concat5` and `concat_all` are gone. Write `a ++ b ++ c`, and `joined(items, "")` for a list.
- Added constants: `const page = 4096`. **Breaking:** `const` is a reserved word, and the kernel numbers in `std/sys.qdx` and the engine's `fixed_one` are constants now: write `mode_plain`, not `mode_plain()`.
- Added character literals: `'a'` is the byte 97, as an `int`.
- Added components, worlds and the `entity` type to the language. A world declaration makes its functions and change types, and only its step makes a new version. **Breaking:** `component`, `world` and `keeps` are reserved words, and the engine's `world_`, `snapshot_`, `step`, `replay` and command functions are gone, along with `engine/world.qdx`, `engine/schema.qdx`, `engine/blocks.qdx` and `engine/tick.qdx`.

**15 November 2026**

- `byte`, `byte_at`, `slice`, `concat`, `arg_count` and `arg` are built into the compiler instead of the library. A position outside the bytes or arguments, or a byte value outside 0 to 255, now stops the program with the place of the call. **Breaking:** `byte` used to keep only the lowest eight bits of a larger value, and the library's `copy_raw`, `same_raw`, `fill_replaced`, `fill_little_endian` and `store_word` are gone.
- The library and the compiler use the `raw_` functions only to talk to the kernel.
- **Breaking:** `raw_heap_mark` is replaced by the built-in `heap_size()`, which gives the bytes in use instead of an address. A difference of two readings is the same with either.
- **Breaking:** `raw_heap_reset` is removed. Wrap the work in a `region` instead: a region whose value is an `int` gives back the same memory, and one with any other value keeps that value safely.
- Added `--profile-regions`, which reports how much memory each region used and kept.
- A world keeps all of its storage outside the ordinary heap, so a world made inside a region survives it.
- Leaving a region runs copy routines the compiler writes for each type, not code from the library. `std/region.qdx` and its `region_` functions are gone.
- Added regions: `region { ... }` keeps the block's value and gives back the rest of the memory it used. **Breaking:** `region` is a reserved word and can no longer be a name.

**14 November 2026**

- The engine's world is stored in typed pools addressed by handles, and changed in place. **Breaking:** the earlier world, which returned a new world from every change, is gone, and components can no longer hold text.
- Added `raw_store`, `raw_copy`, `raw_heap_mark` and `raw_heap_reset`.
- Added the engine, with fixed-point numbers, the world and ticks.
- Division by zero stops the program with a message naming the place. Before, the processor ended the program. Dividing the smallest `int` by -1 now wraps around.
- The build is a qdx program, `build.qdx`. `make` and the shell test runner are gone.
- Added `run` to the compiler.
- Added `raw_kernel_call`, a system call with six arguments. **Breaking:** `raw_syscall`, with three, is removed. Use `kernel_call` from the library.
- Added running other programs, listing directories, and list helpers to the library.
- The compiler builds from `bootstrap/qdx`. OCaml is no longer needed.
- The compiler is written in qdx and compiles itself.
- Added the `never` type, `halt`, and hexadecimal escapes in bytes literals.
- Added `bytes`, the `raw_` functions, programs of several files, and the standard library. **Breaking:** `put` is a library function, no longer built in.
- Added unions and `match`. **Breaking:** every top-level name must now be unique across types, cases and functions.
- Added records.
- The first compiler, with functions, `int`, `bool`, `let`, `if` and arithmetic.
