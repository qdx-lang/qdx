---
title: Engine
weight: 8
---

The quadx engine is the reason qdx exists. Its core is qdx source in `engine/`, and a program uses it by naming those files with the standard library.

```sh
bootstrap/qdx run std/*.qdx engine/*.qdx game.qdx
```

The core has three parts today: fixed-point numbers, the world, and ticks. There is no renderer, no input and no game language on top yet. [Status]({{< relref "status" >}}) has the full picture.

It is built to guarantee three things:

- **The same inputs give the same world.** There are no floating-point numbers, no clocks and no hidden state, so a recorded run replays exactly.
- **The whole world can be read as text.** Any state can be printed, compared and inspected without a screen.
- **A snapshot costs almost nothing to take.** Memory is shared with the live world until one of them changes.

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

| Function | Result | Meaning |
| --- | --- | --- |
| `fixed_one()` | `int` | The value 1, which is 65536. |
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

## The world

A world holds entities. An entity is only an identity, and what it is comes from the components attached to it. Each kind of component is declared once, in a schema.

```qdx-engine
fn layout() -> schema {
  let position = with_field_decl(with_field_decl(component_decl_of("position"),
    "x", kind_int()), "y", kind_int());
  let health = with_field_decl(component_decl_of("health"), "points", kind_int());
  with_component_decl(schema_of(position), health)
}

fn position() -> int { 0 }

fn health() -> int { 1 }

fn main() -> int {
  let w = world_new(layout());
  let hero = world_spawn(w);
  world_set(w, hero, position(), word(value: 2, next: word(value: 3, next: words_end())));
  world_set(w, hero, health(), word(value: 10, next: words_end()));
  print(world_text(w))
}
```

```output
tick 0
slots 1
entity @0#1
  position x=2 y=3
  health points=10
```

### Schemas

A schema lists the component kinds a world can hold. Each kind has a name and fields, and each field has a name and one of four kinds:

| Kind | Holds |
| --- | --- |
| `kind_int()` | A whole number. |
| `kind_fixed()` | A fixed-point number. |
| `kind_bool()` | 0 for false, anything else for true. |
| `kind_entity()` | A handle to an entity. |

A component with no fields is a tag: an entity has it or does not. Components are numbered in declaration order from 0, and the world's functions take that number. Give each a named function, as `position()` and `health()` above. A schema holds at most 63 component kinds. Components cannot hold text yet.

### Handles

`world_spawn` returns a handle, an `int` that names one entity. It is written `@0#1`: slot 0, generation 1.

When an entity is destroyed its slot is freed, and a later spawn may reuse the slot with a higher generation. A handle to the old entity then no longer matches: `world_is_alive` is false for it, and every other function refuses it. A stale handle can never reach the wrong entity. Freed slots are reused oldest first.

### Reading

| Function | Result | Meaning |
| --- | --- | --- |
| `world_is_alive(w, handle)` | `bool` | Whether the handle names a living entity. |
| `world_has(w, handle, component)` | `bool` | Whether the entity has that component. |
| `world_field(w, handle, component, field)` | `int` | One field's value, by its position in the component. Stops the program if the entity lacks the component. |
| `world_count(w)` | `int` | The number of living entities. |
| `world_tick(w)` | `int` | The current tick. |
| `world_text(w)` | `bytes` | The whole world as text. |

`world_text` writes the tick, the number of slots ever used, and every living entity in slot order with its components in declared order. Two worlds with the same content produce the same text, which is the way to compare them.

### Changing

These change the world in place. In a game they are called only by the tick step, never by game rules. The language cannot enforce that yet.

| Function | Result | Meaning |
| --- | --- | --- |
| `world_spawn(w)` | `int` | A new entity with no components. Returns its handle. |
| `world_destroy(w, handle)` | `bool` | Removes the entity and its components. False if it was not alive. |
| `world_set(w, handle, component, data)` | `bool` | Attaches or replaces a component. False if the entity is not alive, the component does not exist, or `data` has the wrong number of values. |
| `world_remove(w, handle, component)` | `bool` | Detaches a component. False if the entity did not have it. |

Component data is a `words` value, a list of `int` with one value per field in declared order: `word(value: 2, next: word(value: 3, next: words_end()))`.

### Snapshots

| Function | Result | Meaning |
| --- | --- | --- |
| `world_snapshot(w)` | `int` | Keeps the world as it is now. Returns a snapshot. |
| `world_restore(w, snapshot)` | `int` | Puts the world back to the snapshot. The snapshot stays usable. |
| `snapshot_release(w, snapshot)` | `int` | Lets go of a snapshot. |

Taking a snapshot copies nothing. The world's memory is kept in blocks of one page, and a snapshot shares them with the live world. The first change to a shared block copies that one block, so a snapshot costs the size of what changes afterwards.

World data lives in memory taken directly from the operating system, outside the heap that ordinary values use. That is what lets a tick loop empty the heap after each tick without touching the world.

## Ticks

Time moves in ticks. Within a tick the world does not change: game logic reads it and decides what should happen, as a list of commands. Then one step applies the commands in order and moves to the next tick.

```qdx-engine
fn layout() -> schema {
  schema_of(with_field_decl(component_decl_of("health"), "points", kind_int()))
}

fn health() -> int { 0 }

fn points(value: int) -> words { word(value: value, next: words_end()) }

fn main() -> int {
  let w = world_new(layout());
  let spawn_hero = command_spawn(parts: part_cons(
    head: part(component: health(), data: points(10)), tail: part_nil()));
  step(w, command_cons(head: spawn_hero, tail: command_nil()));
  let hero = handle_of(0, 1);
  let hurt = command_set(target: hero, component: health(), data: points(7));
  let rejected = step(w, command_cons(head: hurt,
    tail: command_cons(head: command_destroy(target: handle_of(9, 1)), tail: command_nil())));
  print(concat3(world_text(w), joined(rejected, "\n"), "\n"))
}
```

```output
tick 2
slots 1
entity @0#1
  health points=7
tick 1: destroy: there is no entity @9#1
```

### Commands

| Command | Effect |
| --- | --- |
| `command_spawn(parts)` | Creates an entity with the given components. Each part is a component number and its data. |
| `command_destroy(target)` | Destroys an entity. |
| `command_set(target, component, data)` | Attaches or replaces a component. |
| `command_remove(target, component)` | Detaches a component. |

### step

`step(w, commands)` applies each command in order, then advances the tick by one. It returns a `bytes_list` of rejections. A command that cannot be applied is skipped and the rest still apply. Each rejection says which tick it happened in and why.

### Journals and replay

A journal is the commands of each tick, in order.

```text
union journal { journal_end(), journal_tick(commands: command_list, later: journal) }
```

`replay(w, recorded)` steps through a journal from the world's current state. A step depends on nothing but the world and the commands, so replaying the same journal from the same start always ends in the same world. A run is saved by saving its journal, not its states.

### Memory per tick

Commands, text and everything else a tick makes live on the ordinary heap. The world does not, so a tick can run inside a [region]({{< relref "language#regions" >}}): `region { step(w, commands) }` keeps the rejections and gives back everything else the tick made. A handle is a plain `int` and survives. A world can also be made inside a region and returned from it: its pools live outside the heap, and the `world` value and its schema are ordinary values that the region moves.

### Not there yet

Nothing produces commands from the world on its own. Until the game language exists, the caller writes that part in qdx. There is no source of random numbers and no pacing against a real clock.
