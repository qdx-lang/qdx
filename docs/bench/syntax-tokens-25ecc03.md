# Syntax size and LLM benchmark (`bbb810f` → `25ecc03`)

This report compares the syntax as it stood before the overhaul, at commit `bbb810f` (16 November 2026), with commit `25ecc03` (18 November 2026), in four parts.

1. Which planned syntax changes landed, and which were dropped or changed.
2. Source bytes, lexical tokens and word pieces for 8 fixed tasks (`t1`–`t8`).
3. Boilerplate pattern counts over all tracked `.qdx` code at both commits.
4. Runs of DeepSeek V4.1 Flash through `opencode`, repeating the `t1`–`t8` prompts and adding 8 harder tasks (`c1`–`c8`), with each answer compiled and checked against the compiler and `std` of its own commit.

## Method

### Static counts

The counter measures source bytes, lexical tokens, word pieces and the longest run of closing brackets (`longest_close`). For word pieces, identifiers are split at `_`, words and punctuation inside string literals count separately, and each character literal counts as `3` pieces. Checked against the `bbb810f` baseline, it gave `4,460 B / 1,377 tokens / 1,550 pieces` before the changes, against a target of `3,531 B / 1,133 tokens / 1,270 pieces`.

### LLM harness

Each run used `opencode run --pure -m opencode-go/deepseek-v4.1-flash --variant max --format json` (`OpenCode 1.19.3`, `OPENCODE_DISABLE_CLAUDE_CODE=1`) in an empty directory, with the `bash`, `edit`, `webfetch` and external-directory permissions denied. It attached that commit's 7 pages from `docs/content/`, which are `start`, `language`, `library`, `patterns`, `differences`, `errors` and `engine`.

Because the model could still use `glob`, `grep` and `read` on the attached docs, several `bbb810f` runs took more than one `step_finish` round. The live tables therefore sum tokens over all steps, and show the final-step totals from the original baseline next to them.

### Grading

`bbb810f` answers were compiled with `git show bbb810f:bootstrap/qdx` and `bbb810f:std/*.qdx`, and `25ecc03` answers with `./bootstrap/qdx build`. Every binary was then run and its stdout compared exactly.

## 1. Planned features and what landed

| Proposed feature | Status at `25ecc03` | Notes |
| --- | --- | --- |
| Character literals (`'a'`, `'\n'`) | **Landed** | Type `int`; `120` uses across today's `.qdx` files |
| `const` declarations | **Landed** | Compile-time `int`/`bool`/`bytes` (+ `embed`); `283` uses today |
| `++` concatenation | **Landed** | Works on `bytes` and `list[T]`; `concat*` removed |
| Built-in `list[T]`, `[...]`, `[]`, `len` | **Landed** | Also replaces generated per-world change/part lists |
| List `match` patterns (`[]`, `[head, ..tail]`) | **Not adopted** | Kept explicit `nil()` and `cons(head, tail)` in `match` |
| `_` in `match` patterns | **Landed** | Ignores unused case fields (`8` uses across today's repo) |
| Field shorthand (`position(x, y: 0)`) | **Not adopted** | Explicit `field: value` remains mandatory everywhere |

Several features landed that the original syntax target did not include.

- `std/maybe.qdx`, with `maybe[T]`, `missing()` and `found(value)`
- `map[K, V]`
- unary `-`, the bitwise operators `&`, `|`, `^`, `~`, `<<`, `>>` and `>>>`, and `0x...` hex literals
- structural `==` and `<` on `bytes`, records, unions, lists and worlds
- directory modules with `@path` and `pub`, and `opaque` types
- `embed` and inline `test` declarations

## 2. Static size of 8 tasks (`t1`–`t8`)

All `25ecc03` versions compile and print the expected stdout (`8/8`).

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

Leaving out field shorthand costs `+12` pieces (`+8` in `t5` and `+4` in `t7`), and leaving out `[head, ..tail]` list patterns costs another `+3` (`+1` each in `t3`, `t4` and `t8`). Using `std/maybe.qdx` saves `19` pieces on `t8`, which brings the total down to `1,266` (-18.3%).

## 3. Boilerplate across the repository

At `bbb810f` the repository held `191` tracked `.qdx` files with `6,769` lines, spread over `build.qdx`, `compiler/`, `engine/`, `examples/`, `std/` and `tests/`. By `25ecc03` the language tests had moved into `.case` specs and inline `test` blocks, leaving `65` tracked `.qdx` files with `13,041` lines in `compiler/`, `engine/`, `examples/`, `std/` and `tasks/`.

| Pattern | Baseline `bbb810f` | `25ecc03` (`13,041` lines) | Change |
| --- | --- | --- | --- |
| `*_cons(head:` constructions | 198 *(regex: 226)* | **0** | Eliminated (-100%) |
| `*_nil()` constructions | 285 | **0** | Eliminated (-100%) |
| `concat` / `concat3` / `concat4` / `concat5` calls | 225 *(regex: 220)* | **0** | Eliminated (-100%) |
| Constants written as `fn name() -> int { N }` | 126 | **0** *(now `283` `const` decls)* | Eliminated (-100%) |
| Hand-written list unions | 23 | **0** *(only `list[T]` in prelude)* | Eliminated (-100%) |
| `x: x` field inits (`field: field`) | 120 *(regex: 166; ~2.45 / 100 lines)* | **519** *(~3.98 / 100 lines)* | Kept explicit |
| Longest run of closing brackets (`) ] }`) | 38 *(reported)* / 14 *(`check_types.qdx:95`)* | **8** *(`compiler/check/check.qdx:196`)* | Shorter |

None of the `857` `_cons`, `_nil`, `concat*`, function-constant and list-union sites counted at `bbb810f` remain.

## 4. DeepSeek V4.1 Flash on the original tasks (`t1`–`t8`)

The same 8 prompts ran with the `bbb810f` docs and with the `25ecc03` docs.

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

On `25ecc03` all 8 tasks passed on the first run, with no raw ASCII codes (`97`, `44`, `32`) and no `concat*` anywhere in the answers, and final output tokens fell by 24% for `t7_world_movers` and by 41% for `t8_first_even`. That happened even though the `t3` and `t8` prompts still asked for a custom list or union, as they had at `bbb810f`.

## 5. DeepSeek V4.1 Flash on harder tasks (`c1`–`c8`)

These 8 larger tasks exercise generics, structural equality, `map[K, V]`, bitwise arithmetic, deep recursion, syntax tree rewriting, and `world` rollback across several components. Each ran with the same prompt against both the `bbb810f` and the `25ecc03` docs, and each binary was checked with its own commit's compiler.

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

## Findings

1. Both commits pass all 8 harder tasks (`c1`–`c8`), including the 100 to 180 line ones (`c1`, `c7` and `c8`), with the 7 doc pages as the only reference.
2. On `25ecc03` the model writes less code and no longer needs extra doc searches.
   - Every task finished in a single step, `8` in total against `13` on `bbb810f`, where `c2` alone took `4` steps grepping `docs/` for `bytes_cons` and `lines`.
   - Output tokens fell 32.2% overall (`9,240 → 6,261`), and by more than 53% wherever a built-in feature replaced a workaround. That was `map[bytes, int]` in `c2` (-56.2%), structural `==` with `has_item` and `list[shape]` in `c3` (-57.3%), and the bitwise operators with `0x...`, `hex_of` and `big_endian` in `c4` (-53.9%, `47 → 21` lines).
   - Code size fell 26.5% in bytes (`26,372 → 19,378`) and 19.3% in word pieces (`7,800 → 6,293`).
3. Reasoning tokens and input size moved in both directions.
   - On `c1` to `c4`, where `bbb810f` lacked a feature the task needed, `25ecc03` also used 17.7% to 42.3% fewer reasoning tokens, because the model no longer had to write ASCII tables, linked-list equality or XOR by arithmetic.
   - Across all 8 tasks, though, `25ecc03` used 5.8% more reasoning tokens (`138,799 → 146,850`) and cost 17.9% more (`$0.1259` → `$0.1484`). Part of that came from longer reasoning on `c5`, `c6` and `c7`, and part from a doc attachment about 60% larger (`~29.4k → ~47.0k` input tokens) now that the pages cover modules, `opaque`, `embed`, `test`, bit operators, `map` and `maybe`. The `bbb810f` retries on `c2` to `c4` also benefited from the prompt cache.
4. Leaving out list patterns and field shorthand, so that code keeps `nil()`, `cons(head, tail)` and explicit `field: value`, caused no compile or output failure in either `t1`–`t8` or `c1`–`c8`.
