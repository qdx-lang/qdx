# What an executable says about itself

Status: proposed 6 December 2026, with the form of the declarations decided the same day. Steps 1 and 2 are built. A program can state its name and version, and on Windows its icon, in its own source, and the compiler writes them into the executable. No build script or resource compiler runs beside it. The same declaration gives the same result on every OS wherever the OSes have a place for it, and the design says where they do not.

## Why the compiler can do it

qdx writes its executables itself, with no linker, so whatever goes into the file is the compiler's to place. In Rust, `rustc` knows nothing of Windows resources, and a program that wants an icon adds a `build.rs` that runs a crate such as `winres` or `embed-resource`, which compiles a `.rc` file and hands the result to the linker. qdx needs none of that, since `embed(path)` already reads a file into a constant at compile time and the PE writer already lays out sections.

## What each OS keeps in the file

| Kind | Linux | Windows | Mirrored |
| --- | --- | --- | --- |
| Name and version | The note section `.note.package` | The section `.pkgnote`, and a `VERSIONINFO` resource | Yes |
| Icon | Nothing. Desktops find icons through a `.desktop` file and icon theme directories outside the program. | An icon resource | No |
| Manifest | Nothing a program sets. The nearest things, such as GNU property notes, belong to the compiler. | A manifest resource | Not needed |

**Name and version** follow UAPI.8, "Package Metadata for Executable Files", from the UAPI group (https://uapi-group.org/specifications/specs/package_metadata_for_executable_files/). It is one JSON object, written as NUL-terminated UTF-8, in the ELF note section `.note.package` with the owner `FDO` and the note type `0xcafe1a7e`, and in the PE section `.pkgnote`. Its keys include `name`, `version`, `type`, `os`, `architecture` and `debugInfoUrl`, and none is required. On Linux, `systemd-coredump` shows it for a program that crashed, and `systemd-analyze inspect-elf` and `readelf --notes` print it. The linkers bfd, gold, mold and lld write it with `--package-metadata=`. Explorer does not read `.pkgnote`, and shows a file's name and version only from its `VERSIONINFO` resource, so on Windows the compiler writes both from the one declaration.

**The icon** has no place inside a Linux executable that anything reads. A declaration that Linux quietly dropped would hide what happens, so the icon is declared in the `windows` branch of a `target os` block. If qdx later produces what Linux desktops read, such as a `.desktop` file or an AppImage, the icon can become portable then, as a design of its own.

**The manifest** switches Windows behaviour for the program, such as which release it is written for. It is the compiler's, not the program's, since the switches it needs follow from the runtime. The compiler keeps it as a file beside the PE writer, read with `embed`, so it stays editable as XML.

## The resource section

Every Windows resource sits in one `.rsrc` section, behind a directory of three levels, by type, then by name or number, then by language, which leads to the bytes. The format is the same for every type, so the PE writer takes a list of resources, each a type, a number and its bytes, and has no case of its own for any kind. The manifest is type 24 with number 1. An icon file holds several images, which become one icon resource each, type 3, and a group resource, type 14, that lists them. `VERSIONINFO` is type 16, a tree of its own of fixed fields and strings.

## Declaring them

This is one of the few things only the compiler can do, since no library writes the executable, so it is a primitive under the rule in `roadmap.md` that the compiler knows only primitives. It reads the values and places them, and knows nothing of what a program does with its name or icon.

Only the program being built declares them, the directory that holds `main`, as Rust allows them only in a binary crate. A library that gave every program using it an icon would be a surprise, so a declaration found anywhere else is refused.

The form follows where a thing applies, decided by the owner on 6 December 2026. What every OS keeps is a note on `main`, outside any `target os` block, since it holds on every target. What only one OS keeps is a constant in that OS's branch, beside the rest of that OS's code.

```qdx
#[name = "mosaic", version = "1.2.0"]
fn main() -> i64 { 0 }

target os {
  linux => { },
  windows => {
    const icon = embed("art/mosaic.ico")
  }
}
```

The compiler reads `name` and `version` from the notes on `main`, and `icon` from a constant of that name in the `windows` branch of the program's directory. Both are worked out while compiling, as `embed` already is, so the compiler reads them without running anything. A note on `main` other than these two is refused, since nothing else reads one, and `language.md` names `main` as the exception to notes having no effect by themselves. An `icon` that is not an icon file is refused where it is declared.

## Rules

- **The version.** `VERSIONINFO` holds a version as four numbers of 16 bits each, and UAPI.8 holds any text. A version written as one to four numbers separated by dots, each at most 65,535, fits both, so anything else is refused with that reason.
- **The name** is printable ASCII without `"` or `\`, so it needs no escaping in JSON and becomes UTF-16 for `VERSIONINFO` byte by byte. A wider name waits for qdx to convert text to UTF-16, which the Windows branches of `std` need anyway.
- **Both or neither.** A name without a version, or the other way round, is refused, since `VERSIONINFO` needs both.
- **The layouts.** UAPI.8 puts the JSON, terminated with a NUL and padded to four bytes, in an ELF note owned by `FDO` of type `0xcafe1a7e`, in a 4-byte aligned section that is loaded, and in a PE section `.pkgnote` as the JSON alone, terminated with a NUL. The specification does not say whether Linux readers need a `PT_NOTE` program header, so the ELF writer gives one, which also keeps the note in a core dump.
- **The keys qdx writes.** `name`, `version` and `architecture` follow from the declaration and the target. `os` and `osVersion` describe a distribution's package, which a qdx program is not, so they are left out.

## Order of work

1. Built: the general `.rsrc` writer in `compiler/codegen/exec/pe/resources.qdx`, with the compiler's manifest, `manifest.xml` beside it, as its first resource, declaring Windows 10 and 11 as supported. The section comes after the code, so it moves nothing the code refers to. It answered whether a manifest lets Windows load a program whose header asks for a subsystem above 6.2. It does not. Build 26300 reads the embedded manifest, since a copy with broken XML fails to start, and still refuses the program with a header of 6.3 or 10.0, as it does without one. The header keeps asking for 6.2, and the check of the build in the start routine stays the only check of the floor.
2. Built: the `name` and `version` notes on `main`, read in `compiler/check/package`, written as UAPI.8 JSON by `compiler/codegen/exec/package` on both targets and as `VERSIONINFO` on Windows. `systemd-analyze inspect-elf` and `readelf --notes` read the Linux note, and Windows reads the version information, as PowerShell's `VersionInfo` shows. A program without the notes compiles to the same bytes as before.
3. The icon, once step 7 of `targets.md` adds the `windows` branch it is declared in.
