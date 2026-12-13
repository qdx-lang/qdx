---
title: Engine
weight: 3
---

The quadx engine is the reason qdx exists, and today it has two parts.

- **Worlds** are part of the language. A world holds entities and their components, and keeps versions of itself that change only one tick at a time.
- **Fixed-point numbers**, qdx source in `engine/`. It is a root of this workspace, so a program reaches its names with the address `@engine`, as in `a.fixed_mul@engine(b)`. See [modules]({{< relref "/language/modules#modules" >}}).

There is no renderer, no input and no game language on top yet. [Status]({{< relref "/project/status" >}}) lists what exists and what does not.

It is built to guarantee three things:

- **The same inputs give the same world.** Components hold no floating-point numbers, and there are no clocks and no hidden state, so the same changes from the same start always give the same world.
- **A version of the world never changes.** A tick makes a new version, and any version still kept can be read or restored.
- **Keeping old versions costs almost nothing.** Versions share their memory until one of them changes it.

## Worlds

A component is a record that the world stores per entity. A world lists the components it holds and how many versions it keeps.

```qdx
component position { x: i64, y: i64 }

component velocity { dx: i64, dy: i64 }

world arena keeps 8 { position, velocity }

fn mover(x: i64, dx: i64) -> arena_change {
  arena_spawn(parts: [arena_with_position(value: position(x: x, y: 0)),
    arena_with_velocity(value: velocity(dx: dx, dy: 0))])
}

fn moved(self: arena, e: entity) -> arena_change {
  let p = self.arena_get_position(e);
  let v = self.arena_get_velocity(e);
  arena_set_position(target: e, value: position(x: p.x + v.dx, y: p.y + v.dy))
}

fn main() -> i64 {
  let first = arena_new().arena_step([mover(0, 3)]);
  let e = first.arena_spawned(0);
  let second = first.arena_step([first.moved(e)]);
  print("tick " ++ second.arena_tick().to_text() ++ ", x "
    ++ second.arena_get_position(e).x.to_text() ++ "\n")
}
```

```output
tick 2, x 3
```

- A component's fields are integers (`u8` to `u64`, `i8` to `i64`), `bool` and `entity` only. Text and other records live outside the world.
- A component can be listed by several worlds.
- `entity` is a built-in handle type for one entity, compared with `==` and `!=`. `no_entity()` is a handle that matches no entity.
- `keeps` is the number of versions the world keeps readable, from 1 to 110. A world has at most 63 components.

### What a world declaration makes

Every name below starts with the world's name, so the names of two worlds never collide. Each function that works on a version `w` takes it as `self`, so it is called with a dot. For `world arena keeps 8 { position, velocity }`:

| Name | Result | Meaning |
| --- | --- | --- |
| `arena_new()` | `arena` | A new, empty world at tick 0, with its own storage. |
| `w.arena_tick()` | `i64` | The tick of the version `w`. |
| `w.arena_count()` | `i64` | How many entities are alive in `w`. |
| `w.arena_alive(e)` | `bool` | Whether `e` is alive in `w`. |
| `w.arena_has_position(e)` | `bool` | Whether `e` is alive and has a position in `w`. |
| `w.arena_get_position(e)` | `position` | Its position. Stops the program if it has none. |
| `w.arena_step(changes)` | `arena` | Applies the changes, a `list[arena_change]`, and returns the next version. |
| `w.arena_restore()` | `arena` | Makes `w` the newest version again, and drops every version after it. |
| `w.arena_spawned(index)` | `entity` | The entity made by the spawn at `index`, counted from 0, in the step that made `w`. |
| `w.arena_rejected()` | `i64` | How many changes the step that made `w` skipped. |

The changes are values of generated unions:

```text
union arena_change {
  arena_spawn(parts: list[arena_part]), arena_destroy(target: entity),
  arena_set_position(target: entity, value: position), arena_remove_position(target: entity),
  arena_set_velocity(target: entity, value: velocity), arena_remove_velocity(target: entity)
}
union arena_part { arena_with_position(value: position), arena_with_velocity(value: velocity) }
```

All of these names are declared in the world's directory, and declaring one yourself there is an error that names the world. They are `pub` when the world is, and another directory then writes them with the world's address, as in `arena_new@game/worlds()`.

### Versions

A value of type `arena` is one version of the world. Reading it always gives the same answer.

- **`arena_step` is the only way to change a world.** It starts from the newest version, applies the changes in the order given, advances the tick, and returns the new version. A later change sees an earlier one from the same step.
- **A change that cannot apply is skipped and counted:** setting, removing or destroying on an entity that is not alive, and removing a component the entity does not have. The rest still apply, and `arena_rejected` says how many were skipped. Changes may come from another machine, so one bad change does not stop the game.
- **A world keeps its newest `keeps` versions.** When a step makes one more, the oldest is let go and its memory is freed, unless a newer version still shares it. Reading a version that is no longer kept stops the program.
- **Only the newest version can be stepped.** `arena_restore` goes back to an older version that is still kept, which is how a game rolls back. The versions after it are dropped permanently, even if later steps reach the same tick again.
- **Each `arena_new()` has its own storage,** so a replay or a second view of the game is a second world. A world's storage lives until the program ends.

### Comparing worlds

`==` and `!=` compare two versions by their contents, so a replay can be checked against the game it replays. Two versions are equal when everything a program can read from them, or will get from stepping them, is the same:

- **Ticks:** the same tick.
- **Entities:** the same entities, alive and destroyed, with the same handles, which also fixes the handles the next spawns will get.
- **Components:** the same components on each live entity, with the same values.
- **The last step:** the same count of skipped changes, and the same entities spawned by it.

A value left behind by a removed component or a destroyed entity cannot be read, so it does not count. Versions of one world share their unchanged storage, and shared parts are not read again, so comparing a version with a nearby one costs about what changed between them. A version that is no longer kept is equal only to itself, so comparing never stops the program. Worlds have no order.

```qdx
component position { x: i64, y: i64 }

world arena keeps 8 { position }

fn replay() -> arena {
  let first = arena_new().arena_step([arena_spawn(parts: [arena_with_position(value: position(x: 1, y: 2))])]);
  first.arena_step([arena_set_position(target: first.arena_spawned(0), value: position(x: 3, y: 2))])
}

fn main() -> i64 { if replay() == replay() { 1 } else { 0 } }
```

```status
1
```

### A tick loop

World storage is outside the heap and a version never lives on the heap, so a tick can run inside a [region]({{< relref "/language/regions" >}}). The changes a tick makes are freed when it ends, and the loop holds only the newest version:

```qdx
component position { x: i64, y: i64 }

world arena keeps 8 { position }

fn spawned_at(x: i64) -> list[arena_change] {
  [arena_spawn(parts: [arena_with_position(value: position(x: x, y: 0))])]
}

fn run(self: arena, remaining: i64) -> arena {
  if remaining == 0 { self } else {
    (region { self.arena_step(spawned_at(remaining)) }).run(remaining - 1)
  }
}

fn main() -> i64 {
  let w = arena_new().run(60);
  let held = heap_size();
  print("tick " ++ w.arena_tick().to_text() ++ ", entities " ++ w.arena_count().to_text()
    ++ ", heap " ++ held.to_text() ++ " bytes\n")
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
| `only the newest version can be stepped. Restore it first` | `arena_step` is given an older version. |
| `the entity has no such component` | `arena_get_...` is asked for a component the entity does not have. |
| `index is outside this step's spawns` | `arena_spawned` is given an index the step did not spawn. |

Storage errors stop with `qdx: world` instead of a call site:

| Message | When |
| --- | --- |
| `the operating system gave no memory for a world` | The kernel refuses to map a page for a world's storage. |
| `a pool has no room for another block` | A component pool has filled every block slot its directory can hold. |

## Fixed-point numbers

Floating-point arithmetic can differ slightly between processors, so two runs of the same game can give different results. The engine uses an `i64` that counts in steps of 1/65536.

A fixed-point value is an ordinary `i64`, so 1.5 is stored as 98304. The compiler does not tell the two kinds of number apart, so the program must keep them apart.

```qdx
fn main() -> i64 {
  let speed = fixed_from_ratio@engine(3, 2);
  let time = fixed_from_ratio@engine(5, 2);
  print("distance " ++ speed.fixed_mul@engine(time).fixed_to_text@engine() ++ "\n")
}
```

```output
distance 3.75
```

In `engine/fixed.qdx`:

The constant `fixed_one` is the value 1, which is 65536.

| Function | Result | Meaning |
| --- | --- | --- |
| `whole.fixed_from_int()` | `i64` | The whole number `whole` as fixed-point. |
| `fixed_from_ratio(numerator: i64, denominator: i64)` | `i64` | The fraction as fixed-point. |
| `a.fixed_floor()` | `i64` | The largest whole number not above the fixed-point `a`, as an ordinary `i64`. |
| `a.fixed_fraction()` | `i64` | What is left of `a` above its floor, from 0 to 65535. |
| `a.fixed_mul(b: i64)` | `i64` | The product of `a` and `b`. |
| `a.fixed_div(b: i64)` | `i64` | The quotient of `a` by `b`. Stops the program if `b` is zero. |
| `a.fixed_to_text()` | `bytes` | The exact decimal value of `a`, always with a decimal point. |

Adding and subtracting use the ordinary `+` and `-`.

**Rounding.** A result between two steps is rounded toward negative infinity by both `fixed_mul` and `fixed_div`. This differs from `/` on ordinary numbers, which rounds toward zero.

**Range.** Whole parts reach about 140 trillion in either direction. `fixed_mul` gives the exact rounded product whenever that product fits and its second value is smaller than about two billion in size. Outside that it wraps around.

## Not there yet

Iterating over the entities that have a component, the reasons a change was skipped, text in components, and a separate type for fixed-point numbers.
