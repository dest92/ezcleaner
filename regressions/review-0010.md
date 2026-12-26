# Review 0010 · Contract evals

Same setup as [review 0003](review-0003.md). B1 to B3 wait with their evals in [advanced.md](../docs/advanced.md#open-work).

| Eval | Finding | Change one input at a time | Required observation |
| --- | --- | --- | --- |
| t0015 | B4 | Outside Temp: source `*1\??\C:\Other\x` with an empty destination, `!\??\` prefix, stale entry. Then `\Device\X\y`, short name below the profile, unreadable value, overlap only in the second value | First three leave Temp eligible. The next three skip Temp and leave caches eligible. The last skips its group |
| t0016 | B5 | Owner running at scan; root inside Documents | One `Skip` each: `Active` with the program to close, `Personal` with the path |
| t0017 | Names | Known folder in another case than the listing | Root accepted, listed name used |
| t0018 | Recency | Old files with one new empty directory in the group | Group skipped as `Recent` |
| t0019 | Group | Old group with one junction, hard link or extra stream | Group skipped. Neighbor group eligible |
| t0020 | I1 | Process whose only tie is its working directory in the group | Zero dispositions. No exclusive open during the scan |
| t0021 | I4, journal | Disk full after reservation; torn last record | Cleaning works; gap reported and a new journal starts |
| t0022 | I5, I6 | Second instance during a batch; elevated token | `Running` without a crash report; `Elevated` |
| t0023 | Roots | Roaming fails to resolve | Discord skipped, Temp still cleaned |
| t0024 | I2 | Clock behind when the file was written | File qualifies: known, accepted risk |
| t0025 | Age | File and folder with old creation and write times, moved into Temp today | Both skipped as `Recent` |
