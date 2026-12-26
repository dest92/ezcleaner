---
name: blood-ui
description: Use when building or changing the ezcleaner window with pkg/ui or pkg/ui/app on Windows - layout (column, row, scroll), labels, buttons, checkbox, switch, progress bar, list rows, styles, dark/light theme, commands, background work that must not freeze the window, and headless UI tests.
---

# pkg/ui on Windows

Verified: [examples/](examples/) compiled with Blood 0.0.23 and their headless tests passed in a scratch workspace outside the repo (2026-12-26); the apps were built with `blood build`, but no window was opened, so looks and input are unverified.

- [app.blood](examples/app.blood): full app (rows, checkbox, switch, progress, scroll, theme, chunked work), tests in [app_tests.blood](examples/app_tests.blood) and [runner_tests.blood](examples/runner_tests.blood).
- [worker.blood](examples/worker.blood): worker thread plus polling, test in [worker_tests.blood](examples/worker_tests.blood).

Docs: `blood guide ui`; sources and README in `%LOCALAPPDATA%\blood\cache\v1\pkgs\<hash>\` (match the hash in `package.lock`). Signatures: `blood map --sig 'ui.View.*'`, `'ui.kit.*'`.

## Manifest

```blood
Dep { name: "ui", source: .Blood, allow_ffi: true, allow_callbacks: ["blood_ui_live_relayout_cb"] }
Dep { name: "ui.app", source: .Blood, allow_ffi: true }
ffi: Ffi { windows: Link { ld_flags: ["-Wl,/SUBSYSTEM:WINDOWS"] } }
```

The first two go in `deps: [..]`. The `ffi` line removes the console: stdout and `dbg` output are not visible.

## Shape

```blood
pub fn draw(s: State, mut v: ui.View<Msg>) { .. }
pub fn on(mut s: State, move msg: Msg, mut cmds: ui.Cmds<Msg>) { match move msg { .. } }
pub fn main() -> u8 {
    provide { ui.WindowHost } { ui.app.run("Cleanup", 480.0, 640.0, State {}, draw, on) }
}
```

(`..` marks elided code.) `run` returns 0 on close, 2 if no window opened. `Msg` is `@derive(Copy, Eq)` here; it must be cloneable.

## Widgets

| Need | Call |
|---|---|
| column / row | `v.col("key", ui.Box { gap: 8.0 }) { mut v => .. }`, `v.row(..)` |
| scroll list | `v.scroll("list", ui.Box { h: .Fill, gap: 4.0 }) { mut v => .. }` |
| list row | `v.row_ix(ix, ui.Box { gap: 8.0, align: .Center }) { mut v => .. }` |
| text | `v.label(text)`, `v.text(key, text, style)` (`ui.StyleId.none()`) |
| button | `v.button(key, label, msg)` |
| checkbox | `ui.kit.checkbox(mut v, key, label, state, msg, theme)`; state `ui.kit.CheckState` `.Checked`/`.Unchecked` |
| switch | `ui.kit.switch(mut v, key, label, checked, msg, theme)` |
| progress | `ui.kit.progress_bar(mut v, key, value_0_to_1, width, theme)`; width `0.0` fills |
| push to the right | `v.spacer("gap", .Fill, .Hug)` |

- Keys are unique among siblings and stable across frames.
- `ui.Box` defaults to `w: .Fill, h: .Hug`; the root and scroll areas need `h: .Fill`.
- `for ix in 0..s.rows.len() { draw_row(s.rows[ix], ix, th, mut v) }` passes rows as borrows.

## Theme and style

Two types: `ui.Theme.dark()`/`.light()` holds colors (`bg`, `surface`, `text`) for your styles; kit widgets take `ui.tokens.Theme` `.Dark`/`.Light`. Keep one `light: bool` and derive both.

```blood
let t = if s.light { ui.Theme.light() } else { ui.Theme.dark() }
let page = v.style(ui.Style { bg: .Some(t.bg), color: .Some(t.text), pad: ui.Insets.all(16.0) })
```

A `StyleId` lasts one frame: create it inside `draw`, never store it.

## Don't freeze the window

`draw` and `on` run on the UI thread. Never walk a tree inside one message.

1. **Chunks** (simple): each `.Step` does one small unit, then `cmds.after(std.time.millis(1), Msg.Step)`. Use `after`, not `send`: `send` is drained in the same turn, before the next frame.
2. **Worker** (long calls): `main` runs `scope { let t = fork { work(requests, events) } .. }` under `provide { ui.WindowHost, std.tasks.PoolTasks }`; `on` uses `try_send` / `try_recv` on `std.sync.Channel`s and re-arms `cmds.after` while busy. Close `requests` after `run` returns, then join. Closing mid-job waits for the job. Needs `.Scheduler` cap.

`on` may declare `needs { std.sys.Fs }`; capture channels or extra arguments with an inline closure:
`{ mut s: State, move m: Msg, mut c: ui.Cmds<Msg> => on(mut s, move m, mut c, requests, events) }`.

Other commands: `cmds.send`, `cmds.focus(id)`, `cmds.quit()`.

## Headless tests

```blood
let s = State {}
let w = ui.Scene.open<Msg>(256, 480.0, 640.0)
let sh = ui.FakeShell {}
let _ = w.step_with(s, mut sh, ui.OutlineText {}, draw)
let scan = ui.key("root").child("actions").child("scan")
```

- Click: `w.input_with(mut s, .Activate { id: scan }, draw, handler)`. Here `handler` takes `move cmds` and returns it, unlike `ui.app.run`'s `mut cmds` (see app_tests).
- Or call `on(mut s, msg, mut cmds)` with `ui.Cmds.new<Msg>()` and check `cmds.len()`.
- Timers only fire in a runner: see runner_tests (`ui.app.Runner.open_headless`).
- A note `test verdict cache disabled ... invalid include or library search directories` appeared for UI packages; tests still ran and passed.
