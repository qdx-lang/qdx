# Function values

Status: decided 22 November 2026 around identity by content (BLAKE3), not built.

qdx has no function values. A function can only be called by its name, so behaviour a caller wants to choose has to be a new type with its own `impl`, and a list of things to run, such as a program's tests, can only be written by the compiler. With function values, a function is a value like any other, which can be passed, kept in a record or a list, compared, ordered, hashed, shown, reported and saved, and called through the value. This design gives their meaning, what a function value is when the language has no identity apart from contents, how BLAKE3 and whole-program reflection keep both the compiler and user code minimal, how closures live with regions and traits, and how the test harness of `testing.md` uses them first.

## Requirements

In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once writes and calls a function value correctly. There is one function type `fn(A) -> B`, with no extra generic `F: fn(A) -> B` parameters or `: equatable` boilerplate on callers, libraries or records.
2. **Mistakes caught where they are made.** A function value is typed, a call through one is checked like any call, and a closure that captures a value without a trait is refused where the trait is needed, naming both the capture and the use.
3. **A value like any other.** Every record, union or list that holds a function value keeps every trait it derives today, so a `test_case` can be compared, ordered, shown in a report, used as a map key and saved. This rules out leaving function values without traits, as Go, Swift and Haskell do.
4. **Compared by contents.** `internals.md` gives the rule that a value has no identity apart from its contents, because values never change. A function value's contents are its code, so two values are equal when their code is, whatever they are called, and equal values are indistinguishable under every pure observation, including `show`.
5. **Deterministic and safe to save.** Comparing, ordering, hashing and saving give the same result on every run, build and machine. A saved value either loads as the same code or fails cleanly with `unknown_function(hash)`, and never loads as code that does something else.
6. **Clean code is never slower.** Passing a known function or closure costs no more than calling it directly, as requirement 1 of `performance.md` asks, and comparing two plain function values costs one comparison of words.
7. **Searchable where it can be.** Taking a named function's value names it, so a search finds every place a function is used as a value, and a function type says what a call through it can reach.
8. **The memory rules hold.** Values never change, nothing made before a region points into it, and registers never need to be found.
9. **The compiler stays primitive and carries the work.** The compiler knows no library traits, needs no vtables, and takes all boilerplate off the user via two primitives and the existing whole-program `fold`/`build` reflection.

## Meaning

### Types and values

`fn(i64, bytes) -> bool` is the type of a function that takes an `i64` and a `bytes` and gives a `bool`, the form Rust uses for function pointers and the one closest to how qdx declares a function. A function's name written as a value gives its value, as in `items.sorted_by(score_of)` or `step@engine/physics`. A generic function takes its type arguments, written or worked out from the expected type, as `first[i64]`. A function that takes `self` is named the same way, and where its name belongs to several types, the expected type's first parameter chooses, as a dot call's value chooses.

A value of a function type is called like a function, as `pick(a, b)`, and the call is checked against the type. A local name or parameter of a function type hides a function of the same name, as any later name hides an earlier one. A function value cannot be called with a dot, because a dot call finds its function by the type of the value before it.

A test cannot be taken as a value in source, as it cannot be called. Only the list of the program's tests in `testing.md` holds them.

### Closures

A closure is written where a function value is expected, with its parameters' types taken from that expected type. The written form is Rust's `|a, b| a + b`, which agents write most, and it is checked with the benchmark harness in `docs/bench/` before it is built. A closure captures the values of the names it uses from around it. Values never change, so capturing a value and capturing the name mean the same thing, and there is no choice of how to capture.

A closure that captures nothing has the same code hash, representation and value as a named function with the same signature and body, so `(|x| x + 1) == add_one` holds. Captures are part of a value only by position, never by the local names around the closure. A closure may capture `world` values, `entity` values or anything else; only trait operations that are actually demanded on its function type require those traits on the captures it can reach.

### What a function value is

A function value is its code, and its identity is a hash of that code, as in Unison, where every definition is known by the hash of its contents.

- **The hash algorithm is BLAKE3** (`std/crypto/blake3`, `H2` in `roadmap.md`), producing a 32-byte digest. Its 7 rounds of 32-bit ARX fit qdx's `u32` arithmetic and BMI2 `rorx` directly, beating both SHA-256 and BLAKE2b on short checked-AST inputs (`<= 64` bytes in single-pass and partition refinement nodes) while scaling to AVX2 SIMD and `P11` parallel Merkle-tree hashing for larger inputs. `std/crypto/sha256` remains in `std/crypto` for external internet protocols (`M1`, `M2`) and benchmark baselines.
- **The code hashed** is the function's checked tree after monomorphization and `k_shape` / `k_by_type` resolution and before IR lowering and optimisation, so inlining and copying never change a value's identity. Source positions (`pos`) and variable/function names are stripped:
  - Parameters, local `let` bindings, `match` pattern binders and closure captures are encoded by canonical De Bruijn index.
  - Signatures are included: `checked.func` carries its parameter types and return type, so `fn(x: i64) -> i64 { x }` and `fn(x: u64) -> u64 { x }` hash distinctly.
  - Or-pattern `case_match` arms are sorted by `case_index`.
  - Domain-separated 1-byte node tags and length-prefixed encodings ensure prefix-free serialisation.
  - Literals count by value, operators and built-ins by operation kind, and calls or `k_fn` references to other functions by the callee's own hash.
- **Types** count by their declarations: records and unions include name, type parameters, fields/cases, `opaque` flag and the hash of any `view_shape` function (`compared as` / `ordered as`), ordered deterministically by type name across recursive or mutually recursive type SCCs; worlds include `world_layout` and component field types.
- **Mutual recursion (exact Unison SCC hashing):** Call and `k_fn` references form a directed graph whose Tarjan strongly connected components are hashed in reverse topological order:
  - A singleton component encodes self-references as `self_ref(0)` and takes a single BLAKE3 hash.
  - A component of size `k > 1` runs iterative Weisfeiler-Lehman partition refinement: round 0 hashes each member with internal group references replaced by a bottom marker; each subsequent round substitutes each internal reference `u` with `u`'s previous round hash until the induced color partition stops splitting (at most `k` rounds).
  - If symmetry leaves multiple members with the same color, a canonical tie-breaker evaluates color-preserving orderings and selects the lexicographically smallest group hash; every member's final hash is `BLAKE3(group_hash || member_index)`. Non-isomorphic members are always distinguished, and genuinely isomorphic members receive the same hash.
- **A closure** is the BLAKE3 hash of its own canonical checked tree (with captures encoded positionally by De Bruijn index) together with its captured values in positional order. Two closures are equal when their code hashes and captured values are equal.

This makes requirement 4 exact: renaming a function or variable never changes a value, editing its body does, two identically implemented functions are equal (`double_damage == double_xp`), and `a == b` implies `g(a) == g(b)` for every pure `g`, including `show`.

### Traits

Every function value has `equatable`, `ordered`, `hashed`, `shown`, `encoded`, `decoded` and the report trait of `testing.md`, as well as any user-defined `derived` trait, so requirement 3 holds with zero boilerplate on user types or signatures.

Instead of teaching the compiler library traits or generating vtables per trait, the compiler uses qdx's whole-program compilation and existing `fold` / `build` / `case_index` reflection:

- **Per-type closed universe:** For each concrete function type `F = fn(A) -> B`, the whole program determines all plain functions (0 captures) and distinct closure capture shapes constructed for `F`. Each distinct BLAKE3 code hash is assigned a `case_index` in ascending byte order of its 32-byte hash.
- **Only two primitives** are exposed to `core`:

| Primitive | Result | Meaning |
| --- | --- | --- |
| `f.function_hash()` | `bytes` | The 32-byte BLAKE3 code hash of `f`. |
| `function_at[F](index: i64)` | `F` | The function at `index` among the program's functions of type `F`, in ascending order of hash. |

`case_count[F]()` counts those functions and `f.case_index()` gives a value's place among them, as the existing shape functions do for any type, so neither primitive names a library type such as `maybe`.

- **`core/function.qdx`** declares the bare name `function` as an `opaque record` of one word (`wrapped: ...`) and implements its traits in ordinary qdx using `fold`, `build`, `case_index` and the two primitives:
  - **`equatable`, `ordered`, `report` and user `derived` traits** work directly through their existing `derived` bodies. For `ordered`, `case_index` already reflects ascending BLAKE3 hash order; all 0-capture plain functions collapse into one shared empty arm in `fold` (so 1,000 test functions generate one trivial branch rather than 1,000 cases). Plain equality keeps a one-instruction `cmp rax, rcx` fast path.
  - **`hashed`** mixes the 32-byte `self.function_hash()` and `fold`s any positional captures into the `hasher`.
  - **`shown`** formats 0-capture values as `fn#<16-hex>` (first 8 bytes of `function_hash()` via `hex_of()`) and closures as `closure#<16-hex>(v0, v1)` by folding positional captures, with no source names ever exposed.
  - **`encoded`** writes the 32-byte `self.function_hash()` and `fold`s positional captures.
  - **`decoded`** reads 32 bytes, giving `unexpected_end()` when fewer remain, and finds the function with that hash by a binary search over `function_at`, since the functions of a type are sorted by hash. When none matches it gives `unknown_function(hash)`, a case of `decode_error` in `core/encoded.qdx`. An `impl` body cannot use `build`, which belongs to derived bodies, and `function_at` makes it unnecessary.
- **Reachability-based capture trait checking:** Trait requirements on a closure's captures are checked only for traits actually demanded on `fn(A) -> B` at values reachable from that closure, computed by a deterministic whole-program closure-flow fixpoint analysis during checking (never dependent on optimiser passes). Thus `entities.sorted_by(|e| w.get_pos(e).x)` freely captures a `world` or `entity` when only calls occur, while passing a `world`-capturing closure into a `list[fn(...)]` that is `shown`, compared or `encoded` is refused naming both the captured variable and the trait demand site.

The compiler knows only the two primitives and the bare-name rule, and nothing of `function`'s `impl`s or any library trait.

### Traits and function values

A trait is a property of a type, so `items.sorted()` sorts by the order the item type has everywhere. A function value is the caller's choice for one call, so `items.sorted_by(key)` sorts by whatever this caller asks. The library offers both where both are wanted, and they are two meanings, not two spellings of one. A function value never replaces an `impl`, because when every caller would pass the same function, the behaviour belongs to the type.

## Memory and calls

Every function value is one word, the address of a block whose first word points at the value's descriptor in read-only data. A descriptor holds:

1. `entry` — machine code address of the function.
2. `case_index` — index within the concrete function type `F` in ascending BLAKE3 hash order.
3. `hash_ptr` — pointer to the 32-byte BLAKE3 digest.
4. `capture_count` — number of captured words (`0` for plain functions).
5. `block_size` — heap block size in bytes for closures (`0` for plain functions).
6. `scan_fn` — address of the region scan routine for closures (`0` for plain functions).

- **A plain function** is a single one-word block in static data shared across every function of the same signature and BLAKE3 hash. It sits outside the heap (`moves_blocks(t_fn) = false` in `F1a`; skipped by the `[rbx, r12)` bounds check during region evacuation in `F1b`), so comparing two plain functions is one `cmp rax, rcx` instruction.
- **A closure** is a heap block of its descriptor pointer followed by its captured words. In `F1b`, `moves_blocks(t_fn) = true`, `regions.qdx`'s `copy_routine(t_fn)` checks `[rbx, r12)`, reads `block_size` and `scan_fn` dynamically from the descriptor at offset 0 (instead of a static `to_scan(type)`), copies the block to `r11`, and stores `scan_fn` into the forwarding scan table. `loop_regions` (`address_free`) treats closure-bearing `t_fn` values as potential heap references in `F1b`.
- **Worlds** refuse function values in components, as they refuse `bytes`, because components live in world stores rather than on the heap.

A call through a value passes the function value itself in a dedicated caller-saved register (`rax`), loads `entry` into `rcx`, and calls via `call rcx` (or `jmp rcx` in tail position). Named calls leave `rax` ignored by plain functions with zero thunks, keeping callee-cleanup stack arguments (`ret_removing_words`), ten value registers, and `stack.md` general tail calls unchanged.

## The compiler

Hashing runs once per build after checking/monomorphization (`instances.qdx`) and before IR lowering (`compiler/ir/lower.qdx`), using `std/crypto/blake3` (`H2`). A program that takes no function values hashes nothing.

Each function type `F` that a program reads with `function_at[F]` gets a table in read-only data of its functions' descriptors in ascending order of hash, so `function_at` is a bounds check and one load, and `case_count[F]()` is the table's length, known when the program is compiled. Tables are kept apart by signature, so a hash can never be decoded at an incompatible function type. A function in a table is kept by the build even when no other code names it, so a saved value of its type always loads.

`impl ... for function` in `core` covers every function type. The checker gives each of its functions a hidden type parameter in place of `function`, and a trait call on a function type is sent to that `impl` with the call's function type as the parameter, so each function type used gets its own copy, as any generic function does.

## The optimiser

qdx compiles the whole program and already copies each generic function for each set of types it is called with. A function whose function-typed parameter receives a known function or closure at a call is copied for that value in the same way, bounded cleanly across self recursion, mutual recursion and closure-constructing recursion (falling back to indirect calls if a recursion bound is exceeded). In specialised copies, calls become direct calls so inlining, unboxing and filling cells in place all apply, and closure captures are unboxed into extra parameters — so `items.mapped(|x| x + k)` and `entities.sorted_by(|e| w.get_pos(e).x)` execute with zero closure heap allocation. Only values chosen at run time remain indirect calls through their descriptor.

## Searching

A function used as a value is written by name, so `rg "score_of"` finds every place it is passed, and the parameter's type says what any value passed there must be. What a call through a parameter reaches is found by searching for the callers of the function that takes it. That is one step more than a direct call needs, and the reason a trait stays the form for behaviour that belongs to a type.

## The list of tests, the first user

`testing.md` uses function values to give the program's tests to `std/testing` as data. The built-in `program_tests()` stands for a list literal of records the compiler writes, `[test_case(name: "...", ..., run: some_test), ...]`, with `test_case` looked up from the file that calls it, as a list literal's names are, and `run_tests` walks it as an ordinary list. A `test_case` derives every trait from its fields, `run` included, so a list of tests can be compared, shown, encoded and kept in a map like any other data. Only function values (`F1a`), not closures, are needed for this, so `S1` lands right after `F1a`.

## Order of work

Each step ends with the full suite, `tasks -- bench`, `tasks -- compare` and a reseed. Changes to `compiler/codegen/emit.qdx` do not overlap with other backend changes.

0. **BLAKE3 (`H2`):** Implement `std/crypto/blake3` in `u32` (with BMI2 `rorx`) implementing `hasher`, verified against official BLAKE3 test vectors and benchmarked against `std/crypto/sha256`.
1. **Function values (`F1a`):** Add `fn(A) -> B` types, named function values (`self` family disambiguation by expected type), `checked.func` signature fields, `compiler/hash` (BLAKE3, De Bruijn checked-AST, Tarjan SCC + Weisfeiler-Lehman refinement + canonical tie-breaking, recursive type/`view`/`world` hashing), rodata descriptors, shared single blocks per hash, per-type hash tables, `rax`/`rcx` indirect calls and tail calls, the two primitives (`function_hash`, `function_at`), `core/function.qdx` + `decode_error.unknown_function`, whole-program `fold`/`build` expansion for `fn(A) -> B` (collapsing 0-capture arms), and known-function specialization. Document in `language.md`, `internals.md` and `library.md`.
2. **Closures (`F1b`):** Add `|a, b| ...` syntax (benchmarked with `docs/bench/`), positional captures (with 0-capture closures unified into `F1a`), heap closure blocks and descriptor-driven `copy`/`scan` in `compiler/codegen/regions.qdx`, closure capture unfolding in `fold`/`build` (with `closure#<hex>(...)` in `core/function.qdx`), deterministic closure-flow reachability checks for capture traits, and specialization with capture unboxing.
3. **The library:** `sorted_by`, `mapped` and the other higher-order functions taking caller choices, written with plain `fn(A) -> B` parameters where needed.

## Rejected

- **No traits on function values,** as in Go, where a function compares only with `nil`, Swift, where a function type cannot conform to a protocol, and Haskell, which has no `Eq` or `Show` for functions. Every record holding a function would lose its derived traits, so `test_case` could not derive them, breaking requirement 3.
- **Comparing by address,** as Rust compares function pointers and Java compares method references. Two identical functions can have different addresses and merged functions can share one, and addresses vary across builds, breaking requirements 4 and 5.
- **Identity by name,** as Erlang identifies an external fun by module, name and arity. It makes equal implementations unequal and lets saved values silently reload changed code, or risks collisions when names are stripped from `hash` yet exposed via `show`/`function_name()`.
- **Observable function or capture names (`function_name()`, `closure(limit: 3)`).** If two values compare `==` while printing different strings or breaking purity under renaming, referential transparency fails and `T1` test caching becomes unsound. Hash-based `fn#<hex>` and positional `closure#<hex>(...)` keep `a == b ==> g(a) == g(b)` exact.
- **Single-pass cycle hashing without partition refinement.** Hashing SCC members with internal calls simply dropped misidentifies asymmetric cycles (`a -> b -> c -> a` where `a` and `b` share local AST structure), producing wrong equality/order. Iterative Weisfeiler-Lehman refinement plus canonical tie-breaking fixes all cycles exactly.
- **Using SHA-256 for internal content hashing.** SHA-256 stays for internet compatibility (`M1`/`M2`) and benchmark baselines; BLAKE3's 7-round `u32` ARX is substantially faster in scalar code on short AST hashes and naturally parallelizes for `P11`.
- **Rust-style separate `Fn` generics (`F: fn(A) -> B`) or `: equatable` annotations on `fn(...)` fields.** Requiring callers or records to carry extra trait bounds pushes boilerplate onto every library signature and record declaration; whole-program closed-universe `fold`/`build` keeps `fn(A) -> B` as one clean type.
- **Compiler-known trait vtables.** Generating per-trait vtables in the compiler would couple the backend to `core`'s trait names; reusing `fold` and `build` with two primitives keeps every trait in `core`.
- **Representing every function value as a case of one union for calls,** which removes indirect calls via a `match` over all functions in the program. Call dispatch stays $O(1)$ via the descriptor, and specialisation removes the calls that matter.
- **Hashing the optimised code.** Inlining and copying would change a value's identity whenever the optimiser changes, breaking saved values across compiler updates.
- **Capturing names instead of values.** Values never change, so there is nothing a captured name could see that a captured value does not.
- **Calling a function value with a dot.** A dot call is found by the type of the value before it, and a second meaning would make every dot call ambiguous.

## Sources

- BLAKE3 cryptographic hash specification (7-round ARX compression, chunk/parent tree mode): <https://github.com/BLAKE3-team/BLAKE3-specs/blob/master/blake3.pdf>
- Unison, content-addressed AST definitions, De Bruijn hashing, and strongly connected component (`hashComponents`) canonicalisation: <https://www.unison-lang.org/docs/the-big-idea/>
- Erlang, external fun identity and module code hash verification: <https://www.erlang.org/doc/system/eff_guide_functions.html>, <https://www.erlang.org/doc/apps/erts/erlang.html#fun_info/2>
- Rust's function pointer types and `Fn` traits, plus `unpredictable_function_pointer_comparisons`: <https://doc.rust-lang.org/std/primitive.fn.html>
- Go's rule that function values compare only with `nil`: <https://go.dev/ref/spec#Comparison_operators>
- Zig's `builtin.test_functions` and `std.builtin.TestFn`: `lib/std/builtin.zig`, `lib/compiler/test_runner.zig`.
- Go's generated `_testmain.go`: `src/cmd/go/internal/load/test.go`.
- Reynolds, Definitional interpreters for higher-order programming languages, 1972.
- Weeks, Whole-program compilation in MLton, 2006.
