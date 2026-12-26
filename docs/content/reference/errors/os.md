---
title: Code for each OS
weight: 13
---

Messages about `target os` blocks, functions of a system library and the icon of a Windows program.

## a 'target os' block has no branch for ...

```qdx
target os { }

fn main() -> i64 { 0 }
```

```error
a 'target os' block has no branch for linux, windows. Give a branch for every OS
```

A [`target os` block]({{< relref "/reference/language/modules#code-for-each-os" >}}) has a branch for each OS the compiler builds for, and the message names the ones it lacks. Add a branch for each, holding that OS's version of the declarations.

## a 'target os' block has no catch-all branch

```qdx
target os {
  _ => {
    const path_separator: string = "/"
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
    const path_separator: string = "/"
  },
  macos => {
    const path_separator: string = "/"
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
    const path_separator: string = "/"
  },
  linux => {
    const line_end: string = "\n"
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
        const path_separator: string = "/"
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

Raised when a program built with `--target x86_64-windows` reaches `raw_kernel_call`, which has no meaning on Windows. The position is its declaration in the `extern qdx` block. A function of `std` that reaches the OS, such as `print` or `read_file@std/os`, uses the Windows branch of its `target os` block when built for Windows, so it never meets this.

## calls into ..., so it cannot be built for ...

```qdx
extern "ntdll.dll" {
  fn NtClose(handle: i64) -> u32 using (io)
}

fn main() -> i64 { i64(NtClose(0)) }
```

```error
'NtClose' calls into ntdll.dll, so it cannot be built for x86_64-linux
```

Raised when a Linux build reaches a function of an [`extern` block for a library]({{< relref "/reference/language/modules#calling-a-system-library" >}}), which only a Windows program can call. The position is its declaration in the block. Put the block in the `windows` branch of a `target os` block and give the `linux` branch its own version of the function that calls it.

## is not the file name of a library

```qdx
extern "qdx" {
  fn raw_args() -> pointer using (io)
}

fn main() -> i64 { 0 }
```

```error
'qdx' is not the file name of a library, so write the name with its extension, as in "ntdll.dll"
```

An `extern` block names a library as its file is named, extension included. The primitives of the compiler are declared with the bare word, as in `extern qdx { ... }`. A block that names neither, such as `extern ntdll { ... }`, is refused with `'extern' takes 'qdx' or the file name of a library, as in extern "ntdll.dll" { ... }`.

## must be an integer or a pointer

```qdx
extern "ntdll.dll" {
  fn NtClose(handle: string) -> u32 using (io)
}

fn main() -> i64 { 0 }
```

```error
'NtClose' calls into ntdll.dll, so its parameter 'handle' must be an integer or a pointer
```

A call into a library passes each argument in one register, so it carries only an integer type or a `pointer`. Pass the address of a value with `raw_addr` and its length as a number. A result other than an integer, a `pointer` or nothing is refused in the same way, with `'NtClose' calls into ntdll.dll, so it must return an integer, a pointer or nothing`.

## is declared again with different types

```qdx
extern "ntdll.dll" {
  fn NtClose(handle: i64) -> u32 using (io)
}

target os {
  linux => { },
  windows => {
    extern "ntdll.dll" {
      fn NtClose(handle: pointer) -> u32 using (io)
    }
  }
}

fn main() -> i64 { 0 }
```

```error
'NtClose' in ntdll.dll is declared again with different types, but a library exports only one function by that name
```

A function of a library is one function wherever it is declared, so every declaration of it, in any directory or branch, must agree on its types. Declare it once, or give each declaration the types the library gives it.

## 'icon' is the program's Windows icon

```qdx
const icon: bytes = "not an icon"

fn main() -> i64 { 0 }
```

```error
'icon' is the program's Windows icon, so it is declared in the windows branch of a target os block
```

A constant named `icon` in the program's own directory is the icon Windows shows for the program, and only a Windows executable has a place for one, so it is declared in the `windows` branch of a `target os` block, as in `const icon: bytes = embed("art/app.ico")`. A constant named `icon` in any other directory is an ordinary constant.

## 'icon' is not an icon file

```qdx
fn main() -> i64 { 0 }

target os {
  linux => { },
  windows => {
    const icon: bytes = "not an icon"
  }
}
```

```error
'icon' is not an icon file, so Windows could not show it
```

The program's `icon` holds the bytes of a `.ico` file, which lists one or more images and where each lies in the file. It is refused where it is declared, on any machine, when those bytes are not such a file or an image lies past their end. An `icon` that holds a number or a `bool` is refused with `'icon' holds the bytes of an icon file, as in const icon: bytes = embed("art/app.ico")`.
