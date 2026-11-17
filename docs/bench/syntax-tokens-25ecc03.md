# Syntax Token, Boilerplate & LLM Benchmark (`bbb810f` → `25ecc03`)

Compares the pre-overhaul syntax baseline at commit `bbb810f` (`16 November 2026`) against `qdx` at commit `25ecc03` (`18 November 2026`). Covers four layers:

1. **Language Feature Audit:** Which target syntax changes landed vs were rejected or changed.
2. **Curated 8-Task Static Size Comparison (`t1`–`t8`):** Source bytes, lexical tokens, and word-piece counts.
3. **Repository-Wide Boilerplate Elimination:** Pattern counts across all tracked `.qdx` code in `bbb810f` vs `25ecc03`.
4. **Live `opencode` DeepSeek V4.1 Flash Evaluations:** 1-to-1 reruns on `t1`–`t8` AND a new 8-task harder algorithmic suite (`c1`–`c8`), each compiled and verified against its own era's compiler and `std`.

## Method

- **Static Counting:** Measures raw source bytes, lexical tokens, word pieces (identifiers split at `_`, words and punctuation inside string literals, `3` pieces per character literal), and longest closing bracket run (`longest_close`). Verified against the `bbb810f` baseline (`4,460 B / 1,377 tokens / 1,550 pieces` before changes; `3,531 B / 1,133 tokens / 1,270 pieces` target).
- **LLM Harness:** `opencode run --pure -m opencode-go/deepseek-v4.1-flash --variant max --format json` (`OpenCode 1.19.3`, `OPENCODE_DISABLE_CLAUDE_CODE=1`, isolated empty directory with `bash`, `edit`, `webfetch`, and external-directory permissions denied), attaching each commit's 7 documentation pages (`start`, `language`, `library`, `patterns`, `differences`, `errors`, `engine` from `docs/content/`).
  - *Multi-step note:* Because read/search tools (`glob`/`grep`/`read`) inside the local doc attachment were permitted, several `bbb810f` runs used multiple `step_finish` rounds. All live tables report **total tokens summed across all steps** (alongside final-step-only totals from the original baseline).
- **Compiler & Runtime Grading:** `bbb810f` solutions were compiled with `git show bbb810f:bootstrap/qdx` + `bbb810f:std/*.qdx`; `25ecc03` solutions were compiled with `./bootstrap/qdx build`. Every binary was executed and checked for exact stdout equality.

## 1. Feature Landing vs Target Assumptions

| Proposed feature | Status at `25ecc03` | Notes |
| --- | --- | --- |
| Character literals (`'a'`, `'\n'`) | **Landed** | Type `int`; `120` uses across today's `.qdx` files |
| `const` declarations | **Landed** | Compile-time `int`/`bool`/`bytes` (+ `embed`); `283` uses today |
| `++` concatenation | **Landed** | Works on `bytes` and `list[T]`; `concat*` removed |
| Built-in `list[T]`, `[...]`, `[]`, `len` | **Landed** | Also replaces generated per-world change/part lists |
| List `match` patterns (`[]`, `[head, ..tail]`) | **Not adopted** | Kept explicit `nil()` and `cons(head, tail)` in `match` |
| `_` in `match` patterns | **Landed** | Ignores unused case fields (`8` uses across today's repo) |
| Field shorthand (`position(x, y: 0)`) | **Not adopted** | Explicit `field: value` remains mandatory everywhere |

Additions beyond the original syntax target: `std/maybe.qdx` (`maybe[T]` with `missing()` / `found(value)`), `map[K, V]`, unary `-`, bitwise operators (`&`, `|`, `^`, `~`, `<<`, `>>`, `>>>`), `0x...` hex literals, structural `==` / `<` on `bytes`/records/unions/lists/worlds, directory modules (`@path`, `pub`), `opaque` types, `embed`, and inline `test` declarations.

## 2. Curated 8-Task Static Size Comparison (`t1`–`t8`)

All `25ecc03` versions compile and produce exact expected stdout (`8/8` passing):

| Task | Baseline `bbb810f` (`pieces`) | Syntax target (`pieces`) | `25ecc03` real syntax (`pieces`) | Bytes (`bbb810f` → `25ecc03`) | Tokens (`bbb810f` → `25ecc03`) | Δ Pieces (`25ecc03` vs `bbb810f`) | Δ vs target |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `t1_fizzbuzz` | 118 | 115 | 115 | 308 → 302 | 107 → 104 | **-2.5%** | 0 |
| `t2_reverse_words` | 62 | 52 | 52 | 176 → 142 | 51 → 37 | **-16.1%** | 0 |
| `t3_sum_list` | 130 | 75 | 76 | 366 → 200 | 117 → 71 | **-41.5%** | +1 |
| `t4_max_of_csv` | 145 | 121 | 122 | 424 → 342 | 120 → 98 | **-15.9%** | +1 |
| `t5_tree` | 230 | 213 | 221 | 652 → 635 | 219 → 210 | **-3.9%** | +8 |
| `t6_count_byte` | 128 | 114 | 114 | 381 → 339 | 114 → 100 | **-10.9%** | 0 |
| `t7_world_movers` | 536 | 442 | 446 | 1,562 → 1,221 | 480 → 412 | **-16.8%** | +4 |
| `t8_first_even` *(custom `maybe_int`)* | 201 | 138 | 139 | 591 → 399 | 169 → 116 | **-30.8%** | +1 |
| `t8_first_even` *(`std` `maybe[int]`)* | 201 | 138 | **120** | 591 → 344 | 169 → 105 | **-40.3%** | **-18** |
| **Total (custom `maybe_int`)** | **1,550** | **1,270 (-18.1%)** | **1,285** | **4,460 → 3,580 (-19.7%)** | **1,377 → 1,148 (-16.6%)** | **-17.1%** | **+15** |
| **Total (`std` `maybe[int]`)** | **1,550** | **1,270 (-18.1%)** | **1,266** | **4,460 → 3,525 (-21.0%)** | **1,377 → 1,137 (-17.4%)** | **-18.3%** | **-4** |

- Omitting field shorthand adds **`+12`** pieces (`+8` in `t5`, `+4` in `t7`), and omitting `[head, ..tail]` list patterns adds **`+3`** (`+1` each in `t3`, `t4`, `t8`). Using `std/maybe.qdx` saves **`19`** pieces on `t8` alone, bringing the total to **`1,266` (-18.3%)**.

## 3. Repository-Wide Pattern & Boilerplate Comparison

At `bbb810f`: `191` tracked `.qdx` files (`6,769` lines across `build.qdx`, `compiler/`, `engine/`, `examples/`, `std/`, `tests/`). At `25ecc03` (language tests migrated into `.case` specs and inline `test` blocks): `65` tracked `.qdx` files (`13,041` lines across `compiler/`, `engine/`, `examples/`, `std/`, `tasks/`):

| Pattern | Baseline `bbb810f` | `25ecc03` (`13,041` lines) | Change |
| --- | --- | --- | --- |
| `*_cons(head:` constructions | 198 *(regex: 226)* | **0** | Eliminated (-100%) |
| `*_nil()` constructions | 285 | **0** | Eliminated (-100%) |
| `concat` / `concat3` / `concat4` / `concat5` calls | 225 *(regex: 220)* | **0** | Eliminated (-100%) |
| Constants written as `fn name() -> int { N }` | 126 | **0** *(now `283` `const` decls)* | Eliminated (-100%) |
| Hand-written list unions | 23 | **0** *(only `list[T]` in prelude)* | Eliminated (-100%) |
| `x: x` field inits (`field: field`) | 120 *(regex: 166; ~2.45 / 100 lines)* | **519** *(~3.98 / 100 lines)* | Kept explicit |
| Longest run of closing brackets (`) ] }`) | 38 *(reported)* / 14 *(`check_types.qdx:95`)* | **8** *(`compiler/check/check.qdx:196`)* | Heavily flattened |

All `857` boilerplate `_cons`/`_nil`/`concat*`/fn-constant/list-union sites recorded at `bbb810f` are gone (`0` remaining).

## 4. Live DeepSeek V4.1 Flash Rerun on Original Tasks (`t1`–`t8`)

Running the same 8 original task prompts (`t1`–`t8`) on `25ecc03` docs vs `bbb810f`:

| Task | `bbb810f` Result (steps) | `25ecc03` Result (steps) | Output Tokens (`bbb810f` → `25ecc03`) | Reasoning Tokens (`bbb810f` → `25ecc03`) | Solution Pieces (`bbb810f` → `25ecc03`) |
| --- | --- | --- | --- | --- | --- |
| `t1_fizzbuzz` | PASS (1) | PASS (1) | 154 → 139 (-9.7%) | 564 → 322 | 123 → 117 |
| `t2_reverse_words` | PASS *(rerun)* (2) | PASS (2) | 203 → 208 *(last: 131→139)* | 1,359 → 2,013 *(last: 509→1,882)* | 136 → 141 |
| `t3_sum_list` | PASS (1) | PASS (1) | 143 → 129 (-9.8%) | 389 → 398 | 136 → 127 |
| `t4_max_of_csv` | PASS (1) | PASS (1) | 171 → 213 (+24.6%) | 1,266 → 1,830 | 163 → 202 |
| `t5_tree` | WRONG OUTPUT (1) | **PASS** (1) | 275 → 239 (-13.1%) | 2,177 → 2,810 | 253 → 250 |
| `t6_count_byte` | PASS (1) | PASS (1) | 122 → 121 (-0.8%) | 402 → 389 | 111 → 114 |
| `t7_world_movers` | PASS (1) | PASS (1) | 595 → 451 (**-24.2%**) | 3,641 → 3,581 | 564 → 465 |
| `t8_first_even` | PASS (3) | PASS (1) | 356 → 154 *(last: 261→154)* | 1,647 → 1,044 *(last: 866→1,044)* | 227 → 147 |
| **Total (all steps)** | **7/8 PASS** (11) | **8/8 PASS** (9) | **2,019 → 1,654 (-18.1%)** | **11,445 → 12,387 (+8.2%)** | **1,713 → 1,563 (-8.8%)** |
| **Total (final step)** | **7/8 PASS** | **8/8 PASS** | **1,852 → 1,585 (-14.4%)** | **9,814 → 12,256 (+24.9%)** | **5,474 B → 4,673 B (-14.6%)** |

Notable on `25ecc03`: **`8/8` passed cleanly on the first run**, raw ASCII constants (`97`, `44`, `32`) and `concat*` vanished completely, and `t7_world_movers` / `t8_first_even` dropped `24%–41%` in final output tokens—even though the old `t3`/`t8` prompt wording still explicitly asked for a custom list/union.

## 5. Live DeepSeek V4.1 Flash Benchmark on Complex Tasks (`c1`–`c8`)

To stress generics, structural equality, `map[K, V]`, bitwise arithmetic, deep recursion, AST manipulation, and multi-component `world` rollbacks, we ran 8 larger algorithmic tasks against both `bbb810f` and `25ecc03` docs (using identical prompts and verifying each binary with its own commit's compiler):

| Task | Description | `bbb810f` Pass (steps) | `25ecc03` Pass (steps) | Output Tokens (`bbb810f` → `25ecc03`) | Reasoning Tokens (`bbb810f` → `25ecc03`) | Generated Bytes (`bbb810f` → `25ecc03`) | Generated Pieces (`bbb810f` → `25ecc03`) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `c1_expr_eval` | Recursive-descent parser & evaluator | PASS (1) | PASS (1) | 1,493 → 1,174 (**-21.4%**) | 22,483 → 14,242 (**-36.7%**) | 4,891 → 3,566 (-27.1%) | 1,333 → 1,150 (-13.7%) |
| `c2_groupby_leaderboard` | Parse, group-sum & multi-key sort | PASS (4) | PASS (**1**) | 1,304 → 571 (**-56.2%**) | 20,013 → 15,777 (**-21.2%**) | 2,240 → 1,829 (-18.3%) | 686 → 601 (-12.4%) |
| `c3_structural_set` | Deduplicate & intersect `union` values | PASS (2) | PASS (**1**) | 1,210 → 517 (**-57.3%**) | 12,894 → 7,445 (**-42.3%**) | 3,398 → 1,543 (-54.6%) | 962 → 544 (**-43.5%**) |
| `c4_crc32_hex` | Tableless IEEE CRC-32 + lowercase hex | PASS (2) | PASS (**1**) | 519 → 239 (**-53.9%**) | 15,390 → 12,659 (**-17.7%**) | 1,278 → 586 (-54.1%) | 396 → 195 (**-50.8%**) |
| `c5_grid_bfs` | 7×7 detour maze shortest path (BFS) | PASS (1) | PASS (1) | 762 → 575 (**-24.5%**) | 12,560 → 17,875 (+42.3%) | 2,257 → 1,827 (-19.1%) | 727 → 594 (-18.3%) |
| `c6_symbolic_deriv` | Symbolic d/dx, simplify & node count | PASS (1) | PASS (1) | 977 → 1,031 (+5.5%) | 9,941 → 25,437 (+155.9%) | 3,213 → 3,168 (-1.4%) | 999 → 1,068 (+6.9%) |
| `c7_rbtree_balance` | LLRB insert + invariant verification | PASS (1) | PASS (1) | 1,664 → 1,164 (**-30.0%**) | 21,221 → 29,086 (+37.1%) | 5,290 → 4,145 (-21.6%) | 1,454 → 1,201 (-17.4%) |
| `c8_world_rollback_sim` | 3-comp `world`, destroy, `remove_vel`, `restore` | PASS (1) | PASS (1) | 1,311 → 990 (**-24.5%**) | 24,297 → 24,329 (+0.1%) | 3,805 → 2,714 (-28.7%) | 1,243 → 940 (-24.4%) |
| **Total (all steps)** | **8 hard algorithms** | **8/8** (13) | **8/8** (**8**) | **9,240 → 6,261 (-32.2%)** | **138,799 → 146,850 (+5.8%)** | **26,372 B → 19,378 B (-26.5%)** | **7,800 → 6,293 (-19.3%)** |
| **Total (final step)** | **8 hard algorithms** | **8/8** | **8/8** | **8,408 → 6,261 (-25.5%)** | **106,171 → 146,850 (+38.3%)** | **864 lines → 689 lines (-20.3%)** | **`$0.1259` → `$0.1484` total cost** |

## Key Findings

1. **Both eras pass 8/8 hard algorithms on the first compile — zero syntax errors or hallucinations:** Even on 100–180 line tasks (`c1`, `c7`, `c8`), `qdx`'s compact, complete 7-page doc set enabled 100% zero-shot compilation and correctness on both `bbb810f` and `25ecc03`.
2. **Expressiveness features cut LLM code output by ~32% and removed doc-hunting retries:**
   - Every `25ecc03` task solved cleanly in **1 single step** (`8` steps total vs `13` on `bbb810f`, where `c2` needed `4` steps grepping `docs/` for `bytes_cons`/`lines`).
   - Output tokens fell by **`-32.2%` overall (`9,240 → 6,261`)**, with **`>53%`** drops wherever `map[bytes, int]` (`c2`: `-56.2%`), structural `==`/`has_item`/`list[shape]` (`c3`: `-57.3%`), or bitwise ops + `0x...` + `hex_of`/`big_endian` (`c4`: `-53.9%`, `47 → 21` lines) eliminated manual workarounds.
   - Code size dropped **`-26.5%` in bytes** (`26,372 → 19,378`) and **`-19.3%` in word pieces** (`7,800 → 6,293`).
3. **Reasoning & input-context trade-off:**
   - Where `bbb810f` lacked primitives (`c1`, `c2`, `c3`, `c4`), `25ecc03` also cut reasoning tokens substantially (**`-17.7%` to `-42.3%`**) by removing manual ASCII tables, linked-list equality, and arithmetic XOR loops.
   - Across all 8 tasks, total reasoning tokens were `+5.8%` higher on `25ecc03` (`138,799 → 146,850`) and total cost `+17.9%` (`$0.1259` → `$0.1484`), driven by deeper reasoning on `c5`/`c6`/`c7` alongside a **~60% larger documentation attachment** (`~29.4k → ~47.0k` input tokens due to modules, `opaque`, `embed`, `test`, bit ops, `map`, and `maybe`, whereas `bbb810f` also hit prompt cache on multi-step retries in `c2`–`c4`).
4. **Targeted ergonomics held up:** Across both `t1`–`t8` and `c1`–`c8`, keeping `nil()`/`cons(head, tail)` and explicit `field: value` never caused a single compilation or logic failure while saving `857` historical boilerplate patterns across the repository.
