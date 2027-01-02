---
title: Manifests
weight: 15
---

Messages about `qdx.json`, which names a [package or a workspace]({{< relref "/reference/language/modules#packages" >}}).

## ... is no key of a manifest

```text
in qdx.json, 'member' is no key of a manifest. The keys are $schema, name, version, libs and members
```

A manifest has no other keys, so a misspelt one is never ignored. Here the key is `members`.

## a workspace has 'members' and no 'name' or 'version'

```text
in qdx.json, a workspace has 'members' and no 'name' or 'version', so give each package its own qdx.json
```

One `qdx.json` is for a package or for a workspace. Move the code of the workspace's own directory into a member.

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
