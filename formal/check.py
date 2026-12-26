"""Check proofs and replay the committed vectors in a disposable Blood package."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
EXAMPLES = HERE.parent / ".claude/skills/safe-testing/examples"
FIXTURE = HERE / "vectors_tests.blood"


def run(*args, cwd=HERE, capture=False):
    print("+", *args, flush=True)
    return subprocess.run(
        args, cwd=cwd, check=True, encoding="utf-8",
        stdout=subprocess.PIPE if capture else None,
    ).stdout


def proofs():
    if not shutil.which("lake"):
        elan = Path.home() / ".elan/bin"
        os.environ["PATH"] = str(elan) + os.pathsep + os.environ["PATH"]
    run("lake", "build")
    audit = run("lake", "env", "lean", "Audit.lean", capture=True)
    expected = (HERE / "Audit.lean").read_text(encoding="utf-8").count("#print axioms")
    reports = audit.splitlines()
    if not expected or len(reports) != expected:
        raise SystemExit(f"Incomplete axiom report: {audit}")
    for report in reports:
        if report.endswith("does not depend on any axioms"):
            continue
        match = re.fullmatch(r"'.+' depends on axioms: \[(.+)\]", report)
        if not match or set(match[1].split(", ")) - {"propext", "Quot.sound", "Classical.choice"}:
            raise SystemExit(report)
    print(f"{len(reports)} axiom reports checked")
    generated = run("lake", "env", "lean", "--run", "Generate.lean", capture=True)
    if generated != FIXTURE.read_text(encoding="utf-8"):
        raise SystemExit("Vector drift. Review the policy and regenerate vectors_tests.blood.")
    rows = re.findall(r'policy_row\(\.(\w+), \.(\w+), (?:true|false), "([01]{64})"\)', generated)
    if len(rows) != 20 or len({(k, a) for k, a, _ in rows}) != 20:
        raise SystemExit("Expected 20 distinct rows of 64 outcomes")


def mutations(pkg):
    """Reject compile errors, skipped tests and unrelated failures as evidence."""
    path = pkg / "policy.blood"
    source = path.read_text(encoding="utf-8")
    for label, guard in [
        ("S01 route", "f.advanced == admin"),
        ("S01 token", "f.elevated == admin"),
        ("S07 age", "eligible(f.kind, f.age)"),
        ("S08 checks", "f.checked"),
        ("S08 snapshot", "f.unchanged"),
        ("S08 consent", "f.confirmed"),
        ("S10 isolation", "f.isolated"),
    ]:
        if source.count(guard) != 1:
            raise SystemExit(f"Review mutation site: {guard}")
        path.write_text(source.replace(guard, "true"), encoding="utf-8")
        result = subprocess.run(
            ["blood", "test", "--engine", "vm", "-k", "Lean policy vectors"],
            cwd=pkg, text=True, encoding="utf-8", stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        if (result.returncode != 1 or "assertion_failed" not in result.stdout
                or "executed=1 passed=0 failed=1" not in result.stdout):
            raise SystemExit(f"Mutation not caught: {label}\n{result.stdout}")
        print(f"Lean policy vectors caught {label}")


def replay(production):
    with tempfile.TemporaryDirectory(prefix="ezproof-") as folder:
        pkg = Path(folder)
        if production:
            print("Testing workspace core", flush=True)
            for src in (HERE.parent / "core").rglob("*.blood"):
                if src.name.endswith("_tests.blood") or ".blood" in src.parts:
                    continue
                dst = pkg / src.relative_to(HERE.parent / "core")
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dst)
        else:
            print("Testing scratch policy only", flush=True)
            (pkg / "package.blood").write_text('Package { name: "core", caps: [] }\n')
            shutil.copy(EXAMPLES / "policy.blood", pkg)
        shutil.copy(FIXTURE, pkg)
        shutil.copy(EXAMPLES / "models_tests.blood", pkg)
        run("blood", "pkg", "add", "verify", "--test", cwd=pkg)
        run("blood", "check", cwd=pkg)
        run("blood", "lint", cwd=pkg)
        for engine in ("vm", "native"):
            report = run("blood", "test", "--engine", engine, cwd=pkg, capture=True)
            print(report, end="")
            if not re.search(r"\bpassed=3\b.*\bskipped=0\b", report):
                raise SystemExit("Expected the vector test and both model tests")
        if not production:
            mutations(pkg)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--core", action="store_true", help="require the real core implementation")
    args = parser.parse_args()
    start = time.monotonic()
    try:
        proofs()
        replay(args.core)
    except subprocess.CalledProcessError as error:
        if error.stdout:
            print(error.stdout)
        raise SystemExit(str(error)) from None
    print(f"Verification passed in {time.monotonic() - start:.1f}s")
