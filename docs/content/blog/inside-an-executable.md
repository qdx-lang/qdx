---
title: What is inside an executable
date: 2026-12-26T09:00:00Z
description: A program is a file with an address book, some leftovers from DOS and a place for its icon. Here is what the bytes are and where they come from.
---

The smallest program most of us write prints one word.

```qdx
fn main() -> i64 {
  print("hello")
}
```

The processor needs only a few instructions for that. The file on the disk is always larger, in every language. So what is the rest of it?

## A letter to the system

A processor cannot open a file. The system does that, and it knows nothing about your program. It doesn't know which bytes are code, where they belong in memory or which one runs first.

So a program file begins with a letter to the system. It says what kind of machine the program is for, which parts of the file go where in memory, what may be done with each part, and where to start. On Linux the letter is called ELF, and on Windows it is called PE. They look different and say the same things.

The start is not `main`. Something has to run before it, to prepare a stack and read the arguments, and something has to run after it, because `main` returns and there is nobody above it to return to. The program must ask the system to end it. Every language puts that small frame around your code, and most never mention it.

## Why there are holes

Look at a program in a hex editor and you'll find long rows of zeros. They are there because of how memory is protected.

Memory is handed out in pages, usually of 4,096 bytes. A page as a whole can be read, written or run. Code should run but never change, and data may change but should never run, so the two can't share a page. The simplest way to keep them apart is to start each one on a new page in the file too, and to fill the gap with zeros.

A tiny program can be mostly gap. That is why a hello world written in assembly, by hand, can still be thousands of bytes long. Its author wrote every instruction, and the linker added the holes.

## The oldest bytes in Windows

Every Windows program starts with the same two letters.

```text
4D 5A    M Z
```

They are the initials of Mark Zbikowski, who worked on MS-DOS at Microsoft. The letters marked a DOS program, and they never left.

When Windows got a format of its own, people still started programs from DOS by mistake. So each Windows program got a small DOS program at its front, whose only job is to say that it can't run there. Most linkers still add it today. A number at byte 60 tells Windows where the real letter begins, and that one starts with `PE`.

After it comes a table of sections. A usual program has these.

| Section | What it holds |
| --- | --- |
| `.text` | The code |
| `.rdata` | Texts and numbers that never change |
| `.data` | What the program changes while it runs |
| `.idata` | What it borrows from Windows |
| `.reloc` | What to correct when it is loaded at another address |
| `.rsrc` | Its icon, its version and other things that are not code |

In the file, each section is usually filled up to a multiple of 512 bytes, which was the size of a sector on the disks of that time. The disks have changed, and the number stayed.

## Borrowing from Windows

On Linux a program can ask the kernel directly. Each request has a number, and Linux promises that the numbers never change.

Windows makes no such promise. The numbers can move from one version to the next, and only its own libraries know them. So a program doesn't carry numbers. It carries names.

That is the `.idata` section. It is a list of libraries, such as `kernel32.dll`, and the functions wanted from each. Beside every name is an empty slot. When Windows loads the program, it finds each function and writes its address into the slot. A call in your code is a jump through that slot.

This is why a program can use so much of Windows natively, with nothing in between. A window, a sound, the registry or the clock is a name in that list. No header file ends up in the program. A header only tells the compiler what the function looks like.

## Where the icon lives

An icon looks like something Windows keeps next to a program. In fact it is inside, in `.rsrc`.

That section is a small tree, three levels deep. The first level is the type of thing, the second is which one, and the third is the language. Follow it down and you reach some bytes. Windows reads this tree without starting the program, which is how Explorer can show a folder full of icons and run none of them.

An `.ico` file is not one picture. It holds the same picture in several sizes, because an icon in a list and an icon on the desktop need different drawings. It starts with a short table, with one row for each picture.

```text
in the .ico file       16 bytes a row

width height colours - planes bits
size of the picture
where it starts in the file
```

Inside a program there is no `.ico` file any more. Each picture becomes a thing of its own in the tree, with type 3 and a number. The table becomes one more thing, with type 14. Only its last column has to change. A place in a file means nothing now, so the row says which picture it means by its number.

```text
in the program         14 bytes a row

width height colours - planes bits
size of the picture
number of the picture
```

That is the whole trick. To give a program an icon you read a table, cut the file into pictures, number them, and write the table back with two bytes fewer in each row. Explorer finds the table, picks the size that fits best and follows the number.

There is a nice detail in the width. It is one byte, so it can say at most 255, but the largest icon is 256 wide. A width of 0 means 256.

The same tree holds the version you see under Properties, and a short text called the manifest, in which a program tells Windows which versions it was written for.

One thing is missing from all this, and that is the names of your functions. Windows keeps those in [a file of their own]({{< relref "/blog/the-file-that-remembers-names" >}}), which is even stranger.

## Why Linux has almost none of this

Take the same program to Linux and most of that list is gone. The kernel wants to know which bytes to load, what may be done with them and where to start. A header and one entry in a table can be enough. Even the sections are optional there, because they are for linkers and debuggers, and the kernel never looks at them.

Linux programs have icons and versions too. They are just kept by somebody else.

| | On Windows | On Linux |
| --- | --- | --- |
| Asking the system | Names in the program | Fixed numbers in the code |
| Icon | In the program | A small text file for the desktop names it |
| Version | In the program | The package manager knows it |
| Systems it was written for | In the manifest | Nobody asks |

The reason is how programs travel. A Windows program often comes alone. Somebody downloads one file, puts it on the desktop and clicks it, and Windows has only that file to learn from. So the file must introduce itself.

A Linux program usually comes in a package, from people who built it for that system. The package says what it is, which version, what it needs and where its icon goes. The program can stay silent, because its papers travel beside it.

There is also the question of who is asking. Linux is a kernel, and the desktop is another project that the kernel knows nothing about. Windows is both, made by one company, so the loader, the desktop and the debugger could all agree to read the same file.

Neither is the better idea. One puts the knowledge in the file, and the other puts it around the file.

## Why we write all of it

A Windows program runs without most of these things. It just isn't treated like one of the family. It has a blank icon, its Properties are empty, and without a manifest Windows may take it for a program from many years ago and quietly pretend to be an older Windows.

So for qdx, supporting Windows can't mean only that the code runs. A program should look at home there, and that takes everything Windows expects to read. On Linux, being at home means the opposite. The best file is the one that says little and gets out of the way.

In many languages the Windows part is a job for a second tool, called a resource compiler, and a third one, the linker, puts its result in the file. That is history and not a law. The format is a table, and a compiler that writes the file itself can write that table too.

That is how we like to build qdx. The compiler writes the whole file, from the first letter to the last icon. So a program can [declare its icon]({{< relref "/reference/language/programs" >}}) in its own source, like any other constant, and a broken icon file is a mistake the compiler can point at, even on a Linux machine.

It also keeps us honest. When you write every byte yourself, you have to know why it is there. Some are there because of a page, some because of an old disk, and two of them because of a man called Mark.
