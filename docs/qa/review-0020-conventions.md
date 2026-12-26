Verdict: PASS
Reviewed-Commit: 43c0fc790e1382033cb8785dac863faa43cd0ff6

# Re-check: conventions fixes for review 0013

Scope: lines changed since `7a4a896b3a915cf78718d424080a69d827a3354f` in
`.claude/skills/blood-code-review/SKILL.md`, `.claude/skills/blood-conventions/SKILL.md`,
`docs/antipatterns.md`, `docs/conventions.md` and `docs/rdd.md`. Contract checked:
`docs/safety.md` on `docs/safety` (v1 is unelevated; `docs/advanced.md` is not approved).

## Findings

| ID | State | Evidence |
|----|-------|----------|
| F1 | Closed | Removed the Advanced helper and managed exception from the code-review skill, antipatterns, and conventions. The changed code-review pass 6 and blocker table explicitly block all elevation, Windows-managed handlers and Recycle Bin actions with no exceptions; `docs/conventions.md:3` links `advanced.md` once as "not approved". |
| F2 | Closed | `docs/conventions.md:68` now links the clock rule to `safety.md#run`. |
| F3 | Closed per Orchestrator decision (`conventions-4.md`); not reopened. | The agreed sentence was added to `docs/rdd.md` and `docs/conventions.md`; `v0401`–`v0408` remain listed as evals due with the code they test. |
| F4 | Closed | All six Blood fences in the conventions skill compile together unchanged in one scratch package. The changed `Bin`/`UncheckedBin` split and string-path `Bin.Spy` have no service mismatch; `blood check` and `blood lint` pass, and the executable Spy test passes. |

## F4 scratch package

Package `core` (`caps: []`) contained `package.blood`, `examples.blood` with all six Blood
fences copied unchanged from `.claude/skills/blood-conventions/SKILL.md`, and the test below.
Support outside the fences defined `is_link` using `std.sys.Fs.lstat`, `Row`, and the two
services (`UncheckedBin.dispose(path)` and `Bin.dispose(t: Target)`).

```blood
test "spy records calls and reports middle failure" {
    let log = std.sync.Mutex.new(Vec.new<str>())
    let targets = Vec.new<Target>()
    targets.push(Target { path: "/a" })
    targets.push(Target { path: "/b" })
    targets.push(Target { path: "/c" })
    let confirmed = Confirmed { targets }
    let outcomes = provide { Bin.Spy(log, "/b") } { clean(move confirmed) }
    assert outcomes == [Outcome.Requested, Outcome.Failed { kind: .Denied }, Outcome.Requested]
    assert std.sync.Mutex.into_inner(move log) == ["/a", "/b", "/c"]
}
```

Scratch package commands:

- `blood check` — exit 0 (`ok: check`)
- `blood lint` — exit 0 (`ok: 0 lint findings`)
- `blood test` — exit 0 (`passed=1 failed=0 refused=0`)

## Links and merge

Scratch clone merged `main`, `docs/safety` and `docs/conventions` without conflicts; `HEAD`
was `61f97fbcdaabbbf141d95c452984acc8b1b52040`. In that merged tree:

- `docs/safety.md` and `docs/advanced.md` exist; `docs/safety.md` has `## Run`.
- Changed links in the revised files resolve: `safety.md`, `advanced.md`, `safety.md#run`,
  `../AGENTS.md`, `rdd.md`, `qa/review-0004-conventions.md` and `rdd.md#what-integration-verifies`.
- No reviewed change relies on the missing `safety.md#advanced` or `safety.md#required-evidence` anchors.

## Commands

- `git diff --stat 7a4a896b3a915cf78718d424080a69d827a3354f..HEAD` — five changed files above.
- `blood check` — exit 0.
- `blood lint` — exit 0.
- `blood test` — exit 0.
- Scratch merge of `main`, `docs/safety`, `docs/conventions` — exit 0, no conflicts.
- `git diff --check` — exit 0.

## Environment

Windows 11 x64; Blood 0.0.23; review date 2026-12-26. Scratch package under
`C:/Users/<user>/AppData/Local/Temp/ezc-conv-review2/`; scratch merge under
`C:/Users/<user>/AppData/Local/Temp/ezc-conv-merge/`. No user names or personal paths in the
reviewed repository files; only the two review files were changed for this review.
