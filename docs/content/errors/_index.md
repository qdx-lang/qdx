---
title: Errors
weight: 5
---

Every message the compiler can produce, each with a program that causes it and the way to fix it. The pages follow the stage that reports a message, so find the stage, then search its page for the words of the message you got.

When compilation fails, the compiler writes one line per error to standard error (reporting multiple independent type and signature errors together), writes no executable, and exits with status 1. Each line has this shape, where the numbers are the line and the column, counted from 1:

```text
file.qdx:2:7: error: right operand must be an integer type but is bool
```

On these pages the file name is left out of each message.

A message writes each name the way the file it points at would, so a name from another directory carries its address, as in `box@shapes`, while a name from the file's own directory, `core`, or the root of `std` has none.
