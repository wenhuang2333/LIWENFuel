#!/usr/bin/env python3
"""Contract test for the cross-tool divergence record (plan §6.3).

Fake tools exercise agreement, all four divergence categories, raw-output
retention, unavailable and timed-out tools, control modules, malformed packs
and paths, determinism and read-only behavior. The real pack and checked-in
evidence are validated structurally; when the candidate CLI and both external
validators are available, a real record is produced and checked.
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
TOOL = ROOT / "script/tool_divergence.py"
SCHEMA = ROOT / "contracts/schemas/tool-divergence-record.schema.json"
PACK_SCHEMA = ROOT / "contracts/schemas/version-vector-pack.schema.json"
REAL_PACK = ROOT / "tests/vectors/version/vector-pack-v1.json"
EVIDENCE = ROOT / "_build/evidence/tool-divergence.json"
CHECKS = 0

BASE_SPEC = {
    "cost_model": "cost-v1",
    "rule_id": "29c4f2e4f979920a",
    "rule_sha256": "2" * 64,
}
ALT_SPEC = {
    "cost_model": "cost-v1",
    "rule_id": "0" * 16,
    "rule_sha256": "3" * 64,
}
BASE_VERIFY = {
    "schema_version": "report-v1",
    "ok": True,
    "verification_level": "original-bound",
    "violations": [],
}

FAKE_CLI = """\
#!/usr/bin/env python3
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
    raise SystemExit(0)
print("unknown command", file=sys.stderr)
raise SystemExit(2)
"""

FAKE_ALT = """\
#!/usr/bin/env python3
import os
import sys

args = sys.argv[1:]
if args == ["--version"]:
    print("liwenfuel 8.0.0 (LFS-1)")
    raise SystemExit(0)
if args[:1] == ["spec"]:
    print(os.environ.get("FAKE_ALT_SPEC", "{}"))
    raise SystemExit(0)
print("unknown command", file=sys.stderr)
raise SystemExit(2)
"""

FAKE_VALIDATOR = """\
#!/usr/bin/env python3
import os
import sys
import time

if sys.argv[1:] == ["--version"]:
    print("fake-validator 1.0")
    raise SystemExit(0)
mode = os.environ.get("%s", "accept")
if mode == "sleep":
    time.sleep(2)
    raise SystemExit(0)
if mode == "domain":
    print("error: unsupported feature", file=sys.stderr)
    raise SystemExit(1)
if mode == "ambiguous":
    print("error: validation failed", file=sys.stderr)
    raise SystemExit(1)
raise SystemExit(0)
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
    env = dict(os.environ)
    env.update(
        FAKE_SPEC=json.dumps(BASE_SPEC),
        FAKE_ALT_SPEC=json.dumps(ALT_SPEC),
        FAKE_VERIFY=json.dumps(BASE_VERIFY),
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


def record(root, *extra, env=None, out="record.json"):
    return run_tool(
        root,
        "record",
        "--pack", "pack.json",
        "--liwenfuel", "fake-liwenfuel",
        "--wasm-tools", "fake-wasm-tools",
        "--wabt", "fake-wabt",
        "--out", out,
        *extra,
        env=env,
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    real_cli = Path(args.cli).resolve()
    if not TOOL.is_file():
        raise SystemExit(f"tool divergence recorder not found: {TOOL}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-tool-divergence-test-") as directory:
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
        alt = root / "fake-alt"
        alt.write_text(textwrap.dedent(FAKE_ALT), encoding="utf-8")
        alt.chmod(0o755)
        wasm_tools = root / "fake-wasm-tools"
        wasm_tools.write_text(textwrap.dedent(FAKE_VALIDATOR % "FAKE_WASM_TOOLS_MODE"), encoding="utf-8")
        wasm_tools.chmod(0o755)
        wabt = root / "fake-wabt"
        wabt.write_text(textwrap.dedent(FAKE_VALIDATOR % "FAKE_WABT_MODE"), encoding="utf-8")
        wabt.chmod(0o755)
        env_accept = environment()

        accept = record(root, env=env_accept, out="accept.json")
        case("agreement record succeeds", accept.returncode == 0, accept.stderr)
        case("agreement summary counts every observation", "12 observed" in accept.stdout, accept.stdout)
        accepted = load(root / "accept.json")
        case("record carries both vectors", [item["id"] for item in accepted["cases"]] == ["add", "add-eight"])
        case("both stages agree on acceptance", all(
            item[stage]["agreement"] == "accept"
            for item in accepted["cases"]
            for stage in ("original", "metered")
        ))
        case("the metered artifact is recorded once per case", all(
            item["metered"]["artifact"] is not None for item in accepted["cases"]
        ))
        case("no divergence is emitted on agreement", accepted["divergences"] == [])
        case("summary adds up", accepted["summary"]["observations"] == 12
             and accepted["summary"]["observed"] == 12)
        case("all three tools are available", [tool["status"] for tool in accepted["tools"]]
             == ["available", "available", "available"])
        case("the reference rule identity is recorded", accepted["rules"][0]["report"] == BASE_SPEC)
        validate(SCHEMA, accepted, "agreement record")

        second = record(root, env=env_accept, out="accept-2.json")
        case("a second record succeeds", second.returncode == 0, second.stderr)
        case("records are byte-identical", (root / "accept.json").read_bytes() == (root / "accept-2.json").read_bytes())

        domain = record(root, env=environment(FAKE_WASM_TOOLS_MODE="domain"), out="domain.json")
        case("a domain rejection fails the record", domain.returncode == 1, domain.stderr)
        domain_doc = load(root / "domain.json")
        case("every domain admission split is input-domain", all(
            item["category"] == "input-domain" for item in domain_doc["divergences"]
        ), str(domain_doc["divergences"]))
        case("the accepting and rejecting sets are recorded", any(
            item["stage"] == "original"
            and item["accepting"] == ["liwenfuel", "wabt"]
            and item["rejecting"] == ["wasm-tools"]
            for item in domain_doc["divergences"]
        ), str(domain_doc["divergences"]))
        case("raw output from both sides is retained", (
            "instrumented" in domain_doc["cases"][0]["original"]["observations"][0]["stdout"]
            and "unsupported feature" in domain_doc["cases"][0]["original"]["observations"][1]["stderr"]
        ))
        case("domain divergence summary counts", domain_doc["summary"]["by_category"]["input-domain"] == 4)
        validate(SCHEMA, domain_doc, "domain record")

        ambiguous = record(root, env=environment(FAKE_WABT_MODE="ambiguous"), out="ambiguous.json")
        case("an unexplained rejection fails the record", ambiguous.returncode == 1, ambiguous.stderr)
        ambiguous_doc = load(root / "ambiguous.json")
        case("an unexplained split is specification-ambiguity", all(
            item["category"] == "specification-ambiguity" for item in ambiguous_doc["divergences"]
        ), str(ambiguous_doc["divergences"]))
        case("ambiguity summary counts", ambiguous_doc["summary"]["by_category"]["specification-ambiguity"] == 4)

        timed = record(
            root,
            "--timeout", "0.2",
            env=environment(FAKE_WABT_MODE="sleep"),
            out="timed.json",
        )
        case("a timed-out tool fails the record", timed.returncode == 1, timed.stderr)
        timed_doc = load(root / "timed.json")
        case("a timed-out tool is not executed", all(
            item["status"] == "not_executed"
            for item in timed_doc["cases"][0]["original"]["observations"]
            if item["tool"] == "wabt"
        ))
        case("a timed-out tool is an observation-capability divergence", all(
            item["category"] == "observation-capability" for item in timed_doc["divergences"]
        ), str(timed_doc["divergences"]))
        case("the timeout reason is retained", "timed out after 0.2s" in timed_doc["cases"][0]["original"]["observations"][2]["stderr"])
        case("timeout summary counts", timed_doc["summary"]["not_executed"] == 4
             and timed_doc["summary"]["by_category"]["observation-capability"] == 4)
        validate(SCHEMA, timed_doc, "timeout record")

        rule = record(
            root,
            "--rule-cli", "alternate=fake-alt",
            env=env_accept,
            out="rule.json",
        )
        case("a rule identity difference fails the record", rule.returncode == 1, rule.stderr)
        rule_doc = load(root / "rule.json")
        case("rule divergence is categorized as rule", any(
            item["stage"] == "rules"
            and item["category"] == "rule"
            and item["tools"] == ["alternate", "liwenfuel"]
            for item in rule_doc["divergences"]
        ), str(rule_doc["divergences"]))
        case("rule divergence names the differing field", any(
            "rule_id:" in item["detail"] for item in rule_doc["divergences"]
        ))
        case("cases still agree when only the rule identity differs", rule_doc["summary"]["cases_with_divergence"] == 0)
        case("rule tools are recorded", [tool["id"] for tool in rule_doc["tools"]]
             == ["liwenfuel", "wasm-tools", "wabt", "alternate"])
        validate(SCHEMA, rule_doc, "rule record")

        missing_rule = record(
            root,
            "--rule-cli", "ghost=this-tool-does-not-exist",
            env=env_accept,
            out="missing-rule.json",
        )
        case("a missing rule CLI fails the record", missing_rule.returncode == 1, missing_rule.stderr)
        missing_doc = load(root / "missing-rule.json")
        case("a missing rule CLI is observation-capability", any(
            item["stage"] == "rules"
            and item["category"] == "observation-capability"
            and item["unobserved"] == ["ghost"]
            for item in missing_doc["divergences"]
        ), str(missing_doc["divergences"]))
        case("the missing rule CLI stays in the tool list", any(
            tool["id"] == "ghost" and tool["status"] == "unavailable"
            for tool in missing_doc["tools"]
        ))

        control_module = root / "control.wasm"
        control_module.write_bytes(b"\x00asm\x01\x00\x00\x00")
        control = record(
            root,
            "--control", "gc-control=control.wasm",
            env=env_accept,
            out="control.json",
        )
        case("a control record succeeds", control.returncode == 0, control.stderr)
        control_doc = load(root / "control.json")
        case("the control case is marked as a control", control_doc["cases"][-1]["kind"] == "control")
        case("the control case carries its own digest", control_doc["cases"][-1]["module"]["sha256"]
             == hashlib.sha256(control_module.read_bytes()).hexdigest())
        case("controls extend the summary", control_doc["summary"]["cases"] == 3
             and control_doc["summary"]["observations"] == 18)
        validate(SCHEMA, control_doc, "control record")

        rejected = record(
            root,
            env=environment(FAKE_INSTRUMENT_FAIL="1", FAKE_INSTRUMENT_ERROR="LF-E002 unsupported (at byte 0x0)"),
            out="rejected.json",
        )
        case("a reference rejection fails the record", rejected.returncode == 1, rejected.stderr)
        rejected_doc = load(root / "rejected.json")
        case("a reference rejection is input-domain", rejected_doc["summary"]["by_category"]["input-domain"] == 2)
        case("a rejected original makes the metered stage not-applicable", all(
            item["metered"]["agreement"] == "not_observed"
            and item["metered"]["artifact"] is None
            for item in rejected_doc["cases"]
        ))
        case("a rejected original does not cascade into capability divergences",
             rejected_doc["summary"]["by_category"]["observation-capability"] == 0)
        case("all metered observations are not-applicable", rejected_doc["summary"]["not_applicable"] == 6)
        validate(SCHEMA, rejected_doc, "rejected record")

        result = run_tool(
            root, "record", "--pack", "pack.json",
            "--control", "add=control.wasm",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("a duplicate control id exits 2", result.returncode == 2, result.stderr)
        case("a duplicate control id is named", "duplicate case id" in result.stderr, result.stderr)

        result = run_tool(
            root, "record", "--pack", "pack.json", "--control", "noequals",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("a malformed control exits 2", result.returncode == 2, result.stderr)
        case("a malformed control is named", "must be NAME=PATH" in result.stderr, result.stderr)

        result = run_tool(
            root, "record", "--pack", "pack.json", "--control", "escape=../module.wasm",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("a control path escape exits 2", result.returncode == 2, result.stderr)
        case("a control path escape is named", "repository-relative path" in result.stderr, result.stderr)

        # Malformed and drifting inputs fail closed before any tool runs.
        drifted = json.loads(json.dumps(pack))
        drifted["vectors"][0]["sha256"] = "0" * 64
        (root / "pack-drift.json").write_text(json.dumps(drifted, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--pack", "pack-drift.json",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("module digest drift exits 2", result.returncode == 2, result.stderr)
        case("module digest drift is named", "module digest does not match" in result.stderr, result.stderr)

        escaped = json.loads(json.dumps(pack))
        escaped["vectors"][0]["module"] = "../module.wasm"
        (root / "pack-escape.json").write_text(json.dumps(escaped, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--pack", "pack-escape.json",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("a pack path escape exits 2", result.returncode == 2, result.stderr)
        case("a pack path escape is named", "repository-relative path" in result.stderr, result.stderr)

        (root / "malformed.json").write_text("{", encoding="utf-8")
        result = run_tool(
            root, "record", "--pack", "malformed.json",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("a malformed pack exits 2", result.returncode == 2, result.stderr)
        case("a malformed pack is named", "cannot read vector pack" in result.stderr, result.stderr)

        duplicate = json.loads(json.dumps(pack))
        text = json.dumps(duplicate, indent=2)
        text = text.replace(
            '"schema_version": "version-vector-pack-v1",',
            '"schema_version": "version-vector-pack-v1",\n  "schema_version": "version-vector-pack-v1",',
            1,
        )
        (root / "pack-duplicate.json").write_text(text + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--pack", "pack-duplicate.json",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("a duplicate pack key exits 2", result.returncode == 2, result.stderr)
        case("a duplicate pack key is named", "duplicate key schema_version" in result.stderr, result.stderr)

        unsupported = json.loads(json.dumps(pack))
        unsupported["schema_version"] = "version-vector-pack-v9"
        (root / "pack-v9.json").write_text(json.dumps(unsupported, indent=2) + "\n", encoding="utf-8")
        result = run_tool(
            root, "record", "--pack", "pack-v9.json",
            "--liwenfuel", "fake-liwenfuel", "--wasm-tools", "fake-wasm-tools", "--wabt", "fake-wabt",
            env=env_accept,
        )
        case("an unsupported pack schema exits 2", result.returncode == 2, result.stderr)
        case("an unsupported pack schema is named", "unsupported vector pack schema" in result.stderr, result.stderr)

        # Read-only behavior: the pack and module are unchanged by recording.
        pack_before = (root / "pack.json").read_bytes()
        module_before = module.read_bytes()
        record(root, env=env_accept, out="read-only.json")
        case("the pack is not rewritten", (root / "pack.json").read_bytes() == pack_before)
        case("the module is not rewritten", module.read_bytes() == module_before)

    # The checked-in real pack and record are structurally tied together.
    real_pack = load(REAL_PACK)
    case("the real pack declares seven vectors", len(real_pack["vectors"]) == 7)
    validate(PACK_SCHEMA, real_pack, "real vector pack")
    if EVIDENCE.is_file():
        evidence = load(EVIDENCE)
        case("the checked-in record uses the divergence schema", evidence["schema_version"] == "tool-divergence-record-v1")
        case("the checked-in record covers ten cases", evidence["summary"]["cases"] == 10)
        case("the checked-in record has seven vectors and three controls", (
            sum(1 for item in evidence["cases"] if item["kind"] == "vector") == 7
            and sum(1 for item in evidence["cases"] if item["kind"] == "control") == 3
        ))
        case("the checked-in record finds three input-domain divergences", (
            evidence["summary"]["divergences"] == 3
            and evidence["summary"]["by_category"]["input-domain"] == 3
        ))
        case("the checked-in record keeps raw rejection output", any(
            item["case"] == "wasm5-valtypes" and item["stage"] == "original"
            for item in evidence["divergences"]
        ) and any(
            "LF-E002" in observation["stderr"]
            for case_item in evidence["cases"]
            if case_item["id"] == "wasm5-valtypes"
            for observation in case_item["original"]["observations"]
            if observation["tool"] == "liwenfuel"
        ))
        case("the checked-in record pins cost-v1", evidence["rules"][0]["report"]["rule_id"] == "29c4f2e4f979920a")
        validate(SCHEMA, evidence, "checked-in record")
    else:
        print("skip: checked-in tool divergence record is absent")

    available = (
        real_cli.is_file()
        and shutil.which("wasm-tools") is not None
        and shutil.which("wasm-validate") is not None
    )
    if available:
        with tempfile.TemporaryDirectory(prefix="liwenfuel-tool-divergence-real-") as directory:
            out = Path(directory) / "real.json"
            result = subprocess.run(
                [
                    sys.executable, "-B", str(TOOL), "record",
                    "--pack", str(REAL_PACK),
                    "--liwenfuel", str(real_cli),
                    "--out", str(out),
                ],
                cwd=ROOT,
                capture_output=True,
                text=True,
                check=False,
            )
            case("the candidate agrees with both real validators", result.returncode == 0, result.stderr + result.stdout)
            real = load(out)
            case("the real record covers seven vectors", real["summary"]["cases"] == 7)
            case("the real record observes every stage", real["summary"]["observed"] == 42
                 and real["summary"]["divergences"] == 0)
            case("the real record pinpoints cost-v1", real["rules"][0]["report"]["rule_id"] == "29c4f2e4f979920a")
            validate(SCHEMA, real, "real record")

            valtypes = ROOT / ".mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm"
            if valtypes.is_file():
                out = Path(directory) / "real-control.json"
                result = subprocess.run(
                    [
                        sys.executable, "-B", str(TOOL), "record",
                        "--pack", str(REAL_PACK),
                        "--liwenfuel", str(real_cli),
                        "--control", f"wasm5-valtypes={valtypes.relative_to(ROOT)}",
                        "--out", str(out),
                    ],
                    cwd=ROOT,
                    capture_output=True,
                    text=True,
                    check=False,
                )
                case("a real declared-unsupported control diverges", result.returncode == 1, result.stderr)
                control = load(out)
                case("the real control is input-domain", control["summary"]["by_category"]["input-domain"] == 1)
                case("the real control has exactly one divergence", control["summary"]["divergences"] == 1)
                case("the real control has no metered stage", control["summary"]["not_applicable"] == 3)
                case("the real control keeps all three tool outputs", all(
                    len(item["original"]["observations"]) == 3 for item in control["cases"]
                    if item["kind"] == "control"
                ))
                validate(SCHEMA, control, "real control record")
            else:
                print("skip: real declared-unsupported control is absent")
    else:
        print("skip: real record needs the candidate CLI, wasm-tools and wasm-validate")

    print(f"tool-divergence: {CHECKS}/{CHECKS} checks passed")


if __name__ == "__main__":
    main()
