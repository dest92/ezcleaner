# Antipatterns

What to avoid in a program that deletes files, and how to find it. The rules behind these rows are in [conventions](conventions.md). Commands run from the repository root; a hit is a place to read, not a finding.

## Deleting

| Avoid | Do instead | How to spot it |
| --- | --- | --- |
| `Fs.remove_tree` on user data | Remove enumerated files one at a time, each with its own check and outcome | `git grep -n -e remove_tree -e remove_all -- platform app` |
| Building the delete list again at clean time | Clean exactly the previewed items; anything new waits for the next scan (managed exception: [safety.md](safety.md#advanced)) | A `list` or a glob reachable from the clean function |
| Check a path, then act on the same string later | Bind the check to the object that is acted on, as `docs/safety.md` requires | A `lstat` or `exists` followed by `remove` with the same `str` |
| Checking only the last component for links | Check every component from the root down. `lstat("link/file")` is an ordinary file | A link test applied only to leaves |
| `is_link` as "safe to enter" | Require positive proof of an ordinary folder. Cloud placeholders and other reparse points are not reported as `.Symlink` | `!is_link(..)` used as permission |
| Prefix tests on text: `p.starts_with(root)` | Compare whole components; `C:/Temp2` starts with `C:/Temp` | `git grep -nF -e starts_with -e 'contains(' -- core platform` |
| Trimming, lowercasing or repairing a name until it matches | Skip the name. Windows opens `"link "` as `link`, so text and object differ | `trim`, `to_lower` or `replace` on a path before a check |
| A root from `TEMP` or another variable, used as is | Treat it as untrusted input to the root check | `git grep -nF 'Env.' -- platform` |
| `cmd`, `powershell`, `del` or `rd` | A direct call with a typed result; a shell parses names again | `git grep -nF -e Process -e cmd.exe -e powershell -- '*.blood'` |
| Denylist: "everything except Documents" | Allowlist; the unknown case returns skip | A `match` or `if` whose final branch permits |
| "Freed 3 GB" from preview sizes | Report what each outcome confirms; hard links and pending deletes free nothing | A total computed before the clean and shown after it |
| Retrying with more force: clearing read-only, elevating, on reboot | Skip and show the reason | A second mutation inside a `catch` |

## Errors and state

| Avoid | Do instead | How to spot it |
| --- | --- | --- |
| `is_link(p) ?? false` | Turn the failure into a skip reason. Lint does not report this | `git grep -nF '??' -- core platform app`: read each one |
| `Bin.dispose(p)?` in a loop | One outcome per item; `?` drops the results of the items already deleted | `?` inside a `for` that mutates |
| `catch { _ => .. }`, `let _ = try ..` | Name the error, and return or record it | Lint: `silent_catch`, `empty_catch_swallow`, `silent_try_discard` |
| `_ =>` on our own enums | Name the variants. Lint does not report this | `git grep -nF '_ =>' -- core platform app` |
| `now - modified` | Compare first; a file dated in the future traps with `integer_overflow` | `-` between values read from disk |
| `n.to_u32()` on a size or count | Range-check; 4 GiB + 1 becomes 1 | `git grep -nE '\.to_[ui][813][62]?\(' -- platform` |
| Writing a setting before its old value is saved | Save, flush, write, read back | A registry or power write without a completed save above it |
| `scanning: bool, cleaning: bool, done: bool` | One phase enum | Two or more `bool` fields in `State` |

## Runtime and performance

| Avoid | Do instead | How to spot it |
| --- | --- | --- |
| File, FFI or blocking channel calls in `draw` or `on` | A worker, or small steps: [blood-ui skill](../.claude/skills/blood-ui/SKILL.md) | `needs { std.sys.Fs }` on `on`; `.recv()` or `.send(` in `app` |
| Re-arming a timer while idle | Re-arm only while a job runs | `cmds.after` outside a busy branch |
| One message per file | Batches, or the latest total | `send` inside the walk loop |
| `v.get(i)` in a loop, `v.remove(0)` | `for x in v`; a cursor or `pop` | `git grep -nF -e '.get(' -e 'remove(0)' -- core platform app`, inside loops |
| A second `lstat` for data that `list` already returned | Reuse `DirEntry.kind` to discard early; keep the check that guards the deletion | Two metadata calls for one item before the preview |
| "Faster" without numbers, or a green `blood profile --compare` on Windows | Evidence from the [review skill](../.claude/skills/blood-code-review/SKILL.md), pass 7. That comparison has no counters on Windows | A performance claim without a command |

## Generated-code smells

| Avoid | Do instead | How to spot it |
| --- | --- | --- |
| Options, variants, caps or parameters for later | Delete them; add them with their first caller | An enum variant never built, a field never read, a parameter with one value at every call |
| Wrapper that only forwards, or a service with a single layer | Call the thing directly | `blood map --smells <package>`: `one_caller_wrappers`, `wrapper_ratio` |
| Helpers that only tests call | Check callers; never delete one used by a regression. Intentional eval changes need the [RDD trailer](rdd.md#what-integration-verifies) | `blood map --smells <package>`: `zero_prod_callers`; `blood lint --dead` |
| A comment that repeats the next line, or tells what the agent changed | Delete it, or state the reason | Comment and code share their words; "now", "new", "updated", "as requested" |
| A check repeated in every layer "to be safe" | Once where the evidence is created, once where the object is deleted; name both in the spec | The same condition in `app`, `core` and `platform` |
| A test that restates a constant, or checks that the fake returns what it was told | Test a decision or an effect | The test passes with the function body replaced by a constant |
| A test without a real assertion | Assert the state. Lint finds `assertless_test`, but a lone `?` satisfies it | A test whose only check is `?` |
| Test edited to match the new output | Fix the code, or change the spec first | Test and code changed in the same commit with no spec change |
| Comments or reports that claim an unproven guarantee ("atomic", "safe", "never") | Name the test that proves it, or remove the word | `git grep -niE -e atomic -e always -e never -e guarantee -- '*.blood'` |
| Invented API names | `blood map --sig`, `blood show --sig` | `blood test` passes and `blood check` fails: tests compile only what they reach |
