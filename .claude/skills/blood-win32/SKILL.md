---
name: blood-win32
description: Use when calling a Windows API from Blood - extern service, UTF-16 strings, @repr(C) structs, ffi symbols and libs, GUI subsystem flag, or an FFI, link or service_wiring error. Includes a working SHQueryRecycleBinW call.
---

# Win32 from Blood

Verified: [examples/recycle_bin.blood](examples/recycle_bin.blood) and its [tests](examples/recycle_bin_tests.blood) checked, passed and ran (read-only query) with Blood 0.0.23 on Windows x64 in a scratch workspace outside the repo (2026-12-26).

Docs: `blood guide ffi`. Only `platform` may call Win32 (AGENTS.md). Anything that writes or deletes is out of bounds on the real machine.

## Manifest of the package that declares the service

```blood
ffi: Ffi {
    symbols: ["SHQueryRecycleBinW"]
    windows: Link { libs: ["shell32"] }
}
```

- Every imported C symbol must be in `symbols`.
- Missing symbol: `blood check` can still say ok, while `test`/`build` report `ffi.symbols does not admit C symbol ..`.
- Missing lib: `check` says ok; `build` fails with `lld-link: error: undefined symbol`. `check` alone proves nothing for FFI: run both `blood test` and `blood build`.

## Declaring

```blood
@repr(C) @derive(Copy)
pub struct RbInfo {
    pub cb: u32 = 24
    pub bytes: i64 = 0
    pub items: i64 = 0
}

pub extern service Shell32 {
    fn query_recycle_bin(@ptr root: Option<[u16]>, mut info: RbInfo) -> i32 = "SHQueryRecycleBinW";
}
```

| C parameter | Blood |
|---|---|
| `const S *` / `S *` | `s: S` / `mut s: S` (flat `@repr(C)` struct) |
| nullable `const WCHAR *` | `@ptr x: Option<[u16]>` (`.None` is NULL) |
| pointer + `size_t` length | `x: [T]` (adds the length argument) |
| `HRESULT`, `BOOL`, `DWORD` | `i32`, `i32`, `u32` |

Test the struct size: `assert std.mem.size_of<RbInfo>() == 24`. Check packing in the SDK header; some are `pack(1)` on x86 only.

## UTF-16

```blood
let wide: Vec<u16> = std.sys.utf8_to_utf16_nul(root)
read(.Some(wide.view_of()))?
```

NUL-terminated output. Back to UTF-8: `std.utf16.utf16_to_utf8_strict(units)` (no NUL in `units`). Bind the `Vec` to a local so it outlives the call.

## Providing: in `main`, not in `needs`

```blood
pub fn main() -> u8 needs { std.sys.Stdio } {
    provide { Shell32 } {
        ..
    }
}
```

Listing it in `main`'s `needs` gives `a program entry cannot list .. in its own needs`. Helpers do write `needs { Shell32 }`; tests `provide { Shell32 }`.

## Calling it from another package

```blood
deps: [Dep { name: "win", caps: [.Stdio], allow_ffi: true }]
```

Without `allow_ffi` the `provide` fails with `package does not declare capability .Ffi`. `caps` must cover what the dependency declares (`.Stdio` here comes from the example's `main`). Never write `.Ffi` in `caps`.

## GUI subsystem

`ffi: Ffi { windows: Link { ld_flags: ["-Wl,/SUBSYSTEM:WINDOWS"] } }` in the executable's manifest: no console window, and no visible stdout.
