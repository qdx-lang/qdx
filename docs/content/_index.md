---
title: qdx
cascade:
  type: docs
---

qdx is an agent-first programming language for building type-safe and high-performance systems. Its compiler, standard library and build program are written in it.

It is a strict, compiled language. Values never change after they are made, every construct has one accepted form, and the compiler turns source files directly into a native Linux or Windows executable with no external toolchain.

The language is at an early stage. [Status]({{< relref "/project/status" >}}) says exactly what exists today and what does not.

## Where to look

| If you want to | Read |
| --- | --- |
| Compile and run a first program | [Start]({{< relref "/learn/start" >}}) |
| Know every rule of the language | [The language]({{< relref "/language" >}}) |
| Write something you know from another language | [Coming from other languages]({{< relref "/guides/differences" >}}) |
| See the usual way to build a list, a lookup or a test | [Patterns]({{< relref "/guides/patterns" >}}) |
| Find a function | [Library]({{< relref "/library" >}}) |
| Understand a message from the compiler | [Errors]({{< relref "/errors" >}}) |
| Compile, run and test a program | [The qdx command]({{< relref "/tools/commands" >}}) |
| Work on the compiler itself | [Internals]({{< relref "/internals" >}}) |
| Build qdx, run its tests or add one | [Building and testing qdx]({{< relref "/project/building" >}}) |

## Checked examples

Every complete program on these pages is compiled and run each time the project is built, and the result shown next to it is compared with what it actually produced. A page that disagrees with the compiler fails the build.
