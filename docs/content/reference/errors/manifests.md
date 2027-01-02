---
title: Manifests
weight: 15
---

Messages about `qdx.json`, which names a [package or a workspace]({{< relref "/reference/language/modules#packages" >}}).

## ... is no key of a manifest

```text
in qdx.json, 'member' is no key of a manifest. The keys are $schema, name, version, dependencies, libs and members
```

A manifest has no other keys, so a misspelt one is never ignored. Here the key is `members`.

## a workspace has 'members' and no 'name', 'version' or 'dependencies'

```text
in qdx.json, a workspace has 'members' and no 'name', 'version' or 'dependencies', so give each package its own qdx.json
```

One `qdx.json` is for a package or for a workspace. Move the code of the workspace's own directory into a member.

## '...' uses '...', so list it with ...

```text
game/src/main.qdx:1:20: error: 'game' uses 'shapes', so list it with its path '../shapes' in the 'dependencies' of game/qdx.json
```

A package lists every other package it uses, except `std`. The message names the first place that uses it. Add `"shapes": { "path": "../shapes" }` to `dependencies`, or take the use out if it was not meant.

## '...' is in '...' and not in '...'

```text
in game/qdx.json, 'shapes' is in '../lib/shapes' and not in '../shapes'
```

The `path` of a dependency goes from the directory of this `qdx.json` to the directory of the other package. The message has the right one, which is what to write after a package has moved.

## '...' is a package of this workspace, so list it with its 'path'

```text
in game/qdx.json, 'shapes' is a package of this workspace, so list it with its 'path' '../shapes'
```

A package of the same workspace has a `path`, and only a library from outside has a `source`. The other way round, a `path` to something that is no package of the workspace is refused too. Each entry has exactly one of the two.

## '...' takes '...' from '...', and qdx.lock pins it from '...'

```text
'app' takes 'engine' from 'other/engine', and qdx.lock pins it from 'vendor/engine'
```

The `source` of a library is the one it was pinned from with `qdx add`. Write that source, or pin the library again from the other one. A library that is not pinned at all is refused with the command that pins it.

## '...' lists '...' in its 'dependencies' and never uses it

```text
error: 'game' lists 'shapes' in its 'dependencies' and never uses it
```

`qdx check` reads a whole package and finds no use of the other one. Take the entry out of `dependencies`.

## '...' lists itself, or 'std' is listed

```text
in game/qdx.json, 'std' is there for every package, so leave it out of 'dependencies'
```

The package itself and `std` are never listed.

## ... are both called ...

```text
'game' and 'other' are both called 'game', and a name is taken once
```

An address starts with the name of a package, so each member needs its own. Change `name` in one of them, and the addresses that use it.

## the workspace lists ..., which has no qdx.json

```text
the workspace lists 'tasks', which has no qdx.json
```

Each entry of `members` is the directory of a package. Add a `qdx.json` there, or take the entry out.

## the code of the package ... belongs in ...

```text
the code of the package 'game' belongs in 'src', and there is no such directory
```

Only the files below `src/` are part of a package. Move the source files there.
