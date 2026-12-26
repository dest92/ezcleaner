"""Fixture tests for scripts/check.py (Python 3, stdlib only)."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import check


REQUIRED_GATES = [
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
]


def make_justfile(check_all_line):
    lines = [
        'set windows-shell := ["pwsh.exe", "-NoLogo", "-NoProfile", "-Command"]',
        "",
        "integrate branch sha:",
        "    python scripts/integrate.py {{branch}} {{sha}}",
        "",
    ]
    for gate in REQUIRED_GATES:
        lines.append(f"{gate}:")
        lines.append(f"    @echo {gate}")
    lines.append("")
    lines.append(check_all_line)
    return "\n".join(lines) + "\n"


def make_ci(version="0.0.23"):
    return (
        "name: CI\n"
        "env:\n"
        f'  BLOOD_VERSION: "{version}"\n'
        "jobs:\n"
        "  check:\n"
        "    steps:\n"
        f"      - run: echo blood-{version}-windows-x86_64.zip\n"
    )


class RepoFixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.root)], check=True)
        subprocess.run(["git", "config", "core.autocrlf", "false"], cwd=self.root, check=True)

    def write(self, rel, text, newline="\n"):
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline=newline)
        return path

    def write_bytes(self, rel, data):
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return path


class TestFileSize(RepoFixture):
    def test_pass_at_limit_and_ignore_non_blood(self):
        self.write("core/ok.blood", "\n" * 300)
        self.write("docs/long.md", "x\n" * 400)
        self.assertEqual(check.file_size(self.root), [])

    def test_fail_over_limit(self):
        self.write("core/big.blood", "\n" * 301)
        violations = check.file_size(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("301", violations[0])


class TestLineEndings(RepoFixture):
    def test_pass_lf_and_binary(self):
        self.write("a.md", "hello\nworld\n")
        self.write_bytes("blob.bin", b"a\x00b\r\nc\n")
        self.assertEqual(check.line_endings(self.root), [])

    def test_fail_crlf(self):
        self.write_bytes("bad.txt", b"hello\r\nworld\r\n")
        violations = check.line_endings(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("CRLF", violations[0])

    def test_fail_bare_cr(self):
        self.write_bytes("bad_cr.txt", b"hello\rworld\n")
        violations = check.line_endings(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("CR", violations[0])


class TestSpecNames(RepoFixture):
    def test_pass_valid_and_template(self):
        self.write("docs/specs/TEMPLATE.md", "# tpl\n")
        self.write("docs/specs/f001-safe-delete.md", "# spec\n")
        self.assertEqual(check.spec_names(self.root), [])

    def test_fail_bad_name(self):
        self.write("docs/specs/F001-Bad.md", "# spec\n")
        self.write("docs/specs/notes.md", "# spec\n")
        violations = check.spec_names(self.root)
        self.assertEqual(len(violations), 2)

    def test_fail_case_collision(self):
        p1 = self.write("docs/specs/f001-dup.md", "# one\n")
        p2 = self.root / "docs" / "specs" / "F001-dup.md"
        with mock.patch.object(check, "repo_files", return_value=[p1, p2]):
            violations = check.spec_names(self.root)
        self.assertTrue(any("collision" in v for v in violations))


class TestJustRecipes(RepoFixture):
    def test_pass_all_mentioned_and_all_gates_in_check_all(self):
        self.write("AGENTS.md", "Run `just check-all` or `just integrate <branch> <sha>`.\n")
        self.write("justfile", make_justfile("check-all: " + " ".join(REQUIRED_GATES)))
        self.assertEqual(check.just_recipes(self.root), [])

    def test_pass_parallel_check_all_referencing_group(self):
        self.write("AGENTS.md", "Run `just check-all`.\n")
        jf = make_justfile("blood-gates: check lint test\n\n[parallel]\ncheck-all: blood-gates " + " ".join(g for g in REQUIRED_GATES if g not in {"check", "lint", "test"}))
        self.write("justfile", jf)
        self.assertEqual(check.just_recipes(self.root), [])

    def test_fail_missing_mentioned_recipe(self):
        self.write("AGENTS.md", "Run `just ghost-task` and `just check-all`.\n")
        self.write("justfile", make_justfile("check-all: " + " ".join(REQUIRED_GATES)))
        violations = check.just_recipes(self.root)
        self.assertTrue(any("ghost-task" in v for v in violations))

    def test_fail_missing_gate_in_check_all(self):
        self.write("AGENTS.md", "Run `just check-all`.\n")
        partial = [g for g in REQUIRED_GATES if g != "regressions"]
        self.write("justfile", make_justfile("check-all: " + " ".join(partial)))
        violations = check.just_recipes(self.root)
        self.assertTrue(any("regressions" in v for v in violations))


class TestToolchain(RepoFixture):
    def _seed(self, ws_ver="0.0.23", agents_ver="0.0.23", ci_ver="0.0.23"):
        self.write("workspace.blood", f'Workspace {{\n    members: ["core"]\n    toolchain: "{ws_ver}"\n}}\n')
        self.write("AGENTS.md", f"Built with Blood {agents_ver}.\n")
        self.write(".github/workflows/ci.yml", make_ci(ci_ver))

    def test_pass_matching_exact_pin(self):
        self._seed()
        self.assertEqual(check.toolchain(self.root), [])

    def test_fail_inexact_workspace_version(self):
        self._seed(ws_ver="0.0")
        self.assertTrue(check.toolchain(self.root))

    def test_fail_agents_mismatch(self):
        self._seed(agents_ver="0.0.22")
        violations = check.toolchain(self.root)
        self.assertTrue(any("AGENTS.md" in v for v in violations))

    def test_fail_ci_mismatch(self):
        self._seed(ci_ver="0.0.22")
        violations = check.toolchain(self.root)
        self.assertTrue(any("ci.yml" in v for v in violations))


class TestArchitecture(RepoFixture):
    def _seed(self, core_pkg=None, platform_pkg=None, app_pkg=None, members=None):
        members = members or ["core", "platform", "app", "regressions"]
        self.write("workspace.blood", f"Workspace {{\n    members: {json.dumps(members)}\n    toolchain: \"0.0.23\"\n}}\n")
        self.write("core/package.blood", core_pkg or 'Package {\n    name: "core"\n    caps: []\n}\n')
        self.write("platform/package.blood", platform_pkg or 'Package {\n    name: "platform"\n    caps: [.Fs]\n    deps: [Dep { name: "core" }]\n}\n')
        self.write(
            "app/package.blood",
            app_pkg or (
                'Package {\n    name: "app"\n    deps: [\n'
                '        Dep { name: "platform" }\n'
                '        Dep { name: "core" }\n'
                '        Dep { name: "ui", source: .Blood }\n'
                '        Dep { name: "ui.app", source: .Blood }\n'
                "    ]\n}\n"
            ),
        )

    def test_pass_valid_graph(self):
        self._seed()
        self.assertEqual(check.architecture(self.root), [])

    def test_fail_core_with_caps(self):
        self._seed(core_pkg='Package {\n    name: "core"\n    caps: [.Fs]\n}\n')
        self.assertTrue(any("core" in v and "caps" in v for v in check.architecture(self.root)))

    def test_fail_core_with_deps(self):
        self._seed(core_pkg='Package {\n    name: "core"\n    caps: []\n    deps: [Dep { name: "platform" }]\n}\n')
        self.assertTrue(any("core" in v and "platform" in v for v in check.architecture(self.root)))

    def test_fail_platform_forbidden_dep(self):
        self._seed(platform_pkg='Package {\n    name: "platform"\n    caps: [.Fs]\n    deps: [Dep { name: "core" }, Dep { name: "ui" }]\n}\n')
        self.assertTrue(any("platform" in v and "ui" in v for v in check.architecture(self.root)))

    def test_fail_app_forbidden_dep(self):
        self._seed(app_pkg='Package {\n    name: "app"\n    deps: [Dep { name: "other" }]\n}\n')
        self.assertTrue(any("app" in v and "other" in v for v in check.architecture(self.root)))

    def test_fail_unexpected_workspace_member(self):
        self._seed(members=["core", "platform", "app", "regressions", "extra"])
        self.assertTrue(any("extra" in v for v in check.architecture(self.root)))


class TestDeletionGateway(RepoFixture):
    def test_pass_platform_and_non_fs_methods_and_comments_strings(self):
        self.write(
            "platform/fs.blood",
            "namespace platform\nfn wipe(p: str) { std.sys.Fs.remove(p)?; DeleteFileW(p); RegSetValueExW(p) }\n",
        )
        self.write(
            "core/pure.blood",
            '/// Never call std.sys.Fs.remove or DeleteFileW or RegSetValueExW.\n'
            '/* std.sys.Fs.rename /* nested */ std.sys.Fs.truncate */\n'
            'fn ok() -> str {\n'
            '    map.remove("k")\n'
            '    buf.truncate(1)\n'
            '    let s = "std.sys.Fs.remove DeleteFileW RegDeleteKeyW"\n'
            '    let r = r#"std.sys.Fs.remove_tree"#\n'
            '    s\n'
            '}\n',
        )
        self.write(
            "app/view.blood",
            "fn ro() { std.sys.Fs.open(p, std.sys.OpenHow.Read)? }\n",
        )
        self.assertEqual(check.deletion_gateway(self.root), [])

    def test_pass_tests_on_memfs_and_tempdir(self):
        self.write(
            "regressions/t0001_mem_tests.blood",
            'test "t0001 mem" { provide { std.sys.MemFs } { std.sys.Fs.remove("/a")? } }\n',
        )
        self.write(
            "core/fs_tests.blood",
            'test "tmp" { let t = std.r#test.TempDir.with_prefix("x")?; std.sys.Fs.remove_tree(t.path())? }\n',
        )
        self.assertEqual(check.deletion_gateway(self.root), [])

    def test_fail_core_and_app_fs_mutations(self):
        self.write("core/bad.blood", 'fn bad() { std.sys.Fs.remove("/x")? }\n')
        self.write("app/bad.blood", 'fn bad() { std.sys.Fs.rename("/a", "/b")? }\n')
        self.write("app/bad2.blood", 'fn bad() { std.sys.write_text("/a", "hi")? }\n')
        self.write("app/bad3.blood", 'fn bad() { std.sys.Fs.open("/a", std.sys.OpenHow.Truncate)? }\n')
        self.write("app/bad4.blood", 'fn bad() { std.os.Libc.unlink("/a")? }\n')
        self.write("app/bad5.blood", 'fn bad() { std.fs_ops.write_atomic("/a", b"x")? }\n')
        violations = check.deletion_gateway(self.root)
        self.assertEqual(len(violations), 6)

    def test_fail_win32_delete_and_registry_write_outside_platform(self):
        self.write("app/w1.blood", "fn bad() { DeleteFileW(p) }\n")
        self.write("app/w2.blood", "fn bad() { RemoveDirectoryW(p) }\n")
        self.write("core/r1.blood", "fn bad() { RegSetValueExW(k) }\n")
        self.write("core/r2.blood", "fn bad() { RegDeleteKeyW(k) }\n")
        self.write("regressions/t0002_w_tests.blood", 'test "t0002" { provide { std.sys.MemFs } { DeleteFileW(p) } }\n')
        violations = check.deletion_gateway(self.root)
        self.assertEqual(len(violations), 5)

    def test_fail_test_without_memfs_or_tempdir(self):
        self.write("regressions/t0003_real_tests.blood", 'test "t0003" { std.sys.Fs.remove("/real")? }\n')
        self.assertEqual(len(check.deletion_gateway(self.root)), 1)

    def test_fail_non_test_function_even_when_file_has_memfs_test(self):
        self.write(
            "core/mixed.blood",
            'fn sneaky() { std.sys.Fs.remove("/real")? }\n'
            'test "ok" { provide { std.sys.MemFs } { std.sys.Fs.remove("/a")? } }\n',
        )
        violations = check.deletion_gateway(self.root)
        self.assertEqual(len(violations), 1)
        self.assertIn("core/mixed.blood", violations[0].replace("\\", "/"))

    def test_fail_string_with_slashes_does_not_hide_call(self):
        self.write("core/url.blood", 'fn bad() { let u = "https://x"; std.sys.Fs.remove("/a")? }\n')
        self.assertEqual(len(check.deletion_gateway(self.root)), 1)


class TestFeatures(RepoFixture):
    def _write_features(self, data):
        self.write("docs/features.json", json.dumps(data))

    def test_pass_empty_and_valid(self):
        self._write_features({"project": "ezcleaner", "states": ["not_started", "active", "blocked", "passing"], "features": []})
        self.assertEqual(check.features(self.root), [])
        self._write_features({
            "project": "ezcleaner",
            "states": ["not_started", "active", "blocked", "passing"],
            "features": [
                {"id": "f001", "state": "passing", "evidence": "docs/qa/review-0001-f001.md"},
                {"id": "f002", "state": "active", "depends_on": ["f001"]},
            ],
        })
        self.assertEqual(check.features(self.root), [])

    def test_fail_invalid_json(self):
        self.write("docs/features.json", "{bad json")
        self.assertTrue(check.features(self.root))

    def test_fail_duplicate_id_bad_state_missing_dep_and_no_evidence(self):
        self._write_features({
            "project": "ezcleaner",
            "states": ["not_started", "passing"],
            "features": [
                {"id": "f001", "state": "passing"},
                {"id": "f001", "state": "bogus", "depends_on": ["f999"]},
            ],
        })
        violations = check.features(self.root)
        self.assertTrue(any("duplicate" in v for v in violations))
        self.assertTrue(any("state" in v for v in violations))
        self.assertTrue(any("f999" in v for v in violations))
        self.assertTrue(any("evidence" in v for v in violations))


class TestRegressions(RepoFixture):
    def test_pass_valid_eval_and_package_manifest(self):
        self.write("regressions/package.blood", 'Package { name: "regressions" }\n')
        self.write("regressions/t0000_links_tests.blood", 'test "t0000 links are detected" { assert true }\n')
        self.write("regressions/f001_safe_tests.blood", 'test "f001 safe" { assert true }\n')
        self.assertEqual(check.regressions(self.root), [])

    def test_fail_bad_filename(self):
        self.write("regressions/bad_name.blood", 'test "bad" { assert true }\n')
        self.write("regressions/T0001_upper_tests.blood", 'test "T0001" { assert true }\n')
        self.assertEqual(len(check.regressions(self.root)), 2)

    def test_fail_missing_id_in_test_name_or_commented(self):
        self.write("regressions/t0001_no_id_tests.blood", '// test "t0001 fake"\ntest "unrelated" { assert true }\n')
        self.assertEqual(len(check.regressions(self.root)), 1)


class TestLinks(RepoFixture):
    def test_pass_valid_and_ignored_links(self):
        self.write("docs/target.md", "# target\n")
        self.write(
            "docs/a.md",
            "See [ok](target.md), [sec](target.md#h), [self](#top), [web](https://example.com).\n"
            "Ignore `[bad](missing.md)` and:\n"
            "```md\n[also-bad](nope.md)\n```\n",
        )
        self.assertEqual(check.links(self.root), [])

    def test_fail_broken_relative_links_and_images(self):
        self.write("docs/a.md", "See [broken](missing.md#sec) and ![img](img/x.png).\n")
        violations = check.links(self.root)
        self.assertEqual(len(violations), 2)


if __name__ == "__main__":
    unittest.main()
