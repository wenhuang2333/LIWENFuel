#!/usr/bin/env python3
import hashlib
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

import release_assets
import release_identity


class ReleaseIdentityTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.git("init", "-q")
        self.git("config", "user.name", "Release Test")
        self.git("config", "user.email", "release-test@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        self.git("config", "core.hooksPath", str(self.root / "no-hooks"))
        self.write("moon.mod", 'name = "test/liwenfuel"\nversion = "0.1.1"\n')
        self.write("build/liwenfuel", b"test-cli")
        cli_sha = hashlib.sha256(b"test-cli").hexdigest()
        func_sha = hashlib.sha256(b"test-self-identity").hexdigest()
        self.write("docs/evidence/cli-identity.txt",
                   f"path=build/liwenfuel\nversion=liwenfuel 0.1.1 (LFS-1)\n"
                   f"sha256={cli_sha}\nself_identity_sha256={func_sha}\n")
        for relative in release_assets.ROLES:
            self.write(relative, b"asset\n")
        for relative in ("docs/schema/audit-summary.schema.json", "docs/schema/lia-manifest.schema.json",
                         "docs/schema/verify-report.schema.json"):
            self.write(relative, b"{}\n")
        self.write("docs/RELEASE-INDEX.md",
                   "[identity](evidence/release-identity.json)\n"
                   "[assets](evidence/release-assets.json)\n"
                   "[evidence](evidence/evidence-manifest.json)\n")
        self.commit("source")
        self.source_commit = self.git("rev-parse", "HEAD")
        summary = {key: "ok" for key in release_identity.REQUIRED_STATUSES}
        summary.update({
            "integration": {"total": 1, "not_executed": 0, "executed_passed": 1},
            "spec_suite": "ok", "schema_contract": "ok",
        })
        evidence = {
            "manifest_version": "evidence-v1",
            "source": {"git_sha": self.source_commit, "dirty": False},
            "toolchain": {"moon": "test"},
            "dependencies": {"declared": [], "resolved": []},
            "gate": {"exit_code": 0, "command": "sh script/check.sh"},
            "summary": summary,
            "report_validation": {"errors": []},
        }
        self.write("docs/evidence/evidence-manifest.json", json.dumps(evidence))
        assets = release_assets.build(self.root, self.root / "docs/evidence/release-assets.json")
        release_assets.atomic_write(self.root / "docs/evidence/release-assets.json", assets)
        self.output = self.root / "docs/evidence/release-identity.json"
        self.cli_sha = cli_sha
        self.func_sha = func_sha

    def tearDown(self):
        self.temporary.cleanup()

    def git(self, *args):
        result = subprocess.run(["git", *args], cwd=self.root, check=True,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        return result.stdout.decode().strip()

    def write(self, relative, content):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8")

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)
        return self.git("rev-parse", "HEAD")

    def consumer(self, **changes):
        record = {
            "schema_version": "consumer-install-v2",
            "package": "test/liwenfuel/cmd/liwenfuel",
            "version": "0.1.1",
            "cli_identity": "liwenfuel 0.1.1 (LFS-1)",
            "cli_output_sha256": self.func_sha,
            "executable_sha256": self.cli_sha,
            "installation_command": "moon install test/liwenfuel/cmd/liwenfuel@0.1.1",
            "command_status": "ok",
            "executed_at": "2026-11-29T00:00:00Z",
            "source": "public-registry",
        }
        record.update(changes)
        self.write("docs/evidence/consumer-install.json", json.dumps(record))
        return "docs/evidence/consumer-install.json"

    def released_fixture(self):
        self.git("tag", "v0.1.1", self.source_commit)
        consumer = self.consumer()
        evidence_commit = self.commit("evidence")
        return release_identity.build(self.root, self.output, "v0.1.1", evidence_commit, consumer)

    def test_candidate_is_not_a_release(self):
        document = release_identity.build(self.root, self.output)
        self.assertEqual(document["release"]["status"], "candidate")
        self.assertIn("release tag not provided", document["release"]["blockers"])
        self.assertIsNone(document["evidence"]["commit"])
        self.output.write_text(json.dumps(document), encoding="utf-8")
        result = subprocess.run(["python3", str(Path(__file__).with_name("release_identity.py")),
                                 "--verify", "--require-released"], cwd=self.root,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.assertEqual(result.returncode, 1)

    def test_complete_identity_is_released_and_verifies(self):
        document = self.released_fixture()
        self.assertEqual(document["release"]["status"], "released")
        self.assertEqual(document["release"]["blockers"], [])
        self.assertEqual(document["tag"]["commit"], self.source_commit)
        self.assertEqual(document["source"]["current_commit"], document["evidence"]["commit"])
        self.output.write_text(json.dumps(document), encoding="utf-8")
        self.assertEqual(release_identity.verify(self.root, document, self.output), [])
        result = subprocess.run(["python3", str(Path(__file__).with_name("release_identity.py")),
                                 "--verify", "--require-released"], cwd=self.root,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.assertEqual(result.returncode, 0, result.stderr.decode())

    def test_dirty_source_blocks_release(self):
        self.write("src/new.mbt", "uncommitted")
        document = release_identity.build(self.root, self.output)
        self.assertEqual(document["release"]["status"], "blocked")
        self.assertIn("source tree is dirty", document["release"]["blockers"])

    def test_wrong_tag_is_rejected(self):
        self.git("tag", "wrong", self.source_commit)
        self.write("README.md", "later source\n")
        later = self.commit("later")
        self.git("tag", "-f", "wrong", later)
        document = release_identity.build(self.root, self.output, "wrong")
        self.assertIn("release tag does not point to the tested source commit", document["release"]["blockers"])

    def test_evidence_commit_cannot_change_source(self):
        self.git("tag", "v0.1.1", self.source_commit)
        consumer = self.consumer()
        self.write("moon.mod", 'name = "test/liwenfuel"\nversion = "0.1.2"\n')
        evidence_commit = self.commit("invalid evidence")
        document = release_identity.build(self.root, self.output, "v0.1.1", evidence_commit, consumer)
        self.assertTrue(any("non-evidence paths" in item for item in document["release"]["blockers"]))

    def test_later_evidence_only_commit_is_allowed(self):
        document = self.released_fixture()
        self.write("docs/evidence/release-identity.json", json.dumps(document))
        later = self.commit("later evidence")
        rebuilt = release_identity.build(self.root, self.output, "v0.1.1",
                                         document["evidence"]["commit"],
                                         "docs/evidence/consumer-install.json")
        self.assertEqual(rebuilt["release"]["status"], "released")
        self.assertEqual(rebuilt["source"]["current_commit"], later)
        self.assertEqual(rebuilt["release"]["blockers"], [])

    def test_committed_identity_document_still_verifies(self):
        document = self.released_fixture()
        self.write("docs/evidence/release-identity.json", json.dumps(document))
        self.commit("later evidence")
        self.assertEqual(release_identity.verify(self.root, document, self.output), [])
        result = subprocess.run(["python3", str(Path(__file__).with_name("release_identity.py")),
                                 "--verify", "--require-released"], cwd=self.root,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.assertEqual(result.returncode, 0, result.stderr.decode())
        self.write("moon.mod", 'name = "test/liwenfuel"\nversion = "0.1.2"\n')
        self.commit("later source")
        self.assertIn("release identity source does not match current state",
                      release_identity.verify(self.root, document, self.output))

    def test_later_source_change_blocks_release(self):
        document = self.released_fixture()
        self.write("moon.mod", 'name = "test/liwenfuel"\nversion = "0.1.2"\n')
        self.commit("later source")
        rebuilt = release_identity.build(self.root, self.output, "v0.1.1",
                                         document["evidence"]["commit"],
                                         "docs/evidence/consumer-install.json")
        self.assertEqual(rebuilt["release"]["status"], "blocked")
        self.assertIn("HEAD is neither the tested source commit nor a later evidence-only commit",
                      rebuilt["release"]["blockers"])

    def test_consumer_version_and_digest_must_match(self):
        document = self.released_fixture()
        self.assertEqual(document["release"]["status"], "released")
        record_path = self.root / "docs/evidence/consumer-install.json"
        record = json.loads(record_path.read_text())
        record["cli_output_sha256"] = "0" * 64
        record_path.write_text(json.dumps(record))
        rebuilt = release_identity.build(self.root, self.output, "v0.1.1",
                                         document["evidence"]["commit"],
                                         "docs/evidence/consumer-install.json")
        self.assertTrue(any("consumer CLI functional identity" in item
                            for item in rebuilt["release"]["blockers"]))
        record["cli_output_sha256"] = self.func_sha
        record["cli_identity"] = "liwenfuel 0.1.0 (LFS-1)"
        record_path.write_text(json.dumps(record))
        rebuilt = release_identity.build(self.root, self.output, "v0.1.1",
                                         document["evidence"]["commit"],
                                         "docs/evidence/consumer-install.json")
        self.assertIn("consumer CLI identity does not match the tested CLI",
                      rebuilt["release"]["blockers"])

    def test_invalid_consumer_record_still_verifies(self):
        self.git("tag", "v0.1.1", self.source_commit)
        legacy = {
            "schema_version": "consumer-install-v1",
            "package": "test/liwenfuel/cmd/liwenfuel",
            "version": "0.1.1",
            "cli_identity": "liwenfuel 0.1.1 (LFS-1)",
            "cli_sha256": self.cli_sha,
            "installation_command": "moon install test/liwenfuel/cmd/liwenfuel@0.1.1",
            "command_status": "ok",
            "executed_at": "2026-11-29T00:00:00Z",
            "source": "public-registry",
        }
        self.write("docs/evidence/consumer-install.json", json.dumps(legacy))
        consumer = "docs/evidence/consumer-install.json"
        evidence_commit = self.commit("evidence")
        document = release_identity.build(self.root, self.output, "v0.1.1", evidence_commit, consumer)
        self.assertEqual(document["release"]["status"], "candidate")
        self.assertEqual(document["consumer_installation"]["status"], "invalid")
        self.assertEqual(document["consumer_installation"]["evidence"], consumer)
        self.assertTrue(any("consumer-install-v2" in item for item in document["release"]["blockers"]))
        self.output.write_text(json.dumps(document), encoding="utf-8")
        self.assertEqual(release_identity.verify(self.root, document, self.output), [])
        result = subprocess.run(["python3", str(Path(__file__).with_name("release_identity.py")), "--verify"],
                                cwd=self.root, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.assertEqual(result.returncode, 0, result.stderr.decode())

    def test_consumer_must_come_from_public_registry(self):
        self.git("tag", "v0.1.1", self.source_commit)
        consumer = self.consumer(source="local-build")
        evidence_commit = self.commit("evidence")
        document = release_identity.build(self.root, self.output, "v0.1.1", evidence_commit, consumer)
        self.assertTrue(any("public registry" in item for item in document["release"]["blockers"]))

    def test_identity_detects_cli_change(self):
        document = self.released_fixture()
        self.write("build/liwenfuel", b"changed-cli")
        rebuilt = release_identity.build(self.root, self.output, "v0.1.1",
                                         document["evidence"]["commit"],
                                         "docs/evidence/consumer-install.json")
        self.assertIn("CLI binary does not match its evidence digest", rebuilt["release"]["blockers"])

    def test_evidence_commit_must_contain_current_manifests(self):
        document = self.released_fixture()
        path = self.root / "docs/evidence/evidence-manifest.json"
        evidence = json.loads(path.read_text())
        evidence["uncommitted_change"] = True
        path.write_text(json.dumps(evidence))
        rebuilt = release_identity.build(self.root, self.output, "v0.1.1",
                                         document["evidence"]["commit"],
                                         "docs/evidence/consumer-install.json")
        self.assertTrue(any("does not contain the current docs/evidence/evidence-manifest.json" in item
                            for item in rebuilt["release"]["blockers"]))

    def test_malformed_nested_identity_fails_without_traceback(self):
        document = release_identity.build(self.root, self.output)
        for field in ("release", "source", "evidence", "tag", "package", "cli",
                      "consumer_installation", "commands"):
            with self.subTest(field=field):
                malformed = dict(document, **{field: []})
                self.output.write_text(json.dumps(malformed), encoding="utf-8")
                result = subprocess.run(
                    ["python3", str(Path(__file__).with_name("release_identity.py")), "--verify"],
                    cwd=self.root, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                )
                self.assertEqual(result.returncode, 1)
                self.assertNotIn(b"Traceback", result.stderr)

    def test_skipped_core_evidence_blocks_release(self):
        path = self.root / "docs/evidence/evidence-manifest.json"
        baseline = path.read_text()
        for key in ("spec_suite", "schema_contract", "external_validator"):
            with self.subTest(command=key):
                evidence = json.loads(baseline)
                evidence["summary"][key] = "not executed (dependency missing)"
                path.write_text(json.dumps(evidence))
                document = release_identity.build(self.root, self.output)
                self.assertEqual(document["release"]["status"], "blocked")
                self.assertIn(f"command status is not ok: {key}", document["release"]["blockers"])
        evidence = json.loads(baseline)
        evidence["summary"]["integration"]["not_executed"] = 1
        path.write_text(json.dumps(evidence))
        document = release_identity.build(self.root, self.output)
        self.assertEqual(document["release"]["status"], "blocked")
        self.assertIn("integration tests are not fully executed and passed",
                      document["release"]["blockers"])

    def test_command_failure_blocks_release(self):
        path = self.root / "docs/evidence/evidence-manifest.json"
        evidence = json.loads(path.read_text())
        evidence["summary"]["corpus"] = "not executed (node missing)"
        path.write_text(json.dumps(evidence))
        document = release_identity.build(self.root, self.output)
        self.assertEqual(document["release"]["status"], "blocked")
        self.assertIn("command status is not ok: corpus", document["release"]["blockers"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
