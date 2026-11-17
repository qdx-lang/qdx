# Equality

Status: steps 1 to 3 of the order of work are built, 17 November 2026, and documented under `docs/content/`. Step 4, `==` on world versions, is not. `testing.md` depends on it: a test's claim can show where two values differ only if `==` works on them.

## Requirements

In order of importance, as set by the owner:

1. **Practical.** `==` works on the values people compare in everyday code, and gives the answer they mean.
2. **Suited to agents.** Mistakes are caught when compiling, with a message that names the fix, and the meaning of `==` for a type can be read where the type is declared.
3. **Few tokens.** Nothing is written for the common case.

The cost of building it comes after these. The language's existing rules still hold: values never change, one form for each construct, no number picked by feel, rules enforced by the compiler.

## Where qdx stands

- `==` and `!=` work on `int`, `bool`, `entity` and `bytes`. They are refused for records, unions, lists and worlds.
- The refusal comes from the first compiler, where `==` compared machine words. On a record that word is an address, so a plain `==` would have compared addresses. It was never revisited, and no reason for it is recorded.
- The library works around it by hand: `same_texts` in `std/list.qdx` compares two lists of bytes.
- `std/map.qdx` is a balanced tree, and its shape depends on insertion order. `with_entry(with_entry(e, 1, 10), 2, 20)` has root 1 and `with_entry(with_entry(e, 2, 20), 1, 10)` has root 2. The two maps hold the same entries.

## What other languages do

| Language | Plain data | Collections with an invariant | Generic code | Lesson |
| --- | --- | --- | --- | --- |
| OCaml | Structural `=` on everything | Structural too, which is wrong for `Map` and `Set`. `Map.equal` exists for that reason. | No constraint. `=` raises at runtime on functions. | Jane Street's Base hides polymorphic `=` and compare, because they work on the raw representation and ignore the types. |
| Haskell | `deriving Eq`, opt-in per type | `Data.Map` hides its constructors, and its `Eq` compares the ascending entry lists | `Eq a =>` in the signature | Equality of meaning goes with a hidden representation. |
| Rust | `#[derive(PartialEq)]`, opt-in | A hand-written `PartialEq` over the entries | A trait bound | Opt-in costs a line on every type. |
| Swift | `Equatable` is synthesised when declared and every member conforms (SE-0185) | Written by hand | A protocol constraint | Synthesis was adopted to remove boilerplate, and was received very positively. |
| Elm | Structural `==` | `Dict` is opaque, and the runtime special-cases its `==` to compare contents | No constraint. `==` on functions fails at runtime. | A planned `eq` constraint exists to remove that runtime failure. |
| Roc | Structural `==` for records and tags with nothing written | Opaque types get no `Eq` by default. They declare a derived or a custom one. `Dict` and `Set` compare by contents. | `where a implements Eq` when annotated | The closest match to qdx: structural by default, and meaning-equality only behind an opaque type. A bug with nested `Set` comparison shows that the special cases must be done generally. |
| Gleam | Structural `==` on any type, with both sides of one type | Built-in | Not needed | Immutable values are what make universal structural equality safe. |
| Go | `==` on comparable types | Not available for maps and slices | `comparable` | Go 1.20 relaxed `comparable` to include interfaces, so satisfying it no longer guarantees `==` cannot panic. |
| Scala 3 | Universal equality | Written by hand | `CanEqual`, opt-in | Comparing values of unrelated types was the problem. qdx already rejects that. |
| MoonBit | `derive(Eq)` per type | Written by hand | Trait bound | Opt-in derivation in a language that presents itself as designed for AI. |

Research on equality and abstraction:

- **Polymorphic equality breaks representation independence.** Work on parametricity treats Standard ML's polymorphic equality as the standard example: it inspects representations, so two implementations of one abstract type can be told apart (Neis, Dreyer and Rossberg; the Princeton report on type analysis). Every language above that compares a map by its contents also hides the map's representation.
- **Equality of meaning obliges every function to respect it.** Quotient Haskell (Hewer and Hutton, 2024) lets a type declare extra equalities, and checks with an SMT solver that each function gives equal results for equal inputs. Without that check, `a == b` could hold while `f(a) != f(b)`. In qdx, `map_height` is such an `f` today: equal maps can have different heights.
- **Canonical representations make structure equal meaning.** Uniquely represented data structures (Blelloch, Golovin and Vassilevska; Golovin's thesis) store each logical state as exactly one machine state. This works for specific structures, at a cost in time or randomness. It is not a general rule a language can enforce.

Research on agents:

- **Type definitions are the context that matters most.** In Statically Contextualizing LLMs with Typed Holes (OOPSLA 2024), type definitions were the most useful context given to the model, and without them models invented data types. A type's equality should therefore be readable on the type's declaration.
- **Agents spend their tokens on repeated errors.** In The Best Programming Language for Tokenmaxxing (Wu, Anderson and Guha, 2026), output tokens depended strongly on the language, and agents repeated the same compile error. In OCaml, 92% of failed attempts were compile errors. Type-constrained decoding (Mündler et al., PLDI 2025) more than halved compile errors by using the type system. Refusals cost less when they come at compile time and name their fix, and a runtime failure of `==`, as in Go, Elm or OCaml, is the expensive kind.
- **Fewer written tokens help, but less than the agent loop does.** A grammar trimmed for models (SimPy, 2024) saved 10% to 13.5% of tokens at equal accuracy. Removing a required line from every type is worth having, but removing failures and retries is worth more.
- **No study isolates equality mistakes in generated code.** The best-known taxonomy of bugs in LLM-generated code (Tambon et al.) has no equality category. This design rests on the language precedents and the general findings above, not on a direct measurement.

Research on deterministic games:

- **Lockstep and rollback games check determinism by comparing state every tick.** Within one machine they compare whole states, and across machines they compare state hashes. When a hash differs, comparing subsystem hashes locates the subsystem that diverged first.

## The core finding

Two meanings of `==` exist for a compound value: the same layout, or the same value as the type intends. They agree for plain data and differ for any type with an invariant and several valid layouts, such as a balanced map.

Every mature language that compares collections by meaning does two things together.
- **It hides the representation**, so code outside the type cannot tell two equal values apart.
- **It declares the type's equality** in one place.

Doing only one of the two fails:
- **Hiding without declaring:** no `==`, or a wrong one, for the types that need it most.
- **Declaring without hiding:** `a == b` while `map_height(a) != map_height(b)`. This breaks the substitution that people and agents both use when they reason about code.

## Decisions

### D1. Plain types are compared by structure, with nothing written (requirements 1 and 3)

A record, a union and `list[T]` have `==` and `!=` when every field type has them. Two values are equal when they are the same case and their fields are equal in declared order. This is the Gleam and Roc default, and it needs no per-type line, unlike Rust, Swift's declaration or MoonBit's `derive`.

- **Unrelated types:** both sides must have the same type, as now, so the problem Scala 3 had to retrofit cannot arise.
- **No NaN:** qdx has no floating-point type, so every `==` is reflexive. Roc has to exclude its float types; qdx has nothing to exclude.

### D2. An opaque type hides its representation (requirements 1 and 2)

A union or record declared `pub opaque` is public, but its cases and fields are not. Other directories can name the type, pass it on and call the functions its directory makes `pub`. They cannot make its cases, read its fields or `match` on it.

```text
pub opaque union map[K, V] ordered as map_entries {
  map_leaf(),
  map_node(key: K, value: V, height: int, left: map[K, V], right: map[K, V])
}
```

As built, the empty case is the private `map_leaf()`, and `empty_map` is a `pub` generic function that returns it. Programs start a map the way they did before.

This also enforces the rule the library page states today only in words: "Build `map_node` values only through `with_entry`."

### D3. An opaque type states its equality on its declaration (requirements 1, 2 and 3)

- **`compared as f`:** `a == b` means `f(a) == f(b)`. `f` is a function of the same directory with one parameter of the type. Its result type must itself have `==`. For `map`, `map_entries` gives the entries in key order.
- **No clause:** the type has no `==`, and comparing it is refused with a message naming the fix:

  ```text
  values of type 'map' cannot be compared: it is opaque and its directory gives no 'compared as'
  ```

Silent wrong equality is worse than a missing one, which is why there is no default (the Roc choice). The equality is declared on the type itself, where an agent reads it, not in an instance elsewhere.

Inside the directory, the representation is visible and `==` still means the declared equality. A function there that looks at the representation, such as `map_height`, either stays private, or it is public and documented as an observation of the representation. Making it public is a choice its directory makes and its tests cover. Quotient Haskell checks this obligation with an SMT solver. qdx confines it to one directory instead.

### D4. Generic code states the requirement (requirements 2 and 3)

- **The constraint:** `T: equatable` allows `==` and `!=` on `T`. `T: ordered` implies `T: equatable`.
- **At each call:** the type argument must have `==`. A missing constraint inside a generic body is refused with `declare it as 'T: equatable'`, as `ordered` is today.
- **`has_item`** changes from `T: ordered` to `T: equatable`, which is what it actually needs.

The requirement belongs in the signature, because a qdx signature always states everything about a function, and `ordered` already works this way. Haskell, Rust, Swift, Go and an annotated Roc function all write it. The cost is a few tokens on the generic functions that compare, which are few. The gain is an error in the generic body that names its fix, not a failure at a distant call. It also keeps function values, an undecided feature, from making `==` fail at runtime later: a function type is simply not `equatable`.

### D5. Ordering follows equality (requirements 1 and 2)

`ordered` is already a word of the language, so a reader who sees `==` work on a record will expect `<` and `sorted` to follow the same rules. The codebase already orders a plain union by hand: `values_order` in `compiler/check/consts.qdx`.

- **Plain types.** A record, a union or a list is ordered when every field type is ordered.
  - **Records** compare field by field in declared order.
  - **Unions** compare by case in declared order, then field by field.
  - **Lists** compare item by item, and a shorter list that starts the longer one comes first, the rule bytes already follow.

  Rust's and Haskell's derived ordering and MoonBit's `derive(Compare)` use the same rules.
- **Opaque types.** `ordered as f` on the declaration, in place of `compared as f`: `a == b` means `f(a) == f(b)` and `a < b` means `f(a) < f(b)`. A type gives at most one of the two clauses. One function then decides both `==` and `<`, so they can never disagree, with no rule needed to keep them in step. Without `ordered as`, the type is not ordered.
- **`bool` stays unordered.** A union with a `bool` field, such as the compiler's `const_value`, is therefore not ordered, and `values_order` stays written by hand.

### D6. The words (requirement 2)

Each new word was chosen so that a reader who has never seen qdx can guess its meaning from the word alone, using a word the language already has where one exists.

| Word | What a new reader guesses | Why this word |
| --- | --- | --- |
| `opaque` in `pub opaque union` | Public, but its inside cannot be seen | The standard term for exactly this in C, OCaml, Roc and Elm. `sealed` means "no subtypes elsewhere" in Kotlin and C#, and `abstract` means "cannot be made" in object-oriented languages. Both would be guessed wrong. |
| `compared as f` | Values are compared as `f` of them | Plain English, in the form of the existing `keeps 8`. |
| `ordered as f` | Values are ordered as `f` of them | Reuses `ordered`, which the language already has. |
| `equatable` in `T: equatable` | `T` can be checked for equality | An adjective, like `ordered`. `T: equal` reads as "T is equal" to something. `comparable` means `==` in Go but ordering in Java, so either guess would sometimes be wrong. |

`opaque` applies to records as well as unions: an opaque record hides its fields. A reader who sees one form will expect the other.

### D7. Reports use the same declaration (requirements 2 and 3)

The print routines that test reports need (see `testing.md`) follow equality:
- A plain type prints in qdx syntax.
- An opaque type with `compared as f` prints as `f` of its value.
- An opaque type without it prints its type name and nothing more.

A failing claim on two maps therefore prints entries and the first entry that differs, not two trees. One clause on the type decides both how its values compare and how they are shown.

### D8. Worlds are compared by contents; entities by handle (requirement 1)

- **World versions.** `==` on two versions of world types that match means the same tick, the same live entities and the same component values. This is the comparison deterministic games make every tick. It tests the engine's first promise, "the same inputs give the same world", with one `==`.
  - **Shared pages:** versions of one world share pages, and a page at the same address is equal without being read, so a world compared with a nearby version costs about what changed.
  - **Report:** a failing report names the first differing entity and component, the per-subsystem localisation games use.
  - **Identity:** no case was found that needs "the same version".
- **Entities.** `==` stays the handle comparison. Handles do not record their world, and they are given out in a fixed order. That is what makes two replays produce equal handles and so compare equal. A per-world handle would break replay comparison.
- **Across machines.** Comparing states on different machines needs a hash of a world, not `==`. That waits for the hash in `std` that Step 4 of `modules.md` and cached test results also need.

### D9. Comparison is total and does not depend on depth (requirements 1 and 2)

- **Never fails at runtime.** `==` cannot crash, raise or run out of stack. Every refusal happens at compile time.
- **Constant stack.** The compiler writes one equality routine per type, as it writes one copy routine per type for regions. It keeps pending pairs of addresses in a scratch area of its own, outside the heap, because a view function may allocate on the heap during a comparison. Its stack use does not depend on the depth of a value or the order of its fields.
- **Same address.** Two equal addresses are equal without being read. Values never change, so this is always correct, and it makes comparing values that share structure cheap: the results of `++`, versions of a map, versions of a world.
- **Always ends.** No value can contain itself, so every comparison ends.
- **Views run in a region.** Comparing through `compared as` builds the view values. The comparison returns a `bool`, so the compiler runs it inside a region, and the memory the views used is given back at once.

## Compiler messages

| Situation | Message |
| --- | --- |
| A type with a field that has no `==` | `values of type 'scores' cannot be compared: its field 'by_name' is a 'map', which has no ==` |
| An opaque type without a view | `values of type 'map' cannot be compared with '==' or '!=': it is opaque and its directory gives no 'compared as' or 'ordered as'` |
| A type parameter without the constraint | `values of type 'T' cannot be compared; declare it as 'T: equatable'` |
| Ordering a type with an unordered field | `values of type 'entry' cannot be ordered: its field 'seen' is a 'bool', which has no order` |
| Ordering an opaque type with only `compared as` | `values of type 'stack[int]' cannot be ordered with '<', '<=', '>' or '>=': it is opaque and its directory gives 'compared as' but no 'ordered as'` |
| A bad `compared as` function | `'compared as' needs a function of this directory with no constraints, taking one 'map[K, V]' and returning a type with ==` |
| Making an opaque type elsewhere | `the cases of 'map' are not visible outside std` |

## Effects on existing code

- **`std/map.qdx`:**
  - `map` becomes `pub opaque` with `ordered as map_entries`.
  - It gains `pub record map_entry[K, V] { key: K, value: V }` and `pub fn map_entries`, which gives the entries in key order.
  - `map_height` stays public as a documented observation of the tree, or becomes private. Its only use outside is a test of balance.
  - Programs that `match` on a map stop compiling. The library page already tells them not to.
- **`compiler/resolve/cycles.qdx`:** `in_key_order` matches on `empty_map` and `map_node` to walk the tree. It changes to use `map_entries`. This is the one place in the repository that depends on the map's representation.
- **`compiler/check/consts.qdx`:** `values_equal` is replaced by `==`. `values_order` stays, because `const_value` holds a `bool` (D5).
- **`compiler/ast/types.qdx`:** `same_type` compared two types by their printed names. Printing is one-to-one: a record, a union and a world cannot share a name, a type parameter cannot be named after a type, and the built-in types have fixed names. Every call is therefore replaced by `==`, and the code generator's `has_type_named` by `has_item`.
- **`std/list.qdx`:** `has_item` takes `T: equatable`. `same_texts` is removed: write `a == b`.
- **Docs:** `language.md`, `differences.md` ("Comparing records with =="), `errors.md`, `library.md` and `status.md` change. "Reasons for the rules" in `internals.md` gains an entry: equality is structural because values never change, and opaque types state their own equality.
- **Generated code:** every value is still one word. Records and unions still carry no type in memory. The routines are chosen at compile time from the checked tree, as copy routines are.

## Order of work

The compiler cannot use a feature in the same change that adds it, so each step ends with a reseed.

1. Structural `==` and ordering for records, unions and lists, using the scratch-memory routine, and `T: equatable`. Reseed.
2. Opaque records and unions, `compared as` and `ordered as`, with the views run inside a region. Reseed.
   - As built, the comparison scratch area lives outside the heap: a view function allocates on the heap during a comparison, so scratch memory above `r15` would be overwritten. The area is mapped from the kernel and grown with `mremap`, and entries are addressed by offset.
3. Use them:
   - make `map` opaque with `map_entry` and `map_entries`, and move `in_key_order` onto them
   - give `has_item` `T: equatable`
   - replace `values_equal` and `same_texts` with `==`
   - check and replace `same_type`
   - update the docs

   Reseed.
4. `==` on world versions by contents. Reseed.

After that, `testing.md` can be built. Its print routines reuse the walk of step 1 and the views of step 2.

## Sources

- Jane Street, The perils of polymorphic compare: <https://blog.janestreet.com/the-perils-of-polymorphic-compare/>
- Removing polymorphic compare from Core: <https://discuss.ocaml.org/t/removing-polymorphic-compare-from-core/2994>
- Haskell `Data.Map` equality as equivalence: <https://mail.haskell.org/pipermail/haskell-cafe/2013-October/110736.html>
- Swift SE-0185: <https://github.com/swiftlang/swift-evolution/blob/main/proposals/0185-synthesize-equatable-hashable.md>
- Elm function equality and `Dict`: <https://discourse.elm-lang.org/t/function-equality/7538>, <https://discourse.elm-lang.org/t/new-constrained-type-variable-for/3906>
- Roc abilities: <https://roc-lang.org/abilities>, Set comparison bug: <https://roc-lang.github.io/zulip-export/stream/231634-beginners/topic/Set.20comparison.20inconsistencies.html>
- Gleam equality: <https://tour.gleam.run/basics/equality>
- Go, All your comparable types: <https://go.dev/blog/comparable>
- Scala 3 multiversal equality: <https://docs.scala-lang.org/scala3/book/ca-multiversal-equality.html>
- MoonBit deriving: <https://docs.moonbitlang.com/en/latest/language/derive.html>
- Neis, Dreyer and Rossberg, Non-Parametric Parametricity: <https://people.mpi-sws.org/~rossberg/papers/Neis,%20Dreyer,%20Rossberg%20-%20Non-Parametric%20Parametricity%20%5BDraft%5D.pdf>
- Princeton report on type analysis and parametricity: <https://www.cs.princeton.edu/techreports/2001/635.pdf>
- Hewer and Hutton, Quotient Haskell: <https://people.cs.nott.ac.uk/pszgmh/quotient-haskell.pdf>
- Golovin, uniquely represented data structures: <https://www.csd.cmu.edu/sites/default/files/phd-thesis/CMU-CS-08-135.pdf>
- Blinn et al., Statically Contextualizing LLMs with Typed Holes: <https://arxiv.org/abs/2409.00921>
- Mündler et al., Type-Constrained Code Generation: <https://arxiv.org/abs/2504.09246>
- Wu, Anderson and Guha, The Best Programming Language for Tokenmaxxing: <https://arxiv.org/pdf/2607.22807>
- Sun et al., AI Coders Are Among Us: <https://arxiv.org/pdf/2404.16333>
- Tambon et al., Bugs in LLM-generated code: <https://arxiv.org/abs/2403.08937>
- Desync detection in lockstep games: <https://bugnet.io/blog/how-to-build-a-lockstep-determinism-checker>, <https://wallstop.github.io/fortress-rollback/user-guide/>
