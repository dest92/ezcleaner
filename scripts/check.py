"""Repository checks shared by local recipes and CI (Python 3, stdlib only)."""

import argparse
import json
import re
import subprocess
from pathlib import Path
from urllib.parse import unquote


ROOT = Path(__file__).resolve().parents[1]
MAX_LINES = 300
ALLOWED = {
    "core": set(),
    "platform": {"core"},
    "app": {"platform", "core", "ui", "ui.app"},
}
REQUIRED_GATES = (
    "check",
    "lint",
    "test",
    "harness-test",
    "check-test",
    "size-check",
    "line-endings",
    "spec-names",
    "just-recipes",
    "toolchain",
    "architecture",
    "deletion-gateway",
    "features",
    "regressions",
    "links",
)

FS_MUTATIONS = re.compile(
    r"\b(?:"
    r"Fs\.(?:remove|remove_os|remove_tree|rename|rename_os|truncate|exchange|"
    r"write|write_os|write_all|write_at|write_atomic|write_atomic_os|"
    r"write_durable|write_durable_os|copy_file|copy_file_with|"
    r"create_dir|create_dir_os|create_dir_mode|create_dir_mode_os|"
    r"make_dir_all|symlink|link_os|set_times|set_times_nofollow|set_times_fd)"
    r"|std\.sys\.write_text"
    r"|std\.sys\.write_at_non_append_fd"
    r"|std\.fs_ops\.write_atomic"
    r"|TempFile\.(?:remove|write_all)"
    r"|Libc\.(?:unlink|unlink_cstr|rename|rename_cstr)"
    r"|OpenHow\.(?:WriteOnly|WriteOnlyNoFollow|ReadWrite|ReadWriteCreate|"
    r"ReadWriteCreateNoFollow|ReadCreate|Truncate|Append|CreateNew|"
    r"ReadWriteNoFollow|ReadWriteCreateNew|ReadWriteCreateTrunc)"
    r"|Fs\.open(?:_os|_mode_os)?\s*\([^)]*\.(?:WriteOnly|WriteOnlyNoFollow|"
    r"ReadWrite|ReadWriteCreate|ReadWriteCreateNoFollow|ReadCreate|Truncate|"
    r"Append|CreateNew|ReadWriteNoFollow|ReadWriteCreateNew|ReadWriteCreateTrunc)"
    r")\b"
)

WIN32_DANGER = re.compile(
    r"\b(?:"
    r"DeleteFile(?:Transacted)?[AW]?"
    r"|RemoveDirectory(?:Transacted)?[AW]?"
    r"|MoveFile(?:Ex|WithProgress|Transacted)?[AW]?"
    r"|ReplaceFile[AW]?"
    r"|CopyFile(?:Ex)?[AW]?"
    r"|CopyFile2"
    r"|SetFileInformationByHandle"
    r"|SetEndOfFile"
    r"|SHFileOperation[AW]?"
    r"|SHEmptyRecycleBin[AW]?"
    r"|IFileOperation"
    r"|RegSet(?:Key)?Value(?:Ex)?[AW]?"
    r"|RegDelete(?:Value|Key|KeyEx|KeyValue|Tree)[AW]?"
    r"|RegCreateKey(?:Ex|Transacted)?[AW]?"
    r"|Reg(?:Restore|Replace|Save)Key(?:Ex)?[AW]?"
    r"|RegRenameKey"
    r")\b"
)

SEMVER = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
SPEC_NAME = re.compile(r"^f[0-9]{3}-[a-z0-9-]+\.md$")
EVAL_NAME = re.compile(r"^([a-z][0-9]{3,4})_[a-z0-9]+(?:_[a-z0-9]+)*_tests\.blood$")
MD_LINK = re.compile(r"!?\[[^\]]*\]\(([^)]+)\)")
SCHEME = re.compile(r"^[a-zA-Z][a-zA-Z0-9+.-]*:")


def repo_files(root=ROOT):
    listed = subprocess.check_output(
        ("git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"),
        cwd=root,
    )
    paths = []
    for entry in sorted({entry for entry in listed.split(b"\0") if entry}):
        path = root / entry.decode("utf-8")
        if path.is_file():
            paths.append(path)
    return paths


def _rel(path, root):
    return path.relative_to(root).as_posix()


def strip_blood(text, blank_strings=True):
    """Replace Blood comments (and optionally string/char contents) with spaces, keeping newlines."""
    out = list(text)
    n = len(text)
    i = 0

    def blank(start, end):
        for k in range(start, end):
            if out[k] != "\n":
                out[k] = " "

    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if ch == "/" and nxt == "/":
            end = text.find("\n", i)
            end = n if end == -1 else end
            blank(i, end)
            i = end
            continue
        if ch == "/" and nxt == "*":
            start = i
            i += 2
            depth = 1
            while i < n and depth > 0:
                if text[i : i + 2] == "/*":
                    depth += 1
                    i += 2
                elif text[i : i + 2] == "*/":
                    depth -= 1
                    i += 2
                else:
                    i += 1
            blank(start, i)
            continue
        # Raw strings: r"...", r#"..."#, br"...", br#"..."#
        raw_match = None
        if ch == "r":
            raw_match = i + 1
        elif ch == "b" and nxt == "r":
            raw_match = i + 2
        if raw_match is not None and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] == "_")):
            j = raw_match
            while j < n and text[j] == "#":
                j += 1
            if j < n and text[j] == '"':
                hashes = j - raw_match
                closer = '"' + ("#" * hashes)
                end = text.find(closer, j + 1)
                end = n if end == -1 else end + len(closer)
                if blank_strings:
                    blank(j + 1, min(end - len(closer), n))
                i = end
                continue
        # Normal / byte strings: "...", b"..."
        if ch == '"' or (ch == "b" and nxt == '"' and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] == "_"))):
            q = i if ch == '"' else i + 1
            j = q + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                elif text[j] == '"':
                    break
                else:
                    j += 1
            if blank_strings:
                blank(q + 1, min(j, n))
            i = j + 1
            continue
        # Char literal: 'a', '\n', '\x41', '\u{...}'
        if ch == "'":
            j = i + 1
            if j < n and text[j] == "\\":
                j += 2
                if j < n and text[j - 1] == "u" and text[j] == "{":
                    close = text.find("}", j)
                    j = n if close == -1 else close + 1
                elif j < n and text[j - 1] == "x":
                    j = min(j + 2, n)
            elif j < n and text[j] != "'":
                j += 1
            if j < n and text[j] == "'":
                if blank_strings:
                    blank(i + 1, j)
                i = j + 1
                continue
        i += 1
    return "".join(out)


def _matching_brace(code, open_idx):
    depth = 0
    for idx in range(open_idx, len(code)):
        if code[idx] == "{":
            depth += 1
        elif code[idx] == "}":
            depth -= 1
            if depth == 0:
                return idx
    return len(code) - 1


def _bracket_body(text, field):
    match = re.search(rf"\b{field}\s*:\s*\[", text)
    if not match:
        return None
    depth = 0
    for idx in range(match.end() - 1, len(text)):
        if text[idx] == "[":
            depth += 1
        elif text[idx] == "]":
            depth -= 1
            if depth == 0:
                return text[match.end() : idx]
    return None


def file_size(root=ROOT):
    violations = []
    for path in repo_files(root):
        if path.suffix != ".blood":
            continue
        with path.open(encoding="utf-8") as source:
            lines = sum(1 for _ in source)
        if lines > MAX_LINES:
            violations.append(f"{_rel(path, root)}: {lines} lines; split by responsibility (max {MAX_LINES}).")
    return violations


def line_endings(root=ROOT):
    violations = []
    for path in repo_files(root):
        data = path.read_bytes()
        if b"\0" in data:
            continue
        if b"\r\n" in data:
            violations.append(f"{_rel(path, root)}: CRLF line endings; convert to LF.")
        elif b"\r" in data:
            violations.append(f"{_rel(path, root)}: CR line endings; convert to LF.")
    return violations


def spec_names(root=ROOT):
    specs_dir = root / "docs" / "specs"
    seen = {}
    violations = []
    for path in repo_files(root):
        if path.parent != specs_dir:
            continue
        name = path.name
        folded = name.casefold()
        if folded in seen:
            violations.append(f"{_rel(path, root)}: case-insensitive collision with {seen[folded]}.")
        else:
            seen[folded] = name
        if name == "TEMPLATE.md":
            continue
        if not SPEC_NAME.fullmatch(name):
            violations.append(f"{_rel(path, root)}: invalid spec name; expected lowercase fNNN-slug.md (or TEMPLATE.md).")
    return violations


def just_recipes(root=ROOT):
    agents = (root / "AGENTS.md").read_text(encoding="utf-8")
    justfile = (root / "justfile").read_text(encoding="utf-8")
    mentioned = sorted(set(re.findall(r"`just\s+([a-z][a-z0-9-]*)(?:\s+[^`]*)?`", agents)))
    recipe_deps = {}
    for match in re.finditer(r"^([a-z][a-z0-9-]*)(?:\s+[^:\n]*)?\s*:(.*)$", justfile, re.MULTILINE):
        name, raw_deps = match.group(1), match.group(2)
        if raw_deps.lstrip().startswith("="):
            continue
        recipe_deps[name] = [tok for tok in raw_deps.split() if tok and not tok.startswith("&&")]
    defined = set(recipe_deps)
    defined |= set(re.findall(r"^alias\s+([a-z][a-z0-9-]*)\s*:=", justfile, re.MULTILINE))
    violations = [
        f"AGENTS.md references 'just {recipe}', which is missing from justfile."
        for recipe in mentioned
        if recipe not in defined
    ]
    if "check-all" not in recipe_deps:
        violations.append("justfile: missing 'check-all' recipe.")
        return violations
    reached = set()
    stack = list(recipe_deps["check-all"])
    while stack:
        dep = stack.pop()
        if dep in reached:
            continue
        reached.add(dep)
        stack.extend(recipe_deps.get(dep, []))
    for gate in REQUIRED_GATES:
        if gate not in reached:
            violations.append(f"justfile: 'check-all' must run '{gate}'.")
    return violations


def toolchain(root=ROOT):
    ws_path = root / "workspace.blood"
    if not ws_path.is_file():
        return ["workspace.blood: missing workspace manifest."]
    ws_text = strip_blood(ws_path.read_text(encoding="utf-8"), blank_strings=False)
    match = re.search(r'\btoolchain\s*:\s*"([^"]*)"', ws_text)
    if not match or not SEMVER.fullmatch(match.group(1)):
        return ['workspace.blood: toolchain must be an exact version such as "0.0.23".']
    pinned = match.group(1)
    violations = []

    agents_path = root / "AGENTS.md"
    if not agents_path.is_file():
        violations.append("AGENTS.md: missing file.")
    else:
        agents_versions = re.findall(r"\bBlood\s+([0-9]+\.[0-9]+\.[0-9]+)\b", agents_path.read_text(encoding="utf-8"))
        if not agents_versions:
            violations.append(f"AGENTS.md: missing pinned Blood version {pinned}.")
        for ver in agents_versions:
            if ver != pinned:
                violations.append(f"AGENTS.md: Blood {ver} does not match workspace.blood toolchain {pinned}.")

    ci_path = root / ".github" / "workflows" / "ci.yml"
    if not ci_path.is_file():
        violations.append(".github/workflows/ci.yml: missing CI workflow.")
    else:
        ci_text = ci_path.read_text(encoding="utf-8")
        ci_versions = re.findall(r'BLOOD_VERSION\s*:\s*["\']?([0-9]+\.[0-9]+\.[0-9]+)["\']?', ci_text)
        if not ci_versions:
            violations.append(f".github/workflows/ci.yml: missing BLOOD_VERSION {pinned}.")
        for ver in ci_versions + re.findall(r"blood-([0-9]+\.[0-9]+\.[0-9]+)-", ci_text):
            if ver != pinned:
                violations.append(f".github/workflows/ci.yml: Blood {ver} does not match workspace.blood toolchain {pinned}.")
    return violations


def architecture(root=ROOT):
    violations = []
    ws_path = root / "workspace.blood"
    if not ws_path.is_file():
        return ["workspace.blood: missing workspace manifest."]
    ws_text = strip_blood(ws_path.read_text(encoding="utf-8"), blank_strings=False)
    members_body = _bracket_body(ws_text, "members")
    if members_body is None:
        return ["workspace.blood: missing members list."]
    for member in re.findall(r'"([^"]+)"', members_body):
        if member != "regressions" and member not in ALLOWED:
            violations.append(f"workspace.blood: unexpected member '{member}'; update ALLOWED in scripts/check.py.")

    for pkg, allowed_deps in ALLOWED.items():
        manifest = root / pkg / "package.blood"
        if not manifest.is_file():
            violations.append(f"{pkg}/package.blood: missing package manifest.")
            continue
        text = strip_blood(manifest.read_text(encoding="utf-8"), blank_strings=False)
        caps_body = _bracket_body(text, "caps")
        if pkg == "core":
            if caps_body is None or caps_body.strip():
                violations.append("core/package.blood: core must declare caps: [].")
        deps_body = _bracket_body(text, "deps") or ""
        deps = re.findall(r'\bname\s*:\s*"([^"]+)"', deps_body)
        for dep in deps:
            if dep not in allowed_deps:
                violations.append(f"{pkg} -> {dep}: forbidden dependency.")
    return violations


def _safe_test_spans(code):
    spans = []
    for match in re.finditer(r'\btest\s+"[^"]*"\s*\{', code):
        open_idx = match.end() - 1
        close_idx = _matching_brace(code, open_idx)
        body = code[open_idx : close_idx + 1]
        if re.search(r"\b(?:MemFs|TempDir)\b", body):
            spans.append((open_idx, close_idx))
    return spans


def deletion_gateway(root=ROOT):
    violations = []
    for path in repo_files(root):
        if path.suffix != ".blood":
            continue
        rel = _rel(path, root)
        if rel.startswith("platform/"):
            continue
        text = path.read_text(encoding="utf-8")
        code = strip_blood(text, blank_strings=True)
        for match in WIN32_DANGER.finditer(code):
            line = text.count("\n", 0, match.start()) + 1
            violations.append(f"{rel}:{line}: Win32 symbol '{match.group(0)}' allowed only in platform/.")
        safe_spans = _safe_test_spans(code)
        for match in FS_MUTATIONS.finditer(code):
            if any(start <= match.start() <= end for start, end in safe_spans):
                continue
            line = text.count("\n", 0, match.start()) + 1
            violations.append(f"{rel}:{line}: '{match.group(0)}' allowed only in platform/ (or tests using MemFs/TempDir).")
    return violations


def features(root=ROOT):
    path = root / "docs" / "features.json"
    if not path.is_file():
        return ["docs/features.json: missing file."]
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return [f"docs/features.json: invalid JSON ({exc.msg})."]
    if not isinstance(data, dict):
        return ["docs/features.json: root must be a JSON object."]
    states = data.get("states")
    items = data.get("features")
    violations = []
    if not isinstance(states, list) or not states or not all(isinstance(s, str) and s for s in states):
        violations.append("docs/features.json: 'states' must be a non-empty list of strings.")
        states = []
    if not isinstance(items, list):
        violations.append("docs/features.json: 'features' must be a list.")
        return violations

    allowed_states = set(states)
    ids = set()
    for idx, feat in enumerate(items):
        if not isinstance(feat, dict):
            violations.append(f"docs/features.json: feature[{idx}] must be an object.")
            continue
        fid = feat.get("id")
        if not isinstance(fid, str) or not fid.strip():
            violations.append(f"docs/features.json: feature[{idx}] missing non-empty string 'id'.")
            continue
        if fid in ids:
            violations.append(f"docs/features.json: duplicate feature id '{fid}'.")
        ids.add(fid)

    for feat in items:
        if not isinstance(feat, dict):
            continue
        fid = feat.get("id", "<unknown>")
        state = feat.get("state")
        if state not in allowed_states:
            violations.append(f"docs/features.json: '{fid}' has invalid state {state!r}.")
        if state == "passing":
            ev = feat.get("evidence")
            valid_ev = (isinstance(ev, str) and bool(ev.strip())) or (isinstance(ev, list) and bool(ev))
            if not valid_ev:
                violations.append(f"docs/features.json: '{fid}' is passing without 'evidence'.")
        deps = feat.get("depends_on", [])
        if not isinstance(deps, list):
            violations.append(f"docs/features.json: '{fid}' 'depends_on' must be a list.")
            continue
        for dep in deps:
            if not isinstance(dep, str) or dep not in ids:
                violations.append(f"docs/features.json: '{fid}' depends on unknown feature {dep!r}.")
    return violations


def regressions(root=ROOT):
    reg_dir = root / "regressions"
    violations = []
    for path in repo_files(root):
        if path.parent != reg_dir or path.suffix != ".blood" or path.name == "package.blood":
            continue
        match = EVAL_NAME.fullmatch(path.name)
        if not match:
            violations.append(f"{_rel(path, root)}: invalid eval filename; expected <id>_<slug>_tests.blood.")
            continue
        eval_id = match.group(1)
        code = strip_blood(path.read_text(encoding="utf-8"), blank_strings=False)
        if not re.search(rf'\btest\s+"[^"]*\b{re.escape(eval_id)}\b[^"]*"', code):
            violations.append(f"{_rel(path, root)}: no test named with eval id '{eval_id}'.")
    return violations


def _strip_md_code(text):
    lines = []
    fence = None
    for line in text.splitlines():
        stripped = line.lstrip()
        if fence is None:
            if stripped.startswith("```") or stripped.startswith("~~~"):
                fence = stripped[:3]
                continue
            lines.append(re.sub(r"`[^`]*`", "", line))
        elif stripped.startswith(fence):
            fence = None
    return "\n".join(lines)


def links(root=ROOT):
    violations = []
    for path in repo_files(root):
        if path.suffix != ".md":
            continue
        text = _strip_md_code(path.read_text(encoding="utf-8"))
        for match in MD_LINK.finditer(text):
            raw = match.group(1).strip()
            if raw.startswith("<") and ">" in raw:
                target = raw[1 : raw.index(">")].strip()
            else:
                target = raw.split()[0] if raw else ""
            if not target or target.startswith("#") or SCHEME.match(target):
                continue
            rel_target = unquote(target.split("#", 1)[0].split("?", 1)[0])
            if not rel_target:
                continue
            if not (path.parent / rel_target).exists():
                violations.append(f"{_rel(path, root)}: broken link '{target}'.")
    return violations


CHECKS = {
    "file-size": file_size,
    "line-endings": line_endings,
    "spec-names": spec_names,
    "just-recipes": just_recipes,
    "toolchain": toolchain,
    "architecture": architecture,
    "deletion-gateway": deletion_gateway,
    "features": features,
    "regressions": regressions,
    "links": links,
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("check", choices=CHECKS)
    args = parser.parse_args()
    violations = CHECKS[args.check]()
    if violations:
        print("\n".join(violations))
        return 1
    print(f"{args.check}: OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
