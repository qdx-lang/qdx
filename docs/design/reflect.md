# Taking types apart (`K3`)

Status: 27 December 2026. `as_code`, `holding`, `written`, `try_make`, `case_of`, the folders and the names are built, and the questions as a union are not. `std/reflect` is built and documented in `docs/content/reference/library/reflection.md`. This is a redesign of what a macro writes with it. The foundation stays, which is that every field has its type, that a mistake shows where the macro is written, and that nothing is left at run time.

"Tested" below means it was built in a copy of the project on 27 December 2026. The compiler built itself with it, the 933 unit tests of the copy passed, and reading JSON gave the same values and the same errors on seven documents. The time and the size of the compiler stayed the same. It used 18 MB more while checking and 3 MB more at its peak of 833 MB.

## What is wrong today

- **Building a value that can fail is written by hand.** A `code` block cannot use `?`, since it does not know which function it ends up in. Reading JSON therefore needs five functions that call each other, while writing it needs one. `Decode` opens its fields by hand for the same reason.
- **There is no way to ask the type of a piece.** `as_field` asks it of a field and `as_items` of the items of a `Vec`, so a walk that meets both asks twice.
- **Every walk is written twice,** once for fields and once for the items of a `Vec`.
- **The names hide the difference.** `c.fold` goes through the fields of a case, `fold_holding` through the parts that can contain an `X`, and `fold_parts` through every `X` inside. `left`, `look`, `keep` and `with` say little on their own.
- **One flat folder cannot use `Result`.** `Result` uses `Show`, and `Show` is written with `std/reflect`, so the two would depend on each other.
- **It holds what is not about types,** such as spelling a name in `camelCase` for JSON and command lines.
- **`std` asks the compiler with text,** as in `raw_reflect("field as", ...)`. A misspelled question is found when a macro runs it.

## One question about a type

`as_code[X]()` gives a piece as a `Code[X]` when that is its type, and `None()` otherwise. **Tested.**

It is added next to `as_field`, `as_items`, `as_vec` and `whole`, which stay. `as_field` and `as_items` also work where there is only a type and no value, as in a macro that counts the `i64` fields of a type. `as_vec` and `whole` are sure of the type, so they need no `unwrap`.

```qdx
const fn fold_code[explicit X, T, S](value: Code[T], start: Code[S], step: Code[fn(S, X) -> S]) -> Code[S] {
  fold_holding[X](value, start, fn[F]|so_far, part| match part.as_code[X]() {
    Some(own) => code { $step($so_far, $own) },
    None() => code { $part.fold_parts[X]($so_far, $step) }
  })
}
```

This is all the code behind `fold_parts`, in 6 lines. Today it takes 33, since it asks the question once for fields and once for items. `map_parts` shrinks in the same way. Only `fold_holding`, `map_holding` and `map_holding_with` still know that a `Vec` is different.

## Making a value that can fail

`c.try_make(step)` makes each field from a `Code[Result[F, E]]` and stops at the first error. **Tested**, and written in 19 lines over what is there.

```qdx
let made = c.try_make(fn[F: FromJson]|f| {
  let key = f.written();
  code { read_member[F]($members, $key) }
});
```

This replaces the recursion in reading JSON. `f.written()` and `c.written()` give the name as the notes `rename` and `rename_all` spell it, in place of `written_name(f.name, f.notes, type_notes[T]())`.

**Reading JSON is the test of this design.** It should be as short to read as writing it. With what was tested it is not there yet, since `derive.qdx` went from 264 lines to 254. Two things are left. `read_code` still matches on a `Result` by hand, once for a record and once for a union, and a record has no short way to say that it has one case.

## Names

A name is short, says what the call does, and is the word others use where one exists. The names on the left are the ones before 27 December 2026.

| Before | Now | Why |
| --- | --- | --- |
| nothing | `as_code[X]()` | The same question as `as_field`, for a piece. Scala has `asExprOf[X]` for it, which stops the macro where `as_code` returns `None()`. |
| `fold_holding[X]`, `map_holding[X]`, `map_holding_with[X]` | `fold_fields[X]`, `map_fields[X]`, `map_fields_with[X]` | They go through the fields, or the items of a `Vec`, that can contain an `X`. |
| `c.choose(\|f\| c.field_holds[X](f))` | `c.holding[X]()` | It is always written this way in `std`. |
| `f.with(piece)` | `f.set(piece)` | The other half of `held.get(f)`. `with` already binds an ambient. |
| `view.look(value)` | `view.of(value)` | The value as its view shows it. |
| `cases_of[T]()` with a `match` on the list | `case_of[T]()` for a record or a tuple | Next to `cases_of`. Reading JSON and binary both need it. |

These stay, since they are short and already the common words.

- **`fold`, `map` and `make`.** `synstructure`, which many Rust derives are written with, has `fold`, `each` and `construct` for the same steps.
- **`cases_of` and `type_notes`.** C++26 has `enumerators_of` and `identifier_of`.
- **`fold_parts[X]` and `map_parts[X]`.** They find the nearest `X` on each way into a value. Uniplate in Haskell calls these the `children`, so that word is not used here for anything else.
- **`held.get` and `held.keep`.**
- **`find_case`, `if_case` and `note_bool_of`.** Nothing in `std`, `compiler` or `tasks` calls them, but a library has functions for the programs that use it.

Nothing is taken away. Where a name changes, everything that could be written before can still be written.

## Folders

The compiler knows one part by name, and the rest is ordinary code over it. The folders show which is which.

```text
std/reflect/
  core/         what the compiler knows, to be changed with care
    code.qdx    Code, as_code, Place, fail_at, case_place
    case.qdx    Case, cases_of, case_of, by_case, by_same_case, by_index
    field.qdx   Field, FieldInfo, Held, Made, as_field, fold, map, next, holding, make
    items.qdx   by_items, as_items, as_vec, whole
    view.qdx    View, by_view
    note.qdx    Note, NoteValue and what reads them
    part.qdx    Part
  walk/         fold_parts, map_parts, fold_fields, map_fields
  make/         try_make
  name/         written, find_case, rename and rename_all
```

**Tested** with the names of today. The compiler built itself, the 933 unit tests of the copy passed and JSON read and wrote the same. The compiler changes in three lines, each of which has the path of the folder it knows.

- **The compiler still knows one folder.** It allows `raw_reflect` only in `core/`, so nothing beside it can ask the compiler for something new.
- **`make/` has to be a folder of its own.** `try_make` uses `Result`, `Result` uses `Show`, and `Show` uses `core/`. In one folder they would depend on each other.
- **Cases and fields share `core/`.** A case has fields, and going through them needs the case, so two folders would depend on each other.
- **Programs do not change.** The prelude lists the names of each folder, so they are written bare as today.
- **It takes two builds.** The compiler of today has the old path in it, so it first builds one that has the new path. That one reads the new folders.

`docs/content/reference/library/reflection.md` gets the same order, and the page on macros a section on fields of one type.

## Questions as a union

`raw_reflect` takes a case of a union in place of text, so a question that does not exist is an error when `std` is compiled. The arguments still have no types of their own. Proposed and not built.

## Order of work

1. `Decode` on `try_make`, which needs a form that also passes on what is left of the input.
2. The questions as a union.
3. After `O1`, the modes of `macros.md`, where `Code[&T]` gives `Code[&F]`.

## Still to decide

- Whether `FieldInfo`, `Field` and `Made` can be two types. A `FieldInfo` exists so that a list can contain fields of different types.
- Whether the start of `Equal`, `Order`, `Hash`, `Show`, `Report` and `Encode`, which use the view of an opaque type or else its cases, can be written once.

## Sources

- Uniplate, `children`, `universe`, `transform` and `descend`: <https://hackage.haskell.org/package/uniplate>
- Scala 3, `asExprOf`: <https://docs.scala-lang.org/scala3/guides/macros/reflection.html>
- `synstructure`, `each`, `fold` and `construct`: <https://docs.rs/synstructure/latest/synstructure/struct.VariantInfo.html>
- Reflection for C++26, P2996: <https://open-std.org/JTC1/SC22/WG21/docs/papers/2025/p2996r11.html>
