# Proofs (`V1`)

Status: draft, 23 December 2026. Not built. The form of `proof[...]` and `prove(...)`, the prover in the compiler and starting with a small part of mathematics are decided. The rest is a proposal. It replaces the draft of 15 December 2026.

## Why

1. **Mistakes that cannot happen.** A function can ask for a proof, so a call that could go wrong does not compile. A test checks some inputs, and a proof covers all of them.
2. **Speed the writer knows about.** A writer often knows a fact about a hot path that the compiler cannot see. One `prove` tells it, in place of a special rule in the compiler for each case. A library outside the project can do the same. A wrong claim does not compile, where a wrong `unsafe` hint breaks the program.

Everyday code needs no proof. `v.at(i)` stays and is checked at run time.

## Form

```text
pub fn price_at(prices: &vec[i64], i: i64, ok: proof[0 <= i and i < prices.len()]) -> i64

if 0 <= i and i < prices.len() {
  let ok = prove(0 <= i and i < prices.len());
  price_at(&prices, i, ok)
}
```

- **`proof[P]`** is the type of a proof of `P`, and **`prove(P)`** makes one. `[]` holds a type and `()` a value, as with `box[T]` and `box(x)`.
- **The caller proves.** A function that wants a fact asks for it as a parameter, and the caller writes the `prove`. The compiler never supplies one silently, so the source shows why a call is safe, and a proof that stops working is reported at its own line.
- **`prove(P)` on its own** gives the optimiser a fact about the code after it.
- **Steps.** A `prove` can use every proof and every condition that holds where it stands, so a hard claim is built from easier ones.
- **No cost.** A proof has no size and is gone before code is generated.

## Inside the compiler

```text
prover      finds a proof
judge       checks every step of it
optimiser   uses the fact
```

- **The judge is small and rarely changes.** Each part of the prover hands it the steps it found. A mistake in the prover can miss a proof and cannot make a false one pass, so adding a part never makes the older ones unsafe.
- **The same answer everywhere.** Whether a claim is proven depends on the source alone. There is no limit on time, and no number of steps picked by feel.
- **Real numbers of the machine.** Integers wrap in qdx, so a proof is about wrapping integers and not about those of mathematics. Otherwise `idx + 4 <= len` could be proven for an `idx` near the largest `i64`, where `idx + 4` is negative, and the check that would have caught it is gone.
- **A fact holds where it was proven.** The optimiser cannot move code that relies on it to a place before the condition it came from.

## Mathematics, one branch at a time

A branch is added when code needs it.

| | Branch | Gives |
| --- | --- | --- |
| 1 | Boolean algebra | Conditions that always or never hold |
| 2 | Order, with a number added | `a < b` and `b < c` give `a < c`, so an index exists |
| 3 | Linear arithmetic | `i * 4 + 3 < len` |
| 4 | Modular arithmetic | `len % 8 == 0` |
| 5 | Induction | Facts that hold in every round of a recursion |
| 6 | Abstract algebra | Whether a function is associative |

The first two come first and together. What branch 4 knows about wrapping is needed from the start. Branch 6 would let the compiler check what `ambient.md` leaves to documentation, that the function of a `reduce` ambient is associative. It holds for `+` on integers and not for `+` on floats.

**Theorems are functions.** A function that returns a proof is a theorem, and one that calls itself is a proof by induction, so libraries can add mathematics without the compiler growing.

```text
fn chain(a: i64, b: i64, c: i64, p: proof[a < b], q: proof[b < c]) -> proof[a < c]
```

The compiler has to know that such a function ends. Otherwise `fn cheat() -> proof[1 == 2] { cheat() }` would prove anything.

## `std`

Proving `std` is the first use and a long goal, in this order.

1. No function stops the program where its documentation does not say so.
2. The checks this proves unneeded are gone.
3. Results are right, such as that `sort` sorts. This needs induction.

## What removing checks can gain

On 23 December 2026 a copy of the compiler left out the checks of indexes, division and shifts. That is the most proofs could gain by removing those checks. `compiler/ir/checks` already removes the ones a comparison in the same function proves.

| Benchmark | Fewer instructions | Time |
| --- | --- | --- |
| `floats` (dot product) | 46% | 0.90x to 0.91x |
| `map` | 5 to 21% (hash) | 0.94x to 0.97x |
| `nbody` | 5.5% | 0.97x to 0.98x |
| `json` | 5 to 7% | 0.97x to 0.99x |
| `strings` | 7 to 9% | No clear change |
| `sha256` | 1% | No clear change |
| `vec` sum and push | None | Not timed |

Removing checks alone does not pay for the feature. The larger gain would be what a fact allows, such as eight items at once with none left over, and it is not measured because `P14` is not built.

## Open

- What happens to a proof about `i` or about a field when that name is given a new value. The fact no longer holds, so the proof cannot be used after it.
- Proofs held in records.
- How a failed `prove` is explained, and whether it can give an example where the claim is false.
- How the judge writes a proof down, and which claims branch 1 can decide in predictable time.

## Order of work

After `B2` (`lir.md`), whose values carry the facts.

1. The judge, with branches 1 and 2 over wrapping integers.
2. `proof[P]`, `prove(P)` and the removal of checks, measured on `benches/`.
3. Proven forms of the functions of `std` that hot code uses.
4. The next branch, when code needs it.

## Rejected

- **Limits on time or steps**, since the answer would depend on the machine or on a number picked by feel.
- **Notes such as `#[unchecked]`**, since nothing checks them.
- **Asking for inlining or marking a hot path with a proof.** Those are advice and not facts.
- **Proofs about infinity and NaN**, since NaN is not equal to itself.

## Sources

- Lean, whose small kernel checks every proof: <https://lean-lang.org>
- Proofs that remove checks: Xi and Pfenning, *Eliminating Array Bound Checking Through Dependent Types* (PLDI 1998)
- Low\*, proofs erased before C is generated: Protzenko et al., ICFP 2017 <https://arxiv.org/abs/1703.00053>
