---
title: Environment
weight: 12
---

Environment variables, the environment handed to child processes, and the standard user directories are in `std/env/` and take the address `@std/env`.

An `Env` is an ordered list of `EnvVar` values. Names are compared by case on Linux, and without regard to ASCII case on Windows. When a name appears more than once, the last entry wins. `lookup` tells a missing name from a variable whose value is the empty string. Reading the process environment returns a `Result` with `EnvError`, because a name or value on Linux may not be valid UTF-8.

```text
record EnvVar { name: string, value: string }
record Env { vars: Vec[EnvVar] }
union EnvMode { InheritEnv(), ClearEnv() }
union EnvError {
  Missing(name: string), InvalidName(name: string), InvalidValue(name: string),
  MissingEquals(text: string), NotText(name: bytes)
}
```

| Function | Result | Meaning |
| --- | --- | --- |
| `empty_env@std/env()` | `Env` | An environment with no variables. |
| `valid_name@std/env(name: &string)` | `bool` | Whether `name` is nonempty and holds neither `=` nor a zero byte. |
| `parse_entry@std/env(text: &string)` | `Result[EnvVar, EnvError]` | Reads `NAME=value` at the first `=`, giving `MissingEquals`, `InvalidName` or `InvalidValue` when it is not a valid entry. |
| `entry_text@std/env(var: &EnvVar)` | `string` | The `NAME=value` form of `var`. |
| `env.lookup(name: &string)` | `Option[string]` | The value of `name`, or `None()`. An empty value is `Some(value: "")`. |
| `env.value_or(name: &string, fallback: string)` | `string` | The value of `name`, or `fallback` when the name is missing. |
| `env.require(name: &string)` | `Result[string, EnvError]` | The value of `name`, or `Missing` when it is absent. |
| `env.contains(name: &string)` | `bool` | Whether `name` is present, even when its value is empty. |
| `env.with_entry(name: string, value: string)` | `Env` | A copy of `env` with `name` set to `value`, replacing any existing entry of that name. |
| `env.without_entry(name: &string)` | `Env` | A copy of `env` without any entry named `name`. |
| `env.with_changes(mode: &EnvMode, removed: &[string], overrides: &[EnvVar])` | `Env` | Builds the environment for a child: `InheritEnv` keeps `env` and applies removals and overrides, `ClearEnv` keeps only overrides. A later override of the same name wins. |
| `env.expand(text: &string)` | `string` | Replaces `$NAME` and `${NAME}` with values from `env`, writes `$$` as `$`, replaces a missing name with nothing, and leaves an unclosed `${` as it is. |
| `env.paths(name: &string)` | `Vec[string]` | Splits the value of `name` into path entries, empty when it is missing. |
| `split_paths@std/env(value: &string)` | `Vec[string]` | Splits a path list at the platform separator (`:` on Linux, `;` on Windows) and skips empty entries. |
| `join_paths@std/env(entries: &[string])` | `string` | Joins path entries with the platform separator. |
| `merge_env_entries@std/env(base: &[EnvEntry@std/os/sys/process/types], removed: &[bytes], overrides: &[EnvEntry@std/os/sys/process/types])` | `Vec[EnvEntry@std/os/sys/process/types]` | The byte-level merge used when starting a child process, with the same platform case rules and last override winning. |
| `current@std/env()` | `Result[Env, EnvError]` | This program's environment. Uses `io`. |
| `variable@std/env(name: &string)` | `Result[Option[string], EnvError]` | The value of one variable in this program's environment, or `None()` when it is missing. Uses `io`. |
| `env.home_dir()` | `Option[string]` | The user's home directory from `HOME` on Linux, or `USERPROFILE` (or `HOMEDRIVE` and `HOMEPATH`) on Windows. |
| `env.cache_dir()` | `Result[string, EnvError]` | The user's cache directory: an absolute `XDG_CACHE_HOME` or `HOME/.cache` on Linux, `LOCALAPPDATA` or `USERPROFILE/AppData/Local` on Windows. |
| `env.config_dir()` | `Result[string, EnvError]` | The user's configuration directory: an absolute `XDG_CONFIG_HOME` or `HOME/.config` on Linux, `APPDATA` or `USERPROFILE/AppData/Roaming` on Windows. |

```qdx
fn main() -> i64 {
  let env = Env@std/env(vars: [
    EnvVar@std/env(name: "MODE", value: "fast")
  ].to_vec());
  let parsed = parse_entry@std/env("KEY=value").unwrap();
  print("{} {} {}", env.lookup("MODE").unwrap_or("missing"), env.value_or("OTHER", "slow"), entry_text@std/env(&parsed));
  print("{} {}", env.expand("mode=$MODE"), env.paths("PATHS").is_empty());
  0
}
```

```output
fast slow KEY=value
mode=fast true
```
