---
title: JSON
weight: 5
---

In `std/encoding/json/`. It reads JSON text into a program's own types and writes them back, as RFC 8259 defines it.

```qdx
record place { x: i64, y: i64 }

union rank { novice(), #[json = "grand-master"] grand_master() }

record player { name: string, best: f64, rank: rank, team: option[string], past: list[place] }

fn main() -> i64 {
  let text = "{\"name\":\"Zo\\u00eb\",\"best\":2.5,\"rank\":\"grand-master\",\"past\":[{\"x\":1,\"y\":2}]}";
  let zoe = read@std/encoding/json[player](text).unwrap();
  print("{}", zoe.best);
  print("{}", zoe.to_json@std/encoding/json());
  print("{}", zoe.past.to_indented_json@std/encoding/json());
  print("{}", read@std/encoding/json[player](text.replaced("\"y\":2", "\"y\":true")));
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
err(error: does_not_fit(path: "past[0].y", problem: wrong_type(wanted: "number", found: "bool")))
```

| Function | Result | Meaning |
| --- | --- | --- |
| `read@std/encoding/json[T](text: string)` | `result[T, read_error]` | The value of type `T` that `text` holds. |
| `value.to_json@std/encoding/json()` | `string` | `value` on one line, without spaces. |
| `value.to_indented_json@std/encoding/json()` | `string` | `value` with each item and member on a line of its own, indented by two spaces, and no line end after the last. |
| `parse@std/encoding/json(text: string)` | `result[json, json_error]` | The value `text` holds, for a document whose shape is not known. See [documents of any shape](#documents-of-any-shape). |

## Types and their JSON

| Type | JSON |
| --- | --- |
| A record | An object with a member for each field. |
| A union whose cases have no fields | The name of the case, as a string. |
| `option[T]` | `null` for `none()`, and the value itself for `some`. |
| `list[T]`, `vec[T]` | An array. |
| `map[string, T]` | An object. |
| An integer or a float | A number. |
| `bool`, `string` | `true` or `false`, and a string. |
| `json@std/encoding/json/value` | Any value, kept as it is. |

- **A key is the name of the field.** The note `#[json = "key"]` on a field or a case gives it another, for a key that is no name in qdx, such as `$id`. Two fields with one key do not compile.
- **Every field needs its member.** Only an `option` may be left out, and it is then `none()`.
- **A key that no field has is an error.** A misspelled key is found this way. To accept any key, read a `map[string, json@std/encoding/json/value]`.
- **A number has to fit its field.** `300` does not fit a `u8`, and `1.0` is not a whole number.
- **Some types have no one form in JSON.** A union whose cases have fields, a tuple and `bytes` do not compile. Write an `impl` of `json_readable@std/encoding/json/derive` and `json_writable@std/encoding/json/derive` for a type of your own to choose its form.

## Errors

A `read_error` is `not_json(error: json_error)` for text that is not JSON, and `does_not_fit(path: string, problem: mismatch)` for JSON that does not fit the type. `path` leads to the value, as in `past[0].y`, and is empty for the whole document.

| `mismatch` | Meaning |
| --- | --- |
| `wrong_type(wanted: string, found: string)` | Another kind of value, such as a string in place of a number. |
| `not_whole(written: string)` | A number with a dot or an exponent where an integer is needed. |
| `out_of_range(written: string)` | A number too large or too small for its type. |
| `missing_key()` | No member with the key in `path`. |
| `unknown_key()` | No field for the key in `path`. |
| `unknown_case(found: string)` | A string that names no case of the union. |

| `json_error` | Meaning |
| --- | --- |
| `ends_early()` | The text ends inside a value, or holds none. |
| `unexpected_character(at: i64)` | Something other than a value, a key or the mark that has to follow. |
| `invalid_number(at: i64)` | A number without a digit where one is needed. |
| `invalid_escape(at: i64)` | A backslash that starts no escape of the standard. |
| `lone_surrogate(at: i64)` | A `\u` escape with half of a surrogate pair and not the other half, which is no character. |
| `control_character(at: i64)` | A character below `0x20` written as itself inside text. |
| `duplicate_key(key: string, at: i64)` | A key the object already has. |
| `text_after_value(at: i64)` | More text after the value. |

`at` is the position in bytes.

## Documents of any shape

`parse` gives a value of the union `json` in `std/encoding/json/value`:

```text
pub union json {
  json_null(), json_bool(value: bool), json_number(value: written_number), json_string(value: string),
  json_array(items: vec[json]), json_object(members: map[string, json])
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `value.as_bool()`, `value.as_string()` | `result[bool, mismatch]`, `result[string, mismatch]` | The `bool` or the text `value` holds. |
| `value.as_i64()`, `value.as_f64()` | `result[i64, mismatch]`, `result[f64, mismatch]` | The number `value` holds, for `as_f64` the nearest there is. |
| `value.as_number[T]()` | `result[T, mismatch]` | The same for any integer or float type. |
| `value.as_array()` | `result[vec[json], mismatch]` | The items of an array. |
| `value.as_object()` | `result[map[string, json], mismatch]` | The members of an object. |
| `json_of_number@std/encoding/json/value(value)` | `json` | An integer or a float of any type as a JSON number. |
| `number_text@std/encoding/json/value(number: written_number)` | `string` | A number as it is written in the document. |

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
ok(value: 1.5)
err(error: out_of_range(written: "12345678901234567890123"))
{"id":12345678901234567890123,"size":1.50}
err(error: unexpected_character(at: 6))
```

- **Numbers keep their text.** A `written_number` is opaque and holds a number as the document writes it, so a large whole number loses no digits and writing the value back gives the same text. Two numbers are equal when their texts are, so `1` and `1.0` differ.
- **Members keep their order.** An object is written with its members in the order they were read or added, so the same value made the same way always gives the same text. Two objects with the same members are equal in any order.
- **Nothing outside the standard is read.** A comma after the last item, a comment, a single quote, `NaN`, a leading zero and a byte order mark are all refused. A key that is in one object twice is refused too, though the standard only advises against it, because programs disagree about which value counts.
