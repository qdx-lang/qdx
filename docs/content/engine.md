---
title: Engine
weight: 8
---

The quadx engine is the reason qdx exists. It has two parts today:

- **Worlds**, which are part of the language: entities, their components, and versions of the whole world that change only one tick at a time.
- **Fixed-point numbers**, qdx source in `engine/`, which a program uses by naming those files with the standard library:

```sh
bootstrap/qdx run std/*.qdx engine/*.qdx game.qdx
```

There is no renderer, no input and no game language on top yet. [Status]({{< relref "status" >}}) has the full picture.

It is built to guarantee three things:

- **The same inputs give the same world.** There are no floating-point numbers, no clocks and no hidden state, so the same changes from the same start always give the same world.
- **A version of the world never changes.** A tick makes a new version, and any version still kept can be read or gone back to.
- **Keeping old versions costs almost nothing.** Versions share their memory until one of them changes it.

## Worlds

A component is a record that the world stores per entity. A world lists the components it holds and how many versions it keeps.

```qdx
component position { x: int, y: int }

component velocity { dx: int, dy: int }

world arena keeps 8 { position, velocity }

fn mover(x: int, dx: int) -> arena_change {
  arena_spawn(parts: arena_parts_cons(head: arena_with_position(value: position(x: x, y: 0)),
    tail: arena_parts_cons(head: arena_with_velocity(value: velocity(dx: dx, dy: 0)),
      tail: arena_parts_nil())))
}

fn moved(w: arena, e: entity) -> arena_change {
  let p = arena_get_position(w, e);
  let v = arena_get_velocity(w, e);
  arena_set_position(target: e, value: position(x: p.x + v.dx, y: p.y + v.dy))
}

fn main() -> int {
  let first = arena_step(arena_new(), arena_changes_cons(head: mover(0, 3), tail: arena_changes_nil()));
  let e = arena_spawned(first, 0);
  let second = arena_step(first, arena_changes_cons(head: moved(first, e), tail: arena_changes_nil()));
  print(concat4("tick ", int_to_text(arena_tick(second)), ", x ",
    concat(int_to_text(arena_get_position(second, e).x), "\n")))
}
```

```output
tick 2, x 3
```

- A component's fields are `int`, `bool` and `entity` only. Text and other records live outside the world.
- A component can be listed by several worlds.
- `entity` is a built-in type: a handle to one entity, compared with `==` and `!=`. `no_entity()` is a handle that matches no entity.
- `keeps` is the number of versions the world keeps readable, from 1 to 110. A world has at most 63 components.

### What a world declaration makes

Every name below starts with the world's name, so the names of two worlds never meet. For `world arena keeps 8 { position, velocity }`:

| Name | Result | Meaning |
| --- | --- | --- |
| `arena_new()` | `arena` | A new, empty world at tick 0, with its own storage. |
| `arena_tick(w)` | `int` | The tick of the version `w`. |
| `arena_count(w)` | `int` | How many entities are alive in `w`. |
| `arena_alive(w, e)` | `bool` | Whether `e` is alive in `w`. |
| `arena_has_position(w, e)` | `bool` | Whether `e` is alive and has a position in `w`. |
| `arena_get_position(w, e)` | `position` | Its position. Stops the program if it has none. |
| `arena_step(w, changes)` | `arena` | Applies the changes and returns the next version. |
| `arena_restore(w)` | `arena` | Makes `w` the newest version again, and drops every version after it. |
| `arena_spawned(w, index)` | `entity` | The entity made by the spawn at `index`, counted from 0, in the step that made `w`. |
| `arena_rejected(w)` | `int` | How many changes the step that made `w` skipped. |

The changes are values of generated unions:

```text
union arena_change {
  arena_spawn(parts: arena_parts), arena_destroy(target: entity),
  arena_set_position(target: entity, value: position), arena_remove_position(target: entity),
  arena_set_velocity(target: entity, value: velocity), arena_remove_velocity(target: entity)
}
union arena_changes { arena_changes_nil(), arena_changes_cons(head: arena_change, tail: arena_changes) }
union arena_part { arena_with_position(value: position), arena_with_velocity(value: velocity) }
union arena_parts { arena_parts_nil(), arena_parts_cons(head: arena_part, tail: arena_parts) }
```

All of these names are taken, and declaring one yourself is an error that names the world.

### Versions

A value of type `arena` is one version of the world. Reading it always gives the same answer.

- **`arena_step` is the only way to change a world.** It starts from the newest version, applies the changes in the order given, advances the tick, and returns the new version. A later change sees an earlier one from the same step.
- **A change that cannot apply is skipped and counted:** setting, removing or destroying on an entity that is not alive, and removing a component the entity does not have. The rest still apply, and `arena_rejected` says how many were skipped. Changes may come from another machine, so one bad change does not stop the game.
- **A world keeps its newest `keeps` versions.** When a step makes one more, the oldest is let go and its memory is freed, unless a newer version still shares it. Reading a version that is no longer kept stops the program.
- **Only the newest version can be stepped.** `arena_restore` goes back to an older version that is still kept, which is how a game rolls back. The versions after it are dropped for good, even if later steps reach the same tick again.
- **Each `arena_new()` has its own storage,** so a replay or a second view of the game is a second world. A world's storage lives until the program ends.

### A tick loop

World storage is outside the heap and a version is one word, so a tick can run inside a [region]({{< relref "language#regions" >}}). The changes a tick makes are freed when it ends, and the loop holds only the newest version:

```qdx
component position { x: int, y: int }

world arena keeps 8 { position }

fn spawned_at(x: int) -> arena_changes {
  arena_changes_cons(
    head: arena_spawn(parts: arena_parts_cons(head: arena_with_position(value: position(x: x, y: 0)),
      tail: arena_parts_nil())),
    tail: arena_changes_nil())
}

fn run(w: arena, remaining: int) -> arena {
  if remaining == 0 { w } else {
    run(region { arena_step(w, spawned_at(remaining)) }, remaining - 1)
  }
}

fn main() -> int {
  let w = run(arena_new(), 60);
  let held = heap_size();
  print(concat5("tick ", int_to_text(arena_tick(w)), ", entities ", int_to_text(arena_count(w)),
    concat3(", heap ", int_to_text(held), " bytes\n")))
}
```

```output
tick 60, entities 60, heap 0 bytes
```

### Stopping

These stop the program with the place of the call:

| Message | When |
| --- | --- |
| `this version is no longer kept` | A version older than the ring is read, stepped or restored. |
| `only the newest version can be stepped; restore it first` | `arena_step` is given an older version. |
| `the entity has no such component` | `arena_get_...` is asked for a component the entity does not have. |
| `index is outside this step's spawns` | `arena_spawned` is given an index the step did not spawn. |

## Fixed-point numbers

Floating-point arithmetic can differ slightly between processors, which is enough to make two runs of the same game drift apart. The engine uses an `int` that counts in steps of 1/65536.

A fixed-point value is an ordinary `int`: 1.5 is stored as 98304. The compiler does not tell the two kinds of number apart, so keeping them straight is up to you.

```qdx-engine
fn main() -> int {
  let speed = fixed_from_ratio(3, 2);
  let time = fixed_from_ratio(5, 2);
  print(concat3("distance ", fixed_to_text(fixed_mul(speed, time)), "\n"))
}
```

```output
distance 3.75
```

In `engine/fixed.qdx`:

The constant `fixed_one` is the value 1, which is 65536.

| Function | Result | Meaning |
| --- | --- | --- |
| `fixed_from_int(whole: int)` | `int` | A whole number as fixed-point. |
| `fixed_from_ratio(numerator: int, denominator: int)` | `int` | The fraction as fixed-point. |
| `fixed_floor(a: int)` | `int` | The largest whole number not above `a`, as an ordinary `int`. |
| `fixed_fraction(a: int)` | `int` | What is left of `a` above its floor, from 0 to 65535. |
| `fixed_mul(a: int, b: int)` | `int` | The product. |
| `fixed_div(a: int, b: int)` | `int` | The quotient. Stops the program if `b` is zero. |
| `fixed_to_text(a: int)` | `bytes` | The exact decimal value, always with a decimal point. |

Adding and subtracting use the ordinary `+` and `-`.

**Rounding.** A result between two steps is rounded toward negative infinity by both `fixed_mul` and `fixed_div`. This differs from `/` on ordinary numbers, which rounds toward zero.

**Range.** Whole parts reach about 140 trillion in either direction. `fixed_mul` gives the exact rounded product whenever that product fits and its second value is smaller than about two billion in size. Outside that it wraps around.

## Not there yet

Iterating over the entities that have a component, the reasons a change was skipped, text in components, and a separate type for fixed-point numbers.
