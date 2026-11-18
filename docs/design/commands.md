# Command lines

Status: requirements agreed and forms decided, 18 November 2026. Nothing is built.

Every qdx program that takes arguments reads them by hand with `arg` and `arg_count`, and the compiler's own command line shows where that leads.

- An option only works directly after the subcommand, and only one fits there.
- `-o` has to come after the program.
- The three options reach the compiler as three `bool`s, which can describe states that no command line produces.
- A mistake prints every usage form, and it exits with the same status as an error in the source.

This design makes the command line part of the language, for the compiler and `tasks/` as much as for any tool written in qdx.

## Requirements

The requirements apply to both sides of a command line: the agent writing a tool in qdx and the agent calling one. In order of importance:

1. **Right on the first attempt.** An agent that has read the docs once should declare a working command line, and one that has read a tool's help once should call it correctly. Every option, value and request for help therefore has exactly one form, chosen as the one agents most commonly expect.
2. **Mistakes impossible, or caught at once with the fix.** Mistakes in a declaration, such as two options with the same name, are compile errors. A wrong command line gets an error that names the wrong word and gives the right form, with an exit status telling the agent not to retry it unchanged.
3. **Fewest tokens over the whole task.** The heaviest cost is the doc text an agent reads to learn the feature, followed by retries, then the help output read to discover a tool, then the declaration itself, and last the error output. A saving in writing never justifies more learning or more retries.
4. **One source.** Parsing, help, errors and the typed command all come from a single declaration, so they cannot disagree and an agent only has to read one place to know the whole interface.
5. **Deterministic and testable.** The parsed command depends on the arguments alone, with nothing read from the environment and nothing asked at run time. A test can parse a given argument list, or call the handler directly with a command it builds.
6. **The same in every qdx tool.** Help, errors and exit statuses look the same everywhere, so an agent learns them once, and adding an option to a tool never breaks a command line that already worked.
7. **Readable by people.**
8. **The cost of building it** in the compiler and the language, which never justifies weakening any requirement above it.

The usual project constraints still hold outside this ranking, so everything is built here, no number is picked by feel, and the compiler enforces the rules.

## Evidence

### Measured elsewhere

- Agents write code best in forms that are common in their training data, and accuracy rises with a language's share of that data (Cassano et al., MultiPL-T, and a survey of 111 studies). In `docs/bench/syntax-tokens-25ecc03.md`, the one task that took 4 steps on `bbb810f` spent them searching the docs for a qdx-specific form.
- Learning costs tokens in every session. In the same benchmark the docs grew by about 60%, which was the main reason total cost rose 17.9% even though output fell 32.2%.
- Agents most often fail by calling something that does not exist, and "command not found" is the most common command failure in Terminal-Bench 2.0.
- Anthropic reports from its SWE-bench Verified work that small changes to a tool's description change how well agents use it.
- clap and Python's argparse, the two most widely used declarative parsers, both exit with 2 on a wrong command line and print the usage line with the error.

### Measured here

On 18 November 2026 we gave eight models, one from each family the `opencode` harness offers (Anthropic, DeepSeek, Google, Moonshot, OpenAI, Qwen, xAI and Zhipu), a tool's name and purpose and asked each for a single command line, with no help and no tools available. Across 45 answers the models agreed clearly on the forms below.

| Kind | Forms typed |
| --- | --- |
| Output path | `-o out/game` 6 |
| Number | `--seed 7` 7, `--seed=7` 0 |
| Flag | `--verbose` 6, `-v` 1 |
| One of two modes | a flag of its own, such as `--count-instructions`, 3; `--instrument=count` 1 |
| Arguments passed on | after `--` 7, without 1 |
| Help | `qdx <subcommand> --help` 3, `qdx --help` 2 |
| Names of two words | hyphens every time |
| Options and operands | both orders |

These are the forms LLMs reach for by default, and they match the GNU and clap conventions they learned from, so the decisions below follow them.

## Forms

- **Long options** start with `--` and join words with hyphens, as in `--layout-seed`.
- **A value** follows its option after a space, as in `--layout-seed 7`. `--layout-seed=7` is refused with the right form shown.
- **Short options** exist only where convention has fixed a letter, which here means `-o` for an output path. An option is spelled either short or long but never both, and short options are never combined as in `-ab`.
- **Options are optional**, so anything a command requires is a positional argument.
- **Options and positionals** may come in any order up to `--`, and everything after `--` goes to the program unchanged.
- **Mutually exclusive modes** get one flag each, such as `--count-instructions` and `--profile-regions`, and giving two of them is an error.
- **Help** is `--help`, which works both at the top as `qdx --help` and after a subcommand as `qdx build --help`. There is no `-h` and no `help` subcommand.

## The declaration

A `command` declaration describes the command line of the program it belongs to, and each line inside it reads like a line of help, with what the user types on the left and its description on the right.

```text
command qdx "Build, run and test qdx programs." {
  build "Compile a program into an executable." {
    <program> "A directory or one .qdx file, named from the workspace.",
    -o <output> "Where to write the executable." default "build/out",
    one of measure {
      --count-instructions "Count every instruction the program runs.",
      --profile-regions "Report how much memory each region uses."
    },
    --layout-seed <int> "Reorder and pad functions with this seed."
  },
  run "Compile a program and run it from memory." {
    <program> "A directory or one .qdx file, named from the workspace.",
    -- <argument>... "Given to the program."
  },
  test "Run tests, of one program or of every directory." {
    [<program> [<subject>]] "The program, and one test or function in it."
  },
  clean "Remove everything in build/ except build/libs/." {}
}
```

- **Every item needs a description**, and leaving one out is a compile error, so no tool ships with an empty help.
- **A placeholder** is a word in angle brackets. `<int>` reads a number and any other name reads text.
- **Brackets** make a positional optional.
- **Repetition** is written `<x>...` for one or more, `[<x>...]` for none or more, and `-- <x>...` for everything after `--`.
- **`default`** supplies an option's value when the option is not given, and an option without one is simply absent.
- **`one of`** gives a name to a group of flags that exclude each other.
- **A tool without subcommands** puts its items directly inside the outer braces.

The compiler refuses the following, pointing at the line and giving the fix:

- two items with the same spelling
- an item with no description
- `--help` declared by hand
- a short option longer than one letter
- a required option
- a default of the wrong type
- a positional after one that takes any number of values

### The value

The declaration produces a union named after the command, with one case per subcommand named the way a world's functions are, such as `qdx_build` and `qdx_run`. A case's fields follow the order of the declared items and take their names from the long option, or from the placeholder for positionals and short options, with hyphens turned into underscores.

| Item | Field |
| --- | --- |
| `<program>` | `program: bytes` |
| `[<program>]` | `program: maybe[bytes]` |
| `<x>...`, `[<x>...]`, `-- <x>...` | `x: list[bytes]` |
| `-o <output>` with a default | `output: bytes` |
| `--layout-seed <int>` | `layout_seed: maybe[int]` |
| `--verbose` | `verbose: bool` |
| `one of measure { ... }` | `measure: maybe[qdx_measure]`, a union with a case per flag, such as `qdx_count_instructions()` |

`main` receives the union, as in `fn main(command: qdx) -> int`, and a `match` on it has to handle every subcommand like any other `match`. Once a program declares a command it can no longer call `arg` or `arg_count`, which keeps the declaration the only way in.

The declaration also generates `qdx_parsed(arguments: list[bytes])`, which returns either the command or the exact error the program would print. Tests use it to pin down the parsing, and they can still call the handler directly with a command they build.

## Help

`--help` writes to standard output and exits with 0. At the top level it lists every subcommand in full, so a single call shows the whole interface, and after a subcommand it shows just that one.

```text
qdx build: Compile a program into an executable.

usage: qdx build <program> [-o <output>] [--count-instructions | --profile-regions] [--layout-seed <int>]

  <program>             A directory or one .qdx file, named from the workspace.
  -o <output>           Where to write the executable. Default: build/out
  --count-instructions  Count every instruction the program runs.
  --profile-regions     Report how much memory each region uses.
  --layout-seed <int>   Reorder and pad functions with this seed.
```

The usage line spells out every option instead of shortening them to `[options]`, so the line printed with an error is enough on its own to correct the call.

## Errors

A wrong command line writes three lines to standard error and exits with 2.

```text
error: 'qdx build' has no option '--count'
did you mean '--count-instructions'?
usage: qdx build <program> [-o <output>] [--count-instructions | --profile-regions] [--layout-seed <int>]
```

The second line carries the fix, which is the closest declared spelling as above, the right form of a known option such as `write '--layout-seed 7'`, or the missing piece such as `missing <program>`.

| Status | Meaning |
| --- | --- |
| 0 | Done, or help printed. |
| 1 | The program's own failure. |
| 2 | The command line was wrong, and running it again unchanged gives the same error. |

## Not included

- **Environment variables and configuration files**, because the command line is the only input.
- **Prompts**, because a missing value is an error rather than a question.
- **Shell completion, for now.** The declaration already holds everything it needs, so completion can come later without changing the language.

## Order of work

1. Build the language feature on top of reflection (`reflection.md`), which comes first. The compiler turns each `command` declaration into an ordinary union with its spellings and descriptions, and a reflective library in `std` does the parsing, help, errors and construction, so a tool's author never sees reflection. Add a case for each rule and each error, document it in `language.md`, and reseed.
2. Move `compiler/main.qdx` and `tasks/main.qdx` to it, drop `build --tests` (which nothing uses), rewrite `docs/content/commands.md`, and reseed.

## Sources

- Anthropic, writing tools for agents: <https://www.anthropic.com/engineering/writing-tools-for-agents>
- Terminal-Bench 2.0: <https://arxiv.org/abs/2601.11868>
- Code generation for low-resource languages, a survey: <https://arxiv.org/abs/2410.03981>
- MultiPL-T: <https://arxiv.org/abs/2308.09895>
- Command Line Interface Guidelines: <https://clig.dev/>
