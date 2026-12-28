#!/usr/bin/env python3
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

import evidence_manifest
import release_assets


class EvidenceManifestTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)
        subprocess.run(["git", "config", "user.name", "Evidence Test"], cwd=self.root, check=True)
        subprocess.run(["git", "config", "user.email", "evidence-test@example.invalid"], cwd=self.root, check=True)
        subprocess.run(["git", "config", "commit.gpgsign", "false"], cwd=self.root, check=True)
        subprocess.run(["git", "config", "core.hooksPath", str(self.root / "no-hooks")], cwd=self.root, check=True)
        self.write("moon.mod", 'name = "test/liwenfuel"\nversion = "0.1.1"\n')
        self.write("_build/evidence/check-summary.md",
                   "# summary\n\nlia: not executed (test)\ncorpus: not executed (test)\n"
                   "release-assets: not executed (test)\n")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "fixture")
        self.output = self.root / "_build/evidence/evidence-manifest.json"

    def tearDown(self):
        self.temporary.cleanup()

    def git(self, *args):
        return subprocess.run(["git", *args], cwd=self.root, check=True,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE).stdout.decode().strip()

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)
        return self.git("rev-parse", "HEAD")

    def write(self, relative, content):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8")

    def build(self):
        return evidence_manifest.build(self.root, "sh script/check.sh", 0)

    def save(self, document):
        self.output.write_text(json.dumps(document), encoding="utf-8")

    def test_external_validator_status_is_parsed(self):
        self.write("_build/evidence/check-summary.md", "# summary\nexternal-validator: ok\n")
        summary = evidence_manifest.parse_summary(self.root / "_build/evidence/check-summary.md")
        self.assertEqual(summary["external_validator"], "ok")

    def test_failed_gate_keeps_completed_cli_identity_status(self):
        self.write("_build/evidence/check-summary.md",
                   "gate: FAILED (exit 1)\n"
                   "cli-identity: ok (liwenfuel 0.1.1 (LFS-1))\n"
                   "audit: failed\n")
        summary = evidence_manifest.parse_summary(self.root / "_build/evidence/check-summary.md")
        self.assertEqual(summary["cli_identity"], "ok (liwenfuel 0.1.1 (LFS-1))")
        self.assertEqual(summary["consumer_audit"], "failed")

    def test_nested_evidence_is_inventoried_and_verifies(self):
        self.write("_build/evidence/runs/deep/result.txt", "executed\n")
        document = self.build()
        paths = [row["path"] for row in document["evidence"]]
        self.assertIn("_build/evidence/runs/deep/result.txt", paths)
        self.save(document)
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 0)

    def test_release_identity_is_not_part_of_its_own_hash_chain(self):
        self.write("_build/evidence/release-identity.json", '{"release":{"status":"candidate"}}\n')
        document = self.build()
        paths = [row["path"] for row in document["evidence"]]
        self.assertNotIn("_build/evidence/release-identity.json", paths)
        self.save(document)
        self.write("_build/evidence/release-identity.json", '{"release":{"status":"blocked"}}\n')
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 0)

    def test_new_evidence_is_detected(self):
        document = self.build()
        self.save(document)
        self.write("_build/evidence/new.txt", "new\n")
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 1)

    def test_missing_evidence_is_detected(self):
        self.write("_build/evidence/run.txt", "run\n")
        document = self.build()
        self.save(document)
        (self.root / "_build/evidence/run.txt").unlink()
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 1)

    def test_digest_change_is_detected(self):
        self.write("_build/evidence/run.txt", "run\n")
        document = self.build()
        self.save(document)
        self.write("_build/evidence/run.txt", "changed\n")
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 1)

    def test_non_evidence_path_is_rejected(self):
        document = self.build()
        document["evidence"].append({
            "path": "moon.mod", "bytes": (self.root / "moon.mod").stat().st_size,
            "sha256": evidence_manifest.sha256_file(self.root / "moon.mod"),
        })
        self.save(document)
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 1)

    def test_lia_denominator_is_recomputed(self):
        self.write("examples/lia/vectors/add.wasm", b"wasm")
        self.write("contracts/schemas/lia-manifest.schema.json", json.dumps({"type": "object"}))
        digest = evidence_manifest.sha256_file(self.root / "examples/lia/vectors/add.wasm")
        vector = {
            "source": "demo/gen_vectors.py::add",
            "artifact": "examples/lia/vectors/add.wasm",
            "sha256": digest,
            "bytes": 4,
            "cases": [{"expected_adapter_exit": 0, "adapter_exit": 0,
                       "module": {"sha256": digest},
                       "manifest": {"status": "complete", "exit_code": 0,
                                    "module": {"sha256": digest}},
                       "conclusions": {"fuel_values": "not-comparable"}}],
        }
        report = {
            "schema_version": "lia-vector-report-v1",
            "manifest_schema": "contracts/schemas/lia-manifest.schema.json",
            "denominator": {"vector_families": 1, "cases": 1,
                            "adapter_manifests": 1, "schema_validated_manifests": 1},
            "vectors": [vector],
        }
        self.write("examples/lia/public-vectors.json", json.dumps(report))
        errors = []
        result = evidence_manifest.validate_lia(self.root, errors)
        self.assertEqual(errors, [])
        self.assertEqual(result["denominator"]["cases"], 1)
        report["denominator"]["cases"] = 2
        self.write("examples/lia/public-vectors.json", json.dumps(report))
        evidence_manifest.validate_lia(self.root, errors)
        self.assertTrue(any("denominator" in error for error in errors))

    def test_lia_expected_nonzero_outcomes_are_complete_manifests(self):
        self.write("examples/lia/vectors/loop.wasm", b"loop")
        self.write("contracts/schemas/lia-manifest.schema.json", json.dumps({"type": "object"}))
        digest = evidence_manifest.sha256_file(self.root / "examples/lia/vectors/loop.wasm")
        manifest = {"status": "fuel-exhausted", "exit_code": 20,
                    "module": {"sha256": digest}}
        report = {
            "schema_version": "lia-vector-report-v1",
            "manifest_schema": "contracts/schemas/lia-manifest.schema.json",
            "denominator": {"vector_families": 1, "cases": 1,
                            "adapter_manifests": 1, "schema_validated_manifests": 1},
            "vectors": [{
                "source": "demo/gen_vectors.py::loop",
                "artifact": "examples/lia/vectors/loop.wasm",
                "sha256": digest, "bytes": 4,
                "cases": [{"expected_adapter_exit": 20, "adapter_exit": 20,
                           "module": {"sha256": digest}, "manifest": manifest,
                           "conclusions": {"fuel_values": "not-comparable"}}],
            }],
        }
        self.write("examples/lia/public-vectors.json", json.dumps(report))
        errors = []
        evidence_manifest.validate_lia(self.root, errors)
        self.assertEqual(errors, [])
        manifest["status"] = "complete"
        self.write("examples/lia/public-vectors.json", json.dumps(report))
        evidence_manifest.validate_lia(self.root, errors)
        self.assertTrue(any("incomplete or inconsistent" in error for error in errors))

    def test_corpus_dimensions_are_recomputed(self):
        dimensions = ("binary_validation", "control_flow", "trap_semantics", "resource_metering",
                      "performance", "differential_testing")
        cases = []
        for case_id, status in (("pass-case", "pass"), ("unsupported-case", "unsupported"),
                                ("unexecuted-case", "not_executed")):
            cases.append({
                "id": case_id, "new": False,
                "disposition": "declared-unsupported" if status == "unsupported" else "ok",
                "dimensions": {name: {"status": status} for name in dimensions},
            })
        rows = {}
        for name in dimensions:
            rows[name] = {"pass": 1, "fail": 0, "not_executed": 1, "not_applicable": 0,
                          "unsupported": 1, "not_comparable": 0, "total": 3,
                          "executed": 1, "excluded": 1, "denominator": 1}
        report = {
            "schema_version": "mwcb-report-v1", "gate": {"ok": True}, "cases": cases,
            "summary": {"case_count": 3, "total": 3, "ok": 2, "declared_unsupported": 1,
                        "regression": 0, "dimensions": rows},
            "comparability": {},
        }
        self.write("_build/evidence/corpus.json", json.dumps(report))
        errors = []
        result = evidence_manifest.validate_corpus(self.root, errors)
        self.assertEqual(errors, [])
        self.assertEqual(result["dimensions"]["binary_validation"]["denominator"], 1)
        report["summary"]["dimensions"]["binary_validation"]["pass"] = 2
        self.write("_build/evidence/corpus.json", json.dumps(report))
        evidence_manifest.validate_corpus(self.root, errors)
        self.assertTrue(any("binary_validation pass" in error for error in errors))

    def test_release_artifacts_outside_evidence_are_covered(self):
        for relative in release_assets.ROLES:
            self.write(relative, b"asset\n")
        for relative in ("contracts/schemas/audit-summary.schema.json", "contracts/schemas/lia-manifest.schema.json",
                         "contracts/schemas/verify-report.schema.json"):
            self.write(relative, b"{}\n")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "assets")
        inventory = release_assets.build(self.root, self.root / "_build/evidence/release-assets.json")
        release_assets.atomic_write(self.root / "_build/evidence/release-assets.json", inventory)
        self.write("_build/evidence/check-summary.md", "# summary\nrelease-assets: ok\n")
        reports, assets, errors = evidence_manifest.structured_reports(
            self.root, evidence_manifest.parse_summary(self.root / "_build/evidence/check-summary.md"))
        self.assertEqual(errors, [])
        self.assertEqual(reports["release_assets"]["asset_count"], len(inventory["assets"]))
        rows = evidence_manifest.artifact_rows(self.root, assets)
        self.assertTrue(rows)
        self.assertTrue(all(not row["path"].startswith("_build/evidence/") for row in rows))
        document = self.build()
        self.save(document)
        self.commit("evidence only")
        self.assertEqual(evidence_manifest.verify(self.root, self.output), 0)
        self.write("tests/vectors/release/bundle-v1.json", b"tampered\n")
        inventory_errors = release_assets.verify(self.root, inventory,
                                                 self.root / "_build/evidence/release-assets.json")
        self.assertTrue(any("digest mismatch" in error for error in inventory_errors))


if __name__ == "__main__":
    unittest.main(verbosity=1)
