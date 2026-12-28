#!/usr/bin/env python3
"""Contract test for the old-versus-candidate MWCBS replay harness (plan §6.3).

A fake CLI exercises recording, agreement, all four divergence categories,
malformed packs and baselines, determinism and read-only behavior. The real
0.2.0 baseline is validated structurally; when node and the candidate CLI are
available, the candidate replays the same pack against it.

Usage: python3 script/version_replay_test.py [--cli PATH]
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOL = ROOT / "script/version_replay.py"
PACK_SCHEMA = ROOT / "contracts/schemas/version-vector-pack.schema.json"
RECORD_SCHEMA = ROOT / "contracts/schemas/version-replay-record.schema.json"
COMPARISON_SCHEMA = ROOT / "contracts/schemas/version-replay-comparison.schema.json"
REAL_PACK = ROOT / "tests/vectors/version/vector-pack-v1.json"
REAL_BASELINE = ROOT / "tests/vectors/version/baseline-0.2.0.json"
CHECKS = 0

BASE_SPEC = {
    "schema_version": "report-v1",
    "cost_model": "cost-v1",
    "rule_id": "29c4f2e4f979920a",
    "rule_sha256": "2" * 64,
}
BASE_VERIFY = {
    "schema_version": "report-v1",
    "ok": True,
    "verification_level": "original-bound",
    "erased_sha256": "a" * 64,
    "violations": [],
    "stats": {"functions_checked": 1, "charge_points": 1, "max_segment_cost": 3},
}
BASE_RUN = {
    "schema_version": "report-v1",
    "engine": "v8",
    "engine_version": "node-test",
    "adapter_capability": "same_instance",
    "instance_lifecycle": "set_and_call_and_get_on_one_instance",
    "budget_set": True,
    "fuel_before": 100,
    "fuel_after": 97,
    "fuel_used": 3,
    "status": 0,
    "class": "completed",
    "trapped": False,
    "result": "3",
}

FAKE_CLI = """\
#!/usr/bin/env python3
import json
import os
import shutil
import sys

args = sys.argv[1:]
if args == ["--version"]:
    print(os.environ.get("FAKE_VERSION", "liwenfuel 9.0.0 (LFS-1)"))
    raise SystemExit(0)
if args[:1] == ["spec"]:
    print(os.environ.get("FAKE_SPEC", "{}"))
    raise SystemExit(0)
if args[:1] == ["instrument"]:
    if os.environ.get("FAKE_INSTRUMENT_FAIL") == "1":
        print(os.environ.get("FAKE_INSTRUMENT_ERROR", "instrument failed"), file=sys.stderr)
        raise SystemExit(2)
    target = args[args.index("-o") + 1]
    shutil.copyfile(args[1], target)
    print("instrumented " + args[1] + " -> " + target)
    raise SystemExit(0)
if args[:1] == ["verify"]:
    print(os.environ.get("FAKE_VERIFY", "{}"))
    raise SystemExit(int(os.environ.get("FAKE_VERIFY_EXIT", "0")))
if args[:1] == ["run"]:
    if os.environ.get("FAKE_RUN_UNAVAILABLE") == "1":
        print("unknown option: --json", file=sys.stderr)
        raise SystemExit(1)
    print(os.environ.get("FAKE_RUN", "{}"))
    raise SystemExit(int(os.environ.get("FAKE_RUN_EXIT", "0")))
print("unknown command", file=sys.stderr)
raise SystemExit(1)
"""


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def run_tool(root, *args, env=None):
    return subprocess.run(
        [sys.executable, "-B", str(TOOL), *map(str, args)],
        cwd=root,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )


def environment(**overrides):
    spec = json.dumps(overrides.pop("spec", BASE_SPEC))
    verify = json.dumps(overrides.pop("verify", BASE_VERIFY))
    run = json.dumps(overrides.pop("run", BASE_RUN))
    env = dict(os.environ)
    env.update(
        FAKE_SPEC=spec,
        FAKE_VERIFY=verify,
        FAKE_RUN=run,
    )
    env.update({key: str(value) for key, value in overrides.items()})
    return env


def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def validate(schema_path, document, label):
    try:
        from jsonschema import Draft202012Validator
    except ImportError:
        return
    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    errors = list(Draft202012Validator(schema).iter_errors(document))
    case(f"{label} matches its schema", not errors, str(errors[:1]))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    real_cli = Path(args.cli).resolve()
    if not TOOL.is_file():
        raise SystemExit(f"version replay tool not found: {TOOL}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-version-replay-test-") as directory:
        root = Path(directory)
        module = root / "module.wasm"
        module.write_bytes(b"\x00asm\x01\x00\x00\x00")
        module_sha = hashlib.sha256(module.read_bytes()).hexdigest()
        pack = {
            "schema_version": "version-vector-pack-v1",
            "vectors": [
                {
                    "id": "add",
                    "module": "module.wasm",
                    "sha256": module_sha,
                    "bytes": module.stat().st_size,
                    "export": "run",
                    "arguments": [],
                    "fuel": 100,
                },
                {
                    "id": "add-eight",
                    "module": "module.wasm",
                    "sha256": module_sha,
                    "bytes": module.stat().st_size,
                    "export": "run",
                    "arguments": ["8"],
                    "fuel": 1000,
                },
            ],
        }
        (root / "pack.json").write_text(json.dumps(pack, indent=2) + "\n", encoding="utf-8")
        fake = root / "fake-liwenfuel"
        fake.write_text(textwrap.dedent(FAKE_CLI), encoding="utf-8")
        fake.chmod(0o755)
        env_a = environment()

        record = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--out", "baseline.json", env=env_a,
        )
        case("record succeeds", record.returncode == 0, record.stderr)
        case("record reports the case count", "recorded 2 case(s)" in record.stdout, record.stdout)
        baseline = load(root / "baseline.json")
        case("record carries both cases", [item["id"] for item in baseline["cases"]] == ["add", "add-eight"])
        case("record captures the fake tool version", baseline["tool"]["version"] == "liwenfuel 9.0.0 (LFS-1)")
        case("record captures the rule identity", baseline["identity"]["report"]["rule_id"] == "29c4f2e4f979920a")
        case(
            "record normalizes the work directory",
            "<work>" in baseline["cases"][0]["instrument"]["stdout"],
            baseline["cases"][0]["instrument"]["stdout"],
        )
        validate(RECORD_SCHEMA, baseline, "record")

        agree = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "agree.json", env=env_a,
        )
        case("identical replay agrees", agree.returncode == 0, agree.stderr + agree.stdout)
        case("agreement summary names both cases", "2 agree, 0 diverge" in agree.stdout, agree.stdout)
        comparison = load(root / "agree.json")
        case("agreement summary object", comparison["summary"] == {"cases": 2, "agreeing": 2, "diverging": 0})
        case("identity agrees", comparison["identity"]["result"] == "agree")
        validate(COMPARISON_SCHEMA, comparison, "comparison")

        changed_run = dict(BASE_RUN, result="4", fuel_after=96, fuel_used=4)
        changed = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "changed.json",
            env=environment(run=changed_run),
        )
        case("a semantic difference fails the comparison", changed.returncode == 1, changed.stderr)
        changed_doc = load(root / "changed.json")
        case("semantic difference is categorized", all(
            item["category"] == "specification-ambiguity"
            for item in changed_doc["divergences"]
        ), str(changed_doc["divergences"]))
        case("semantic difference keeps both raw outputs", (
            '"result": "3"' in changed_doc["cases"][0]["baseline"]["run"]["stdout"]
            and '"result": "4"' in changed_doc["cases"][0]["candidate"]["run"]["stdout"]
        ))
        case("semantic difference names the result field", any(
            item["command"] == "run" and item["field"] == "result"
            for item in changed_doc["divergences"]
        ))

        changed_spec = dict(BASE_SPEC, rule_id="0" * 16)
        changed_rule = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "rule.json",
            env=environment(spec=changed_spec),
        )
        case("a rule identity difference fails the comparison", changed_rule.returncode == 1, changed_rule.stderr)
        rule_doc = load(root / "rule.json")
        case("rule identity difference is categorized as rule", any(
            item["command"] == "identity" and item["field"] == "rule_id" and item["category"] == "rule"
            for item in rule_doc["divergences"]
        ), str(rule_doc["divergences"]))
        case("rule identity difference marks identity diverge", rule_doc["identity"]["result"] == "diverge")

        unavailable = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "unavailable.json",
            env=environment(FAKE_RUN_UNAVAILABLE="1"),
        )
        case("a missing run capability fails the comparison", unavailable.returncode == 1, unavailable.stderr)
        unavailable_doc = load(root / "unavailable.json")
        case("missing run is an observation-capability difference", any(
            item["command"] == "run"
            and item["category"] == "observation-capability"
            for item in unavailable_doc["divergences"]
        ), str(unavailable_doc["divergences"]))

        unsupported = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "unsupported.json",
            env=environment(FAKE_INSTRUMENT_FAIL="1", FAKE_INSTRUMENT_ERROR="LF-E002 unsupported (at byte 0x0)"),
        )
        case("an input rejection fails the comparison", unsupported.returncode == 1, unsupported.stderr)
        unsupported_doc = load(root / "unsupported.json")
        case("input rejection is an input-domain difference", any(
            item["command"] == "instrument" and item["category"] == "input-domain"
            for item in unsupported_doc["divergences"]
        ), str(unsupported_doc["divergences"]))
        case("input rejection does not cascade into verify/run", all(
            item["command"] == "instrument"
            for item in unsupported_doc["divergences"]
        ), str(unsupported_doc["divergences"]))

        # Malformed and drifting inputs fail closed before comparison.
        drifted = load(root / "baseline.json")
        drifted["vector_pack"]["sha256"] = "0" * 64
        (root / "baseline-drift.json").write_text(json.dumps(drifted, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline-drift.json", "--out", "drift-out.json", env=env_a,
        )
        case("baseline pack drift exits 2", result.returncode == 2, result.stderr)
        case("baseline pack drift is named", "different vector pack" in result.stderr, result.stderr)

        bad_pack = dict(pack)
        bad_pack["vectors"] = [dict(pack["vectors"][0], sha256="0" * 64)]
        (root / "pack-drift.json").write_text(json.dumps(bad_pack, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack-drift.json",
            "--out", "unused.json", env=env_a,
        )
        case("module digest drift exits 2", result.returncode == 2, result.stderr)
        case("module digest drift is named", "module digest does not match" in result.stderr, result.stderr)

        escaped = json.loads(json.dumps(pack))
        escaped["vectors"][0]["module"] = "../module.wasm"
        (root / "pack-escape.json").write_text(json.dumps(escaped, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack-escape.json",
            "--out", "unused.json", env=env_a,
        )
        case("path escape exits 2", result.returncode == 2, result.stderr)
        case("path escape is named", "repository-relative path" in result.stderr, result.stderr)

        missing = json.loads(json.dumps(pack))
        missing["vectors"][0]["module"] = "absent.wasm"
        (root / "pack-missing.json").write_text(json.dumps(missing, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack-missing.json",
            "--out", "unused.json", env=env_a,
        )
        case("missing module exits 2", result.returncode == 2, result.stderr)

        (root / "malformed.json").write_text("{", encoding="utf-8")
        result = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "malformed.json",
            "--out", "unused.json", env=env_a,
        )
        case("malformed pack exits 2", result.returncode == 2, result.stderr)
        case("malformed pack is named", "cannot read vector pack" in result.stderr, result.stderr)

        duplicate = json.loads(json.dumps(pack))
        text = json.dumps(duplicate, indent=2)
        text = text.replace(
            '"schema_version": "version-vector-pack-v1",',
            '"schema_version": "version-vector-pack-v1",\n  "schema_version": "version-vector-pack-v1",',
            1,
        )
        (root / "pack-duplicate.json").write_text(text + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack-duplicate.json",
            "--out", "unused.json", env=env_a,
        )
        case("duplicate pack key exits 2", result.returncode == 2, result.stderr)
        case("duplicate pack key is named", "duplicate key schema_version" in result.stderr, result.stderr)

        unsupported_schema = json.loads(json.dumps(pack))
        unsupported_schema["schema_version"] = "version-vector-pack-v9"
        (root / "pack-v9.json").write_text(json.dumps(unsupported_schema, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack-v9.json",
            "--out", "unused.json", env=env_a,
        )
        case("unsupported pack schema exits 2", result.returncode == 2, result.stderr)
        case("unsupported pack schema is named", "unsupported vector pack schema" in result.stderr, result.stderr)

        (root / "baseline-malformed.json").write_text("{", encoding="utf-8")
        result = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline-malformed.json", "--out", "unused.json", env=env_a,
        )
        case("malformed baseline exits 2", result.returncode == 2, result.stderr)
        case("malformed baseline is named", "cannot read baseline record" in result.stderr, result.stderr)

        baseline_schema = load(root / "baseline.json")
        baseline_schema["schema_version"] = "version-replay-record-v9"
        (root / "baseline-v9.json").write_text(json.dumps(baseline_schema, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline-v9.json", "--out", "unused.json", env=env_a,
        )
        case("unsupported baseline schema exits 2", result.returncode == 2, result.stderr)
        case("unsupported baseline schema is named", "not version-replay-record-v1" in result.stderr, result.stderr)

        # Determinism and read-only behavior.
        second = run_tool(
            root, "record", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--out", "baseline-2.json", env=env_a,
        )
        case("a second record succeeds", second.returncode == 0, second.stderr)
        case(
            "records are byte-identical",
            (root / "baseline.json").read_bytes() == (root / "baseline-2.json").read_bytes(),
        )
        first_comparison = load(root / "agree.json")
        second_compare = run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "agree-2.json", env=env_a,
        )
        case("a second comparison succeeds", second_compare.returncode == 0, second_compare.stderr)
        case(
            "comparisons are byte-identical",
            (root / "agree.json").read_bytes() == (root / "agree-2.json").read_bytes(),
        )
        case("baseline is unchanged by comparison", first_comparison["summary"]["cases"] == 2)
        baseline_before = (root / "baseline.json").read_bytes()
        run_tool(
            root, "compare", "--cli", "fake-liwenfuel", "--pack", "pack.json",
            "--baseline", "baseline.json", "--out", "agree-3.json", env=env_a,
        )
        case("the baseline file is not rewritten", (root / "baseline.json").read_bytes() == baseline_before)

    # The checked-in real baseline is structurally tied to the real pack.
    real_baseline = load(REAL_BASELINE)
    real_pack = load(REAL_PACK)
    case("real baseline uses the record schema", real_baseline["schema_version"] == "version-replay-record-v1")
    case("real baseline records 0.2.0", real_baseline["tool"]["version"] == "liwenfuel 0.2.0 (LFS-1)")
    case(
        "real baseline pins the real pack digest",
        real_baseline["vector_pack"]["sha256"] == hashlib.sha256(REAL_PACK.read_bytes()).hexdigest(),
    )
    case(
        "real baseline case list matches the pack",
        [item["id"] for item in real_baseline["cases"]]
        == [vector["id"] for vector in real_pack["vectors"]],
    )
    case("real baseline has seven cases", len(real_baseline["cases"]) == 7)
    case(
        "real baseline records the current cost rule",
        real_baseline["identity"]["report"]["rule_id"] == "29c4f2e4f979920a"
        and real_baseline["identity"]["report"]["rule_sha256"]
        == "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055",
    )
    validate(RECORD_SCHEMA, real_baseline, "real baseline")
    validate(PACK_SCHEMA, real_pack, "real vector pack")

    if shutil.which("node") and real_cli.is_file():
        with tempfile.TemporaryDirectory(prefix="liwenfuel-version-replay-real-") as directory:
            out = Path(directory) / "real-comparison.json"
            result = subprocess.run(
                [
                    sys.executable, "-B", str(TOOL), "compare",
                    "--cli", str(real_cli),
                    "--pack", str(REAL_PACK),
                    "--baseline", str(REAL_BASELINE),
                    "--out", str(out),
                ],
                cwd=ROOT,
                capture_output=True,
                text=True,
                check=False,
            )
            case("the candidate replays the real 0.2.0 baseline", result.returncode == 0, result.stderr + result.stdout)
            real_comparison = load(out)
            case("the real comparison reports seven agreeing cases", real_comparison["summary"]["agreeing"] == 7)
            case("the real comparison identity agrees", real_comparison["identity"]["result"] == "agree")
            validate(COMPARISON_SCHEMA, real_comparison, "real comparison")
    else:
        print("skip: real comparison needs node and a candidate CLI")

    print(f"version-replay: {CHECKS}/{CHECKS} checks passed")


if __name__ == "__main__":
    main()
