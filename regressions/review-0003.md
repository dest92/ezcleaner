# Review 0003 · Contract evals

Inputs for the [contract tests](../docs/safety.md#tests-before-the-engine-may-delete-outside-a-tempdir).
t0004, t0009 and t0010 wait with [Advanced](../docs/advanced.md). Each case starts
fresh with a confirmed eligible fixture, a fixed clock and no other activity.
Use fake tokens, handlers, settings, processes and ACLs. Put both sides of
native operations in one new NTFS TempDir. Refusal means zero mutations.
These are deterministic inputs for the implementation tests.

| Eval | Change one input at a time | Required observation |
| --- | --- | --- |
| t0003 | After pinning `Temp\project`, replace `old` with `draft` by rename. Then move the parent into simulated Documents before opening the child. | Save succeeds, move fails with 32. With a move before pinning, no child disposition. |
| t0004 | In fake `Windows.old\Users\A`, leave personal folders empty, add `Pictures\sub\x`, deny listing, or add a file only after preview. | Only the empty control can run. Each refusal identifies the file or unchecked directory. |
| t0005 | Pair an eight-day-old `Temp\app\data` with a locked or one-hour-old `app\bin\x`. Include an unrelated old loose file. | Both app rows skipped. Only the loose file qualifies. |
| t0006 | Use the loose file as pending source with empty destination, as destination, then inject registry read failure. | First two skip the file. Last skips Temp only (changed by review 0010). |
| t0007 | Start Discord after preview without locking any file. | Zero Discord cache dispositions. |
| t0008 | File created an hour ago. Add eight days to UTC alone immediately before scan or immediately after. | First appears old (known risk). Second stops the run. |
| t0009 | Give Users write on helper or any ancestor. Model a sibling `dxgi.dll`. Inject a graphics import into the build gate. | No UAC request for writable paths. The import gate rejects the image. |
| t0010 | Keep a restrictive DACL but change owner to a user, grant inherited append, or retain a weaker write handle. | Each fails isolation. |
| t0011 | Return 38 from stream enumeration for an empty directory or file. Repeat with 5. | Only directory plus 38 passes the stream check. |
| t0012 | Choose Temp alone with NuGet omitted, then toggle Browser. | Browser and NuGet initially excluded. Old ticket invalid after toggle. |
| Architecture | Compile `pub fn skip_busy() -> Outcome { .Skipped { reason: .Busy } }` beside the [interface](../docs/architecture.md#interface). Replace `.Busy` with `"busy"`. | First passes, second fails `type_mismatch`. The original `reason: str` reverses both outcomes. |
