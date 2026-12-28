---
title: JSON
weight: 7
---

In `std/encoding/json/`. It reads JSON text into a program's own types and writes them back, as RFC 8259 defines it.

```qdx
#[derive(Show, ToJson@std/encoding/json/derive, FromJson@std/encoding/json/derive)]
record Place { x: i64, y: i64 }

#[derive(Show, ToJson@std/encoding/json/derive, FromJson@std/encoding/json/derive)]
union Rank { Novice(), #[rename = "grand-master"] GrandMaster() }

#[derive(Show, Display, ToJson@std/encoding/json/derive, FromJson@std/encoding/json/derive)]
record Player { name: string, best: f64, rank: Rank, team: Option[string], past: List[Place] }

fn main() -> i64 {
  let text = "{\"name\":\"Zo\\u00eb\",\"best\":2.5,\"rank\":\"grand-master\",\"past\":[{\"x\":1,\"y\":2}]}";
  let zoe = read@std/encoding/json[Player](text).unwrap();
  print("{}", zoe.best);
  print("{}", zoe.to_json@std/encoding/json());
  print("{}", zoe.past.to_indented_json@std/encoding/json());
  print("{}", read@std/encoding/json[Player](text.replace("\"y\":2", "\"y\":true")));
  0
}
```

```output
2.5
{"name":"Zoë","best":2.5,"rank":"grand-master","team":null,"past":[{"x":1,"y":2}]}
[
  {
    "x": 1,
    "y": 2
  }
]
Err(error: DoesNotFit(path: "past[0].y", problem: WrongType(wanted: "number", found: "bool")))
```

| Function | Result | Meaning |
| --- | --- | --- |
| `read@std/encoding/json[T](text: string)` | `Result[T, ReadError]` | The value of type `T` that `text` holds. |
| `value.to_json@std/encoding/json()` | `string` | `value` on one line, without spaces. |
| `value.to_indented_json@std/encoding/json()` | `string` | `value` with each item and member on a line of its own, indented by two spaces, and no line end after the last. |
| `parse@std/encoding/json(text: string)` | `Result[Json, JsonError]` | The value `text` holds, for a document whose shape is not known. See [documents of any shape](#documents-of-any-shape). |

## Types and their JSON

| Type | JSON |
| --- | --- |
| A record | An object with a member for each field. |
| A union whose cases have no fields | The name of the case, as a string. |
| `Option[T]` | `null` for `None()`, and the value itself for `Some`. |
| `List[T]`, `Vec[T]` | An array. |
| `Map[string, T]` | An object. |
| An integer or a float | A number. |
| `bool`, `string` | `true` or `false`, and a string. |
| `json@std/encoding/json/value` | Any value, kept as it is. |

- **A key is the name of the field as it is written in the source**, and a case is written the same way. The note `#[rename = "key"]` on a field or a case gives it another, for a key that is no name in qdx, such as `$id`. The note `#[rename_all = "snake_case"]` on the type changes all its names at once, in one of the [eight styles]({{< relref "/reference/library/reflection#names-in-text" >}}). Two fields with one key do not compile.
- **Every field needs its member.** Only an `Option` may be left out, and it is then `None()`.
- **A key that no field has is an error.** A misspelled key is found this way. To accept any key, read a `Map[string, Json@std/encoding/json/value]`.
- **A number has to fit its field.** `300` does not fit a `u8`, and `1.0` is not a whole number.
- **A type lists what it needs.** `#[derive(ToJson@std/encoding/json/derive)]` lets a record or a union be written, and `FromJson@std/encoding/json/derive` lets it be read. The types of its fields need the same trait.
- **Some types have no one form in JSON.** A union whose cases have fields, a tuple and `bytes` do not compile. Write an `impl` of `FromJson@std/encoding/json/derive` and `ToJson@std/encoding/json/derive` for a type of your own to choose its form.

## Errors

A `ReadError` is `NotJson(error: JsonError)` for text that is not JSON, and `DoesNotFit(path: string, problem: Mismatch)` for JSON that does not fit the type. `path` leads to the value, as in `past[0].y`, and is empty for the whole document.

| `Mismatch` | Meaning |
| --- | --- |
| `WrongType(wanted: string, found: string)` | Another kind of value, such as a string in place of a number. |
| `NotWhole(written: string)` | A number with a dot or an exponent where an integer is needed. |
| `OutOfRange(written: string)` | A number too large or too small for its type. |
| `MissingKey()` | No member with the key in `path`. |
| `UnknownKey()` | No field for the key in `path`. |
| `UnknownCase(found: string)` | A string that names no case of the union. |

| `JsonError` | Meaning |
| --- | --- |
| `EndsEarly()` | The text ends inside a value, or holds none. |
| `UnexpectedCharacter(at: i64)` | Something other than a value, a key or the mark that has to follow. |
| `InvalidNumber(at: i64)` | A number without a digit where one is needed. |
| `InvalidEscape(at: i64)` | A backslash that starts no escape of the standard. |
| `LoneSurrogate(at: i64)` | A `\u` escape with half of a surrogate pair and not the other half, which is no character. |
| `ControlCharacter(at: i64)` | A character below `0x20` written as itself inside text. |
| `DuplicateKey(key: string, at: i64)` | A key the object already has. |
| `TextAfterValue(at: i64)` | More text after the value. |

`at` is the position in bytes.

## Documents of any shape

`parse` gives a value of the union `Json` in `std/encoding/json/value`:

```text
pub union Json {
  JsonNull(), JsonBool(value: bool), JsonNumber(value: written_number), JsonString(value: string),
  JsonArray(items: Vec[json]), JsonObject(members: Map[string, json])
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `value.as_bool()`, `value.as_string()` | `Result[bool, Mismatch]`, `Result[&string, Mismatch]` | The `bool` or the text `value` holds. |
| `value.as_i64()`, `value.as_f64()` | `Result[i64, Mismatch]`, `Result[f64, Mismatch]` | The number `value` holds, for `as_f64` the nearest there is. |
| `value.as_number[T]()` | `Result[T, Mismatch]` | The same for any integer or float type. |
| `value.as_array()` | `Result[&Vec[Json], Mismatch]` | The items of an array, still in `value`. |
| `value.as_object()` | `Result[&Map[string, Json], Mismatch]` | The members of an object, still in `value`. |
| `json_of_number@std/encoding/json/value(value)` | `Json` | An integer or a float of any type as a JSON number. |
| `number_text@std/encoding/json/value(number: &WrittenNumber)` | `string` | A number as it is written in the document. |

```qdx
fn main() -> i64 {
  let value = parse@std/encoding/json("{\"id\": 12345678901234567890123, \"size\": 1.50}").unwrap();
  let members = value.as_object().unwrap();
  print("{}", members.value_of("size").unwrap().as_f64());
  print("{}", members.value_of("id").unwrap().as_i64());
  print("{}", value.to_json@std/encoding/json());
  print("{}", parse@std/encoding/json("[1, 2,]"));
  0
}
```

```output
Ok(value: 1.5)
Err(error: OutOfRange(written: "12345678901234567890123"))
{"id":12345678901234567890123,"size":1.50}
Err(error: UnexpectedCharacter(at: 6))
```

- **Numbers keep their text.** A `WrittenNumber` is opaque and holds a number as the document writes it, so a large whole number loses no digits and writing the value back gives the same text. Two numbers are equal when their texts are, so `1` and `1.0` differ.
- **Members keep their order.** An object is written with its members in the order they were read or added, so the same value made the same way always gives the same text. Two objects with the same members are equal in any order.
- **Nothing outside the standard is read.** A comma after the last item, a comment, a single quote, `NaN`, a leading zero and a byte order mark are all refused. A key that is in one object twice is refused too, though the standard only advises against it, because programs disagree about which value counts.
