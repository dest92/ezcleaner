# Testing deletion safety

Start with the [regression cycle](rdd.md). Name the safety rule, a failing
example and the exact observable effect. A green test that would pass with
deletion disabled is insufficient. Include an eligible control.

Run `python formal/check.py` and `just check-all` from the root. The former
checks the model and a scratch package. Require `python formal/check.py --core`
when the policy lands. See [verification](verification.md) for the proof,
commands and unverified assumptions W01–W13. The following platform tests and
fence are release requirements to implement with their features.

## Evidence layers

| Layer | Deterministic evidence |
| --- | --- |
| Lean | Build all theorems and audit axiom reports. Require a successful deletion and three rejected mutants. |
| Conformance | Regenerate with the pinned toolchain, compare the committed fixture, compile it in core and replay every bit on VM and native. |
| Properties | Fix seeds and shrink failures. Vary one fact at a time. Adding protection, uncertainty or a second link must never add a disposition. |
| Exploration | Enumerate enabled actions, check each reached state and require exhaustion. Replay each graph edge against the adapter with `verify.spec` and `conform` once available. |
| MemFs | Inject clock, roots, tokens and journal. Compare scan order, immutable selection, untouched siblings and exact surviving bytes. No host layer. |
| Faults | Record every boundary and replay failures by operation and occurrence. Check calls, handles and persisted outcomes. |
| Native NTFS | Run W01–W13 in a fenced fixture. Use barriers for races. Assert identities, manifests and exact handle dispositions. |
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
   Audit the link graph. Put native operations in a small independent broker.
   Give the worker no writable host handles or inherited delete capabilities.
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
6. The harness alone hashes self-created canaries before and after with SHA-256.
   Compare names, IDs, lengths, streams, attributes and digests to an independent
   expected manifest, including planned writer changes. Include one canary in
   the allowed tree and one beyond it. The product never hashes user data.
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
Names below are required tests. Only the vectors and example models run today.

| Rule | Change to inject | Test that must fail |
| --- | --- | --- |
| S01 | Ignore route or token | Lean policy vectors |
| S02 | Trust a path despite root or volume changes | roots |
| S03 | Permit overlap in either direction | roots |
| S04 | Accept an alias or nonexact name | names |
| S05 | Follow a junction or ignore recall flags | junction |
| S06 | Ignore link count, extra stream or nonempty child | shape |
| S07 | Accept recent Temp or a future timestamp | Lean policy vectors, times |
| S08 | Ignore checks, snapshot or consent separately | Lean policy vectors |
| S09 | Drop ID comparison, rediscover siblings or dispose by name | identity, recheck across replacements and sibling arrival, dispose |
| S10 | Assume isolation or permit a weaker writer | Lean policy vectors, late |
| S11 | Retry a denied, mapped or busy file | sharing, dispose |
| S12 | Skip intent flush or resume after restart | torn, double click and restart between rows |
| S13 | Replace exact bytes with defaults or ignore conflict | restore |
| S14 | Reuse a ticket or accept a stale selection | grant, double click and restart between rows |
| S15 | Accept a caller path or bypass local confirmation | grant |
| S16 | Accept scope drift or an unapproved handler | scope |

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
weaker writers or real handler effects use a dedicated throwaway Windows client
VM with synthetic data, no host mounts, credentials or network. Discard it after
each case. No Windows Sandbox dependency or local fallback.

Keep routine checks near one minute. Run the VM matrix, large scans and crash
campaign separately before enabling affected rules. Provisioning, repeated
process starts and disk flushes make these unsuitable for a per-edit time budget.
