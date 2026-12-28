#!/usr/bin/env python3
"""LIA adapter regression tests with an explicit measured denominator.

Run from the repository root. Temporary fake tools exercise failure contracts;
the final smoke case uses the real CLI, wasm-tools, and Node when available.
"""
import copy
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

try:
    from jsonschema import Draft202012Validator
except ImportError:
    Draft202012Validator = None

ROOT = Path.cwd()
ADAPTER = ROOT / "examples/lia/lia_adapter.py"
SCHEMA = ROOT / "contracts/schemas/lia-manifest.schema.json"
MODULE = ROOT / "examples/add.wasm"
REAL_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
REAL_WASM_TOOLS_ENV = os.environ.get("WASM_TOOLS")
REAL_WASM_TOOLS = (
    Path(REAL_WASM_TOOLS_ENV).resolve()
    if REAL_WASM_TOOLS_ENV
    else ROOT / "temp/tools/cargo-bin/bin/wasm-tools"
)

FAKE_CLI = r'''#!/usr/bin/env python3
import json
import os
import sys
from pathlib import Path

config = json.loads(os.environ["LIA_FAKE_CONFIG"])
command = sys.argv[1]
if command == "run":
    key = "run-metered" if "--fuel" in sys.argv else "run-original"
    entry = config.get(key, config.get("run", {}))
else:
    entry = config.get(command, {})
if command == "instrument" and entry.get("write_metered", True):
    output = Path(sys.argv[sys.argv.index("-o") + 1])
    output.write_bytes(entry.get("metered_bytes", b"metered"))
if "stdout" in entry:
    stdout = entry["stdout"]
else:
    stdout = json.dumps(entry.get("report", {})) + "\n"
sys.stdout.buffer.write(stdout.encode("utf-8"))
sys.stderr.buffer.write(entry.get("stderr", "").encode("utf-8"))
sys.exit(entry.get("rc", 0))
'''

FAKE_WASM_TOOLS = r'''#!/usr/bin/env python3
import json
import os
import sys
from pathlib import Path

config = json.loads(os.environ["LIA_FAKE_CONFIG"])
command = sys.argv[1]
entry = config.get("wasm-tools-" + command, {})
if entry.get("mutate_snapshot"):
    Path(sys.argv[2]).write_bytes(b"changed by fake wasm-tools")
sys.stdout.buffer.write(entry.get("stdout", "").encode("utf-8"))
sys.stderr.buffer.write(entry.get("stderr", "").encode("utf-8"))
sys.exit(entry.get("rc", 0))
'''

DUMP = """============== func 0 ====================
  0x1f | 07          | size of function
  0x20 | 00          | 0 local blocks
  0x21 | 41 01       | i32_const value:1
  0x23 | 41 02       | i32_const value:2
  0x25 | 6a          | i32_add
  0x26 | 0b          | end
"""


def default_config():
    module_sha = hashlib.sha256(MODULE.read_bytes()).hexdigest()
    identity = {
        "schema_version": "report-v1",
        "spec": "LFS-1",
        "tool": "liwenfuel@test",
        "cost_model": "cost-v1",
        "rule_id": "a" * 16,
        "rule_sha256": "a" * 64,
    }
    spec = dict(identity)
    spec.update({
        "fuel": {"signed": True, "bits": 64, "fuel_max": 2**62 - 1, "exhausted_when": "F < 0"},
        "opcodes_covered": 209,
        "import_call_cost": 20,
        "charging": {},
        "dynamic": [],
        "enforcement": {"strict": {}, "bounded_lazy": {}},
        "verification_levels": ["structural", "original-bound", "conditional-bound"],
        "cost_models": [{"id": "cost-v1", "status": "frozen", "verifier_support": "supported", "table_fee": "test"}],
        "unsupported": [],
    })
    capabilities = dict(identity)
    capabilities.update({
        "opcodes_covered": 209,
        "cost_models": [{"id": "cost-v1", "status": "frozen", "verifier_support": "supported", "table_fee": "test"}],
        "adapters": [],
        "enforcements": ["strict", "bounded_lazy"],
        "verification_levels": ["structural", "original-bound", "conditional-bound"],
        "conformance_levels": ["C0", "C1", "C2", "C3", "C4"],
        "engines": [],
    })
    instrument = {
        "schema_version": "report-v1",
        "spec": "LFS-1",
        "tool": "liwenfuel@test",
        "rule_id": "a" * 16,
        "rule_sha256": "a" * 64,
        "policy": "eager",
        "enforcement": "strict",
        "emit": "inline",
        "start_fuel": 100000000,
        "input": {"bytes": MODULE.stat().st_size, "functions": 1, "sha256": module_sha},
        "output": {"bytes": len(b"metered"), "growth_permille": 0},
        "plan": {
            "charge_points": 1,
            "max_segment_cost": 3,
            "max_overrun_fuel": 0,
            "dynamic_sites": {"grow": 0, "bulk8": 0, "bulk1": 0},
            "flat_table_ops": 0,
        },
        "warnings": [],
    }
    verify = {
        "schema_version": "report-v1",
        "ok": True,
        "verification_level": "original-bound",
        "erased_sha256": "b" * 64,
        "violations": [],
        "stats": {"functions_checked": 1, "charge_points": 1, "max_segment_cost": 3},
    }

    def run_report(metered):
        return {
            "schema_version": "report-v1",
            "engine": "v8",
            "engine_version": "test-v8",
            "adapter_capability": "same_instance",
            "instance_lifecycle": "set_and_call_and_get_on_one_instance",
            "budget_set": metered,
            "fuel_before": 100 if metered else None,
            "fuel_after": 97 if metered else None,
            "fuel_used": 3 if metered else None,
            "status": 0 if metered else None,
            "class": "completed",
            "trapped": False,
            "result": "3",
        }

    return {
        "spec": {"report": spec},
        "bound": {"report": {
            "schema_version": "report-v1", "export": "run", "result": "Bounded",
            "bound": 3, "import_call_cost": 0, "host_work": "excluded",
        }},
        "capabilities": {"report": capabilities},
        "instrument": {"report": instrument},
        "verify": {"report": verify},
        "wasm-tools-validate": {},
        "wasm-tools-dump": {"stdout": DUMP},
        "run-original": {"report": run_report(False)},
        "run-metered": {"report": run_report(True)},
    }


class LiaTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if Draft202012Validator is None:
            raise unittest.SkipTest("python3 jsonschema is unavailable")
        cls.schema = json.loads(SCHEMA.read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(cls.schema)
        cls.validator = Draft202012Validator(cls.schema)

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="lia tests ")
        self.addCleanup(self.temporary.cleanup)
        self.work = Path(self.temporary.name)
        self.fake_cli = self.work / "fake-liwenfuel.py"
        self.fake_wasm_tools = self.work / "fake-wasm-tools.py"
        self.fake_cli.write_text(FAKE_CLI, encoding="utf-8")
        self.fake_wasm_tools.write_text(FAKE_WASM_TOOLS, encoding="utf-8")
        self.fake_cli.chmod(0o755)
        self.fake_wasm_tools.chmod(0o755)
        self.counter = 0

    def run_adapter(self, extra=(), config=None, module=MODULE, cli=None, wasm_tools=None):
        config = default_config() if config is None else config
        self.counter += 1
        output = self.work / f"manifest-{self.counter}.json"
        environment = dict(os.environ, LIA_FAKE_CONFIG=json.dumps(config))
        command = [
            sys.executable, str(ADAPTER),
            "--module", str(module),
            "--cli", str(cli or self.fake_cli),
            "--wasm-tools", str(wasm_tools or self.fake_wasm_tools),
            "--out", str(output),
            "--bound-export", "run",
        ] + list(extra)
        process = subprocess.run(command, cwd=ROOT, env=environment, capture_output=True, encoding="utf-8", timeout=30)
        self.assertTrue(output.exists(), process.stderr)
        manifest = json.loads(output.read_text(encoding="utf-8"))
        errors = list(self.validator.iter_errors(manifest))
        self.assertEqual([], [f"{error.json_path}: {error.message}" for error in errors])
        return process, manifest, output

    def command(self, manifest, name):
        return next(item for item in manifest["commands"] if item["name"] == name)

    def comparison(self, manifest, dimension):
        return next(item for item in manifest["comparisons"] if item["dimension"] == dimension)

    def test_success_records_real_command_contract_and_raw_export(self):
        config = default_config()
        config["spec"]["stderr"] = "spec warning\n"
        export = self.work / "raw"
        process, manifest, _ = self.run_adapter(
            ["--invoke", "run", "--fuel", "100", "--export", str(export)], config
        )
        self.assertEqual(0, process.returncode)
        self.assertEqual("complete", manifest["status"])
        self.assertEqual([], manifest["issues"])
        self.assertEqual("spec warning\n", self.command(manifest, "spec")["stderr"])
        self.assertEqual(str(self.fake_cli), self.command(manifest, "spec")["argv"][0])
        self.assertEqual(config["spec"]["report"], self.command(manifest, "spec")["report"])
        self.assertEqual("parseable", self.comparison(manifest, "format")["outcome"])
        self.assertEqual("identical", self.comparison(manifest, "module_identity")["outcome"])
        self.assertEqual("different", self.comparison(manifest, "rule_identity")["outcome"])
        self.assertEqual("not-assessed", self.comparison(manifest, "semantics")["outcome"])
        self.assertEqual("not-comparable", self.comparison(manifest, "fuel_values")["outcome"])
        self.assertEqual("semantically-identical", manifest["execution"]["semantics"])
        self.assertEqual(3, manifest["execution"]["metered"]["fuel_used"])
        metadata = manifest["sources"][0]["cost_model_metadata"]
        self.assertEqual(("cost-v1", "LFS-1", "fuel", "host_work=excluded", "report-v1"),
                         (metadata["model_id"], metadata["spec_identity"], metadata["unit"], metadata["scope"], metadata["version"]))
        raw_spec = (export / "spec.stdout").read_text(encoding="utf-8")
        self.assertEqual(config["spec"]["report"], json.loads(raw_spec))
        self.assertEqual((export / "module.metered.wasm").read_bytes(), b"metered")

    def test_stable_argv_removes_host_paths_from_public_manifests(self):
        process, manifest, _ = self.run_adapter(["--stable-argv"])
        self.assertEqual(0, process.returncode)
        self.assertEqual(["liwenfuel", "spec"], self.command(manifest, "spec")["argv"])
        self.assertEqual(["liwenfuel", "bound", "module.wasm", "--export", "run", "--json"],
                         self.command(manifest, "bound")["argv"])
        self.assertEqual(["wasm-tools", "validate", "module.wasm"],
                         self.command(manifest, "wasm-tools-validate")["argv"])
        for record in manifest["commands"]:
            self.assertFalse(any(str(self.work) in value for value in record["argv"]))

    def test_command_failure_is_fail_closed(self):
        config = default_config()
        config["spec"] = {"rc": 70, "stderr": "internal spec failure\n"}
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertEqual("internal-error", manifest["status"])
        self.assertIsNone(manifest["sources"][0]["cost_model_metadata"]["model_id"])
        self.assertEqual(70, self.command(manifest, "spec")["exit_code"])
        self.assertEqual("internal spec failure\n", self.command(manifest, "spec")["stderr"])
        self.assertNotEqual("parseable", self.comparison(manifest, "format")["outcome"])

    def test_malformed_json_is_not_treated_as_success(self):
        config = default_config()
        config["spec"] = {"rc": 0, "stdout": "{broken json", "stderr": ""}
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertEqual("invalid-json", self.command(manifest, "spec")["status"])
        self.assertEqual("internal-error", manifest["status"])
        self.assertEqual("not-parseable", self.comparison(manifest, "format")["outcome"])

    def test_missing_required_report_field_is_fail_closed(self):
        config = default_config()
        del config["bound"]["report"]["bound"]
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertEqual("invalid-report", self.command(manifest, "bound")["status"])
        self.assertEqual("unavailable", manifest["sources"][0]["bound"]["type"])
        self.assertIsNone(manifest["sources"][0]["bound"]["value"])

    def test_unbounded_is_an_honest_nonzero_report(self):
        config = default_config()
        config["bound"]["report"] = {
            "schema_version": "report-v1", "export": "run", "result": "Unbounded",
            "reason": "Loop", "func": 0, "offset": 34, "chain": [0], "host_work": "excluded",
        }
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(2, process.returncode)
        self.assertEqual("unbounded", manifest["status"])
        self.assertEqual("Unbounded", manifest["sources"][0]["bound"]["type"])
        self.assertEqual("Loop", manifest["sources"][0]["bound"]["reason"])
        self.assertIsNone(manifest["sources"][0]["bound"]["value"])

    def test_unsupported_input_does_not_claim_verification(self):
        config = default_config()
        config["instrument"] = {"rc": 2, "stderr": "LF-E002 unsupported\n", "write_metered": False}
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(2, process.returncode)
        self.assertEqual("unsupported", manifest["status"])
        self.assertEqual("rejected", self.command(manifest, "instrument")["status"])
        self.assertNotIn("verify", [item["name"] for item in manifest["commands"]])
        self.assertEqual("not-run", manifest["sources"][0]["verification"]["status"])
        self.assertIsNone(manifest["sources"][0]["verification"]["ok"])

    def test_verify_rejection_preserves_the_cli_report(self):
        config = default_config()
        rejected = copy.deepcopy(config["verify"]["report"])
        rejected["ok"] = False
        rejected["violations"] = [{"code": "VF-101", "func": 0, "offset": 4, "message": "ABI export missing"}]
        config["verify"] = {"rc": 3, "report": rejected, "stderr": "rejected\n"}
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(3, process.returncode)
        self.assertEqual("verify-rejected", manifest["status"])
        self.assertEqual("rejected", manifest["sources"][0]["verification"]["status"])
        self.assertEqual(rejected, self.command(manifest, "verify")["report"])

    def test_different_cost_models_are_never_comparable(self):
        config = default_config()
        for key in ("spec", "capabilities"):
            config[key]["report"]["cost_model"] = "cost-v2"
            config[key]["report"]["rule_id"] = "c" * 16
            config[key]["report"]["rule_sha256"] = "c" * 64
        config["capabilities"]["report"]["cost_models"] = [{"id": "cost-v2", "status": "evaluating", "verifier_support": "evaluating", "table_fee": "test"}]
        config["instrument"]["report"]["rule_id"] = "c" * 16
        config["instrument"]["report"]["rule_sha256"] = "c" * 64
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(0, process.returncode)
        self.assertEqual("cost-v2", manifest["sources"][0]["cost_model_metadata"]["model_id"])
        self.assertEqual("not-comparable", self.comparison(manifest, "fuel_values")["outcome"])

    def test_snapshot_mutation_breaks_module_identity(self):
        config = default_config()
        config["wasm-tools-dump"]["mutate_snapshot"] = True
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertEqual("internal-error", manifest["status"])
        self.assertIsNone(manifest["sources"][1]["module"]["sha256"])
        self.assertEqual("not-assessed", self.comparison(manifest, "module_identity")["outcome"])

    def test_instrument_snapshot_identity_mismatch_is_fail_closed(self):
        config = default_config()
        config["instrument"]["report"]["input"]["sha256"] = "0" * 64
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertTrue(any("input identity" in issue for issue in manifest["issues"]))

    def test_spec_identity_mismatch_is_fail_closed(self):
        config = default_config()
        config["capabilities"]["report"]["spec"] = "OTHER"
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertEqual("different", self.comparison(manifest, "rule_identity")["outcome"])
        self.assertTrue(any("identity mismatch" in issue for issue in manifest["issues"]))

    def test_semantics_are_computed_from_both_executions(self):
        config = default_config()
        config["run-metered"]["report"]["result"] = "4"
        process, manifest, _ = self.run_adapter(["--invoke", "run", "--fuel", "100"], config)
        self.assertEqual(70, process.returncode)
        self.assertEqual("different", manifest["execution"]["semantics"])
        self.assertEqual("not-assessed", self.comparison(manifest, "semantics")["outcome"])

    def test_equivalent_original_and_metered_traps_are_identical(self):
        config = default_config()
        original = copy.deepcopy(config["run-original"]["report"])
        original.update({"class": "unclassified_trap", "trapped": True, "result": "null"})
        metered = copy.deepcopy(config["run-metered"]["report"])
        metered.update({"rc": 21, "class": "guest_trap", "trapped": True, "result": "null", "fuel_used": 1, "fuel_after": 99})
        config["run-original"] = {"rc": 22, "report": original}
        config["run-metered"] = {"rc": 21, "report": metered}
        process, manifest, _ = self.run_adapter(["--invoke", "run", "--fuel", "100"], config)
        self.assertEqual(22, process.returncode)
        self.assertEqual("runtime-trap", manifest["status"])
        self.assertEqual("semantically-identical", manifest["execution"]["semantics"])

    def test_fuel_exhaustion_is_reported_without_inventing_original_execution(self):
        config = default_config()
        config["bound"]["report"] = {
            "schema_version": "report-v1", "export": "run", "result": "Unbounded",
            "reason": "Loop", "func": 0, "offset": 34, "chain": [0], "host_work": "excluded",
        }
        exhausted = copy.deepcopy(config["run-metered"]["report"])
        exhausted.update({"class": "fuel_exhausted", "trapped": True, "result": "null", "fuel_after": -2, "fuel_used": 22, "status": 1})
        config["run-metered"] = {"rc": 20, "report": exhausted}
        process, manifest, _ = self.run_adapter(
            ["--invoke", "run", "--fuel", "20", "--no-original-run"], config
        )
        self.assertEqual(20, process.returncode)
        self.assertEqual("fuel-exhausted", manifest["status"])
        self.assertEqual("partial", manifest["execution"]["status"])
        self.assertEqual("not-assessed", manifest["execution"]["semantics"])
        self.assertEqual(22, manifest["execution"]["metered"]["fuel_used"])

    def test_reference_validation_failure_is_fail_closed(self):
        config = default_config()
        config["wasm-tools-validate"] = {"rc": 1, "stderr": "invalid module\n"}
        process, manifest, _ = self.run_adapter(config=config)
        self.assertEqual(70, process.returncode)
        self.assertFalse(manifest["sources"][1]["verification"]["ok"])
        self.assertEqual("invalid module\n", self.command(manifest, "wasm-tools-validate")["stderr"])

    def test_schema_rejects_extra_fields_and_incomplete_cost_metadata(self):
        config = default_config()
        _, manifest, _ = self.run_adapter(config=config)
        extra = copy.deepcopy(manifest)
        extra["unexpected"] = True
        self.assertTrue(list(self.validator.iter_errors(extra)))
        incomplete = copy.deepcopy(manifest)
        del incomplete["sources"][0]["cost_model_metadata"]["unit"]
        self.assertTrue(list(self.validator.iter_errors(incomplete)))

    @unittest.skipUnless(
        REAL_CLI.is_file() and os.access(REAL_CLI, os.X_OK)
        and REAL_WASM_TOOLS.is_file() and os.access(REAL_WASM_TOOLS, os.X_OK)
        and MODULE.is_file() and shutil.which("node"),
        "real CLI, wasm-tools, add.wasm, or Node is unavailable",
    )
    def test_real_add_smoke(self):
        process, manifest, _ = self.run_adapter(
            ["--invoke", "run", "--fuel", "100"], cli=REAL_CLI, wasm_tools=REAL_WASM_TOOLS
        )
        self.assertEqual(0, process.returncode, process.stderr)
        self.assertEqual("complete", manifest["status"])
        self.assertEqual(3, manifest["sources"][0]["bound"]["value"])
        self.assertEqual(3, manifest["execution"]["metered"]["fuel_used"])
        self.assertTrue(manifest["sources"][0]["verification"]["ok"])
        self.assertEqual("original-bound", manifest["sources"][0]["verification"]["level"])
        self.assertEqual("not-assessed", self.comparison(manifest, "semantics")["outcome"])


def main():
    if Draft202012Validator is None:
        print("lia: not executed (python3 jsonschema unavailable)")
        return 77
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(LiaTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    skipped = len(result.skipped)
    failed = len(result.failures) + len(result.errors)
    measured = result.testsRun - skipped
    passed = measured - failed
    print(f"lia: {passed}/{measured} cases passed; {skipped} skipped; {result.testsRun} discovered")
    return 0 if result.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
