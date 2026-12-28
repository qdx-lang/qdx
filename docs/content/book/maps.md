---
title: Maps
weight: 9
---

In the score file, a player can appear more than once. We want to print one line per player with the total of all their points. For that we need a map, which stores values by key.

## Creating a map

```qdx
fn main() -> i64 {
  let empty: Map[string, i64] = empty_map();
  let totals = empty.with_entry("mira", 12).with_entry("tomas", 7);
  print("{}", totals.value_of("mira"));
  print("{}", totals.value_of("ines"));
  print("{}", totals.contains("tomas"))
}
```

```output
Some(value: 12)
None()
true
```

`Map[string, i64]` is a map with strings as keys and integers as values. `empty_map` creates an empty one, and `with_entry` returns a map with an entry added. If the key already exists, its value is replaced.

`value_of` returns an `Option`, because the key might not be in the map.

## Updating values

To add up the points for each player, look up the current total, add the new points, and store the result. If the player isn't in the map yet, the current total is 0.

```qdx
fn main() -> i64 {
  let scores = [("mira", 12), ("tomas", 7), ("mira", 5)];
  let mut totals: Map[string, i64] = empty_map();
  for (player, points) in scores {
    let so_far = totals.value_of(&player).copied().unwrap_or(0);
    totals = totals.with_entry(player, so_far + points);
  }
  print("{}", totals.value_of("mira").copied().unwrap_or(0))
}
```

```output
17
```

You will use this pattern often, for example to count words in a text or visitors per day.

## Looping over a map

`entries` returns the contents of a map as a `Vec`. Each entry is a record with the fields `key` and `value`.

```qdx
fn main() -> i64 {
  let empty: Map[string, i64] = empty_map();
  let totals = empty.with_entry("tomas", 16).with_entry("mira", 17).with_entry("ines", 14);
  for entry in totals.entries().sort_by(|e| e.key) {
    print("{} {}", entry.key, entry.value);
  }
  0
}
```

```output
ines 14
mira 17
tomas 16
```

The entries are in the order in which the keys were first added. Here we sort them by key instead.

## The finished score program

With a map, we can complete the program.

```qdx
fn main() -> Result[i64, ScoresError] {
  let words = args@std/os();
  if words.len() != 1 {
    print("usage: scores <file>");
    Ok(value: 1)
  } else {
    let scores = read_text@std/os(&words.at(0))?.read_scores()?;
    print("{}", scores.add_up().describe());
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
  "\nmira 12\n\n".read_scores() == Ok(value: [Score(player: "mira", points: 12)].to_vec())
}

fn read_score(self: string) -> Result[Score, ScoresError] {
  let at = self.index_of(" ", 0).ok_or(NoPoints(line: self))?;
  let points = self.slice(at + 1, self.len()).parse()?;
  Ok(value: Score(player: self.slice(0, at), points: points))
}
test a_line_needs_points {
  "mira".read_score() == Err(error: NoPoints(line: "mira"))
}

fn add_up(self: Vec[Score]) -> Map[string, i64] {
  let mut totals = empty_map();
  for score in self {
    let so_far = totals.value_of(&score.player).copied().unwrap_or(0);
    totals = totals.with_entry(score.player, so_far + score.points);
  }
  totals
}
test points_of_one_player_are_added {
  let scores = [
    Score(player: "mira", points: 12),
    Score(player: "mira", points: 5)
  ].to_vec();
  scores.add_up().value_of("mira") == Some(value: &17)
}

fn describe(self: Map[string, i64]) -> string {
  self.entries()
    .sort_by(|e| e.key)
    .map(|e| format("{} {}", e.key, e.value))
    .join("\n")
}
test players_are_listed_by_name {
  let empty: Map[string, i64] = empty_map();
  empty.with_entry("tomas", 7).with_entry("ines", 14).describe() == "ines 14\ntomas 7"
}
```

```sh
bootstrap/qdx run scores.qdx -- examples/scores/scores.txt
```

```text
ines 14
mira 17
tomas 16
```

This is the output you saw in chapter 1, now from your own program.

## Choosing a collection

| Use | When you need |
| --- | --- |
| `Vec` | values in a certain order |
| `Map` | to look up values by key |
| [`OrderedMap`]({{< relref "/reference/library/collections#ordered-maps" >}}) | a map that is always sorted by key |

## Summary

- `Map[K, V]` stores values of type `V` by keys of type `K`.
- `value_of` looks up a key and returns an `Option`. `with_entry` adds or replaces an entry.
- `entries` returns all entries as a `Vec`, which you can sort and loop over.

## Exercises

1. Print the player with the most points first. `sort_by` sorts from lowest to highest, so you need a small trick.
2. Print the number of rounds each player has played next to their points.
3. Write a program that counts how often each word appears in a file. `split(" ")` splits a string at the spaces.

{{< answer "Answer to exercise 3" >}}
```qdx
fn main() -> Result[i64, IoError@std/os] {
  let text = read_text@std/os("examples/scores/scores.txt")?;
  for entry in text.count_words().entries() {
    print("{} {}", entry.value, entry.key);
  }
  Ok(value: 0)
}

fn count_words(self: string) -> Map[string, i64] {
  let mut counts = empty_map();
  for line in self.lines() {
    for word in line.split(" ") {
      if word.len() > 0 {
        counts = counts.with_entry(word, counts.value_of(&word).copied().unwrap_or(0) + 1);
      }
    }
  }
  counts
}
test a_word_is_counted_each_time { "a b a".count_words().value_of("a") == Some(value: &2) }
```

```output
2 mira
1 12
2 tomas
1 7
1 5
1 9
1 ines
1 14
```
{{< /answer >}}
