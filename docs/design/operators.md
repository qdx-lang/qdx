# Traits with type parameters and operators (`G1`)

Status: built, 23 December 2026, and documented in `docs/content/language/operators.md`, `docs/content/language/generics.md`, `docs/content/library/traits.md` and `docs/content/internals/reasons.md`. The problem below describes qdx as it was before.

## Problem

An operator works only on machine numbers and SIMD vectors. `f128`, a big integer, a complex number or a duration has no `+`, so code written once for every float cannot include `f128`, and a library type spells its arithmetic as calls. Comparisons have a path of their own, since `==` and `<` on a type other than a machine number call its `equals` or `order` from `equatable` and `ordered` in `std/cmp`, and `==` falls back to `order` when `equals` is missing. Two paths for one idea is one more thing to learn and to keep consistent, so comparisons move into the same system as the other operators, and the fallback goes.

Every operator needs one more thing. The right side and the result may have types other than the left side's, as in `instant - instant` giving a `duration` or `vector * f64` beside `vector * vector`. A trait cannot say that today, because a trait takes no type parameters and a type has at most one `impl` of it.

## Goal

Runtime speed is unchanged. Every operator is resolved when the program is compiled, so `a + b` costs the instruction on a machine number and a call open to inlining on any other type. Which function an operator calls is readable from the types of its two sides and the `impl`s those types have, and from nothing else.

## Traits with type parameters

```qdx
pub trait addition[R = self, out O = self] {
  fn add(self, other: R) -> O
}

impl addition for duration { fn add(self: duration, other: duration) -> duration { ... } }
impl addition[duration, instant] for instant { fn add(self: instant, other: duration) -> instant { ... } }
impl multiplication[f64, vector] for vector { fn mul(self: vector, other: f64) -> vector { ... } }
impl multiplication[vector, vector] for vector { fn mul(self: vector, other: vector) -> vector { ... } }
```

- **Declaring.** A trait writes its type parameters in brackets after its name. A parameter written `out` is an output, decided by the `impl`. Every other parameter is an input. A closed trait takes no parameters.
- **Defaults.** A parameter may give a default after `=`, written with `self` and the parameters before it, as in `R = self`. Once one parameter has a default, every parameter after it has one too.
- **Writing the arguments.** A constraint or an `impl` writes the trait's arguments in order and may stop before any parameter that has a default, which then takes it. `T: addition` is `T: addition[T, T]`, and `impl addition for duration` is `impl addition[duration, duration] for duration`. An argument after a left-out one cannot be written, so there is one way to write each.
- **The impl.** Its functions put the arguments where the trait has its parameters. A generic `impl` takes its own parameters as today, as in `impl[T: integer] addition for T`.
- **Several impls for one type.** A type may have several `impl`s of one trait when their inputs differ. Two `impl`s for one type whose inputs are the same are refused, even when their outputs differ, so the inputs always decide the `impl` and its outputs follow.
- **Constraints.** A constraint names the `impl` an operator or call in the body uses, as in `fn sum[T: addition](a: T, b: T) -> T` or `fn scaled[T: multiplication[f64]](v: T, by: f64) -> T`.
- **Calls.** A call of a trait function, such as `a.add(b)`, takes the `impl` whose inputs match the types of its arguments. When an argument is a literal whose type is not decided yet, the one `impl` its kind of literal fits decides it, and more than one is refused with the `impl`s listed, so the writer gives the literal a type. When nothing fits, the error names the trait and the types it was asked for.
- **Placement.** An `impl` lives in the directory that declares the trait or the one that declares its `self` type. When the `self` type is built in, the directory of the first type among the trait's arguments that is not built in takes the place of the `self` type's, and when all of them are built in the `impl` lives beside the trait. A workspace has at most one `impl` for each trait, `self` type and inputs.
- **Derived bodies.** A trait with type parameters may have derived functions, and then every one of its parameters has a default, which the trait is refused without. The body is checked once where it is written, with each parameter set to its default, so `equals(self, other: R)` in `equality[R = self]` is checked with `other` of the type of `self` and can walk both together with `fold_fields_with`. A record or union without its own `impl` gets the derived `impl` for the default arguments only, so comparing two values of different types takes an `impl` written for those types. An `impl` may hand cases to the derived function with `others` only when its arguments are the defaults.
- **Needs.** A `needs` entry of a trait with parameters writes its arguments with `self` standing for each field's type, or leaves them out to take the defaults. `needs addition` asks each field's type for `addition[F, F]`, where `F` is that type, so a body can add a field of `self` to the same field of `other` with `fold_fields_with`.
- **Families.** Families of `self` functions take no type parameters and are unchanged.
- **Interface.** A trait's parameters are part of its interface, and an `impl`'s arguments are part of its directory's interface.

## Operators

`std/ops` holds one trait for each operator, or for each pair of operators that one function answers. Its function keeps the name the compiler or `std/cmp` uses today. `std/cmp` goes, and its `impl`s for the machine types move to `std/ops`.

| Operator | Trait | Function |
| --- | --- | --- |
| `a == b`, `a != b` | `equality[R = self]` | `equals(self, other: R) -> bool` |
| `a < b`, `a <= b`, `a > b`, `a >= b` | `ordering[R = self]` | `order(self, other: R) -> i64` |
| `a + b` | `addition[R = self, out O = self]` | `add(self, other: R) -> O` |
| `a - b` | `subtraction[R = self, out O = self]` | `sub(self, other: R) -> O` |
| `a * b` | `multiplication[R = self, out O = self]` | `mul(self, other: R) -> O` |
| `a / b` | `division[R = self, out O = self]` | `div(self, other: R) -> O` |
| `a % b` | `remainder[R = self, out O = self]` | `rem(self, other: R) -> O` |
| `-a` | `negation[out O = self]` | `neg(self) -> O` |
| `a & b` | `bitwise_and[R = self, out O = self]` | `bit_and(self, other: R) -> O` |
| `a \| b` | `bitwise_or[R = self, out O = self]` | `bit_or(self, other: R) -> O` |
| `a ^ b` | `bitwise_xor[R = self, out O = self]` | `bit_xor(self, other: R) -> O` |
| `~a` | `bitwise_not[out O = self]` | `bit_not(self) -> O` |
| `a << b` | `left_shift[R = i64, out O = self]` | `shift_left(self, other: R) -> O` |
| `a >> b` | `right_shift[R = i64, out O = self]` | `shift_right(self, other: R) -> O` |
| `a >>> b` | `zero_right_shift[R = i64, out O = self]` | `shift_right_zero(self, other: R) -> O` |

- **The rule.** An operator whose sides are values the compiler handles itself is its instruction or routine, as today. Those are the machine numbers and SIMD vectors for every operator they take, and `bool`, `char`, `bytes` and `string` for the comparisons. Any other operator calls its trait's function for the type of its left side and the type of its right side, with the left side first. Its result has the trait's output type.
- **Comparisons.** `a == b` is `a.equals(b)` and `a != b` is `not a.equals(b)`. `a < b` is `a.order(b) < 0`, and `<=`, `>` and `>=` compare the same result with 0. `==` never falls back to `order`, so a type without `equality` has no `==` even when it has `ordering`.
- **Type parameters.** An operator on a `T` takes the `impl` that a constraint on `T` names, such as `T: addition`. A closed trait still gives its members' operators, so `T: integer` keeps `+` as an instruction in each copy.
- **Machine numbers.** `std/ops` gives the machine types their `impl`s, written with the machine operator itself, as in `impl[T: number] addition for T { fn add(self: T, other: T) -> T { self + other } }`. A function with `T: addition` then takes `i64` as well as `f128`.
- **Derived comparisons.** `equality` and `ordering` keep the derived bodies `std/cmp` has today, comparing field by field and ordering by case first, so every record and union without its own `impl` has `==` and `<` when its fields do. `compared as f` and `ordered as f` on an opaque type stay, and give it `equality`, or both traits, through `f`.
- **No derived arithmetic.** The thirteen arithmetic and bit traits have no derived functions, so a record gets `+` only from an `impl` its directory writes. Comparing two values field by field is right for every type, while adding them field by field is right for a vector and wrong for an `instant`, so the type's writer decides.
- **Modes.** The operator passes its sides as the function's parameters say, so under `O1` an `add(self: &T, other: &T) -> T` borrows both and one taking `T` moves them.
- **What stays apart.** `++`, `and`, `or`, `not`, `?` and `.` cannot be given to another type.
- **Loading.** An operator that calls a function loads `std/ops`, and the directory that holds the `impl` is loaded by the placement rule, since it declares the trait or one of the types.
- **Errors.** Each error is one sentence, as in "'point' has no impl of 'addition' with a right side of 'point', so '+' cannot add two of them".

## Interaction with existing features

- **`f128`.** The compiler knows the type, its literals and its 16 bytes in the low half of a `ymm` register, and nothing about its arithmetic. Its operators are `impl`s in `std/ops`, beside the traits since `f128` and its operands are built in, calling the functions of `std/math/f128`. `f128` joins `float` and `number`, so a generic float body copied for `f128` calls those functions where it calls instructions for `f64`.
- **The names `equatable` and `ordered`.** They become `equality` and `ordering` everywhere, as in `map[K: equality + hashed, V]`, and no old name is kept. A type's `hashed` still has to agree with its `equality` with itself, which a right side of another type does not touch.
- **Big integers and other library numbers.** `natural` in `std/math` gets `+`, `-` and `*` from `impl`s in its own directory.
- **Plain calls stay.** `a.add(b)` and `a + b` call the same function, and the error for a type without the trait shows both.
- **`compiler/ir/unique`.** An operator call is an ordinary call, so in-place updates and inlining treat it as any other.

## Order of work

1. **Trait parameters.** Parse parameters, `out` and defaults on traits, and arguments on `impl`s, constraints and `needs`, filling left-out arguments from the defaults. Key `impl`s by trait, `self` type and inputs, choose an `impl` by argument types including the literal rule, and check placement and uniqueness. Check derived bodies with every parameter at its default, give a type the derived `impl` for the default arguments, refuse a derived trait with a parameter that has no default, and let `others` hand cases over only from an `impl` with the default arguments. Refuse an input written as a bare type parameter of the `impl`, since an `impl` is chosen by the shape of each input. Hashing needs nothing until `I1` brings interface hashes. Cases for each rule and error, and `docs/content/language/generics.md`.
2. **Operators.** Add `std/ops` with the fifteen traits and the `impl`s for machine numbers, SIMD vectors, `bool`, `char`, `bytes` and `string`, and move `equatable` and `ordered` there as `equality` and `ordering`, removing `std/cmp`. Apply the rule in the checker for concrete types and type parameters, in place of today's lookup by name and of the comparison path with `compared_by` and its fallback to `order`. Rename every use in `std`, `compiler`, `tasks` and the docs, and document the rule in `docs/content/language/operators.md`, `docs/content/language/generics.md` and `docs/content/internals/reasons.md`.
3. **Reseed** after each step, with the full suite and the coverage check.
