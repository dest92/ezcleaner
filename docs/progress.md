# Progress

## 2026-12-26: toolchain spike and harness

Verified on Windows 11 x86-64 with Blood 0.0.23 and LLVM 23.1.7:

- `pkg/ui` opens a native window: 1.3 MB executable, no measurable idle CPU over 3 s, 162 MB working set. Memory needs work.
- FFI reaches Win32 with `libs: ["shell32"]` (`SHQueryRecycleBinW`).
- `Fs.list` and `Fs.lstat` report an NTFS junction as `Symlink`; `Fs.remove_tree` removed the junction and left its target intact.
- `caps` are enforced: a dependency that needs `.Fs` is refused unless granted.

Next: research, safety contract, project skills and gates.
