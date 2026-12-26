# Review 0025: README header

Verdict: PASS
Reviewed-Commit: 2b002e197e107a306c0612adae86da9e6d4d62c5

2026-12-26. Scope: only the changes since `ad9cd42a140f49ded874907ce088119a6adf2a6e`: the header block and nav in `README.md`, the `rule.png` image at line 62, and the new `docs/assets/banner.png` and `docs/assets/rule.png`. The look and the rest of the document were not reopened.

## Findings

No blocking findings.

## Checked

- **Heading anchors.** GitHub heading slugs for the six headings are `what-it-will-do`, `how-it-stays-safe`, `what-lean-proves`, `build-and-test`, `how-the-repository-works` and `layout-license-and-credits`. Every `#` link in the nav and badges points to one of these.
- **Links.** `docs/progress.md` and `LICENSE` exist in this commit. The external targets (`blood-lang.org`, `lean-lang.org`, winutil and the contract URL) return HTTP 200.
- **Badges.** All five shields.io requests return HTTP 200. Their text is true: early development (`docs/progress.md`), Windows x64 (`Build and test`), Blood 0.0.23 (`workspace.blood` and `docs/progress.md`), rules modelled in Lean 4 (`docs/verification`), and MIT (`LICENSE`).
- **Images and alt text.** `banner.png` exists at 1600x520; its alt `ezcleaner. Cleans the junk. Asks first.` matches the visible text. `window.png` exists at 560x676; its alt describes the sample window, and the caption `The real window, with sample data.` matches `feat/ui` `1ebade5` (`WINDOW_W` 560, `WINDOW_H` 676 and the six sample categories). `rule.png` is a 1600x16 solid red decorative rule, so `alt=""` is appropriate.
- **Light and dark reading.** Badge labels use `#090909` with white text; light values use `#E3E1DD` with `#333` text; red values use `#E8304A` with white text. The dark banner and window carry light or red content, and the red rule remains visible on both backgrounds.
- **PNG metadata.** Scanned PNG chunks in all three images: only `IHDR`, `IDAT`/`PLTE` and `IEND`; no `tEXt`, `iTXt`, `zTXt`, `eXIf` or other metadata chunks. `PIL` reports empty `info`.
- **Markdown rendering.** GitHub's Markdown API renders the centered block and all badge/link syntax as HTML; no raw tag leaks into the visible text.

## Commands

- `just check-all` on `2b002e1`: exit 0 (`blood check`, 0 lint findings, 3/3 Blood tests passed, 11/11 integration harness tests OK).
- Badge and external URL checks with HTTP GET: all HTTP 200.
- GitHub Markdown API render of `README.md`: HTML block, images, badges and nav links preserved.
