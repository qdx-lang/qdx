# Fuzzing (`T5`)

Status: steps 1 and 2 of the order of work are built, 25 December 2026. The rest is a draft. A fuzzer makes inputs at random and checks that something holds for each of them. This page adds one engine to `std`, a folder `fuzz/` to every project, and the first fuzzer, which tests the compiler. It is also the base of `T3` in `testing.md`.

## Why now

A script of random programs, written to check `while`, found five bugs in one day that 868 unit tests and 1,485 cases had missed. Four had nothing to do with loops. Two gave wrong answers without a word, as when a `match` arm named like a `&mut` parameter wrote over the caller's value. The script is Python in a temporary folder, so nothing keeps it and nothing runs it again. `for`, `Vec` everywhere and ownership come next, and each can break the compiler in the same quiet way.

## What Rust taught

| In Rust | Here |
| --- | --- |
| `cargo-fuzz` needs nightly, a crate of its own and another tool | Plain `qdx run` is enough |
| Random bytes mostly stop at the parser | A generator makes only valid inputs |
| `proptest` has strategies and macros to learn | A generator is an ordinary function |
| `quickcheck` asks for shrinking written by hand, which can break the input's own rules | Shrinking works on the choices, so it is written once |
| A failure is a file of bytes | A failure is shown as a readable value, with its seed |

## The engine, `std/test/fuzz`

Built on 25 December 2026 and documented in `docs/content/library/testing.md`. A fuzz program is an ordinary program, as a benchmark is. Making the input and checking it are two functions, so a failure shows the input itself.

```text
fn main() -> i64 {
  fuzz@std/test/fuzz("sort keeps every item", 1000, |r| r.vec_of(20, |s| s.number(0, 100)), |v| v.sort().len() == v.len())
}
```

- **A seed decides everything.** The same seed gives the same inputs on every computer and OS. A failure prints its seed.
- **Every choice is a number, and the numbers are kept.** A generator only ever asks for the next choice.
- **Shrinking changes the choices and not the input.** It takes numbers out or makes them smaller, runs the generator again, and keeps the change when the check still fails. The input is always one the generator can make, so it is always valid. A generator puts its simplest option first, since 0 is the smallest choice.
- **Whole pieces go first.** A generator says which choices belong together, such as those of one statement, and shrinking leaves the largest out first. Several inputs are tried at once.
- **A stop counts as a failure.** A `panic`, a try that never ends and one that runs out of memory are found and shrunk like a wrong answer, so tries run in a process that another one watches.
- **It works alone.** `qdx run` on a fuzz program does a small fixed number of tries from a fixed seed, so a check gives the same result each time.

Which code each input reaches is not used to choose the next one. `cargo-fuzz` does this, and it needs help from the code generator. `qdx test --coverage` shows what a generator never reaches, and it is then extended by hand.

## Where fuzzers live

`fuzz/` stands beside `src/`, as `cases/` does, and so does `bench/`. The folder has the name of its command, and its place is fixed, as every place in `manifest.md` is.

| Folder | Holds | Command |
| --- | --- | --- |
| `src/` | The code and its unit tests | `qdx test` |
| `cases/` | `.case` files | `qdx test --cases` |
| `bench/` | Benchmarks, a directory for each | `qdx bench` |
| `fuzz/` | Fuzzers, a directory for each | `qdx fuzz` |

- **A program in `bench/` or `fuzz/` belongs to the project around it** and has no `qdx.json` of its own.
- **It uses the project from outside,** as a case does, so it reaches only what is `pub`. It may use the libraries only for tests.
- **Nothing in `src/` can use it,** and `qdx add` does not copy it, so it adds nothing to a program or a library.
- **The root of a workspace may have both folders** for programs that belong to no single member. The benchmarks and fuzzers of this repository stay there, since most of them test `std`, which is not a member.

Until the manifest is built, `bench/` and `fuzz/` are plain folders at the root and commands are given their path.

## The compiler's fuzzer, `fuzz/compiler`

It makes a valid qdx program and gets its answer in more than one way.

| Compared | Finds |
| --- | --- |
| The evaluator that runs a `const fn`, and the built program | Wrong code made after checking |
| The program with and without the optimiser | Mistakes in the optimiser |
| A loop, and a function that calls itself | A loop that costs more |
| The names of the program after every step of the optimiser | A step that mixes up two names, even when the answer is right |
| Any valid program | A compiler that stops or refuses it |

- **It takes the compiler as a library,** as `qdx-ir` does, so it can leave passes out.
- **It writes five kinds of program.** The first changes numbers through `if`, `match`, unions, `while`, `for`, `region`, `with`, `?`, `&mut` and names that hide other names. The second does the same without changing anything. The third, in `fuzz/compiler/typed.qdx`, picks a type and writes any value of it, so every shape meets every other. It has whole numbers of every size, floats, `bool`, `char`, `string`, `bytes`, `Vec`, `List`, `Map`, `Option`, three records, two unions of which one holds itself, a trait with three `impl`s, methods on `&mut self`, closures, generic functions, calls that go round, up to 15 parameters, and loops over up to 150 numbers, which are long enough to be done many at a time. The fourth is the third with indexes and divisions that may stop, and compares only the two builds, since the evaluator does not run a program that stops. The fifth always stops, on a division or an index whose result nothing reads, so two builds that both skip the stop are still found.
- **What it does not write, it does not find.** On 26 December 2026 two old bugs had stayed hidden because no program held a value with an effect that nothing read. The third kind of program was added that day, and found `~a & ~b` failing to build within an hour. Later that day it learnt the types it still lacked, and found `3.25.floor() - x.floor()` refused by the checker. The same day it learnt the rest of that list, which was SIMD vectors, `OrderedMap`, files, child processes, `extern` and a folder of shared types in `fuzz/compiler/base`.
- **Two that agree can both be wrong.** `c.add(c.next())` lost a change to `c` in the built program and in the evaluator alike, so no comparison could show it. It was found because the fuzzer is written in qdx and stopped giving the same program for the same choices, which a test now checks. The first kind of program now holds each function twice, and the second copy spells a `for` as a `while` and works out an argument that changes something before the call that takes it.
- **It is tested with bugs put back.** On 26 December 2026 eight bugs went into copies of the compiler, one in each. The fuzzer found four in 64 runs of 60 programs and never the others, which were a skipped stop, `~a & ~b`, a change lost by another argument and a `Vec` changed in place too early. After it learnt those shapes, 16 runs found each of the four at least nine times.
- **`fuzz/windows` runs each program on both systems** and compares them. It builds here and runs the result on Windows, so it needs WSL, and it is the only one that makes `extern` calls.
- **An effect is a number that depends on order.** Each one multiplies what came before and adds its own, so two effects that change places give another answer.
- **A new feature of the language comes with its part of the generator,** in the same commit. So does a bug found by hand, since the generator could not have written it. After it is taught the new shape, it is run on the compiler from before the fix, and has to fail there. One of the five bugs stayed hidden until the script learnt to use a name twice.
- **A failure becomes a `.case` file** once it is shrunk.
- **`tasks -- check` makes 40 programs from seed 1,** beside the cases. Longer runs are started by hand, as `bootstrap/qdx run fuzz/compiler -- --seed 7 --tries 1000`.

Two limits are known. The evaluator shares the parser and the checker with the built program, so a mistake there gives the same wrong answer twice. The Python script does not have this limit, and is kept until its programs are covered. The evaluator runs all of these, `with` and `&mut` included.

In its first two hours it found three bugs. Two gave a `const` a wrong value, and one let a name made in a block replace a parameter after the block.

## `qdx fuzz`

Built into `qdx`, beside `test` and `bench`, so nobody installs a second tool and it always fits the engine in `std`. It finds the fuzzers of a project, runs them on several cores for as long as asked, takes a seed to repeat, and reports the smallest failure. It knows the name of every fuzzer, so it refuses `--repeat` with a name that none has, which a fuzz program on its own cannot tell. By the average size of the compiler's code it adds about 2% to the binary. It is built last, once two or three fuzzers have shown what it needs.

## Left out

- **A tool in a repository of its own.** It would have to be installed, and could fall out of step with `std`.
- **The compiler's fuzzer in `tasks/`,** which is meant to shrink, or in `compiler/`, where every user would carry it.
- **`.#fuzz` for a second tool.** `qdx-store` uses `.#name` for what a project's `build.qdx` calls `name`.

## Order of work

1. `std/test/fuzz`, with seeds, choices and shrinking. (Built.)
2. `fuzz/compiler`, with its fixed seeds in `tasks -- check`. (Built, without the comparison of a loop and a function that calls itself.)
3. A fuzzer for `std/encoding/json` and one for `Vec` against `List`.
4. `qdx fuzz`.
5. Tests with generated parameters (`T3`), which need a decision on syntax.
