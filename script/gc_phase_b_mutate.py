#!/usr/bin/env python3
"""Phase B structure-aware mutation probe using `wasm-tools mutate`.

For each seed module and mutate seed, produce a mutant, then:

- external reject + not a stack-type case: classify with the six commands
  (same fail-open / admission-gap rules as baseline_probe.py);
- external accept: check admission detection (a module whose type graph
  observes GC constructs must not be reported not-gc by admission) and
  count admission taxonomy mismatches separately.

Usage: python3 script/gc_phase_b_mutate.py [--corpus DIR] [--per-seed N]
       [--smith-seeds N]
Exit: 1 when a fail-open, admission gap, or detection gap is found.
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "tests/vectors/gc/vector-pack-v1.json"
EXPECTED_WASM_TOOLS_VERSION = "1.263.0"
COMMANDS = (
    "gc-admit",
    "gc-type-graph",
    "gc-type-check",
    "gc-check-type",
    "gc-inventory",
    "gc-metering-plan",
)
STACK_MARKERS = (
    "type mismatch",
    "unknown label",
    "not enough values",
    "unexpected type",
    "operand stack",
    "failed to validate",
)


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.returncode, proc.stdout, proc.stderr


def doc_status(document, stderr):
    for candidate in (document, stderr):
        text = candidate.strip()
        if not text:
            continue
        try:
            parsed = json.loads(text)
        except json.JSONDecodeError:
            continue
        return parsed.get("status") or parsed.get("outcome")
    return None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(
            ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
        ),
    )
    parser.add_argument(
        "--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools")
    )
    parser.add_argument(
        "--wasm-tools-version",
        default=EXPECTED_WASM_TOOLS_VERSION,
        help="required wasm-tools version; 'any' disables the check",
    )
    parser.add_argument("--corpus")
    parser.add_argument("--per-seed", type=int, default=8)
    parser.add_argument(
        "--smith-seeds",
        type=int,
        default=0,
        help="generate N deterministic wasm-tools smith seed modules",
    )
    parser.add_argument(
        "--smith-config",
        help="wasm-smith JSON config applied to generated seed modules",
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    wasm_tools = shutil.which(args.wasm_tools) or args.wasm_tools
    if not shutil.which(wasm_tools):
        raise SystemExit(f"wasm-tools not found: {wasm_tools}")
    version_proc = subprocess.run(
        [wasm_tools, "--version"], capture_output=True, text=True, check=False
    )
    reported = (version_proc.stdout or version_proc.stderr).strip().split()
    actual_version = reported[-1] if reported else ""
    if version_proc.returncode != 0 or not actual_version:
        raise SystemExit(f"cannot read wasm-tools version: {wasm_tools}")
    if (
        args.wasm_tools_version != "any"
        and actual_version != args.wasm_tools_version
    ):
        raise SystemExit(
            "wasm-tools version mismatch: "
            f"expected {args.wasm_tools_version}, got {actual_version}"
        )
    smith_config = (
        Path(args.smith_config).resolve() if args.smith_config else None
    )
    if smith_config is not None and not smith_config.is_file():
        raise SystemExit(f"smith config not found: {smith_config}")

    work = Path(tempfile.mkdtemp(prefix="lf_mutate_"))
    seeds = []
    pack = json.loads(PACK.read_text())
    for case in pack["cases"]:
        if case["source"]["kind"] == "hex":
            safe = case["name"].replace("/", "-")
            seeds.append(("pack-" + safe, bytes.fromhex(
                case["source"]["bytes"]
            )))
    if args.corpus:
        for path in sorted(Path(args.corpus).glob("*.wasm")):
            seeds.append((path.stem, path.read_bytes()))
    for index in range(1, args.smith_seeds + 1):
        out = work / f"smith-{index:03d}.wasm"
        seed = f"liwenfuel-phase-b-smith-{index:03d}".encode()
        smith_command = [wasm_tools, "smith", "-o", str(out)]
        if smith_config is not None:
            smith_command += ["--config", str(smith_config)]
        proc = subprocess.run(
            smith_command,
            input=seed,
            capture_output=True,
            check=False,
        )
        if proc.returncode == 0 and out.exists():
            seeds.append((f"smith-{index:03d}", out.read_bytes()))
    totals = {
        "mutants": 0,
        "mutate_failed": 0,
        "external_accept": 0,
        "admission_reject": 0,
        "type_invalid": 0,
        "stack_not_checked": 0,
        "admission_gap": 0,
        "fail_open": 0,
        "detection_gap": 0,
        "taxonomy_mismatch": 0,
    }
    interesting = []
    try:
        for name, base in seeds:
            base_path = work / f"seed-{name}.wasm"
            base_path.write_bytes(base)
            for variant in range(args.per_seed):
                out_path = work / f"{name}-v{variant}.wasm"
                proc = subprocess.run(
                    [
                        wasm_tools,
                        "mutate",
                        str(base_path),
                        "--seed",
                        str(variant + 1),
                        "-o",
                        str(out_path),
                    ],
                    capture_output=True,
                    text=True,
                    check=False,
                )
                totals["mutants"] += 1
                if proc.returncode != 0 or not out_path.exists():
                    totals["mutate_failed"] += 1
                    continue
                ext_rc, _, ext_err = run(wasm_tools, "validate", out_path)
                reason = (ext_err or "").strip().splitlines()
                reason = reason[-1][:200] if reason else ""
                if ext_rc == 0:
                    totals["external_accept"] += 1
                    admit_rc, admit_out, _ = run(
                        cli, "gc-admit", out_path, "--json"
                    )
                    admit_status = doc_status(admit_out, "")
                    graph_rc, graph_out, _ = run(
                        cli, "gc-type-graph", out_path, "--json"
                    )
                    graph_status = doc_status(graph_out, "")
                    if admit_status == "not-gc" and graph_status == (
                        "parsed-unsupported"
                    ):
                        totals["detection_gap"] += 1
                        interesting.append(
                            ("detection", str(out_path), reason, admit_status,
                             graph_status)
                        )
                    elif admit_status == "malformed":
                        totals["taxonomy_mismatch"] += 1
                    continue
                if any(m in reason.lower() for m in STACK_MARKERS):
                    totals["stack_not_checked"] += 1
                    continue
                results = {}
                for command in COMMANDS:
                    rc, out, err = run(cli, command, out_path, "--json")
                    results[command] = (rc, doc_status(out, err))
                admit_rc, admit_status = results["gc-admit"]
                if admit_rc in (2, 3):
                    totals["admission_reject"] += 1
                    continue
                tcheck_rc, tcheck_status = results["gc-type-check"]
                if tcheck_rc == 3 or tcheck_status == "invalid":
                    totals["type_invalid"] += 1
                    continue
                if any(
                    results[command][0] in (2, 3)
                    for command in COMMANDS
                    if command != "gc-admit"
                ):
                    totals["admission_gap"] += 1
                else:
                    totals["fail_open"] += 1
                interesting.append(
                    ("reject", str(out_path), reason, results, None)
                )
    finally:
        for kind, path, reason, a, b in interesting:
            print(f"{kind} {path}: {reason}")
            if kind == "reject":
                for command in COMMANDS:
                    rc, value = a[command]
                    print(f"  {command}: rc={rc} status={value}")
            else:
                print(f"  admission={a} graph={b}")
    print(
        "mutate-probe: "
        f"{totals['mutants']} mutants "
        f"({len(seeds)} seeds x {args.per_seed}), "
        f"mutate-failed={totals['mutate_failed']}, "
        f"external-accept={totals['external_accept']}, "
        f"admission-reject={totals['admission_reject']}, "
        f"type-invalid={totals['type_invalid']}, "
        f"stack-not-checked={totals['stack_not_checked']}, "
        f"admission-gap={totals['admission_gap']}, "
        f"fail-open={totals['fail_open']}, "
        f"detection-gap={totals['detection_gap']}, "
        f"taxonomy-mismatch={totals['taxonomy_mismatch']}"
    )
    if interesting:
        print(f"mutate-probe: candidates retained in {work}")
    else:
        shutil.rmtree(work, ignore_errors=True)
    return 1 if interesting else 0


if __name__ == "__main__":
    sys.exit(main())
