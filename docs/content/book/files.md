---
title: Files and arguments
weight: 8
---

In this chapter you will read the scores from a file and let the user choose which file to read. By the end you will have a complete command-line program.

## Reading a file

The repository contains a file with scores, `examples/scores/scores.txt`.

```text
mira 12
tomas 7
mira 5

tomas 9
ines 14
```

This program reads the file and prints the number of lines.

```qdx
fn main() -> i64 {
  match read_text@std/os("examples/scores/scores.txt") {
    Ok(text) => print("{} lines", text.lines().len()),
    Err(error) => print("could not read it, {}", error.show())
  }
}
```

```output
6 lines
```

`read_text` returns a `Result`, because the file might not exist or might not be readable. `lines` splits the string into a `Vec` of lines.

## Addresses

You may have noticed the `@std/os` after `read_text`. Common functions such as `print` are available everywhere. For all others, you write the directory they are defined in after the name. `read_text@std/os` is the function `read_text` in the directory `std/os`.

This replaces the import statements of other languages. You can always see where a function comes from, and you can open that directory to read its source code. Without the address, the compiler doesn't find the function.

```qdx
fn main() -> i64 {
  let text = read_text("scores.txt");
  0
}
```

```error
2:14: error: unknown function 'read_text'
```

The [library reference]({{< relref "/reference/library/io" >}}) shows the address of every function.

## Command-line arguments

`args@std/os()` returns the arguments of the program as a `Vec[string]`.

```qdx
fn main() -> i64 {
  let words = args@std/os();
  if words.is_empty() { print("usage: hello <name>") }
  else { print("hello, {}", words.at(0)) }
}
```

```output
usage: hello <name>
```

When you use `qdx run`, write the arguments for your program after `--`.

```sh
bootstrap/qdx run hello.qdx -- mira
```

```text
hello, mira
```

## The score program

Now we can combine everything from the last chapters. This program reads a score file, converts each line to a `Score`, and prints the total.

```qdx
fn main() -> Result[i64, ScoresError] {
  let words = args@std/os();
  if words.len() != 1 {
    print("usage: scores <file>");
    Ok(value: 1)
  } else {
    let scores = read_text@std/os(&words.at(0))?.read_scores()?;
    let total = scores.fold(0, |sum, score| sum + score.points);
    print("{} scores, {total} points", scores.len());
    Ok(value: 0)
  }
}

#[derive(Equal, Show, Report)]
record Score { player: string, points: i64 }

#[derive(Equal, Show, Report)]
union ScoresError {
  NoFile(error: IoError@std/os),
  NoPoints(line: string),
  BadPoints(error: ParseError)
}

fn read_scores(self: string) -> Result[Vec[Score], ScoresError] {
  let mut scores = empty_vec();
  for line in self.lines() {
    if line.len() > 0 { scores = scores.push(line.read_score()?); }
  }
  Ok(value: scores)
}
test empty_lines_are_skipped {
  "mira 12\n\ntomas 7\n".read_scores() == Ok(value: [
    Score(player: "mira", points: 12),
    Score(player: "tomas", points: 7)
  ].to_vec())
}
test one_bad_line_fails_the_file {
  "mira 12\ntomas\n".read_scores() == Err(error: NoPoints(line: "tomas"))
}

fn read_score(self: string) -> Result[Score, ScoresError] {
  let at = self.index_of(" ", 0).ok_or(NoPoints(line: self))?;
  let points = self.slice(at + 1, self.len()).parse()?;
  Ok(value: Score(player: self.slice(0, at), points: points))
}
test a_line_is_a_name_and_points {
  "mira 12".read_score() == Ok(value: Score(player: "mira", points: 12))
}
```

Save it as `scores.qdx` and run it, first with the example file and then with a file that doesn't exist.

```sh
bootstrap/qdx run scores.qdx -- examples/scores/scores.txt
bootstrap/qdx run scores.qdx -- nothing.txt
```

```text
5 scores, 47 points
error: NoFile(error: NotFound(path: "nothing.txt"))
```

It is the longest program so far, but every part of it is familiar. A few things are worth pointing out.

- `main` shows the steps of the program. The other functions implement them.
- Each `?` passes an error up to `main`, so there is only one place where errors are reported.
- Only `main` reads files and prints. `read_scores` and `read_score` work on strings, so we can test them.

## Writing a file

`write_text` writes a string to a file. If the file already exists, it is replaced.

```qdx
fn main() -> Result[i64, IoError@std/os] {
  let path = "build/tests/book_scores.txt";
  write_text@std/os(&path, "mira 12\ntomas 7\n", mode_plain@std/os)?;
  print_part("{}", read_text@std/os(&path)?);
  Ok(value: 0)
}
```

```output
mira 12
tomas 7
```

The third argument sets the permissions of the file. Use `mode_plain` for normal files. `print_part` works like `print` but doesn't add a line break.

## Reading user input

`read_stdin_line` reads a line that the user types. It returns a `Result` because reading can fail. The `Result` contains an `Option`, which is `None` when there is no more input.

```qdx
fn main() -> Result[i64, IoError@std/os] {
  print_part("who plays? ");
  let name = read_stdin_line@std/os()?.unwrap_or("nobody");
  print("good luck, {name}");
  Ok(value: 0)
}
```

## Summary

- Functions that are not available everywhere are written with their address, as in `read_text@std/os`.
- Reading files and user input returns a `Result`.
- Keep input and output in `main`, and put the logic into functions you can test.

## Exercises

1. Let the program accept several files and print the total of all of them.
2. Include the line number in the error message for an invalid line. Which function needs to change?
3. Write a program that asks for a number again and again until the user enters 7.

{{< answer "Answer to exercise 3" >}}
```qdx
fn main() -> Result[i64, IoError@std/os] {
  let mut playing = true;
  while playing {
    print_part("your number? ");
    let answer = read_stdin_line@std/os()?.unwrap_or("7");
    playing = answer.trim() != "7";
  }
  print("that's it!");
  Ok(value: 0)
}
```

If the input ends, `unwrap_or("7")` ends the loop. Without a default like this, the program would ask forever.
{{< /answer >}}
