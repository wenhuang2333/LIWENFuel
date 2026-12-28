#!/usr/bin/env python3
"""Replay the public GC Phase A vector pack against the CLI.

Reads tests/vectors/gc/vector-pack-v1.json, materializes each module in a
temporary directory, runs admission, type graph, type check, instruction
inventory, metering plan and their independent checks, and compares every
pinned status, count and digest. The pack is data, not a support claim: a digest
or count mismatch is drift and fails the replay.

Exit: 0 all checks passed; 1 drift or pack error.
"""

import argparse
import hashlib
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HEX64 = re.compile(r"^[0-9a-f]{64}$")
CHECKS = 0


def check(condition, label):
    global CHECKS
    if not condition:
        raise AssertionError(label)
    CHECKS += 1


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, err = run(cli, *argv, "--json")
    try:
        return rc, json.loads(out), out, err
    except json.JSONDecodeError:
        raise AssertionError(
            f"{argv[0]} did not emit JSON: rc={rc} stdout={out[:160]!r} "
            f"stderr={err[:160]!r}"
        )


def require_keys(document, keys, label):
    check(isinstance(document, dict), label + " must be an object")
    check(set(document) == set(keys), label + " must have exactly " + ", ".join(keys))


def resolve_source(case):
    source = case["source"]
    check(isinstance(source, dict), "source must be an object")
    keys = ["kind", "bytes"] if source.get("kind") == "hex" else ["kind", "path"]
    require_keys(source, keys, "source")
    if source["kind"] == "hex":
        raw = source["bytes"]
        check(isinstance(raw, str) and len(raw) % 2 == 0, "source.bytes must be even hex")
        try:
            return bytes.fromhex(raw)
        except ValueError:
            raise AssertionError("source.bytes is not valid hex")
    check(source["kind"] == "path", "source.kind must be hex or path")
    rel = Path(source["path"])
    check(not rel.is_absolute() and ".." not in rel.parts, "source.path must be repo-relative")
    full = (ROOT / rel).resolve()
    check(
        str(full).startswith(str(ROOT) + os.sep) and full.is_file(),
        "source.path must resolve inside the repository",
    )
    return full.read_bytes()


def compare_admission(document, expected, label):
    for key in ("status", "code", "feature", "offset"):
        check(document.get(key) == expected[key], f"{label}.{key}")


def compare_graph(document, expected, label):
    for key in ("status", "first_gc_offset", "graph_sha256"):
        check(document.get(key) == expected[key], f"{label}.{key}")
    check(len(document.get("types", [])) == expected["types"], f"{label}.types")
    fields = sum(len(item.get("fields", [])) for item in document.get("types", []))
    check(fields == expected["fields"], f"{label}.fields")


def compare_inventory(document, expected, label):
    check(document.get("status") == expected["status"], f"{label}.status")
    check(document.get("body_count") == expected["body_count"], f"{label}.body_count")
    check(
        document.get("instruction_count") == expected["instructions"],
        f"{label}.instructions",
    )
    check(
        document.get("inventory_sha256") == expected["inventory_sha256"],
        f"{label}.inventory_sha256",
    )
    immediates = sum(
        len(item.get("immediates", [])) for item in document.get("instructions", [])
    )
    check(immediates == expected["immediates"], f"{label}.immediates")


def compare_plan(document, expected, label):
    for key in (
        "status",
        "static_sites",
        "immediate_sites",
        "dynamic_sites",
        "static_precharge_total",
        "plan_sha256",
    ):
        check(document.get(key) == expected[key], f"{label}.{key}")


def expect_failure(rc, stderr, expected, label):
    check(rc == expected["exit"], label + ".exit")
    check(expected["code"] in stderr, label + ".code")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument(
        "--pack",
        default=str(ROOT / "tests/vectors/gc/vector-pack-v1.json"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")
    pack = json.loads(Path(args.pack).read_text())
    require_keys(
        pack,
        ["schema_version", "profile_version", "description", "cases"],
        "vector pack",
    )
    check(pack["schema_version"] == "gc-vector-pack-v1", "pack schema")
    check(pack["profile_version"] == "gc-restricted-0", "pack profile")
    check(isinstance(pack["cases"], list) and len(pack["cases"]) > 0, "pack cases")
    names = set()
    work = Path(tempfile.mkdtemp(prefix="lf_gcvec_"))
    for index, case in enumerate(pack["cases"]):
        name = case.get("name")
        check(isinstance(name, str) and name not in names, f"case {index} name")
        names.add(name)
        require_keys(
            case,
            ["name", "source", "module_sha256", "admission", "graph", "type_check",
             "inventory", "plan", "checks"],
            name,
        )
        bytes_ = resolve_source(case)
        digest = hashlib.sha256(bytes_).hexdigest()
        check(digest == case["module_sha256"], f"{name}.module_sha256")
        check(bool(HEX64.match(case["module_sha256"])), f"{name}.module_sha256 format")
        path = work / (name + ".wasm")
        path.write_bytes(bytes_)

        admission = case["admission"]
        require_keys(admission, ["status", "code", "feature", "offset"], f"{name}.admission")
        rc, document, _, _ = json_command(cli, "gc-admit", path)
        expected_rc = {"rejected": 3, "malformed": 2}.get(admission["status"], 0)
        check(rc == expected_rc, f"{name}.admission.exit")
        compare_admission(document, admission, f"{name}.admission")

        graph = case["graph"]
        require_keys(
            graph,
            ["status", "first_gc_offset", "types", "fields", "graph_sha256"],
            f"{name}.graph",
        )
        rc, document, _, _ = json_command(cli, "gc-type-graph", path)
        check(rc == 0, f"{name}.graph.exit")
        compare_graph(document, graph, f"{name}.graph")

        type_check = case["type_check"]
        if type_check.get("fails"):
            rc, _, err = run(cli, "gc-type-check", path)
            expect_failure(rc, err, type_check, f"{name}.type_check")
        else:
            require_keys(
                type_check,
                ["status", "type_count", "supertype_edges", "concrete_refs",
                 "runtime_type_uses", "module_type_uses", "issues", "check_sha256"],
                f"{name}.type_check",
            )
            rc, document, _, _ = json_command(cli, "gc-type-check", path)
            check(rc == (3 if type_check["status"] == "invalid" else 0),
                  f"{name}.type_check.exit")
            for key in ("status", "type_count", "supertype_edges", "concrete_refs",
                        "runtime_type_uses", "module_type_uses", "check_sha256"):
                check(document.get(key) == type_check[key], f"{name}.type_check.{key}")
            check(len(document.get("issues", [])) == type_check["issues"],
                  f"{name}.type_check.issues")

        inventory = case["inventory"]
        if inventory.get("fails"):
            rc, _, err = run(cli, "gc-inventory", path)
            expect_failure(rc, err, inventory, f"{name}.inventory")
        else:
            require_keys(
                inventory,
                ["status", "body_count", "instructions", "immediates", "inventory_sha256"],
                f"{name}.inventory",
            )
            rc, document, _, _ = json_command(cli, "gc-inventory", path)
            check(rc == 0, f"{name}.inventory.exit")
            compare_inventory(document, inventory, f"{name}.inventory")

        plan = case["plan"]
        if plan.get("fails"):
            rc, _, err = run(cli, "gc-metering-plan", path)
            expect_failure(rc, err, plan, f"{name}.plan")
        else:
            require_keys(
                plan,
                [
                    "status", "static_sites", "immediate_sites", "dynamic_sites",
                    "static_precharge_total", "plan_sha256",
                ],
                f"{name}.plan",
            )
            rc, document, _, _ = json_command(cli, "gc-metering-plan", path)
            check(rc == 0, f"{name}.plan.exit")
            compare_plan(document, plan, f"{name}.plan")

        checks = case["checks"]
        require_keys(
            checks, ["graph", "inventory", "plan", "type_check"], f"{name}.checks"
        )
        for kind, command, first_key in (
            ("graph", "gc-check-graph", "graph_sha256"),
            ("inventory", "gc-check-inventory", "inventory_sha256"),
            ("plan", "gc-check-plan", "plan_sha256"),
            ("type_check", "gc-check-type", "check_sha256"),
        ):
            expected = checks[kind]
            if expected.get("fails"):
                rc, _, err = run(cli, command, path)
                expect_failure(rc, err, expected, f"{name}.checks.{kind}")
                continue
            require_keys(expected, ["status", "second_sha256"], f"{name}.checks.{kind}")
            rc, document, _, _ = json_command(cli, command, path)
            check(rc == 0, f"{name}.checks.{kind}.exit")
            check(document.get("status") == expected["status"], f"{name}.checks.{kind}.status")
            check(
                document.get("second_sha256") == expected["second_sha256"],
                f"{name}.checks.{kind}.second_sha256",
            )
            first = case[kind].get(first_key)
            check(
                document.get(first_key) == first,
                f"{name}.checks.{kind}.{first_key}",
            )
    print(
        f"gc-vector: {CHECKS}/{CHECKS} checks passed "
        f"({len(pack['cases'])} cases, sha256 bound)"
    )


if __name__ == "__main__":
    try:
        main()
    except AssertionError as error:
        raise SystemExit(f"gc-vector: FAILED: {error}")
