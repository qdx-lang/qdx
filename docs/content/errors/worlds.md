---
title: Worlds
weight: 10
---

## field ... of component ... is .... A component holds integers, bool and entity

```qdx
component tag { name: string }

fn main() -> i64 { 0 }
```

```error
field 'name' of component 'tag' is string. A component holds integers, bool and entity
```

Keep text and other records outside the world, and store an integer (`u8` to `u64`, `i8` to `i64`), `bool` or `entity` that leads to them.

## world ... names ..., which is not a component

```qdx
record pos { x: i64 }

world w keeps 2 { pos }

fn main() -> i64 { 0 }
```

```error
world 'w' names 'pos', which is not a component
```

A world lists components only. Declare `pos` with `component` instead of `record`.

## world ... names ... more than once

```qdx
component a { x: i64 }

world w keeps 2 { a, a }

fn main() -> i64 { 0 }
```

```error
world 'w' names 'a' more than once
```

## world ... must keep at least 1 version

```qdx
component a { x: i64 }

world w keeps 0 { a }

fn main() -> i64 { 0 }
```

```error
world 'w' must keep at least 1 version
```

## world ... can keep at most 110 versions

```qdx
component a { x: i64 }

world w keeps 111 { a }

fn main() -> i64 { 0 }
```

```error
world 'w' can keep at most 110 versions
```

The kept versions are listed in one page of the world's storage, which has room for 110.

## has more than 63 components, has more than 255 fields

A world lists at most 63 components, and a component listed by a world has at most 255 fields. The messages are `world 'w' has more than 63 components` and `component 'wide' has more than 255 fields`. Split the world or the component.

## ... is a world; make one with ..._new()

```qdx
component a { x: i64 }

world w keeps 2 { a }

fn main() -> i64 {
  let v = w();
  0
}
```

```error
'w' is a world. Make one with w_new()
```

A world has no fields to fill in. `w_new()` makes an empty one.
