---
title: Code for each OS
weight: 13
---

## a 'target os' block has no branch for ...

```qdx
target os { }

fn main() -> i64 { 0 }
```

```error
a 'target os' block has no branch for linux, windows. Give a branch for every OS
```

A [`target os` block]({{< relref "/language/modules#code-for-each-os" >}}) has a branch for each OS the compiler builds for, and the message names the ones it lacks. Add a branch for each, holding that OS's version of the declarations.

## a 'target os' block has no catch-all branch

```qdx
target os {
  _ => {
    const path_separator = "/"
  }
}

fn main() -> i64 { 0 }
```

```error
a 'target os' block has no catch-all branch. Give a branch for every OS
```

A branch for any other OS would hide the OSes that need code of their own. Name each OS.

## no OS named ...

```qdx
target os {
  linux => {
    const path_separator = "/"
  },
  macos => {
    const path_separator = "/"
  }
}

fn main() -> i64 { 0 }
```

```error
no OS named 'macos'. The compiler targets linux, windows
```

The branch names an OS the compiler cannot build for. Remove it, or check the spelling against the OSes the message lists.

## has two branches in this 'target os' block

```qdx
target os {
  linux => {
    const path_separator = "/"
  },
  linux => {
    const line_end = "\n"
  }
}

fn main() -> i64 { 0 }
```

```error
'linux' has two branches in this 'target os' block
```

Each OS has one branch in a block. Put the declarations of both into one branch.

## a 'target os' block sits at the top level of a file

```qdx
target os {
  linux => {
    target os {
      linux => {
        const path_separator = "/"
      }
    }
  }
}

fn main() -> i64 { 0 }
```

```error
a 'target os' block sits at the top level of a file, not inside another
```

A branch already holds the declarations of one OS. Move the inner block's declarations into the branch.

## is declared only in a branch for ...

```qdx
target os {
  linux => {
    fn page_size_hint() -> i64 { 4096 }
  },
  windows => { }
}

fn main() -> i64 { page_size_hint() }
```

```error
'page_size_hint' is declared only in a branch for linux, so code outside such a branch cannot use it
```

Every build checks the program for every OS, so code outside a branch, or in a branch for another OS, can use only what that OS declares too. Declare the name in every branch, or call it only from the branch that declares it.

## runs a Linux system call, so it cannot be built for ...

```text
'raw_kernel_call' runs a Linux system call, so it cannot be built for x86_64-windows
```

Raised when a program built with `--target x86_64-windows` reaches `raw_kernel_call`, which has no meaning on Windows. The position is the call. A function of `std` that reaches the OS, such as `print` or `read_file@std/io`, uses the Windows branch of its `target os` block when built for Windows, so it never meets this. Until that branch is written it stops while running instead, as in `std/sys/fs: 'standard_output' is not built for Windows yet`.

## is not built for ... yet

```text
'raw_arg_count' is not built for x86_64-windows yet
```

Raised when a program built with `--target x86_64-windows` reaches `raw_arg_count` or `raw_arg`, directly or through `arg_count` and `arg`, since a Windows program cannot read its arguments yet. The position is the call.
