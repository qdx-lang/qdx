# Calls with `self`

Status: decided 18 November 2026. The compiler accepts `self` parameters and dot calls, alongside plain calls to the same functions. The rest of the order of work is not built.

Every call in qdx is written `f(x, y)` today, so a value that passes through several functions reads inside out, with the first step written last. [compiler/main.qdx](../../compiler/main.qdx) shows it plainly.

```text
let through_ir = raised@compiler/ir(without_unreached@compiler/ir(
  with_single_calls_inlined@compiler/ir(without_unreached@compiler/ir(lowered@compiler/ir(checked)))));
```

Across the repository, 748 calls take another call's result as their first argument, and 105 are nested three or more deep. This design lets a function name its first parameter `self`, which makes it called with a dot, so data flow reads in the order it happens.

```text
let through_ir = checked.lowered@compiler/ir()
  .without_unreached@compiler/ir()
  .with_single_calls_inlined@compiler/ir()
  .without_unreached@compiler/ir()
  .raised@compiler/ir();
```

## Requirements

These follow the ranking used in `commands.md` and `reflection.md`.

1. **Right on the first attempt.** The form follows what agents already know, which is method calls as written in Rust, Python and JavaScript, and Rust's rule that a function taking `self` is called with a dot.
2. **One form per call.** Each function is called in exactly one way, decided by its declaration, and the compiler refuses the other way with the right form.
3. **Fewest tokens.** A chain costs no more than the nested calls it replaces and removes the runs of closing brackets they end with.
4. **Visible data flow.** A dot call means exactly the plain call with the value in front as its first argument. Nothing is passed or returned that is not written.
5. **Searchable.** A function called with a dot is still an ordinary function declared with `fn`, found by searching for `fn name(`, with no classes, methods or overloading behind it.

## Rules

- **Declaring.** A function whose first parameter is named `self` is a `self` function, as in `fn moved_right(self: point, dx: int) -> point`. Inside its body, `self` is that value like any other parameter. Type parameters work as usual, as in `fn len[T](self: list[T]) -> int`.
- **Calling.** A `self` function is called as `value.name(rest)`, which means `name(value, rest)`. Any other function is called as `name(arguments)`. Writing either the other way is a compile error that shows the right form.
- **Addresses and type arguments** follow the name as they do today, as in `w.step@engine/physics()` and `items.count[bytes](0)`.
- **Fields and calls.** `p.x` reads a field and `p.f()` calls a function, so the brackets tell them apart. A `self` function may not share its name with a field of its `self` type, which keeps `s.area` and `s.area()` from both being legal for the same type.
- **Chains** may break before a dot, so a pipeline can put one step on each line.
- **Constructors** of records and union cases keep their current form, as in `point(x: 1, y: 2)`, because they are not functions.

## Which functions take `self`

A function takes `self` when its first parameter is the value it works on, which is the value a reader would name as the subject of the call, as with `items.len()`, `text.slice(0, 4)`, `n.int_to_text()` or `tree.with_entry(key, value)`. A function whose first argument is a message, a number that selects something or an instruction to the system stays a plain call, as with `print("done")`, `panic("negative score")`, `arg(0)`, `halt(7)` and `expect(holds)`.

The library page shows each function in the form it is called, so an agent never has to guess.

## Traits

Trait functions use the same rule. In a trait, `self` has the trait's own type, so it is written without one, and an `impl` gives the concrete type.

```text
trait hashed {
  fn hash(self, state: digest) -> digest
}

impl hashed for int {
  fn hash(self: int, state: digest) -> digest { state.mixed(self) }
}

let d = p.hash(empty_digest());
```

`reflection.md` is written in this form.

## Not covered

Two other kinds of manual data flow in the codebase need their own design and are not solved here. One is state threaded through calls and handed back in carrier records such as the `got_*` records of `compiler/ir/lower.qdx`, of which there are 15, with 163 functions returning one of 64 records. The other is read-only context passed down unchanged, as `table` and `counting` are in `reached_from`, with 136 functions taking five or more parameters.

## Order of work

The compiler cannot use a feature in the change that adds it, so the parser change that accepts both forms came first, with the cases `dot_call_*`, `dot_calls_chain_in_the_order_they_run` and `dot_cannot_make_a_record`. Two steps remain.

1. Rewrite `std`, `engine`, `compiler`, `tasks`, the examples and the docs into the new form, deciding for each library function whether it takes `self` by the rule above. Reseed.
2. Make the wrong form of each call a compile error, with cases for both directions and for the field rule, and document the rules in `language.md`. Reseed.

## Evidence

- **Uniform call syntax exists elsewhere.** D, Nim and Koka let `x.f(y)` stand for `f(x, y)` for any function. This design is narrower, because only `self` functions take the dot, which is what keeps one form per call.
- **Agents' priors.** Method calls on a value are the common form in Python, JavaScript, Java and Rust, while free calls such as `print(...)` stay common for functions without a subject. Rust's `self` rule is the closest match to both, and it also covers trait functions, which agents write as `value.hash(state)`.
- **Measured here.** 748 calls in the repository take another call's result as their first argument, and 105 are three or more deep. The syntax benchmark (`docs/bench/syntax-tokens-25ecc03.md`) already counts the longest run of closing brackets as a cost, which chains remove.
