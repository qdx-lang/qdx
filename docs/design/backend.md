# Backend module separation (`B1`)

Status: approved, 20 December 2026. Scheduled right after `G1` (and `G0` world/engine removal) as a behaviour-preserving structural refactor, ahead of `B2` (`lir.md`).

## Problem

Today `compiler/codegen/` (~12,500 lines) bundles four distinct responsibilities under one directory:

1. **Function code generation (`compiler/codegen/function/`, ~6,000 lines):** Register allocation, operator/call/body emission, and x86 instruction selection.
2. **Embedded runtime and OS startup code (`compiler/codegen/program/runtime/`, `compiler/codegen/program/values/`, and `compiler/codegen/exec/{start,memory,machine,floats,profile}/`):** Machine-code routines for program startup, heap/stack growth, signal/SEH handlers, region copy/scan, `bytes_order`, and closure stubs.
3. **Internal linking and layout (`compiler/codegen/program/{layout,count}/`, `compiler/codegen/program/program.qdx`):** Reachability from `main`, constant/stop pools, watched-instruction tables, `--count-instructions` instrumentation, layout seeding, and address/relocation resolution.
4. **Executable container packaging (`compiler/codegen/exec/{elf,pe,pdb,package,symbol}/`):** Writing ELF, PE, PDB, UAPI.8 package metadata, and symbol tables.

In particular, `compiler/codegen/exec/` mixes pure file-format writers (`elf`, `pe`, `pdb`, `package`, `symbol`—already leaf modules with zero dependency on `ir`, `check`, or `x86`) with OS-specific x86 startup/signal machine code. Separating these responsibilities along clean module boundaries keeps every layer focused, enforces acyclicity through qdx's directory-dependency rule (`docs/content/internals/compiler.md`), and prepares the backend for `B2` (`compiler/lir/`).

## Goal

Split the backend into four top-level stages plus shared leaf utilities, with **zero change to generated machine code or executables** (`build/qdx2 == build/qdx3` byte-for-byte on every target):

```text
compiler/ir/  (later: compiler/lir/)
    │
    ├──────────────────────┐
    ▼                      ▼
compiler/codegen/    compiler/runtime/
(function x86)       (OS startup, alloc, region, closure stubs)
    │                      │
    └──────────┬───────────┘
               ▼
        compiler/link/    (reachability, pools, layout, relocations → linked_image)
               │
               ▼
       compiler/binary/   (ELF, PE, PDB, UAPI.8, symbols → executable_files)
```

## Design

### Shared leaf modules

To keep the module graph strictly acyclic (as required by `docs/content/internals/compiler.md`), the small target/encoding primitives shared by `codegen/`, `runtime/`, `link/`, and `binary/` sit as leaf modules below them:

- **`compiler/target/`** (moved from `compiler/codegen/target/`): `target`, `target_named`, `host_target`, `runs_from_memory`, `older_machine`. Used by `codegen/`, `runtime/`, `link/`, and `binary/`.
- **`compiler/x86/`** (moved from `compiler/codegen/x86/`): `code[T]`, `label`, `width`, `layout`, and x86-64 instruction encoders. Used by `codegen/`, `runtime/`, and `link/`.
- **`compiler/link/destination/`** (or `compiler/destination/` if shared by `codegen/` and `runtime/`): `destination`, `code_part`, `imported`, `imports_of`.

### 1. `compiler/binary/` (Executable container formats)

Owns all binary file-format generation and nothing else:

- `compiler/binary/symbol/` (from `codegen/exec/symbol/`)
- `compiler/binary/package/` (from `codegen/exec/package/`)
- `compiler/binary/elf/` (from `codegen/exec/elf/`)
- `compiler/binary/pe/` (from `codegen/exec/pe/`)
- `compiler/binary/pdb/` (from `codegen/exec/pdb/`)
- `compiler/binary/binary.qdx`: exposes `executable(target, image, package, icon, symbols_for) -> executable_files`, `import_addresses`, and `held_program`.

**Boundary rule:** `compiler/binary/` depends only on `compiler/target/` (and `std/`). It knows nothing about `check/`, `ir/`, `lir/`, `x86/`, `codegen/`, or `runtime/`.

### 2. `compiler/runtime/` (Embedded runtime & OS startup code)

Owns every machine-code routine the compiler synthesises around user functions:

- `compiler/runtime/start/` (from `codegen/exec/start/`: Linux/Windows startup, exit, runtime error)
- `compiler/runtime/memory/` (from `codegen/exec/memory/`: `alloc_code`, heap/stack growth)
- `compiler/runtime/machine/` (from `codegen/exec/machine/`: ISA check / `SIGILL` / Windows VEH)
- `compiler/runtime/floats/` (from `codegen/exec/floats/`: `SIGFPE` / Windows VEH)
- `compiler/runtime/profile/` (from `codegen/exec/profile/`: region profiler counters and report)
- `compiler/runtime/entry.qdx` (the `entry_code` currently in `codegen/exec/exec.qdx`)
- `compiler/runtime/regions/` (from `codegen/program/runtime/regions.qdx`: region copy/scan/evacuation)
- `compiler/runtime/bytes/` (from `codegen/program/runtime/bytes.qdx`, `order.qdx`: `new_bytes`, `bytes_order`)
- `compiler/runtime/closures/` (from `codegen/program/values/`: closure descriptors, entry stubs, indirect bridges, function tables)

**Boundary rule:** `compiler/runtime/` emits `list[code_part]` for a target and `shapes`. It does not compile user function bodies and does not format ELF/PE files.

### 3. `compiler/codegen/` (Per-function target code generation)

Slimmed down to compiling user functions (and their layouts/places):

- `compiler/codegen/places/`
- `compiler/codegen/function/`
- `compiler/codegen/codegen.qdx`: emits `list[code_part]` for all functions in `ir_program` (later `lir_program`).

### 4. `compiler/link/` (Internal linker & build orchestrator)

Assembles the `code_part` lists from `codegen/` and `runtime/` into a finished `linked_image` (`code: bytes`, `symbols`, `imports`):

- Reachability from `root` (`main` or `run_tests@std/test`)
- Stop message deduplication and read-only constant pool collection
- `watched` instruction table construction
- Optional `--count-instructions` instrumentation (`count/`)
- Seeded function layout (`--layout-seed`) and address/relocation resolution (`layout/`)
- Top-level pipeline entry points (`emitted_from_checked`, `compiled`) wiring `check → ir (→ lir) → codegen + runtime → link → binary`.

## Order of work

1. **Extract leaf modules (`compiler/target/`, `compiler/x86/`):** Move out of `compiler/codegen/` with zero logic changes; verify `build/qdx2 == build/qdx3`.
2. **Extract `compiler/binary/`:** Move `elf`, `pe`, `pdb`, `package`, `symbol`, and `executable`/`held_program` out of `compiler/codegen/exec/`. Verify `compiler/binary/` has zero imports from `codegen/`, `ir/`, `check/`, or `x86/`.
3. **Extract `compiler/runtime/`:** Move `exec/{start,memory,machine,floats,profile}`, `entry_code`, `program/runtime/`, and `program/values/` into `compiler/runtime/`.
4. **Extract `compiler/link/`:** Move `program/{layout,count}` and `program_image` / `emitted_from_checked` / `compiled` into `compiler/link/`, leaving `compiler/codegen/` focused strictly on function code generation.
5. **Update docs:** Update the module table in `docs/content/internals/compiler.md` and verify `qdx test` and `build/qdx2 == build/qdx3`.
