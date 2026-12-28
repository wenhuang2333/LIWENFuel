#!/usr/bin/env python3
"""Replay the public GC Phase B vector pack against the CLI.

Reads tests/vectors/gc/vector-pack-v2.json, materializes each module in a
temporary directory, runs decoding, cost sites, precharge plan, instrumentation,
the independent check and byte-exact erasure under gc-restricted-2, and compares
every pinned status, count and digest. The pack is data, not a support claim:
a digest or count mismatch is drift and fails the replay.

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
PROFILE = "gc-restricted-2"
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
        return rc, json.loads(out) if out.strip() else None, out, err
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


def compare_admission(document, expected, rc, label):
    check(rc == expected["exit"], label + ".exit")
    check(document.get("status") == expected["status"], label + ".status")
    if expected["status"] == "accepted-decode":
        reason = document.get("reason", "")
        instructions = re.search(r"decoded (\d+) GC instruction", reason)
        types = re.search(r"and (\d+) GC type", reason)
        check(instructions is not None and instructions.group(1) == expected["instruction_count"],
              label + ".instruction_count")
        check(types is not None and types.group(1) == expected["type_entries"],
              label + ".type_entries")
        check(document.get("code") is None, label + ".code")
        return
    for key in ("code", "feature", "offset"):
        check(document.get(key) == expected.get(key), label + "." + key)


def compare_cost(document, expected, label):
    for key in ("status", "resolved_sites", "unresolved_sites", "total_cost",
                "report_sha256"):
        check(document.get(key) == expected[key], label + "." + key)
    check(document.get("schema_version") == "gc-cost-sites-v1", label + ".schema_version")
    check(document.get("profile_version") == PROFILE, label + ".profile_version")


def compare_plan(document, expected, label):
    for key in ("status", "precharge_sites", "runtime_sites", "precharge_total",
                "plan_sha256"):
        check(document.get(key) == expected[key], label + "." + key)
    check(document.get("schema_version") == "gc-precharge-plan-v1", label + ".schema_version")
    check(document.get("profile_version") == PROFILE, label + ".profile_version")


def compare_instrument(document, expected, label):
    for key, value in expected.items():
        check(document.get(key) == value, label + "." + key)
    check(document.get("schema_version") == "gc-instrument-v2", label + ".schema_version")
    check(document.get("profile_version") == PROFILE, label + ".profile_version")
    check(document.get("original_sha256") == expected.get("original_sha256", None)
          or document.get("original_sha256") is not None, label + ".original_sha256")
    check(document.get("receipt_ready") is False, label + ".receipt_ready")
    sites = document.get("sites", [])
    check(len(sites) == expected["site_count"], label + ".sites")
    check(sum(1 for site in sites if site.get("checkpoint") == "runtime-precharge")
          == expected["runtime_sites"], label + ".runtime_sites")


def compare_check(document, expected, label):
    check(document.get("status") == expected["status"], label + ".status")
    check(document.get("erased_bytes_equal") == expected["erased_bytes_equal"],
          label + ".erased_bytes_equal")
    check(document.get("expected_sites") == expected["expected_sites"],
          label + ".expected_sites")
    check(document.get("checked_sites") == expected["checked_sites"],
          label + ".checked_sites")
    check(len(document.get("mismatches", [])) == expected["mismatches"],
          label + ".mismatches")
    check(document.get("check_sha256") == expected["check_sha256"], label + ".check_sha256")
    check(document.get("schema_version") == "gc-instrument-check-v2",
          label + ".schema_version")
    check(document.get("profile_version") == PROFILE, label + ".profile_version")


def expect_failure(rc, stderr, expected, label):
    check(rc == expected["exit"], label + ".exit")
    check(expected["code"] in stderr, label + ".code")
    if expected.get("marker"):
        check(expected["marker"] in stderr, label + ".marker")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument(
        "--pack",
        default=str(ROOT / "tests/vectors/gc/vector-pack-v2.json"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")
    pack = json.loads(Path(args.pack).read_text())
    require_keys(pack, ["schema_version", "profile_version", "description", "cases"],
                 "vector pack")
    check(pack["schema_version"] == "gc-vector-pack-v2", "pack schema")
    check(pack["profile_version"] == PROFILE, "pack profile")
    check(isinstance(pack["cases"], list) and len(pack["cases"]) > 0, "pack cases")
    names = set()
    work = Path(tempfile.mkdtemp(prefix="lf_gcvecv2_"))
    for index, case in enumerate(pack["cases"]):
        name = case.get("name")
        check(isinstance(name, str) and name not in names, f"case {index} name")
        names.add(name)
        check(all(key in case for key in
                  ("name", "source", "module_sha256", "admission")),
              name + " must contain name, source, module_sha256, admission")
        bytes_ = resolve_source(case)
        digest = hashlib.sha256(bytes_).hexdigest()
        check(digest == case["module_sha256"], f"{name}.module_sha256")
        check(bool(HEX64.match(case["module_sha256"])), f"{name}.module_sha256 format")
        path = work / (name + ".wasm")
        path.write_bytes(bytes_)

        refusal = case.get("refusals", {})
        rc, document, _, _ = json_command(cli, "gc-admit", path, "--profile", PROFILE)
        check(document is not None, f"{name}.admission JSON")
        compare_admission(document, case["admission"], rc, f"{name}.admission")

        if "cost" in case:
            rc, document, _, _ = json_command(cli, "gc-cost-sites", path, "--profile", PROFILE)
            check(rc == 0, f"{name}.cost.exit")
            check(document is not None, f"{name}.cost JSON")
            compare_cost(document, case["cost"], f"{name}.cost")
        if "cost" in refusal:
            rc, _, _, err = json_command(cli, "gc-cost-sites", path, "--profile", PROFILE)
            expect_failure(rc, err, refusal["cost"], f"{name}.cost")

        if "plan" in case:
            rc, document, _, _ = json_command(cli, "gc-precharge-plan", path, "--profile", PROFILE)
            check(rc == 0, f"{name}.plan.exit")
            check(document is not None, f"{name}.plan JSON")
            compare_plan(document, case["plan"], f"{name}.plan")
        if "plan" in refusal:
            rc, _, _, err = json_command(cli, "gc-precharge-plan", path, "--profile", PROFILE)
            expect_failure(rc, err, refusal["plan"], f"{name}.plan")

        metered = work / (name + ".metered.wasm")
        if "instrument" in case:
            rc, document, _, _ = json_command(
                cli, "gc-instrument", path, "--profile", PROFILE, "-o", metered)
            check(rc == 0, f"{name}.instrument.exit")
            check(document is not None, f"{name}.instrument JSON")
            check(document.get("original_sha256") == case["module_sha256"],
                  f"{name}.instrument.original_sha256")
            compare_instrument(document, case["instrument"], f"{name}.instrument")
            check(metered.is_file(), f"{name}.instrument.output")
            check(hashlib.sha256(metered.read_bytes()).hexdigest()
                  == case["instrument"]["instrumented_sha256"],
                  f"{name}.instrument.artifact")

            rc, document, _, _ = json_command(
                cli, "gc-check-instrument", path, metered, "--profile", PROFILE)
            check(rc == 0, f"{name}.check.exit")
            check(document is not None, f"{name}.check JSON")
            compare_check(document, case["check"], f"{name}.check")

            erased = work / (name + ".erased.wasm")
            rc, out, err = run(cli, "gc-erase", metered, "--profile", PROFILE, "-o", erased)
            check(rc == 0, f"{name}.erase.exit")
            check(erased.is_file(), f"{name}.erase.output")
            check(erased.read_bytes() == bytes_, f"{name}.erase.bytes_equal")
            check(hashlib.sha256(erased.read_bytes()).hexdigest()
                  == case["erase"]["erased_sha256"], f"{name}.erase.erased_sha256")

        if "instrument" in refusal:
            rc, _, _, err = json_command(
                cli, "gc-instrument", path, "--profile", PROFILE, "-o", metered)
            expect_failure(rc, err, refusal["instrument"], f"{name}.instrument")
    print(
        f"gc-vector-v2: {CHECKS}/{CHECKS} checks passed "
        f"({len(pack['cases'])} cases, sha256 bound)"
    )


if __name__ == "__main__":
    try:
        main()
    except AssertionError as error:
        raise SystemExit(f"gc-vector-v2: FAILED: {error}")
