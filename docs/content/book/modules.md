---
title: Organizing a project
weight: 10
---

Our program has grown to about 70 lines. It also does two separate things, reading a file format and adding up points. In this chapter you will split it into several files and directories.

## Several files

A program can be a directory instead of a single file. All `.qdx` files in the directory belong to the program and can use each other's functions and types without importing anything.

Create a directory `scores` with two files, and move the functions and their tests into them.

```text
scores/
  main.qdx          main and its errors
  totals.qdx        add_up and describe
```

Then run the directory.

```sh
bootstrap/qdx run scores -- examples/scores/scores.txt
```

The output is the same as before. How you divide the code between files is up to you. The only requirement is that there is exactly one `main`.

## Modules

Files help you find things, but every function is still visible everywhere in the program. For example, `read_score` is only used by `read_scores`, and the rest of the program shouldn't depend on it. You can hide such details by moving code into a subdirectory.

```text
scores/
  main.qdx
  totals.qdx
  sheet/
    sheet.qdx       reads the file format
```

Each directory is a separate module. Functions and types in a module are private, unless you mark them with `pub`. This is `sheet.qdx`, without its tests.

```text
#[derive(Equal, Show, Report)]
pub record Score { player: string, points: i64 }

#[derive(Equal, Show, Report)]
pub union LineError {
  NoPoints(line: string),
  BadPoints(error: ParseError)
}

pub fn read_scores(self: string) -> Result[Vec[Score], LineError] {
  let mut scores = empty_vec();
  for line in self.lines() {
    if line.len() > 0 { scores = scores.push(line.read_score()?); }
  }
  Ok(value: scores)
}

fn read_score(self: string) -> Result[Score, LineError] {
  let at = self.index_of(" ", 0).ok_or(NoPoints(line: self))?;
  let points = self.slice(at + 1, self.len()).parse()?;
  Ok(value: Score(player: self.slice(0, at), points: points))
}
```

`Score`, `LineError` and `read_scores` are public. `read_score` is private, so you can change it later without breaking code in other modules.

## Using another module

To use something from another module, write its address, just as you did with `read_text@std/os`. The address is the path of the directory, relative to where you run the compiler.

```text
fn main() -> Result[i64, ScoresError] {
  let words = args@std/os();
  if words.len() != 1 {
    print("usage: scores <file>");
    Ok(value: 1)
  } else {
    let scores = read_text@std/os(&words.at(0))?.read_scores@scores/sheet()?;
    print("{}", scores.add_up().describe());
    Ok(value: 0)
  }
}

#[derive(Show)]
union ScoresError {
  NoFile(error: IoError@std/os),
  BadLine(error: LineError@scores/sheet)
}
```

`add_up` and `describe` are in the same directory as `main`, so they don't need an address.

`ScoresError` has changed a little. The errors of a line now belong to the `sheet` module, and `main` wraps them in the case `BadLine`. As before, `?` does this automatically.

If you try to use a private function, the compiler tells you.

```text
scores/main.qdx:7:49: error: 'read_score' in scores/sheet is not pub
```

## Dependencies between modules

Two modules can't depend on each other. Since `scores` uses `scores/sheet`, `scores/sheet` can't use anything from `scores`.

This rule keeps projects easy to understand, because you can read a module without knowing the code that uses it. If two modules seem to need each other, move the shared part into a third module, or merge the two.

## Running all tests

`qdx test` with a directory runs only the tests of that directory. To run the tests of `sheet` too, name it as well.

```sh
bootstrap/qdx test scores
bootstrap/qdx test scores/sheet
```

`qdx test` without a name runs the tests of every directory below the current one.

## When to create a module

Start with a single file. Create a module when a part of the program has details that the rest doesn't need to know. Name it after what it does, such as `sheet` or `totals`. Names like `utils` don't tell the reader anything.

## Summary

- A program can be a directory with several files, and the files share all their names.
- Each directory is a module. Only names marked `pub` are visible from outside.
- Names from other modules are written with their address, and modules can't depend on each other in a circle.

## Exercises

1. Split up your program as shown in this chapter, including the tests.
2. Move `totals.qdx` into a module of its own. What has to be public, and which addresses do you need?
3. Add support for a second file format in which lines look like `mira;12`. Try to change as little as possible in `main`.

{{< answer "Answer to exercise 2" >}}
`main` calls `add_up` and `describe`, so both have to be public. `add_up` uses `Score`, which now needs an address.

```text
pub fn add_up(self: Vec[Score@scores/sheet]) -> Map[string, i64] {
```

In `main`, the call becomes `scores.add_up@scores/totals().describe@scores/totals()`.
{{< /answer >}}
