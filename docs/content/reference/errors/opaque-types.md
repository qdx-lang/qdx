---
title: Opaque types
weight: 9
---

Messages about types whose contents only their own directory can see.

## the cases of ... are not visible outside ...

```qdx
fn main() -> i64 {
  match empty_ordered_map@std/collections/ordered_map[i64, i64]() {
    OmLeaf() => 0,
    OmNode(key, value, height, left, right) => 1
  }
}
```

```error
the cases of 'OrderedMap@std/collections/ordered_map' are not visible outside std/collections/ordered_map, because it is opaque
```

An [opaque type]({{< relref "/reference/language/modules#opaque-types" >}}) can be made, matched and read only in its own directory. The same message, with `fields`, comes from making, reading or updating an opaque record outside its directory. Use the functions its directory makes `pub`.

## ... is opaque and gives no 'compared as'

```qdx
#[derive(Equal)]
pub opaque record Reading { value: i64 }

fn main() -> i64 {
  if Reading(value: 1) == Reading(value: 1) { 1 } else { 0 }
}
```

```error
'Reading' is opaque and gives no 'compared as' or 'ordered as' view, so the macro used here cannot look inside it
```

An opaque type is compared only the way its directory says. Without `compared as` or `ordered as`, it cannot be compared at all. With `compared as` but not `ordered as`, it can be compared but not ordered, and the message ends with `gives 'compared as' but no 'ordered as'`.

## 'compared as' needs a function ...

```qdx
pub opaque record Reading compared as wrong { value: i64 }

fn wrong(a: i64) -> i64 { a }

fn main() -> i64 { 0 }
```

```error
'compared as' needs a function of this directory with no constraints, taking one 'Reading' and returning a type with ==
```

The function after `compared as` or `ordered as` takes one value of the type, has the same type parameters as the type with no constraints, and returns a type that can be compared, or ordered for `ordered as`. When the name is not a function of the directory at all, the message is `'compared as' names 'nothing', which is not a function of this directory`.

## 'compared as' is only for an opaque type

```qdx
pub record Reading compared as value_of_reading { value: i64 }

fn value_of_reading(r: Reading) -> i64 { r.value }

fn main() -> i64 { 0 }
```

```error
'compared as' is only for opaque types. Plain types are compared by their fields
```

## 'opaque' needs 'pub'

```qdx
opaque record Reading { value: i64 }

fn main() -> i64 { 0 }
```

```error
'opaque' needs 'pub' before it. A private type is already hidden outside its directory
```
