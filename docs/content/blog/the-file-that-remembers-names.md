---
title: The file that remembers names
date: 2026-12-26T08:00:00Z
description: A Windows debugger finds your functions in a file with a DOS trick, dates in disguise and the ghost of a 32-bit pointer.
---

When a program is compiled, its names are thrown away. The processor jumps to addresses, and it doesn't care that one of them used to be called `read_settings`.

You care when the program crashes. A debugger that only says `0x140002A10` is not much help. So somewhere there must be a list that turns addresses back into names.

On Linux that list usually travels inside the program. On Windows it lives in a file of its own, called a program database, with the ending `.pdb`. Most people meet it as the file they forgot to keep.

## It greets you

Open one in a hex editor and the first line is plain English.

```text
Microsoft C/C++ MSF 7.00
```

Right after it comes the byte `1A`, and that is a joke with a purpose. `1A` is Ctrl-Z, which meant the end of a text file on DOS. Print the file there and you got one tidy line, not a screen of garbage and a beeping speaker. PNG pictures have the same byte near their start, for the same reason.

Then come two letters, `DS`. In the format before this one they were `JG`. Microsoft has published the source, and the first note in it says that `jangr` created the format in April 1992. So the old letters look like a signature in the other sense of the word. For `DS` we found no explanation at all.

## A disk inside a file

MSF stands for multistream file, and it is really a small file system. The file is cut into blocks of equal size, and a directory says which blocks belong to which stream. One stream holds the types, one the functions, one the texts, and each can grow without moving the others.

It even keeps two maps of its free blocks and uses them in turn. New data goes into free blocks and the other map, and the header is changed last. If the power goes out halfway, the old header still points at the old data. Databases use the same idea.

This was made for linkers of the time, which updated a large database in place and did not write it again for each small change.

## How the two find each other

A program and its database are two files, and files get separated. So the program carries a small card with four letters at the front.

```text
RSDS
16 random-looking bytes
a counter, called the age
the name of the .pdb file
```

The 16 bytes are a GUID, and the database holds the same ones. A debugger compares them and refuses a database from another build. This is strict and also kind, because names from the wrong build are worse than none. They look right and send you to the wrong function.

It is also how a company can keep the databases of every version it ever shipped on one server. The name and the GUID are the address.

## Dates in disguise

Most formats count their versions as 1, 2 and 3. This one uses birthdays.

```text
20000404    4 April 2000
19990903    3 September 1999
20040203    3 February 2004
```

These are ordinary numbers in the file, each naming the day a part of the format last changed. New programs still write them, so a file made today says it is from 1999.

Some hide better. The table used to look up functions has the version `F12F091A`, which looks like noise. Subtract `EFFE0000` and write the rest in decimal, and it says 19990810, which is 10 August 1999.

The table of texts starts with `EFFEEFFE`, which reads the same from both ends. We have no proof that someone enjoyed that, but we hope so.

## The ghost of a pointer

Our favourite is in that same lookup table. Each record in the file is 8 bytes long. The places of the records are counted as if each were 12.

Nothing in the file is 12 bytes. The number comes from the memory of a 32-bit machine. There, the linker kept each record with one more pointer, which made it 12 bytes, and it saved the places as they were in memory.

Then came 64-bit machines, where the same record is larger. A comment in Microsoft's source explains the choice. Every database must have the same numbers, so the new code calculates what a 32-bit machine would have had. Every tool that writes this format now pretends to have a pointer that it doesn't have, on a machine that it isn't.

That is not a mistake. It is what keeping a promise looks like after enough years.

## Counting down to nothing

One more, because it is charming. Records in the list of types must start at a multiple of 4, so there are gaps to fill. Others would use zeros. Here a gap of three bytes is filled like this.

```text
F3 F2 F1
```

Each byte says how many are left until the next record. Even the emptiness gives directions.

## Learning to write one

For many years the format had no public description. There was a library from Microsoft to read it, and people worked out the rest by staring at files. Then Microsoft put its source online, to help other compilers, with a sentence we like. It says that source code is the ultimate documentation. The LLVM project turned a lot of it into real pages.

That is why qdx can [write such a file]({{< relref "/reference/commands" >}}) itself, on any machine it runs on. It greets you, it has the dates, and it counts in twelves.

You could call all this clutter. We think it is closer to the rings of a tree. Each odd number was a good reason once, and somebody still depends on it. The [program itself]({{< relref "/blog/inside-an-executable" >}}) has rings of its own.

If you want to see for yourself, read [Microsoft's source](https://github.com/microsoft/microsoft-pdb) and [LLVM's description](https://llvm.org/docs/PDB/index.html).
