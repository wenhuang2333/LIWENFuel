#!/usr/bin/env python3
"""Phase C C2 analysis cost/inventory/plan contract test.

`gc-restricted-1` binds a separate `gc-cost-v1` identity for the four Core
cast instructions. This test pins the profile and cost digests, checks the
four rules, replays the eight positive modules through inventory, metering
plan, and each independent checker, and keeps the default profile byte-for-byte
unchanged. It also validates every report against its schema when `jsonschema`
is installed and, when available, confirms the positive modules are valid for
`wasm-tools`.

The plan still carries no instrumented artifact and no receipt: every site is
precharge-only and `receipt_ready` stays false.

Usage: python3 script/gc_phase_c2_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0

CASTS = (
    (0x14, "ref.test"),
    (0x15, "ref.test null"),
    (0x16, "ref.cast"),
    (0x17, "ref.cast null"),
)
HEAPS = ((0x70, "func"), (0x6F, "extern"))

PROFILE_V0 = "gc-restricted-0"
PROFILE_V1 = "gc-restricted-1"
PROFILE_V1_SHA = "14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc"
PROFILE_V0_SHA = "e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd"
COST_V0_SHA = "ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1"
COST_V1_SHA = "82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559"
V0_CAST_INVENTORY_SHA = "15331ee7fa4f8c14b116fe98f317f1e1870691096a5cfdf71a2e06f8330218cd"
V0_CAST_PLAN_SHA = "f207f333bd45402c8666136ec1fe2046214877c169a2723302120efceb8dae34"


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def module_with_body(body):
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + code


def cast_body(sub, heap):
    return bytes([0x00, 0xD0, heap, 0xFB, *uleb(sub), heap, 0x1A, 0x0B])


def run(cli, *argv, stdin=None):
    proc = subprocess.run(
        [str(cli), *map(str, argv)],
        input=stdin,
        capture_output=True,
        text=not isinstance(stdin, bytes),
        check=False,
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c2_"))
    validators = {}
    if jsonschema is not None:
        for name, path in (
            ("profile", "docs/schema/gc-profile.schema.json"),
            ("cost", "docs/schema/gc-cost-model.schema.json"),
            ("cost_check", "docs/schema/gc-cost-recheck.schema.json"),
            ("inventory", "docs/schema/gc-instruction-inventory.schema.json"),
            ("inventory_check", "docs/schema/gc-inventory-check.schema.json"),
            ("plan", "docs/schema/gc-metering-plan.schema.json"),
            ("plan_check", "docs/schema/gc-plan-check.schema.json"),
        ):
            validators[name] = jsonschema.Draft202012Validator(
                json.loads((ROOT / path).read_text())
            )

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def validate(kind, document, label):
        if kind not in validators:
            return
        errors = sorted(validators[kind].iter_errors(document), key=lambda e: list(e.path))
        if errors:
            detail = "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])
            raise AssertionError(f"{label} violates its schema: {detail}")

    def json_command(*argv):
        rc, out, err = run(cli, *argv, "--json")
        try:
            return rc, json.loads(out), out
        except json.JSONDecodeError:
            raise AssertionError(
                f"{argv[0]} did not emit JSON: rc={rc} stdout={out[:200]!r} "
                f"stderr={err[:200]!r}"
            )

    def write_bytes(label, payload):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        return path

    def write_text(label, text):
        path = work / label
        path.write_text(text)
        return path

    def wasm_tools_accepts(path, label):
        if external is None:
            return
        proc = subprocess.run(
            [str(external), "validate", str(path)],
            capture_output=True, text=True, check=False,
        )
        case(f"wasm-tools accepts {label}", proc.returncode == 0)

    # 1. The default profile and the analysis profile are separate identities.
    rc, v0, v0_out = json_command("gc-profile")
    validate("profile", v0, "profile-v0")
    case("default gc-profile exits zero", rc == 0)
    case("default profile stays gc-restricted-0", v0["profile_version"] == PROFILE_V0)
    case("default profile keeps cost-v1", v0["cost_model"] == "cost-v1")
    case("default profile keeps GC cost undefined", v0["cost_status"] == "undefined-for-gc")
    case("default profile digest is unchanged", v0["profile_sha256"] == PROFILE_V0_SHA)
    rc, explicit0, explicit0_out = json_command("gc-profile", "--profile", PROFILE_V0)
    case("explicit v0 profile matches the default", rc == 0 and explicit0_out == v0_out)

    rc, v1, _ = json_command("gc-profile", "--profile", PROFILE_V1)
    validate("profile", v1, "profile-v1")
    case("analysis profile exits zero", rc == 0)
    case("analysis profile version is gc-restricted-1", v1["profile_version"] == PROFILE_V1)
    case("analysis profile status is defined-analysis", v1["status"] == "defined-analysis")
    case("analysis profile binds gc-cost-v1", v1["cost_model"] == "gc-cost-v1")
    case("analysis cost status is defined-analysis", v1["cost_status"] == "defined-analysis")
    case("analysis profile digest is the C2 identity", v1["profile_sha256"] == PROFILE_V1_SHA)
    case("analysis and default profile digests differ", v1["profile_sha256"] != PROFILE_V0_SHA)

    # 2. The analysis cost model is a separate four-rule identity.
    rc, cost_v1, cost_v1_out = json_command("gc-cost", "--profile", PROFILE_V1)
    validate("cost", cost_v1, "cost-v1")
    case("gc-cost --profile gc-restricted-1 exits zero", rc == 0)
    case("analysis model id is gc-cost-v1", cost_v1["cost_model"] == "gc-cost-v1")
    case("analysis model status is defined-analysis", cost_v1["status"] == "defined-analysis")
    case("analysis model keeps the 31-instruction catalogue", cost_v1["total_instructions"] == 31)
    case("analysis model defines four rules", cost_v1["defined_rules"] == 4)
    case("analysis model has no receipt-ready rule", cost_v1["receipt_ready_rules"] == 0)
    case("analysis model digest is the C2 identity", cost_v1["model_sha256"] == COST_V1_SHA)
    expected_rules = [("ref.test", 20), ("ref.test null", 21), ("ref.cast", 22), ("ref.cast null", 23)]
    case(
        "analysis rules are exactly the four casts",
        [(r["name"], r["subopcode"]) for r in cost_v1["rules"]] == expected_rules,
    )
    for rule in cost_v1["rules"]:
        case(f"{rule['name']} is a static K2 rule", rule["source"] == "static" and rule["base"] == 2 and rule["per_unit"] == 0)
        case(f"{rule['name']} is not receipt-ready", rule["receipt_ready"] is False)
        case(f"{rule['name']} precharges before trap", rule["trap_order"] == "precharge-then-trap")

    rc, cost_v0, _ = json_command("gc-cost")
    validate("cost", cost_v0, "cost-v0")
    case("default cost model is gc-cost-v0", cost_v0["cost_model"] == "gc-cost-v0")
    case("default cost model keeps 31 rules", cost_v0["defined_rules"] == 31)
    case("default cost model digest is unchanged", cost_v0["model_sha256"] == COST_V0_SHA)

    rc, cost_check, _ = json_command("gc-check-cost", "--profile", PROFILE_V1)
    validate("cost_check", cost_check, "cost-check-v1")
    case("analysis cost model verifies", rc == 0 and cost_check["status"] == "verified")
    case("cost check binds gc-cost-v1", cost_check["cost_model"] == "gc-cost-v1")
    case("cost check reports four rules", cost_check["expected_rules"] == 4 == cost_check["actual_rules"])

    cost_file = write_text("cost-v1.json", json.dumps(cost_v1) + "\n")
    rc, published_cost, _ = json_command(
        "gc-check-cost", "--profile", PROFILE_V1, "--cost", cost_file
    )
    case("published analysis cost model verifies",
         rc == 0 and published_cost["status"] == "verified")
    tampered_cost = dict(cost_v1)
    tampered_cost["rules"] = [dict(r) for r in cost_v1["rules"]]
    tampered_cost["rules"][0]["base"] = 3
    tampered_cost_file = write_text("cost-v1-tampered.json", json.dumps(tampered_cost) + "\n")
    rc, _, _ = run(cli, "gc-check-cost", "--profile", PROFILE_V1, "--cost", tampered_cost_file)
    case("tampered analysis cost model exits three", rc == 3)

    rc, _, err = run(cli, "gc-cost", "--profile", "gc-restricted-9")
    case("unknown gc-cost profile exits one", rc == 1 and "unknown GC profile" in err)

    # 3. Positive modules have an analysis inventory and a static plan.
    positives = []
    for sub, name in CASTS:
        for heap, heap_name in HEAPS:
            label = f"{name.replace(' ', '-')}-{heap_name}"
            path = write_bytes(label, module_with_body(cast_body(sub, heap)))
            positives.append((label, name, heap_name, path))

            rc, inventory, _ = json_command("gc-inventory", path, "--profile", PROFILE_V1)
            validate("inventory", inventory, "inventory-" + label)
            case(f"analysis inventory of {label} exits zero", rc == 0)
            case(f"analysis inventory of {label} status",
                 inventory["status"] == "observed-analysis")
            case(f"analysis inventory of {label} binds the profile",
                 inventory["profile_version"] == PROFILE_V1)
            case(f"analysis inventory of {label} records one instruction",
                 inventory["instruction_count"] == 1
                 and inventory["instructions"][0]["name"] == name
                 and inventory["instructions"][0]["immediates"][0]["value"] == heap_name)

            rc, v0_inventory, _ = json_command("gc-inventory", path)
            case(f"default inventory of {label} still rejects", rc == 0
                 and v0_inventory["status"] == "observed-unsupported"
                 and v0_inventory["profile_version"] == PROFILE_V0)
            case(f"default inventory of {label} keeps the module digest",
                 v0_inventory["module_sha256"] == inventory["module_sha256"])

            rc, plan, _ = json_command("gc-metering-plan", path, "--profile", PROFILE_V1)
            validate("plan", plan, "plan-" + label)
            case(f"analysis plan of {label} exits zero", rc == 0)
            case(f"analysis plan of {label} binds gc-cost-v1",
                 plan["profile_version"] == PROFILE_V1
                 and plan["cost_model"] == "gc-cost-v1"
                 and plan["cost_model_sha256"] == COST_V1_SHA)
            case(f"analysis plan of {label} is a static precharge",
                 plan["status"] == "planned-static-complete"
                 and plan["instruction_count"] == 1
                 and plan["static_sites"] == 1
                 and plan["dynamic_sites"] == 0
                 and plan["static_precharge_total"] == 2
                 and plan["static_complete"] is True)
            case(f"analysis plan of {label} emits no receipt",
                 plan["receipt_ready"] is False
                 and plan["sites"][0]["receipt_ready"] is False
                 and plan["sites"][0]["source"] == "static"
                 and plan["sites"][0]["checkpoint"] == "precharge")
            case(f"analysis plan of {label} binds the module digest",
                 plan["module_sha256"] == inventory["module_sha256"])

            rc, check, _ = json_command("gc-check-inventory", path, "--profile", PROFILE_V1)
            validate("inventory_check", check, "inventory-check-" + label)
            case(f"analysis inventory of {label} independently verifies",
                 rc == 0 and check["status"] == "verified")
            case(f"analysis inventory check of {label} binds the profile",
                 check["profile_version"] == PROFILE_V1)
            rc, plan_check, _ = json_command("gc-check-plan", path, "--profile", PROFILE_V1)
            validate("plan_check", plan_check, "plan-check-" + label)
            case(f"analysis plan of {label} independently verifies",
                 rc == 0 and plan_check["status"] == "verified")
            case(f"analysis plan check of {label} binds the profile",
                 plan_check["profile_version"] == PROFILE_V1)
            wasm_tools_accepts(path, label)

    sample = positives[0][3]
    rc, _, sample_inventory_out = json_command(
        "gc-inventory", sample, "--profile", PROFILE_V1
    )
    sample_inventory = write_text("sample-inventory.json", sample_inventory_out)
    rc, published_inventory, _ = json_command(
        "gc-check-inventory", sample, "--profile", PROFILE_V1, "--inventory", sample_inventory
    )
    case("published analysis inventory verifies",
         rc == 0 and published_inventory["status"] == "verified")
    tampered_inventory = dict(json.loads(sample_inventory.read_text()))
    tampered_inventory["inventory_sha256"] = "0" * 64
    tampered_inventory_file = write_text(
        "sample-inventory-tampered.json", json.dumps(tampered_inventory) + "\n"
    )
    rc, _, _ = run(
        cli, "gc-check-inventory", sample, "--profile", PROFILE_V1,
        "--inventory", tampered_inventory_file,
    )
    case("tampered analysis inventory exits three", rc == 3)

    rc, _, sample_plan_out = json_command(
        "gc-metering-plan", sample, "--profile", PROFILE_V1
    )
    sample_plan = write_text("sample-plan.json", sample_plan_out)
    rc, published_plan, _ = json_command(
        "gc-check-plan", sample, "--profile", PROFILE_V1, "--plan", sample_plan
    )
    case("published analysis plan verifies",
         rc == 0 and published_plan["status"] == "verified")
    tampered_plan = dict(json.loads(sample_plan.read_text()))
    tampered_plan["cost_model_sha256"] = "0" * 64
    tampered_plan_file = write_text("sample-plan-tampered.json", json.dumps(tampered_plan) + "\n")
    rc, _, _ = run(
        cli, "gc-check-plan", sample, "--profile", PROFILE_V1, "--plan", tampered_plan_file,
    )
    case("tampered analysis plan exits three", rc == 3)

    # 4. Multi-site plans accumulate only static precharge.
    multi_body = bytes([
        0x00,
        0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0xD0, 0x6F, 0xFB, 0x16, 0x6F, 0x1A,
        0xD0, 0x70, 0xFB, 0x15, 0x70, 0x1A,
        0xD0, 0x6F, 0xFB, 0x17, 0x6F, 0x1A,
        0x0B,
    ])
    multi = write_bytes("multi-cast", module_with_body(multi_body))
    rc, plan, _ = json_command("gc-metering-plan", multi, "--profile", PROFILE_V1)
    case("four casts plan four static sites",
         rc == 0 and plan["instruction_count"] == 4
         and plan["static_sites"] == 4
         and plan["static_precharge_total"] == 8)
    rc, check, _ = json_command("gc-check-plan", multi, "--profile", PROFILE_V1)
    case("four casts independently verify", rc == 0 and check["status"] == "verified")

    # 5. Out-of-profile instructions and heap types stay fail-closed.
    for body, name in (
        (bytes([0x00, 0xFB, 0x00, 0x00, 0x0B]), "struct.new"),
        (bytes([0x00, 0xFB, 0x06, 0x00, 0x0B]), "array.new"),
        (bytes([0x00, 0xFB, 0x0B, 0x00, 0x0B]), "array.get"),
        (bytes([0x00, 0xFB, 0x1A, 0x0B]), "any.convert_extern"),
        (bytes([0x00, 0xFB, 0x1D, 0x0B]), "i31.get_s"),
        (bytes([0x00, 0xFB, 0x7F, 0x0B]), "unknown"),
    ):
        path = write_bytes("out-" + name.replace(".", "-"), module_with_body(body))
        rc, _, err = run(cli, "gc-inventory", path, "--profile", PROFILE_V1)
        case(f"analysis inventory rejects {name}", rc == 2 and "LF-E" in err)
        rc, _, err = run(cli, "gc-metering-plan", path, "--profile", PROFILE_V1)
        case(f"analysis plan rejects {name}", rc == 2 and "LF-E" in err)

    for sub, heap, feature in (
        (0x14, 0x6E, "any"), (0x16, 0x6B, "struct"), (0x15, 0x69, "exn"),
        (0x17, 0x6D, "eq"), (0x14, 0x00, "typeidx"),
    ):
        path = write_bytes(
            f"heap-{sub:02x}-{heap:02x}", module_with_body(cast_body(sub, heap)),
        )
        rc, _, err = run(cli, "gc-metering-plan", path, "--profile", PROFILE_V1)
        case(f"analysis plan rejects heap {heap:02x} for {sub:02x}",
             rc == 2 and "LF-E002" in err)

    malformed = write_bytes("malformed", b"\0asm\x01\0\0\0\x01")
    rc, _, err = run(cli, "gc-inventory", malformed, "--profile", PROFILE_V1)
    case("analysis inventory rejects a malformed module", rc == 2 and "LF-E001" in err)
    rc, _, err = run(cli, "gc-metering-plan", malformed, "--profile", PROFILE_V1)
    case("analysis plan rejects a malformed module", rc == 2 and "LF-E001" in err)

    # 6. A Core module stays empty under the analysis profile.
    core = write_bytes("core", b"\0asm\x01\0\0\0")
    rc, inventory, _ = json_command("gc-inventory", core, "--profile", PROFILE_V1)
    case("analysis inventory of a Core module is empty",
         rc == 0 and inventory["status"] == "no-gc-instructions")
    rc, plan, _ = json_command("gc-metering-plan", core, "--profile", PROFILE_V1)
    case("analysis plan of a Core module is empty",
         rc == 0 and plan["status"] == "no-gc-instructions" and plan["receipt_ready"] is False)

    # 7. The default profile's cast outputs are unchanged byte-for-byte.
    cast = write_bytes("default-cast", module_with_body(cast_body(0x14, 0x70)))
    rc, v0_inventory, _ = json_command("gc-inventory", cast)
    case("default cast inventory digest is unchanged",
         v0_inventory["inventory_sha256"] == V0_CAST_INVENTORY_SHA)
    rc, v0_plan, _ = json_command("gc-metering-plan", cast)
    case("default cast plan digest is unchanged",
         v0_plan["plan_sha256"] == V0_CAST_PLAN_SHA)

    # 8. Schemas reject a v1 report that borrows the v0 cost identity.
    if jsonschema is not None:
        forged = dict(v0_plan)
        forged["profile_version"] = PROFILE_V1
        errors = list(validators["plan"].iter_errors(forged))
        case("schema rejects a v1 plan bound to gc-cost-v0", len(errors) > 0)
        forged_profile = dict(v1)
        forged_profile["cost_model"] = "cost-v1"
        errors = list(validators["profile"].iter_errors(forged_profile))
        case("schema rejects a v1 profile bound to cost-v1", len(errors) > 0)

    if external is None:
        print("gc-phase-c2: external differential not run (wasm-tools unavailable)")
    else:
        print(f"gc-phase-c2: external differential {sum(1 for _ in positives)}/{len(positives)} modules accepted")
    print(f"gc-phase-c2: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
