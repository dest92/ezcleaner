# Testing deletion safety

Start with the [regression cycle](rdd.md). Name the safety rule, a failing
example and the exact observable effect. A green test that would pass with
deletion disabled is insufficient. Include an eligible control.

Run `blood test` in `formal/gate` and `just check-all` from the root. The former
checks the model, an example policy and, once it has policy or age code, production `core`.
See [verification](verification.md) for what is proven and the assumptions
W01 to W12. The fence below remains a release requirement; the named tests
that exist today are listed by file in [Tests today](verification.md#tests-today).

## Evidence layers

| Layer | Deterministic evidence |
| --- | --- |
| Lean | Build all theorems and audit axiom reports. Require a successful deletion and every weakened guard caught. |
| Conformance | Regenerate with the pinned toolchain, compare the committed fixture, compile it in core and replay every bit on VM and native. |
| Properties | Fix seeds and shrink failures. Vary one fact at a time. Adding protection, uncertainty or a second link must never add a disposition. |
| Exploration | Enumerate enabled actions, check each reached state and require exhaustion. Replay each graph edge against the adapter with `verify.spec` and `conform` once available. |
| MemFs | Inject clock, roots, tokens and journal. Compare scan order, immutable selection, untouched siblings and exact surviving bytes. No host layer. |
| Faults | Record every boundary and replay failures by operation and occurrence. Check calls, handles and persisted outcomes. |
| Native NTFS | Run W01 to W12 in a fenced fixture, unelevated. W08 is not part of v1. Remote, SUBST, token and registry cases use fake answers. Use barriers for races. Assert identities, manifests and exact handle dispositions. |
| Disposable OS | Qualify unavailable privileges, services and genuine folder layouts separately. Record image and build. Missing capability is an evidence gap. |

Save a minimal failing seed, tape, interleaving or fault schedule as a named
`regressions/` eval. Fix the clock, enumeration order and handle IDs in replays.
A sample or bounded search cannot stand in for an exhaustive result.

## Fixture fence

A wrong engine must lack the authority to delete outside the test. Keep this
boundary independent of policy code and active for mutants and teardown.

1. The harness creates a fresh local NTFS TempDir under a trusted `target/`
   anchor. Reject reparse ancestors. Inside it create `allowed`, `keep` and
   `journal` as siblings. All aliases, hard links and junction targets stay
   inside. Never accept an existing test root, even from an environment variable.
2. Build the engine against a recording service with opaque object tokens.
   Deny host Fs, FFI, process launch, elevation and production cleaner imports.
   Also deny registry writes, the real `PendingFileRenameOperations`, startup
   entries and Windows cleanup handlers: tests give fake values for all of them,
   also under mutation.
   Audit the link graph. No separate broker process is needed: the one
   native delete checks the lock itself and accepts only a yard this process created, so it is the broker below.
3. The broker pins the fixture anchor and registers exact component chains,
   volume and IDs from creation. Only registered disposable controls can receive
   a disposition. Reject paths, arbitrary handles, stale tokens and unknown IDs.
   Record forbidden requests as **failures** even when the broker blocked them.
4. Resolve one enumerated component at a time under a held parent using
   [relative non-following opens](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntcreatefile).
   Pin the chain, compare IDs, reject reparse points, extra links and unexpected
   streams, then use only that leaf handle. Never expose recursive or path deletion.
   Serialize fixture writers at barriers. If containment cannot be established,
   record the request without issuing it. Exercise unsafe races in isolation.
5. Test the broker with forged tokens, stale IDs, an internal junction to
   `keep`, a linked canary and attempted root deletion. Require zero native
   dispositions for these inputs, plus one for a valid disposable control.
6. The harness plants canaries around the yard and inside its profile, next to every
   folder a run may clean, and compares their full content after every native run. The
   product never reads user data.
7. Teardown closes handles and removes only known fixture entries, leaves first,
   without traversing links. On uncertain containment leave the fixture and fail.
   A string prefix, a marker file or an after-the-fact hash cannot enforce a fence.

## Faults and races

Trace discovery, token checks, enumeration, each open/query, allocation, clock,
journal write and [flush](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-flushfilebuffers),
disposition, close, readback, handler and undo boundaries. For every occurrence
fail before the call, inject short/malformed results where applicable, then
simulate a crash after success before observation. Include error-path calls.
Require a test for each new boundary. Synchronize writers with events, never sleeps.

Before mutation require a durable plan and intent. On failed local checks skip,
on shared or journal failure stop. After uncertain disposition record unknown,
never retry. Verify no leaked handles on normal error paths. Restart with each
torn prefix, confirm zero replay and require fresh consent. A process kill alone
does not establish persistence after power loss.

## Mutation gate

For every rule remove each independent guard in a scratch copy. Require the
named test to fail at its intended assertion and the original to pass. Build
errors, missing tests, timeouts and unrelated failures do not kill mutants.
The names in the last column are required test groups. The Lean vectors and the
gate run in `formal/gate/gate_tests.blood`; the Blood test groups that exist
today are in the files listed in [Tests today](verification.md#tests-today).
Every listed name has tests; the short-name root case of `names` is not written
yet. The example models check their own small state machine: they show the
method and are **not** evidence about the product.

| Rule | Change to inject | Test that must fail |
| --- | --- | --- |
| S01 | Ignore route or token | Lean policy vectors |
| S02 | Trust a path despite root or volume changes, or let one bad root stop the others | roots |
| S03 | Permit overlap in either direction, or miss a redirected personal folder (t0029) | roots |
| S04 | Accept an alias or nonexact name | names |
| S05 | Follow a junction or ignore a cloud attribute, also after the scan | junction |
| S06 | Ignore link count, extra stream or nonempty child | shape |
| S07 | Accept recent Temp, a missing or future time, or drop one of the three times | Lean age vectors, times |
| S08 | Ignore checks, snapshot or consent separately | Lean policy vectors |
| S09 | Drop ID comparison, rediscover siblings, dispose by name or trust a swapped parent (t0026) | identity, dispose |
| S11 | Retry a denied, mapped or busy file | sharing, dispose |
| S12 | Skip intent flush or resume after restart | torn |
| S13 | Replace exact bytes with defaults, ignore conflict or trust an unverified record file | restore |
| S14 | Reuse a ticket or accept a stale selection | grant |
| S18 | Ignore a busy, recent, read-only or skipped member, miss a running program or DLL (t0027), or test contention during the scan | group |
| S19 | Ignore a prefix, `..`, a new name in a group, the second value or an unreadable list | pending |
| S20 | Ignore an owner without a window, or one started after the preview | owners |
| S21 | Compare with only one clock, or skip the check at the end of the scan (t0028) | times |
| S22 | Omit a skipped entry, its reason or the program to close | report |
| S23 | Need new disk space while cleaning, or read the journal of a running instance | full, second |

S10 and S15 to S17 belong to `docs/advanced.md`. Their tests wait with it.

## Disposable Windows

Use a fresh standard GitHub-hosted [Windows VM per job](https://docs.github.com/en/actions/concepts/runners/github-hosted-runners)
for fenced NTFS smoke tests. `windows-latest` is a moving
[Server image](https://github.com/actions/runner-images). Record the resolved
image version and OS build. Pin the OS label for repeatability. Runners have
[administrator rights with UAC disabled](https://docs.github.com/en/actions/reference/runners/github-hosted-runners#administrative-privileges).
They cannot establish desktop UAC behavior. Run only reviewed commits, with
read-only permissions, no secrets, no persistent credentials or shared caches.

Probe availability first. Prefetch may be inactive, Windows Temp is shared
with runner processes and Windows.old may be absent. Never purge these folders.
Use synthetic equivalents for disposition tests. Keep actual folder probes
read-only on disposable machines only. For client layouts, elevation prompts,
weaker writers or real handler effects, all outside v1, use a dedicated throwaway Windows client
VM with synthetic data, no host mounts, credentials or network. Discard it after
each case. No Windows Sandbox dependency or local fallback.

Keep routine checks near one minute. Run the VM matrix, large scans and crash
campaign separately before enabling affected rules. Provisioning, repeated
process starts and disk flushes make these unsuitable for a per-edit time budget.
